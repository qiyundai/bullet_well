import test from "node:test"
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import { DatabaseSync } from "node:sqlite"
import worker, { handle } from "../src/index.js"

const start = Date.UTC(2026, 11, 27)

function preview(t) {
  const sql = new DatabaseSync(":memory:")
  t.after(() => sql.close())
  sql.exec(readFileSync(new URL("../migrations/0001_daily.sql", import.meta.url), "utf8"))
  const DB = {
    prepare(query) {
      const statement = sql.prepare(query)
      return { bind: (...args) => ({
        first: () => statement.get(...args),
        run: () => ({ meta: statement.run(...args) }),
        all: () => ({ results: statement.all(...args) })
      }) }
    },
    batch: statements => statements.map(s => s.all())
  }
  const env = { DB, GUEST_PREVIEW: "1" }
  const send = async (method, path, id, expected, score, elapsed = 10000) => {
    const token = id.toString(16).padStart(64, "0")
    const headers = { Authorization: "Bearer " + token }
    const body = score === undefined ? undefined : JSON.stringify({ score })
    if (body) headers["Content-Length"] = String(Buffer.byteLength(body))
    const req = new Request("http://localhost/v1/" + path, { method, headers, body })
    const res = await handle(req, env, start + elapsed)
    assert.equal(res.status, expected)
    const data = await res.json()
    assert.ok(!JSON.stringify(data).includes(token))
    return data
  }
  return {
    env, sql, send,
    open: async (id, board = "standard") => (await send("POST", "boards/" + board + "/runs", id, 201, undefined, 0)).run_id,
    put: (id, run, score, status = 200, elapsed) => send("PUT", "runs/" + run, id, status, score, elapsed),
    read: (id, board = "standard", elapsed) => send("GET", "boards/" + board, id, 200, undefined, elapsed)
  }
}

test("public boards accept free guests only from Sunday midnight to Monday UTC", async t => {
  const { env, send, read, put } = preview(t)
  delete env.GUEST_PREVIEW
  env.SUNDAY_ONLY = "1"
  env.REQUEST_LIMIT = { limit: async () => ({ success: true }) }
  const path = "boards/standard"
  for (const elapsed of [-1, 86400000, 6 * 86400000]) {
    const result = await send("GET", path, 1, 403, undefined, elapsed)
    assert.equal(result.error, "sunday_closed")
    await send("POST", path + "/runs", 1, 403, undefined, elapsed)
  }
  const ticket = await send("POST", path + "/runs", 1, 201, undefined, 0)
  assert.equal(ticket.day, Math.floor(start / 86400000))
  await put(1, ticket.run_id, 84, 200, 86399999)
  assert.equal((await read(2)).entries[0].score, 84)
  for (const board of ["wide", "demo-standard", "demo-wide"]) {
    assert.equal((await read(1, board)).total, 0)
  }
  await put(1, ticket.run_id, 84, 403, 86400000)
  assert.equal((await read(1, "standard", 7 * 86400000)).total, 0)
  env.REQUEST_LIMIT.limit = async () => ({ success: false })
  await send("POST", path + "/runs", 1, 429)
})

test("guest preview requires explicit opt-in and a bearer", async () => {
  const req = new Request("http://localhost/v1/boards/standard")
  assert.equal((await handle(req, {})).status, 503)
  assert.equal((await handle(req, { GUEST_PREVIEW: "1" })).status, 401)
})

test("hosting requires a configured private key even if local access is enabled", async () => {
  const req = new Request("https://preview.example/v1/boards/standard", {
    headers: { Authorization: "Bearer " + "1".repeat(64) }
  })
  const env = { GUEST_PREVIEW: "1" }
  assert.equal((await handle(req, env)).status, 503)
  env.PRIVATE_PREVIEW = "1"
  assert.equal((await handle(req, env)).status, 503)
  env.PREVIEW_KEY = "2".repeat(64)
  assert.equal((await handle(req, env)).status, 401)
})

test("scores are bound to a guest and ticket, identical retries are safe", async t => {
  const { open, put, read } = preview(t)
  const ticket = await open(1)
  await put(2, ticket, 9, 404)
  for (const score of [-1, 2.5, "9", null, 1000001]) await put(1, ticket, score, 400)
  await put(1, ticket, 200, 400, 10)
  await put(1, ticket, 80)
  await put(1, ticket, 80)
  await put(1, ticket, 90, 409)
  await put(1, await open(1), 30)
  assert.equal((await read(1)).personal.score, 80)
  await put(1, await open(1), 95)
  assert.equal((await read(1)).personal.score, 95)
  assert.equal((await read(1, "wide")).total, 0)
})

test("shared ranks, top ten and personal best beyond the cutoff", async t => {
  const { open, put, read } = preview(t)
  for (let id = 1; id <= 12; id++) await put(id, await open(id), Math.min(id, 11))
  const board = await read(1)
  assert.equal(board.total, 12)
  assert.equal(board.entries.length, 10)
  assert.deepEqual(board.entries.slice(0, 3).map(e => e.rank), [1, 1, 3])
  assert.deepEqual({ ...board.personal }, { score: 1, rank: 12 })
  assert.equal((await read(12)).entries.filter(e => e.me).length, 1)
  assert.equal((await read(13)).personal, null)
})

test("UTC rollover isolates scores, expires tickets and cleans up old rows", async t => {
  const { open, put, read, env, sql } = preview(t)
  const midnight = 86400000
  await put(1, await open(1), 0)
  await put(1, await open(1), 8, 410, midnight)
  assert.equal((await read(1, "standard", midnight)).total, 0)
  await worker.scheduled({ scheduledTime: start + midnight }, env)
  for (const table of ["runs", "bests"]) assert.equal(sql.prepare("SELECT count(*) AS n FROM " + table).get().n, 0)
})

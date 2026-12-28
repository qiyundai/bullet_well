import test from "node:test"
import assert from "node:assert/strict"
import { start } from "../playcounts/local.js"
import { keys, platforms } from "../playcounts/keys.js"

const dayMs = 86400000
const date = ago => new Date(Date.now() - ago * dayMs).toISOString().slice(0, 10)
const good = { app: "1.0.0", os: "android", counts: { open: 1, new: 1 } }

async function service(t) {
  const mf = await start()
  t.after(() => mf.dispose())
  let ip = 0
  const post = async (body, { path = "/v1/bullet-well", method = "POST", type = "application/json", address } = {}) => {
    const res = await mf.dispatchFetch("https://counts.test" + path, {
      method, body: method === "POST" ? typeof body === "string" ? body : JSON.stringify(body) : undefined,
      headers: { "Content-Type": type, "CF-Connecting-IP": address ?? `10.0.${ip >> 8}.${ip++ & 255}` }
    })
    assert.equal(await res.text(), "")
    return res.status
  }
  const ns = await mf.getDurableObjectNamespace("TOTALS", "counts")
  const totals = ns.get(ns.idFromName("bullet-well-v1"))
  return { mf, post, totals }
}

test("adds tallies and refuses everything else", async t => {
  const { mf, post, totals } = await service(t)
  assert.equal(await post(good), 204)
  assert.equal(await post({ ...good, counts: { open: 2, "run:endless": 3, "score:25": 3 } }), 204)
  for (const bad of [
    null, [], {}, "not json", { ...good, player: "x" }, { ...good, app: "1.0" }, { ...good, app: "1.0.0-dev" },
    { ...good, os: "symbian" }, { ...good, counts: {} }, { ...good, counts: [] }, { ...good, counts: { open: 0 } },
    { ...good, counts: { open: 51 } }, { ...good, counts: { open: 1.5 } }, { ...good, counts: { open: "1" } },
    { ...good, counts: { open: 1, email: 1 } }, { ...good, counts: { "score:26": 1 } }, { ...good, counts: { constructor: 1 } }
  ]) assert.equal(await post(bad), 400, JSON.stringify(bad))
  assert.equal(await post(good, { method: "GET" }), 405)
  assert.equal(await post(good, { type: "text/plain" }), 415)
  assert.equal(await post("x".repeat(3000)), 413)
  for (const path of ["/", "/summary", "/summary?days=7", "/v1/bullet-well?x=1"]) assert.equal(await post(good, { path }), 404, path)
  const report = await totals.summary(7)
  assert.deepEqual(report.daily, [{ day: date(0), players: 3, runs: 3 }])
  assert.deepEqual(report.counts, [{ key: "new", n: 1 }, { key: "open", n: 3 }, { key: "run:endless", n: 3 }, { key: "score:25", n: 3 }])
  assert.deepEqual(report.platforms, [{ os: "android", n: 3 }])
  assert.deepEqual(report.builds, [{ app: "1.0.0", n: 3 }])
  const console = await mf.getWorker("reader")
  assert.equal((await console.fetch("https://x/?days=30")).status, 200)
  for (const query of ["", "?days=8", "?days=7;"]) assert.equal((await console.fetch("https://x/" + query)).status, 404)
})

test("every known name fits in one post", async t => {
  const { post } = await service(t)
  const counts = Object.fromEntries([...keys].map(key => [key, 50]))
  for (const os of platforms) assert.equal(await post({ app: "10.200.300", os, counts }), 204)
})

test("limits one connection and made-up versions", async t => {
  const { post } = await service(t)
  const seen = []
  for (let i = 0; i < 32; i++) seen.push(await post(good, { address: "192.0.2.1" }))
  assert.equal(seen[0], 204)
  assert.equal(seen.at(-1), 429)
  const builds = []
  for (let i = 1; i < 25; i++) builds.push(await post({ ...good, app: `2.${i}.0` }))
  assert.equal(builds.filter(s => s === 204).length, 19)
  assert.equal(await post(good), 204)
})

test("works out who came back and forgets after 400 days", async t => {
  const { totals } = await service(t)
  await totals.seed([
    [date(10), "new", 8], [date(9), "back:1", 4], [date(3), "back:7", 2],
    [date(1), "new", 5], [date(0), "back:1", 5],          // today is not over: not counted yet
    [date(399), "open", 1], [date(401), "open", 1]
  ])
  await totals.prune()
  const report = await totals.summary(90)
  assert.deepEqual(report.cohorts, [
    { back: 1, players: 8, returned: 4 }, { back: 7, players: 8, returned: 2 }, { back: 30, players: 0, returned: 0 }
  ])
  assert.equal((await totals.days()).length, 6)
})

const dayMs = 86400000

function reply(body, status = 200) {
  return Response.json(body, { status, headers: { "Cache-Control": "no-store" } })
}

async function guest(request) {
  const token = /^Bearer ([0-9a-f]{64})$/.exec(request.headers.get("Authorization"))
  if (!token) return null
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(token[1]))
  return Array.from(new Uint8Array(digest), b => b.toString(16).padStart(2, "0")).join("")
}

async function standings(db, day, board, player) {
  const [leaders, personal, count] = await db.batch([
    db.prepare(`SELECT player, score FROM bests WHERE day = ? AND board = ?
                ORDER BY score DESC, finished, player LIMIT 10`).bind(day, board),
    db.prepare(`SELECT score, 1 + (
                  SELECT count(*) FROM bests WHERE day = ? AND board = ? AND score > mine.score
                ) AS rank FROM bests AS mine WHERE day = ? AND board = ? AND player = ?`)
      .bind(day, board, day, board, player),
    db.prepare("SELECT count(*) AS total FROM bests WHERE day = ? AND board = ?").bind(day, board)
  ])
  let rank = 0
  const entries = leaders.results.map((row, i, rows) => {
    if (!i || row.score !== rows[i - 1].score) rank = i + 1
    return { rank, name: "Pip " + row.player.slice(0, 8).toUpperCase(), score: row.score, me: row.player === player }
  })
  return reply({ day, board, entries, personal: personal.results[0] ?? null, total: count.results[0].total })
}

function checkPreview(request, env) {
  if (env.PRIVATE_PREVIEW === "1") {
    const expected = env.PREVIEW_KEY
    if (!expected || !/^[0-9a-f]{64}$/.test(expected)) return reply({ error: "disabled" }, 503)
    const key = request.headers.get("X-Preview-Key")
    const encoder = new TextEncoder()
    if (!key || !/^[0-9a-f]{64}$/.test(key) ||
        !crypto.subtle.timingSafeEqual(encoder.encode(key), encoder.encode(expected))) {
      return reply({ error: "unauthorized" }, 401)
    }
  } else if (env.GUEST_PREVIEW !== "1" || !["127.0.0.1", "localhost"].includes(new URL(request.url).hostname)) {
    return reply({ error: "disabled" }, 503)
  }
}

export async function handle(request, env, now = Date.now()) {
  if (env.SUNDAY_ONLY === "1") {
    if (new Date(now).getUTCDay() !== 0) return reply({ error: "sunday_closed" }, 403)
    const key = request.headers.get("CF-Connecting-IP") || "unknown"
    const { success } = await env.REQUEST_LIMIT.limit({ key })
    if (!success) return reply({ error: "rate_limited" }, 429)
  } else {
    const denied = checkPreview(request, env)
    if (denied) return denied
  }
  const player = await guest(request)
  if (!player) return reply({ error: "unauthorized" }, 401)
  const path = new URL(request.url).pathname
  const day = Math.floor(now / dayMs)
  const db = env.DB
  const route = /^\/v1\/boards\/((?:demo-)?(?:standard|wide))(\/runs)?$/.exec(path)
  if (route && !route[2] && request.method === "GET") {
    return standings(db, day, route[1], player)
  }
  if (route?.[2] && request.method === "POST") {
    const id = crypto.randomUUID()
    await db.prepare("INSERT INTO runs (id, player, day, board, started) VALUES (?, ?, ?, ?, ?)")
      .bind(id, player, day, route[1], now).run()
    return reply({ day, board: route[1], run_id: id }, 201)
  }
  const run = /^\/v1\/runs\/([0-9a-f-]{36})$/.exec(path)
  if (!run || request.method !== "PUT") return reply({ error: "unknown_route" }, 404)
  const length = Number(request.headers.get("content-length"))
  if (length > 128 || (env.SUNDAY_ONLY === "1" && !(length > 0))) return reply({ error: "invalid_length" }, 413)
  const body = await request.json().catch(() => null)
  const score = body?.score
  if (!Number.isSafeInteger(score) || score < 0 || score > 1000000) return reply({ error: "invalid_score" }, 400)
  const read = db.prepare("SELECT day, board, started, score FROM runs WHERE id = ? AND player = ?")
    .bind(run[1], player)
  const ticket = await read.first()
  if (!ticket) return reply({ error: "unknown_run" }, 404)
  if (ticket.day !== day) return reply({ error: "expired" }, 410)
  if (score > 20 + Math.floor((now - ticket.started) / 10)) return reply({ error: "invalid_score" }, 400)
  const result = await db.prepare(`UPDATE runs SET score = ?, finished = ?
    WHERE id = ? AND player = ? AND day = ? AND score IS NULL`).bind(score, now, run[1], player, day).run()
  if (!result.meta.changes && (await read.first())?.score !== score) return reply({ error: "already_used" }, 409)
  return standings(db, day, ticket.board, player)
}

export default {
  async fetch(request, env) {
    try {
      return await handle(request, env)
    } catch {
      return reply({ error: "unavailable" }, 503)
    }
  },
  async scheduled(event, env) {
    const today = Math.floor(event.scheduledTime / dayMs)
    await env.DB.batch([
      env.DB.prepare("DELETE FROM runs WHERE day < ?").bind(today),
      env.DB.prepare("DELETE FROM bests WHERE day < ?").bind(today)
    ])
  }
}

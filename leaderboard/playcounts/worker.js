import { DurableObject, WorkerEntrypoint } from "cloudflare:workers"
import { keys, platforms } from "./keys.js"

const dayMs = 86400000
const keepDays = 400
const cohortDays = 90
const windows = [7, 30, 90]
const maxBuilds = 20
const empty = status => new Response(null, { status })
const store = env => env.TOTALS.getByName("bullet-well-v1")
const date = (ago = 0) => new Date(Date.now() - ago * dayMs).toISOString().slice(0, 10)

/** Only known names with small tallies. Anything else, such as an extra field, is refused. */
function valid(data) {
  if (!data || typeof data !== "object" || Object.keys(data).sort().join() !== "app,counts,os") return false
  const { app, os, counts } = data
  if (typeof app !== "string" || !/^\d{1,2}\.\d{1,3}\.\d{1,3}$/.test(app) || !platforms.has(os)) return false
  if (!counts || typeof counts !== "object" || Array.isArray(counts)) return false
  const rows = Object.entries(counts)
  return rows.length > 0 && rows.every(([key, n]) => keys.has(key) && Number.isInteger(n) && n > 0 && n <= 50)
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url)
    if (url.pathname !== "/v1/bullet-well" || url.search) return empty(404)
    if (request.method !== "POST") return empty(405)
    if (request.headers.get("content-type") !== "application/json") return empty(415)
    const length = Number(request.headers.get("content-length"))
    if (!Number.isSafeInteger(length) || length < 1 || length > 2048) return empty(413)
    try {
      // The address only limits how often one connection can post. It is never stored.
      const key = request.headers.get("cf-connecting-ip")
      if (!key) return empty(503)
      if (!(await env.POST_LIMIT.limit({ key })).success) return empty(429)
      const data = await request.json().catch(() => null)
      if (!valid(data)) return empty(400)
      return empty(await store(env).add(data) ? 204 : 400)
    } catch {
      return empty(503)
    }
  },
  async scheduled(_event, env) {
    await store(env).prune()
  }
}

/** Private: only the Quiet Atlas console is bound to this. */
export class ConsoleService extends WorkerEntrypoint {
  async fetch(request) {
    const url = new URL(request.url)
    const days = Number(url.searchParams.get("days"))
    if (request.method !== "GET" || url.pathname !== "/summary" || !windows.includes(days)) return empty(404)
    return Response.json(await store(this.env).summary(days))
  }
}

export class PlayCounts extends DurableObject {
  constructor(ctx, env) {
    super(ctx, env)
    this.sql = ctx.storage.sql
    this.sql.exec(`CREATE TABLE IF NOT EXISTS totals (day TEXT, app TEXT, os TEXT, key TEXT, n INTEGER,
      PRIMARY KEY (day, app, os, key)) WITHOUT ROWID`)
  }

  /** Returns false when made-up version numbers would fill the table. */
  add({ app, os, counts }) {
    const day = date()
    const builds = this.sql.exec("SELECT DISTINCT app FROM totals WHERE day = ?", day).toArray()
    if (builds.length >= maxBuilds && !builds.some(row => row.app === app)) return false
    this.ctx.storage.transactionSync(() => {
      for (const [key, n] of Object.entries(counts)) {
        this.sql.exec(`INSERT INTO totals VALUES (?, ?, ?, ?, ?)
          ON CONFLICT (day, app, os, key) DO UPDATE SET n = n + excluded.n`, day, app, os, key, n)
      }
    })
    return true
  }

  prune() {
    this.sql.exec("DELETE FROM totals WHERE day < ?", date(keepDays))
  }

  summary(days) {
    const since = date(days - 1)
    const all = (query, ...args) => this.sql.exec(query, ...args).toArray()
    const cohort = back => this.sql.exec(`SELECT
        coalesce(sum(CASE WHEN key = 'new' AND day <= ? THEN n END), 0) AS players,
        coalesce(sum(CASE WHEN key = ? AND day >= ? AND day < ? THEN n END), 0) AS returned
      FROM totals WHERE day >= ?`,
      date(back + 1), "back:" + back, date(cohortDays - back), date(), date(cohortDays)).one()
    return {
      version: 1, days, since, checkedAt: new Date().toISOString(),
      daily: all(`SELECT day, sum(CASE WHEN key = 'open' THEN n ELSE 0 END) AS players,
        sum(CASE WHEN key LIKE 'run:%' THEN n ELSE 0 END) AS runs
        FROM totals WHERE day >= ? GROUP BY day ORDER BY day`, since),
      counts: all("SELECT key, sum(n) AS n FROM totals WHERE day >= ? GROUP BY key ORDER BY key", since),
      platforms: all("SELECT os, sum(n) AS n FROM totals WHERE day >= ? AND key = 'open' GROUP BY os ORDER BY n DESC", since),
      builds: all("SELECT app, sum(n) AS n FROM totals WHERE day >= ? AND key = 'open' GROUP BY app ORDER BY n DESC LIMIT 10", since),
      cohorts: [1, 7, 30].map(back => ({ back, ...cohort(back) }))
    }
  }
}

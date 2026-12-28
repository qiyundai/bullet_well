import { fileURLToPath } from "node:url"
import { build } from "esbuild"
import { Miniflare, Log, LogLevel, convertV4MiniflareOptions } from "miniflare"

const compatibilityDate = "2026-10-08"

/** Runs the service in memory, with helpers that only exist here. `extra` adds the console for a full preview. */
export async function start({ port = 0, extra = [] } = {}) {
  const entry = `
    export * from "./worker.js"
    export { default } from "./worker.js"
    import { PlayCounts as Real } from "./worker.js"
    export class PlayCounts extends Real {
      seed(rows) { for (const [day, key, n] of rows) this.sql.exec("INSERT INTO totals VALUES (?, '1.0.0', 'android', ?, ?)", day, key, n) }
      days() { return this.sql.exec("SELECT DISTINCT day FROM totals").toArray() }
    }`
  const { outputFiles } = await build({
    stdin: { contents: entry, resolveDir: fileURLToPath(new URL(".", import.meta.url)) },
    bundle: true, format: "esm", write: false, external: ["cloudflare:workers"]
  })
  const mf = new Miniflare(convertV4MiniflareOptions({
    host: "127.0.0.1", port, log: new Log(LogLevel.ERROR),
    workers: [
      { name: "counts", modules: true, script: outputFiles[0].text, compatibilityDate,
        durableObjects: { TOTALS: { className: "PlayCounts", useSQLite: true } },
        ratelimits: { POST_LIMIT: { namespace_id: "1", simple: { limit: 30, period: 60 } } } },
      { name: "reader", modules: true, compatibilityDate,
        script: `export default { fetch: (r, env) => env.COUNTS.fetch("https://internal/summary" + new URL(r.url).search) }`,
        serviceBindings: { COUNTS: { name: "counts", entrypoint: "ConsoleService" } } },
      ...extra
    ]
  }))
  await mf.ready
  return mf
}

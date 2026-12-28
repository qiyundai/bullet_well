/** `node playcounts/preview.js`: the play-count service on port 8788 and, if its checkout is known, the owner console on 8810. */
import { existsSync } from "node:fs"
import { resolve } from "node:path"
import { build } from "esbuild"
import { start } from "./local.js"

const app = process.env.QUIET_ATLAS_CONSOLE
const extra = []
if (app) {
  if (!existsSync(resolve(app, "dist"))) throw Error("Run `npm run build` in the console first.")
  const { outputFiles } = await build({ absWorkingDir: app, entryPoints: ["worker/index.ts"], bundle: true, format: "esm", write: false })
  extra.push({
    name: "admin", modules: true, script: outputFiles[0].text, compatibilityDate: "2026-10-08",
    assets: { directory: resolve(app, "dist"), binding: "ASSETS", run_worker_first: true, routerConfig: { has_user_worker: true } },
    bindings: { ENVIRONMENT: "local", OWNER_EMAIL: "local-owner", ACCESS_AUD: "", ACCESS_TEAM_DOMAIN: "" },
    serviceBindings: { BULLET_WELL_COUNTS: { name: "counts", entrypoint: "ConsoleService" } },
    unsafeDirectSockets: [{ host: "127.0.0.1", port: 8810 }],
    outboundService: () => new Response(null, { status: 503 })
  })
}
const mf = await start({ port: 8788, extra })
if (process.argv.includes("sample")) {
  const share = { "run:endless": 0.8, "run:daily": 0.15, "run:ranked": 0.05, "score:0": 0.2, "score:10": 0.3, "score:25": 0.3, "score:50": 0.15, "score:100": 0.05,
    "time:0": 0.15, "time:15": 0.25, "time:30": 0.3, "time:60": 0.2, "time:120": 0.1, "biome:0": 0.7, "biome:1": 0.2, "biome:2": 0.1,
    "end:bullet": 0.6, "end:fall": 0.3, "end:enemy": 0.1, "controls:two": 0.5, "controls:one": 0.3, "controls:one-fixed": 0.2 }
  const rows = []
  for (let ago = 45; ago >= 0; ago--) {
    const day = new Date(Date.now() - ago * 86400000).toISOString().slice(0, 10)
    const players = 40 + (ago * 7) % 23
    rows.push([day, "open", players], [day, "new", 10], [day, "back:1", 4], [day, "back:7", 2], [day, "shop:view", 6], [day, "shop:buy", 1])
    for (const [key, part] of Object.entries(share)) rows.push([day, key, Math.round(players * 5 * part)])
  }
  const ns = await mf.getDurableObjectNamespace("TOTALS", "counts")
  await ns.get(ns.idFromName("bullet-well-v1")).seed(rows)
}
console.log("Play counts on http://127.0.0.1:8788" + (app ? ", console on http://127.0.0.1:8810/games/bullet-well/" : ""))

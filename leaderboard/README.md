# Daily Well leaderboards

## Free Sunday

All editions can enter **Daily Well → Global scores → Play ranked** on Sunday UTC. Guests need no purchase, login or private key. The client uses the device UTC clock to offer play. The public Worker at `https://bullet-well-sunday.pianoquin4126.workers.dev` independently checks the server date before every board read, run start and score submission. At Monday 00:00 UTC it closes even for runs in progress. A local run can still finish for its original day's reward.

The `sunday` environment uses a separate D1 database and a Cloudflare rate limit of 60 requests per minute per IP at each location. To update the public service from the leaderboard directory, use

```sh
npx wrangler d1 migrations apply DB --env sunday --remote
npx wrangler deploy --env sunday
```

Only the local test entry point injects a simulated Sunday. Never deploy the test entry point. Private testing uses a different Worker, key and database.

## Play the private Cloudflare preview

From the repository root in PowerShell 7 on the configured Windows account, run

```powershell
./leaderboard/preview.ps1
```

Open **Daily Well → Global scores → Play ranked**. The desktop build uses the normal profile. Pass `-Godot` with a Godot executable path if the local engine moves. Use `-Test` or `-Test -Wide` to run a headless integration test with an isolated game profile. Each test posts one synthetic score to the hosted preview.

The launcher reads a Windows user-encrypted key from `%LOCALAPPDATA%/QuietAtlas/BulletWell/leaderboard-preview.dpapi` and supplies it only to the child process. The Worker checks the Cloudflare secret `PREVIEW_KEY` before authorizing guest requests. Never put this key in Godot resources, exports, command arguments or Git. Rotate both copies together if access changes.

The Worker at `https://bullet-well-daily-preview.pianoquin4126.workers.dev` and database both use the name `bullet-well-daily-preview`. Use the named preview environment for hosted changes. From the leaderboard directory after installing dependencies, run

```sh
npx wrangler d1 migrations apply DB --env preview --remote
npx wrangler deploy --env preview
```

## Run locally

Use Node 24 or newer and the project's Godot build. Run these commands at the repository root.

```sh
npm --prefix leaderboard ci
npm --prefix leaderboard run migrate
npm --prefix leaderboard test
npm --prefix leaderboard run dev
```

Keep the Worker running. In another terminal, launch the full game and open **Daily Well → Global scores → Play ranked**. A normal game launch uses your regular save. For an isolated test profile use the test scenes below.

```sh
godot --path . -- leaderboard-local
```

To simulate Sunday locally any day of the week, use `npm --prefix leaderboard run migrate:sunday` and `npm --prefix leaderboard run dev:sunday` in place of the regular migration and dev commands. The integration tests use simulated scores in the same local D1 database. Each invocation creates a fresh guest. Start the Worker first.

```sh
godot --headless --path . --resolution 450x800 res://tests/leaderboard.tscn -- leaderboard-local
godot --headless --path . --resolution 1280x720 res://tests/leaderboard.tscn -- leaderboard-local wide
```

## How it works

- Regular Daily Well uses the UTC date. Daily gifts use the local date. Its goal, first-clear coins and best remain offline. Ranked runs still grant normal run progression but do not consume the offline daily reward.
- The Worker chooses the UTC day. The game passes it to the existing Daily Well generator. Ranked players start as Pip with no permanent upgrades, revives or rerolls. The boards are `standard`, `wide`, `demo-standard` and `demo-wide`. The playfield and demo rules change the difficulty.
- The game generates a random guest token on first opening the board. It saves the token in the profile and sends it to the Sunday URL, or to the explicitly selected debug server. Redirects are disabled. D1 stores a digest. Other players see a short pseudonym. Erasing progress changes the guest identity.
- `GET /v1/boards/{board}` returns ten leaders and the caller's own rank. Ties share a rank. Earlier finishes sort first within a tie.
- `POST /v1/boards/{board}/runs` issues a ticket bound to that guest, board and day. `PUT /v1/runs/{id}` submits a JSON integer score under the key `score`. The database trigger keeps the personal best in the same transaction. The game keeps each finished score in the profile until the Worker answers. It resends from the menus and at launch while the same UTC Sunday lasts. Repeating an identical submission is safe. Changed submissions and scores after midnight UTC are rejected.
- The scheduled handler removes previous days at 00:15 UTC. In local development, trigger cleanup manually with `curl http://127.0.0.1:8787/cdn-cgi/local/scheduled`. Old rows are excluded even without cleanup.

## Before paid weekday rankings

Guest tickets prevent replay and check time and score bounds. Clients can still fabricate scores. Keep `GUEST_PREVIEW=1` limited to local development.

1. Verify Game Center and Google Play Games credentials server-side, map provider IDs to internal player IDs and issue short-lived sessions.
2. Verify the lifetime purchase or a qualifying legacy entitlement before issuing weekday ranked tickets.
3. Add game rules versioning, score validation using run evidence and abuse monitoring. Test real devices, revocations and recovery from an interrupted submission.
4. Review retention, player deletion, privacy disclosures and store declarations before releasing to mobile stores.

## Play counts

A separate Worker in `playcounts` adds up optional play counts for the Bullet Well page in the Quiet Atlas console. The game asks once and sends nothing without a yes. Test and debug builds never send to the real service.

- `POST https://counts.quietatlas.io/v1/bullet-well` accepts only the names in `playcounts/keys.js`. It stores daily totals per version and system for 400 days, with no player ID or IP address.
- Totals are readable only through the private `ConsoleService` binding. There is no public read address.
- To count something new, add its name in `keys.js` and in `src/core/counts.gd`, then update the privacy policy, both store forms and the console page.
- Anyone can post made-up tallies. A rate limit and a cap on version names contain the damage, but don't treat totals as exact.

Tests run with `npm test`. To try the whole path, build the console, then in PowerShell from this directory run

```powershell
$env:QUIET_ATLAS_CONSOLE = "C:/path/to/quiet-atlas-astro/apps/console"; node playcounts/preview.js sample
```

Leave out `sample` to start empty. Start the game with `-- counts-local` to send to this preview, or run `res://tests/counts.tscn -- counts-local`.

Publish this Worker before the console version that reads it:

```sh
npx wrangler deploy --config playcounts/wrangler.jsonc
```

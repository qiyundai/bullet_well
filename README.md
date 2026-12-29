# Bullet Well

A one-more-try climbing game for PC, iOS and Android, made with Godot 4.7. Your gun hangs loose in your hand, fires by itself, and every bullet bounces. You aim by moving.

- `src/core` save data, purchases, sound. `src/data/db.gd` holds every biome, gun, character, perk, price and goal: most balancing happens there.
- `src/game` one run: player, gun, bullets, enemies, bosses, level generation.
- `src/ui` menus, HUD and touch controls, built in code.
- `tools` rebuilds art slices (`build_assets.py`, then `build_effects.py` for shots, blasts and boss faces), icons and audio, plus `preflight.py`.
- `legacy` the original prototype and its art packs. Not used or exported.

Keyboard: A/D or arrows to run, Space/W/Up to jump (hold for height), Esc to pause, F11 for fullscreen. Controllers work everywhere.

Phone: the first launch asks which controls to use, and Settings can change them later (`src/game/thumb.gd`).

- Two thumbs: one leans a few millimetres to run, the other taps to jump (hold for height). Either hand can do either job.
- One thumb: it slides to run, as far as the blob should go, and flicks up or down to jump; a short flick is a hop.
- On-screen buttons.

In both thumb modes the stick follows the thumb, or stays in one place ("Stick" in Settings and the chooser): then where the thumb is beside its middle decides the run, and with one thumb, holding it up keeps jumping.

Both thumb modes have their own "Thumb response" dial in the pause screen and Settings, from relaxed to zero lag.

## PC and phone editions

One codebase. `Device.pc` picks the edition at startup.

| | PC | Phone |
|---|---|---|
| Well | 900 wide, zoomed camera, info beside it | 592 wide, info on top |
| Menus | Wide layouts, keyboard and controller focus | Portrait, touch |
| Daily Well | Included | Free on Sundays UTC, one-time unlock for all other days |

Endless play is free and ad-free. Pickups earn 1.5× base value, extra rerolls and the optional revive cost earned coins, and finishing 2, 5 and 9 runs in a day earns bonus gifts. Daily Well has unlimited retries, no revives and no coin rerolls. Regular challenges work offline.

See [mobile release setup](docs/RELEASE.md) for Daily Well pricing and restoration.

The game and demo support 18 languages. Players can follow their device language or choose one in Settings → Language. See [localization](docs/LOCALIZATION.md) for the translation catalogue, fonts and checks.

Every Sunday from 00:00 to 24:00 UTC, anyone can open **Daily Well → Global scores → Play ranked** without buying anything or signing in. The [leaderboard](leaderboard/README.md) uses Cloudflare Workers and D1. Wide and standard playfields have separate rankings, as do demo and full builds. Weekday rankings are currently limited to private testing.

## Demo

Run `python tools/package_demo.py --godot PATH_TO_GODOT` to build the Web, Windows and Linux demos. Publish only the verified archives in `build/demo-release/files`. The packager creates a temporary project with its own presets, catalogue, translations, gameplay scripts and approved assets. It tests that project before export and checks the contents of each pack.

For local playtesting, `-- demo` enables the demo rules and separate save file (`demo.json`) in the full project. This flag alone leaves all content on disk.

Keep the demo selection in `DB.DEMO` in `src/data/db.gd`. In `src/game`, put full-only logic in standalone `if not Device.demo:` blocks without an `else`, use `_full_` for full-only functions and fields, and `FULL_` for full-only constants. Keep these field and constant declarations on one line. Update `tools/package_demo.py` and `tools/demo_smoke.gd.in` when the demo content changes.

## Tests

Add `edition=pc` to the sim and screenshot commands for the PC edition, and `demo=1` for the demo.

```
godot --headless --path . --import
godot --headless --path . res://tests/unit.tscn      # economy, saves, unlocks, daily gifts
godot --headless --path . res://tests/purchases.tscn
godot --headless --path . res://tests/ranked.tscn
godot --headless --path . res://tests/counts.tscn    # optional play counts
godot --headless --path . res://tests/ages.tscn      # store age checks
godot --headless --path . res://tests/languages.tscn
godot --headless --path . res://tests/licences.tscn  # every licence text is complete
godot --headless --path . res://tests/flow.tscn      # menu, touch, death, revive, results
godot --headless --path . res://tests/thumb.tscn     # leaning and tapping at 60 and 120 Hz
godot --headless --path . res://tests/pc.tscn        # PC edition by keyboard and controller events
godot --headless --path . res://tests/sim.tscn -- mode=play runs=60 limit=25     # balance
godot --headless --path . res://tests/sim.tscn -- mode=cover from=0 runs=4 max=640  # every biome
godot --path . res://tests/layout.tscn -- edition=pc shape=1280x800 part=new|rich|run  # text that is cut off or spills out
godot --path . res://tests/shots.tscn -- out=shots part=menus|play|over          # screenshots
```

Shipping: see [docs/RELEASE.md](docs/RELEASE.md).

# Bullet Well

A one-more-try climbing game for PC, iOS and Android, made with Godot 4.7. Your gun hangs loose in your hand, fires by itself, and every bullet bounces. You aim by moving.

- `src/core` save data, ads, purchases, sound. `src/data/db.gd` holds every biome, gun, character, perk, price and goal: most balancing happens there.
- `src/game` one run: player, gun, bullets, enemies, bosses, level generation.
- `src/ui` menus, HUD and touch controls, built in code.
- `tools` rebuilds art slices (`build_assets.py`, then `build_effects.py` for shots, blasts and boss faces), icons and audio, plus `preflight.py`.
- `legacy` the original prototype and its art packs. Not used or exported.

Keyboard: A/D or arrows to run, Space/W/Up to jump (hold for height), Esc to pause, F11 for fullscreen. Controllers work everywhere.

Phone: the first launch asks which controls to use, and Settings can change them later (`src/game/thumb.gd`).

- Two thumbs: one leans a few millimetres to run, the other taps to jump (hold for height). Either hand can do either job.
- One thumb: it slides to run, as far as the blob should go, and flicks up or down to jump; a short flick is a hop.
- On-screen buttons.

Both thumb modes have their own "Thumb response" dial in the pause screen and Settings, from relaxed to zero lag.

## PC and phone editions

One codebase. `Device.pc` picks the edition at startup.

| | PC | Phone |
|---|---|---|
| Well | 900 wide, zoomed camera, info beside it | 592 wide, info on top |
| Menus | Wide layouts, keyboard and controller focus | Portrait, touch |
| Ads | None | Rewarded and interstitial |
| Revive, extra perk rerolls | Paid with coins | Rewarded ad |
| Coins | 1.5x pickups | Double coins ad |
| Bonus gifts | For finishing 2, 5 and 9 runs a day | Rewarded ad |

The AdMob and purchase add-ons are still packed into the PC build but never start there.

`godot --headless --path . --export-release Windows build/windows/BulletWell.exe`

## Demo

`Device.demo` is on in builds from the "Windows Demo" export preset, or when the game is run with `-- demo`. `DB.DEMO` in `src/data/db.gd` lists everything a demo player can reach: change that table to change the demo. It keeps its own save file (`demo.json`).

`godot --headless --path . --export-release "Windows Demo" build/windows-demo/BulletWellDemo.exe`

## Tests

Add `edition=pc` to the sim and screenshot commands for the PC edition, and `demo=1` for the demo.

```
godot --headless --path . --import
godot --headless --path . res://tests/unit.tscn      # economy, saves, unlocks, ad pacing
godot --headless --path . res://tests/flow.tscn      # menu, touch, death, revive, results
godot --headless --path . res://tests/thumb.tscn     # leaning and tapping at 60 and 120 Hz
godot --headless --path . res://tests/pc.tscn        # PC edition by keyboard and controller events
godot --headless --path . res://tests/sim.tscn -- mode=play runs=60 limit=25     # balance
godot --headless --path . res://tests/sim.tscn -- mode=cover from=0 runs=4 max=640  # every biome
godot --path . res://tests/layout.tscn -- edition=pc shape=1280x800 part=new|rich|run  # text that is cut off or spills out
godot --path . res://tests/shots.tscn -- out=shots part=menus|play|over          # screenshots
```

Shipping: see [docs/RELEASE.md](docs/RELEASE.md).

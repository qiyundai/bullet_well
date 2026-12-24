# Bullet Well

A one-more-try climbing game for iOS and Android, made with Godot 4.7. Your gun hangs loose in your hand, fires by itself, and every bullet bounces. You aim by moving.

- `src/core` save data, ads, purchases, sound. `src/data/db.gd` holds every biome, gun, character, perk, price and goal: most balancing happens there.
- `src/game` one run: player, gun, bullets, enemies, bosses, level generation.
- `src/ui` menus, HUD and touch controls, built in code.
- `tools` rebuilds art slices, icons and audio, plus `preflight.py`.
- `legacy` the original prototype and its art packs. Not used or exported.

Keyboard: A/D or arrows to run, Space/W/Up to jump (hold for height), Esc to pause.

## Tests

```
godot --headless --path . --import
godot --headless --path . res://tests/unit.tscn      # economy, saves, unlocks, ad pacing
godot --headless --path . res://tests/flow.tscn      # menu, touch, death, revive, results
godot --headless --path . res://tests/sim.tscn -- mode=play runs=60 limit=25     # balance
godot --headless --path . res://tests/sim.tscn -- mode=cover from=0 runs=4 max=640  # every biome
godot --path . res://tests/shots.tscn -- out=shots part=menus|play|over          # screenshots
```

Shipping: see [docs/RELEASE.md](docs/RELEASE.md).

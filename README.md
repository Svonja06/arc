# Arc

A 2D physics-based motorcycle and car riding game built with **Godot 4** for offline **Android (APK)** and **browser (HTML5/WebGL)** play, inspired by *Rider* and *Hill Climb Racing*.

## Play

- **Browser:** [https://svonja06.github.io/arc/](https://svonja06.github.io/arc/)
- **Offline Android APK:** [https://github.com/Svonja06/arc/releases/tag/early-access](https://github.com/Svonja06/arc/releases/tag/early-access)

```bash
godot --path .
```

- **Infinite Ride**: endless seeded hills, Arc crystals, fuel cells, flips, and landing boosts.
- **Challenge Levels**: fixed tracks with distance, flip, collection, time-trial, and no-crash goals.
- **Garage**: unlock vehicles, buy per-vehicle upgrades, and customize paint, Arc glow, and rims.
- **Currency**: Arc crystals earned from pickups, stunts, distance, and first-time challenge clears.

### Controls

- Keyboard: Right / D / Up = accelerate and pitch back; Left / A / Down = brake and pitch forward; R = restart; Esc = pause.
- Touch: on-screen Gas (right) and Brake/Tilt (left) pedals.

## Architecture (Early Access)

- **Data-driven content** in `content/` (`vehicles.json`, `upgrades.json`, `levels.json`, `customization.json`, `feature_flags.json`).
- **Core autoloads** in `core/`: content registry, versioned saves with v1→v2 migrations, feature flags, offline service seams, procedural audio.
- **Gameplay systems** in `systems/`: vehicle physics rig, terrain generator, challenge loader, follow camera, upgrade and scoring math.
- **Scenes** in `scenes/`: menu flow, ride HUD, garage, highscores, settings.
- **Saves**: `user://arc_save.json` with `schema_version`, forward-only migrations, and `user://arc_save.bak.json` backups.

Upcoming cyber-pack vehicles and levels stay hidden while `upcoming_cyber_pack` is `false`.

## Tests

```bash
godot --headless --path . --scene res://tests/run_tests.tscn
godot --headless --path . --scene res://tests/instantiate_scenes.tscn
godot --headless --path . --scene res://tests/ride_smoke.tscn
```

Pushes and pull requests to `main` run these tests in GitHub Actions, then export the browser build and a debug Android APK.

## Export

See [docs/EXPORT_GUIDE.md](docs/EXPORT_GUIDE.md).

```bash
./tools/export.sh
```

## Targets

- **Engine**: Godot 4 (GDScript), `gl_compatibility` renderer
- **Exports**: Offline Android APK and single-threaded HTML5/WebGL

## Status

**Early Access playable** — Infinite Ride, Challenge Levels, Garage, local highscores, and versioned saves.

## License

MIT — see [LICENSE](LICENSE).

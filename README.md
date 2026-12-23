# Arc

A 2D physics-based motorcycle and car riding game built with **Godot 4** for offline **Android (APK)** and **browser (HTML5/WebGL)** play, inspired by *Rider* and *Hill Climb Racing*.

## Play

- **Browser:** [https://svonja06.github.io/arc/](https://svonja06.github.io/arc/)
- **Offline Android APK:** [https://github.com/Svonja06/arc/releases/tag/early-access](https://github.com/Svonja06/arc/releases/tag/early-access)

```bash
godot --path .
```

- **Infinite Ride**: escalating neon parkour — launch ramps, lethal gaps, platforms, boost pads, flips, and landing surges.
- **Challenge Levels**: fixed stunt tracks with distance, flip, collection, time-trial, and no-crash goals.
- **Garage**: unlock vehicles, buy per-vehicle upgrades, and customize paint, Arc glow, and rims.
- **Currency**: Arc crystals earned from pickups, stunts, landing chains, distance, and first-time challenge clears.

### Controls

- Hold anywhere on the screen (or hold `Space`, `Up`, `W`, `Right`, or `D`): full throttle on the track, backflip spin in the air. Release in the air to ease the rotation and line up the landing.
- `R` = instant restart. `Esc` or the top-right pause icon = pause.
- After a crash, tap or press Space to retry.

## Architecture (Early Access)

- **Data-driven content** in `content/` (`vehicles.json`, `upgrades.json`, `levels.json`, `customization.json`, `feature_flags.json`).
- **Core autoloads** in `core/`: content registry, versioned saves with v1→v2→v3 migrations, feature flags, offline service seams, procedural audio.
- **Gameplay systems** in `systems/`: vehicle physics rig, parkour terrain generator, challenge loader, follow camera, upgrade and scoring math.
- **Scenes** in `scenes/`: menu flow, ride HUD, garage, highscores, settings.
- **Saves**: `user://arc_save.json` with `schema_version`, forward-only migrations, and `user://arc_save.bak.json` backups.

Upcoming cyber-pack vehicles and levels stay hidden while `upcoming_cyber_pack` is `false`.

## Tests

```bash
godot --headless --path . --scene res://tests/run_tests.tscn
godot --headless --path . --scene res://tests/instantiate_scenes.tscn
godot --headless --path . --scene res://tests/ride_smoke.tscn
godot --headless --path . --scene res://tests/physics_smoke.tscn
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

**Early Access playable** — Rider-style single-touch parkour, Challenge Levels, Garage, local highscores, and versioned saves.

## License

MIT — see [LICENSE](LICENSE).

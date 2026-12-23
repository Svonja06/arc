# Arc

A 2D physics-based motorcycle and car riding game built with **Godot 4** for offline **Android (APK)** and **browser (HTML5/WebGL)** play, inspired by *Rider* and *Hill Climb Racing*.

## Architecture (Early Access)

Arc is designed as an **Early Access** project so new vehicles, upgrades, tracks, and features can ship iteratively without breaking existing player saves:

- **Data-driven content**: Vehicles, upgrade trees, challenge levels, and customization options live in versioned JSON under `content/` paired with `assets/`, kept cleanly separated from core code.
- **Modular systems**: Core gameplay systems (2D physics, Arc economy, garage/progression, save management, UI) live in `core/`, `systems/`, and `scenes/`.
- **Versioned local saves**: Forward-only save schema migrations keep player progress compatible across Early Access releases.
- **Offline-first with clean seams**: Full gameplay and local highscores work completely offline, with clean boundaries for future content updates or optional online features.
- **Feature flags & unlock gates**: Incomplete or upcoming content is gated behind `content/feature_flags.json`.

## Planned Features

- **Infinite Ride Mode**: Endless procedural terrain with physics-based flips, momentum, and landing boosts.
- **Challenge Levels**: Data-driven fixed tracks with specific goals.
- **Arc Currency**: Energy crystal currency used for vehicle upgrades and unlocks.
- **Vehicles & Customization**: Multiple bikes and cars with customizable colors and parts.
- **Per-Vehicle Upgrades**: Engine power, suspension, tires, fuel/energy capacity, and air control.
- **Local Highscores**: Fully offline progress and highscores.

## Planned Repository Layout

```text
arc/
├── project.godot
├── core/                  # Core abstractions, registries, save manager & migrations
├── systems/               # Modular gameplay systems (physics, economy, garage, terrain)
├── scenes/                # Godot scenes (menus, HUD, vehicle rigs, track templates)
├── content/               # Data-driven JSON schemas & game content
│   ├── feature_flags.json
│   ├── vehicles/
│   ├── upgrades/
│   ├── levels/
│   └── customization/
├── assets/                # Sprites, audio, shaders, fonts
└── tests/                 # Automated tests for schemas, migrations, and game logic
```

## Targets

- **Engine**: Godot 4 (GDScript)
- **Exports**: Offline Android APK & HTML5/WebGL browser build

## Status

**Milestone 1 (Planning & Scaffold)** — Godot 4 Early Access architecture locked in; project scaffold and core save/data schemas up next.

## License

MIT — see [LICENSE](LICENSE).

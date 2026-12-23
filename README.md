# Arc

A Rider-inspired 2D neon arcade stunt game. Ride bikes and futuristic cars across handcrafted loops, cliffs, saws, and collapsing bridges. Built with **Vite + TypeScript + HTML5 Canvas** for instant browser play, and **Capacitor** for a tiny fully offline Android APK.

## Play

- **Browser:** [https://svonja06.github.io/arc/](https://svonja06.github.io/arc/)
- **Offline Android APK:** [https://github.com/Svonja06/arc/releases/tag/early-access](https://github.com/Svonja06/arc/releases/tag/early-access)

```bash
npm install
npm run dev
```

- **Infinite Ride** — escalating modular stunt chunks, Arc crystals, flips, and theme shifts every 25 points.
- **Challenge Levels** — 12 seeded tracks with finish, flip, loop, survive, score, and crystal goals.
- **Garage** — unlock Pulse, Viper, Apex, Nova, Volt Buggy, and Phantom; upgrade Engine, Grip, Air Spin, and Boost with Arc.
- **No fuel.** Hold to ride and flip. Release to coast and time obstacles.

### Controls

- Hold anywhere on the screen (or hold `Space`, `Up`, `W`, `Right`, or `D`): accelerate on the track, backflip in the air.
- Release in the air to brake the spin and line up the landing.
- `R` = instant retry. Pause and mute sit in the top-right HUD.
- After a crash, tap **RETRY**.

## Architecture (Early Access)

- **Content** in `src/content/` (`vehicles.json`, `upgrades.json`, `themes.json`, `challenges.json`, modular chunks).
- **Core** in `src/core/`: versioned `localStorage` saves (`schema_version: 1`) and feature flags.
- **Engine** in `src/engine/`: fixed-timestep arcade bike solver, chunk stitcher, camera, movers.
- **Render / UI / Audio** in `src/render/`, `src/ui/`, `src/audio/`.

## Tests

```bash
npm test
npm run build
```

Pushes and pull requests to `main` run Vitest and the Vite production build. Pushes to `main` also deploy GitHub Pages and publish a debug-signed offline APK to the rolling `early-access` release.

## Android

```bash
npm run build
npx cap sync android
cd android && ./gradlew assembleDebug
```

The web build uses relative base `'./'` so the same `dist/` works on GitHub Pages and inside the Capacitor WebView.

## License

MIT — see [LICENSE](LICENSE).

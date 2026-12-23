# Arc Export Guide

Arc ships as an offline **Web (HTML5/WebGL)** build and an offline **Android APK**. Both targets use Godot 4's `gl_compatibility` renderer so browsers and phones do not need SharedArrayBuffer or WebGL2.

## Prerequisites

- Godot 4.x editor binary on your `PATH` as `godot` (this project was verified with 4.8)
- Matching export templates installed for that editor version
- For Android: Android SDK, JDK 17, and a debug keystore configured in the Godot editor (Editor → Editor Settings → Export → Android)

`export_presets.cfg` is gitignored. Copy the template once:

```bash
cp export_presets.template.cfg export_presets.cfg
```

The Web preset disables thread support (`variant/thread_support=false`) so the build runs on static hosts and mobile browsers without extra isolation headers.

## One-command export

```bash
chmod +x tools/export.sh
./tools/export.sh
```

Outputs:

- Web: `builds/web/index.html` plus the matching `.js`, `.wasm`, and `.pck`
- Android: `builds/android/arc.apk`

Serve the Web build with any static file server, for example:

```bash
python3 -m http.server 8080 --directory builds/web
```

Then open `http://localhost:8080`.

## Manual export

```bash
godot --headless --path . --export-release "Web" builds/web/index.html
godot --headless --path . --export-release "Android" builds/android/arc.apk
```

## Play locally without exporting

```bash
godot --path .
```

Keyboard: Right / D / Up accelerate and pitch back; Left / A / Down brake and pitch forward; R restart; Esc pause.

Touch: on-screen **GAS** and **BRAKE / TILT** pedals.

## Tests

```bash
godot --headless --path . --scene res://tests/run_tests.tscn
godot --headless --path . --scene res://tests/instantiate_scenes.tscn
godot --headless --path . --scene res://tests/ride_smoke.tscn
```

## Continuous delivery

GitHub Actions (`.github/workflows/build-and-deploy.yml`) uses Godot 4.8 to:

- run the headless tests on every push and pull request to `main`
- publish the single-threaded Web build to [GitHub Pages](https://svonja06.github.io/arc/)
- attach `arc-early-access.apk` to the rolling [early-access](https://github.com/Svonja06/arc/releases/tag/early-access) prerelease
```

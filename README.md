# شهر مهرآوا — Shahr-e Mehrava

An original, Persian-language open-world driving and adventure game for Android, built with **Godot 4.4.1**
(GDScript, Mobile/Vulkan renderer with OpenGL fallback).

**This is a playable vertical slice, not a finished AAA title.** See [Known limitations](#known-limitations).

![street](docs/screenshots/shops.jpg)
![drive](docs/screenshots/drive.jpg)
![night](docs/screenshots/night.jpg)

> Screenshots are frames from the running game, rendered by Godot's Mobile renderer on a Linux machine
> with a software Vulkan driver (llvmpipe) at the High preset. They are **not** captured on a phone.

## Install the APK
1. Get `mehrava.apk` from the GitHub Actions artifact `mehrava-android-apk`, or from a Release.
2. On the phone allow *Install unknown apps* for your browser or file manager.
3. Open the APK. Requirements: 64-bit ARM (arm64-v8a), Android 7+ recommended, Vulkan preferred.

Each build without your own signing key is signed with a new temporary key. To install such a build over
an older one, uninstall the old one first (this deletes its saves). Add a permanent key (below) to avoid that.

## Controls
| Action | Touch | Keyboard (desktop) |
|---|---|---|
| Move / steer | left joystick (full tilt = run) | W A S D, Shift |
| Camera | drag on the right side | mouse drag |
| Enter / leave car | «سوار شدن» / «پیاده شدن» | F |
| Interact | «تعامل» | E |
| Gas, brake, handbrake, horn, lights | on-screen buttons | W, S, Space |
| Pause / phone | top buttons, Android back | Esc |

## Implemented features
* **City (~1 × 1 km, 196 chunks):** downtown glass towers, residential blocks with balconies, shop streets
  with Persian signs and billboards, industrial zone, park, gas stations, parking lots, coastal boulevard,
  beach, sea, lighthouse, mountain backdrop, walk-in furnished café.
* **Rendering:** PBR materials, interior-mapped windows, wet roads with puddles and ripples, rain, lightning,
  fog, clouds, stars, day/night, street-lamp light pools, headlights and brake lights, shadows.
* **Characters:** realistic Rocketbox avatars with motion-captured idle, walk, run and talk; blinking and
  jaw movement; pedestrians who step out of the way of fast cars (no violence).
* **Vehicles:** hero sports car plus sedan, hatchback, SUV, pickup and taxi traffic; grip-limited handling,
  handbrake drifting, wet-road grip loss, fuel, refuelling, repainting, roadside help, call-car service.
* **Gameplay:** 6-mission story, taxi fares, repeatable time trial, 30 collectible tiles, 7 achievements,
  money, traffic lights, mini-map, phone (map, missions, messages, vehicles, achievements).
* **Persian:** `fa` is the only and default locale; all UI text comes from `game/translations/strings.csv`;
  RTL layouts, Vazirmatn font, Persian digits.
* **Save system:** autosave plus 3 manual slots, corrupt-file rejection.
* **Performance:** time-sliced chunk streaming, far skyline proxies, per-material mesh batching, MultiMesh
  props, visibility ranges, occluders, pooled traffic and pedestrians, distance-based AI, threaded asset
  loading, ETC2/ASTC textures, Low/Medium/High/Ultra presets, render-scale and shadow settings.

## Project layout
```
game/                 Godot project (open game/project.godot)
  scripts/core        boot, loading screen, game flow
  scripts/world       layout, architecture, props, streaming, day/night + weather
  scripts/characters  player, camera, avatars, pedestrians
  scripts/vehicles    car physics, traffic, vehicle meshes
  scripts/missions    story data and mission system
  scripts/ui          HUD, touch controls, menus, phone, dialogue, mini-map
  scripts/autoload    settings/save/state, audio
  tests/              gameplay test suite and screenshot capture
  tools/              asset generators and build script
.github/workflows/android-build.yml
src/                  small Persian showcase web page (not part of the game)
```

## Build

### GitHub Actions
Push this repository to GitHub. The workflow runs on pushes to `main` and manually (*Run workflow*).
It installs Godot 4.4.1 and its templates (SHA-512 checked), Java 17 and the Android SDK, imports, runs the
tests, exports a release APK, verifies the signature and contents, and uploads it. To publish a Release,
run it manually with `release_tag` such as `v0.1.0`.

Optional repository secrets for a permanent signing key: `ANDROID_KEYSTORE_BASE64`,
`ANDROID_KEYSTORE_USER`, `ANDROID_KEYSTORE_PASSWORD`. Never commit the keystore.

```
keytool -genkeypair -keystore mehrava.keystore -alias mehrava -keyalg RSA -keysize 2048 -validity 10000
base64 -w0 mehrava.keystore
```

### Locally (Linux)
```
GODOT=/path/to/godot ANDROID_HOME=/path/to/sdk JAVA_HOME=/path/to/jdk17 bash game/tools/build_android.sh
```
Requires the Godot 4.4.1 export templates and Android build-tools 34.

### Tests only
```
cd game && godot --headless --import && godot --headless --fixed-fps 60 tests/test_runner.tscn
```

## What has and has not been verified
Verified: 66 automated checks (boot, menus, localisation coverage, walking and animation, dialogue, car
entry, acceleration, steering, braking, save/load, synthetic touch joystick, streaming, traffic, pedestrians,
weather, pickups, the whole story, taxi, refuelling); release APK export from a clean copy; APK signature,
package id and contents; the APK's packed assets booting without errors in desktop Godot.
The mission tests **teleport** between objectives, so route difficulty and time limits were not play-tested.

**Not verified:** running on a physical Android device or emulator (none was available), real frame rates,
touch feel, audio mix, and the GitHub Actions workflow on GitHub itself (its build script was run locally).

## Known limitations
* Visual quality is well below GTA 6 or any large-studio game: architecture is procedural and repetitive,
  terrain is flat, traffic cars are simpler than the hero car, reflections come from the sky only.
* Mobile renderer has no SSAO or screen-space reflections; occlusion is baked into vertex colour and textures.
* Heavy views reach about 500–700 draw calls and 700k triangles at High. Weak phones should use Low.
* Only the café can be entered; other interiors are simulated by the window shader.
* No entering/exiting car animation or visible driver; turning on foot has no dedicated clip.
* Traffic does not overtake or change lanes; highways differ only in lane markings and traffic speed.
* Pedestrians follow block loops and do not cross roads. No police or combat.
* Loading a save restarts the current mission step's timer and collected items.
* Persian text has no voice acting.

Asset licences: [ASSETS_LICENSES.md](ASSETS_LICENSES.md).

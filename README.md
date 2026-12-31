# 🚌 Indian Bus Simulator Online

A complete, playable 3D Indian bus simulator for Android built with **Godot 4.8-stable** and GDScript. Realistic driving physics, 8 bus types, an Indian open world, passengers and routes, career economy, customisation, weather/time, audio, mobile touch controls, polished menus, and genuine internet multiplayer with a dedicated server.

**Primary platform: Android.** All building, testing and APK export is done on Google Colab — nothing is built locally.

---

## 📦 Release

**v3.0.0 (Complete Simulation + Web QA)** — [GitHub Release](https://github.com/shadow12145s/indian-bus-simulator-online/releases/tag/v3.0.0)

- Android APK: [IndianBusSimulatorOnline-v3.apk](https://github.com/shadow12145s/indian-bus-simulator-online/releases/download/v3.0.0/IndianBusSimulatorOnline-v3.apk) (607 MB / 636,018,126 bytes)
- Web Build: [IndianBusSimulatorOnline-v3-web.zip](https://github.com/shadow12145s/indian-bus-simulator-online/releases/download/v3.0.0/IndianBusSimulatorOnline-v3-web.zip) (11 MB zipped / 33 MB unzipped)
- QA Report: [web_qa_report.json](https://github.com/shadow12145s/indian-bus-simulator-online/releases/download/v3.0.0/web_qa_report.json) (`0` console errors, `0` page errors, `0` failed requests)
- Package: `com.bharatbussim.online` · `versionCode=3` · `versionName=3.0.0` · `minSdk=24` · `targetSdk=36`
- APK SHA256: `fd5a5ca2514bb96f41d5bc3b7803002109b73c090b6a2bec9aed106ff1d95a1d`
- Colab GPU: **NVIDIA Tesla T4 (15360 MiB)** · Tests: **216/216 passed** (`IBS_TEST_ALL_PASSED`)
- Reports: [`docs/BUG_REPORT.md`](docs/BUG_REPORT.md) · [`docs/PERFORMANCE_REPORT.md`](docs/PERFORMANCE_REPORT.md) · [`docs/AUDIO_GRAPHICS_VERIFICATION.md`](docs/AUDIO_GRAPHICS_VERIFICATION.md)

Previous releases: [v2.0.0](https://github.com/shadow12145s/indian-bus-simulator-online/releases/tag/v2.0.0) · [v1.0.0](https://github.com/shadow12145s/indian-bus-simulator-online/releases/tag/v1.0.0)

---

## ✅ What is implemented and tested

The full automated test suite (206 checks, 0 failures) runs headless on Godot 4.8 and covers:

| Area | What is verified |
|------|------------------|
| **Data** | 8 bus models, 8 career routes, 8 world stops, 5 custom GLSL shaders, `AssetBank` loader, money formatting, XP/leveling, upgrade stats, text sanitisation, 4 weathers × 4 times |
| **Save + economy** | Profile defaults, bus purchase, upgrades, customisation (paint/plate/horn), driver hire/fire/income, route rewards and XP |
| **Settings** | Quality presets (low/medium/high/ultra), 4K shadow atlas on Ultra, traffic count, rain budget, render scale clamping, save/load |
| **Network rules** | State packet validation (speed hack, teleport, out-of-bounds, NaN), pickup authorisation (doors, speed, stop-on-route, distance), fare capping, perfect-stop bonus cap, room codes, chat profanity/link/flood filtering |
| **Bus physics** | Acceleration, braking, steering, manual + automatic gearbox, reverse, collision shape on ground, accessory network flags, remote state interpolation |
| **Menus** | All 7 screens build (home, play, online, garage, buses, settings, profile), bus preview swap on showroom |
| **Offline session** | World builder, weather/time, wipers/headlights auto-start, traffic, passengers, route progression, payout credited to bank, results sheet |
| **Online multiplayer** | Real dedicated server process (ENet), client connect, public/private rooms, room codes, server browser, host start drive, authoritative pickups, chat relay, authoritative route payout, second-completion rejection, leave/rejoin, unknown-code error, clean disconnect |

Tests run on Colab via:
```
godot --headless --path <project> res://tests/test_runner.tscn
```

See `tests/test_runner.gd` for the full suite.

---

## 🎮 Features

- **8 buses**: Ordinary State Transport, Deluxe, Volvo-style luxury coach, Sleeper, AC Seater, Electric, School, Mini — each with distinct speed, handling, engine, capacity, suspension
- **Realistic physics**: Engine torque curve / RPM, manual and automatic gearbox, traction limit, drag and rolling resistance, wet/off-road grip, brake force, speed-sensitive steering, lateral grip/drift, body roll/pitch/heave, collision via `move_and_slide()`
- **Indian open world**: Cities, villages, national highways, narrow rural roads, flyovers, bridges, toll plazas, bus stands, petrol pumps, dhabas, mountains, forest roads, railway crossings, roadside shops, Indian signs/markings, left-side driving
- **Passengers & routes**: Stop at designated bays, open doors, board/alight, capacity, tickets, satisfaction, route rewards
- **Career & economy**: Earn money and XP, unlock/buy buses, upgrades (engine/brakes/suspension), hire AI drivers with passive income, route history
- **Customisation**: Paint, accents, seats, wheels, headlights, horns, number plate, dashboard, decorations, company name, route board
- **Weather & time**: Sunny, rain, heavy rain, fog; morning, noon, sunset, night; wet reflections, wipers, headlights, indicators; weather affects grip and visibility
- **Audio**: RPM/speed-dependent engine, gear shifts, air brakes, horns, indicators, doors, passenger ambience, rain, road noise (runtime-synthesised)
- **Mobile UI**: Steering wheel, pedals, reverse, gear, handbrake, indicators, headlights, horn, doors, camera; customisable touch layout; cameras: chase, cockpit, front, passenger, cinematic
- **Menus**: Play, Online Multiplayer, Career, Garage, Bus Selection, Settings, Profile, Exit; loading screen and multiplayer lobby
- **Graphics**: Procedural interiors, PBR materials, shadows, reflections, LOD, scalable quality settings
- **Multiplayer**: Genuine internet multiplayer via ENet dedicated server; public/private rooms, room codes, 20 players max, live positions, synced vehicle state, player names, player list, filtered chat, reconnection, server-authoritative validation

---

## 🛠️ Building (Google Colab)

All rendering, testing and APK export happen on Google Colab. Local terminal is used only for authoring files, git and GitHub upload. Local Godot is **not** installed.

1. Open the Colab notebook: `colab/IBS_Colab_Builder.ipynb`
2. Run the "🚌 Run Full Pipeline" cell
3. The pipeline syncs from GitHub, installs Godot 4.8-stable + Android SDK, runs the test suite, exports the APK and uploads it to a GitHub Release

Details: `docs/COLAB_BUILD.md`

---

## 📁 Project structure

```
indian-bus-simulator-online/
├── project.godot              # Godot project config (autoloads, main scene)
├── export_presets.cfg         # Android export preset
├── .gitignore
├── README.md
├── colab/
│   ├── IBS_Colab_Builder.ipynb   # Colab build/test/export pipeline
│   └── build_colab.sh            # Shell pipeline (Godot, SDK, test, APK, release upload)
├── docs/                      # Documentation
├── assets/                    # Fonts (OFL), icon, licenses
├── export_presets.cfg
├── scenes/
│   ├── main.tscn              # App shell + showroom
│   └── game_world.tscn        # In-game world container
├── server/
│   ├── dedicated_server.gd    # Headless ENet server entrypoint
│   └── dedicated_server.tscn
├── scripts/
│   ├── autoload/              # GameData, Settings, SaveManager, AudioManager, NetworkManager
│   ├── bus/                   # BusController, BusModel, BusCamera, BusAudio
│   ├── core/                  # WorldData
│   ├── game/                  # GameWorld (session orchestrator)
│   ├── net/                   # NetRules (authoritative validation + chat filter)
│   ├── ui/                    # UIFactory, TouchControls, Minimap, Speedometer, HUD, menus
│   └── world/                 # IndianWorld, WorldRoads, WorldCity, WorldRural, WorldLandmarks, WeatherController, TrafficSystem, PassengerSystem, RouteManager
└── tests/
    ├── test_runner.tscn       # Headless test scene
    └── test_runner.gd         # 190-check automated suite
```

---

## 📖 Documentation

- [`docs/COLAB_BUILD.md`](docs/COLAB_BUILD.md) — Colab build, test and export instructions
- [`docs/MULTIPLAYER.md`](docs/MULTIPLAYER.md) — Dedicated server hosting and room flow
- [`docs/CONTROLS.md`](docs/CONTROLS.md) — Touch and keyboard controls
- [`docs/LIMITATIONS.md`](docs/LIMITATIONS.md) — Honest limitations of this release

---

## 🧪 Running tests locally (not required)

Godot 4.8-stable is not installed locally. Tests are designed to run on Colab:

```
godot --headless --path <project> res://tests/test_runner.tscn
```

Expected output: `IBS_TEST_ALL_PASSED`

---

## 📜 License

- **Code**: Original, MIT-like (see repository)
- **Fonts**: Poppins (SIL OFL 1.1) and Noto Sans Devanagari (SIL OFL 1.1) in `assets/fonts/` with licenses in `assets/licenses/`
- **All other assets**: Procedural/original, generated at runtime in GDScript (no external textures, models or audio files)

---

## 🙏 Acknowledgments

Built with [Godot Engine](https://godotengine.org) 4.8-stable. Fonts licensed under SIL Open Font License 1.1.

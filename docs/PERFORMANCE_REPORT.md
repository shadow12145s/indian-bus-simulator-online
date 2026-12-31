# Performance & Optimization Report — v3.0.0

Measured directly on **Google Colab (NVIDIA Tesla T4, 15,360 MiB VRAM, Driver 580.82.07)**.

## Measured Build, Bake & Test Metrics

| Stage | Measured Result |
|-------|----------------|
| **T4 GPU Asset Baker (`bake_assets_t4.py`)** | `446 MB` raw baked pack (`78× 2K PBR PNGs`, `8× 4K HDRI sky PNGs`, `48 kHz` stereo WAV SFX/ambiences/6× 3-min music) |
| **Godot 4.8 Test Suite (`test_runner.tscn`)** | `216 / 216` passed in `20.2 s` (`IBS_TEST_ALL_PASSED`) |
| **Web Export (`build/web/`)** | `33 MB` unzipped / `11 MB` zipped (`IndianBusSimulatorOnline-v3-web.zip`, excludes `assets/baked/` for fast web loading) |
| **Playwright Chromium Web QA (SwiftShader)** | `canvas: 1280×720`, `load_seconds: 106.22 s`, `console_errors: 0`, `page_errors: 0`, `failed_requests: 0` |
| **Android APK v3.0.0** | `607 MB` signed (`arm64-v8a` + `armeabi-v7a`, `minSdk=24`, `targetSdk=36`, v2/v3 verified) |

## Implemented Android Optimization Controls

- **4 Scalable Quality Presets** (`Low`, `Medium`, `High`, `Ultra`):
  - Draw distance: `165 m` / `240 m` / `330 m` / `480 m`
  - Traffic density: `6` / `10` / `14` / `20` vehicles
  - Rain particles: `160` / `320` / `520` / `850` (scaled by `rain_budget`)
  - Shadow atlas: `0` / `512` / `1024` / `2048` / `4096`
  - Toggleable: **Bloom**, **Wet Reflections**, **Volumetric Mist**, **Dynamic Day-Night Cycle**, **Render Scale (60–100%)**, and **Target FPS Cap (30 / 60 / 90 / 120)**.
- **Memory & Draw-Call Discipline**:
  - MultiMesh batching for road markings, city windows, trees, bushes, rocks, and railway sleepers.
  - ETC2/ASTC VRAM compression on world PBR textures (`import_etc2_astc=true`) to avoid Android GPU OOM; lossless reserved for skies and 4 hero road/stone normal maps.
  - `visibility_range_end` LOD culling on 3D world labels.
  - Web export strips `assets/baked/` so browser builds remain `11 MB` zipped and avoid WebAssembly memory exhaustion.
  - `anti_aliasing/quality/msaa_2d=0` removes unsupported GLES3 2D MSAA overhead/warnings.
- **On-Device Status**: Physical Android FPS/thermal benchmarks were not run in this environment; recommend `Medium` or `High` with 60 FPS cap for mid-range phones and `Ultra` for flagship devices.

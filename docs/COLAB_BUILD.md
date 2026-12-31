# Colab Build Pipeline

All Godot importing, automated testing and Android APK export happen on **Google Colab**. Nothing is built locally.

## Notebook

`colab/IBS_Colab_Builder.ipynb` — opened and run from Google Drive.

The "🚌 Run Full Pipeline" cell:
1. `git fetch` + `reset --hard origin/main` (or shallow clone)
2. Runs `colab/build_colab.sh`

## Pipeline steps (`build_colab.sh`)

| Step | What it does |
|------|--------------|
| **Godot 4.8-stable** | Downloads the Linux headless editor binary from godotengine.org, caches it under `/content/ibs-cache` |
| **Export templates** | Downloads the Godot 4.8 export templates `.tpz`, installs Android release/debug templates |
| **JDK 17 + Android SDK** | Installs OpenJDK 17, Android command-line tools, platform-tools, `platforms;android-36`, `build-tools;36.1.0` |
| **Editor settings** | Writes Android SDK / Java paths into Godot's `editor_settings-4.8.tres` |
| **Import** | `godot --headless --import --quit` (fails fast if any script fails to parse/compile) |
| **Pre-check** | 3-frame parse check to catch script errors before the suite |
| **Test suite** | `godot --headless res://tests/test_runner.tscn` — 190 checks, must all pass |
| **Export** | `godot --headless --export-release "Android" <apk>` — signed release APK |
| **Verify** | `aapt2 badging`, `apksigner verify`, `zipalign -c` |
| **Publish** | Uploads APK as a release asset to GitHub Release v1.0.0 via the GitHub REST API (requires `IBS_GH_TOKEN`) |

## Environment knobs

| Variable | Default | Purpose |
|----------|---------|---------|
| `IBS_ACTION` | `full` | `full` \| `test` \| `export` \| `setup` |
| `IBS_TEST_TIMEOUT` | `420` | Seconds for the test suite |
| `IBS_EXPORT_TIMEOUT` | `600` | Seconds for the APK export |
| `IBS_RELAY` | `1` | Stream live build log to ntfy |
| `IBS_NTFY_TOPIC` | `ibs-colab-7f3a9c2e` | ntfy topic for build notifications |
| `IBS_GH_TOKEN` | *(unset)* | GitHub token for release asset upload (set in Colab Python env before running) |
| `IBS_RELEASE_ID` | `505153706` | GitHub release ID to upload the asset to |

## Required on Colab

- Godot 4.8-stable binary + Android export templates
- JDK 17 + Android SDK (platform 36, build-tools 36.1.0)
- A release keystore is generated at `/content/ibs-release.keystore` (alias `ibsrelease`, pass `ibs-colab-2026`)

## Release upload

The pipeline uploads the APK as a release asset to the existing GitHub Release `v1.0.0`:

```
https://uploads.github.com/repos/shadow12145s/indian-bus-simulator-online/releases/<id>/assets?name=IndianBusSimulatorOnline.apk
```

Set `IBS_GH_TOKEN` in the Colab Python backend (`os.environ["IBS_GH_TOKEN"] = "..."`) before running the pipeline cell.

## Notifications

All pipeline notifications go to ntfy topic `ibs-colab-7f3a9c2e`:
- `IBS ARTIFACT READY` — APK URL + SHA256 + size
- `IBS PIPELINE DONE` — success/failure status
- `IBS live ...` — live build log chunks (while running)

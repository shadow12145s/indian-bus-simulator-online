# Honest Limitations

This is the **v2.0.0 T4 GPU HD Edition** release. The following features are **not** implemented or are simplified:

## World & graphics

- **Baked 2K/4K textures & audio, procedural geometry**: All 3D meshes (buses, buildings, trees, props) remain procedural Godot primitives. v2.0.0 adds a Colab T4 GPU-baked **446 MB** HD pack (`19× 2K PBR texture sets`, `8× 4K HDRI-style sky panoramas`, `48 kHz stereo SFX/ambiences`, and `6× 3-minute original Indian-inspired music tracks`) plus custom GL Compatibility GLSL shaders (`wet_road`, `water_planar`, `volumetric_mist`, `foliage_wind`, `bus_paint`).
- **No external imported 3D `.glb`/`.gltf` models** — geometry is built in GDScript.
- **Limited colliders**: Colliders exist for city buildings, landmark structures (flyover piers, toll booths, railway station, ghat pillars, plaza gantry) and a world ground plane. Most roadside objects have no collision.
- **No interior detail beyond basic procedural**: Seats, dashboard and steering wheel are simple boxes/materials; no fully modelled cabin.
- **Simplified LOD**: Distance culling (`visibility_range_end`) is applied to 3D labels and scalable settings control draw distance (165/240/330/480 m), traffic (6/10/14/20), rain (160/320/520/850), shadow atlas (0/512/1024/2048/4096), bloom, reflections and volumetric mist.
- **Compatibility renderer** (`gl_compatibility`) is used for maximum Android device support; reflections on rivers and wet road puddles are Fresnel/procedural rather than full-scene planar camera render targets.
- **No baked global illumination / SSAO** (GL Compatibility limitation).

## Gameplay

- **No AI traffic physics**: Traffic vehicles are lightweight non-physics models that follow the highway loop; they nudge the bus on proximity but do not have their own physics simulation.
- **No AI drivers actually driving**: Hired drivers provide passive income only; they do not autonomously drive routes.
- **Single-player offline career** is fully functional; online mode supports up to 20 players per room but all players must be connected simultaneously.
- **No persistent online world state**: Rooms are session-based; when the last player leaves, the room is gone.
- **No bus breakdowns, fuel consumption, or traffic fines**.
- **No weather radar or advanced weather transitions** — weather is set per-session and changes are instant or interpolated.

## Multiplayer

- **No central matchmaking/lobby server**: Players connect directly to a host's IP:port. Room codes identify rooms on that specific host.
- **No NAT traversal / relay**: Hosts must be reachable directly (port forwarding required for public internet play).
- **20 players max per room** (ENet limit).
- **No voice chat** — text chat only, server-filtered.
- **Server-authoritative but client-predicted**: Movement is client-authoritative between validation ticks; the server corrects implausible states but there is no full rollback/netcode.

## Platform

- **Android only** as a build target. Windows/Linux/macOS desktop builds are not configured (the project runs on desktop for testing but is not exported).
- **ARM64 + ARMv7** APK only (no x86).
- **No Google Play integration** — no achievements, leaderboards or IAP.

## Technical

- **GDScript only** — no GDExtensions, C# or C++ modules.
- **CPUParticles3D** for rain (GPUParticles avoided on Compatibility renderer).
- **Audio is runtime-synthesised** (AudioStreamWAV generated in GDScript) — no external audio files.
- **Save file** is `user://savegame.cfg` (Godot ConfigFile) — no cloud save.
- **Settings** only reload keys present in `Settings.DEFAULTS`; extra keys set at runtime persist in-memory but are not reloaded next launch.

## Testing

- **206 automated checks pass** headless on Godot 4.8-stable on Google Colab (Tesla T4 runtime).
- No device testing on physical Android hardware — APK is built, signed (v2/v3) and `zipalign` verified, but not installed/run on a real device.
- Multiplayer tested only on localhost (client + dedicated server on the same Colab machine).

## Release

- APK is signed with a release/test keystore generated in Colab (`ibs-release.keystore`, alias `ibsrelease`) — not a Google Play production signing key.
- v2.0.0 APK: `IndianBusSimulatorOnline-v2.apk` — **606 MB** (`635,349,140` bytes), SHA256: `56ed8b87bd3fd04e894bd927b1fec42b597b3c042d6759687aa91fee60635e66`.

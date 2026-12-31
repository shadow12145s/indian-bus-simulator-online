# Honest Limitations

This is a work-in-progress release. The following features are **not** implemented or are simplified in v1.0.0:

## World & graphics

- **No external assets**: All visuals are procedural (GDScript primitives, boxes, capsules, StandardMaterial3D PBR). There are no custom bus models, building models, or terrain meshes beyond what the builders generate programmatically.
- **Limited colliders**: Colliders exist for city buildings, landmark structures (flyover piers, toll booths, railway station) and a world ground plane. Roads, buildings outside the city grid and most roadside objects have no collision — the bus can drive off-road visually.
- **No interior detail beyond basic procedural**: Seats, dashboard and steering wheel are simple boxes/textures; no fully modelled cabin.
- **No LOD or occlusion culling** beyond Godot's defaults; quality settings adjust traffic count, rain particles and render scale.
- **No dynamic shadows from moving objects** beyond Godot's compatibility-renderer defaults.
- **Compatibility renderer** (`gl_compatibility`) is used for Android compatibility; some PBR effects are approximate.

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

- 190 automated checks pass headless on Godot 4.8.
- No device testing on physical Android hardware — APK is built and signed but not installed/run on a real device.
- Multiplayer tested only on localhost (client + server on the same Colab machine).

## Release

- APK is signed with a debug/test keystore (`ibs-release.keystore`, alias `ibsrelease`) — not a production Play Store signing key.
- The release description SHA256 may reference an earlier build; the actual attached APK SHA256 is `58e0962f5e695a0b2884d32d4b2ed5ce3f07ec627b077dc63e50498391e1c2a8`.

# Audio & Graphics Verification Report — v3.0.0

## Audio Verification (Automated Godot 4.8 Tests)

- **Audio Buses Configured**: `Master`, `Engine`, `SFX`, `Music`, `Ambience` (individual volume sliders in Settings, saved to `user://settings.cfg`).
- **HD Baked 48 kHz 16-bit Stereo WAV Pack (Android APK)**:
  - Vehicle: `engine_diesel_hd.wav`, `engine_electric_hd.wav`, `road_asphalt_hd.wav`, `wind_highway_hd.wav`, `rain_light_hd.wav`, `rain_monsoon_hd.wav`, `air_brake_hd.wav`, `door_pneumatic_hd.wav`, `horn_dual_hd.wav`, `horn_air_hd.wav`, `horn_musical_hd.wav`, `horn_electric_hd.wav`, `thunder_roll.wav`.
  - 6 Location/Weather Ambiences (90 s seamless loops): `ambience_highway`, `ambience_city`, `ambience_village`, `ambience_forest`, `ambience_monsoon`, `ambience_night`.
  - 6 Original Indian-Inspired Music Tracks (180 s stereo loops): `highway_sunrise`, `monsoon_mood`, `night_drive`, `village_morning`, `city_express_theme`, `ghat_serenity`.
- **v3.0 Procedural Streams Verified in `test_runner.gd`**:
  - `engine_start` (crank startup), `engine_stop` (shutdown spool-down), `wiper_swish`, `stop_announce` (3-note terminal chime on stop completion), `turbo_whine` (RPM-linked diesel turbo hiss).
- **3D Positional Audio**: Nearby AI traffic vehicles emit distance-attenuated `AudioStreamPlayer3D` horns (`max_distance = 48.0`).
- **Note**: Headless tests verify stream generation, loading, bus routing, and zero errors; subjective loudness/mix balance should be tuned after listening on physical Android speakers/headphones.

## Graphics Verification

- **Renderer**: `gl_compatibility` (GLES3 / WebGL2), `msaa_3d=1`, `msaa_2d=0` (confirmed 0 console errors in Playwright Chromium).
- **5 Custom GLSL Shaders Verified Present & Parse-Clean**:
  1. `shaders/wet_road.gdshader` — PBR asphalt + rain puddle Fresnel sky reflections
  2. `shaders/water_planar.gdshader` — animated river waves, Fresnel reflection, foam & rain ripples
  3. `shaders/volumetric_mist.gdshader` — drifting forest/river/hilltop mist sheets
  4. `shaders/foliage_wind.gdshader` — vertex wind-sway for forest canopies
  5. `shaders/bus_paint.gdshader` — metallic flake clearcoat automotive shader (paired with baked orange-peel normal on `BusModel`)
- **Atmosphere & VFX**:
  - `5` weathers (`sunny`, `cloudy`, `rain`, `heavy_rain`, `fog`) × `6` times of day (`sunrise`, `morning`, `noon`, `evening`, `sunset`, `night`).
  - `8× 4K` equirectangular sky panoramas (`PanoramaSkyMaterial`) with procedural fallback.
  - Particles (`CPUParticles3D`, GL Compatibility safe): rain volume, ground rain splashes, tire rain spray, off-road dust plume, diesel exhaust smoke, collision spark bursts.
  - ACES tonemapping (`High`/`Ultra`), Filmic (`Low`/`Medium`), soft bloom/glow, color grading adjustment.
- **Browser WebGL Screenshots Captured (Playwright Chromium)**: `qa_01_loading.png`, `qa_02_menu.png`, `qa_03_interactive.png` (`1280×720`, `0` console errors, `0` page errors, `0` failed requests).

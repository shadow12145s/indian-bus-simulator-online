# Controls

## Touch (Android)

A full-screen custom-drawn multi-touch overlay is drawn by `TouchControls`. It is shown when `Settings.show_touch` is enabled and can be scaled and positioned (steer on left/right).

| Control | Action |
|---------|--------|
| Steering wheel (left or right side) | Steer left/right |
| Throttle pedal | Accelerate |
| Brake pedal | Brake |
| Handbrake toggle | Parking brake |
| Reverse toggle | Engage reverse gear |
| Gear up / down | Manual shift (ignored on automatic buses) |
| Indicators L / R / Hazard | Turn signals |
| Headlights toggle | Low beam on/off |
| Horn (hold) | Air horn / electric horn |
| Doors toggle | Open/close passenger doors |
| Wipers toggle | Windshield wipers |
| Camera cycle | Chase → Cockpit → Front → Passenger → Cinematic |

Cameras:
- **Chase** — behind and above the bus
- **Cockpit** — inside, driver's view
- **Front** — looking forward from the front
- **Passenger** — side view near the door
- **Cinematic** — smooth external tracking

## Keyboard (desktop testing)

| Key | Action |
|-----|--------|
| W / Up | Accelerate |
| S / Down | Brake |
| A / Left | Steer left |
| D / Right | Steer right |
| Space | Handbrake |
| R | Reverse |
| G / Shift+G | Gear up / down |
| I | Indicators left |
| O | Indicators right |
| H | Hazard lights |
| L | Headlights |
| D (doors) | Doors open/close |
| W (wipers) | Wipers on/off |
| C | Cycle camera |
| Esc | Pause menu |
| Enter | Confirm / chat submit |

The touch overlay and keyboard input are merged at 60 Hz in `GameWorld`.

## Customisation

In Settings you can adjust:
- Touch overlay scale and opacity
- Steer side (left/right)
- Steer sensitivity
- Gear mode default
- Camera mode
- Quality (low/medium/high), render scale, shadows, rain budget

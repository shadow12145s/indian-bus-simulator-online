# Multiplayer — Dedicated Server

Indian Bus Simulator Online uses **genuine internet multiplayer** with a dedicated ENet server. There are no local bots pretending to be other players.

## Architecture

- A single ENet server runs headless (`server/dedicated_server.gd` + `server/dedicated_server.tscn`)
- The server logic lives inside the `NetworkManager` autoload
- Each client simulates its own bus locally; the server validates movement, pickups, chat and route rewards authoritatively
- Logical rooms on the server; up to 20 drivers per room, 80 rooms max

## Room flow

1. **Connect** — player enters host:port and connects over ENet
2. **Browse or host** — view the public room list, join by room code, or create a public/private room
3. **Lobby** — players see each other, set readiness, host configures route/weather/time
4. **Start drive** — host presses START DRIVE (only when all non-host players are ready); server moves the room to `driving` state
5. **In-game** — local bus is controlled by the player; remote buses appear with nameplates and interpolated positions; state is streamed at 10 Hz
6. **Pickups** — client requests a pickup; server validates (doors open, stationary, in bay, on route, stop not already served twice)
7. **Route completion** — client submits a result; server recomputes the payout authoritatively and accepts or rejects
8. **Leave / disconnect** — room state is cleaned up; the room disappears from the browser list when the host leaves

## Server-authoritative validation

The server (`NetRules`) validates every client packet:

- **State**: finite values, within world bounds, speed within plausible limits, no teleport jumps between packets
- **Pickups**: doors open, speed below limit, at the correct stop, stop is on the room route, max 2 pickups per stop
- **Route rewards**: fares capped by passengers carried, perfect-stop bonus capped by stop count, satisfaction bounded — payout recomputed server-side
- **Chat**: profanity masked, links removed, character floods damped, length limited
- **Room codes**: 6-character alphanumeric, case-normalised
- **Player names**: markup stripped, length limited

## Reconnection

- Stable player `uid` (not ENet peer_id)
- Reconnect token in lobby info, 90-second grace window
- Violation counter (`MAX_STATE_VIOLATIONS = 30`) — excessive invalid states kick the player
- Chat rate limit: 5 messages per 6 seconds

## Running the dedicated server

```
godot --headless --path <project> res://server/dedicated_server.tscn -- --port=7777 --exit-after=SECONDS
```

Prints `IBS_DEDICATED_SERVER_READY port=… godot=4.8-stable` when ready.

The test suite spawns a real dedicated server process on port 7791 and runs a full client session against it (room creation, pickups, chat, route completion, private rooms, unknown-code error, clean disconnect).

## Honest note

This is a listen-server-style architecture where one Godot process acts as the dedicated server and all clients connect to it. It is not a matchmaking service with a central lobby server — players connect directly to a host's IP:port or share a room code.

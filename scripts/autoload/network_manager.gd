extends Node
## Real online multiplayer: ENet client + authoritative dedicated-server logic.
## The same autoload runs on every game client and on the headless dedicated server.
## Clients talk to the server through RPCs on /root/NetworkManager; the server keeps
## rooms, validates every state packet/pickup/reward and relays state at 10 Hz.

signal connected_to_server()
signal connection_failed(reason: String)
signal disconnected_from_server(reason: String)
signal rooms_updated(rooms: Array)
signal room_joined(info: Dictionary)
signal room_left(reason: String)
signal lobby_updated(info: Dictionary)
signal player_joined(player: Dictionary)
signal player_left(player_id: int)
signal player_state(player_id: int, state: PackedFloat32Array)
signal chat_received(entry: Dictionary)
signal server_error(code: String, message: String)
signal reconnecting(attempt: int)
signal reconnected()
signal kicked(reason: String)
signal pickup_result(stop_id: String, ok: bool, reason: String)
signal route_result(result: Dictionary)
signal latency_updated(ms: int)

enum Mode { OFFLINE, CONNECTING, CLIENT }

const MAX_ROOMS := 80
const MAX_CHAT_BURST := 5
const CHAT_WINDOW_MS := 6000
const RECONNECT_GRACE_SEC := 90.0
const STATE_MIN_INTERVAL_MS := 55
const MAX_STATE_VIOLATIONS := 30
const MAX_CLIENT_PACKET_SIZE := 512

var mode: int = Mode.OFFLINE
var room_info: Dictionary = {}
var my_player_id: int = -1
var last_error: String = ""
var latency_ms: int = 0
var servers_rooms: Array = []
var server_address: String = ""
var server_port: int = 0

# Client reconnect state
var _reconnect_token: String = ""
var _intentional_leave: bool = true
var _reconnect_attempts: int = 0
var _reconnect_pending: bool = false
var _reconnect_wait: float = 0.0
var _was_in_room: bool = false
var _ping_sent_ms: int = 0
var _ping_timer: float = 0.0

# Server state
var _is_server: bool = false
var _server_port: int = 7777
var _rooms: Dictionary = {}
var _peers: Dictionary = {}          # peer_id -> {uid, room, name, token, chat_times, last_state_time, ...}
var _tokens: Dictionary = {}         # reconnect token -> {uid, room, player, expires}
var _next_uid: int = 1
var _rng := RandomNumberGenerator.new()
var _rooms_dirty: bool = false
var _rooms_broadcast_timer: float = 0.0
var _client_state_seq: int = 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = int(Time.get_unix_time_from_system()) ^ 0x51F15EED
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

# ===========================================================================
# Client API
# ===========================================================================

func profile_payload() -> Dictionary:
	return {
		"name": NetRules.sanitize_name(SaveManager.player_name()),
		"company": NetRules.sanitize_name(str(SaveManager.profile.get("company_name", "Bharat Yatra")), "Bharat Yatra"),
		"bus_id": SaveManager.selected_bus_id(),
	}

func connect_to_server(host: String, port: int = GameData.DEFAULT_PORT) -> void:
	if _is_server:
		return
	close_peer()
	server_address = host.strip_edges()
	server_port = port
	last_error = ""
	_intentional_leave = false
	_reconnect_attempts = 0
	_was_in_room = false
	room_info = {}
	my_player_id = -1
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(server_address, port)
	if err != OK:
		mode = Mode.OFFLINE
		last_error = "Could not reach address (error %d)." % err
		connection_failed.emit(last_error)
		return
	multiplayer.multiplayer_peer = peer
	mode = Mode.CONNECTING

func disconnect_from_server() -> void:
	_intentional_leave = true
	_was_in_room = false
	_reconnect_token = ""
	room_info = {}
	my_player_id = -1
	close_peer()
	mode = Mode.OFFLINE
	servers_rooms = []

func close_peer() -> void:
	if multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		# Closing a client peer cleanly; server shutdown is handled in stop_server().
		if not _is_server:
			multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()

func is_connected_to_server() -> bool:
	return mode == Mode.CLIENT or mode == Mode.CONNECTING

func in_room() -> bool:
	return mode == Mode.CLIENT and not room_info.is_empty()

func is_host() -> bool:
	if room_info.is_empty():
		return false
	return int(room_info.get("host_id", -1)) == my_player_id

func current_room_state() -> String:
	return str(room_info.get("state", "lobby"))

func request_rooms() -> void:
	if mode == Mode.CLIENT:
		_rpc_request_rooms.rpc_id(1)

func create_room(room_name: String, is_public: bool, route_id: String, weather: String, time_id: String) -> void:
	if mode != Mode.CLIENT:
		server_error.emit("not_connected", "Connect to a server first.")
		return
	_rpc_create_room.rpc_id(1, room_name, is_public, route_id, weather, time_id)

func join_room(code: String) -> void:
	if mode != Mode.CLIENT:
		server_error.emit("not_connected", "Connect to a server first.")
		return
	_rpc_join_room.rpc_id(1, code)

func leave_room() -> void:
	if mode == Mode.CLIENT and not room_info.is_empty():
		_rpc_leave_room.rpc_id(1)
	room_info = {}
	my_player_id = -1
	_was_in_room = false

func send_chat(text: String) -> void:
	if mode == Mode.CLIENT and not room_info.is_empty():
		_rpc_chat.rpc_id(1, text)

func set_ready(ready: bool) -> void:
	if mode == Mode.CLIENT and not room_info.is_empty():
		_rpc_set_ready.rpc_id(1, ready)

func start_game() -> void:
	if mode == Mode.CLIENT and not room_info.is_empty():
		_rpc_start_game.rpc_id(1)

func send_state(state: PackedFloat32Array) -> void:
	if mode != Mode.CLIENT or room_info.is_empty() or str(room_info.get("state", "lobby")) != "driving":
		return
	_client_state_seq += 1
	_rpc_state.rpc_id(1, state, _client_state_seq)

func request_pickup(stop_id: String) -> void:
	if mode == Mode.CLIENT and not room_info.is_empty():
		_rpc_pickup.rpc_id(1, stop_id)

func submit_route_result(result: Dictionary) -> void:
	if mode == Mode.CLIENT and not room_info.is_empty():
		_rpc_route_complete.rpc_id(1, result)

func send_ping() -> void:
	if mode == Mode.CLIENT:
		_ping_sent_ms = Time.get_ticks_msec()
		_rpc_ping.rpc_id(1, _ping_sent_ms)

# ===========================================================================
# Server lifecycle + helpers
# ===========================================================================

func start_server(port: int = GameData.DEFAULT_PORT) -> bool:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, 64)
	if err != OK:
		push_error("Failed to start dedicated server on port %d (error %d)" % [port, err])
		return false
	multiplayer.multiplayer_peer = peer
	_is_server = true
	_server_port = port
	mode = Mode.OFFLINE
	_reconnect_attempts = 0
	return true

func stop_server() -> void:
	if _is_server:
		if multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
			multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_is_server = false
	_rooms.clear()
	_peers.clear()
	_tokens.clear()

func server_port() -> int:
	return _server_port

func room_count() -> int:
	return _rooms.size()

func _now() -> float:
	return Time.get_ticks_msec() / 1000.0

func _send(peer_id: int, method: String, args: Array = []) -> void:
	if peer_id <= 0:
		return
	var all_args: Array = [peer_id, method]
	all_args.append_array(args)
	callv("rpc_id", all_args)

func _send_reliable(peer_id: int, method: String, a1: Variant = null, a2: Variant = null, a3: Variant = null) -> void:
	match method:
		"_rpc_rooms_list": _rpc_rooms_list.rpc_id(peer_id, a1)
		"_rpc_room_joined": _rpc_room_joined.rpc_id(peer_id, a1)
		"_rpc_room_left": _rpc_room_left.rpc_id(peer_id, a1)
		"_rpc_player_joined": _rpc_player_joined.rpc_id(peer_id, a1)
		"_rpc_player_left": _rpc_player_left.rpc_id(peer_id, a1)
		"_rpc_lobby": _rpc_lobby.rpc_id(peer_id, a1)
		"_rpc_chat_message": _rpc_chat_message.rpc_id(peer_id, a1)
		"_rpc_server_error": _rpc_server_error.rpc_id(peer_id, a1, a2)
		"_rpc_pong": _rpc_pong.rpc_id(peer_id, a1)
		"_rpc_pickup_result": _rpc_pickup_result.rpc_id(peer_id, a1, a2, a3)
		"_rpc_route_result": _rpc_route_result.rpc_id(peer_id, a1)
		"_rpc_kicked": _rpc_kicked.rpc_id(peer_id, a1)
		_:
			push_error("Unknown server RPC " + method)

func _peer_uid(peer_id: int) -> int:
	var p: Dictionary = _peers.get(peer_id, {})
	return int(p.get("uid", -1))

func _error(peer_id: int, code: String, msg: String) -> void:
	_send_reliable(peer_id, "_rpc_server_error", code, msg)

func _rooms_public_list() -> Array:
	var out: Array = []
	for code in _rooms:
		var r: Dictionary = _rooms[code]
		if not bool(r["is_public"]):
			continue
		var host_name := ""
		var players: Array = []
		for uid in r["players"]:
			var p: Dictionary = r["players"][uid]
			if int(uid) == int(r["host_uid"]):
				host_name = str(p["name"])
		out.append({
			"code": code, "name": r["name"], "host": host_name, "players": (r["players"] as Dictionary).size(),
			"max_players": r["max_players"], "route_id": r["route_id"], "weather": r["weather"],
			"time": r["time"], "state": r["state"],
		})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["players"]) > int(b["players"]))
	return out

func _broadcast_rooms() -> void:
	_rooms_dirty = false
	_rooms_broadcast_timer = 0.0
	var list := _rooms_public_list()
	for pid in _peers:
		if str(_peers[pid].get("room", "")) == "":
			_send_reliable(int(pid), "_rpc_rooms_list", list)

func _mark_rooms_dirty() -> void:
	_rooms_dirty = true

func _lobby_info(room: Dictionary, for_uid: int, token: String = "") -> Dictionary:
	var players: Array = []
	var host_uid := int(room["host_uid"])
	for uid in room["players"]:
		var p: Dictionary = room["players"][uid]
		players.append({
			"id": int(p["id"]), "name": p["name"], "company": p["company"], "bus_id": p["bus_id"],
			"ready": bool(p.get("ready", false)), "is_host": int(p["id"]) == host_uid,
		})
	players.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["id"]) < int(b["id"]))
	return {
		"code": room["code"], "name": room["name"], "is_public": bool(room["is_public"]),
		"route_id": room["route_id"], "weather": room["weather"], "time": room["time"],
		"host_id": host_uid, "state": room["state"], "seed": room["seed"],
		"you": for_uid, "max_players": room["max_players"], "players": players, "token": token,
	}

func _broadcast_lobby(room: Dictionary) -> void:
	for pid in _peers:
		if str(_peers[pid].get("room", "")) == str(room["code"]):
			_send_reliable(int(pid), "_rpc_lobby", _lobby_info(room, int(_peers[pid]["uid"]), str(_peers[pid].get("token", ""))))

func _broadcast_chat(room: Dictionary, entry: Dictionary) -> void:
	for pid in _peers:
		if str(_peers[pid].get("room", "")) == str(room["code"]):
			_send_reliable(int(pid), "_rpc_chat_message", entry)

func _system_chat(room: Dictionary, text: String) -> void:
	_broadcast_chat(room, {"system": true, "text": text, "time": int(Time.get_unix_time_from_system()), "uid": 0, "from": ""})

func _new_peer_record(peer_id: int) -> Dictionary:
	var uid := _next_uid
	_next_uid += 1
	var rec := {
		"uid": uid, "room": "", "name": "Driver", "company": "Bharat Yatra", "bus_id": "ordinary",
		"token": "", "chat_times": [], "violations": 0, "last_state": PackedFloat32Array(),
		"last_state_time": 0.0, "last_state_seq": -1, "last_chat": "", "joined_at": _now(),
	}
	_peers[peer_id] = rec
	return rec

func _make_token() -> String:
	var alphabet := "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789"
	var t := ""
	for i in range(24):
		t += alphabet[_rng.randi_range(0, alphabet.length() - 1)]
	return t

# ===========================================================================
# Incoming RPCs on the server
# ===========================================================================

@rpc("any_peer", "call_remote", "reliable")
func _rpc_hello(profile: Dictionary) -> void:
	if not _is_server:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if not _peers.has(peer_id):
		_new_peer_record(peer_id)
	var rec: Dictionary = _peers[peer_id]
	rec["name"] = NetRules.sanitize_name(str(profile.get("name", "Driver")))
	rec["company"] = NetRules.sanitize_name(str(profile.get("company", "Bharat Yatra")), "Bharat Yatra")
	var bus_id := str(profile.get("bus_id", "ordinary"))
	rec["bus_id"] = bus_id if GameData.BUSES.has(bus_id) else "ordinary"

@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_rooms() -> void:
	if not _is_server:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if not _peers.has(peer_id):
		_new_peer_record(peer_id)
	_send_reliable(peer_id, "_rpc_rooms_list", _rooms_public_list())

@rpc("any_peer", "call_remote", "reliable")
func _rpc_create_room(room_name: String, is_public: bool, route_id: String, weather: String, time_id: String) -> void:
	if not _is_server:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if not _peers.has(peer_id):
		_new_peer_record(peer_id)
	var rec: Dictionary = _peers[peer_id]
	if str(rec.get("room", "")) != "":
		_error(peer_id, "already_in_room", "Leave your current room first.")
		return
	if _rooms.size() >= MAX_ROOMS:
		_error(peer_id, "server_full", "Server has too many rooms right now.")
		return
	if not GameData.ROUTES.has(route_id):
		_error(peer_id, "bad_route", "Unknown route.")
		return
	if not GameData.WEATHERS.has(weather):
		weather = "sunny"
	if not GameData.TIMES.has(time_id):
		time_id = "morning"
	var clean_name := NetRules.sanitize_room_name(room_name)
	var code := NetRules.generate_code(_rng, _rooms)
	while _tokens.has(code):
		code = NetRules.generate_code(_rng, _rooms)
	var uid := int(rec["uid"])
	var player := {
		"id": uid, "name": rec["name"], "company": rec["company"], "bus_id": rec["bus_id"],
		"ready": false, "state": PackedFloat32Array(), "has_state": false, "pickups": {},
		"completed": false, "last_complete_time": -1000.0,
	}
	var room := {
		"code": code, "name": clean_name, "is_public": bool(is_public), "route_id": route_id,
		"weather": weather, "time": time_id, "max_players": GameData.MAX_PLAYERS,
		"host_uid": uid, "state": "lobby", "created": _now(), "seed": _rng.randi(),
		"players": {uid: player},
	}
	_rooms[code] = room
	rec["room"] = code
	rec["violations"] = 0
	var token := _make_token()
	rec["token"] = token
	_send_reliable(peer_id, "_rpc_room_joined", _lobby_info(room, uid, token))
	_send_reliable(peer_id, "_rpc_chat_message", {"system": true, "text": "%s created the room." % rec["name"], "time": int(Time.get_unix_time_from_system()), "uid": 0, "from": ""})
	_mark_rooms_dirty()

@rpc("any_peer", "call_remote", "reliable")
func _rpc_join_room(code: String) -> void:
	if not _is_server:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if not _peers.has(peer_id):
		_new_peer_record(peer_id)
	var rec: Dictionary = _peers[peer_id]
	if str(rec.get("room", "")) != "":
		_error(peer_id, "already_in_room", "Leave your current room first.")
		return
	var clean := NetRules.sanitize_code(code)
	if not _rooms.has(clean):
		_error(peer_id, "no_room", "Room code not found. Check the code and try again.")
		return
	var room: Dictionary = _rooms[clean]
	if (room["players"] as Dictionary).size() >= int(room["max_players"]):
		_error(peer_id, "room_full", "This room is full (20/20).")
		return
	var uid := int(rec["uid"])
	var player := {
		"id": uid, "name": rec["name"], "company": rec["company"], "bus_id": rec["bus_id"],
		"ready": false, "state": PackedFloat32Array(), "has_state": false, "pickups": {},
		"completed": false, "last_complete_time": -1000.0,
	}
	room["players"][uid] = player
	rec["room"] = clean
	rec["violations"] = 0
	var token := _make_token()
	rec["token"] = token
	_send_reliable(peer_id, "_rpc_room_joined", _lobby_info(room, uid, token))
	for pid in _peers:
		if int(pid) != peer_id and str(_peers[pid].get("room", "")) == clean:
			_send_reliable(int(pid), "_rpc_player_joined", {"id": uid, "name": rec["name"], "company": rec["company"], "bus_id": rec["bus_id"], "ready": false})
	_system_chat(room, "%s joined the room." % rec["name"])
	_broadcast_lobby(room)
	_mark_rooms_dirty()

func _remove_peer_from_room(peer_id: int, keep_token: bool) -> void:
	if not _peers.has(peer_id):
		return
	var rec: Dictionary = _peers[peer_id]
	var code := str(rec.get("room", ""))
	if code == "" or not _rooms.has(code):
		rec["room"] = ""
		rec["token"] = ""
		return
	var room: Dictionary = _rooms[code]
	var uid := int(rec["uid"])
	var player: Dictionary = (room["players"] as Dictionary).get(uid, {})
	room["players"].erase(uid)
	if keep_token and not player.is_empty():
		var token := str(rec.get("token", ""))
		if token != "":
			_tokens[token] = {"uid": uid, "room": code, "player": player, "expires": _now() + RECONNECT_GRACE_SEC}
	if (room["players"] as Dictionary).is_empty():
		_rooms.erase(code)
	else:
		# Promote a new host if needed.
		if int(room["host_uid"]) == uid:
			var new_host := 0
			for pid in _peers:
				if str(_peers[pid].get("room", "")) == code:
					new_host = int(_peers[pid]["uid"])
					break
			if new_host == 0:
				for puid in room["players"]:
					new_host = int(puid)
					break
			room["host_uid"] = new_host
			for puid in room["players"]:
				if int(puid) == new_host:
					room["players"][puid]["ready"] = true
		_broadcast_lobby(room)
		_system_chat(room, "%s left the room." % str(rec.get("name", "A player")))
		for pid in _peers:
			if str(_peers[pid].get("room", "")) == code:
				_send_reliable(int(pid), "_rpc_player_left", uid)
	rec["room"] = ""
	if not keep_token:
		rec["token"] = ""
	_mark_rooms_dirty()

@rpc("any_peer", "call_remote", "reliable")
func _rpc_leave_room() -> void:
	if not _is_server:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	_remove_peer_from_room(peer_id, false)
	_send_reliable(peer_id, "_rpc_room_left", "left")

@rpc("any_peer", "call_remote", "reliable")
func _rpc_chat(text: String) -> void:
	if not _is_server:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if not _peers.has(peer_id):
		return
	var rec: Dictionary = _peers[peer_id]
	var code := str(rec.get("room", ""))
	if code == "" or not _rooms.has(code):
		return
	if text.length() > 600:
		return
	var now_ms := Time.get_ticks_msec()
	var times: Array = rec.get("chat_times", [])
	var kept: Array = []
	for t in times:
		if now_ms - int(t) < CHAT_WINDOW_MS:
			kept.append(int(t))
	if kept.size() >= MAX_CHAT_BURST:
		_error(peer_id, "chat_slow", "You are sending messages too fast. Wait a moment.")
		return
	var clean := NetRules.sanitize_chat(text)
	if clean.strip_edges() == "":
		return
	if clean == str(rec.get("last_chat", "")):
		_error(peer_id, "chat_repeat", "Please don't repeat the same message.")
		return
	kept.append(now_ms)
	rec["chat_times"] = kept
	rec["last_chat"] = clean
	var room: Dictionary = _rooms[code]
	_broadcast_chat(room, {"system": false, "from": rec["name"], "uid": int(rec["uid"]), "text": clean, "time": int(Time.get_unix_time_from_system())})

@rpc("any_peer", "call_remote", "reliable")
func _rpc_set_ready(ready: bool) -> void:
	if not _is_server:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if not _peers.has(peer_id):
		return
	var rec: Dictionary = _peers[peer_id]
	var code := str(rec.get("room", ""))
	if code == "" or not _rooms.has(code):
		return
	var room: Dictionary = _rooms[code]
	if str(room["state"]) != "lobby":
		return
	var uid := int(rec["uid"])
	if not (room["players"] as Dictionary).has(uid):
		return
	room["players"][uid]["ready"] = bool(ready)
	_broadcast_lobby(room)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_start_game() -> void:
	if not _is_server:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if not _peers.has(peer_id):
		return
	var rec: Dictionary = _peers[peer_id]
	var code := str(rec.get("room", ""))
	if code == "" or not _rooms.has(code):
		return
	var room: Dictionary = _rooms[code]
	if int(room["host_uid"]) != int(rec["uid"]):
		_error(peer_id, "not_host", "Only the room host can start the route.")
		return
	if str(room["state"]) == "driving":
		return
	for uid in room["players"]:
		var p: Dictionary = room["players"][uid]
		if int(uid) != int(room["host_uid"]) and not bool(p.get("ready", false)):
			_error(peer_id, "not_ready", "%s is not ready yet." % str(p["name"]))
			return
	room["state"] = "driving"
	_broadcast_lobby(room)
	_system_chat(room, "Route started! Drive safely and follow the route marker.")
	_mark_rooms_dirty()

@rpc("any_peer", "call_remote", "unreliable")
func _rpc_state(state: PackedFloat32Array, seq: int) -> void:
	if not _is_server:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if not _peers.has(peer_id):
		return
	var rec: Dictionary = _peers[peer_id]
	var code := str(rec.get("room", ""))
	if code == "" or not _rooms.has(code):
		return
	var room: Dictionary = _rooms[code]
	if str(room["state"]) != "driving":
		return
	var uid := int(rec["uid"])
	if not (room["players"] as Dictionary).has(uid):
		return
	var now := _now()
	var prev: PackedFloat32Array = rec.get("last_state", PackedFloat32Array())
	var has_prev := prev.size() >= NetRules.STATE_SIZE
	var dt := now - float(rec.get("last_state_time", now))
	var pdata: Dictionary = room["players"][uid]
	var bus_spec: Dictionary = GameData.get_bus(str(pdata.get("bus_id", "ordinary")))
	# Allow upgraded engine top speed, but cap at a hard ceiling.
	var max_kph: float = minf(float(bus_spec["top_speed_kph"]) * 1.2, 150.0)
	if state.size() >= NetRules.STATE_SIZE:
		max_kph = minf(max_kph, float(bus_spec["top_speed_kph"]) * float(GameData.UPGRADE_EFFECTS["engine"]["top_speed"][GameData.MAX_UPGRADE_LEVEL]) + 2.0)
	var check := NetRules.validate_state(state, prev, dt, max_kph, WorldData.WORLD_BOUNDS, has_prev)
	if not bool(check["ok"]):
		rec["violations"] = int(rec.get("violations", 0)) + 1
		if int(rec["violations"]) >= MAX_STATE_VIOLATIONS:
			_remove_peer_from_room(peer_id, false)
			_send_reliable(peer_id, "_rpc_kicked", "Removed for invalid vehicle movement.")
		return
	rec["last_state"] = state
	rec["last_state_time"] = now
	rec["last_state_seq"] = seq
	pdata["state"] = state
	pdata["has_state"] = true
	for pid in _peers:
		if int(pid) != peer_id and str(_peers[pid].get("room", "")) == code:
			_rpc_player_state.rpc_id(int(pid), uid, state)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_pickup(stop_id: String) -> void:
	if not _is_server:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	var fail_reason := ""
	var ok := false
	if _peers.has(peer_id):
		var rec: Dictionary = _peers[peer_id]
		var code := str(rec.get("room", ""))
		if code != "" and _rooms.has(code):
			var room: Dictionary = _rooms[code]
			var uid := int(rec["uid"])
			if str(room["state"]) == "driving" and (room["players"] as Dictionary).has(uid):
				var pdata: Dictionary = room["players"][uid]
				var check := NetRules.validate_pickup(pdata.get("state", PackedFloat32Array()), stop_id, str(room["route_id"]), bool(pdata.get("has_state", false)))
				ok = bool(check["ok"])
				fail_reason = str(check["reason"])
				if ok:
					var pickups: Dictionary = pdata.get("pickups", {})
					var used := int(pickups.get(stop_id, 0))
					if used >= 2:
						ok = false
						fail_reason = "stop_already_served"
					else:
						pickups[stop_id] = used + 1
						pdata["pickups"] = pickups
			else:
				fail_reason = "not_driving"
		else:
			fail_reason = "not_in_room"
	else:
		fail_reason = "unknown_peer"
	_send_reliable(peer_id, "_rpc_pickup_result", stop_id, ok, fail_reason)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_route_complete(result: Dictionary) -> void:
	if not _is_server:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if not _peers.has(peer_id):
		return
	var rec: Dictionary = _peers[peer_id]
	var code := str(rec.get("room", ""))
	var reject := ""
	if code == "" or not _rooms.has(code):
		reject = "not_in_room"
	else:
		var room: Dictionary = _rooms[code]
		var uid := int(rec["uid"])
		if str(room["state"]) != "driving":
			reject = "not_driving"
		elif str(result.get("route_id", "")) != str(room["route_id"]):
			reject = "wrong_route"
		elif not (room["players"] as Dictionary).has(uid):
			reject = "unknown_player"
		else:
			var pdata: Dictionary = room["players"][uid]
			var now := _now()
			if bool(pdata.get("completed", false)):
				reject = "already_completed"
			elif now - float(pdata.get("last_complete_time", -1000.0)) < 30.0:
				reject = "too_fast"
			elif not bool(pdata.get("has_state", false)):
				reject = "no_vehicle_state"
			elif not NetRules.route_completion_valid(str(room["route_id"]), result):
				reject = "invalid_result"
			else:
				var reward := NetRules.authoritative_route_reward(str(room["route_id"]), result)
				pdata["completed"] = true
				pdata["last_complete_time"] = now
				var payload := reward.duplicate(true)
				payload["ok"] = true
				payload["route_id"] = str(room["route_id"])
				payload["passengers"] = int(result.get("passengers", 0))
				payload["satisfaction"] = clampf(float(result.get("satisfaction", 0.0)), 0.0, 100.0)
				payload["perfect_stops"] = int(result.get("perfect_stops", 0))
				payload["distance_km"] = clampf(float(result.get("distance_km", 0.0)), 0.0, 200.0)
				payload["collisions"] = clampi(int(result.get("collisions", 0)), 0, 9999)
				_send_reliable(peer_id, "_rpc_route_result", payload)
				return
	_send_reliable(peer_id, "_rpc_route_result", {"ok": false, "reason": reject})

@rpc("any_peer", "call_remote", "reliable")
func _rpc_resume_session(token: String, profile: Dictionary) -> void:
	if not _is_server:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if not _peers.has(peer_id):
		_new_peer_record(peer_id)
	var rec: Dictionary = _peers[peer_id]
	rec["name"] = NetRules.sanitize_name(str(profile.get("name", rec["name"])))
	if not _tokens.has(token):
		_error(peer_id, "resume_failed", "Session expired. Rejoin the room with its code.")
		return
	var tk: Dictionary = _tokens[token]
	if float(tk.get("expires", 0.0)) < _now() or not _rooms.has(str(tk["room"])):
		_tokens.erase(token)
		_error(peer_id, "resume_failed", "Session expired. Rejoin the room with its code.")
		return
	var room: Dictionary = _rooms[str(tk["room"])]
	var uid := int(tk["uid"])
	if (room["players"] as Dictionary).size() >= int(room["max_players"]):
		_error(peer_id, "room_full", "Room is full; could not reconnect.")
		return
	_tokens.erase(token)
	# If the old peer is somehow still mapped, detach it.
	for old_pid in _peers:
		if int(old_pid) != peer_id and int(_peers[old_pid].get("uid", -1)) == uid:
			_peers[old_pid]["room"] = ""
	if str(rec.get("room", "")) != "" and str(rec["room"]) != str(room["code"]):
		_remove_peer_from_room(peer_id, false)
		return
	var player: Dictionary = tk["player"]
	player["name"] = rec["name"]
	player["company"] = rec["company"]
	player["bus_id"] = rec["bus_id"]
	player["has_state"] = false
	room["players"][uid] = player
	rec["room"] = str(room["code"])
	rec["violations"] = 0
	rec["token"] = token
	var new_token := _make_token()
	rec["token"] = new_token
	_send_reliable(peer_id, "_rpc_room_joined", _lobby_info(room, uid, new_token))
	_send_reliable(peer_id, "_rpc_chat_message", {"system": true, "text": "Reconnected as %s." % rec["name"], "time": int(Time.get_unix_time_from_system()), "uid": 0, "from": ""})
	for pid in _peers:
		if int(pid) != peer_id and str(_peers[pid].get("room", "")) == str(room["code"]):
			_send_reliable(int(pid), "_rpc_player_joined", {"id": uid, "name": rec["name"], "company": rec["company"], "bus_id": rec["bus_id"], "ready": bool(player.get("ready", false))})
	_system_chat(room, "%s reconnected." % rec["name"])
	_broadcast_lobby(room)
	_mark_rooms_dirty()

@rpc("any_peer", "call_remote", "reliable")
func _rpc_ping(client_ms: int) -> void:
	if not _is_server:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	_send_reliable(peer_id, "_rpc_pong", client_ms)

# ===========================================================================
# Peer lifecycle on the server
# ===========================================================================

func _on_peer_connected(peer_id: int) -> void:
	if not _is_server:
		return
	if not _peers.has(peer_id):
		_new_peer_record(peer_id)

func _on_peer_disconnected(peer_id: int) -> void:
	if _is_server:
		if _peers.has(peer_id):
			_remove_peer_from_room(peer_id, true)
			_peers.erase(peer_id)
		return
	# Client side
	if _intentional_leave or _reconnect_pending:
		return
	# Unexpected disconnect: attempt reconnect if we were in a room.
	if _was_in_room and _reconnect_token != "" and _reconnect_attempts < 4:
		_schedule_reconnect()
	else:
		_finish_disconnect("Connection to server lost.")

func _schedule_reconnect() -> void:
	_reconnect_attempts += 1
	if _reconnect_attempts > 4:
		_finish_disconnect("Connection to server lost.")
		return
	reconnecting.emit(_reconnect_attempts)
	_reconnect_pending = true
	_reconnect_wait = 1.4
	close_peer_raw()
	mode = Mode.CONNECTING

func close_peer_raw() -> void:
	if multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()

func _try_reconnect_now() -> void:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(server_address, server_port)
	if err != OK:
		_schedule_reconnect()
		return
	multiplayer.multiplayer_peer = peer
	mode = Mode.CONNECTING

func _on_connected_to_server() -> void:
	if _is_server:
		return
	mode = Mode.CLIENT
	_reconnect_pending = false
	if _was_in_room and _reconnect_token != "":
		_rpc_resume_session.rpc_id(1, _reconnect_token, profile_payload())
		_rpc_hello.rpc_id(1, profile_payload())
		return
	connected_to_server.emit()
	_rpc_hello.rpc_id(1, profile_payload())
	_rpc_request_rooms.rpc_id(1)
	_ping_timer = 0.0

func _on_connection_failed() -> void:
	if _is_server or _reconnect_pending or _intentional_leave:
		return
	if _was_in_room and _reconnect_token != "" and _reconnect_attempts < 4:
		_schedule_reconnect()
		return
	_finish_disconnect("Could not connect to the server.")

func _on_server_disconnected() -> void:
	if _is_server or _reconnect_pending or _intentional_leave:
		return
	if _was_in_room and _reconnect_token != "" and _reconnect_attempts < 4:
		_schedule_reconnect()
		return
	_finish_disconnect("Server closed the connection.")

func _finish_disconnect(reason: String) -> void:
	var was_connecting := mode == Mode.CONNECTING
	var had_room := not room_info.is_empty()
	mode = Mode.OFFLINE
	room_info = {}
	my_player_id = -1
	_was_in_room = false
	_reconnect_token = ""
	_reconnect_attempts = 0
	_reconnect_pending = false
	servers_rooms = []
	close_peer_raw()
	if was_connecting or had_room or not _intentional_leave:
		last_error = reason
		connection_failed.emit(reason)
	disconnected_from_server.emit(reason)

# ===========================================================================
# RPC handlers on the client (called by the server)
# ===========================================================================

@rpc("authority", "call_remote", "reliable")
func _rpc_rooms_list(rooms: Array) -> void:
	if _is_server:
		return
	servers_rooms = rooms
	rooms_updated.emit(rooms)

@rpc("authority", "call_remote", "reliable")
func _rpc_room_joined(info: Dictionary) -> void:
	if _is_server:
		return
	room_info = info.duplicate(true)
	my_player_id = int(info.get("you", -1))
	if str(info.get("token", "")) != "":
		_reconnect_token = str(info["token"])
	_was_in_room = true
	var was_resume := _reconnect_attempts > 0
	_reconnect_attempts = 0
	_reconnect_pending = false
	room_joined.emit(room_info)
	if was_resume:
		reconnected.emit()

@rpc("authority", "call_remote", "reliable")
func _rpc_lobby(info: Dictionary) -> void:
	if _is_server:
		return
	if room_info.is_empty():
		return
	var merged := info.duplicate(true)
	merged["you"] = my_player_id
	if str(info.get("token", "")) != "":
		_reconnect_token = str(info["token"])
	room_info = merged
	lobby_updated.emit(room_info)

@rpc("authority", "call_remote", "reliable")
func _rpc_player_joined(player: Dictionary) -> void:
	if _is_server:
		return
	var players: Array = room_info.get("players", [])
	var pid := int(player.get("id", -1))
	var found := false
	for p in players:
		if int(p.get("id", -1)) == pid:
			found = true
	if not found:
		players.append(player)
		room_info["players"] = players
	player_joined.emit(player)

@rpc("authority", "call_remote", "reliable")
func _rpc_player_left(uid: int) -> void:
	if _is_server:
		return
	var players: Array = room_info.get("players", [])
	for i in range(players.size()):
		if int(players[i].get("id", -1)) == uid:
			players.remove_at(i)
			break
	room_info["players"] = players
	player_left.emit(uid)

@rpc("authority", "call_remote", "unreliable")
func _rpc_player_state(uid: int, state: PackedFloat32Array) -> void:
	if _is_server:
		return
	player_state.emit(uid, state)

@rpc("authority", "call_remote", "reliable")
func _rpc_chat_message(entry: Dictionary) -> void:
	if _is_server:
		return
	chat_received.emit(entry)

@rpc("authority", "call_remote", "reliable")
func _rpc_room_left(reason: String) -> void:
	if _is_server:
		return
	room_info = {}
	my_player_id = -1
	_was_in_room = false
	room_left.emit(reason)

@rpc("authority", "call_remote", "reliable")
func _rpc_server_error(code: String, message: String) -> void:
	if _is_server:
		return
	last_error = message
	server_error.emit(code, message)
	if code in ["resume_failed", "room_full", "bad_session"] and _was_in_room and room_info.is_empty() and mode == Mode.CLIENT:
		_intentional_leave = true
		_finish_disconnect(message)
		_intentional_leave = false

@rpc("authority", "call_remote", "reliable")
func _rpc_pickup_result(stop_id: String, ok: bool, reason: String) -> void:
	if _is_server:
		return
	pickup_result.emit(stop_id, ok, reason)

@rpc("authority", "call_remote", "reliable")
func _rpc_route_result(result: Dictionary) -> void:
	if _is_server:
		return
	route_result.emit(result)

@rpc("authority", "call_remote", "reliable")
func _rpc_kicked(reason: String) -> void:
	if _is_server:
		return
	kicked.emit(reason)
	_intentional_leave = true
	_finish_disconnect(reason)

@rpc("authority", "call_remote", "reliable")
func _rpc_pong(client_ms: int) -> void:
	if _is_server:
		return
	latency_ms = maxi(0, Time.get_ticks_msec() - client_ms)
	latency_updated.emit(latency_ms)

# ===========================================================================
# Per-frame maintenance
# ===========================================================================

func _process(delta: float) -> void:
	if _is_server:
		_rooms_broadcast_timer += delta
		if _rooms_dirty and _rooms_broadcast_timer >= 0.35:
			_broadcast_rooms()
		# Expire reconnect tokens and clean stale peers.
		var now := _now()
		var expired: Array = []
		for token in _tokens:
			if float(_tokens[token].get("expires", 0.0)) < now:
				expired.append(token)
		for token in expired:
			_tokens.erase(token)
		for pid in _peers.keys():
			if now - float(_peers[pid].get("joined_at", now)) > 6.0 and str(_peers[pid].get("room", "")) == "" and (multiplayer.multiplayer_peer as ENetMultiplayerPeer).get_peer(pid) == null:
				_peers.erase(pid)
		return
	if _reconnect_pending and not _intentional_leave:
		_reconnect_wait -= delta
		if _reconnect_wait <= 0.0:
			_reconnect_pending = false
			_try_reconnect_now()
		return
	if mode == Mode.CLIENT:
		_ping_timer += delta
		if _ping_timer >= 3.0:
			_ping_timer = 0.0
			send_ping()

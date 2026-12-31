class_name NetRules
extends RefCounted
## Shared, engine-independent validation + text filtering used by both the dedicated
## server (authority) and clients (early feedback). Contains no networking code.

const STATE_SIZE := 13
const STATE_X := 0
const STATE_Y := 1
const STATE_Z := 2
const STATE_QX := 3
const STATE_QY := 4
const STATE_QZ := 5
const STATE_QW := 6
const STATE_SPEED := 7
const STATE_STEER := 8
const STATE_RPM := 9
const STATE_FLAGS := 10
const STATE_WHEEL := 11
const STATE_GEAR := 12

const FLAG_DOORS := 1
const FLAG_HEADLIGHTS := 2
const FLAG_IND_LEFT := 4
const FLAG_IND_RIGHT := 8
const FLAG_BRAKING := 16
const FLAG_HORN := 32
const FLAG_REVERSE := 64
const FLAG_HAZARD := 128
const FLAG_WIPERS := 256

const MAX_CHAT_LEN := 120
const MAX_ROOM_NAME := 28
const MAX_STATE_SPEED_SLACK := 5.0
const PICKUP_RADIUS := 12.0
const PICKUP_MAX_SPEED := 1.6
const CODE_ALPHABET := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"

const PROFANITY := [
	"fuck", "fucker", "motherfucker", "shit", "bitch", "asshole", "bastard", "dick", "pussy", "slut", "whore",
	"madarchod", "behenchod", "bhenchod", "bhosdi", "bhosdike", "chutiya", "chutiye", "gandu", "harami", "kamine",
	"kamina", "randi", "raand", "lund", "lauda", "gashti", "kanjar", "jhatu", "tatti", "sex", "porn", "nude", "xxx",
]
const MASKED_DOMAINS := ["http://", "https://", "www.", ".com", ".in", ".xyz", ".net", ".org"]

static func valid_room_code(code: String) -> bool:
	if code.length() < 4 or code.length() > 8:
		return false
	for i in range(code.length()):
		var c := code.unicode_at(i)
		if not ((c >= 48 and c <= 57) or (c >= 65 and c <= 90)):
			return false
	return true

static func sanitize_code(raw: String) -> String:
	var s := raw.strip_edges().to_upper().replace(" ", "").replace("-", "")
	var out := ""
	for i in range(s.length()):
		var c := s.unicode_at(i)
		if (c >= 48 and c <= 57) or (c >= 65 and c <= 90):
			out += char(c)
		if out.length() >= 8:
			break
	return out

static func generate_code(rng: RandomNumberGenerator, existing: Dictionary) -> String:
	for attempt in range(64):
		var code := ""
		for i in range(6):
			code += CODE_ALPHABET[rng.randi_range(0, CODE_ALPHABET.length() - 1)]
		if not existing.has(code):
			return code
	return "R" + str(rng.randi() % 100000)

static func strip_control(raw: String) -> String:
	var out := ""
	for i in range(raw.length()):
		var c := raw.unicode_at(i)
		if c == 10 or c == 9:
			out += " "
		elif c >= 32 and c != 127:
			out += char(c)
	return out

static func collapse_spaces(raw: String) -> String:
	var s := raw.strip_edges()
	while s.find("  ") != -1:
		s = s.replace("  ", " ")
	return s

static func sanitize_name(raw: String, fallback: String = "Driver") -> String:
	## Player/company names: letters, digits, spaces and a few safe punctuation marks only.
	var src := strip_control(raw)
	var out := ""
	for i in range(src.length()):
		var ch := src[i]
		var c := src.unicode_at(i)
		var is_letter := (c >= 65 and c <= 90) or (c >= 97 and c <= 122)
		var is_digit := c >= 48 and c <= 57
		var is_dev := c >= 0x0900 and c <= 0x097F
		if is_letter or is_digit or is_dev or ch == " " or ch == "." or ch == "_" or ch == "-":
			out += ch
	out = collapse_spaces(out)
	if out.length() > 18:
		out = out.substr(0, 18).strip_edges()
	if out.length() < 2:
		out = fallback
	return out

static func sanitize_room_name(raw: String) -> String:
	var s := strip_control(raw)
	for bad in ["[", "]", "{", "}", "<", ">", "\\", "\"", "|", "~", "`"]:
		s = s.replace(bad, "")
	s = collapse_spaces(s)
	if s.length() > MAX_ROOM_NAME:
		s = s.substr(0, MAX_ROOM_NAME).strip_edges()
	if s.length() < 2:
		s = "Highway Room"
	return s

static func sanitize_chat(raw: String) -> String:
	## Aggressive but safe chat filter: control chars stripped, whitespace collapsed,
	## links broken, abuse masked, repeated-character spam damped and length capped.
	var s := strip_control(raw)
	s = s.replace("\r", " ").replace("\n", " ")
	s = collapse_spaces(s)
	if s.length() > MAX_CHAT_LEN:
		s = s.substr(0, MAX_CHAT_LEN).strip_edges()
	var lower := s.to_lower()
	for dom in MASKED_DOMAINS:
		var idx := lower.find(dom)
		while idx != -1:
			var end_idx: int = idx + dom.length()
			# Extend to the rest of the token so a link can't be pasted after a fake prefix.
			while end_idx < s.length() and s[end_idx] != " ":
				end_idx += 1
			s = s.substr(0, idx) + "[link removed]" + s.substr(end_idx)
			lower = s.to_lower()
			idx = lower.find(dom)
	# Dampen character floods (e.g. "aaaaaaa" or "!!!!!!").
	var damped := ""
	var run_char := ""
	var run_len := 0
	for i in range(s.length()):
		var ch := s[i]
		if ch == run_char and ch != " ":
			run_len += 1
			if run_len <= 3:
				damped += ch
		else:
			run_char = ch
			run_len = 1
			damped += ch
	s = damped
	# Mask profanity (longest first so "motherfucker" doesn't leave a suffix).
	var words := PROFANITY.duplicate()
	words.sort_custom(func(a, b): return a.length() > b.length())
	lower = s.to_lower()
	for w in words:
		var idx2 := lower.find(w)
		var guard := 0
		while idx2 != -1 and guard < 12:
			var masked: String = w.substr(0, 1)
			for k in range(w.length() - 1):
				masked += "*"
			s = s.substr(0, idx2) + masked + s.substr(idx2 + w.length())
			lower = s.to_lower()
			idx2 = lower.find(w, idx2 + masked.length())
			guard += 1
	return collapse_spaces(s)

# ---------------------------------------------------------------------------
# Packed bus state helpers
# ---------------------------------------------------------------------------

static func pack_state(origin: Vector3, quat: Quaternion, speed: float, steer: float, rpm: float, flags: int, wheel_spin: float, gear: int) -> PackedFloat32Array:
	var s := PackedFloat32Array()
	s.resize(STATE_SIZE)
	s[STATE_X] = origin.x
	s[STATE_Y] = origin.y
	s[STATE_Z] = origin.z
	s[STATE_QX] = quat.x
	s[STATE_QY] = quat.y
	s[STATE_QZ] = quat.z
	s[STATE_QW] = quat.w
	s[STATE_SPEED] = speed
	s[STATE_STEER] = steer
	s[STATE_RPM] = rpm
	s[STATE_FLAGS] = float(flags)
	s[STATE_WHEEL] = wheel_spin
	s[STATE_GEAR] = float(gear)
	return s

static func unpack_position(state: PackedFloat32Array) -> Vector3:
	if state.size() < STATE_SIZE:
		return Vector3.ZERO
	return Vector3(state[STATE_X], state[STATE_Y], state[STATE_Z])

static func unpack_quat(state: PackedFloat32Array) -> Quaternion:
	if state.size() < STATE_SIZE:
		return Quaternion.IDENTITY
	return Quaternion(state[STATE_QX], state[STATE_QY], state[STATE_QZ], state[STATE_QW]).normalized()

static func validate_state(state: PackedFloat32Array, prev: PackedFloat32Array, dt: float, max_speed_kph: float, bounds: Rect2 = WorldData.WORLD_BOUNDS, has_prev: bool = true) -> Dictionary:
	if state.size() < STATE_SIZE:
		return {"ok": false, "reason": "bad_size"}
	for i in range(STATE_SIZE):
		if not is_finite(state[i]):
			return {"ok": false, "reason": "not_finite"}
	var x := state[STATE_X]
	var y := state[STATE_Y]
	var z := state[STATE_Z]
	if x < bounds.position.x - 25.0 or x > bounds.position.x + bounds.size.x + 25.0 or z < bounds.position.y - 25.0 or z > bounds.position.y + bounds.size.y + 25.0:
		return {"ok": false, "reason": "out_of_bounds"}
	if y < -2.0 or y > 32.0:
		return {"ok": false, "reason": "bad_height"}
	var qlen := sqrt(state[STATE_QX] * state[STATE_QX] + state[STATE_QY] * state[STATE_QY] + state[STATE_QZ] * state[STATE_QZ] + state[STATE_QW] * state[STATE_QW])
	if qlen < 0.6 or qlen > 1.4:
		return {"ok": false, "reason": "bad_rotation"}
	var max_speed := float(max_speed_kph) / 3.6 + MAX_STATE_SPEED_SLACK
	if absf(state[STATE_SPEED]) > max_speed:
		return {"ok": false, "reason": "speed_hack"}
	if has_prev and prev.size() >= STATE_SIZE:
		var safe_dt: float = clampf(dt, 0.0, 2.0)
		var dx := x - prev[STATE_X]
		var dz := z - prev[STATE_Z]
		var moved := sqrt(dx * dx + dz * dz)
		var allowed := max_speed * safe_dt * 1.85 + 3.0
		if moved > allowed:
			return {"ok": false, "reason": "teleport"}
		if absf(y - prev[STATE_Y]) > 9.0:
			return {"ok": false, "reason": "vertical_jump"}
	return {"ok": true, "reason": ""}

static func validate_pickup(state: PackedFloat32Array, stop_id: String, route_id: String, has_state: bool) -> Dictionary:
	if not has_state or state.size() < STATE_SIZE:
		return {"ok": false, "reason": "no_vehicle_state"}
	var route := GameData.get_route(route_id)
	if not (route["stops"] as Array).has(stop_id):
		return {"ok": false, "reason": "stop_not_on_route"}
	if not WorldData.STOPS.has(stop_id):
		return {"ok": false, "reason": "unknown_stop"}
	if absf(state[STATE_SPEED]) > PICKUP_MAX_SPEED:
		return {"ok": false, "reason": "bus_moving"}
	var flags := int(state[STATE_FLAGS])
	if (flags & FLAG_DOORS) == 0:
		return {"ok": false, "reason": "doors_closed"}
	var stop_pos: Vector3 = WorldData.STOPS[stop_id]["lane"]
	var dx := state[STATE_X] - stop_pos.x
	var dz := state[STATE_Z] - stop_pos.z
	if sqrt(dx * dx + dz * dz) > PICKUP_RADIUS:
		return {"ok": false, "reason": "too_far_from_stop"}
	return {"ok": true, "reason": ""}

static func authoritative_route_reward(route_id: String, result: Dictionary) -> Dictionary:
	## Server-side reward computation. Never trusts a client-sent payout total.
	var route := GameData.get_route(route_id)
	var base: int = int(route["reward"])
	var base_fare: int = int(route["base_fare"])
	var passengers: int = clampi(int(result.get("passengers", 0)), 0, 4000)
	var fares_claimed: int = maxi(0, int(result.get("fares", 0)))
	var fares_cap: int = passengers * int(round(float(base_fare) * 2.2))
	var fares: int = mini(fares_claimed, fares_cap)
	var sat: float = clampf(float(result.get("satisfaction", 0.0)), 0.0, 100.0)
	var sat_bonus: int = int(round(float(base) * 0.25 * (sat / 100.0)))
	var perfect: int = clampi(int(result.get("perfect_stops", 0)), 0, int((route["stops"] as Array).size()))
	var perfect_bonus: int = perfect * 750
	var total: int = base + fares + sat_bonus + perfect_bonus
	return {"base": base, "fares": fares, "satisfaction_bonus": sat_bonus, "perfect_bonus": perfect_bonus, "total": total, "xp": 150 + int(round(sat * 2.0)) + perfect * 25}

static func route_completion_valid(route_id: String, result: Dictionary) -> bool:
	## Basic anti-cheat sanity limits for a route completion claim.
	if not GameData.ROUTES.has(route_id):
		return false
	var route := GameData.get_route(route_id)
	if int(result.get("passengers", 0)) < 0 or int(result.get("fares", 0)) < 0:
		return false
	if int(result.get("passengers", 0)) > 4000:
		return false
	if float(result.get("satisfaction", 0.0)) < 0.0 or float(result.get("satisfaction", 0.0)) > 100.0:
		return false
	if int(result.get("perfect_stops", 0)) > (route["stops"] as Array).size():
		return false
	return true

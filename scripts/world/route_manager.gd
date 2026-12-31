class_name RouteManager
extends Node
## Route / shift logic for one bus: stop progression, door + speed + accuracy
## checks, boarding/alighting via PassengerSystem, fares, satisfaction and the
## authoritative payout handshake with the server in online mode.

signal stop_completed(stop_id: String, index: int, boarded: int, alighted: int, perfect: bool)
signal stop_advanced(stop_id: String, index: int)
signal route_completed(summary: Dictionary)
signal route_rejected(reason: String)
signal satisfaction_changed(value: float)
signal objective_changed()
signal hint(text: String)
signal fare_tick(amount: int)

enum Phase { NONE, TO_STOP, AT_STOP, DONE }

const PICKUP_RADIUS := 12.0
const PERFECT_RADIUS := 4.6
const GOOD_RADIUS := 9.5
const STOP_SPEED_LIMIT := 1.25
const MAX_PICKUPS_PER_STOP := 2
const HARSH_DECEL := 5.0
const START_SATISFACTION := 82.0

var bus: BusController
var passengers: PassengerSystem
var online := false
var route_id := ""
var route: Dictionary = {}
var stops: Array = []
var stop_index := 0
var phase: int = Phase.NONE
var elapsed := 0.0
var total_stops := 0
var stops_completed := 0
var perfect_stops := 0
var collisions := 0
var harsh_brakes := 0
var satisfaction := START_SATISFACTION
var fares_earned := 0
var boarded_total := 0
var alighted_total := 0
var distance_km := 0.0
var loop_progress := 0.0
var leg_length := 1.0

var _pickups_used := 0
var _served_current := false
var _service_pending := false
var _collisions_since_stop := 0
var _harsh_cd := 0.0
var _prev_speed := 0.0
var _last_service_at := -10.0
var _started_at := 0.0
var _odo_last := 0.0
var _pending_result: Dictionary = {}
var _finalizing := false
var _finished := false
var _hint_cd := 0.0
var _leg_total := 1.0
var _wait_prompt_cd := 0.0

func setup(p_bus: BusController, p_passengers: PassengerSystem) -> void:
	bus = p_bus
	passengers = p_passengers
	NetworkManager.pickup_result.connect(_on_pickup_result)
	NetworkManager.route_result.connect(_on_route_result)

func start(p_route_id: String, p_online: bool, seed_val: int = 4242) -> void:
	route_id = p_route_id
	route = GameData.get_route(route_id)
	stops = (route["stops"] as Array).duplicate()
	online = p_online
	stop_index = 0
	total_stops = stops.size()
	stops_completed = 0
	perfect_stops = 0
	collisions = 0
	harsh_brakes = 0
	satisfaction = START_SATISFACTION
	fares_earned = 0
	boarded_total = 0
	alighted_total = 0
	distance_km = 0.0
	elapsed = 0.0
	_served_current = false
	_service_pending = false
	_collisions_since_stop = 0
	_harsh_cd = 0.0
	_last_service_at = -10.0
	_pickups_used = 0
	_finalizing = false
	_finished = false
	_started_at = Time.get_ticks_msec() / 1000.0
	_odo_last = bus.total_distance
	_prev_speed = absf(bus.speed)
	loop_progress = WorldData.nearest_lane_progress(bus.global_position)
	_update_leg_length()
	passengers.reset_for_route(stops, seed_val + stops.size() * 17, bus.seat_capacity)
	phase = Phase.TO_STOP
	objective_changed.emit()
	satisfaction_changed.emit(satisfaction)
	if online:
		hint.emit("Online route started — the server validates every stop.")

func _update_leg_length() -> void:
	leg_length = maxf(1.0, WorldData.directions_to_next(loop_progress, current_stop_id()))

func current_stop_id() -> String:
	if stop_index >= 0 and stop_index < stops.size():
		return str(stops[stop_index])
	return ""

func current_stop_info() -> Dictionary:
	return WorldData.STOPS.get(current_stop_id(), {})

func next_stop_id() -> String:
	if stop_index + 1 < stops.size() and phase != Phase.DONE:
		return str(stops[stop_index + 1])
	return ""

func next_stop_world() -> Vector3:
	var info := current_stop_info()
	if info.is_empty():
		return Vector3.ZERO
	return info["lane"]

func distance_to_next() -> float:
	if phase == Phase.DONE or bus == null:
		return 0.0
	var p: Vector3 = next_stop_world()
	var d := Vector2(bus.global_position.x - p.x, bus.global_position.z - p.z).length()
	return d

func leg_fraction() -> float:
	if phase == Phase.DONE:
		return 1.0
	return clampf(1.0 - float(WorldData.directions_to_next(loop_progress, current_stop_id())) / maxf(1.0, leg_length), 0.0, 1.0)

func overall_fraction() -> float:
	if stops.is_empty():
		return 0.0
	return clampf((float(stop_index) + leg_fraction()) / float(stops.size()), 0.0, 1.0)

func doors_needed() -> bool:
	return phase == Phase.AT_STOP and bus != null and not bus.door_open

func add_satisfaction(delta: float) -> void:
	var before := satisfaction
	satisfaction = clampf(satisfaction + delta, 0.0, 100.0)
	if not is_equal_approx(before, satisfaction):
		satisfaction_changed.emit(satisfaction)

func notify_collision(strength: float) -> void:
	if phase == Phase.DONE or phase == Phase.NONE:
		return
	collisions += 1
	_collisions_since_stop += 1
	add_satisfaction(-6.0)
	hint.emit("Collision! Passengers are shaken (-6 satisfaction).")

func _hint_once(text: String, cooldown: float = 2.5) -> void:
	if _hint_cd > 0.0:
		return
	_hint_cd = cooldown
	hint.emit(text)

func objective_text() -> String:
	if phase == Phase.DONE:
		return "Route complete"
	if phase == Phase.AT_STOP:
		var sid := current_stop_id()
		var waiting: int = passengers.waiting_at(sid) if passengers != null else 0
		var leaving: int = passengers.remaining_pickups(sid) if passengers != null else 0
		if leaving > 0 and bus != null and bus.door_open:
			return "Doors open — boarding passengers…"
		if waiting > 0 and passengers.space_left() > 0:
			return "Stop at the shelter and open doors to board"
		return "Stop complete — close doors and drive on"
	var info := current_stop_info()
	var nm: String = str(info.get("name", "next stop"))
	return "Drive to %s  ·  %d m" % [nm, int(round(distance_to_next()))]

func _process(delta: float) -> void:
	if phase == Phase.NONE or phase == Phase.DONE or bus == null or not is_instance_valid(bus):
		return
	if not bus.physics_active:
		return
	var dt: float = minf(delta, 0.1)
	elapsed += dt
	_hint_cd = maxf(0.0, _hint_cd - dt)
	_harsh_cd = maxf(0.0, _harsh_cd - dt)
	var cur_speed: float = absf(bus.speed)
	var traveled: float = maxf(0.0, bus.total_distance - _odo_last)
	_odo_last = bus.total_distance
	distance_km += traveled / 1000.0
	loop_progress = fposmod(loop_progress + traveled, WorldData.loop_length())
	# Harsh braking affects comfort
	if dt > 0.001:
		var decel: float = (_prev_speed - cur_speed) / dt
		if decel > HARSH_DECEL and _prev_speed > 8.5 and _harsh_cd <= 0.0:
			_harsh_cd = 3.0
			harsh_brakes += 1
			add_satisfaction(-1.2)
			hint.emit("Harsh braking! Ease off the pedal for smoother stops.")
	_prev_speed = cur_speed
	var dist: float = distance_to_next()
	match phase:
		Phase.TO_STOP:
			if dist <= PICKUP_RADIUS + 1.0:
				if cur_speed > STOP_SPEED_LIMIT:
					_hint_once("Slow down and stop inside the yellow bus bay.", 3.5)
				elif not bus.door_open:
					_hint_once("Doors closed — open the doors (DOORS) to board passengers.", 2.0)
			if dist <= PICKUP_RADIUS and cur_speed <= STOP_SPEED_LIMIT and bus.door_open:
				phase = Phase.AT_STOP
				_served_current = false
				_pickups_used = 0
				objective_changed.emit()
				_request_or_do_service()
		Phase.AT_STOP:
			if not bus.door_open:
				# Player closed doors before the stop was fully served → back to waiting at the bay.
				if not _served_current:
					phase = Phase.TO_STOP
					objective_changed.emit()
				return
			if cur_speed > 2.0:
				if not _served_current:
					phase = Phase.TO_STOP
					objective_changed.emit()
				return
			if _service_pending:
				return
			if not _served_current:
				if elapsed - _last_service_at > 0.25:
					_request_or_do_service()
			elif _can_serve_again():
				if elapsed - _last_service_at > 1.0:
					_request_or_do_service()

func _can_serve_again() -> bool:
	if _pickups_used >= MAX_PICKUPS_PER_STOP:
		return false
	var sid := current_stop_id()
	if stop_index >= stops.size() - 1:
		return false
	return passengers.waiting_at(sid) > 0 and passengers.space_left() > 0

func _request_or_do_service() -> void:
	if _service_pending:
		return
	if online:
		_service_pending = true
		NetworkManager.request_pickup(current_stop_id())
	else:
		_do_service()

func _on_pickup_result(stop_id: String, ok: bool, reason: String) -> void:
	if not _service_pending or stop_id != current_stop_id():
		return
	_service_pending = false
	if ok:
		_do_service()
	else:
		hint.emit("Stop not authorised: " + _reason_text(reason))
		if reason == "stop_already_served":
			_advance_stop()

func _reason_text(reason: String) -> String:
	match reason:
		"bus_moving": return "bus must be fully stopped."
		"doors_closed": return "open the doors first."
		"too_far_from_stop": return "park closer to the shelter."
		"stop_not_on_route": return "this stop is not on your route."
		"no_vehicle_state": return "vehicle position not synced yet."
		"stop_already_served": return "this stop was already served twice."
		"not_driving": return "route is not running."
		_: return reason.replace("_", " ")

func _do_service() -> void:
	var sid := current_stop_id()
	if sid == "":
		return
	var dist: float = distance_to_next()
	var alighted := 0
	if _pickups_used == 0:
		alighted = passengers.alight_at(stop_index)
	var before_count: int = passengers.on_board()
	var n: int = passengers.board_from(sid, stop_index, 999)
	if n > 0:
		var dests: Array = passengers.destinations
		var base_fare: float = float(route.get("base_fare", 100))
		var added := 0
		var first_new: int = dests.size() - n
		for k in range(first_new, dests.size()):
			var legs: int = maxi(1, int(dests[k]) - stop_index)
			var fare: int = int(round(base_fare * clampf(0.55 + 0.1 * float(legs), 0.6, 1.9)))
			fares_earned += fare
			added += fare
		if added > 0:
			fare_tick.emit(added)
	boarded_total += n
	alighted_total += alighted
	var first: bool = not _served_current
	if first:
		var perfect: bool = dist <= PERFECT_RADIUS and _collisions_since_stop == 0
		if perfect:
			perfect_stops += 1
			add_satisfaction(3.0)
			hint.emit("Perfect stop! +3 satisfaction, +%s perfect bonus on payout." % GameData.format_money(750))
		elif dist <= GOOD_RADIUS and _collisions_since_stop == 0:
			add_satisfaction(1.0)
		else:
			add_satisfaction(-2.0)
		if _collisions_since_stop > 0:
			hint.emit("Stop served, but recent collisions cost you the perfect bonus.")
	_pickups_used += 1
	_served_current = true
	_last_service_at = elapsed
	stops_completed += 1 if first else 0
	stop_completed.emit(sid, stop_index, n, alighted, first and _pickups_used == 1 and dist <= PERFECT_RADIUS and _collisions_since_stop == 0)
	objective_changed.emit()
	var more: bool = _can_serve_again()
	if not more:
		_advance_stop()
	if before_count < 0:
		pass

func _advance_stop() -> void:
	if stop_index >= stops.size() - 1:
		phase = Phase.DONE
		objective_changed.emit()
		_finish_route()
		return
	var finished_sid := current_stop_id()
	stop_index += 1
	_served_current = false
	_pickups_used = 0
	_collisions_since_stop = 0
	phase = Phase.TO_STOP
	_leg_total = 1.0
	_update_leg_length()
	stop_advanced.emit(finished_sid, stop_index)
	objective_changed.emit()

func build_result() -> Dictionary:
	var completed_all: bool = phase == Phase.DONE
	return {
		"route_id": route_id,
		"passengers": boarded_total,
		"fares": fares_earned,
		"satisfaction": snappedf(satisfaction, 0.1),
		"perfect_stops": perfect_stops,
		"collisions": collisions,
		"distance_km": snappedf(distance_km, 0.01),
		"stops_completed": total_stops if completed_all else stops_completed,
		"time_s": int(round(elapsed)),
		"completed": completed_all,
	}

func _finish_route() -> void:
	if _finished or _finalizing:
		return
	_finalizing = true
	var result := build_result()
	_pending_result = result
	if online and NetworkManager.in_room():
		NetworkManager.submit_route_result(result)
		hint.emit("Submitting route to server…")
		# Safety timeout in case the server never answers.
		var timer := get_tree().create_timer(8.0)
		timer.timeout.connect(_server_timeout)
	else:
		var reward := NetRules.authoritative_route_reward(route_id, result)
		_complete(reward)

func _server_timeout() -> void:
	if not _finished:
		route_rejected.emit("Server did not confirm the route in time.")
		_finalizing = false

func _on_route_result(result: Dictionary) -> void:
	if not _finalizing or _finished:
		return
	if bool(result.get("ok", false)):
		_complete(result)
	else:
		_finalizing = false
		route_rejected.emit(str(result.get("reason", "invalid_result")).replace("_", " "))

func _complete(reward: Dictionary) -> void:
	if _finished:
		return
	_finished = true
	_finalizing = false
	var result := _pending_result
	var total: int = int(reward.get("total", 0))
	var xp: int = int(reward.get("xp", 0))
	var record := {
		"route_id": route_id,
		"reward_total": total,
		"xp": xp,
		"distance_km": float(result.get("distance_km", 0.0)),
		"passengers": int(result.get("passengers", 0)),
		"fares": int(result.get("fares", 0)),
		"perfect_stops": int(result.get("perfect_stops", 0)),
		"satisfaction": float(result.get("satisfaction", satisfaction)),
		"collisions": int(result.get("collisions", collisions)),
	}
	var applied := SaveManager.record_route(record)
	var summary := reward.duplicate(true)
	summary["route_id"] = route_id
	summary["route_name"] = str(route.get("name", route_id))
	summary["passengers"] = int(result.get("passengers", 0))
	summary["fares"] = int(result.get("fares", 0))
	summary["fares_earned"] = fares_earned
	summary["satisfaction"] = float(result.get("satisfaction", satisfaction))
	summary["perfect_stops"] = int(result.get("perfect_stops", 0))
	summary["collisions"] = int(result.get("collisions", collisions))
	summary["harsh_brakes"] = harsh_brakes
	summary["distance_km"] = float(result.get("distance_km", 0.0))
	summary["time_s"] = int(round(elapsed))
	summary["total"] = total
	summary["xp"] = xp
	summary["money"] = int(applied.get("money", total))
	summary["leveled_up"] = bool(applied.get("leveled_up", false))
	summary["new_level"] = int(applied.get("new_level", SaveManager.get_level()))
	summary["online"] = online
	route_completed.emit(summary)

func stop_run() -> void:
	phase = Phase.NONE
	passengers.clear_all()

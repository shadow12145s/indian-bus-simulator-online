extends Node
## Headless automated test suite for Indian Bus Simulator Online.
## Run: godot --headless --path <project> res://tests/test_runner.tscn
## Covers data/economy, save system, settings, network rules, bus physics,
## menu boot, an offline route session with real world + passengers + payout,
## and a live client <-> dedicated-server multiplayer session.

const SERVER_PORT := 7791

var _passed := 0
var _failed := 0
var _failures: Array[String] = []
var _pickup_results: Array = []
var _route_results: Array = []
var _last_chat: Array = []
var _offline_done: Array = [false, {}]
var _last_error_text := ""

func _on_route_completed(summary: Dictionary) -> void:
	_offline_done[0] = true
	_offline_done[1] = summary

func _on_pickup_result(stop_id: String, ok: bool, reason: String) -> void:
	_pickup_results.append({"stop": stop_id, "ok": ok, "reason": reason})

func _on_route_result(res: Dictionary) -> void:
	_route_results.append(res)

func _on_chat_received(entry: Dictionary) -> void:
	_last_chat.append(entry)

func _on_server_error(_code: String, message: String) -> void:
	_last_error_text = message

const WATCHDOG_SECONDS := 210.0

func _on_watchdog() -> void:
	print("IBS_TEST_WATCHDOG timeout — suite stalled (a coroutine likely aborted on a script error)")
	get_tree().quit(2)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var wd := get_tree().create_timer(WATCHDOG_SECONDS, true, false, true)
	wd.timeout.connect(_on_watchdog)
	await get_tree().process_frame
	var t0 := Time.get_ticks_msec()
	await _run_all()
	var elapsed := float(Time.get_ticks_msec() - t0) / 1000.0
	print("IBS_TEST_SUMMARY passed=%d failed=%d time=%.1fs" % [_passed, _failed, elapsed])
	for f in _failures:
		print("IBS_TEST_FAIL " + f)
	if _failed == 0:
		print("IBS_TEST_ALL_PASSED")
	else:
		print("IBS_TEST_FAILED")
	get_tree().quit(1 if _failed > 0 else 0)

func _section(title: String) -> void:
	print("IBS_TEST_SECTION " + title)

func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("  [ok] " + label)
	else:
		_failed += 1
		_failures.append(label)
		print("  [FAIL] " + label)

func _wait_physics(frames: int) -> void:
	for i in range(frames):
		await get_tree().physics_frame

func _run_all() -> void:
	_test_data()
	_test_save_and_economy()
	_test_settings()
	_test_net_rules()
	await _test_bus_physics()
	await _test_menu_boot()
	await _test_offline_session()
	await _test_online_multiplayer()

# ===========================================================================
# 1. Static data
# ===========================================================================

func _test_data() -> void:
	_section("data")
	_check(GameData.BUS_ORDER.size() == 8, "8 bus models defined")
	for bid in GameData.BUS_ORDER:
		_check(GameData.BUSES.has(bid), "bus exists: " + str(bid))
	var spec_keys := ["name", "hindi", "price", "unlock_level", "seats", "length", "width", "height", "mass", "max_torque", "top_speed_kph", "gearbox", "brake_force", "suspension_stiffness", "engine_type", "style"]
	var all_ok := true
	for bid in GameData.BUS_ORDER:
		var s: Dictionary = GameData.get_bus(bid)
		for k in spec_keys:
			if not s.has(k):
				all_ok = false
				print("    missing key %s on bus %s" % [k, bid])
	_check(all_ok, "every bus defines all required technical fields")
	_check(GameData.route_ids().size() == 8, "8 career routes defined")
	for rid in GameData.route_ids():
		var r: Dictionary = GameData.get_route(str(rid))
		_check(r.get("stops", []).size() >= 3, "route %s has 3+ stops" % str(rid))
		var all_stops_known := true
		for sid in r.get("stops", []):
			if not WorldData.STOPS.has(str(sid)):
				all_stops_known = false
		_check(all_stops_known, "route %s stops are all real bus stops" % str(rid))
	_check(WorldData.STOPS.size() == 8, "8 world bus stops")
	_check(ResourceLoader.exists("res://shaders/water_planar.gdshader"), "water planar shader present")
	_check(ResourceLoader.exists("res://shaders/wet_road.gdshader"), "wet road shader present")
	_check(ResourceLoader.exists("res://shaders/volumetric_mist.gdshader"), "volumetric mist shader present")
	_check(ResourceLoader.exists("res://shaders/bus_paint.gdshader"), "bus paint shader present")
	_check(ResourceLoader.exists("res://shaders/foliage_wind.gdshader"), "foliage wind shader present")
	var bcounts := AssetBank.baked_asset_count()
	_check(bcounts is Dictionary and bcounts.has("textures") and bcounts.has("skies") and bcounts.has("audio") and bcounts.has("music"), "AssetBank reports baked pack categories")
	_check(GameData.format_money(123456) == "₹1,23,456", "Indian money formatting 1,23,456")
	_check(GameData.format_money(999) == "₹999", "Indian money formatting 999")
	_check(GameData.format_money(-1500) == "-₹1,500", "negative money formatting")
	_check(GameData.level_for_xp(0) == 1, "level 1 starts at 0 XP")
	_check(GameData.level_for_xp(GameData.xp_for_level(2)) == 2, "XP threshold maps to level 2")
	var base_spec := GameData.get_bus("ordinary")
	var up_stats := GameData.get_stats("ordinary", {"engine": 3, "brakes": 3, "suspension": 3})
	_check(float(up_stats["max_torque"]) > float(base_spec["max_torque"]) * 1.39, "engine upgrades add ~40% torque")
	_check(float(up_stats["brake_force"]) > float(base_spec["brake_force"]) * 1.39, "brake upgrades add ~40% brake force")
	_check(float(up_stats["suspension_stiffness"]) > float(base_spec["suspension_stiffness"]) * 1.24, "suspension upgrades stiffen the bus")
	var cleaned := GameData.clean_text("  <b>Ravi</b> [x]  ", 18)
	_check(not cleaned.contains("<") and not cleaned.contains("[") and cleaned.length() <= 18, "clean_text strips markup")
	_check(GameData.WEATHERS.size() == 5 and GameData.TIMES.size() == 6, "5 weathers and 6 times of day")
	_check(BusCamera.MODE_NAMES.size() == 6, "6 camera modes defined")
	_check(TrafficSystem.KINDS.size() == 7, "7 Indian traffic vehicle kinds defined")
	for sname in ["engine_start", "engine_stop", "wiper_swish", "stop_announce", "turbo_whine"]:
		_check(AudioManager.get_stream(sname) != null, "audio stream built: " + sname)
	_check(InputMap.has_action("ignition"), "ignition input action registered")
	_check(FileAccess.file_exists("res://assets/logo.jpg"), "official brand logo asset exists")
	var bm_chk := BusModel.new()
	_check(bm_chk.has_method("set_steering_angle"), "BusModel supports animated steering wheel")
	bm_chk.free()

# ===========================================================================
# 2. Save / economy
# ===========================================================================

func _test_save_and_economy() -> void:
	_section("save + economy")
	SaveManager.reset_profile()
	_check(SaveManager.get_money() == 35000, "new profile starts with ₹35,000")
	_check(SaveManager.owns_bus("ordinary"), "starter bus owned")
	_check(SaveManager.get_level() == 1, "starter level is 1")
	var r: Dictionary = SaveManager.buy_bus("mini")
	_check(not bool(r.get("ok", true)), "cannot buy a bus without money")
	SaveManager.add_money(400000)
	var money_before := SaveManager.get_money()
	var mini_price := int(GameData.get_bus("mini")["price"])
	r = SaveManager.buy_bus("mini")
	_check(bool(r.get("ok", false)), "buying an unlocked affordable bus succeeds")
	_check(SaveManager.owns_bus("mini"), "bought bus is owned")
	_check(SaveManager.get_money() == money_before - mini_price, "purchase deducts the exact price")
	_check(SaveManager.selected_bus_id() == "mini", "bought bus becomes active")
	var torque_before := float(GameData.get_stats("mini", SaveManager.get_upgrades("mini"))["max_torque"])
	var cost := SaveManager.upgrade_cost("mini", "engine")
	money_before = SaveManager.get_money()
	r = SaveManager.upgrade_bus("mini", "engine")
	_check(bool(r.get("ok", false)), "engine upgrade purchase succeeds")
	_check(int(SaveManager.get_upgrades("mini").get("engine", 0)) == 1, "engine level is now 1")
	_check(SaveManager.get_money() == money_before - cost, "upgrade deducts its cost")
	_check(float(GameData.get_stats("mini", SaveManager.get_upgrades("mini"))["max_torque"]) > torque_before, "upgraded torque is higher")
	SaveManager.profile["money"] = 0
	r = SaveManager.upgrade_bus("mini", "brakes")
	_check(not bool(r.get("ok", true)), "upgrade rejected when broke")
	SaveManager.add_money(400000)
	_check(SaveManager.set_custom("mini", "paint", "#00A86B"), "valid paint saves")
	_check(not SaveManager.set_custom("mini", "paint", "not-a-colour"), "invalid paint rejected")
	_check(not SaveManager.set_custom("mini", "plate", "AB"), "too-short plate rejected")
	_check(SaveManager.set_custom("mini", "plate", "dl 01 xy 9999"), "valid plate saves")
	_check(str(SaveManager.get_custom("mini").get("plate", "")) == "DL 01 XY 9999", "plate is normalised to uppercase")
	_check(not SaveManager.set_custom("mini", "horn", "kazoo"), "unknown horn rejected")
	# Route record
	money_before = SaveManager.get_money()
	var xp_before := SaveManager.get_xp()
	var applied: Dictionary = SaveManager.record_route({
		"route_id": "city_express", "reward_total": 22000, "xp": 300, "distance_km": 12.4,
		"passengers": 20, "fares": 3200, "perfect_stops": 2, "satisfaction": 88.0, "collisions": 0,
	})
	_check(SaveManager.get_money() == money_before + 22000, "route reward is credited")
	_check(SaveManager.get_xp() == xp_before + 300, "route XP is credited")
	_check(int(applied.get("money", 0)) == 22000, "record_route reports money applied")
	_check(int(SaveManager.profile["stats"].get("trips", 0)) == 1, "trip counter incremented")
	_check(int(SaveManager.route_completion("city_express").get("count", 0)) == 1, "route completion recorded")
	# Drivers
	r = SaveManager.hire_driver("mini")
	_check(not bool(r.get("ok", true)), "cannot hire a driver for the active bus")
	_check(SaveManager.select_bus("ordinary"), "switching active bus works")
	money_before = SaveManager.get_money()
	r = SaveManager.hire_driver("mini")
	_check(bool(r.get("ok", false)), "hiring a driver for a spare bus succeeds")
	_check(SaveManager.drivers().size() == 1, "driver appears in driver list")
	_check(SaveManager.get_money() == money_before - SaveManager.HIRE_COST, "hiring fee deducted")
	SaveManager.profile["pending_income"] = 4321.0
	var collected := SaveManager.collect_driver_income()
	_check(collected == 4321, "driver income collection pays out")
	_check(SaveManager.pending_income() < 1.0, "pending income is cleared after collection")
	_check(SaveManager.fire_driver("mini"), "dismissing a driver works")
	_check(SaveManager.drivers().is_empty(), "driver list empty after dismissal")
	# Level / unlock gating
	_check(not SaveManager.owns_bus("volvo"), "expensive bus not owned")
	SaveManager.set_bus_condition("ordinary", 70.0)
	_check(is_equal_approx(SaveManager.get_bus_condition("ordinary"), 70.0), "bus condition saved")
	SaveManager.add_money(20000)
	var rep := SaveManager.repair_bus("ordinary")
	_check(bool(rep.get("ok", false)) and is_equal_approx(SaveManager.get_bus_condition("ordinary"), 100.0), "garage repair restores condition to 100%")
	r = SaveManager.buy_bus("volvo")
	_check(not bool(r.get("ok", true)), "locked high-level bus cannot be bought at level 1")
	SaveManager.reset_profile()
	_check(SaveManager.get_money() == 35000 and SaveManager.drivers().is_empty(), "reset restores clean profile")

# ===========================================================================
# 3. Settings
# ===========================================================================

func _test_settings() -> void:
	_section("settings")
	Settings.reset_defaults()
	_check(str(Settings.get_value("quality")) == "medium", "default quality is medium")
	_check(Settings.traffic_count() == 10, "medium quality traffic count 10")
	Settings.set_value("quality", "low")
	_check(Settings.traffic_count() == 6, "low quality traffic count 6")
	_check(Settings.rain_amount() == 160, "low quality rain budget 160")
	Settings.set_value("quality", "high")
	_check(Settings.traffic_count() == 14, "high quality traffic count 14")
	_check(Settings.rain_amount() == 520, "high quality rain budget 520")
	Settings.set_value("quality", "ultra")
	_check(Settings.traffic_count() == 20, "ultra quality traffic count 20")
	_check(Settings.rain_amount() == 850, "ultra quality rain budget 850")
	_check(Settings.shadow_atlas_size() == 4096, "ultra shadow atlas 4096")
	_check(Settings.is_ultra(), "is_ultra() true on ultra preset")
	Settings.set_value("show_touch", false)
	_check(bool(Settings.get_value("show_touch")) == false, "settings values can be toggled")
	_check(Settings.render_scale_value() >= 0.6 and Settings.render_scale_value() <= 1.0, "render scale clamped")
	Settings.reset_defaults()
	_check(str(Settings.get_value("quality")) == "medium" and bool(Settings.get_value("show_touch")) == true, "defaults restored")
	Settings.save_settings()
	var cfg := ConfigFile.new()
	_check(cfg.load("user://settings.cfg") == OK, "settings file written and readable")

# ===========================================================================
# 4. Network rules (server-side validation primitives)
# ===========================================================================

func _test_net_rules() -> void:
	_section("net rules")
	var lane: Vector3 = WorldData.STOPS["city_stand"]["lane"]
	var good := NetRules.pack_state(lane, Quaternion.IDENTITY, 0.0, 0.0, 700.0, NetRules.FLAG_DOORS, 0.0, 1)
	_check(good.size() == NetRules.STATE_SIZE, "state packet has 13 floats")
	var chk := NetRules.validate_state(good, good, 0.1, 100.0, WorldData.WORLD_BOUNDS, true)
	_check(bool(chk["ok"]), "valid state passes validation")
	var fast := good.duplicate()
	fast[NetRules.STATE_SPEED] = 60.0 # 216 km/h
	chk = NetRules.validate_state(fast, good, 0.1, 100.0, WorldData.WORLD_BOUNDS, true)
	_check(str(chk["reason"]) == "speed_hack", "impossible speed rejected")
	var jump := NetRules.pack_state(Vector3(lane.x + 100.0, lane.y, lane.z), Quaternion.IDENTITY, 0.0, 0.0, 700.0, 0, 0.0, 1)
	chk = NetRules.validate_state(jump, good, 0.1, 100.0, WorldData.WORLD_BOUNDS, true)
	_check(not bool(chk["ok"]), "teleport across the map rejected")
	var oob := NetRules.pack_state(Vector3(900.0, 0.0, 0.0), Quaternion.IDENTITY, 0.0, 0.0, 700.0, 0, 0.0, 1)
	chk = NetRules.validate_state(oob, oob, 0.1, 100.0, WorldData.WORLD_BOUNDS, false)
	_check(str(chk["reason"]) == "out_of_bounds", "state outside world bounds rejected")
	var nan_state := good.duplicate()
	nan_state[NetRules.STATE_X] = NAN
	chk = NetRules.validate_state(nan_state, good, 0.1, 100.0, WorldData.WORLD_BOUNDS, true)
	_check(str(chk["reason"]) == "not_finite", "NaN state rejected")
	# Pickups
	var pchk := NetRules.validate_pickup(good, "city_stand", "city_express", true)
	_check(bool(pchk["ok"]), "stopped bus with open doors at the stop is a valid pickup")
	_check(str(NetRules.validate_pickup(good, "city_stand", "city_express", false)["reason"]) == "no_vehicle_state", "pickup without synced state rejected")
	var no_doors := good.duplicate()
	no_doors[NetRules.STATE_FLAGS] = 0.0
	_check(str(NetRules.validate_pickup(no_doors, "city_stand", "city_express", true)["reason"]) == "doors_closed", "pickup with closed doors rejected")
	var moving := good.duplicate()
	moving[NetRules.STATE_SPEED] = 4.0
	_check(str(NetRules.validate_pickup(moving, "city_stand", "city_express", true)["reason"]) == "bus_moving", "pickup while moving rejected")
	_check(bool(NetRules.validate_pickup(good, "city_stand", "school_trip", true)["ok"]), "pickup at a stop on the room route accepted")
	_check(str(NetRules.validate_pickup(good, "forest", "school_trip", true)["reason"]) == "stop_not_on_route", "pickup at a stop not on the route rejected")
	_check(str(NetRules.validate_pickup(good, "nowhere", "city_express", true)["reason"]) == "stop_not_on_route", "unknown stop rejected")
	var far := NetRules.pack_state(Vector3(0, 0, 0), Quaternion.IDENTITY, 0.0, 0.0, 700.0, NetRules.FLAG_DOORS, 0.0, 1)
	_check(str(NetRules.validate_pickup(far, "city_stand", "city_express", true)["reason"]) == "too_far_from_stop", "pickup far from the shelter rejected")
	# Rewards
	var route: Dictionary = GameData.get_route("city_express")
	var cheat_res := NetRules.authoritative_route_reward("city_express", {
		"passengers": 1, "fares": 9999999, "satisfaction": 150.0, "perfect_stops": 50,
	})
	var fare_cap := int(round(float(route["base_fare"]) * 2.2))
	_check(int(cheat_res["fares"]) == fare_cap, "claimed fares are capped by passengers carried")
	_check(int(cheat_res["perfect_bonus"]) == 750 * (route["stops"] as Array).size(), "perfect-stop bonus is capped by stop count")
	_check(int(cheat_res["total"]) == int(cheat_res["base"]) + int(cheat_res["fares"]) + int(cheat_res["satisfaction_bonus"]) + int(cheat_res["perfect_bonus"]), "payout is recomputed server-side from parts")
	# Text filters
	_check(NetRules.sanitize_code(" ab-12 cd ") == "AB12CD", "room codes normalised")
	_check(NetRules.valid_room_code("K7M2QX") and not NetRules.valid_room_code("k7"), "room code validation")
	var sname := NetRules.sanitize_name("  Ravi <b>Kumar</b>  ")
	_check(not sname.contains("<") and not sname.contains(">") and sname.length() <= 18, "player names stripped of markup")
	var chat := NetRules.sanitize_chat("join https://spam.example/x now madarchod fuckkkkk")
	_check(chat.contains("[link removed]"), "chat links removed")
	_check(not chat.to_lower().contains("madarchod"), "chat abuse masked")
	_check(not chat.contains("kkkkk"), "chat character floods damped")
	_check(NetRules.sanitize_chat("hello").length() > 0, "clean chat passes unchanged")

# ===========================================================================
# 5. Bus driving physics
# ===========================================================================

func _make_floor(parent: Node3D, size: Vector3, top_y: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = Vector3(0.0, top_y - size.y * 0.5, 0.0)
	body.add_child(cs)
	parent.add_child(body)
	return body

func _test_bus_physics() -> void:
	_section("bus physics")
	var root := Node3D.new()
	root.name = "PhysicsTest"
	add_child(root)
	_make_floor(root, Vector3(2000.0, 2.0, 2000.0), 0.0)
	var bus := BusController.new()
	root.add_child(bus)
	# Use a wide straight stretch placed on the nearest highway lane for surface grip.
	var pinfo := WorldData.point_along_loop(100.0, WorldData.LANE_OFFSET)
	bus.setup(GameData.get_stats("ordinary"), GameData.default_custom("ordinary"), false)
	bus.place_at(pinfo["pos"], WorldData.heading_yaw(pinfo["dir"]))
	await _wait_physics(20)
	_check(bus.global_position.y > -0.4 and bus.global_position.y < 1.2, "bus rests on the world floor (y=%.2f)" % bus.global_position.y)
	_check(is_equal_approx(bus.speed, 0.0) or absf(bus.speed) < 0.3, "bus is stationary at rest")
	var start_pos := bus.global_position
	var idle := bus.engine_rpm
	bus.set_inputs(1.0, 0.0, 0.0, false)
	await _wait_physics(170)
	var speed_after := bus.speed_kph
	var moved := bus.global_position.distance_to(start_pos)
	_check(speed_after > 18.0, "bus accelerates under full throttle (%.1f km/h)" % speed_after)
	_check(moved > 4.0, "bus travels forward along the road (%.1f m)" % moved)
	_check(bus.engine_rpm > idle, "engine RPM rises under throttle")
	# Braking
	bus.set_inputs(0.0, 1.0, 0.0, true)
	await _wait_physics(150)
	_check(bus.speed_kph < speed_after * 0.25, "brakes + handbrake bring the bus nearly to rest (%.1f km/h)" % bus.speed_kph)
	# Steering changes heading while moving
	bus.place_at(pinfo["pos"], WorldData.heading_yaw(pinfo["dir"]))
	var yaw0 := bus.rotation.y
	bus.set_inputs(0.45, 0.0, 1.0, false)
	await _wait_physics(120)
	bus.set_inputs(0.0, 1.0, 0.0, true)
	_check(absf(angle_difference(yaw0, bus.rotation.y)) > 0.04, "steering turns the bus (%.2f rad)" % absf(angle_difference(yaw0, bus.rotation.y)))
	_check(absf(bus.speed_kph) < 40.0, "lateral grip limits speed through a tight turn")
	# Manual gearbox
	bus.place_at(pinfo["pos"], WorldData.heading_yaw(pinfo["dir"]))
	await _wait_physics(3)
	_check(bus.gearbox == "manual" and bus.gear == 1, "starts in manual gear 1")
	_check(bus.shift_up() and bus.gear == 2, "manual upshift works at rest")
	_check(bus.shift_down() and bus.gear == 1, "manual downshift works at rest")
	bus.gearbox = "automatic"
	_check(not bus.shift_up(), "automatic gearbox ignores manual shift requests")
	# Reverse
	bus.place_at(pinfo["pos"], WorldData.heading_yaw(pinfo["dir"]))
	_check(bus.toggle_reverse() and bus.reverse_mode, "reverse engages while stationary")
	bus.set_inputs(1.0, 0.0, 0.0, false)
	await _wait_physics(90)
	bus.set_inputs(0.0, 1.0, 0.0, true)
	_check(bus.speed < -0.5, "bus reverses when reverse mode is engaged (%.1f km/h)" % (bus.speed * 3.6))
	# Accessories + net state
	bus.set_doors(true)
	bus.set_horn(true)
	bus.toggle_headlights()
	bus.toggle_indicator_left()
	bus.toggle_hazard()
	bus.set_wipers(true)
	var flags := bus.net_flags()
	_check((flags & NetRules.FLAG_DOORS) != 0 and (flags & NetRules.FLAG_HORN) != 0 and (flags & NetRules.FLAG_HEADLIGHTS) != 0, "accessory flags are packed for the network")
	_check((flags & NetRules.FLAG_WIPERS) != 0 and (flags & NetRules.FLAG_HAZARD) != 0, "wiper and hazard flags are packed")
	var ns := bus.get_net_state()
	_check(ns.size() == NetRules.STATE_SIZE, "network state is 13 floats")
	_check(NetRules.unpack_position(ns).distance_to(bus.global_position) < 0.01, "network state carries the bus position")
	# Remote interpolation
	var remote := BusController.new()
	root.add_child(remote)
	remote.setup(GameData.get_stats("mini"), GameData.default_custom("mini"), true)
	remote.place_at(Vector3.ZERO, 0.0)
	var target := Vector3(12.0, 0.0, 8.0)
	var rstate := NetRules.pack_state(target, Quaternion.IDENTITY, 10.0, 0.1, 900.0, NetRules.FLAG_DOORS, 1.0, 2)
	remote.apply_remote_state(rstate, 0.1)
	await _wait_physics(2)
	_check(remote.global_position.distance_to(target) < 0.01, "remote bus snaps to first received state")
	var target2 := Vector3(14.0, 0.0, 10.0)
	rstate = NetRules.pack_state(target2, Quaternion.IDENTITY, 10.0, 0.1, 900.0, NetRules.FLAG_DOORS, 1.0, 2)
	remote.apply_remote_state(rstate, 0.1)
	await _wait_physics(10)
	_check(remote.global_position.distance_to(target) > 0.5 and remote.global_position.distance_to(target2) > 0.01, "remote bus interpolates smoothly toward new state")
	root.queue_free()
	await _wait_physics(3)

# ===========================================================================
# 6. Main menu / screens boot
# ===========================================================================

func _test_menu_boot() -> void:
	_section("menus")
	SaveManager.reset_profile()
	var main_scene: PackedScene = load("res://scenes/main.tscn")
	_check(main_scene != null, "main scene loads")
	if main_scene == null:
		return
	var m := main_scene.instantiate()
	add_child(m)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(m._screen != null and m._screen_name == "home", "home screen opens by default")
	_check(m._showcase_bus != null, "3D showroom bus is on stage")
	for sname in ["play", "online", "garage", "buses", "settings", "profile", "home"]:
		m._show_screen(sname)
		await get_tree().process_frame
		await get_tree().process_frame
		var ok: bool = m._screen != null and is_instance_valid(m._screen) and m._screen.get_child_count() > 0
		_check(ok, "menu screen builds: " + sname)
	# Bus selection through the showroom API updates the 3D stage.
	m._show_screen("buses")
	await get_tree().process_frame
	m._set_showcase("volvo")
	await get_tree().process_frame
	_check(m._showcase_id == "volvo" and m._showcase_bus != null, "bus preview swaps the 3D showcase model")
	m.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

# ===========================================================================
# 7. Offline driving session: world, traffic, passengers, route payout
# ===========================================================================

func _test_offline_session() -> void:
	_section("offline session")
	SaveManager.reset_profile()
	var gw := GameWorld.new()
	gw.name = "TestGameWorld"
	gw.configure({"online": false, "route_id": "school_trip", "weather": "rain", "time": "night", "seed": 777})
	add_child(gw)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(gw.world != null and gw.world.built, "world builder completes")
	_check(gw.world.stop_anchors.size() == WorldData.STOPS.size(), "all %d bus stops have passenger anchors" % WorldData.STOPS.size())
	_check(gw.bus != null and gw.bus.is_inside_tree(), "player bus spawned")
	_check(gw.weather != null and gw.weather.weather_id == "rain" and gw.weather.time_id == "night", "weather + time applied from config")
	_check(gw.bus.wipers_on, "wipers auto-start in rain")
	_check(gw.bus.lights_on, "headlights auto-start at night")
	_check(is_equal_approx(gw.bus.grip_mult, float(GameData.WEATHERS["rain"]["grip"])), "rain reduces bus grip")
	_check(gw.traffic != null and gw.traffic.active and gw.traffic.vehicles.size() == Settings.traffic_count(), "traffic system active with configured vehicle count")
	_check(gw.passengers != null and gw.route != null and gw.route.phase == RouteManager.Phase.TO_STOP, "route started")
	_check(gw.passengers.total_boarded == 0 and gw.passengers.on_board() == 0, "bus starts empty")
	_check(gw.passengers.waiting_at("city_stand") > 0, "passengers wait at the first stop")
	_check(gw.route.current_stop_id() == "city_stand", "first objective is City Bus Stand")
	_check(gw.hud != null and gw.hud.speedo != null and gw.hud.minimap != null, "HUD with speedometer and minimap is built")
	_check(gw.camera != null and gw.camera.current, "bus camera is active")
	# Let the bus settle on the ground collider.
	await _wait_physics(40)
	_check(gw.bus.global_position.y > -0.5 and gw.bus.global_position.y < 1.2, "player bus rests on the ground collider (y=%.2f)" % gw.bus.global_position.y)
	var start_pos := gw.bus.global_position
	# Drive with simulated input for 2 seconds.
	Input.action_press("accelerate")
	await _wait_physics(120)
	Input.action_release("accelerate")
	_check(gw.bus.speed_kph > 8.0, "keyboard accelerate input drives the bus (%.1f km/h)" % gw.bus.speed_kph)
	_check(gw.bus.global_position.distance_to(start_pos) > 2.0, "bus moved from its spawn point")
	# Let it coast/brake to a stop, then serve every stop by teleporting into the stop bay.
	Input.action_press("brake")
	await _wait_physics(90)
	Input.action_release("brake")
	gw.traffic.active = false
	gw.traffic.set_hits_enabled(false)
	var money_before := SaveManager.get_money()
	var xp_before := SaveManager.get_xp()
	_offline_done = [false, {}]
	gw.route.route_completed.connect(_on_route_completed)
	var stops: Array = gw.route.stops.duplicate()
	for i in range(stops.size()):
		var sid := str(stops[i])
		var lane: Vector3 = WorldData.STOPS[sid]["lane"]
		gw.bus.place_at(lane, WorldData.stop_yaw(sid))
		gw.bus.set_doors(true)
		if i < stops.size() - 1:
			var advanced: bool = await _wait_stop_advance(gw, i, 4000)
			_check(advanced, "stop served and route advances: " + sid)
		else:
			var finished: bool = await _wait_offline_done(5000)
			_check(finished, "final stop completes the shift: " + sid)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(gw.route.stops_completed == stops.size(), "all %d stops counted as complete" % stops.size())
	_check(gw.route.boarded_total > 0, "passengers boarded during the shift (%d)" % gw.route.boarded_total)
	_check(gw.route.fares_earned > 0, "ticket fares were collected (%d)" % gw.route.fares_earned)
	_check(gw.route.phase == RouteManager.Phase.DONE, "route is in DONE phase")
	_check(bool(_offline_done[0]), "route_completed signal fired")
	var completed_summary: Dictionary = _offline_done[1]
	_check(int(completed_summary.get("total", 0)) > 0, "payout summary has a positive total (%d)" % int(completed_summary.get("total", 0)))
	_check(SaveManager.get_money() == money_before + int(completed_summary.get("total", 0)), "payout credited to the player's bank")
	_check(SaveManager.get_xp() == xp_before + int(completed_summary.get("xp", 0)), "route XP credited to the profile")
	_check(int(SaveManager.route_completion("school_trip").get("count", 0)) == 1, "school_trip recorded in career history")
	await get_tree().process_frame
	_check(gw.hud.is_results_visible(), "results sheet is shown after completion")
	# Leaving while paused cleans up.
	gw.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_check(not get_tree().paused, "tree unpaused after leaving the session")
	SaveManager.reset_profile()

# ===========================================================================
# 8. Online multiplayer against a real dedicated server process
# ===========================================================================

func _room_listed(code: String) -> bool:
	for r in NetworkManager.servers_rooms:
		if str(r.get("code", "")) == code:
			return true
	return false

func _wait_stop_advance(gw: GameWorld, index: int, timeout_ms: int) -> bool:
	var t0 := Time.get_ticks_msec()
	while gw.route.stop_index <= index and Time.get_ticks_msec() - t0 <= timeout_ms:
		await get_tree().process_frame
	return gw.route.stop_index > index

func _wait_offline_done(timeout_ms: int) -> bool:
	var t0 := Time.get_ticks_msec()
	while not bool(_offline_done[0]) and Time.get_ticks_msec() - t0 <= timeout_ms:
		await get_tree().process_frame
	return bool(_offline_done[0])

func _wait_connected(timeout_ms: int) -> bool:
	var t0 := Time.get_ticks_msec()
	while NetworkManager.mode != NetworkManager.Mode.CLIENT and Time.get_ticks_msec() - t0 <= timeout_ms:
		await get_tree().process_frame
	return NetworkManager.mode == NetworkManager.Mode.CLIENT

func _wait_in_room(want: bool, timeout_ms: int) -> bool:
	var t0 := Time.get_ticks_msec()
	while NetworkManager.in_room() != want and Time.get_ticks_msec() - t0 <= timeout_ms:
		await get_tree().process_frame
	return NetworkManager.in_room() == want

func _wait_room_listed(code: String, timeout_ms: int) -> bool:
	var t0 := Time.get_ticks_msec()
	while not _room_listed(code) and Time.get_ticks_msec() - t0 <= timeout_ms:
		await get_tree().process_frame
	return _room_listed(code)

func _wait_driving(timeout_ms: int) -> bool:
	var t0 := Time.get_ticks_msec()
	while NetworkManager.current_room_state() != "driving" and Time.get_ticks_msec() - t0 <= timeout_ms:
		await get_tree().process_frame
	return NetworkManager.current_room_state() == "driving"

func _wait_pickups(n: int, timeout_ms: int) -> bool:
	var t0 := Time.get_ticks_msec()
	while _pickup_results.size() < n and Time.get_ticks_msec() - t0 <= timeout_ms:
		await get_tree().process_frame
	return _pickup_results.size() >= n

func _wait_chat(n: int, timeout_ms: int) -> bool:
	var t0 := Time.get_ticks_msec()
	while _last_chat.size() < n and Time.get_ticks_msec() - t0 <= timeout_ms:
		await get_tree().process_frame
	return _last_chat.size() >= n

func _wait_route_results(n: int, timeout_ms: int) -> bool:
	var t0 := Time.get_ticks_msec()
	while _route_results.size() < n and Time.get_ticks_msec() - t0 <= timeout_ms:
		await get_tree().process_frame
	return _route_results.size() >= n

func _wait_error_text(timeout_ms: int) -> bool:
	var t0 := Time.get_ticks_msec()
	while _last_error_text == "" and Time.get_ticks_msec() - t0 <= timeout_ms:
		await get_tree().process_frame
	return _last_error_text != ""

func _route_claim() -> Dictionary:
	var d: Dictionary = {}
	d["route_id"] = "school_trip"
	d["passengers"] = 24
	d["fares"] = 5000
	d["satisfaction"] = 90.0
	d["perfect_stops"] = 3
	d["collisions"] = 0
	d["distance_km"] = 9.4
	d["stops_completed"] = 3
	d["time_s"] = 620
	d["completed"] = true
	return d

func _test_online_multiplayer() -> void:
	_section("online multiplayer")
	SaveManager.reset_profile()
	_pickup_results.clear()
	_route_results.clear()
	_last_chat.clear()
	NetworkManager.pickup_result.connect(_on_pickup_result)
	NetworkManager.route_result.connect(_on_route_result)
	NetworkManager.chat_received.connect(_on_chat_received)
	_offline_done = [false, {}]

	# Start a real headless dedicated server as a separate Godot process.
	var exe := OS.get_executable_path()
	var proj := ProjectSettings.globalize_path("res://")
	var args := PackedStringArray(["--headless", "--path", proj, "res://server/dedicated_server.tscn", "--", "--port=%d" % SERVER_PORT, "--exit-after=70"])
	var pid := OS.create_process(exe, args)
	_check(pid > 0, "dedicated server process spawned (pid=%d)" % pid)
	if pid <= 0:
		return
	# Give the server process time to boot and bind its UDP socket.
	await get_tree().create_timer(3.0).timeout

	NetworkManager.connect_to_server("127.0.0.1", SERVER_PORT)
	var connected: bool = await _wait_connected(9000)
	_check(connected, "client connects to the dedicated server over ENet")
	if not connected:
		OS.kill(pid)
		return
	# --- Create a public room -------------------------------------------------
	NetworkManager.create_room("Test Highway Room", true, "school_trip", "rain", "sunset")
	var joined: bool = await _wait_in_room(true, 6000)
	_check(joined, "room created and joined")
	if not joined:
		NetworkManager.disconnect_from_server()
		OS.kill(pid)
		return
	var info: Dictionary = NetworkManager.room_info
	_check(str(info.get("name", "")) == "Test Highway Room", "room name registered on the server")
	_check(str(info.get("route_id", "")) == "school_trip" and str(info.get("weather", "")) == "rain" and str(info.get("time", "")) == "sunset", "room settings stored on the server")
	_check(bool(info.get("is_public", false)) and str(info.get("state", "")) == "lobby", "room is public and in lobby state")
	_check(info.get("players", []).size() == 1 and int(info.get("you", -1)) == NetworkManager.my_player_id, "host is listed as the only player")
	_check(NetworkManager.is_host(), "creator is the room host")
	_check(str(info.get("code", "")).length() >= 4, "room has a shareable code (%s)" % str(info.get("code", "")))
	# --- Server list for lobby browsers --------------------------------------
	NetworkManager.request_rooms()
	var listed: bool = await _wait_room_listed(str(info.get("code", "")), 4000)
	_check(listed, "public room appears in the server browser list")
	# --- Start the drive as host ---------------------------------------------
	NetworkManager.start_game()
	var driving: bool = await _wait_driving(5000)
	_check(driving, "host starts the drive and server moves room to driving state")
	# --- Stream a legitimate vehicle state at the first stop -----------------
	var lane: Vector3 = WorldData.STOPS["city_stand"]["lane"]
	var state := NetRules.pack_state(lane, Quaternion.IDENTITY, 0.0, 0.0, 700.0, NetRules.FLAG_DOORS, 0.0, 1)
	NetworkManager.send_state(state)
	await get_tree().create_timer(0.25).timeout
	# --- Authoritative pickups ----------------------------------------------
	NetworkManager.request_pickup("city_stand")
	await _wait_pickups(1, 3000)
	_check(_pickup_results.size() >= 1 and bool(_pickup_results[0]["ok"]), "server accepts a valid stop pickup (doors open, stationary, in bay)")
	NetworkManager.request_pickup("city_stand")
	await _wait_pickups(2, 3000)
	_check(_pickup_results.size() >= 2 and bool(_pickup_results[1]["ok"]), "second pickup at the same stop is allowed")
	NetworkManager.request_pickup("city_stand")
	await _wait_pickups(3, 3000)
	_check(_pickup_results.size() >= 3 and not bool(_pickup_results[2]["ok"]) and str(_pickup_results[2]["reason"]) == "stop_already_served", "third pickup at the same stop is rejected by the server")
	# A pickup away from the stop bay is rejected.
	NetworkManager.request_pickup("forest")
	await _wait_pickups(4, 3000)
	_check(_pickup_results.size() >= 4 and not bool(_pickup_results[3]["ok"]), "pickup for a stop not on the room route is rejected")
	# --- Chat goes through the server filter ---------------------------------
	var chat_before := _last_chat.size()
	NetworkManager.send_chat("Namaste team, drive safe!")
	await _wait_chat(chat_before + 1, 3000)
	var chat_ok := false
	for e in _last_chat:
		if str(e.get("text", "")).contains("drive safe"):
			chat_ok = true
	_check(chat_ok, "chat message relayed back through the server")
	# --- Authoritative route result -----------------------------------------
	var money_before: int = int(SaveManager.get_money())
	var claim: Dictionary = _route_claim()
	NetworkManager.submit_route_result(claim)
	await _wait_route_results(1, 4000)
	if _route_results.size() >= 1:
		var rr: Dictionary = _route_results[0]
		_check(bool(rr.get("ok", false)), "server accepts a valid route completion")
		var expected: Dictionary = NetRules.authoritative_route_reward("school_trip", claim)
		_check(int(rr.get("total", -1)) == int(expected["total"]), "server payout matches the authoritative formula (%d)" % int(rr.get("total", -1)))
		_check(int(rr.get("fares", -1)) == mini(5000, int(expected["fares"])), "server recomputes fares from the cap")
	else:
		_check(false, "server responds to route submission")
	# Second submission in the same room is refused.
	NetworkManager.submit_route_result(claim)
	await _wait_route_results(2, 4000)
	_check(_route_results.size() >= 2 and not bool(_route_results[1].get("ok", true)) and str(_route_results[1].get("reason", "")) == "already_completed", "second route completion in the same room is rejected")
	_check(money_before == SaveManager.get_money(), "server payout is NOT credited client-side until GameWorld applies it")
	# --- Invite-only room flow: leave the room, create a private room ---------
	NetworkManager.leave_room()
	var left: bool = await _wait_in_room(false, 3000)
	_check(left, "leaving the room clears local room state")
	await get_tree().create_timer(0.3).timeout
	NetworkManager.request_rooms()
	var gone_t0 := Time.get_ticks_msec()
	while _room_listed(str(info.get("code", ""))) and Time.get_ticks_msec() - gone_t0 < 3000:
		await get_tree().process_frame
		if (Time.get_ticks_msec() - gone_t0) % 500 < 20:
			NetworkManager.request_rooms()
	_check(not _room_listed(str(info.get("code", ""))), "room disappears from browser list after the host leaves")
	NetworkManager.create_room("Private Test", false, "village_link", "fog", "morning")
	var joined_private: bool = await _wait_in_room(true, 5000)
	_check(joined_private and not bool(NetworkManager.room_info.get("is_public", true)), "private room created and marked invite-only")
	# Joining a non-existent room code returns a clean server error.
	NetworkManager.leave_room()
	await get_tree().create_timer(0.3).timeout
	_last_error_text = ""
	NetworkManager.server_error.connect(_on_server_error)
	NetworkManager.join_room("ZZZZZZ")
	await _wait_error_text(3000)
	_check(_last_error_text != "", "joining an unknown room code returns a server error")
	# --- Disconnect + cleanup -------------------------------------------------
	NetworkManager.disconnect_from_server()
	await get_tree().create_timer(0.3).timeout
	_check(NetworkManager.mode == NetworkManager.Mode.OFFLINE, "client disconnects cleanly")
	if pid > 0:
		OS.kill(pid)
	await get_tree().create_timer(0.2).timeout

class_name GameWorld
extends Node3D
## One live driving session: procedural world + weather + player bus + traffic +
## passengers + route logic + HUD, plus the online wiring that spawns remote
## drivers, streams the local bus state at 10 Hz and handles reconnects.

signal exit_requested(online: bool)
signal restart_requested()

const STATE_SEND_INTERVAL := 0.1
const REMOTE_COLORS := [Color("#60A5FA"), Color("#2DD4BF"), Color("#F472B6"), Color("#FBBF24"), Color("#C084FC"), Color("#4ADE80"), Color("#FB923C")]

var config: Dictionary = {}
var is_online := false
var world: IndianWorld
var weather: WeatherController
var bus: BusController
var camera: BusCamera
var bus_audio: BusAudio
var traffic: TrafficSystem
var passengers: PassengerSystem
var route: RouteManager
var hud: GameHud
var remote_buses: Dictionary = {}
var _remote_names: Dictionary = {}
var _remote_root: Node3D
var _send_timer := 0.0
var _touch: TouchControls
var _leaving := false
var _exhaust_fx: CPUParticles3D
var _spray_fx: CPUParticles3D
var _dust_fx: CPUParticles3D
var _spark_fx: CPUParticles3D
var _ambience_timer := 0.0
var _seed := 4242
var _route_id := "city_express"
var _weather_id := "sunny"
var _time_id := "noon"
var _built := false

func configure(cfg: Dictionary) -> void:
	config = cfg.duplicate(true)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	is_online = bool(config.get("online", false))
	_route_id = str(config.get("route_id", "free_roam"))
	_weather_id = str(config.get("weather", "sunny"))
	_time_id = str(config.get("time", "noon"))
	_seed = int(config.get("seed", 4242))
	if is_online:
		var ri: Dictionary = NetworkManager.room_info
		_route_id = str(ri.get("route_id", _route_id))
		_weather_id = str(ri.get("weather", _weather_id))
		_time_id = str(ri.get("time", _time_id))
		_seed = int(ri.get("seed", _seed))
	_build_world()
	_build_player_bus()
	_build_gameplay()
	_build_hud()
	if is_online:
		_wire_online()
		_sync_remote_players()
	_built = true

# ===========================================================================
# World / bus / systems
# ===========================================================================

func _build_world() -> void:
	world = IndianWorld.new()
	world.name = "IndianWorld"
	add_child(world)
	world.build()
	# Ground collider: the visible ground is a plane mesh, this gives the
	# CharacterBody3D bus something solid to rest and drive on (layer 1).
	var ground := StaticBody3D.new()
	ground.name = "GroundCollider"
	ground.collision_layer = 1
	ground.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1400.0, 2.0, 1200.0)
	cs.shape = shape
	cs.position = Vector3(0.0, -1.0, 30.0)
	ground.add_child(cs)
	add_child(ground)
	_remote_root = Node3D.new()
	_remote_root.name = "RemoteBuses"
	add_child(_remote_root)
	# Weather + time
	weather = WeatherController.new()
	weather.name = "Weather"
	add_child(weather)
	weather.setup(world)
	weather.set_weather(_weather_id, _time_id, true)

func _local_bus_id() -> String:
	var fallback := SaveManager.selected_bus_id()
	if is_online:
		var me: int = int(NetworkManager.my_player_id)
		for p in NetworkManager.room_info.get("players", []):
			if int(p.get("id", -1)) == me:
				var bid := str(p.get("bus_id", fallback))
				if GameData.BUSES.has(bid):
					return bid
	return fallback if GameData.BUSES.has(fallback) else "ordinary"

func _player_index_of(uid: int) -> int:
	var players: Array = NetworkManager.room_info.get("players", [])
	for i in range(players.size()):
		if int(players[i].get("id", -1)) == uid:
			return i
	return 0

func _start_progress_for(index: int) -> float:
	var stops: Array = GameData.get_route(_route_id)["stops"] if GameData.ROUTES.has(_route_id) else GameData.get_route("city_express")["stops"]
	var first_stop: String = str(stops[0])
	var behind := 55.0
	if is_online:
		# Online drivers line up behind the first stop, each 8 m apart.
		behind = 26.0 + float(maxi(0, index)) * 8.0
	return fposmod(WorldData.stop_progress(first_stop) - behind, WorldData.loop_length())

func _build_player_bus() -> void:
	var bus_id := _local_bus_id()
	var stats := GameData.get_stats(bus_id, SaveManager.get_upgrades(bus_id))
	var custom := SaveManager.get_custom(bus_id)
	bus = BusController.new()
	bus.name = "PlayerBus"
	add_child(bus)
	bus.setup(stats, custom, false)
	var pinfo := WorldData.point_along_loop(_start_progress_for(_player_index_of(NetworkManager.my_player_id) if is_online else 0), WorldData.LANE_OFFSET)
	bus.place_at(pinfo["pos"], WorldData.heading_yaw(pinfo["dir"]))
	bus.grip_mult = weather.grip_mult
	# Sensible automatic accessories for the shift conditions.
	if weather.is_wet():
		bus.set_wipers(true)
	if weather.hour >= 17.4 or weather.hour <= 6.4:
		bus.set_headlights(true)

func _build_gameplay() -> void:
	passengers = PassengerSystem.new()
	passengers.name = "Passengers"
	add_child(passengers)
	passengers.setup(bus, world.stop_anchors)
	route = RouteManager.new()
	route.name = "RouteManager"
	add_child(route)
	route.setup(bus, passengers)
	if _route_id == "free_roam" and not is_online:
		route.route_id = "free_roam"
		route.route = {}
	else:
		route.start(_route_id, is_online, _seed)
	traffic = TrafficSystem.new()
	traffic.name = "Traffic"
	add_child(traffic)
	traffic.setup(bus, Settings.traffic_count(), _seed & 0x7FFFFFFF)
	traffic.set_hits_enabled(true)
	traffic.active = true
	traffic.vehicle_hit.connect(_on_vehicle_hit)
	# Camera
	camera = BusCamera.new()
	camera.name = "BusCamera"
	add_child(camera)
	camera.attach(bus)
	camera.set_mode(int(Settings.get_value("camera_mode")))
	# Audio
	bus_audio = BusAudio.new()
	bus_audio.name = "BusAudio"
	add_child(bus_audio)
	bus_audio.setup(bus)
	bus_audio.set_weather(_weather_id)
	weather.set_follow(bus)
	_build_bus_particles()
	if AudioManager != null and AudioManager.has_method("play_music"):
		var track := "highway_sunrise"
		if _time_id == "night":
			track = "night_drive"
		elif _weather_id in ["rain", "heavy_rain"]:
			track = "monsoon_mood"
		elif _route_id in ["river_ghat_shuttle", "hilltop_express"]:
			track = "ghat_serenity"
		elif _route_id in ["village_link", "school_trip"]:
			track = "village_morning"
		elif _route_id in ["city_express", "grand_bharat_tour"]:
			track = "city_express_theme"
		AudioManager.play_music(track)
	# Signals
	if not bus.collision_occurred.is_connected(_on_bus_collision):
		bus.collision_occurred.connect(_on_bus_collision)
	if not bus.impact_feedback.is_connected(_on_impact_feedback):
		bus.impact_feedback.connect(_on_impact_feedback)
	if bus.has_signal("refueled") and not bus.refueled.is_connected(_on_bus_refueled):
		bus.refueled.connect(_on_bus_refueled)
	if route != null and not route.stop_completed.is_connected(_on_stop_completed_audio):
		route.stop_completed.connect(_on_stop_completed_audio)

func _build_bus_particles() -> void:
	if bus == null:
		return
	var is_ev := str(bus.engine_type) == "electric"
	if not is_ev:
		_exhaust_fx = _make_fx_node("ExhaustSmoke", 24, 0.9, Color(0.28, 0.28, 0.30, 0.34), Vector2(0.32, 0.32), Vector3(-0.95, 0.45, bus.body_length * 0.5 + 0.1), Vector3(0.0, 0.6, 1.4), 0.7)
		bus.add_child(_exhaust_fx)
	_spray_fx = _make_fx_node("TireRainSpray", 36, 0.48, Color(0.84, 0.91, 0.98, 0.38), Vector2(0.38, 0.38), Vector3(0.0, 0.25, 2.2), Vector3(0.0, 0.8, 3.2), -2.2)
	_spray_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_spray_fx.emission_box_extents = Vector3(1.15, 0.1, 0.4)
	bus.add_child(_spray_fx)
	_dust_fx = _make_fx_node("OffroadDust", 28, 0.75, Color(0.68, 0.58, 0.44, 0.34), Vector2(0.55, 0.55), Vector3(0.0, 0.25, 2.4), Vector3(0.0, 0.9, 2.2), 0.2)
	_dust_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dust_fx.emission_box_extents = Vector3(1.15, 0.1, 0.4)
	bus.add_child(_dust_fx)
	_spark_fx = _make_fx_node("ImpactSparks", 18, 0.32, Color(1.0, 0.76, 0.24, 0.9), Vector2(0.09, 0.09), Vector3(0.0, 1.1, -bus.body_length * 0.5), Vector3(0.0, 3.5, 0.0), -11.0)
	_spark_fx.one_shot = true
	_spark_fx.explosiveness = 0.95
	bus.add_child(_spark_fx)

func _make_fx_node(fx_name: String, amount: int, life: float, col: Color, sz: Vector2, pos: Vector3, vel_dir: Vector3, grav_y: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = fx_name
	p.emitting = false
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.position = pos
	p.direction = vel_dir.normalized() if vel_dir.length() > 0.01 else Vector3.UP
	p.spread = 32.0
	p.gravity = Vector3(0.0, grav_y, 0.0)
	p.initial_velocity_min = maxf(0.8, vel_dir.length() * 0.5)
	p.initial_velocity_max = maxf(1.8, vel_dir.length() * 1.4)
	p.scale_amount_min = 0.65
	p.scale_amount_max = 1.65
	var q := QuadMesh.new()
	q.size = sz
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.disable_receive_shadows = true
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

func _update_fx_and_ambience(delta: float) -> void:
	if bus == null or weather == null:
		return
	var spd: float = absf(bus.speed)
	var is_low := str(Settings.get_value("quality")) == "low"
	if _exhaust_fx != null:
		_exhaust_fx.emitting = (not is_low) and (bus.throttle_smooth > 0.12 or spd > 1.2)
	if _spray_fx != null:
		_spray_fx.emitting = (not is_low) and weather.is_wet() and spd > 4.0
	if _dust_fx != null:
		_dust_fx.emitting = (not is_low) and (not bus.surface_on_road) and spd > 2.5
	_ambience_timer += delta
	if _ambience_timer >= 2.0:
		_ambience_timer = 0.0
		if AudioManager != null and AudioManager.has_method("set_ambience"):
			var p := bus.global_position
			var amb := "highway"
			if weather.weather_id in ["rain", "heavy_rain"]:
				amb = "monsoon"
			elif p.x < -158.0 and p.z > -130.0 and p.z < 130.0:
				amb = "city"
			elif p.z > 125.0 and p.x < -15.0:
				amb = "forest"
			elif p.z > 125.0 and p.x >= 10.0:
				amb = "village"
			elif weather.time_id == "night":
				amb = "night"
			AudioManager.set_ambience(amb, -13.0)

func _build_hud() -> void:
	hud = GameHud.new()
	hud.name = "HUD"
	add_child(hud)
	hud.bind_world(bus, route, passengers, weather, camera, is_online)
	hud.pause_requested.connect(_on_pause_requested)
	hud.restart_requested.connect(_on_restart_requested)
	hud.leave_requested.connect(_on_leave_requested)
	hud.chat_submitted.connect(_on_chat_submitted)
	hud.touch_action.connect(_on_touch_action)
	hud.horn_changed.connect(_on_horn_changed)
	_touch = hud.touch

# ===========================================================================
# Per-frame
# ===========================================================================

func _physics_process(_delta: float) -> void:
	if bus == null or hud == null:
		return
	var done: bool = route.phase == RouteManager.Phase.DONE or hud.is_results_visible()
	if done:
		# Hold the bus on its brakes once the shift has ended.
		bus.set_inputs(0.0, 1.0, 0.0, true)
		if _touch != null:
			_touch.set_enabled(false)
		return
	var throttle := Input.get_action_strength("accelerate")
	var brake := Input.get_action_strength("brake")
	var steer := Input.get_action_strength("steer_right") - Input.get_action_strength("steer_left")
	var handbrake := Input.is_action_pressed("handbrake")
	if _touch != null and _touch.enabled:
		throttle = maxf(throttle, _touch.throttle_value)
		brake = maxf(brake, _touch.brake_value)
		steer += _touch.steer_value
		handbrake = handbrake or _touch.handbrake_on
	steer = clampf(steer * float(Settings.get_value("steer_sensitivity")), -1.0, 1.0)
	bus.set_inputs(throttle, brake, steer, handbrake)
	var horn := Input.is_action_pressed("horn")
	if _touch != null and _touch.enabled and _touch.horn_held:
		horn = true
	bus.set_horn(horn)

func _process(delta: float) -> void:
	if not _built:
		return
	_update_fx_and_ambience(delta)
	if is_online:
		_send_timer += delta
		if _send_timer >= STATE_SEND_INTERVAL:
			_send_timer = 0.0
			if NetworkManager.in_room() and NetworkManager.current_room_state() == "driving":
				NetworkManager.send_state(bus.get_net_state())
	if hud != null and hud.minimap != null:
		var remotes: Array = []
		for uid in remote_buses:
			var rb: BusController = remote_buses[uid]
			if is_instance_valid(rb):
				remotes.append({"pos": rb.global_position, "color_idx": int(uid) % REMOTE_COLORS.size()})
		hud.minimap.remote_players = remotes
		var tp: Array = []
		if traffic != null:
			for v in traffic.vehicles:
				var node: Node3D = v.get("node")
				if is_instance_valid(node):
					tp.append(node.global_position)
		hud.minimap.traffic_points = tp

# ===========================================================================
# Keyboard + touch actions
# ===========================================================================

func _unhandled_input(event: InputEvent) -> void:
	if bus == null or hud == null or not (event is InputEventKey):
		return
	if not event.pressed or event.echo:
		return
	if hud.is_chat_open() or hud.is_results_visible() or hud.is_paused_menu_open():
		return
	if event.is_action_pressed("gear_up"):
		if not bus.shift_up() and bus.gearbox == "manual":
			hud.show_hint("Cannot upshift yet — wait for the revs to settle.", 1.8)
	elif event.is_action_pressed("gear_down"):
		if not bus.shift_down() and bus.gearbox == "manual":
			hud.show_hint("Too fast to downshift safely.", 1.8)
	elif event.is_action_pressed("reverse_toggle"):
		if not bus.toggle_reverse():
			hud.show_hint("Stop the bus before changing direction.", 2.0)
	elif event.is_action_pressed("gear_mode"):
		_toggle_gear_mode()
	elif event.is_action_pressed("toggle_doors"):
		_toggle_doors()
	elif event.is_action_pressed("headlights"):
		bus.toggle_headlights()
	elif event.is_action_pressed("indicators"):
		_cycle_indicator()
	elif event.is_action_pressed("hazard_lights"):
		bus.toggle_hazard()
	elif event.is_action_pressed("camera_next"):
		_cycle_camera()
	elif event.is_action_pressed("wipers"):
		bus.set_wipers(not bus.wipers_on)
	elif event.is_action_pressed("ignition"):
		var on := bus.toggle_engine()
		hud.show_hint("Engine ON" if on else "Engine OFF — press I or ENG to start.", 1.8)

func _on_touch_action(action: String) -> void:
	if bus == null or hud == null:
		return
	if hud.is_paused_menu_open() or hud.is_results_visible() or hud.is_chat_open():
		return
	match action:
		"gear_up":
			if not bus.shift_up() and bus.gearbox == "manual":
				hud.show_hint("Cannot upshift yet — wait for the revs to settle.", 1.8)
		"gear_down":
			if not bus.shift_down() and bus.gearbox == "manual":
				hud.show_hint("Too fast to downshift safely.", 1.8)
		"reverse":
			if not bus.toggle_reverse():
				hud.show_hint("Stop the bus before changing direction.", 2.0)
		"doors":
			_toggle_doors()
		"lights":
			bus.toggle_headlights()
		"ind_left":
			if bus.hazard_on:
				bus.toggle_hazard()
			bus.toggle_indicator_left()
		"ind_right":
			if bus.hazard_on:
				bus.toggle_hazard()
			bus.toggle_indicator_right()
		"hazard":
			bus.toggle_hazard()
		"wipers":
			bus.set_wipers(not bus.wipers_on)
		"ignition":
			var on := bus.toggle_engine()
			hud.show_hint("Engine ON" if on else "Engine OFF — tap ENG to start.", 1.8)
		"camera":
			_cycle_camera()

func _on_horn_changed(held: bool) -> void:
	if bus != null:
		bus.set_horn(held)

func _toggle_gear_mode() -> void:
	if bus.gearbox == "automatic":
		bus.gearbox = "manual"
		hud.show_hint("Gearbox: MANUAL — shift with G+ / G− (E / Q).", 2.4)
	else:
		bus.gearbox = "automatic"
		if not bus.reverse_mode:
			bus.gear = 1
		hud.show_hint("Gearbox: AUTOMATIC — shifts are handled for you.", 2.4)

func _toggle_doors() -> void:
	if bus.door_open:
		bus.set_doors(false)
	elif absf(bus.speed) <= 1.6:
		bus.set_doors(true)
	else:
		hud.show_hint("Stop the bus before opening the doors.", 2.0)

func _cycle_indicator() -> void:
	if bus.hazard_on:
		bus.toggle_hazard()
	elif bus.indicator_left:
		bus.toggle_indicator_right()
	elif bus.indicator_right:
		bus.toggle_indicator_right()
	else:
		bus.toggle_indicator_left()

func _cycle_camera() -> void:
	if camera == null:
		return
	var idx := camera.next_mode()
	Settings.set_value("camera_mode", idx)
	hud.show_hint("Camera: " + camera.mode_name(), 1.2, "HudPanel")

# ===========================================================================
# Collisions / pause / exit
# ===========================================================================

func _on_bus_collision(strength: float) -> void:
	if route != null:
		route.notify_collision(strength)

func _on_bus_refueled(_litres: float) -> void:
	if hud != null:
		hud.show_hint("Refueling… Tank %d%%" % int(round(bus.fuel)), 1.6, "GoodPanel")

func _on_stop_completed_audio(_sid: String, _idx: int, _b: int, _a: int, _p: bool) -> void:
	if bus_audio != null and bus_audio.has_method("play_stop_announcement"):
		bus_audio.play_stop_announcement()

func _on_impact_feedback(strength: float) -> void:
	if camera != null:
		camera.add_shake(clampf(strength * 0.04, 0.12, 0.7))
	if _spark_fx != null and strength >= 3.5:
		_spark_fx.restart()
		_spark_fx.emitting = true

func _on_vehicle_hit(strength: float, kind: String) -> void:
	if bus == null or hud == null:
		return
	if route != null and (route.phase == RouteManager.Phase.DONE):
		return
	bus.external_impact(strength)
	hud.show_hint("Traffic collision with a %s! Drive carefully." % kind, 2.2, "DangerPanel")

func _on_pause_requested(paused: bool) -> void:
	get_tree().paused = paused

func _on_restart_requested() -> void:
	get_tree().paused = false
	restart_requested.emit()

func _on_chat_submitted(text: String) -> void:
	if is_online:
		NetworkManager.send_chat(text)

func _on_leave_requested() -> void:
	if _leaving:
		return
	_leaving = true
	get_tree().paused = false
	if is_online and NetworkManager.in_room():
		NetworkManager.leave_room()
	exit_requested.emit(is_online)

# ===========================================================================
# Online multiplayer
# ===========================================================================

func _wire_online() -> void:
	NetworkManager.player_state.connect(_on_player_state)
	NetworkManager.player_joined.connect(_on_player_joined)
	NetworkManager.player_left.connect(_on_player_left)
	NetworkManager.lobby_updated.connect(_on_lobby_updated)
	NetworkManager.reconnected.connect(_on_reconnected)
	NetworkManager.connection_failed.connect(_on_connection_lost)
	NetworkManager.disconnected_from_server.connect(_on_disconnected)

func _sync_remote_players() -> void:
	var me: int = int(NetworkManager.my_player_id)
	for uid in remote_buses.keys():
		_remove_remote(uid)
	for p in NetworkManager.room_info.get("players", []):
		var pid := int(p.get("id", -1))
		if pid == me or pid < 0:
			continue
		_spawn_remote(p)

func _spawn_remote(p: Dictionary) -> void:
	var uid := int(p.get("id", -1))
	if uid < 0 or remote_buses.has(uid):
		return
	var bus_id := str(p.get("bus_id", "ordinary"))
	if not GameData.BUSES.has(bus_id):
		bus_id = "ordinary"
	var spec := GameData.get_bus(bus_id)
	var custom := GameData.default_custom(bus_id)
	custom["company"] = str(p.get("company", "Bharat Yatra"))
	var rb := BusController.new()
	rb.name = "Remote_%d" % uid
	_remote_root.add_child(rb)
	rb.setup(spec, custom, true)
	var pinfo := WorldData.point_along_loop(_start_progress_for(_player_index_of(uid)), WorldData.LANE_OFFSET)
	rb.place_at(pinfo["pos"], WorldData.heading_yaw(pinfo["dir"]))
	remote_buses[uid] = rb
	# Floating nameplate so other drivers are easy to spot.
	var plate := Label3D.new()
	plate.text = str(p.get("name", "Driver"))
	plate.font = UIFactory.font("bold")
	plate.font_size = 56
	plate.pixel_size = 0.0045
	plate.outline_size = 14
	plate.outline_modulate = Color(0.02, 0.03, 0.06, 0.95)
	plate.modulate = REMOTE_COLORS[int(uid) % REMOTE_COLORS.size()]
	plate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	plate.no_depth_test = true
	plate.fixed_size = false
	plate.position = Vector3(0.0, 4.1, 0.0)
	plate.render_priority = 3
	rb.add_child(plate)
	_remote_names[uid] = plate

func _remove_remote(uid: int) -> void:
	if remote_buses.has(uid):
		var rb = remote_buses[uid]
		remote_buses.erase(uid)
		if is_instance_valid(rb):
			rb.queue_free()
	if _remote_names.has(uid):
		var plate = _remote_names[uid]
		_remote_names.erase(uid)
		if is_instance_valid(plate):
			plate.queue_free()
	if hud != null and hud.is_online:
		hud.show_hint("A driver left the convoy.", 2.0, "HudPanel")

func _on_player_state(uid: int, state: PackedFloat32Array) -> void:
	if not remote_buses.has(uid):
		return
	var rb: BusController = remote_buses[uid]
	if is_instance_valid(rb):
		rb.apply_remote_state(state, get_process_delta_time())

func _on_player_joined(p: Dictionary) -> void:
	if not is_online or NetworkManager.current_room_state() != "driving":
		return
	var uid := int(p.get("id", -1))
	if uid == NetworkManager.my_player_id or uid < 0:
		return
	_spawn_remote(p)
	if hud != null:
		hud.show_hint("%s joined the drive." % str(p.get("name", "A driver")), 2.4, "HudPanel")

func _on_player_left(uid: int) -> void:
	_remove_remote(uid)

func _on_lobby_updated(info: Dictionary) -> void:
	# Online rooms only ever go lobby -> driving; stay robust if the state changes.
	if str(info.get("state", "lobby")) != "driving":
		return

func _on_reconnected() -> void:
	# A reconnect keeps the same uid and room; resync remote buses and clear any
	# pending pickup flag that was stuck when the socket dropped.
	if route != null:
		route._service_pending = false
	_sync_remote_players()

func _on_connection_lost(reason: String) -> void:
	if not is_online or _leaving:
		return
	_leaving = true
	get_tree().paused = false
	if hud != null:
		hud.show_hint(reason, 3.0, "DangerPanel")
	exit_requested.emit(true)

func _on_disconnected(reason: String) -> void:
	if not is_online or _leaving:
		return
	_leaving = true
	get_tree().paused = false
	if hud != null:
		hud.show_hint(reason, 3.0, "DangerPanel")
	exit_requested.emit(true)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and not is_online and _built:
		if get_tree() != null:
			get_tree().paused = true
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		Settings.apply_render_settings()

func _exit_tree() -> void:
	if get_tree() != null:
		get_tree().paused = false

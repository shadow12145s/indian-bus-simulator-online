extends Node3D
## Application shell: 3D showroom stage behind the menu screens, screen switching,
## loading overlay, launching offline/online GameWorld sessions and returning.

const SCREEN_SCRIPTS := {
	"home": "res://scripts/ui/menu_home.gd",
	"play": "res://scripts/ui/menu_play.gd",
	"online": "res://scripts/ui/menu_online.gd",
	"garage": "res://scripts/ui/menu_garage.gd",
	"buses": "res://scripts/ui/menu_buses.gd",
	"settings": "res://scripts/ui/menu_settings.gd",
	"profile": "res://scripts/ui/menu_profile.gd",
}

var _stage: Node3D
var _turntable: Node3D
var _stage_cam: Camera3D
var _showcase_bus: BusController
var _showcase_id := ""
var _stage_angle := 0.0
var _ui_layer: CanvasLayer
var _screen_root: Control
var _screen: Control
var _screen_name := ""
var _loading: Control
var _loading_label: Label
var _loading_time := 0.0
var _game: GameWorld
var _last_config: Dictionary = {}
var _starting := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_stage()
	_build_ui()
	_connect_network()
	_show_screen("home")

# ===========================================================================
# 3D showroom stage
# ===========================================================================

func _build_stage() -> void:
	_stage = Node3D.new()
	_stage.name = "ShowroomStage"
	add_child(_stage)
	# Environment
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("#0A1A33")
	sm.sky_horizon_color = Color("#1D3A63")
	sm.ground_horizon_color = Color("#16263F")
	sm.ground_bottom_color = Color("#070E1A")
	sm.sun_angle_max = 18.0
	sm.sun_curve = 0.1
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#8FA6C8")
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.fog_enabled = true
	env.fog_density = 0.012
	env.fog_light_color = Color("#0E2038")
	env.fog_sky_affect = 0.4
	var we := WorldEnvironment.new()
	we.environment = env
	_stage.add_child(we)

	# Floor
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(90, 90)
	floor_mi.mesh = pm
	floor_mi.material_override = _std(Color("#0B1526"), 0.35, 0.35)
	floor_mi.position = Vector3(0, 0, 0)
	_stage.add_child(floor_mi)

	# Turntable pedestal
	_turntable = Node3D.new()
	_turntable.name = "Turntable"
	_stage.add_child(_turntable)
	var base := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 6.6
	cm.bottom_radius = 6.9
	cm.height = 0.22
	cm.radial_segments = 48
	base.mesh = cm
	base.material_override = _std(Color("#111C2E"), 0.3, 0.55)
	base.position = Vector3(0, 0.11, 0)
	_stage.add_child(base)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 6.55
	tm.outer_radius = 6.72
	tm.rings = 64
	tm.ring_segments = 8
	ring.mesh = tm
	ring.material_override = _std(Color("#FF9F1C"), 0.4, 0.2, Color("#FF9F1C"), 0.9)
	ring.position = Vector3(0, 0.23, 0)
	_stage.add_child(ring)

	# Sunset-inspired hero lighting (Reference Image 1)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-24, 48, 0)
	key.light_color = Color("#FFC682")
	key.light_energy = 1.65
	key.shadow_enabled = bool(Settings.get_value("shadows"))
	key.directional_shadow_max_distance = 42.0
	_stage.add_child(key)
	var rim := OmniLight3D.new()
	rim.position = Vector3(6.5, 4.4, -6.0)
	rim.light_color = Color("#FF8A3D")
	rim.light_energy = 6.2
	rim.omni_range = 24.0
	_stage.add_child(rim)
	var warm := OmniLight3D.new()
	warm.position = Vector3(-6.2, 3.0, 5.2)
	warm.light_color = Color("#FFD08A")
	warm.light_energy = 3.6
	warm.omni_range = 20.0
	_stage.add_child(warm)
	var fill := OmniLight3D.new()
	fill.position = Vector3(2.0, 5.8, 7.2)
	fill.light_color = Color("#A8C8FF")
	fill.light_energy = 2.4
	fill.omni_range = 22.0
	_stage.add_child(fill)

	# Centered hero framing (top bar + bottom action bar leave the center wide open)
	_stage_cam = Camera3D.new()
	_stage_cam.name = "StageCamera"
	_stage_cam.fov = 44.0
	_stage_cam.near = 0.1
	_stage_cam.far = 120.0
	_stage.add_child(_stage_cam)
	_stage_cam.position = Vector3(0.0, 2.6, 15.2)
	_stage_cam.h_offset = -0.35
	_stage_cam.look_at_from_position(_stage_cam.position, Vector3(0.0, 1.55, 0.0), Vector3.UP)
	_stage_cam.current = true
	Settings.quality_changed.connect(func() -> void:
		if _stage_cam != null:
			_stage_cam.far = clampf(Settings.camera_far() * 0.6, 60.0, 200.0))
	_turntable.rotation.y = 0.62

func _std(color: Color, roughness: float, metallic: float, emission: Color = Color.BLACK, energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = energy
	return m

func _showcase_bus_custom(bus_id: String) -> Dictionary:
	if SaveManager.owns_bus(bus_id):
		return SaveManager.get_custom(bus_id)
	return GameData.default_custom(bus_id)

func _set_showcase(bus_id: String) -> void:
	if not GameData.BUSES.has(bus_id) or bus_id == _showcase_id:
		return
	_showcase_id = bus_id
	if _showcase_bus != null and is_instance_valid(_showcase_bus):
		_showcase_bus.queue_free()
		_showcase_bus = null
	var spec := GameData.get_bus(bus_id)
	var upgrades: Dictionary = SaveManager.get_upgrades(bus_id) if SaveManager.owns_bus(bus_id) else {}
	var stats := GameData.get_stats(bus_id, upgrades)
	_showcase_bus = BusController.new()
	_showcase_bus.name = "ShowcaseBus"
	_turntable.add_child(_showcase_bus)
	_showcase_bus.setup(stats, _showcase_bus_custom(bus_id), true)
	_showcase_bus.position = Vector3(0.0, 0.22, 0.0)

func _set_stage_mode(showroom: bool) -> void:
	_stage.visible = showroom
	_stage_cam.current = showroom

func _process(delta: float) -> void:
	if _stage.visible and _turntable != null:
		_stage_angle = wrapf(_stage_angle + delta * 0.22, 0.0, TAU)
		_turntable.rotation.y = 0.62 + _stage_angle
	if _loading != null and _loading.visible:
		_loading_time += delta
		var dots := int(_loading_time * 3.0) % 4
		if _loading_label != null:
			_loading_label.text = "Building the city, highway, village and forest" + ".".repeat(dots)

# ===========================================================================
# UI layer
# ===========================================================================

func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "UI"
	_ui_layer.layer = 10
	add_child(_ui_layer)
	_screen_root = Control.new()
	_screen_root.name = "Screens"
	_screen_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIFactory.full_rect(_screen_root)
	_ui_layer.add_child(_screen_root)
	_loading = _build_loading_overlay()
	_ui_layer.add_child(_loading)

func _build_loading_overlay() -> Control:
	var overlay := ColorRect.new()
	overlay.name = "LoadingOverlay"
	overlay.color = Color("#050B14")
	UIFactory.full_rect(overlay)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.visible = false
	var center := CenterContainer.new()
	UIFactory.full_rect(center)
	overlay.add_child(center)
	var v := UIFactory.vbox(10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(v)
	var brand := UIFactory.label("INDIAN BUS", "HeroLabel", 54)
	brand.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(brand)
	var brand2 := UIFactory.label("SIMULATOR ONLINE", "HeroLabel", 54, UIFactory.C_AMBER)
	brand2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(brand2)
	var hindi := UIFactory.label("भारत की सड़कों पर · तैयारी हो रही है", "HindiLabel", 18, UIFactory.C_GOLD)
	hindi.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(hindi)
	v.add_child(UIFactory.spacer(false, false, Vector2(0, 10)))
	_loading_label = UIFactory.label("Building the city, highway, village and forest", "MutedLabel", 16, UIFactory.C_TEXT)
	_loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading_label.custom_minimum_size.x = 520
	v.add_child(_loading_label)
	var tip := UIFactory.wrapped("Tip: brake early for stops, open the doors when stopped, and keep passengers comfortable for a higher payout.", "SmallLabel", 520)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.add_theme_color_override("font_color", UIFactory.C_DIM)
	v.add_child(tip)
	return overlay

func _set_loading(on: bool) -> void:
	_loading.visible = on
	_loading_time = 0.0

func _clear_screen() -> void:
	if _screen != null and is_instance_valid(_screen):
		_screen.queue_free()
	_screen = null
	_screen_name = ""

func _show_screen(screen_name: String) -> void:
	if _game != null:
		return
	if not SCREEN_SCRIPTS.has(screen_name):
		screen_name = "home"
	_clear_screen()
	_screen_name = screen_name
	var script: Script = load(SCREEN_SCRIPTS[screen_name])
	_screen = script.new()
	_screen.name = "Screen_" + screen_name
	UIFactory.full_rect(_screen)
	_screen_root.add_child(_screen)
	if _screen.has_signal("navigate"):
		_screen.connect("navigate", Callable(self, "_on_navigate"))
	if _screen.has_signal("launch_game"):
		_screen.connect("launch_game", Callable(self, "_on_launch_game"))
	if _screen.has_signal("bus_preview"):
		_screen.connect("bus_preview", Callable(self, "_set_showcase"))
	_set_stage_mode(true)
	# Home shows the selected bus; other screens start from the selected bus
	# and update it through their bus_preview signal.
	if screen_name == "home":
		_showcase_id = ""
		_set_showcase(SaveManager.selected_bus_id())
	elif _showcase_id == "":
		_set_showcase(SaveManager.selected_bus_id())

func _on_navigate(screen_name: String) -> void:
	_show_screen(screen_name)

# ===========================================================================
# Launching + leaving a driving session
# ===========================================================================

func _on_launch_game(cfg: Dictionary) -> void:
	if _starting or _game != null:
		return
	_start_session(cfg)

func _connect_network() -> void:
	NetworkManager.room_joined.connect(_on_room_joined)
	NetworkManager.lobby_updated.connect(_on_lobby_updated)

func _room_wants_driving(info: Dictionary) -> bool:
	return str(info.get("state", "lobby")) == "driving"

func _on_room_joined(info: Dictionary) -> void:
	if _screen_name == "online" and _game == null and not _starting and _room_wants_driving(info):
		_start_session({"online": true})

func _on_lobby_updated(info: Dictionary) -> void:
	if _screen_name == "online" and _game == null and not _starting and _room_wants_driving(info):
		_start_session({"online": true})

func _start_session(cfg: Dictionary) -> void:
	if _starting or _game != null:
		return
	_starting = true
	_last_config = cfg.duplicate(true)
	var online: bool = bool(cfg.get("online", false))
	if not online:
		_clear_screen()
		_set_stage_mode(false)
		_set_loading(true)
		await get_tree().process_frame
		await get_tree().process_frame
		if not is_inside_tree():
			return
		_game = GameWorld.new()
		_game.name = "GameWorld"
		_game.configure(_last_config)
		add_child(_game)
		_game.exit_requested.connect(_on_game_exit)
		_game.restart_requested.connect(_on_game_restart)
		await get_tree().process_frame
		await get_tree().process_frame
		_set_loading(false)
		_starting = false
	else:
		_clear_screen()
		_set_stage_mode(false)
		_set_loading(true)
		await get_tree().process_frame
		await get_tree().process_frame
		if not is_inside_tree():
			return
		if not NetworkManager.in_room():
			_set_loading(false)
			_starting = false
			_show_screen("online")
			return
		_game = GameWorld.new()
		_game.name = "GameWorld"
		_game.configure({"online": true})
		add_child(_game)
		_game.exit_requested.connect(_on_game_exit)
		_game.restart_requested.connect(_on_game_restart)
		await get_tree().process_frame
		await get_tree().process_frame
		_set_loading(false)
		_starting = false

func _on_game_restart() -> void:
	if _game == null or bool(_last_config.get("online", false)):
		return
	var cfg := _last_config.duplicate(true)
	cfg["seed"] = (int(Time.get_unix_time_from_system()) & 0x7FFFFFFF) ^ int(Time.get_ticks_msec())
	_free_game()
	_start_session(cfg)

func _on_game_exit(online: bool) -> void:
	_free_game()
	_set_stage_mode(true)
	_showcase_id = ""
	_set_showcase(SaveManager.selected_bus_id())
	_show_screen("online" if online else "home")

func _free_game() -> void:
	if _game != null and is_instance_valid(_game):
		_game.queue_free()
	_game = null
	get_tree().paused = false
	_set_loading(false)

# ===========================================================================
# Android back button / window close
# ===========================================================================

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _game != null or _starting or _loading == null or _loading.visible:
			return
		if _screen_name != "home":
			_show_screen("home")
		else:
			SaveManager.save_profile()
			Settings.save_settings()
			get_tree().quit()

func _exit_tree() -> void:
	get_tree().paused = false

class_name WeatherController
extends Node3D
## Drives the whole atmosphere: sun / sky / fog / ambient per weather + time of day,
## wet-road material response, lamp and window glow, CPU rain particles, lightning.
## Attach a `follow` node (camera) so the rain volume stays around the player.

signal changed(weather_id: String, time_id: String)

const SUN_NOON := Color("#FFF3DE")
const SUN_SUNSET := Color("#FF8A4C")
const SUN_NIGHT := Color("#8FA7D9")

const SKY := {
	"sunrise": {"top": Color("#2E4A8A"), "horizon": Color("#FFB07C"), "ground": Color("#4A443C")},
	"morning": {"top": Color("#3B79C9"), "horizon": Color("#F3D6B0"), "ground": Color("#5A6B4A")},
	"noon": {"top": Color("#2A6AC6"), "horizon": Color("#BFD9F2"), "ground": Color("#3E5B45")},
	"evening": {"top": Color("#355296"), "horizon": Color("#F2C299"), "ground": Color("#4C5044")},
	"sunset": {"top": Color("#3A3C86"), "horizon": Color("#FF9B58"), "ground": Color("#4A3A3A")},
	"night": {"top": Color("#050A18"), "horizon": Color("#12203A"), "ground": Color("#070B12")},
}
const STORM_SKY := {
	"cloudy": {"top": Color("#64748B"), "horizon": Color("#B8C4D0"), "ground": Color("#475148")},
	"rain": {"top": Color("#4E5A66"), "horizon": Color("#97A2AC"), "ground": Color("#3A4248")},
	"heavy_rain": {"top": Color("#2C343D"), "horizon": Color("#6B7681"), "ground": Color("#262C32")},
	"fog": {"top": Color("#B9BEC2"), "horizon": Color("#D9DDE0"), "ground": Color("#9DA2A6")},
}

var weather_id := "sunny"
var time_id := "noon"
var grip_mult := 1.0
var sun_factor := 1.0
var rain_fraction := 0.0
var fog_base := 0.0018
var hour := 13.0
var follow: Node3D
var world: IndianWorld

var _rain: CPUParticles3D
var _splash: CPUParticles3D
var _road_base: Array = []   # [[material, roughness]]
var _wet := 0.0
var _target_wet := 0.0
var _flash := 0.0
var _lightning_timer := 7.0
var _rng := RandomNumberGenerator.new()
var _lamp_energy := 0.2
var _target_lamp := 0.2
var _window_energy := 0.45
var _target_window := 0.45
var _fog_density := 0.0018
var _target_fog := 0.0018
var _target_sun := 1.35
var _sun_color := SUN_NOON
var _sky_top := Color("#2A6AC6")
var _sky_horizon := Color("#BFD9F2")
var _sky_ground := Color("#3E5B45")
var _ready_done := false
var _rain_build_done := false
var _cycle_timer := 0.0

func setup(p_world: IndianWorld) -> void:
	world = p_world
	_rng.seed = 90210
	_road_base.clear()
	for m in world.road_mats:
		_road_base.append([m, m.roughness, m.metallic])
	_build_rain()
	_build_splash()
	_ready_done = true
	set_weather("sunny", "noon", true)

func _build_rain() -> void:
	_rain = CPUParticles3D.new()
	_rain.name = "Rain"
	_rain.emitting = false
	_rain.amount = 420
	_rain.lifetime = 1.05
	_rain.preprocess = 1.0
	_rain.local_coords = false
	_rain.explosiveness = 0.0
	_rain.randomness = 0.4
	_rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_rain.emission_box_extents = Vector3(26.0, 2.0, 26.0)
	_rain.direction = Vector3(0.12, -1.0, 0.05)
	_rain.spread = 2.5
	_rain.gravity = Vector3(0.6, -26.0, 0.4)
	_rain.initial_velocity_min = 14.0
	_rain.initial_velocity_max = 20.0
	_rain.scale_amount_min = 0.7
	_rain.scale_amount_max = 1.5
	var drop := QuadMesh.new()
	drop.size = Vector2(0.028, 0.85)
	var drop_mat := StandardMaterial3D.new()
	drop_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop_mat.albedo_color = Color(0.8, 0.88, 1.0, 0.42)
	drop_mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	drop_mat.billboard_keep_scale = true
	drop_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	drop_mat.disable_receive_shadows = true
	drop.material = drop_mat
	_rain.mesh = drop
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain.visibility_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 80, 80))
	add_child(_rain)
	_rain_build_done = true

func _build_splash() -> void:
	_splash = CPUParticles3D.new()
	_splash.name = "RainSplashes"
	_splash.emitting = false
	_splash.amount = 110
	_splash.lifetime = 0.35
	_splash.local_coords = false
	_splash.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_splash.emission_box_extents = Vector3(18.0, 0.1, 18.0)
	_splash.direction = Vector3(0.0, 1.0, 0.0)
	_splash.spread = 35.0
	_splash.gravity = Vector3(0.0, -9.8, 0.0)
	_splash.initial_velocity_min = 1.1
	_splash.initial_velocity_max = 2.4
	var q := QuadMesh.new()
	q.size = Vector2(0.18, 0.18)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.86, 0.92, 1.0, 0.45)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.disable_receive_shadows = true
	q.material = m
	_splash.mesh = q
	_splash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_splash)

func _make_rain_mat(color: Color) -> StandardMaterial3D:
	var drop_mat := StandardMaterial3D.new()
	drop_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop_mat.albedo_color = color
	drop_mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	drop_mat.billboard_keep_scale = true
	drop_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return drop_mat

func set_weather(p_weather: String, p_time: String, instant: bool = false) -> void:
	if not GameData.WEATHERS.has(p_weather):
		p_weather = "sunny"
	if not GameData.TIMES.has(p_time):
		p_time = "noon"
	weather_id = p_weather
	time_id = p_time
	var w: Dictionary = GameData.WEATHERS[weather_id]
	grip_mult = float(w["grip"])
	sun_factor = float(w["sun"])
	rain_fraction = float(w["rain"])
	fog_base = float(w["fog"])
	hour = float(GameData.TIMES[time_id]["hour"])
	# Night handling: the "night" preset is storm-darkness, other presets keep their hour.
	var is_night: bool = time_id == "night"
	var is_sunset: bool = time_id == "sunset"
	_target_wet = 1.0 if rain_fraction > 0.0 else 0.0
	# Sky colours
	var base_sky: Dictionary = SKY.get(time_id, SKY["noon"])
	_sky_top = base_sky["top"]
	_sky_horizon = base_sky["horizon"]
	_sky_ground = base_sky["ground"]
	if STORM_SKY.has(weather_id):
		var storm: Dictionary = STORM_SKY[weather_id]
		var mix_amount: float = 0.85 if weather_id != "fog" else 0.92
		if is_night and weather_id != "fog":
			# Dark monsoon night
			_sky_top = Color("#0A0F16")
			_sky_horizon = Color("#1C2530")
			_sky_ground = Color("#080C11")
		elif is_sunset and weather_id != "fog":
			_sky_top = Color("#2E3A4A").lerp(Color("#5A3E52"), 0.5)
			_sky_horizon = Color("#9A6E6A")
			_sky_ground = Color("#2A2A32")
		else:
			_sky_top = _sky_top.lerp(storm["top"], mix_amount)
			_sky_horizon = _sky_horizon.lerp(storm["horizon"], mix_amount)
			_sky_ground = _sky_ground.lerp(storm["ground"], mix_amount)
	var fog_mul := 1.0
	if weather_id == "fog" and is_night:
		_sky_top = Color("#3A4148")
		_sky_horizon = Color("#7C858D")
		_sky_ground = Color("#4A5056")
	if weather_id == "fog":
		fog_mul = 1.0 if not is_night else 1.15
	elif weather_id == "rain":
		fog_mul = 1.0
	_target_fog = fog_base * fog_mul
	if is_night:
		_target_fog = maxf(_target_fog, 0.004) if weather_id == "sunny" else _target_fog
	# Sun
	var sun: DirectionalLight3D = world.sun if world != null else null
	if sun != null:
		if is_night:
			_target_sun = 0.14 * (0.6 if weather_id != "sunny" else 1.0)
			_sun_color = SUN_NIGHT
			sun.rotation_degrees = Vector3(-58.0, 140.0, 0.0)
		else:
			var day_t: float = clampf((hour - 6.0) / 13.0, 0.0, 1.0)
			var elev: float = sin(day_t * PI)
			var elev_deg: float = clampf(lerpf(12.0, 62.0, elev), 10.0, 64.0)
			var azim: float = lerpf(-78.0, 78.0, day_t)
			sun.rotation_degrees = Vector3(-elev_deg, azim + 25.0, 0.0)
			_sun_color = SUN_NOON.lerp(SUN_SUNSET, clampf(1.0 - elev * 1.65, 0.0, 1.0))
			_target_sun = 1.38 * sun_factor
		sun.light_color = _sun_color
	# Lamps / windows
	var dark_env: bool = is_night or weather_id == "heavy_rain" or weather_id == "fog" or (weather_id == "rain" and is_sunset)
	_target_lamp = 2.6 if is_night else (1.9 if dark_env else (1.1 if is_sunset else 0.12))
	_target_window = 1.5 if is_night else (0.95 if dark_env else (0.8 if is_sunset else 0.4))
	# Rain intensity
	if _rain_build_done:
		var amt_frac: float = rain_fraction
		if is_night and amt_frac > 0.0:
			amt_frac = maxf(amt_frac, 0.5)
		_rain.amount = maxi(40, int(float(Settings.rain_amount()) * (0.6 + amt_frac * 0.75)))
		_rain.emitting = rain_fraction > 0.0
		_rain.visible = _rain.emitting
		_rain.gravity = Vector3(0.6 + (2.6 if weather_id == "heavy_rain" else 0.8), -24.0 - rain_fraction * 10.0, 1.4)
		_rain.initial_velocity_min = 13.0 + rain_fraction * 6.0
		_rain.initial_velocity_max = 19.0 + rain_fraction * 8.0
		_rain.scale_amount_min = 0.75 + rain_fraction * 0.45
		_rain.scale_amount_max = 1.3 + rain_fraction * 0.7
		if _splash != null:
			_splash.emitting = rain_fraction > 0.0
			_splash.visible = _splash.emitting
			_splash.amount = maxi(30, int(110.0 * amt_frac * float(Settings.get_value("rain_budget"))))
	if world != null:
		world.apply_sky_panorama(time_id, weather_id)
	_lightning_timer = _rng.randf_range(4.0, 11.0)
	if instant:
		_wet = _target_wet if _target_wet > 0.0 else 0.0
		_fog_density = _target_fog
		_lamp_energy = _target_lamp
		_window_energy = _target_window
		_apply_materials(1.0)
		_apply_environment(1.0)
	changed.emit(weather_id, time_id)

func refresh_rain_budget() -> void:
	if not _rain_build_done:
		return
	var amt_frac: float = rain_fraction if rain_fraction > 0.0 else 0.0
	_rain.amount = maxi(40, int(float(Settings.rain_amount()) * (0.6 + amt_frac * 0.75)))

func set_follow(node: Node3D) -> void:
	follow = node

func is_wet() -> bool:
	return _wet > 0.25

func _process(delta: float) -> void:
	if not _ready_done:
		return
	var k: float = clampf(delta * 1.6, 0.0, 1.0)
	_wet = move_toward(_wet, _target_wet, delta * 0.22)
	_fog_density = lerpf(_fog_density, _target_fog, k)
	_lamp_energy = lerpf(_lamp_energy, _target_lamp, k)
	_window_energy = lerpf(_window_energy, _target_window, k)
	if world != null and world.sun != null:
		world.sun.light_energy = lerpf(world.sun.light_energy, _target_sun, k)
		world.sun.light_color = world.sun.light_color.lerp(_sun_color, k)
	# Lightning during heavy rain
	if weather_id == "heavy_rain" and rain_fraction > 0.9:
		_lightning_timer -= delta
		if _lightning_timer <= 0.0:
			_flash = 1.0
			_lightning_timer = _rng.randf_range(5.0, 14.0)
			if AudioManager != null and AudioManager.has_method("play_thunder"):
				AudioManager.play_thunder()
	if _flash > 0.001:
		_flash = maxf(0.0, _flash - delta * 2.8)
	# Optional dynamic day-night cycle
	if bool(Settings.get_value("dynamic_cycle")):
		_cycle_timer += delta
		if _cycle_timer >= 90.0:
			_cycle_timer = 0.0
			var order := ["sunrise", "morning", "noon", "evening", "sunset", "night"]
			var idx := order.find(time_id)
			set_weather(weather_id, order[(idx + 1) % order.size()], false)
	# Move the rain & ground-splash volumes with the camera/bus
	if follow != null and is_instance_valid(follow):
		if _rain != null and _rain.visible:
			var cam_back: Vector3 = follow.global_transform.basis.z
			var target: Vector3 = follow.global_position - cam_back * 9.0 + Vector3(0.0, 15.0, 0.0)
			_rain.global_position = _rain.global_position.lerp(target, clampf(delta * 8.0, 0.0, 1.0))
		if _splash != null and _splash.visible:
			var starget := Vector3(follow.global_position.x, 0.14, follow.global_position.z)
			_splash.global_position = _splash.global_position.lerp(starget, clampf(delta * 10.0, 0.0, 1.0))
	_apply_materials(clampf(delta * 0.9, 0.0, 1.0))
	_apply_environment(clampf(delta * 2.0, 0.0, 1.0))

func _apply_materials(k: float) -> void:
	# Wet asphalt: lower roughness + slight metallic sheen for reflections.
	var wet_r: float = lerpf(1.0, 0.26, _wet)
	for entry in _road_base:
		var m: StandardMaterial3D = entry[0]
		if not is_instance_valid(m):
			continue
		var base_r: float = entry[1]
		m.roughness = lerpf(m.roughness, base_r * wet_r, k)
		m.metallic = lerpf(m.metallic, 0.0 + 0.38 * _wet, k)
	if world != null:
		var refl_on := Settings.reflections_active()
		var eff_wet: float = _wet if refl_on else _wet * 0.25
		for sm in world.road_shader_mats:
			if is_instance_valid(sm):
				sm.set_shader_parameter("wetness", eff_wet)
				sm.set_shader_parameter("puddle_sky_color", _sky_horizon)
		for wm in world.water_shader_mats:
			if is_instance_valid(wm):
				wm.set_shader_parameter("sky_tint", _sky_horizon)
				wm.set_shader_parameter("rain_ripples", rain_fraction)
				wm.set_shader_parameter("reflection_strength", 0.9 if refl_on else 0.25)
		for m2 in world.lamp_mats:
			if is_instance_valid(m2):
				m2.emission_energy_multiplier = lerpf(m2.emission_energy_multiplier, _lamp_energy, k)
		for m3 in world.lit_window_mats:
			if is_instance_valid(m3):
				m3.emission_energy_multiplier = lerpf(m3.emission_energy_multiplier, _window_energy, k)

func _apply_environment(k: float) -> void:
	if world == null or world.env == null:
		return
	var env: Environment = world.env
	var flash: float = _flash * _flash
	# Sky
	world.sky_mat.sky_top_color = world.sky_mat.sky_top_color.lerp(_sky_top.lerp(Color(0.85, 0.9, 1.0), flash * 0.8), k)
	world.sky_mat.sky_horizon_color = world.sky_mat.sky_horizon_color.lerp(_sky_horizon.lerp(Color(0.9, 0.94, 1.0), flash * 0.8), k)
	world.sky_mat.ground_horizon_color = world.sky_mat.sky_horizon_color
	world.sky_mat.ground_bottom_color = world.sky_mat.ground_bottom_color.lerp(_sky_ground, k)
	# Fog
	env.fog_density = _fog_density
	var fog_col: Color = _sky_horizon.lerp(_sky_top, 0.25)
	if weather_id == "fog":
		fog_col = _sky_horizon
	env.fog_light_color = env.fog_light_color.lerp(fog_col, k)
	env.fog_sky_affect = 0.8 if weather_id == "fog" else 0.4
	# Ambient
	var amb_target := 0.95 * sun_factor
	if time_id == "night":
		amb_target = 0.34 if weather_id == "sunny" else 0.3
	elif time_id == "sunset":
		amb_target = 0.72 * sun_factor
	if weather_id == "heavy_rain" or weather_id == "fog":
		amb_target = maxf(amb_target, 0.55)
	env.ambient_light_energy = lerpf(env.ambient_light_energy, amb_target + flash * 0.9, k)
	env.background_energy_multiplier = 1.0 + flash * 1.4
	if _flash > 0.01 and world.sun != null:
		world.sun.light_energy = maxf(world.sun.light_energy, minf(_target_sun, 1.6) + flash * 2.4)

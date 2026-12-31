extends Node
## Persistent user settings (audio, graphics, touch controls, gameplay).
## Saved to user://settings.cfg and applied live.

signal changed(key: String)
signal quality_changed()

const SAVE_PATH := "user://settings.cfg"
const DEFAULTS := {
	"master_volume": 0.85, "engine_volume": 0.8, "sfx_volume": 0.85,
	"music_volume": 0.55, "ambience_volume": 0.72,
	"quality": "medium", "render_scale": 1.0, "shadows": true, "show_fps": false,
	"bloom": true, "reflections": true, "volumetric_mist": true,
	"dynamic_cycle": false, "target_fps": 60,
	"show_touch": true, "touch_scale": 1.0, "touch_opacity": 0.86, "steer_on_left": true,
	"steer_mode": "wheel", "steer_sensitivity": 1.0, "gear_mode_default": "vehicle", "camera_mode": 0,
	"rain_budget": 1.0, "last_server": "", "last_port": 7777,
}
const QUALITY_ORDER := ["low", "medium", "high", "ultra"]

var values: Dictionary = {}

func _ready() -> void:
	values = DEFAULTS.duplicate(true)
	load_settings()
	# Make sure every default key exists after updates.
	for k in DEFAULTS:
		if not values.has(k):
			values[k] = DEFAULTS[k]
	apply_render_settings()

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	for k in DEFAULTS:
		if cfg.has_section_key("settings", k):
			values[k] = cfg.get_value("settings", k)

func save_settings() -> void:
	var cfg := ConfigFile.new()
	for k in values:
		cfg.set_value("settings", k, values[k])
	cfg.save(SAVE_PATH)

func get_value(key: String) -> Variant:
	if values.has(key):
		return values[key]
	return DEFAULTS.get(key)

func set_value(key: String, value: Variant) -> void:
	values[key] = value
	save_settings()
	changed.emit(key)
	if key in ["quality", "render_scale", "shadows", "rain_budget", "bloom", "reflections", "volumetric_mist", "target_fps"]:
		quality_changed.emit()
		apply_render_settings()

func reset_defaults() -> void:
	values = DEFAULTS.duplicate(true)
	save_settings()
	changed.emit("")
	quality_changed.emit()
	apply_render_settings()

func quality_index() -> int:
	return maxi(0, QUALITY_ORDER.find(str(get_value("quality"))))

func is_ultra() -> bool:
	return str(get_value("quality")) == "ultra"

func camera_far() -> float:
	match str(get_value("quality")):
		"low": return 165.0
		"high": return 330.0
		"ultra": return 480.0
		_: return 240.0

func traffic_count() -> int:
	match str(get_value("quality")):
		"low": return 6
		"high": return 14
		"ultra": return 20
		_: return 10

func rain_amount() -> int:
	var base := 320
	match str(get_value("quality")):
		"low": base = 160
		"high": base = 520
		"ultra": base = 850
	return int(base * float(get_value("rain_budget")))

func shadow_max_distance() -> float:
	match str(get_value("quality")):
		"low": return 75.0
		"high": return 165.0
		"ultra": return 230.0
		_: return 130.0

func shadow_atlas_size() -> int:
	if not bool(get_value("shadows")):
		return 0
	match str(get_value("quality")):
		"low": return 512
		"high": return 2048
		"ultra": return 4096
		_: return 1024

func lod_distance() -> float:
	match str(get_value("quality")):
		"low": return 120.0
		"high": return 290.0
		"ultra": return 460.0
		_: return 200.0

func bloom_active() -> bool:
	return bool(get_value("bloom")) and str(get_value("quality")) != "low"

func reflections_active() -> bool:
	return bool(get_value("reflections")) and str(get_value("quality")) != "low"

func mist_active() -> bool:
	return bool(get_value("volumetric_mist")) and str(get_value("quality")) in ["medium", "high", "ultra"]

func render_scale_value() -> float:
	var s: float = clampf(float(get_value("render_scale")), 0.6, 1.0)
	if str(get_value("quality")) == "low":
		s = minf(s, 0.85)
	return s

func apply_render_settings() -> void:
	var fps_target := int(get_value("target_fps"))
	if fps_target > 0:
		Engine.max_fps = clampi(fps_target, 30, 120)
	var vp := get_viewport()
	if vp == null:
		return
	vp.scaling_3d_scale = render_scale_value()
	vp.positional_shadow_atlas_size = shadow_atlas_size()

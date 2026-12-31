extends Node
## Persistent user settings (audio, graphics, touch controls, gameplay).
## Saved to user://settings.cfg and applied live.

signal changed(key: String)
signal quality_changed()

const SAVE_PATH := "user://settings.cfg"
const DEFAULTS := {
	"master_volume": 0.85, "engine_volume": 0.8, "sfx_volume": 0.85,
	"quality": "medium", "render_scale": 1.0, "shadows": true, "show_fps": false,
	"show_touch": true, "touch_scale": 1.0, "touch_opacity": 0.86, "steer_on_left": true,
	"steer_sensitivity": 1.0, "gear_mode_default": "vehicle", "camera_mode": 0,
	"rain_budget": 1.0, "last_server": "", "last_port": 7777,
}
const QUALITY_ORDER := ["low", "medium", "high"]

var values: Dictionary = {}

func _ready() -> void:
	values = DEFAULTS.duplicate(true)
	load_settings()
	# Make sure every default key exists after updates.
	for k in DEFAULTS:
		if not values.has(k):
			values[k] = DEFAULTS[k]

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
	if key in ["quality", "render_scale", "shadows", "rain_budget"]:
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

func camera_far() -> float:
	match str(get_value("quality")):
		"low": return 165.0
		"high": return 330.0
		_: return 240.0

func traffic_count() -> int:
	match str(get_value("quality")):
		"low": return 6
		"high": return 14
		_: return 10

func rain_amount() -> int:
	var base := 320
	match str(get_value("quality")):
		"low": base = 160
		"high": base = 520
	return int(base * float(get_value("rain_budget")))

func render_scale_value() -> float:
	var s: float = clampf(float(get_value("render_scale")), 0.6, 1.0)
	if str(get_value("quality")) == "low":
		s = minf(s, 0.85)
	return s

func apply_render_settings() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	vp.scaling_3d_scale = render_scale_value()
	if not bool(get_value("shadows")):
		vp.positional_shadow_atlas_size = 0
	else:
		match str(get_value("quality")):
			"low": vp.positional_shadow_atlas_size = 512
			"high": vp.positional_shadow_atlas_size = 2048
			_: vp.positional_shadow_atlas_size = 1024

class_name TouchControls
extends Control
## Custom-drawn multi-touch driving controls: steering wheel pad (left), throttle /
## brake / handbrake pedals (right), utility buttons (indicators, hazard, doors,
## lights, wipers, camera, reverse, gear +/-) and hold-to-honk horn.
## Handles real multi-touch (touch indices) and emulated mouse touch on desktop.

signal action_pressed(action: String)
signal horn_changed(held: bool)
signal controls_changed()

const UTIL_ROW1 := [
	{"id": "ind_left", "label": "◀ IND", "flag": "ind_left"},
	{"id": "ind_right", "label": "IND ▶", "flag": "ind_right"},
	{"id": "hazard", "label": "HAZ", "flag": "hazard"},
	{"id": "doors", "label": "DOOR", "flag": "doors"},
	{"id": "horn", "label": "HORN", "flag": "horn"},
]
const UTIL_ROW2 := [
	{"id": "ignition", "label": "ENG", "flag": "engine_on"},
	{"id": "lights", "label": "LIGHT", "flag": "lights"},
	{"id": "wipers", "label": "WIPER", "flag": "wipers"},
	{"id": "camera", "label": "CAM", "flag": ""},
	{"id": "reverse", "label": "R", "flag": "reverse"},
	{"id": "gear_down", "label": "G−", "flag": ""},
	{"id": "gear_up", "label": "G+", "flag": ""},
]

var enabled := true
var steer_value := 0.0
var throttle_value := 0.0
var brake_value := 0.0
var handbrake_on := false
var horn_held := false
var state_flags: Dictionary = {}

var _pointers: Dictionary = {}     # pointer index -> {id, kind}
var _util_rects: Dictionary = {}   # id -> Rect2
var _util_defs: Dictionary = {}    # id -> def
var _steer_center := Vector2.ZERO
var _steer_r := 110.0
var _throttle_center := Vector2.ZERO
var _throttle_r := 66.0
var _brake_center := Vector2.ZERO
var _brake_r := 56.0
var _hand_center := Vector2.ZERO
var _hand_r := 42.0
var _scale := 1.0
var _opacity := 0.86
var _last_size := Vector2.ZERO
var _redraw_timer := 0.0
var _sb_cache: Dictionary = {}
var _font_bold: Font
var _font_semi: Font
var _font_reg: Font

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font_bold = UIFactory.font("extrabold")
	_font_semi = UIFactory.font("semibold")
	_font_reg = UIFactory.font("medium")
	Settings.changed.connect(_on_settings_changed)
	_opacity = float(Settings.get_value("touch_opacity"))
	set_enabled(bool(Settings.get_value("show_touch")))
	_layout()

func _on_settings_changed(key: String) -> void:
	if key in ["show_touch", "touch_scale", "touch_opacity", "steer_on_left", "steer_mode"] or key == "":
		_opacity = float(Settings.get_value("touch_opacity"))
		set_enabled(bool(Settings.get_value("show_touch")))
		_layout()
		queue_redraw()

func set_enabled(v: bool) -> void:
	if enabled == v:
		return
	enabled = v
	if not enabled:
		_reset_all()
	queue_redraw()

func _reset_all() -> void:
	_pointers.clear()
	steer_value = 0.0
	throttle_value = 0.0
	brake_value = 0.0
	handbrake_on = false
	if horn_held:
		horn_held = false
		horn_changed.emit(false)
	controls_changed.emit()

func _process(delta: float) -> void:
	if size != _last_size:
		_layout()
		queue_redraw()
	# Keep animation smooth when steering value changes.
	_redraw_timer += delta
	if _redraw_timer >= 0.033:
		_redraw_timer = 0.0
		queue_redraw()

func _layout() -> void:
	var sz: Vector2 = size
	if sz.x < 10.0 or sz.y < 10.0:
		sz = get_viewport_rect().size
	_last_size = size
	_scale = clampf(sz.y / 720.0, 0.72, 1.5) * clampf(float(Settings.get_value("touch_scale")), 0.7, 1.35)
	var s: float = _scale
	var w: float = sz.x
	var h: float = sz.y
	var steer_left: bool = bool(Settings.get_value("steer_on_left"))
	# Steering wheel pad
	var sx: float = (170.0 * s) if steer_left else (w - 170.0 * s)
	_steer_center = Vector2(sx, h - 160.0 * s)
	_steer_r = 118.0 * s
	# Pedals on the other side
	var px: float = (w - 118.0 * s) if steer_left else (118.0 * s)
	_throttle_center = Vector2(px, h - 118.0 * s)
	_throttle_r = 70.0 * s
	_brake_center = Vector2(px + (-1.0 if steer_left else 1.0) * 122.0 * s, h - 100.0 * s)
	_brake_r = 58.0 * s
	_hand_center = Vector2(px + (-1.0 if steer_left else 1.0) * 116.0 * s, h - 236.0 * s)
	_hand_r = 42.0 * s
	# Utility buttons: two rows, centred horizontally, tucked under the top HUD.
	var bw: float = 66.0 * s
	var bh: float = 44.0 * s
	var gap: float = 8.0 * s
	_util_rects.clear()
	_util_defs.clear()
	var row1_w: float = float(UTIL_ROW1.size()) * bw + float(UTIL_ROW1.size() - 1) * gap
	var row2_w: float = float(UTIL_ROW2.size()) * bw + float(UTIL_ROW2.size() - 1) * gap
	var top1: float = 98.0 * s
	var top2: float = top1 + bh + gap
	var start1: float = w * 0.5 - row1_w * 0.5 + 26.0 * s
	var start2: float = w * 0.5 - row2_w * 0.5 + 26.0 * s
	for i in range(UTIL_ROW1.size()):
		var d: Dictionary = UTIL_ROW1[i]
		_util_rects[d["id"]] = Rect2(start1 + float(i) * (bw + gap), top1, bw, bh)
		_util_defs[d["id"]] = d
	for i2 in range(UTIL_ROW2.size()):
		var d2: Dictionary = UTIL_ROW2[i2]
		_util_rects[d2["id"]] = Rect2(start2 + float(i2) * (bw + gap), top2, bw, bh)
		_util_defs[d2["id"]] = d2

func _sb(fill: Color, border: Color, radius: int) -> StyleBoxFlat:
	var key := "%s|%s|%d" % [fill.to_html(), border.to_html(), radius]
	if _sb_cache.has(key):
		return _sb_cache[key]
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	_sb_cache[key] = sb
	return sb

# ---------------------------------------------------------------------------
# Drawing
# ---------------------------------------------------------------------------

func _draw() -> void:
	if not enabled or _steer_r <= 1.0:
		return
	var a: float = clampf(_opacity, 0.25, 1.0)
	if str(Settings.get_value("steer_mode")) == "buttons":
		_draw_steer_buttons(a)
	else:
		_draw_steering(a)
	_draw_pedal(_throttle_center, _throttle_r, "GO", "THROTTLE", Color(0.18, 0.76, 0.52), throttle_value > 0.01, a)
	_draw_pedal(_brake_center, _brake_r, "STOP", "BRAKE", Color(0.92, 0.32, 0.32), brake_value > 0.01, a)
	_draw_pedal(_hand_center, _hand_r, "P", "HANDBRAKE", Color(0.98, 0.62, 0.11), handbrake_on, a)
	_draw_utility(a)

func _draw_steer_buttons(a: float) -> void:
	var c := _steer_center
	var r := _steer_r * 0.56
	var lc := Vector2(c.x - r * 1.15, c.y + 18.0 * _scale)
	var rc := Vector2(c.x + r * 1.15, c.y + 18.0 * _scale)
	_draw_pedal(lc, r, "◀", "LEFT", Color(0.98, 0.65, 0.16), steer_value < -0.2, a)
	_draw_pedal(rc, r, "▶", "RIGHT", Color(0.98, 0.65, 0.16), steer_value > 0.2, a)

func _draw_steering(a: float) -> void:
	var c := _steer_center
	var r := _steer_r
	draw_circle(c, r + 12.0 * _scale, Color(0.02, 0.04, 0.07, 0.28 * a))
	draw_circle(c, r, Color(0.04, 0.07, 0.11, 0.5 * a))
	var active: bool = absf(steer_value) > 0.02
	var rim_col := Color(1.0, 0.66, 0.16, 0.9 * a) if active else Color(0.86, 0.9, 0.96, 0.66 * a)
	draw_arc(c, r, 0.0, TAU, 56, rim_col, 8.0 * _scale, true)
	draw_arc(c, r - 14.0 * _scale, 0.0, TAU, 48, Color(1, 1, 1, 0.12 * a), 2.0 * _scale, true)
	# Grip ticks around the rim
	for k in range(12):
		var ta := float(k) * TAU / 12.0
		var dout := Vector2(cos(ta), sin(ta))
		draw_line(c + dout * (r - 26.0 * _scale), c + dout * (r - 8.0 * _scale), Color(1, 1, 1, 0.35 * a), 3.0 * _scale, true)
	# Rotating spokes
	var rot := steer_value * 2.1
	for k2 in range(3):
		var ang := rot + float(k2) * TAU / 3.0 + PI * 0.5
		var dir := Vector2(cos(ang), sin(ang))
		draw_line(c + dir * (r * 0.22), c + dir * (r * 0.86), Color(0.93, 0.95, 0.98, 0.72 * a), 10.0 * _scale, true)
		draw_circle(c + dir * (r * 0.86), 9.0 * _scale, Color(0.99, 0.62, 0.11, 0.95 * a))
	draw_circle(c, r * 0.24, Color(0.07, 0.11, 0.17, 0.95 * a))
	draw_arc(c, r * 0.24, 0.0, TAU, 28, Color(1, 1, 1, 0.28 * a), 2.5 * _scale, true)
	# Direction hints
	var hint_col := Color(1.0, 0.72, 0.25, 0.95 * a)
	var dim := Color(1, 1, 1, 0.34 * a)
	var ty := c.y + r + 26.0 * _scale
	var ls := 15.0 * _scale
	var lcol := hint_col if steer_value < -0.15 else dim
	var rcol := hint_col if steer_value > 0.15 else dim
	# left triangle
	var lx := c.x - 52.0 * _scale
	draw_colored_polygon(PackedVector2Array([Vector2(lx - ls, ty), Vector2(lx + ls * 0.6, ty - ls), Vector2(lx + ls * 0.6, ty + ls)]), lcol)
	var rx := c.x + 52.0 * _scale
	draw_colored_polygon(PackedVector2Array([Vector2(rx + ls, ty), Vector2(rx - ls * 0.6, ty - ls), Vector2(rx - ls * 0.6, ty + ls)]), rcol)
	_draw_text_c("STEER", Vector2(c.x, ty - 7.0 * _scale), 15.0 * _scale, Color(1, 1, 1, 0.5 * a), _font_semi)

func _draw_pedal(c: Vector2, r: float, label: String, sub: String, col: Color, active: bool, a: float) -> void:
	draw_circle(c, r + 8.0 * _scale, Color(0.02, 0.04, 0.07, 0.3 * a))
	var fill := Color(col.r, col.g, col.b, (0.72 if active else 0.30) * a)
	var ring := Color(col.r, col.g, col.b, (1.0 if active else 0.75) * a)
	draw_circle(c, r, Color(0.04, 0.07, 0.11, 0.58 * a))
	draw_circle(c, r - 5.0 * _scale, fill)
	draw_arc(c, r, 0.0, TAU, 44, ring, 5.0 * _scale, true)
	var tcol := Color(1, 1, 1, 0.98 * a) if active else Color(0.94, 0.97, 1.0, 0.86 * a)
	_draw_text_c(label, Vector2(c.x, c.y - 2.0 * _scale), r * 0.44, tcol, _font_bold)
	_draw_text_c(sub, Vector2(c.x, c.y + r * 0.46), r * 0.2, Color(tcol.r, tcol.g, tcol.b, 0.72 * a), _font_semi)

func _draw_utility(a: float) -> void:
	for id in _util_rects:
		var r: Rect2 = _util_rects[id]
		var d: Dictionary = _util_defs[id]
		var flag: String = str(d.get("flag", ""))
		var active: bool = false
		if flag == "horn":
			active = horn_held
		elif flag != "":
			active = bool(state_flags.get(flag, false))
		var fill := Color(1.0, 0.62, 0.11, 0.92 * a) if active else Color(0.04, 0.07, 0.11, 0.72 * a)
		var border := Color(1.0, 0.72, 0.25, 0.95 * a) if active else Color(1, 1, 1, 0.28 * a)
		draw_style_box(_sb(fill, border, int(12.0 * _scale)), r)
		var tcol := Color(0.05, 0.08, 0.12, 0.98 * a) if active else Color(0.93, 0.96, 1.0, 0.92 * a)
		_draw_text_c(str(d["label"]), Vector2(r.position.x + r.size.x * 0.5, r.position.y + r.size.y * 0.5), 15.0 * _scale, tcol, _font_semi)

func _draw_text_c(text: String, center: Vector2, font_size: float, color: Color, font: Font) -> void:
	var ts: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, int(font_size))
	draw_string(font, Vector2(center.x - ts.x * 0.5, center.y + ts.y * 0.30), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, int(font_size), color)

# ---------------------------------------------------------------------------
# Input
# ---------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventScreenTouch:
		var idx: int = event.index
		if event.pressed:
			var hit := _hit(event.position)
			if hit != "":
				_pointers[idx] = hit
				_press(hit, event.position)
				get_viewport().set_input_as_handled()
		else:
			if _pointers.has(idx):
				var id: String = _pointers[idx]
				_pointers.erase(idx)
				_release(id)
				get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var idx2: int = event.index
		if _pointers.has(idx2):
			var id2: String = _pointers[idx2]
			if id2 == "steer":
				_update_steer(event.position.x)
			get_viewport().set_input_as_handled()

func _hit(p: Vector2) -> String:
	if p.distance_to(_throttle_center) <= _throttle_r + 10.0 * _scale:
		return "throttle"
	if p.distance_to(_brake_center) <= _brake_r + 10.0 * _scale:
		return "brake"
	if p.distance_to(_hand_center) <= _hand_r + 10.0 * _scale:
		return "handbrake"
	if str(Settings.get_value("steer_mode")) == "buttons":
		var r := _steer_r * 0.56
		var lc := Vector2(_steer_center.x - r * 1.15, _steer_center.y + 18.0 * _scale)
		var rc := Vector2(_steer_center.x + r * 1.15, _steer_center.y + 18.0 * _scale)
		if p.distance_to(lc) <= r + 14.0 * _scale:
			return "steer_left_btn"
		if p.distance_to(rc) <= r + 14.0 * _scale:
			return "steer_right_btn"
	elif p.distance_to(_steer_center) <= _steer_r + 22.0 * _scale:
		return "steer"
	for id in _util_rects:
		var r: Rect2 = _util_rects[id]
		if r.grow(5.0 * _scale).has_point(p):
			return id
	return ""

func _update_steer(x: float) -> void:
	var span: float = _steer_r * 0.82
	steer_value = clampf((x - _steer_center.x) / span, -1.0, 1.0)

func _press(id: String, pos: Vector2) -> void:
	match id:
		"steer":
			_update_steer(pos.x)
			controls_changed.emit()
		"steer_left_btn":
			steer_value = -1.0
			controls_changed.emit()
		"steer_right_btn":
			steer_value = 1.0
			controls_changed.emit()
		"throttle":
			throttle_value = 1.0
			controls_changed.emit()
		"brake":
			brake_value = 1.0
			controls_changed.emit()
		"handbrake":
			handbrake_on = true
			controls_changed.emit()
		"horn":
			horn_held = true
			horn_changed.emit(true)
			controls_changed.emit()
		_:
			action_pressed.emit(id)
			controls_changed.emit()
	queue_redraw()

func _release(id: String) -> void:
	match id:
		"steer", "steer_left_btn", "steer_right_btn":
			steer_value = 0.0
		"throttle":
			throttle_value = 0.0
		"brake":
			brake_value = 0.0
		"handbrake":
			handbrake_on = false
		"horn":
			horn_held = false
			horn_changed.emit(false)
		_:
			pass
	controls_changed.emit()
	queue_redraw()

func release_pointer_index(index: int) -> void:
	if _pointers.has(index):
		var id: String = _pointers[index]
		_pointers.erase(index)
		_release(id)

class_name Speedometer
extends Control
## Custom circular speedometer: speed arc, redline, needle, gear, RPM, indicators.

var speed_kph := 0.0
var max_kph := 100.0
var rpm := 600.0
var redline := 2400.0
var gear_label := "1"
var gear_mode := "MANUAL"
var indicator_left := false
var indicator_right := false
var hazard := false
var door_open := false
var lights_on := false
var handbrake := false
var engine_on := true
var fuel_pct := 100.0
var is_electric := false
var condition_pct := 100.0
var _font_big: Font
var _font_semi: Font
var _font_reg: Font
var _blink := 0.0

func _ready() -> void:
	custom_minimum_size = Vector2(236, 168)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font_big = UIFactory.font("extrabold")
	_font_semi = UIFactory.font("semibold")
	_font_reg = UIFactory.font("medium")

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_blink = fmod(_blink + delta, 0.84)
	queue_redraw()

func _arc_pt(c: Vector2, r: float, t: float) -> Vector2:
	# t: 0..1 from 210° (left-bottom) clockwise to -30° (right-bottom)
	var a := deg_to_rad(210.0 - 240.0 * t)
	return c + Vector2(cos(a), -sin(a)) * r

func _arc_pts(c: Vector2, r: float, t0: float, t1: float, steps: int = 36) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(steps + 1):
		pts.append(_arc_pt(c, r, lerpf(t0, t1, float(i) / float(steps))))
	return pts

func _draw() -> void:
	var w := size.x
	var h := size.y
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.025, 0.05, 0.09, 0.8)
	bg.border_color = Color(1, 1, 1, 0.12)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(22)
	draw_style_box(bg, Rect2(0, 0, w, h))
	var c := Vector2(w * 0.5, h * 0.70)
	var r := 82.0
	# Dial backing
	draw_circle(c, r + 5.0, Color(0.01, 0.02, 0.04, 0.55))
	# Speed value
	var frac: float = clampf(speed_kph / maxf(1.0, max_kph), 0.0, 1.08)
	# Track arc
	var active_col := Color(1.0, 0.63, 0.11, 1.0)
	if frac > 0.82:
		active_col = Color(0.97, 0.34, 0.34, 1.0)
	draw_polyline(_arc_pts(c, r, 0.0, 1.0, 48), Color(1, 1, 1, 0.11), 9.0, true)
	if frac > 0.004:
		draw_polyline(_arc_pts(c, r, 0.0, minf(frac, 1.0), 40), active_col, 9.0, true)
	# Redline marker
	var rl_frac: float = clampf((max_kph * 0.86) / maxf(1.0, max_kph), 0.0, 1.0)
	draw_polyline(_arc_pts(c, r, rl_frac, 1.0, 12), Color(0.97, 0.3, 0.3, 0.55), 3.0, true)
	# Ticks + labels
	var tick_count := 10
	for i in range(tick_count + 1):
		var t := float(i) / float(tick_count)
		var major: bool = i % 2 == 0
		var p0 := _arc_pt(c, r - (9.0 if major else 6.0), t)
		var p1 := _arc_pt(c, r - (17.0 if major else 12.0), t)
		draw_line(p0, p1, Color(1, 1, 1, 0.7 if major else 0.35), 2.2 if major else 1.2, true)
		if major:
			var lbl := str(int(round(max_kph * t / 10.0) * 10.0))
			var lp := _arc_pt(c, r - 28.0, t)
			var ts := _font_semi.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
			draw_string(_font_semi, lp - Vector2(ts.x * 0.5, -ts.y * 0.28), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.75, 0.82, 0.92, 0.85))
	# Needle
	var np := _arc_pt(c, r - 4.0, clampf(frac, 0.0, 1.0))
	draw_line(c, np, Color(0.98, 0.98, 1.0, 0.95), 2.8, true)
	draw_circle(np, 4.0, active_col)
	draw_circle(c, 5.5, Color(0.08, 0.11, 0.17, 1.0))
	draw_circle(c, 2.2, Color(1, 0.72, 0.25, 1.0))
	# Digital readout (side-left) + gear badge (right)
	var sp_txt := str(int(round(speed_kph)))
	draw_string(_font_big, Vector2(22, h * 0.48), sp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(0.97, 0.98, 1.0))
	var ts2 := _font_big.get_string_size(sp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 30)
	draw_string(_font_reg, Vector2(26 + ts2.x, h * 0.48), "km/h", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.62, 0.72, 0.84, 0.95))
	# Gear badge
	var g_rect := Rect2(w - 72, h * 0.5 - 26, 48, 40)
	var gcol := Color(1.0, 0.62, 0.11, 0.92) if gear_label != "R" else Color(0.97, 0.34, 0.34, 0.92)
	draw_style_box(UIFactory.stylebox(gcol, 10, Color(1, 1, 1, 0.25), 1, 4, 2), g_rect)
	var gsz := _font_semi.get_string_size(gear_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 22)
	draw_string(_font_semi, Vector2(g_rect.position.x + 24.0 - gsz.x * 0.5, g_rect.position.y + 28.0), gear_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.04, 0.07, 0.11, 1.0))
	draw_string(_font_reg, Vector2(w - 78, h * 0.5 + 30), gear_mode, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.62, 0.72, 0.84, 0.9))
	# RPM bar along bottom
	var bar_x := 22.0
	var bar_y := h - 22.0
	var bar_w := w - 44.0
	draw_style_box(UIFactory.stylebox(Color(1, 1, 1, 0.09), 4, Color(0, 0, 0, 0), 0, 0, 4), Rect2(bar_x, bar_y, bar_w, 7.0))
	var rpm_frac: float = clampf(rpm / maxf(1.0, redline), 0.0, 1.04)
	var rcol := Color(0.2, 0.83, 0.6, 0.95) if rpm_frac < 0.78 else Color(1.0, 0.62, 0.11, 0.95)
	if rpm_frac > 0.96:
		rcol = Color(0.97, 0.34, 0.34, 0.95)
	draw_style_box(UIFactory.stylebox(rcol, 4, Color(0, 0, 0, 0), 0, 0, 4), Rect2(bar_x, bar_y, bar_w * minf(rpm_frac, 1.0), 7.0))
	# Status lamps (left/right turn + hazard + door + lights) in corners
	var on_phase: bool = _blink < 0.42
	var lcol := Color(0.3, 1.0, 0.55, 0.95) if (indicator_left and on_phase) else Color(0.2, 0.3, 0.25, 0.6)
	var rcol2 := Color(0.3, 1.0, 0.55, 0.95) if (indicator_right and on_phase) else Color(0.2, 0.3, 0.25, 0.6)
	_draw_arrow(Vector2(18, 18), -1.0, lcol)
	_draw_arrow(Vector2(w - 18, 18), 1.0, rcol2)
	if hazard:
		var hc := Color(1.0, 0.6, 0.1, 0.95) if on_phase else Color(0.4, 0.3, 0.15, 0.6)
		draw_string(_font_semi, Vector2(w * 0.5 - 17, 21), "HAZ", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, hc)
	if door_open:
		draw_string(_font_semi, Vector2(17, h * 0.34), "DOOR", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.68, 0.2, 0.95))
	if lights_on:
		draw_string(_font_semi, Vector2(w - 42, h * 0.34), "LIGHT", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.5, 0.82, 1.0, 0.95))
	if handbrake:
		draw_string(_font_semi, Vector2(w * 0.5 - 14, h - 30), "P", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.45, 0.35, 0.95))
	# Fuel / Battery micro-bar + Engine ON/OFF + Condition %
	var fuel_frac := clampf(fuel_pct / 100.0, 0.0, 1.0)
	var fcol := Color(0.22, 0.85, 0.58, 0.95) if fuel_frac > 0.25 else Color(0.98, 0.35, 0.32, 0.95)
	draw_style_box(UIFactory.stylebox(Color(1, 1, 1, 0.1), 3, Color(0, 0, 0, 0), 0, 0, 2), Rect2(22, h - 36, 62, 5))
	draw_style_box(UIFactory.stylebox(fcol, 3, Color(0, 0, 0, 0), 0, 0, 2), Rect2(22, h - 36, 62.0 * fuel_frac, 5))
	draw_string(_font_reg, Vector2(22, h - 41), ("BAT " if is_electric else "FUEL ") + "%d%%" % int(round(fuel_pct)), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, fcol)
	var eng_col := Color(0.28, 0.95, 0.62, 0.95) if engine_on else Color(0.98, 0.38, 0.32, 0.95)
	draw_string(_font_semi, Vector2(w - 64, h - 40), "ENG" if engine_on else "OFF", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, eng_col)
	if condition_pct < 99.0:
		var ccol := Color(0.98, 0.72, 0.24, 0.95) if condition_pct > 55.0 else Color(0.98, 0.35, 0.32, 0.95)
		draw_string(_font_reg, Vector2(w - 92, h - 29), "HP %d%%" % int(round(condition_pct)), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, ccol)

func _draw_arrow(p: Vector2, dir: float, col: Color) -> void:
	var pts := PackedVector2Array([p + Vector2(-8.0 * dir, -6), p + Vector2(8.0 * dir, 0), p + Vector2(-8.0 * dir, 6), p + Vector2(-3.0 * dir, 0)])
	draw_colored_polygon(pts, col)

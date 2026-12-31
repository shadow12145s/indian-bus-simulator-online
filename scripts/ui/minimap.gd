class_name Minimap
extends Control
## Custom-drawn live minimap of the NH-48 loop, city grid, stops, the player and
## other online drivers. North is up (-Z).

var player_pos := Vector3.ZERO
var player_yaw := 0.0
var target_pos := Vector3.ZERO
var has_target := false
var remote_players: Array = []          # [{pos: Vector3, color_idx: int}]
var traffic_points: Array = []           # [Vector3]
var route_progress := 0.0
const REMOTE_COLORS := [Color("#60A5FA"), Color("#2DD4BF"), Color("#F472B6"), Color("#FBBF24"), Color("#C084FC"), Color("#4ADE80"), Color("#FB923C")]

func _ready() -> void:
	custom_minimum_size = Vector2(214, 186)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = false

func _process(_delta: float) -> void:
	if is_visible_in_tree():
		queue_redraw()

func _to_map(p: Vector3) -> Vector2:
	# World X -> map X, world Z -> map Y. Bounds match the drivable world with margin.
	var min_x := -320.0
	var max_x := 240.0
	var min_z := -225.0
	var max_z := 275.0
	var pad := 10.0
	var w := size.x - pad * 2.0
	var h := size.y - pad * 2.0
	var sc: float = minf(w / (max_x - min_x), h / (max_z - min_z))
	var ox: float = pad + (w - (max_x - min_x) * sc) * 0.5
	var oy: float = pad + (h - (max_z - min_z) * sc) * 0.5
	return Vector2(ox + (p.x - min_x) * sc, oy + (p.z - min_z) * sc)

func _draw() -> void:
	# Glass backing
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.025, 0.05, 0.09, 0.82)
	bg.border_color = Color(1, 1, 1, 0.13)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(14)
	draw_style_box(bg, Rect2(Vector2.ZERO, size))
	# Subtle scan grid
	for i in range(1, 4):
		var gx: float = size.x * float(i) / 4.0
		draw_line(Vector2(gx, 8), Vector2(gx, size.y - 8), Color(1, 1, 1, 0.035), 1.0)
		var gy: float = size.y * float(i) / 4.0
		draw_line(Vector2(8, gy), Vector2(size.x - 8, gy), Color(1, 1, 1, 0.035), 1.0)
	# Road network (light, thin)
	for road in WorldData.road_definitions():
		var pts: Array = road["points"]
		var closed: bool = road["closed"]
		var col := Color(1, 1, 1, 0.12)
		if str(road["kind"]) == "highway":
			col = Color(0.55, 0.65, 0.8, 0.3)
		elif str(road["kind"]) == "city":
			col = Color(0.7, 0.75, 0.85, 0.2)
		var prev := Vector2.ZERO
		var count := pts.size()
		for i in range(count + (1 if closed else 0)):
			var q: Vector3 = pts[i % count]
			var mp := _to_map(q)
			if i > 0:
				draw_line(prev, mp, col, 2.0 if str(road["kind"]) == "highway" else 1.2, true)
			prev = mp
	# River hint
	var r1 := _to_map(Vector3(-80, 0, WorldData.RIVER_Z))
	var r2 := _to_map(Vector3(180, 0, WorldData.RIVER_Z))
	draw_line(r1, r2, Color(0.3, 0.55, 0.85, 0.28), 5.0, true)
	# Stops
	for stop_id in WorldData.STOPS:
		var info: Dictionary = WorldData.STOPS[stop_id]
		var sp := _to_map(info["lane"])
		var is_target: bool = has_target and _to_map(target_pos).distance_to(sp) < 8.0
		if stop_id == "city_stand":
			draw_circle(sp, 5.5, Color(1, 0.65, 0.12, 0.95))
			draw_circle(sp, 2.4, Color(0.05, 0.08, 0.12, 0.95))
		elif stop_id == "railway":
			draw_rect(Rect2(sp - Vector2(4.5, 4.5), Vector2(9, 9)), Color(0.37, 0.65, 0.98, 0.95))
		else:
			draw_circle(sp, 3.6, Color(0.93, 0.95, 0.98, 0.85))
		if is_target:
			draw_arc(sp, 9.0 + sin(Time.get_ticks_msec() * 0.006) * 2.0, 0.0, TAU, 20, Color(1.0, 0.7, 0.15, 0.9), 2.0, true)
	# Traffic dots
	for tp in traffic_points:
		var q2: Vector3 = tp
		draw_circle(_to_map(q2), 1.6, Color(1, 1, 1, 0.38))
	# Remote players
	for rp in remote_players:
		var pos3: Vector3 = rp["pos"]
		var col2: Color = REMOTE_COLORS[int(rp.get("color_idx", 0)) % REMOTE_COLORS.size()]
		draw_circle(_to_map(pos3), 4.0, col2)
		draw_arc(_to_map(pos3), 5.8, 0.0, TAU, 12, Color(col2.r, col2.g, col2.b, 0.4), 1.2, true)
	# Player arrow
	var pp := _to_map(player_pos)
	var fwd := Vector2(-sin(player_yaw), -cos(player_yaw))
	var right := Vector2(-fwd.y, fwd.x)
	var tip := pp + fwd * 9.0
	var tail_l := pp - fwd * 5.0 - right * 4.8
	var tail_r := pp - fwd * 5.0 + right * 4.8
	draw_circle(pp, 8.5, Color(1.0, 0.62, 0.11, 0.22))
	draw_colored_polygon(PackedVector2Array([tip, tail_l, pp - fwd * 2.2, tail_r]), Color(1.0, 0.68, 0.16, 1.0))
	# Compass
	draw_string(UIFactory.font("semibold"), Vector2(size.x - 22, 19), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.55))
	draw_line(Vector2(size.x - 28, 23), Vector2(size.x - 28, 32), Color(1, 0.7, 0.2, 0.8), 1.6, true)

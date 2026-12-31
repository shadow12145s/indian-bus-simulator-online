class_name WorldRoads
extends RefCounted
## Builds every road surface from WorldData.road_definitions(), plus lane
## markings (dashed centre lines + solid edges) batched into multimeshes.
## Uses wet_road.gdshader + Colab-baked 2K asphalt PBR maps for puddle reflections.

const ROAD_KINDS := {
	"highway": {"color": Color("#2B2F36"), "rough": 0.82, "tex": "asphalt_highway"},
	"city": {"color": Color("#33373F"), "rough": 0.86, "tex": "asphalt_city"},
	"rural": {"color": Color("#464440"), "rough": 0.92, "tex": "rural_road"},
	"village": {"color": Color("#5A5148"), "rough": 0.95, "tex": "dirt_village"},
	"forest": {"color": Color("#3C3F36"), "rough": 0.95, "tex": "forest_trail"},
}

static func road_material(kit: WorldKit, kind: String) -> StandardMaterial3D:
	var cfg: Dictionary = ROAD_KINDS.get(kind, ROAD_KINDS["highway"])
	return kit.pbr_mat(str(cfg["tex"]), cfg["color"], float(cfg["rough"]), 0.16, 0.9)

static func _make_wet_road_mat(kind: String) -> Material:
	var cfg: Dictionary = ROAD_KINDS.get(kind, ROAD_KINDS["highway"])
	var shader := load("res://shaders/wet_road.gdshader") as Shader
	if shader == null:
		return null
	var sm := ShaderMaterial.new()
	sm.shader = shader
	sm.set_shader_parameter("road_color", cfg["color"])
	sm.set_shader_parameter("base_roughness", float(cfg["rough"]))
	sm.set_shader_parameter("wetness", 0.0)
	sm.set_shader_parameter("uv_scale", 0.14 if kind in ["highway", "city"] else 0.18)
	var set_name := str(cfg["tex"])
	var albedo := AssetBank.load_texture(set_name + "_albedo.png")
	if albedo != null:
		sm.set_shader_parameter("albedo_tex", albedo)
		sm.set_shader_parameter("has_albedo_tex", true)
	var normal := AssetBank.load_texture(set_name + "_normal.png")
	if normal != null:
		sm.set_shader_parameter("normal_tex", normal)
		sm.set_shader_parameter("has_normal_tex", true)
	var rough := AssetBank.load_texture(set_name + "_roughness.png")
	if rough != null:
		sm.set_shader_parameter("rough_tex", rough)
		sm.set_shader_parameter("has_rough_tex", true)
	return sm

static func build(world: Node3D, kit: WorldKit, iw: IndianWorld) -> void:
	var group_node := kit.group(world, "Roads")
	var all_dash: Array = []
	var all_edge: Array = []
	var dirt_mat := kit.pbr_mat("dry_earth", Color("#6E6453"), 0.97, 0.18, 0.7)
	var white_mat := kit.mat(Color("#E9E4D4"), 0.72, 0.0)
	var yellow_mat := kit.mat(Color("#E8B93A"), 0.72, 0.0)
	var rural_dash: Array = []
	var kind_mats: Dictionary = {}
	for road in WorldData.road_definitions():
		var kind := str(road["kind"])
		var width: float = road["width"]
		var pts: Array = road["points"]
		var closed: bool = road["closed"]
		var mat: Material = kind_mats.get(kind, null)
		if mat == null:
			if kind in ["highway", "city", "rural"]:
				var sm := _make_wet_road_mat(kind)
				if sm is ShaderMaterial:
					var sm_cast := sm as ShaderMaterial
					mat = sm_cast
					iw.register_road_shader_material(sm_cast)
			if mat == null:
				var std := road_material(kit, kind)
				mat = std
				if kind in ["highway", "city"]:
					iw.register_road_material(std)
			kind_mats[kind] = mat
		var count := pts.size()
		var segs := count if closed else count - 1
		for i in range(segs):
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[(i + 1) % count]
			var delta := Vector3(b.x - a.x, 0.0, b.z - a.z)
			var seg_len := delta.length()
			if seg_len < 0.05:
				continue
			var dir := delta / seg_len
			var angle := atan2(dir.x, dir.z)
			var mid := (a + b) * 0.5
			var rot := Vector3(0.0, rad_to_deg(angle), 0.0)
			# Shoulder / sub-base under the asphalt for a grounded, layered look.
			if kind == "highway":
				kit.box(group_node, Vector3(width + 3.0, 0.05, seg_len + 0.4), Vector3(mid.x, 0.02, mid.z), dirt_mat, rot)
			kit.box(group_node, Vector3(width, 0.07, seg_len + 0.25), Vector3(mid.x, 0.045, mid.z), mat, rot)
			if not bool(road["lanes"]):
				continue
			var left := Vector3(dir.z, 0.0, -dir.x)  # left of travel = kerb side in India
			# Solid edge lines
			for side in [-1.0, 1.0]:
				var epos: Vector3 = mid + left * float(side) * (width * 0.5 - 0.5)
				epos.y = 0.094
				all_edge.append(kit.xf(epos, rot, Vector3(1.0, 1.0, seg_len + 0.15)))
			# Dashed centre line
			var dash_len := 2.8 if kind == "highway" else 2.2
			var gap := 4.6 if kind == "highway" else 4.0
			var step := dash_len + gap
			var d := step * 0.5
			while d < seg_len - 0.4:
				var dpos: Vector3 = a + dir * d
				dpos.y = 0.094
				if kind in ["rural", "forest", "village"]:
					rural_dash.append(kit.xf(dpos, rot))
				else:
					all_dash.append(kit.xf(dpos, rot))
				d += step
	# Multimesh markings (tiny boxes, shadows off)
	kit.mm_box(group_node, Vector3(0.16, 0.02, 2.8), white_mat, all_dash, "CentreDashes", false)
	if not all_edge.is_empty():
		kit.mm_box(group_node, Vector3(0.13, 0.02, 1.0), white_mat, all_edge, "EdgeLines", false)
	if not rural_dash.is_empty():
		kit.mm_box(group_node, Vector3(0.16, 0.02, 2.2), yellow_mat, rural_dash, "RuralDashes", false)

class_name IndianWorld
extends Node3D
## Orchestrates the procedural Indian open world: environment, sun, roads,
## city, rural areas and landmarks. Heavy lifting lives in World* builders.

var kit: WorldKit
var sun: DirectionalLight3D
var world_env: WorldEnvironment
var env: Environment
var sky_mat: ProceduralSkyMaterial
var road_mats: Array[StandardMaterial3D] = []
var lit_window_mats: Array[StandardMaterial3D] = []
var lamp_mats: Array[StandardMaterial3D] = []
var stop_anchors: Dictionary = {}
var built := false

func build() -> void:
	if built:
		return
	built = true
	kit = WorldKit.new(self)
	_build_environment()
	var static_root := Node3D.new()
	static_root.name = "StaticWorld"
	add_child(static_root)
	WorldRoads.build(static_root, kit, self)
	WorldCity.build(static_root, kit, self)
	WorldRural.build(static_root, kit, self)
	WorldLandmarks.build(static_root, kit, self)
	_build_ground()

func _build_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#2E6FC7")
	sky_mat.sky_horizon_color = Color("#BFD9F2")
	sky_mat.ground_horizon_color = Color("#BFD9F2")
	sky_mat.ground_bottom_color = Color("#3E5B45")
	sky_mat.sun_angle_max = 22.0
	sky_mat.sun_curve = 0.12
	sky_mat.sky_curve = 0.12
	sky_mat.ground_curve = 0.08
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.95
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.fog_enabled = true
	env.fog_density = 0.0018
	env.fog_light_color = Color("#BFD3EA")
	env.fog_sky_affect = 0.35
	env.fog_sun_scatter = 0.25
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.12
	world_env = WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-52, 38, 0)
	sun.light_color = Color("#FFF3DE")
	sun.light_energy = 1.35
	sun.shadow_enabled = bool(Settings.get_value("shadows"))
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 130.0
	sun.directional_shadow_split_1 = 0.28
	sun.directional_shadow_split_2 = 0.62
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 1.8
	sun.shadow_blur = 1.4
	add_child(sun)

func _build_ground() -> void:
	var ground_mat := kit.mat(Color("#5E7A4B"), 0.97, 0.0)
	var g := MeshInstance3D.new()
	g.name = "Ground"
	var pm := PlaneMesh.new()
	pm.size = Vector2(1000, 900)
	pm.subdivide_width = 1
	pm.subdivide_depth = 1
	g.mesh = pm
	g.material_override = ground_mat
	g.position = Vector3(0, -0.03, 30)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(g)
	# Large dry-earth / field patches for colour variety.
	var patch_mat := kit.mat(Color("#8C855A"), 0.98, 0.0)
	var patches := [
		[Vector3(95, 0, 205), Vector2(60, 40)],
		[Vector3(-60, 0, 215), Vector2(50, 45)],
		[Vector3(230, 0, 60), Vector2(70, 90)],
		[Vector3(-260, 0, 150), Vector2(110, 80)],
		[Vector3(60, 0, -215), Vector2(130, 50)],
	]
	for p in patches:
		var q := MeshInstance3D.new()
		var qm := PlaneMesh.new()
		qm.size = p[1]
		q.mesh = qm
		q.material_override = patch_mat
		q.position = Vector3(p[0].x, -0.02, p[0].z)
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(q)

func register_road_material(m: StandardMaterial3D) -> void:
	if not road_mats.has(m):
		road_mats.append(m)

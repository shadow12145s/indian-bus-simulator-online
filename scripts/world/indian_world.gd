class_name IndianWorld
extends Node3D
## Orchestrates the procedural + Colab-baked HD Indian open world:
## HDRI sky, dynamic shadows, cinematic color grading, bloom, volumetric mist,
## PBR roads with wet reflections, city, rural, landmarks & v2.0 expansion zones.

var kit: WorldKit
var sun: DirectionalLight3D
var world_env: WorldEnvironment
var env: Environment
var sky: Sky
var sky_mat: ProceduralSkyMaterial
var pano_sky_mat: PanoramaSkyMaterial
var road_mats: Array[StandardMaterial3D] = []
var road_shader_mats: Array[ShaderMaterial] = []
var water_shader_mats: Array[ShaderMaterial] = []
var mist_nodes: Array[MeshInstance3D] = []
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
	WorldExpansion.build(static_root, kit, self)
	_build_ground()
	_build_volumetric_mist()
	Settings.quality_changed.connect(apply_quality)
	apply_quality()

func _build_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	sky = Sky.new()
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#2E6FC7")
	sky_mat.sky_horizon_color = Color("#BFD9F2")
	sky_mat.ground_horizon_color = Color("#BFD9F2")
	sky_mat.ground_bottom_color = Color("#3E5B45")
	sky_mat.sun_angle_max = 22.0
	sky_mat.sun_curve = 0.12
	sky_mat.sky_curve = 0.12
	sky_mat.ground_curve = 0.08
	pano_sky_mat = PanoramaSkyMaterial.new()
	pano_sky_mat.energy_multiplier = 1.0
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.95
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.tonemap_white = 1.15
	env.glow_enabled = Settings.bloom_active()
	env.glow_normalized = true
	env.glow_intensity = 0.45
	env.glow_strength = 0.85
	env.glow_bloom = 0.18
	env.glow_hdr_threshold = 0.92
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.fog_enabled = true
	env.fog_density = 0.0018
	env.fog_light_color = Color("#BFD3EA")
	env.fog_sky_affect = 0.35
	env.fog_sun_scatter = 0.28
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.02
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.14
	world_env = WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-52, 38, 0)
	sun.light_color = Color("#FFF3DE")
	sun.light_energy = 1.38
	sun.shadow_enabled = bool(Settings.get_value("shadows"))
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = Settings.shadow_max_distance()
	sun.directional_shadow_split_1 = 0.28
	sun.directional_shadow_split_2 = 0.62
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 1.5
	sun.shadow_blur = 1.6
	add_child(sun)

func apply_sky_panorama(time_id: String, weather_id: String) -> bool:
	var tex := AssetBank.load_sky_panorama(time_id, weather_id)
	if tex != null:
		pano_sky_mat.panorama = tex
		sky.sky_material = pano_sky_mat
		return true
	sky.sky_material = sky_mat
	return false

func apply_quality() -> void:
	if env != null:
		env.glow_enabled = Settings.bloom_active()
		env.tonemap_mode = Environment.TONE_MAPPER_ACES if str(Settings.get_value("quality")) in ["high", "ultra"] else Environment.TONE_MAPPER_FILMIC
	if sun != null:
		sun.shadow_enabled = bool(Settings.get_value("shadows"))
		sun.directional_shadow_max_distance = Settings.shadow_max_distance()
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if Settings.is_ultra() else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	var mist_on := Settings.mist_active()
	for m in mist_nodes:
		if is_instance_valid(m):
			m.visible = mist_on

func _build_ground() -> void:
	var ground_mat := kit.pbr_mat("grass_terrain", Color("#5E7A4B"), 0.96, 0.06, 0.85)
	var g := MeshInstance3D.new()
	g.name = "Ground"
	var pm := PlaneMesh.new()
	pm.size = Vector2(1150, 1050)
	pm.subdivide_width = 2
	pm.subdivide_depth = 2
	g.mesh = pm
	g.material_override = ground_mat
	g.position = Vector3(0, -0.03, 30)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(g)
	# Large dry-earth / field patches for colour variety.
	var patch_mat := kit.pbr_mat("dry_earth", Color("#8C855A"), 0.97, 0.09, 0.75)
	var patches := [
		[Vector3(95, 0, 205), Vector2(65, 45)],
		[Vector3(-60, 0, 215), Vector2(55, 48)],
		[Vector3(230, 0, 60), Vector2(75, 95)],
		[Vector3(-260, 0, 150), Vector2(115, 85)],
		[Vector3(60, 0, -215), Vector2(140, 55)],
		[Vector3(-188, 0, -148), Vector2(80, 65)],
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

func _build_volumetric_mist() -> void:
	var mist_shader := load("res://shaders/volumetric_mist.gdshader") as Shader
	if mist_shader == null:
		return
	var mist_mat := ShaderMaterial.new()
	mist_mat.shader = mist_shader
	mist_mat.set_shader_parameter("density", 0.14)
	mist_mat.set_shader_parameter("drift_speed", 0.04)
	var group_node := kit.group(self, "VolumetricMist")
	var placements := [
		[Vector3(-100, 3.2, 165), Vector2(110, 11), 0.0],
		[Vector3(-85, 4.0, 200), Vector2(125, 13), 24.0],
		[Vector3(70, 2.2, 180), Vector2(140, 8), 0.0],
		[Vector3(165, 2.8, 135), Vector2(95, 10), 42.0],
		[Vector3(-180, 6.5, -135), Vector2(120, 14), -32.0],
		[Vector3(0, 4.5, -170), Vector2(130, 12), 5.0],
	]
	for p in placements:
		var mi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = p[1]
		mi.mesh = qm
		mi.material_override = mist_mat
		mi.position = p[0]
		mi.rotation_degrees = Vector3(0, float(p[2]), 0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = Settings.mist_active()
		group_node.add_child(mi)
		mist_nodes.append(mi)

func register_road_material(m: StandardMaterial3D) -> void:
	if not road_mats.has(m):
		road_mats.append(m)

func register_road_shader_material(sm: ShaderMaterial) -> void:
	if not road_shader_mats.has(sm):
		road_shader_mats.append(sm)

func register_water_shader_material(sm: ShaderMaterial) -> void:
	if not water_shader_mats.has(sm):
		water_shader_mats.append(sm)

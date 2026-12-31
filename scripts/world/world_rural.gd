class_name WorldRural
extends RefCounted
## Village chaupal, fields, huts, cattle, forest (sal trees, rest house,
## watchtower), river, ghats and the village bridge.

static func build(world: Node3D, kit: WorldKit, iw: IndianWorld) -> void:
	var rural := kit.group(world, "Rural")
	_build_river(rural, kit, iw)
	_build_village(rural, kit)
	_build_forest(rural, kit)

# ---------------------------------------------------------------------------
# River + bridge
# ---------------------------------------------------------------------------

static func _build_river(root: Node3D, kit: WorldKit, iw: IndianWorld) -> void:
	var river := kit.group(root, "River")
	var water_mat: Material
	var wshader := load("res://shaders/water_planar.gdshader") as Shader
	if wshader != null:
		var sm := ShaderMaterial.new()
		sm.shader = wshader
		var wnorm := AssetBank.load_texture("water_normal.png")
		if wnorm != null:
			sm.set_shader_parameter("normal_tex", wnorm)
			sm.set_shader_parameter("has_normal_tex", true)
		water_mat = sm
		if iw != null:
			iw.register_water_shader_material(sm)
	else:
		water_mat = kit.mat(Color("#2C7C9E"), 0.1, 0.35, Color("#0E3A55"), 0.08)
	var water := MeshInstance3D.new()
	water.name = "Water"
	var wpm := PlaneMesh.new()
	wpm.size = Vector2(860.0, 21.5)
	wpm.subdivide_width = 36
	wpm.subdivide_depth = 6
	water.mesh = wpm
	water.material_override = water_mat
	water.position = Vector3(0, 0.055, 180)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	river.add_child(water)
	var sand_mat := kit.pbr_mat("river_sand", Color("#CDB98C"), 0.96, 0.22, 0.7)
	for dz in [-11.6, 11.6]:
		var bank := kit.box(river, Vector3(820, 0.04, 3.0), Vector3(0, 0.02, 180 + dz), sand_mat)
		bank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Ripples / white water streaks (thin pale boxes floating on the surface)
	var foam_mat := kit.mat(Color("#CFE9F2"), 0.2, 0.1, Color("#BFE6F2"), 0.15)
	var foam_tf: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 9001
	for i in range(90):
		var fx := rng.randf_range(-340.0, 300.0)
		var fz := 180.0 + rng.randf_range(-9.0, 9.0)
		foam_tf.append(kit.xf(Vector3(fx, 0.07, fz), Vector3(0, rng.randf_range(-12, 12), 0), Vector3(rng.randf_range(2.5, 7.0), 1.0, 0.16)))
	kit.mm_box(river, Vector3(1, 0.01, 1), foam_mat, foam_tf, "Ripples", false)
	# Ghat steps near the village
	var step_mat := kit.mat(Color("#B7A78E"), 0.92, 0.0)
	for i in range(5):
		kit.box(river, Vector3(18, 0.16, 0.8), Vector3(96, 0.3 - float(i) * 0.11, 169.4 - float(i) * 0.75), step_mat)
	for sx in [88.5, 103.5]:
		kit.box(river, Vector3(0.5, 1.2, 4.0), Vector3(sx, 0.55, 167.6), step_mat)
	# Two wooden boats
	var boat_mat := kit.mat(Color("#6D4C33"), 0.9, 0.0)
	for bpos in [Vector3(52, 0.22, 178.5), Vector3(128, 0.22, 181.5)]:
		kit.box(river, Vector3(4.2, 0.35, 1.3), bpos, boat_mat, Vector3(0, 8, 0))
		kit.box(river, Vector3(1.1, 0.25, 0.9), bpos + Vector3(0, 0.3, 0), kit.mat(Color("#D7C6A0"), 0.85))
		kit.box(river, Vector3(0.08, 1.8, 0.08), bpos + Vector3(1.2, 0.6, 0.2), boat_mat, Vector3(0, 0, 24))
	# Bridge where Village Main Road (x = 70) crosses the river
	var bridge := kit.group(river, "VillageBridge")
	var concrete := kit.mat(Color("#9E9B93"), 0.86, 0.0)
	var rail_mat := kit.mat(Color("#D9DDE2"), 0.6, 0.3)
	kit.box(bridge, Vector3(11.2, 0.16, 34.0), Vector3(70, 0.085, 180), concrete)
	kit.box(bridge, Vector3(8.4, 0.06, 34.0), Vector3(70, 0.2, 180), WorldRoads.road_material(kit, "rural"))
	for sx in [-5.3, 5.3]:
		kit.box_col(bridge, Vector3(0.38, 1.0, 34.0), Vector3(70 + sx, 0.66, 180), rail_mat, Vector3.ZERO, "BridgeRail")
		kit.box(bridge, Vector3(0.5, 0.16, 34.0), Vector3(70 + sx, 1.2, 180), concrete)
		kit.box(bridge, Vector3(0.36, 0.38, 34.0), Vector3(70 + sx, 1.82, 180), rail_mat)
		for pz in range(-16, 17, 4):
			kit.box(bridge, Vector3(0.22, 0.5, 0.22), Vector3(70 + sx, 1.5, 180 + float(pz)), rail_mat)
	# Piers
	for pz2 in [-7.0, 7.0]:
		for sx2 in [-5.8, 5.8]:
			kit.cyl(bridge, 0.65, 2.2, Vector3(70 + sx2, -0.7, 180 + pz2), concrete, Vector3.ZERO, 0.55, 10)
		kit.box(bridge, Vector3(12.4, 0.5, 0.8), Vector3(70, 0.25, 180 + pz2), concrete)
	# Bridge name boards
	kit.box(bridge, Vector3(4.6, 0.9, 0.18), Vector3(70, 2.9, 163.2), kit.mat(Color("#0B5D3B"), 0.6))
	kit.label3d(bridge, "ग्राम सेतु  •  VILLAGE BRIDGE", Vector3(70, 2.9, 163.08), Vector3(0, 180, 0), 48, 0.009, Color("#FFF7D6"))
	kit.box(bridge, Vector3(0.18, 0.9, 4.6), Vector3(75.0, 2.9, 180.0), kit.mat(Color("#0B5D3B"), 0.6))
	kit.label3d(bridge, "ग्राम सेतु", Vector3(75.12, 2.9, 180.0), Vector3(0, 90, 0), 48, 0.009, Color("#FFF7D6"))
	kit.box(bridge, Vector3(0.18, 0.9, 4.6), Vector3(64.9, 2.9, 180.0), kit.mat(Color("#0B5D3B"), 0.6))
	kit.label3d(bridge, "VILLAGE BRIDGE", Vector3(64.78, 2.9, 180.0), Vector3(0, -90, 0), 48, 0.009, Color("#FFF7D6"))

# ---------------------------------------------------------------------------
# Village
# ---------------------------------------------------------------------------

static func _house(parent: Node3D, kit: WorldKit, pos: Vector3, yaw: float, w: float, d: float, h: float, wall_col: Color, roof_col: Color) -> Node3D:
	var house := kit.group(parent, "House", pos, yaw)
	var wall_mat := kit.mat(wall_col, 0.92, 0.0)
	var roof_mat := kit.mat(roof_col, 0.88, 0.0)
	var trim := kit.mat(wall_col.darkened(0.25), 0.9, 0.0)
	var dark := kit.mat(Color("#2B2F36"), 0.8, 0.0)
	kit.box_col(house, Vector3(w, h, d), Vector3(0, h * 0.5, 0), wall_mat, Vector3.ZERO, "Walls")
	kit.box(house, Vector3(w + 0.4, 0.4, d + 0.4), Vector3(0, 0.2, 0), trim)
	kit.box(house, Vector3(w + 0.25, 1.0, d + 0.25), Vector3(0, 0.9, 0), trim)
	# Door + windows (front = local +Z)
	var wood := kit.mat(Color("#5D4037"), 0.85, 0.0)
	kit.box(house, Vector3(1.05, 2.0, 0.12), Vector3(-w * 0.2, 1.4, d * 0.5 + 0.04), wood)
	kit.box(house, Vector3(0.95, 1.05, 0.1), Vector3(w * 0.24, 1.85, d * 0.5 + 0.05), dark)
	kit.box(house, Vector3(w * 0.2, 0.08, 0.12), Vector3(w * 0.24, 1.85, d * 0.5 + 0.06), trim)
	for wx in [-w * 0.32, w * 0.32]:
		kit.box(house, Vector3(0.1, 0.95, 0.85), Vector3(w * 0.5 + 0.04, 1.9, wx), dark)
	# Pitched roof (two slabs + ridge)
	var ridge_h: float = (w * 0.5) * 0.50
	var slab_len: float = (w * 0.5) / cos(deg_to_rad(26.5)) + 0.55
	for sx in [-1.0, 1.0]:
		kit.box(house, Vector3(slab_len, 0.16, d + 1.0), Vector3(float(sx) * w * 0.25, h + ridge_h * 0.5, 0), roof_mat, Vector3(0, 0, -float(sx) * 26.5))
	kit.box(house, Vector3(0.3, 0.22, d + 1.1), Vector3(0, h + ridge_h + 0.03, 0), trim)
	# Front veranda slab + posts
	kit.box(house, Vector3(w * 0.85, 0.12, 2.2), Vector3(0, 2.8, d * 0.5 + 1.05), roof_mat, Vector3(10, 0, 0))
	for px in [-w * 0.4, w * 0.4]:
		kit.cyl(house, 0.09, 2.8, Vector3(px, 1.4, d * 0.5 + 2.0), wood, Vector3.ZERO, 0.09, 6)
	return house

static func _cow(parent: Node3D, kit: WorldKit, pos: Vector3, yaw: float) -> void:
	var cow := kit.group(parent, "Cow", pos, yaw)
	var hide := kit.mat(Color("#EDE7DC"), 0.9, 0.0)
	var brown := kit.mat(Color("#8D6E63"), 0.9, 0.0)
	var dark := kit.mat(Color("#2B2B2B"), 0.8, 0.0)
	kit.sphere(cow, 0.62, Vector3(0, 1.05, 0), hide, 0.78, 10).scale = Vector3(0.78, 1.0, 1.45)
	kit.box(cow, Vector3(0.42, 0.5, 0.55), Vector3(0, 1.42, -0.92), brown)
	kit.sphere(cow, 0.24, Vector3(0, 1.3, -1.28), hide, 0.85, 8)
	for hx in [-0.16, 0.16]:
		kit.cyl(cow, 0.035, 0.42, Vector3(hx, 1.75, -0.98), hide, Vector3(-18, 0, float(hx) * 90.0), 0.012, 5)
	for lx in [-0.24, 0.24]:
		for lz in [-0.62, 0.62]:
			kit.box(cow, Vector3(0.15, 0.78, 0.15), Vector3(lx, 0.39, lz), hide)
	kit.box(cow, Vector3(0.06, 0.7, 0.06), Vector3(0, 0.8, 0.95), hide, Vector3(-18, 0, 0))
	kit.col_body(cow, Vector3(1.0, 1.6, 2.0), Vector3(0, 0.8, -0.3))

static func _wind_leaf_mat(shader: Shader, color: Color, strength: float, tex: Texture2D) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = shader
	sm.set_shader_parameter("tint", color)
	sm.set_shader_parameter("wind_strength", strength)
	if tex != null:
		sm.set_shader_parameter("albedo_tex", tex)
		sm.set_shader_parameter("has_albedo_tex", true)
	return sm

static func _build_village(root: Node3D, kit: WorldKit) -> void:
	var village := kit.group(root, "Village")
	var rng := RandomNumberGenerator.new()
	rng.seed = 77123
	# Mud-plaster ground patch + fields
	var earth := kit.mat(Color("#B08A5E"), 0.97, 0.0)
	var patch := kit.box(village, Vector3(110, 0.03, 100), Vector3(68, 0.008, 190), earth, Vector3.ZERO, "VillageEarth")
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var crops := [Color("#7FA83A"), Color("#C9B239"), Color("#4F8A3D"), Color("#D4A03C")]
	var plot_i := 0
	for fpos in [Vector3(30, 0.02, 205), Vector3(108, 0.02, 208), Vector3(24, 0.02, 142), Vector3(112, 0.02, 140)]:
		var fmat := kit.mat(crops[plot_i % crops.size()], 0.96, 0.0)
		kit.box(village, Vector3(30, 0.03, 24), fpos, fmat, Vector3.ZERO, "Field")
		var row_mat := kit.mat(crops[plot_i % crops.size()].darkened(0.18), 0.95, 0.0)
		var row_tf: Array = []
		for r in range(8):
			for c in range(14):
				var rx: float = fpos.x - 12.5 + float(c) * 1.9 + float(r % 2) * 0.9
				var rz: float = fpos.z - 10.0 + float(r) * 2.8
				row_tf.append(kit.xf(Vector3(rx, 0.3, rz), Vector3(0, float(r) * 17.0, 0), Vector3(1.0, 1.0, 1.0)))
		kit.mm_box(village, Vector3(0.24, 0.55, 1.8), row_mat, row_tf, "CropRows", false)
		plot_i += 1
	# Houses: [x, z, yaw, w, d, h, wall_colour, roof_colour]
	var walls := [Color("#E9D8B4"), Color("#D9A47C"), Color("#C7DCE8"), Color("#B9D8B0"), Color("#EFC3C3"), Color("#F0E2C0")]
	var roofs := [Color("#B5532A"), Color("#8C8C8C"), Color("#C9A55A"), Color("#A0442A")]
	var houses := [
		[25.0, 146.5, 0.0, 8.5, 6.4, 3.4, 0, 0],
		[37.5, 146.5, 0.0, 7.6, 6.2, 3.2, 2, 1],
		[50.0, 146.5, 0.0, 8.8, 6.6, 3.6, 3, 0],
		[60.5, 146.8, 0.0, 6.4, 5.8, 3.0, 4, 2],
		[29.0, 162.8, 180.0, 8.0, 6.4, 3.3, 5, 0],
		[42.5, 162.8, 180.0, 8.6, 6.4, 3.5, 1, 1],
		[56.0, 162.8, 180.0, 9.0, 6.6, 3.4, 2, 3],
		[102.0, 150.0, 0.0, 8.4, 6.4, 3.4, 0, 0],
		[115.0, 150.0, 0.0, 8.0, 6.2, 3.2, 3, 2],
		[128.0, 150.2, 0.0, 7.4, 6.0, 3.1, 5, 1],
		[96.0, 167.8, 180.0, 8.6, 6.4, 3.4, 4, 0],
		[109.5, 167.8, 180.0, 8.0, 6.2, 3.3, 2, 3],
		[122.5, 167.8, 180.0, 8.2, 6.4, 3.5, 1, 0],
		[60.5, 205.0, 90.0, 9.0, 6.6, 3.5, 0, 0],
		[60.0, 219.0, 90.0, 8.4, 6.4, 3.3, 3, 1],
		[82.5, 207.0, -90.0, 8.8, 6.4, 3.5, 5, 2],
		[83.0, 221.0, -90.0, 8.2, 6.2, 3.2, 4, 0],
	]
	for hdata in houses:
		_house(village, kit, Vector3(float(hdata[0]), 0.0, float(hdata[1])), float(hdata[2]), float(hdata[3]), float(hdata[4]), float(hdata[5]), walls[int(hdata[6])], roofs[int(hdata[7])])
	# Village gate across the main road
	var gate_mat := kit.mat(Color("#8D3B1E"), 0.8, 0.0)
	var gate_yel := kit.mat(Color("#E9B12A"), 0.75, 0.0)
	for gx in [64.2, 75.8]:
		kit.box_col(village, Vector3(0.7, 6.6, 0.7), Vector3(gx, 3.3, 136.5), gate_mat, Vector3.ZERO, "VillageGate")
		kit.box(village, Vector3(0.95, 0.3, 0.95), Vector3(gx, 0.15, 136.5), gate_yel)
	kit.box(village, Vector3(14.2, 1.25, 0.5), Vector3(70, 7.0, 136.5), gate_mat)
	kit.box(village, Vector3(14.4, 0.16, 0.62), Vector3(70, 7.72, 136.5), gate_yel)
	kit.label3d(village, "ग्राम चौपाल", Vector3(70, 7.02, 136.2), Vector3(0, 180, 0), 96, 0.0095, Color("#FFE9A8"))
	kit.label3d(village, "VILLAGE CHAUPAL", Vector3(70, 7.02, 136.8), Vector3.ZERO, 80, 0.0085, Color("#FFE9A8"))
	# Chaupal: raised platform, pillars, banyan tree, charpai cots
	var chaupal := kit.group(village, "Chaupal", Vector3(86.5, 0, 147.5))
	var stone := kit.mat(Color("#B9AE99"), 0.93, 0.0)
	var wood := kit.mat(Color("#7A5230"), 0.88, 0.0)
	var thatch := kit.mat(Color("#C7A457"), 0.92, 0.0)
	kit.box(chaupal, Vector3(7.6, 0.42, 8.0), Vector3(0, 0.21, 0), stone)
	for px in [-3.2, 3.2]:
		for pz in [-3.4, 3.4]:
			kit.cyl(chaupal, 0.14, 3.4, Vector3(px, 2.1, pz), wood, Vector3.ZERO, 0.12, 8)
	kit.box(chaupal, Vector3(8.6, 0.2, 9.0), Vector3(0, 3.95, 0), thatch, Vector3(0, 0, 5))
	for cot in [Vector3(-1.8, 0.58, 1.8), Vector3(1.6, 0.58, -2.2)]:
		kit.box(chaupal, Vector3(1.1, 0.1, 2.0), cot, wood)
		for cx in [-0.45, 0.45]:
			for cz in [-0.85, 0.85]:
				kit.box(chaupal, Vector3(0.09, 0.32, 0.09), cot + Vector3(cx, -0.16, cz), wood)
	# Banyan tree beside the chaupal
	var bark := kit.mat(Color("#6B4A2F"), 0.95, 0.0)
	var banyan := kit.group(village, "Banyan", Vector3(93.5, 0, 141.5))
	kit.cyl(banyan, 1.25, 4.6, Vector3(0, 2.3, 0), bark, Vector3.ZERO, 0.8, 10)
	var leaf_mat := kit.mat(Color("#2F7D32"), 0.92, 0.0)
	var leaf2 := kit.mat(Color("#3D9142"), 0.92, 0.0)
	kit.sphere(banyan, 4.2, Vector3(0, 7.0, 0), leaf_mat, 0.62, 10)
	kit.sphere(banyan, 3.2, Vector3(-2.8, 6.2, 1.2), leaf2, 0.6, 9)
	kit.sphere(banyan, 3.4, Vector3(2.6, 6.0, -1.4), leaf_mat, 0.58, 9)
	for i in range(7):
		var a := float(i) * TAU / 7.0
		kit.cyl(banyan, 0.09, 4.2, Vector3(cos(a) * 3.6, 2.1, sin(a) * 3.6), bark, Vector3(0, 0, 0), 0.06, 6)
	kit.col_body(banyan, Vector3(2.2, 4.5, 2.2), Vector3(0, 2.25, 0))
	# Hand pump + water tank
	kit.cyl(village, 0.14, 1.5, Vector3(78.5, 0.75, 151.5), kit.mat(Color("#2E6F6A"), 0.5, 0.5), Vector3.ZERO, 0.12, 8)
	kit.box(village, Vector3(0.1, 0.1, 0.65), Vector3(78.5, 1.35, 151.9), kit.mat(Color("#2E6F6A"), 0.5, 0.5), Vector3(18, 0, 0))
	kit.box(village, Vector3(2.2, 0.2, 2.2), Vector3(78.5, 0.12, 151.7), stone)
	kit.cyl(village, 1.5, 3.2, Vector3(46, 3.6, 139), kit.mat(Color("#20262C"), 0.55, 0.2), Vector3.ZERO, 1.5, 12)
	for tx in [-1.0, 1.0]:
		for tz in [-1.0, 1.0]:
			kit.box(village, Vector3(0.16, 2.0, 0.16), Vector3(46 + tx, 1.0, 139 + tz), kit.mat(Color("#5A5F66"), 0.6, 0.4))
	# Cows and a bullock cart parked in the village
	_cow(village, kit, Vector3(59.0, 0.0, 150.6), 35.0)
	_cow(village, kit, Vector3(78.8, 0.0, 164.0), -70.0)
	_cow(village, kit, Vector3(33.0, 0.0, 156.2), 80.0)
	var cart := kit.group(village, "BullockCart", Vector3(46.5, 0, 171.5), 25.0)
	kit.box(cart, Vector3(2.8, 0.16, 1.3), Vector3(0, 0.85, 0), wood)
	for sx in [-0.8, 0.8]:
		kit.cyl(cart, 0.58, 0.12, Vector3(sx, 0.62, 0.75), wood, Vector3(90, 0, 0), 0.58, 12)
	kit.box(cart, Vector3(0.12, 1.1, 0.12), Vector3(-0.4, 0.72, -1.75), wood, Vector3(-62, 0, 0))
	kit.box(cart, Vector3(0.12, 1.1, 0.12), Vector3(0.4, 0.72, -1.75), wood, Vector3(-62, 0, 0))
	# Village school / panchayat board
	kit.box(village, Vector3(0.16, 2.4, 0.16), Vector3(76.5, 1.2, 171.0), wood)
	kit.box(village, Vector3(1.8, 1.3, 0.14), Vector3(76.5, 2.2, 171.0), kit.mat(Color("#F0E6CE"), 0.85))
	kit.label3d(village, "ग्राम पंचायत\nVILLAGE PANCHAYAT", Vector3(76.5, 2.2, 170.9), Vector3(0, 180, 0), 34, 0.007, Color("#3B2A1A"))
	# Scattered village trees
	var vtrunk: Array = []
	var vleaf: Array = []
	for i in range(26):
		var tx2 := rng.randf_range(10.0, 138.0)
		var tz2 := rng.randf_range(132.0, 232.0)
		var info := WorldData.nearest_road_info(Vector3(tx2, 0, tz2))
		if bool(info["on_road"]) or absf(tz2 - 180.0) < 14.0:
			continue
		if tx2 > 56.0 and tx2 < 84.0 and tz2 > 134.0 and tz2 < 146.0:
			continue
		var s := rng.randf_range(0.9, 1.45)
		vtrunk.append(kit.xf(Vector3(tx2, 2.1 * s, tz2), Vector3.ZERO, Vector3(s, s, s)))
		vleaf.append(kit.xf(Vector3(tx2, 5.4 * s, tz2), Vector3(0, rng.randf_range(0, 180), 0), Vector3(s, s * 0.92, s)))
	if not vtrunk.is_empty():
		var tm := CylinderMesh.new()
		tm.top_radius = 0.2
		tm.bottom_radius = 0.32
		tm.height = 4.2
		tm.radial_segments = 7
		tm.rings = 1
		kit.mm_mesh(village, tm, bark, vtrunk, "VillageTrunks")
		var lm := SphereMesh.new()
		lm.radius = 2.7
		lm.height = 5.4
		lm.radial_segments = 8
		lm.rings = 4
		kit.mm_mesh(village, lm, kit.mat(Color("#4C8C3F"), 0.92), vleaf, "VillageCanopies")

# ---------------------------------------------------------------------------
# Forest + rest house + watchtower
# ---------------------------------------------------------------------------

static func _build_forest(root: Node3D, kit: WorldKit) -> void:
	var forest := kit.group(root, "Forest")
	var rng := RandomNumberGenerator.new()
	rng.seed = 606060
	# Dark forest floor
	var floor_mat := kit.pbr_mat("forest_floor", Color("#3F5B35"), 0.97, 0.14, 0.85)
	var floor_box := kit.box(forest, Vector3(175, 0.03, 165), Vector3(-98, 0.004, 195), floor_mat, Vector3.ZERO, "ForestFloor")
	floor_box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var trunk_mat := kit.pbr_mat("tree_bark", Color("#5B4029"), 0.95, 0.45, 1.0)
	var leaf_shader := load("res://shaders/foliage_wind.gdshader") as Shader
	var leaf_tex := AssetBank.load_texture("foliage_albedo.png")
	var leaf_dark: Material
	var leaf_mid: Material
	var leaf_light: Material
	if leaf_shader != null:
		leaf_dark = _wind_leaf_mat(leaf_shader, Color("#22582C"), 0.08, leaf_tex)
		leaf_mid = _wind_leaf_mat(leaf_shader, Color("#2F7A3A"), 0.10, leaf_tex)
		leaf_light = _wind_leaf_mat(leaf_shader, Color("#4B8F3F"), 0.12, leaf_tex)
	else:
		leaf_dark = kit.mat(Color("#22582C"), 0.93, 0.0)
		leaf_mid = kit.mat(Color("#2F7A3A"), 0.93, 0.0)
		leaf_light = kit.mat(Color("#4B8F3F"), 0.93, 0.0)
	var trunk_tf: Array = []
	var dark_tf: Array = []
	var mid_tf: Array = []
	var light_tf: Array = []
	var placed := 0
	var attempts := 0
	while placed < 270 and attempts < 1400:
		attempts += 1
		var tx := rng.randf_range(-180.0, -14.0)
		var tz := rng.randf_range(98.0, 272.0)
		if tz > 166.0 and tz < 194.0:
			continue
		if tx > 8.0 and tz < 236.0:
			continue
		var p := Vector3(tx, 0, tz)
		var road := WorldData.nearest_road_info(p, 30.0)
		if bool(road["on_road"]) and float(road["distance"]) < float(road["width"]) * 0.5 + 2.6:
			continue
		if p.distance_to(Vector3(-82.3, 0, 150.0)) < 11.0:
			continue
		if p.distance_to(Vector3(-120.0, 0, 112.0)) < 12.0:
			continue
		# Thin out trees far from the forest core for a natural falloff.
		var core := Vector2(-95.0, 190.0)
		var dist_core := Vector2(tx, tz).distance_to(core)
		if dist_core > 95.0 and rng.randf() < 0.45:
			continue
		var s := rng.randf_range(0.85, 1.6)
		trunk_tf.append(kit.xf(Vector3(tx, 2.4 * s, tz), Vector3(0, rng.randf_range(0, 180), 0), Vector3(s, s, s)))
		var canopy := kit.xf(Vector3(tx, 6.35 * s, tz), Vector3(0, rng.randf_range(0, 180), 0), Vector3(s, s * rng.randf_range(0.95, 1.25), s))
		var pick := rng.randf()
		if pick < 0.42:
			dark_tf.append(canopy)
		elif pick < 0.78:
			mid_tf.append(canopy)
		else:
			light_tf.append(canopy)
		placed += 1
	var tm := CylinderMesh.new()
	tm.top_radius = 0.2
	tm.bottom_radius = 0.36
	tm.height = 4.8
	tm.radial_segments = 7
	tm.rings = 1
	kit.mm_mesh(forest, tm, trunk_mat, trunk_tf, "ForestTrunks")
	var lm := SphereMesh.new()
	lm.radius = 2.9
	lm.height = 5.8
	lm.radial_segments = 8
	lm.rings = 4
	kit.mm_mesh(forest, lm, leaf_dark, dark_tf, "ForestCanopyDark")
	kit.mm_mesh(forest, lm, leaf_mid, mid_tf, "ForestCanopyMid")
	kit.mm_mesh(forest, lm, leaf_light, light_tf, "ForestCanopyLight")
	# Forest Rest House
	var rest := kit.group(forest, "ForestRestHouse", Vector3(-124.0, 0, 108.0), 18.0)
	var stone := kit.mat(Color("#8E877B"), 0.92, 0.0)
	var wood := kit.mat(Color("#6E4B2E"), 0.88, 0.0)
	var roof_m := kit.mat(Color("#5E3A24"), 0.85, 0.0)
	kit.box_col(rest, Vector3(9.0, 3.6, 6.0), Vector3(0, 1.8, 0), stone, Vector3.ZERO, "RestHouseWalls")
	kit.box(rest, Vector3(9.2, 0.9, 6.2), Vector3(0, 0.45, 0), kit.mat(Color("#6F6A61"), 0.92))
	for sx in [-1.0, 1.0]:
		kit.box(rest, Vector3(5.6, 0.18, 7.2), Vector3(float(sx) * 2.3, 4.5, 0), roof_m, Vector3(0, 0, -float(sx) * 27.0))
	kit.box(rest, Vector3(0.3, 0.24, 7.4), Vector3(0, 5.75, 0), roof_m)
	kit.box(rest, Vector3(1.15, 2.1, 0.14), Vector3(0, 1.45, 3.04), wood)
	kit.box(rest, Vector3(1.5, 1.2, 0.14), Vector3(-3.0, 2.0, 3.04), kit.mat(Color("#243447"), 0.2, 0.4))
	kit.box(rest, Vector3(1.5, 1.2, 0.14), Vector3(3.0, 2.0, 3.04), kit.mat(Color("#243447"), 0.2, 0.4))
	kit.box(rest, Vector3(5.4, 0.14, 1.9), Vector3(0, 3.0, 4.0), roof_m, Vector3(12, 0, 0))
	for px in [-2.5, 2.5]:
		kit.cyl(rest, 0.1, 3.0, Vector3(px, 1.5, 4.8), wood, Vector3.ZERO, 0.1, 6)
	kit.box(rest, Vector3(4.8, 0.85, 0.16), Vector3(0, 3.3, 3.1), kit.mat(Color("#1F3B2C"), 0.6))
	kit.label3d(rest, "FOREST REST HOUSE\nवन विश्राम गृह", Vector3(0, 3.3, 3.2), Vector3.ZERO, 48, 0.0085, Color("#FFE9A8"))
	# Forest watchtower
	var tower := kit.group(forest, "Watchtower", Vector3(-108.0, 0, 157.0))
	for px2 in [-1.5, 1.5]:
		for pz2 in [-1.5, 1.5]:
			kit.box(tower, Vector3(0.22, 7.2, 0.22), Vector3(px2, 3.6, pz2), wood)
			kit.box(tower, Vector3(0.16, 0.16, 3.4), Vector3(px2, 3.4, 0), wood, Vector3(35 if pz2 > 0 else -35, 0, 0))
	kit.box(tower, Vector3(3.8, 0.2, 3.8), Vector3(0, 7.2, 0), wood)
	for rx in [-1.8, 1.8]:
		kit.box(tower, Vector3(0.1, 0.9, 3.8), Vector3(rx, 7.75, 0), wood)
		kit.box(tower, Vector3(3.8, 0.9, 0.1), Vector3(0, 7.75, rx), wood)
	kit.box(tower, Vector3(4.6, 0.16, 4.6), Vector3(0, 9.4, 0), roof_m, Vector3(0, 0, 4))
	for px3 in [-1.9, 1.9]:
		for pz3 in [-1.9, 1.9]:
			kit.box(tower, Vector3(0.14, 2.2, 0.14), Vector3(px3, 8.3, pz3), wood)
	kit.col_body(tower, Vector3(3.4, 7.0, 3.4), Vector3(0, 3.5, 0))
	# Forest range signboard on a stone plinth
	var sign := kit.group(forest, "ForestSign", Vector3(-105.0, 0, 131.5), 12.0)
	kit.box(sign, Vector3(0.25, 3.4, 0.25), Vector3(-2.2, 1.7, 0), wood)
	kit.box(sign, Vector3(0.25, 3.4, 0.25), Vector3(2.2, 1.7, 0), wood)
	kit.box(sign, Vector3(5.4, 1.7, 0.22), Vector3(0, 3.0, 0), kit.mat(Color("#5D3A1A"), 0.7))
	kit.label3d(sign, "FOREST RANGE\nवन विभाग चौकी", Vector3(0, 3.0, 0.14), Vector3.ZERO, 56, 0.0095, Color("#FFF3D0"))
	kit.label3d(sign, "FOREST RANGE", Vector3(0, 3.0, -0.14), Vector3(0, 180, 0), 56, 0.0095, Color("#FFF3D0"))

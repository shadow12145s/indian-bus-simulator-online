class_name BusModel
extends Node3D
## Procedural, original Indian bus body + interior built from Godot primitives.
## No external 3D assets: paint, livery, windows, doors, seats, dashboard, wipers,
## lights and decorations are assembled in GDScript and materials are PBR-tuned.

var spec: Dictionary = {}
var custom: Dictionary = {}
var simplified := false
var length := 11.2
var width := 2.52
var height := 3.22
var half_len := 5.6
var style := "ordinary"
var wheel_rim_color := Color("#D7DEE6")

var mat_paint: StandardMaterial3D
var mat_accent: StandardMaterial3D
var mat_dark: StandardMaterial3D
var mat_glass: StandardMaterial3D
var mat_chrome: StandardMaterial3D
var mat_interior: StandardMaterial3D
var mat_seat: StandardMaterial3D
var mat_floor: StandardMaterial3D
var mat_dash: StandardMaterial3D
var mat_headlight: StandardMaterial3D
var mat_taillight: StandardMaterial3D
var mat_ind_l: StandardMaterial3D
var mat_ind_r: StandardMaterial3D
var mat_reverse: StandardMaterial3D
var mat_plate: StandardMaterial3D
var mat_roof: StandardMaterial3D
var mat_curtain: StandardMaterial3D
var mat_light_strip: StandardMaterial3D

var door_pivot: Node3D
var door_panels: Array[MeshInstance3D] = []
var wiper_pivots: Array[Node3D] = []
var headlight_spots: Array[SpotLight3D] = []
var steering_wheel_pivot: Node3D
var route_label: Label3D
var company_labels: Array[Label3D] = []
var plate_labels: Array[Label3D] = []
var interior_group: Node3D
var exterior_detail_group: Node3D
var decor_garland: Node3D
var decor_flags: Node3D
var decor_namaste: Label3D
var door_open_amount := 0.0
var _side_window_mesh: MultiMeshInstance3D
var _door_base_pos := Vector3.ZERO
var _seat_nodes: Array[MultiMeshInstance3D] = []
var _taillight_base_energy := 0.55

func setup(p_spec: Dictionary, p_custom: Dictionary, p_simplified: bool = false) -> void:
	spec = p_spec
	custom = p_custom
	simplified = p_simplified
	length = float(spec.get("length", 11.2))
	width = float(spec.get("width", 2.52))
	height = float(spec.get("height", 3.22))
	half_len = length * 0.5
	style = str(spec.get("style", "ordinary"))
	_make_materials()
	_build_body()
	if not simplified:
		_build_interior()
	_build_doors()
	_build_lights_and_details()
	apply_customization(p_custom)

# ---------------------------------------------------------------------------
# Materials
# ---------------------------------------------------------------------------

func _std(color: Color, roughness: float = 0.55, metallic: float = 0.0, emission: Color = Color.BLACK, energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	m.metallic_specular = 0.5
	m.emission_enabled = energy > 0.0
	m.emission = emission
	m.emission_energy_multiplier = energy
	return m

func _make_materials() -> void:
	var paint := UIFactory.to_color(str(custom.get("paint", spec.get("default_paint", "#D7261E"))))
	var accent := UIFactory.to_color(str(custom.get("accent", spec.get("default_accent", "#FFFFFF"))))
	mat_paint = _std(paint, 0.24, 0.34)
	mat_paint.clearcoat_enabled = true
	mat_paint.clearcoat = 0.88
	mat_paint.clearcoat_roughness = 0.12
	var paint_n := AssetBank.load_texture("car_paint_normal.png")
	if paint_n != null:
		mat_paint.normal_enabled = true
		mat_paint.normal_texture = paint_n
		mat_paint.normal_scale = 0.22
		mat_paint.uv1_scale = Vector3(2.5, 2.5, 2.5)
	mat_accent = _std(accent, 0.38, 0.15)
	mat_dark = _std(Color("#15181E"), 0.62, 0.15)
	mat_glass = _std(Color("#0B1D2E"), 0.08, 0.45)
	mat_glass.emission_enabled = true
	mat_glass.emission = Color("#16344D")
	mat_glass.emission_energy_multiplier = 0.25
	mat_chrome = _std(Color("#D7DEE6"), 0.16, 0.9)
	mat_floor = _std(Color("#22262D"), 0.85, 0.0)
	mat_roof = _std(paint.darkened(0.18), 0.5, 0.15)
	mat_curtain = _std(Color("#1E2A44"), 0.8, 0.0)
	mat_plate = _std(Color("#F2F2E8"), 0.55, 0.0)
	mat_headlight = _std(Color("#FFF3D4"), 0.2, 0.1, Color("#FFE7B0"), 0.25)
	mat_taillight = _std(Color("#7A0A0A"), 0.3, 0.0, Color("#FF2A1A"), _taillight_base_energy)
	mat_ind_l = _std(Color("#8A5200"), 0.35, 0.0, Color("#FF9A1A"), 0.08)
	mat_ind_r = _std(Color("#8A5200"), 0.35, 0.0, Color("#FF9A1A"), 0.08)
	mat_reverse = _std(Color("#9AA4AE"), 0.3, 0.0, Color("#FFFFFF"), 0.05)
	mat_light_strip = _std(Color("#FFF6E0"), 0.4, 0.0, Color("#FFEFC2"), 0.5)
	mat_dash = _std(Color("#1C1F26"), 0.72, 0.08)
	mat_seat = _std(Color("#4B5563"), 0.82, 0.0)
	mat_interior = _std(Color("#1F2937"), 0.7, 0.05)
	_update_interior_materials()

func _update_interior_materials() -> void:
	var inter: Dictionary = GameData.INTERIORS.get(str(custom.get("interior", "slate")), GameData.INTERIORS["slate"])
	var seat_col := UIFactory.to_color(str(inter["color"]))
	var trim_col := UIFactory.to_color(str(inter["trim"]))
	if mat_seat == null:
		mat_seat = _std(seat_col, 0.82, 0.0)
	else:
		mat_seat.albedo_color = seat_col
	if mat_interior == null:
		mat_interior = _std(trim_col, 0.7, 0.05)
	else:
		mat_interior.albedo_color = trim_col

# ---------------------------------------------------------------------------
# Mesh helpers
# ---------------------------------------------------------------------------

func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, node_name: String = "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	if node_name != "":
		mi.name = node_name
	parent.add_child(mi)
	return mi

func _cyl(parent: Node3D, radius: float, cyl_height: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, node_name: String = "", top_radius: float = -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = radius
	mesh.top_radius = radius if top_radius < 0.0 else top_radius
	mesh.height = cyl_height
	mesh.radial_segments = 14
	mesh.rings = 1
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	if node_name != "":
		mi.name = node_name
	parent.add_child(mi)
	return mi

func _sphere(parent: Node3D, radius: float, pos: Vector3, mat: Material, squash: float = 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0 * squash
	mesh.radial_segments = 10
	mesh.rings = 5
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

func _label(parent: Node3D, text: String, pos: Vector3, rot_deg: Vector3, font_size: int, pixel_size: float, color: Color, outline: int = 0, outline_color: Color = Color.BLACK) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UIFactory.font("bold")
	l.font_size = font_size
	l.pixel_size = pixel_size
	l.modulate = color
	l.outline_size = outline
	l.outline_modulate = outline_color
	l.position = pos
	l.rotation_degrees = rot_deg
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	l.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	parent.add_child(l)
	return l

func _multimesh_box(parent: Node3D, size: Vector3, transforms: Array, mat: Material, node_name: String = "") -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = size
	mm.mesh = bm
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	if node_name != "":
		mmi.name = node_name
	parent.add_child(mmi)
	return mmi

func _xform(pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> Transform3D:
	var b := Basis.from_euler(rot_deg * (PI / 180.0))
	return Transform3D(b, pos)

# ---------------------------------------------------------------------------
# Exterior body
# ---------------------------------------------------------------------------

func _build_body() -> void:
	var w := width
	var hl := half_len
	var h := height
	var roof_y := h
	var upper_bottom := 1.52
	var upper_h := roof_y - upper_bottom
	# Main shell (boxes; interior views exploit back-face culling to see outside)
	_box(self, Vector3(w, 0.98, length - 0.08), Vector3(0, 1.03, 0), mat_paint)
	_box(self, Vector3(w - 0.05, upper_h, length - 0.12), Vector3(0, upper_bottom + upper_h * 0.5, 0), mat_paint)
	_box(self, Vector3(w - 0.12, 0.1, length - 0.35), Vector3(0, roof_y + 0.02, 0), mat_roof)
	# Skirts + bumpers
	_box(self, Vector3(w + 0.02, 0.16, length - 0.2), Vector3(0, 0.62, 0), mat_dark)
	_box(self, Vector3(w + 0.04, 0.3, 0.26), Vector3(0, 0.76, -hl - 0.02), mat_dark)
	_box(self, Vector3(w + 0.02, 0.28, 0.22), Vector3(0, 0.76, hl + 0.02), mat_dark)
	# Saffron/teal accent bands
	_box(self, Vector3(w + 0.025, 0.13, length - 0.3), Vector3(0, 1.4, 0), mat_accent)
	_box(self, Vector3(w + 0.028, 0.045, length - 0.3), Vector3(0, 1.55, 0), mat_accent)
	if style == "school":
		_box(self, Vector3(w + 0.03, 0.16, length - 0.25), Vector3(0, 1.02, 0), mat_dark)
		_box(self, Vector3(w + 0.03, 0.05, length - 0.25), Vector3(0, 1.15, 0), mat_dark)
	elif style == "volvo":
		# Sleek lower coach skirt + chrome line
		_box(self, Vector3(w + 0.04, 0.32, length - 0.2), Vector3(0, 0.78, 0), mat_accent)
		_box(self, Vector3(w + 0.045, 0.035, length - 0.3), Vector3(0, 0.97, 0), mat_chrome)
	elif style == "sleeper":
		# Twin tone sleeper graphics
		_box(self, Vector3(w + 0.03, 0.34, length * 0.55), Vector3(0, 1.2, hl * 0.3), mat_accent)
	elif style == "electric":
		# Green energy stripe + charge port
		_box(self, Vector3(w + 0.035, 0.09, length * 0.8), Vector3(0, 1.18, 0), mat_accent)
		_box(self, Vector3(0.04, 0.22, 0.3), Vector3(w * 0.5 + 0.035, 1.36, hl - 1.1), mat_chrome)
	# Roof edges
	_box(self, Vector3(w - 0.3, 0.12, 0.25), Vector3(0, roof_y + 0.08, -hl + 0.3), mat_roof)
	if style == "volvo":
		_box(self, Vector3(w - 0.2, 0.3, 0.45), Vector3(0, roof_y + 0.12, hl - 0.35), mat_roof, Vector3(-10, 0, 0))
	# AC unit / roof equipment
	if bool(spec.get("ac", false)) and style != "electric":
		_box(self, Vector3(w * 0.64, 0.22, length * 0.3), Vector3(0, roof_y + 0.18, 0.4), mat_roof)
		for sx in [-1.0, 1.0]:
			_box(self, Vector3(0.02, 0.08, length * 0.22), Vector3(sx * w * 0.32, roof_y + 0.18, 0.4), mat_dark)
	if style == "electric":
		_box(self, Vector3(w * 0.72, 0.16, length * 0.46), Vector3(0, roof_y + 0.15, 0.2), mat_dark)
		_box(self, Vector3(w * 0.66, 0.04, length * 0.4), Vector3(0, roof_y + 0.25, 0.2), mat_accent)
	if bool(spec.get("roof_rack", false)):
		for sx in [-1.0, 1.0]:
			_box(self, Vector3(0.06, 0.08, length * 0.62), Vector3(sx * (w * 0.5 - 0.32), roof_y + 0.12, 0.35), mat_dark)
			for rz in [-0.18, 0.0, 0.18]:
				_box(self, Vector3(0.05, 0.16, 0.05), Vector3(sx * (w * 0.5 - 0.32), roof_y + 0.05, hl * float(rz) * 1.7 + 0.35), mat_dark)
		var pkg_colors := [Color("#5B6B4A"), Color("#804A2E"), Color("#3F4E63")]
		var pkg_sizes := [Vector3(1.3, 0.34, 1.5), Vector3(1.0, 0.28, 1.1), Vector3(1.2, 0.3, 1.2)]
		var pkg_pos := [Vector3(-0.3, roof_y + 0.36, -1.2), Vector3(0.35, roof_y + 0.33, 0.5), Vector3(-0.15, roof_y + 0.34, 2.1)]
		for i in range(3):
			var pm := _std(pkg_colors[i], 0.85, 0.0)
			_box(self, pkg_sizes[i], pkg_pos[i], pm)
	# Side windows in a single multimesh (glass)
	var usable_len := length - 2.0
	var win_count := 7
	if length < 9.0: win_count = 5
	elif length < 10.0: win_count = 6
	elif length > 11.8: win_count = 8
	var gap := 0.13
	var pane_len := (usable_len - gap * float(win_count - 1)) / float(win_count)
	var win_h := 0.86
	var win_y := 2.44
	if style == "sleeper":
		win_h = 0.64
		win_y = 2.56
	elif style == "volvo":
		win_h = 1.02
		win_y = 2.46
	elif style == "school":
		win_h = 0.72
		win_y = 2.38
	var transforms: Array = []
	var z0 := -hl + 0.95
	for i in range(win_count):
		var zc := z0 + pane_len * 0.5 + float(i) * (pane_len + gap)
		# Skip the front door cutout on the left side for panes that overlap it.
		var door_z := -hl + 1.28
		if absf(zc - door_z) > pane_len * 0.5 + 0.3:
			transforms.append(_xform(Vector3(-w * 0.5 + 0.012, win_y, zc)))
		transforms.append(_xform(Vector3(w * 0.5 - 0.012, win_y, zc)))
	# Sleeper upper row of small windows
	if style == "sleeper":
		for i in range(win_count):
			var zc2 := z0 + pane_len * 0.5 + float(i) * (pane_len + gap)
			var door_z2 := -hl + 1.28
			if absf(zc2 - door_z2) > pane_len * 0.5 + 0.3:
				transforms.append(_xform(Vector3(-w * 0.5 + 0.012, 3.02, zc2), Vector3(0, 0, 0)))
			transforms.append(_xform(Vector3(w * 0.5 - 0.012, 3.02, zc2)))
	_side_window_mesh = _multimesh_box(self, Vector3(0.035, win_h, pane_len), transforms, mat_glass, "SideWindows")
	# Front windshield + rear window
	_box(self, Vector3(w - 0.32, 1.08, 0.055), Vector3(0, 2.44, -hl + 0.035), mat_glass, Vector3(-4, 0, 0), "Windshield")
	_box(self, Vector3(w - 0.46, 0.78, 0.055), Vector3(0, 2.46, hl - 0.035), mat_glass, Vector3(4, 0, 0), "RearWindow")
	_box(self, Vector3(w - 0.26, 0.07, 0.1), Vector3(0, 1.88, -hl - 0.015), mat_dark)
	_box(self, Vector3(w - 0.3, 0.06, 0.08), Vector3(0, 3.02, -hl - 0.02), mat_dark)
	# Front destination board + route label (LED amber on black)
	_box(self, Vector3(w - 0.62, 0.38, 0.08), Vector3(0, 3.1 if h > 3.2 else 2.98, -hl - 0.03), mat_dark)
	route_label = _label(self, "CITY EXPRESS", Vector3(0, 3.1 if h > 3.2 else 2.98, -hl - 0.085), Vector3(0, 180, 0), 38, 0.0048, Color("#FFB020"))
	# Front grille / vents
	_box(self, Vector3(w * 0.46, 0.2, 0.05), Vector3(0, 1.1, -hl - 0.045), mat_dark)
	for gx in [-0.3, 0.0, 0.3]:
		_box(self, Vector3(w * 0.4, 0.025, 0.03), Vector3(0, 1.1 + gx * 0.16, -hl - 0.075), mat_chrome)
	# Rear engine grille & bumper details
	_box(self, Vector3(w * 0.62, 0.3, 0.05), Vector3(0, 1.04, hl + 0.045), mat_dark)
	for gx2 in [-0.12, 0.0, 0.12]:
		_box(self, Vector3(w * 0.54, 0.025, 0.04), Vector3(0, 1.04 + gx2 * 0.55, hl + 0.07), mat_dark)
	# Mirrors on both sides (front)
	for sx in [-1.0, 1.0]:
		_box(self, Vector3(0.3, 0.055, 0.07), Vector3(sx * (w * 0.5 + 0.13), 2.88, -hl + 0.2), mat_dark)
		_box(self, Vector3(0.14, 0.4, 0.22), Vector3(sx * (w * 0.5 + 0.26), 2.7, -hl + 0.22), mat_dark)
		_box(self, Vector3(0.01, 0.32, 0.16), Vector3(sx * (w * 0.5 + 0.335), 2.7, -hl + 0.22), mat_glass)
	# Side company / branding labels (Label3D faces local +Z -> +90 deg faces +X, -90 deg faces -X)
	for sx2 in [-1.0, 1.0]:
		var l := _label(self, "BHARAT YATRA", Vector3(sx2 * (w * 0.5 + 0.032), 1.56, 0.25), Vector3(0, 90.0 * sx2, 0), 44, 0.0058, UIFactory.to_color(str(custom.get("accent", "#FFFFFF"))), 8, Color(0.02, 0.03, 0.05, 0.9))
		l.double_sided = false
		company_labels.append(l)
	# Wheel arches (dark trims around wheels make the bus look grounded)
	for wz in [-float(spec.get("wb_front", 3.65)), float(spec.get("wb_rear", 3.35))]:
		for sx3 in [-1.0, 1.0]:
			_box(self, Vector3(0.035, 0.52, 1.24), Vector3(sx3 * (w * 0.5 + 0.02), 0.82, wz), mat_dark)
	# License plates both ends
	_box(self, Vector3(0.62, 0.19, 0.035), Vector3(0, 0.76, -hl - 0.165), mat_dark)
	var pl_f := _label(self, "DL 01 AB 4821", Vector3(0, 0.76, -hl - 0.19), Vector3(0, 180, 0), 34, 0.0046, Color("#111111"), 0, Color.BLACK)
	# White plate background for realism
	_box(self, Vector3(0.58, 0.15, 0.015), Vector3(0, 0.76, -hl - 0.178), mat_plate)
	pl_f.position.z = -hl - 0.192
	plate_labels.append(pl_f)
	_box(self, Vector3(0.58, 0.15, 0.015), Vector3(0, 0.76, hl + 0.145), mat_plate)
	var pl_r := _label(self, "DL 01 AB 4821", Vector3(0, 0.76, hl + 0.165), Vector3.ZERO, 34, 0.0046, Color("#111111"))
	plate_labels.append(pl_r)
	# School / sleeper vibe extras
	if style == "school":
		_label(self, "SCHOOL BUS", Vector3(0, 2.9, -hl - 0.085), Vector3(0, 180, 0), 26, 0.0045, Color("#F8FAFC"), 0, Color.BLACK)
	if style == "sleeper":
		# Curtains beside sleeper windows
		var curtain_tf: Array = []
		for i in range(win_count):
			var zc3 := z0 + pane_len * 0.5 + float(i) * (pane_len + gap)
			curtain_tf.append(_xform(Vector3(-w * 0.5 + 0.005, win_y, zc3 - pane_len * 0.36), Vector3(0, 0, 0)))
			curtain_tf.append(_xform(Vector3(w * 0.5 - 0.005, win_y, zc3 - pane_len * 0.36)))
		_multimesh_box(self, Vector3(0.02, win_h * 0.96, pane_len * 0.16), curtain_tf, mat_curtain)
	# A/C vent grilles along roof edge
	if bool(spec.get("ac", false)):
		for i in range(4):
			var vz := -hl + 2.2 + float(i) * 1.7
			_box(self, Vector3(0.025, 0.12, 0.7), Vector3(-w * 0.5 + 0.02, roof_y - 0.14, vz), mat_dark)
			_box(self, Vector3(0.025, 0.12, 0.7), Vector3(w * 0.5 - 0.02, roof_y - 0.14, vz), mat_dark)

# ---------------------------------------------------------------------------
# Interior (driver cockpit, dashboard, seats / berths)
# ---------------------------------------------------------------------------

func _build_interior() -> void:
	interior_group = Node3D.new()
	interior_group.name = "Interior"
	add_child(interior_group)
	var w := width
	var hl := half_len
	var h := height
	var seat_y := 1.74
	var floor_y := 1.6
	_box(interior_group, Vector3(w - 0.26, 0.06, length - 0.38), Vector3(0, floor_y, 0.02), mat_floor)
	_box(interior_group, Vector3(w - 0.3, 0.04, length - 0.5), Vector3(0, h - 0.1, 0.02), mat_interior)
	# Step well at the door
	_box(interior_group, Vector3(0.34, 0.3, 0.95), Vector3(-w * 0.5 + 0.22, 1.4, -hl + 1.28), mat_floor)
	# Ceiling light strips
	_box(interior_group, Vector3(0.1, 0.025, length * 0.55), Vector3(0, h - 0.13, 0.3), mat_light_strip)
	# Dashboard (right-hand drive: driver sits on +X)
	var dash_z := -hl + 0.42
	_box(interior_group, Vector3(w - 0.2, 0.26, 0.55), Vector3(0, 1.96, dash_z), mat_dash)
	_box(interior_group, Vector3(w - 0.24, 0.1, 0.3), Vector3(0, 2.12, dash_z - 0.06), mat_interior)
	var dash_col: Color = UIFactory.to_color(str(GameData.DASHBOARDS.get(str(custom.get("dashboard", "classic")), GameData.DASHBOARDS["classic"])["color"]))
	if mat_dash != null:
		mat_dash.albedo_color = dash_col
	# Instrument binnacle + dual dial cluster + center infotainment/GPS screen
	_box(interior_group, Vector3(0.56, 0.22, 0.16), Vector3(0.64, 2.17, dash_z + 0.25), mat_dark)
	_box(interior_group, Vector3(0.36, 0.12, 0.02), Vector3(0.64, 2.18, dash_z + 0.34), _std(Color("#081B2C"), 0.25, 0.0, Color("#38BDF8"), 0.9))
	for dx in [0.51, 0.77]:
		_cyl(interior_group, 0.05, 0.022, Vector3(dx, 2.18, dash_z + 0.35), _std(Color("#0B2A3F"), 0.2, 0.1, Color("#7DD3FC"), 1.15), Vector3(90, 0, 0), "DialRing")
	# Center GPS / Route Infotainment screen
	_box(interior_group, Vector3(0.32, 0.2, 0.04), Vector3(0.12, 2.12, dash_z + 0.29), mat_dark)
	_box(interior_group, Vector3(0.28, 0.16, 0.015), Vector3(0.12, 2.12, dash_z + 0.315), _std(Color("#0A1F2E"), 0.2, 0.0, Color("#F59E0B"), 0.75))
	# Row of illuminated dashboard switch buttons
	for bi in range(5):
		_box(interior_group, Vector3(0.032, 0.024, 0.018), Vector3(-0.02 + float(bi) * 0.055, 1.98, dash_z + 0.3), _std(Color("#22262E"), 0.4, 0.2, Color("#FBBF24") if bi == 2 else Color("#34D399"), 0.7))
	# Side-mounted driver route phone display (left pillar, Reference Image 2)
	_box(interior_group, Vector3(0.11, 0.18, 0.02), Vector3(1.06, 2.52, dash_z + 0.18), mat_dark, Vector3(-12, -26, 0))
	_box(interior_group, Vector3(0.092, 0.155, 0.008), Vector3(1.052, 2.52, dash_z + 0.192), _std(Color("#0F172A"), 0.15, 0.0, Color("#38BDF8"), 0.85), Vector3(-12, -26, 0))
	# Animated steering wheel and column
	var sw_node := Node3D.new()
	sw_node.name = "SteeringWheelPivot"
	sw_node.position = Vector3(0.64, 2.2, dash_z + 0.62)
	sw_node.rotation_degrees = Vector3(68, 0, 0)
	interior_group.add_child(sw_node)
	steering_wheel_pivot = sw_node
	var torus := TorusMesh.new()
	torus.inner_radius = 0.21
	torus.outer_radius = 0.255
	torus.rings = 24
	torus.ring_segments = 10
	var sw := MeshInstance3D.new()
	sw.mesh = torus
	sw.material_override = mat_dark
	sw_node.add_child(sw)
	for ang in [0.0, 60.0, 120.0]:
		var spoke := _box(sw_node, Vector3(0.45, 0.04, 0.035), Vector3.ZERO, mat_chrome if ang == 0.0 else mat_interior, Vector3(0, 0, ang))
		spoke.name = "Spoke"
	_box(sw_node, Vector3(0.11, 0.06, 0.07), Vector3.ZERO, mat_accent)
	_box(interior_group, Vector3(0.07, 0.07, 0.34), Vector3(0.64, 2.11, dash_z + 0.42), mat_dark, Vector3(28, 0, 0))
	# Dashboard vents / switches
	for vx in [-0.78, -0.3, 0.08, 1.04]:
		_box(interior_group, Vector3(0.16, 0.06, 0.02), Vector3(vx, 2.06, dash_z + 0.285), mat_dark)
	# Driver seat
	_box(interior_group, Vector3(0.46, 0.12, 0.44), Vector3(0.64, seat_y + 0.05, -hl + 1.1), mat_seat)
	_box(interior_group, Vector3(0.46, 0.72, 0.11), Vector3(0.64, seat_y + 0.44, -hl + 0.9), mat_seat)
	# Passenger seats via 2 multimeshes (cushions + backs)
	var aisle_half := 0.28
	var seat_w := 0.4
	var col_x := [-(aisle_half + seat_w * 1.5), -(aisle_half + seat_w * 0.5), aisle_half + seat_w * 0.5, aisle_half + seat_w * 1.5]
	# Clamp columns inside body
	for i in range(col_x.size()):
		col_x[i] = clampf(col_x[i], -w * 0.5 + 0.28, w * 0.5 - 0.28)
	if style == "sleeper":
		var berth_tf: Array = []
		var pillow_tf: Array = []
		var z_positions := [-hl + 2.9, -0.1, hl - 1.6] if length > 11.0 else [-hl + 2.6, 0.6, hl - 2.0]
		for bx in [-0.56, 0.56]:
			for bz in z_positions:
				berth_tf.append(_xform(Vector3(bx, 1.86, bz)))
				pillow_tf.append(_xform(Vector3(bx, 1.96, bz - 0.66)))
				# Upper berth without blocking the aisle view completely
				berth_tf.append(_xform(Vector3(bx, 2.55, bz), Vector3(0, 0, 0)))
				pillow_tf.append(_xform(Vector3(bx, 2.65, bz - 0.66)))
		_seat_nodes.append(_multimesh_box(interior_group, Vector3(0.86, 0.14, 1.9), berth_tf, mat_seat, "Berths"))
		_multimesh_box(interior_group, Vector3(0.5, 0.1, 0.34), pillow_tf, mat_curtain, "Pillows")
	else:
		var cushion_tf: Array = []
		var back_tf: Array = []
		var first_z := -hl + 2.15
		var last_z := hl - 0.55
		var step := 0.82
		var z := first_z
		while z <= last_z:
			for cx in col_x:
				cushion_tf.append(_xform(Vector3(cx, seat_y + 0.02, z)))
				back_tf.append(_xform(Vector3(cx, seat_y + 0.4, z + 0.2), Vector3(-6, 0, 0)))
			# last row slightly forward for legroom
			z += step
		_seat_nodes.append(_multimesh_box(interior_group, Vector3(seat_w, 0.12, 0.42), cushion_tf, mat_seat, "SeatCushions"))
		_seat_nodes.append(_multimesh_box(interior_group, Vector3(seat_w, 0.64, 0.1), back_tf, mat_seat, "SeatBacks"))

# ---------------------------------------------------------------------------
# Door (kerb side = left = -X in Godot)
# ---------------------------------------------------------------------------

func _build_doors() -> void:
	var w := width
	var hl := half_len
	var door_z := -hl + 1.28
	var door_h := 1.78 if style != "sleeper" else 1.7
	var door_y := 1.63
	# Door frame shadow + steps (always outside kerb)
	_box(self, Vector3(0.2, 0.16, 0.94), Vector3(-w * 0.5 - 0.1, 0.92, door_z), mat_dark)
	_box(self, Vector3(0.18, 0.14, 0.9), Vector3(-w * 0.5 - 0.02, 1.24, door_z), mat_dark)
	door_pivot = Node3D.new()
	door_pivot.name = "Door"
	door_pivot.position = Vector3(-w * 0.5 - 0.015, door_y, door_z)
	add_child(door_pivot)
	_door_base_pos = door_pivot.position
	for side in [-1.0, 1.0]:
		var p := _box(door_pivot, Vector3(0.055, door_h, 0.44), Vector3(0, door_h * 0.5, side * 0.22), mat_accent)
		# Glass pane in door + rubber seal
		_box(door_pivot, Vector3(0.062, door_h * 0.52, 0.34), Vector3(0, door_h * 0.69, side * 0.22), mat_glass)
		_box(door_pivot, Vector3(0.068, 0.045, 0.44), Vector3(0, door_h * 0.42, side * 0.22), mat_dark)
		door_panels.append(p)
		p.set_meta("side", side)

func set_door_open(amount: float) -> void:
	door_open_amount = clampf(amount, 0.0, 1.0)
	if door_pivot == null:
		return
	var eased: float = smoothstep(0.0, 1.0, door_open_amount)
	door_pivot.position = _door_base_pos + Vector3(-0.11 * eased, 0, 0)
	for p in door_panels:
		var side: float = float(p.get_meta("side", 1.0))
		p.position.z = side * (0.22 + 0.42 * eased)
		p.position.x = -0.03 * eased
		p.visible = door_open_amount < 0.98

# ---------------------------------------------------------------------------
# Lights, wipers, mirrors, decorations
# ---------------------------------------------------------------------------

func _build_lights_and_details() -> void:
	var w := width
	var hl := half_len
	var light_cfg: Dictionary = GameData.HEADLIGHTS.get(str(custom.get("headlights", "halogen")), GameData.HEADLIGHTS["halogen"])
	var lx := w * 0.33
	for sx in [-1.0, 1.0]:
		_box(self, Vector3(0.38, 0.2, 0.07), Vector3(sx * lx, 1.2, -hl - 0.07), mat_headlight)
		_box(self, Vector3(0.38, 0.2, 0.07), Vector3(sx * lx, 1.2, -hl - 0.07), mat_headlight)
		# Indicator front/rear
		_box(self, Vector3(0.16, 0.11, 0.065), Vector3(sx * (w * 0.5 - 0.09), 1.21, -hl - 0.065), mat_ind_l if sx < 0.0 else mat_ind_r)
		_box(self, Vector3(0.16, 0.11, 0.065), Vector3(sx * (w * 0.5 - 0.09), 1.21, hl + 0.06), mat_ind_l if sx < 0.0 else mat_ind_r)
		# Tail lights + tiny reverse lamps
		_box(self, Vector3(0.2, 0.4, 0.065), Vector3(sx * (w * 0.38), 1.36, hl + 0.065), mat_taillight)
		_box(self, Vector3(0.12, 0.12, 0.07), Vector3(sx * (w * 0.24), 1.2, hl + 0.06), mat_reverse)
		# Spotlights
		if not simplified:
			var spot := SpotLight3D.new()
			spot.position = Vector3(sx * lx, 1.22, -hl - 0.2)
			spot.rotation_degrees = Vector3(-4.0, 0, 0)
			spot.spot_range = float(light_cfg["range"])
			spot.spot_angle = 34.0
			spot.light_energy = float(light_cfg["energy"])
			spot.light_color = UIFactory.to_color(str(light_cfg["color"]))
			spot.shadow_enabled = false
			spot.visible = false
			add_child(spot)
			headlight_spots.append(spot)
	# Wipers (animated by BusController)
	if not simplified:
		for wx in [-0.42, 0.58]:
			var pivot := Node3D.new()
			pivot.position = Vector3(wx, 1.93, -hl - 0.055)
			pivot.rotation_degrees = Vector3(0, 0, -58)
			add_child(pivot)
			_box(pivot, Vector3(0.58, 0.028, 0.028), Vector3(0.25, 0, 0), mat_dark)
			wiper_pivots.append(pivot)
	# Exhaust / fog lamp accents
	_box(self, Vector3(0.1, 0.08, 0.08), Vector3(-w * 0.32, 0.62, hl + 0.12), mat_chrome)
	# Decorations
	decor_garland = Node3D.new()
	decor_garland.name = "Garland"
	add_child(decor_garland)
	var garland_colors := [Color("#FFB703"), Color("#FB8500"), Color("#FFD166"), Color("#E85D04")]
	for i in range(15):
		var t := float(i) / 14.0
		var gx := lerpf(-w * 0.5 + 0.25, w * 0.5 - 0.25, t)
		var gy := 1.82 + sin(t * PI) * -0.3
		var gm := _std(garland_colors[i % garland_colors.size()], 0.7, 0.0)
		_sphere(decor_garland, 0.065, Vector3(gx, gy, -hl - 0.115), gm)
	decor_flags = Node3D.new()
	decor_flags.name = "Tricolour"
	add_child(decor_flags)
	var flag_cols := [Color("#FF9933"), Color("#FFFFFF"), Color("#138808")]
	for sx2 in [-1.0, 1.0]:
		for k in range(3):
			var fm := _std(flag_cols[k], 0.7, 0.0)
			# A tiny flag on a pole near each mirror
			_box(decor_flags, Vector3(0.035, 0.3, 0.2), Vector3(sx2 * (w * 0.5 + 0.36), 3.08 - float(k) * 0.09, -hl + 0.1), fm)
		_box(decor_flags, Vector3(0.02, 0.55, 0.02), Vector3(sx2 * (w * 0.5 + 0.36), 3.02, -hl + 0.02), mat_chrome)
	decor_namaste = _label(self, "नमस्ते", Vector3(0, 2.86, -hl - 0.09), Vector3(0, 180, 0), 40, 0.006, Color("#FFD166"), 4, Color("#3B1A00"))
	decor_namaste.visible = false

func set_headlights(on: bool) -> void:
	if mat_headlight != null:
		mat_headlight.emission_energy_multiplier = 3.2 if on else 0.25
	for s in headlight_spots:
		s.visible = on

func set_brake_lights(on: bool) -> void:
	if mat_taillight != null:
		mat_taillight.emission_energy_multiplier = 3.4 if on else _taillight_base_energy

func set_indicator_blink(left_on: bool, right_on: bool) -> void:
	if mat_ind_l != null:
		mat_ind_l.emission_energy_multiplier = 3.0 if left_on else 0.08
	if mat_ind_r != null:
		mat_ind_r.emission_energy_multiplier = 3.0 if right_on else 0.08

func set_reverse_light(on: bool) -> void:
	if mat_reverse != null:
		mat_reverse.emission_energy_multiplier = 2.4 if on else 0.05

func set_steering_angle(rad: float) -> void:
	if steering_wheel_pivot != null:
		# Rotate around local Z axis (wheel plane) scaled to natural multi-turn steering feel
		steering_wheel_pivot.rotation = Vector3(deg_to_rad(68.0), 0.0, -rad * 3.2)

func animate_wipers(amount: float, delta: float) -> void:
	## amount: wiper speed setting 0..1. Sinusoidal sweep of both wiper arms.
	for p in wiper_pivots:
		var target: float = sin(amount * 10.0) * 0.95 - 0.55
		p.rotation.z = lerp_angle(p.rotation.z, target, clampf(delta * 12.0, 0.0, 1.0))

# ---------------------------------------------------------------------------
# Customisation
# ---------------------------------------------------------------------------

func apply_customization(p_custom: Dictionary) -> void:
	custom = p_custom
	var paint := UIFactory.to_color(str(custom.get("paint", spec.get("default_paint", "#D7261E"))))
	var accent := UIFactory.to_color(str(custom.get("accent", spec.get("default_accent", "#FFFFFF"))))
	mat_paint.albedo_color = paint
	mat_roof.albedo_color = paint.darkened(0.2)
	mat_accent.albedo_color = accent
	_update_interior_materials()
	# Dashboard tint
	if mat_dash != null:
		var dash_cfg: Dictionary = GameData.DASHBOARDS.get(str(custom.get("dashboard", "classic")), GameData.DASHBOARDS["classic"])
		mat_dash.albedo_color = UIFactory.to_color(str(dash_cfg["color"]))
	# Headlight material colour follows selected lamp
	var light_cfg: Dictionary = GameData.HEADLIGHTS.get(str(custom.get("headlights", "halogen")), GameData.HEADLIGHTS["halogen"])
	mat_headlight.albedo_color = UIFactory.to_color(str(light_cfg["color"]))
	mat_headlight.emission = UIFactory.to_color(str(light_cfg["color"]))
	var was_on := mat_headlight.emission_energy_multiplier > 1.0
	for s in headlight_spots:
		s.spot_range = float(light_cfg["range"])
		s.light_energy = float(light_cfg["energy"])
		s.light_color = UIFactory.to_color(str(light_cfg["color"]))
	mat_headlight.emission_energy_multiplier = 3.2 if was_on else 0.25
	# Wheels rim colour
	var wheel_cfg: Dictionary = GameData.WHEELS.get(str(custom.get("wheels", "steel")), GameData.WHEELS["steel"])
	wheel_rim_color = UIFactory.to_color(str(wheel_cfg["color"]))
	# Text fields
	if route_label != null:
		route_label.text = str(custom.get("route_board", "CITY EXPRESS")).to_upper()
	for l in company_labels:
		l.text = str(custom.get("company", "Bharat Yatra"))
		l.modulate = accent if accent.get_luminance() > 0.35 else Color("#F8FAFC")
	for l in plate_labels:
		l.text = str(custom.get("plate", "DL 01 AB 4821"))
	# Decorations
	var deco := str(custom.get("decoration", "none"))
	if decor_garland != null:
		decor_garland.visible = deco == "garland"
	if decor_flags != null:
		decor_flags.visible = deco == "tricolour"
	if decor_namaste != null:
		decor_namaste.visible = deco == "namaste"
	# School bus style should stay yellow even if the user changes paint? No — allow customization.
	# Keep seat/berth multimesh materials synced.
	for n in _seat_nodes:
		if n.name == "Berths":
			n.material_override = mat_seat

func refresh_visuals() -> void:
	if not simplified:
		for n in _seat_nodes:
			if n.name.begins_with("Seat"):
				n.material_override = mat_seat

func get_cockpit_camera_local() -> Vector3:
	return Vector3(0.64, 2.58, -half_len + 1.08)

func get_passenger_camera_local() -> Vector3:
	return Vector3(-0.38, 2.6, 0.3)

func get_roof_height() -> float:
	return height + 0.45

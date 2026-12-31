class_name WorldKit
extends RefCounted
## Primitive-building toolkit shared by the procedural world builders.
## Caches materials so hundreds of props share a small set of PBR materials.

var root: Node3D
var mat_cache: Dictionary = {}

func _init(p_root: Node3D) -> void:
	root = p_root

func mat(color: Color, rough: float = 0.8, metal: float = 0.0, emission: Color = Color.BLACK, energy: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f|%s|%.2f" % [color.to_html(false), rough, metal, emission.to_html(false), energy]
	if mat_cache.has(key):
		return mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	m.metallic_specular = 0.5
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = energy
	mat_cache[key] = m
	return m

func glow(color: Color, energy: float = 1.5) -> StandardMaterial3D:
	## Always a fresh material so night-time emission can be animated independently.
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.4
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m

func xf(pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> Transform3D:
	var b := Basis.from_euler(rot_deg * (PI / 180.0)).scaled_local(scl)
	return Transform3D(b, pos)

func box(parent: Node3D, size: Vector3, pos: Vector3, material: Material, rot_deg: Vector3 = Vector3.ZERO, node_name: String = "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.rotation_degrees = rot_deg
	if node_name != "":
		mi.name = node_name
	parent.add_child(mi)
	return mi

func col_body(parent: Node3D, size: Vector3, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation_degrees = rot_deg
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body)
	return body

func box_col(parent: Node3D, size: Vector3, pos: Vector3, material: Material, rot_deg: Vector3 = Vector3.ZERO, node_name: String = "") -> StaticBody3D:
	var body := col_body(parent, size, pos, rot_deg)
	body.name = node_name if node_name != "" else "Solid"
	var mi := box(body, size, Vector3.ZERO, material)
	mi.name = "Mesh"
	return body

func cyl(parent: Node3D, radius: float, height: float, pos: Vector3, material: Material, rot_deg: Vector3 = Vector3.ZERO, top_radius: float = -1.0, segments: int = 12, node_name: String = "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = radius
	mesh.top_radius = radius if top_radius < 0.0 else top_radius
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 1
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.rotation_degrees = rot_deg
	if node_name != "":
		mi.name = node_name
	parent.add_child(mi)
	return mi

func sphere(parent: Node3D, radius: float, pos: Vector3, material: Material, squash: float = 1.0, segments: int = 10, node_name: String = "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0 * squash
	mesh.radial_segments = segments
	mesh.rings = maxi(3, segments / 2)
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	if node_name != "":
		mi.name = node_name
	parent.add_child(mi)
	return mi

func label3d(parent: Node3D, text: String, pos: Vector3, rot_deg: Vector3, font_size: int, pixel_size: float, color: Color, outline: int = 0, outline_color: Color = Color.BLACK, font_kind: String = "bold") -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UIFactory.font(font_kind)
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

func mm_mesh(parent: Node3D, mesh: Mesh, material: Material, transforms: Array, node_name: String = "", shadows: bool = true) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = material
	if node_name != "":
		mmi.name = node_name
	if not shadows:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return mmi

func mm_box(parent: Node3D, size: Vector3, material: Material, transforms: Array, node_name: String = "", shadows: bool = true) -> MultiMeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mm_mesh(parent, mesh, material, transforms, node_name, shadows)

func group(parent: Node3D, node_name: String, pos: Vector3 = Vector3.ZERO, rot_y_deg: float = 0.0) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	n.position = pos
	n.rotation_degrees = Vector3(0, rot_y_deg, 0)
	parent.add_child(n)
	return n

func clear_children(node: Node) -> void:
	for c in node.get_children():
		c.queue_free()

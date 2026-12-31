class_name TrafficSystem
extends Node3D
## Deterministic AI traffic circulating the NH-48 loop (60% same direction on the
## left lane, 40% oncoming on the opposite lane). Vehicles are lightweight visual
## bodies with proximity collision feedback against the player bus; they never
## leave the loop and never use physics bodies, so the world stays deterministic.

signal vehicle_hit(strength: float, kind: String)

const KINDS := {
	"truck": {"len": 8.8, "width": 2.5, "vmin": 7.5, "vmax": 10.5},
	"bus": {"len": 10.6, "width": 2.5, "vmin": 8.5, "vmax": 12.0},
	"car": {"len": 4.2, "width": 1.8, "vmin": 12.5, "vmax": 18.5},
	"auto": {"len": 2.8, "width": 1.35, "vmin": 7.5, "vmax": 10.5},
	"bike": {"len": 2.1, "width": 0.8, "vmin": 11.0, "vmax": 17.0},
	"tractor": {"len": 6.4, "width": 2.1, "vmin": 5.2, "vmax": 7.6},
	"bicycle": {"len": 1.8, "width": 0.6, "vmin": 3.4, "vmax": 5.0},
}
const TRUCK_COLORS := [Color("#1E88E5"), Color("#E53935"), Color("#43A047"), Color("#FB8C00"), Color("#6D4C41"), Color("#00897B")]
const CAR_COLORS := [Color("#F5F5F5"), Color("#C62828"), Color("#1565C0"), Color("#2E7D32"), Color("#757575"), Color("#F9A825"), Color("#6A1B9A")]
const AUTO_COLORS := [Color("#1B1B1B"), Color("#1B1B1B"), Color("#1B1B1B"), Color("#2E7D32")]
const BUS_COLORS := [Color("#D7261E"), Color("#0D47A1"), Color("#F9A825"), Color("#2E7D32")]

var player_bus: BusController
var vehicles: Array = []
var active := false
var _rng := RandomNumberGenerator.new()
var _loop_len := 0.0
var _mats: Dictionary = {}
var _meshes: Dictionary = {}
var _honk_cd := 3.0
var _hits_enabled := true

func setup(bus: BusController, density: int = -1, seed_val: int = 20260401) -> void:
	player_bus = bus
	_rng.seed = seed_val
	_loop_len = WorldData.loop_length()
	_build_shared()
	var count: int = density if density > 0 else Settings.traffic_count() + 6
	_spawn(count)

func set_hits_enabled(v: bool) -> void:
	_hits_enabled = v

func _mat(c: Color, rough: float = 0.55, metal: float = 0.2) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f" % [c.to_html(false), rough, metal]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	_mats[key] = m
	return m

func _build_shared() -> void:
	_meshes["glass"] = _box_mesh(Vector3(1, 1, 1))

func _box_mesh(size: Vector3) -> BoxMesh:
	var key := "%.2f_%.2f_%.2f" % [size.x, size.y, size.z]
	if _meshes.has(key):
		return _meshes[key]
	var m := BoxMesh.new()
	m.size = size
	_meshes[key] = m
	return m

func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _box_mesh(size)
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi

func _add_mesh(parent: Node3D, mesh_key: String, mesh: Mesh, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi

func _wheel_mesh(radius: float) -> CylinderMesh:
	var key := "wheel_%.2f" % radius
	if _meshes.has(key):
		return _meshes[key]
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.26
	cm.radial_segments = 12
	cm.rings = 1
	_meshes[key] = cm
	return cm

func _spawn(count: int) -> void:
	for v in vehicles:
		if is_instance_valid(v["node"]):
			v["node"].queue_free()
	vehicles.clear()
	var kinds_pool: Array = ["truck", "truck", "bus", "car", "car", "car", "auto", "auto", "bike", "bike", "tractor", "bicycle"]
	var lane_count_same := maxi(1, int(ceil(float(count) * 0.6)))
	var lane_count_opp := maxi(1, count - lane_count_same)
	var same_i := 0
	var opp_i := 0
	for i in range(count):
		var kind: String = kinds_pool[_rng.randi_range(0, kinds_pool.size() - 1)]
		var cfg: Dictionary = KINDS[kind]
		var same_dir: bool = (i % 5) < 3
		var offset: float = (WorldData.LANE_OFFSET if same_dir else -WorldData.LANE_OFFSET) + _rng.randf_range(-0.45, 0.45)
		var slot := same_i if same_dir else opp_i
		var total_in_lane := lane_count_same if same_dir else lane_count_opp
		if same_dir:
			same_i += 1
		else:
			opp_i += 1
		var progress: float = fposmod((float(slot) + 0.35) * (_loop_len / float(total_in_lane)), _loop_len)
		var speed: float = _rng.randf_range(float(cfg["vmin"]), float(cfg["vmax"]))
		var node := Node3D.new()
		node.name = "Traffic_%s_%d" % [kind, i]
		add_child(node)
		_build_vehicle_model(node, kind)
		var v := {
			"node": node, "kind": kind, "offset": offset, "dir": 1.0 if same_dir else -1.0,
			"speed": speed, "target_speed": speed, "cur_speed": speed,
			"progress": progress, "len": float(cfg["len"]), "width": float(cfg["width"]),
			"hit_cd": 0.0, "honk_cd": _rng.randf_range(2.0, 16.0), "honk_player": null, "stopped": 0.0,
		}
		vehicles.append(v)
		_place(v, 0.0)

func _build_vehicle_model(node: Node3D, kind: String) -> void:
	var dark := _mat(Color("#15181D"), 0.85, 0.05)
	var glass := _mat(Color("#1B2A3A"), 0.15, 0.5)
	var chrome := _mat(Color("#C9D1D9"), 0.3, 0.85)
	var head := _mat(Color("#FFF1C1"), 0.3, 0.2)
	var tail := _mat(Color("#C62828"), 0.4, 0.1)
	var white := _mat(Color("#F2F2F0"), 0.6, 0.1)
	match kind:
		"truck":
			var c: Color = TRUCK_COLORS[_rng.randi_range(0, TRUCK_COLORS.size() - 1)]
			var body := _mat(c, 0.55, 0.25)
			var art: Color = Color("#F4A300") if c.r + c.g + c.b < 1.8 else Color("#1F3B73")
			var art_m := _mat(art, 0.55, 0.2)
			_add_box(node, Vector3(2.45, 2.75, 6.2), Vector3(0, 2.3, 1.25), body)
			_add_box(node, Vector3(2.5, 0.28, 5.8), Vector3(0, 3.0, 1.25), art_m)
			_add_box(node, Vector3(2.3, 2.0, 1.9), Vector3(0, 1.85, -2.85), body)
			_add_box(node, Vector3(2.1, 0.75, 0.08), Vector3(0, 2.25, -3.82), glass)
			_add_box(node, Vector3(2.55, 0.32, 8.6), Vector3(0, 0.66, 0), dark)
			_add_box(node, Vector3(2.6, 0.28, 0.28), Vector3(0, 0.66, -4.25), chrome)
			_add_box(node, Vector3(2.0, 0.5, 0.08), Vector3(0, 1.05, -4.38), dark)
			for sx in [-1.0, 1.0]:
				_add_box(node, Vector3(0.38, 0.2, 0.08), Vector3(float(sx) * 0.86, 1.02, -4.4), head)
				_add_box(node, Vector3(0.34, 0.22, 0.08), Vector3(float(sx) * 0.9, 1.15, 4.34), tail)
			for wz in [-3.15, 1.0, 2.35]:
				for sx2 in [-1.05, 1.05]:
					_add_mesh(node, "", _wheel_mesh(0.52), Vector3(float(sx2), 0.52, wz), dark, Vector3(0, 0, 90))
					_add_mesh(node, "", _wheel_mesh(0.28), Vector3(float(sx2) * 1.03, 0.52, wz), chrome, Vector3(0, 0, 90))
			_add_box(node, Vector3(2.0, 0.16, 5.0), Vector3(0, 3.82, 1.25), _mat(Color("#8D6E63"), 0.9))
		"bus":
			var c2: Color = BUS_COLORS[_rng.randi_range(0, BUS_COLORS.size() - 1)]
			var body2 := _mat(c2, 0.45, 0.25)
			var acc := _mat(Color("#F5E6C8") if c2.r + c2.g + c2.b < 1.5 else Color("#F5F5F5"), 0.5, 0.15)
			_add_box(node, Vector3(2.5, 2.55, 10.6), Vector3(0, 2.05, 0), body2)
			_add_box(node, Vector3(2.54, 0.42, 10.64), Vector3(0, 3.05, 0), acc)
			_add_box(node, Vector3(2.56, 0.28, 10.66), Vector3(0, 1.18, 0), acc)
			for sx3 in [-1.0, 1.0]:
				_add_box(node, Vector3(0.06, 0.92, 9.3), Vector3(float(sx3) * 1.26, 2.28, 0.2), glass)
			_add_box(node, Vector3(2.3, 1.35, 0.08), Vector3(0, 2.25, -5.32), glass)
			_add_box(node, Vector3(2.1, 0.9, 0.08), Vector3(0, 2.35, 5.32), glass)
			_add_box(node, Vector3(2.56, 0.28, 0.22), Vector3(0, 0.66, -5.36), dark)
			for sx4 in [-0.92, 0.92]:
				_add_box(node, Vector3(0.4, 0.2, 0.08), Vector3(sx4, 1.2, -5.33), head)
				_add_box(node, Vector3(0.4, 0.22, 0.08), Vector3(sx4, 1.3, 5.33), tail)
			for wz2 in [-3.4, 3.3]:
				for sx5 in [-1.1, 1.1]:
					_add_mesh(node, "", _wheel_mesh(0.52), Vector3(sx5, 0.52, wz2), dark, Vector3(0, 0, 90))
					_add_mesh(node, "", _wheel_mesh(0.3), Vector3(sx5 * 1.02, 0.52, wz2), chrome, Vector3(0, 0, 90))
		"car":
			var c3: Color = CAR_COLORS[_rng.randi_range(0, CAR_COLORS.size() - 1)]
			var body3 := _mat(c3, 0.32, 0.45)
			_add_box(node, Vector3(1.78, 0.72, 4.2), Vector3(0, 0.72, 0), body3)
			_add_box(node, Vector3(1.6, 0.62, 2.15), Vector3(0, 1.33, 0.15), body3)
			_add_box(node, Vector3(1.64, 0.46, 1.85), Vector3(0, 1.35, 0.15), glass)
			_add_box(node, Vector3(1.82, 0.16, 0.2), Vector3(0, 0.46, -2.1), dark)
			_add_box(node, Vector3(1.82, 0.16, 0.2), Vector3(0, 0.46, 2.1), dark)
			for sx6 in [-0.62, 0.62]:
				_add_box(node, Vector3(0.36, 0.16, 0.06), Vector3(sx6, 0.8, -2.11), head)
				_add_box(node, Vector3(0.36, 0.16, 0.06), Vector3(sx6, 0.82, 2.11), tail)
			for wz3 in [-1.32, 1.3]:
				for sx7 in [-0.86, 0.86]:
					_add_mesh(node, "", _wheel_mesh(0.33), Vector3(sx7, 0.33, wz3), dark, Vector3(0, 0, 90))
					_add_mesh(node, "", _wheel_mesh(0.19), Vector3(sx7 * 1.02, 0.33, wz3), chrome, Vector3(0, 0, 90))
		"auto":
			var c4: Color = AUTO_COLORS[_rng.randi_range(0, AUTO_COLORS.size() - 1)]
			var body4 := _mat(c4, 0.5, 0.2)
			var yel := _mat(Color("#F2C230"), 0.55, 0.1)
			_add_box(node, Vector3(1.25, 0.7, 2.5), Vector3(0, 0.72, 0), body4)
			_add_box(node, Vector3(1.25, 0.75, 0.14), Vector3(0, 1.42, 1.1), body4)
			_add_box(node, Vector3(1.25, 0.75, 0.14), Vector3(0, 1.42, -1.1), body4)
			_add_box(node, Vector3(1.3, 0.1, 2.5), Vector3(0, 1.82, 0.05), yel)
			_add_box(node, Vector3(1.2, 0.5, 1.6), Vector3(0, 1.35, 0.05), _mat(Color("#3A4A5A"), 0.2, 0.3))
			_add_box(node, Vector3(0.16, 0.5, 0.1), Vector3(0, 0.55, -1.3), yel)
			for wz4 in [-0.9, 0.9]:
				_add_mesh(node, "", _wheel_mesh(0.26), Vector3(0, 0.26, wz4), dark, Vector3(0, 0, 90))
				_add_mesh(node, "", _wheel_mesh(0.26), Vector3(0, 0.26, wz4), dark, Vector3(0, 0, 90))
			_add_box(node, Vector3(0.22, 0.16, 0.06), Vector3(0, 0.8, -1.27), head)
		"tractor":
			var tr_body := _mat(Color("#1565C0"), 0.55, 0.25)
			var trolley := _mat(Color("#8D6E63"), 0.85, 0.1)
			_add_box(node, Vector3(1.2, 0.9, 2.2), Vector3(0, 1.0, -1.6), tr_body)
			_add_box(node, Vector3(1.0, 0.9, 0.95), Vector3(0, 1.8, -1.0), _mat(Color("#EAB308"), 0.6, 0.1))
			_add_box(node, Vector3(1.9, 0.95, 3.2), Vector3(0, 1.15, 1.5), trolley)
			_add_mesh(node, "", _wheel_mesh(0.68), Vector3(-0.78, 0.68, -0.9), dark, Vector3(0, 0, 90))
			_add_mesh(node, "", _wheel_mesh(0.68), Vector3(0.78, 0.68, -0.9), dark, Vector3(0, 0, 90))
			_add_mesh(node, "", _wheel_mesh(0.40), Vector3(-0.72, 0.40, -2.5), dark, Vector3(0, 0, 90))
			_add_mesh(node, "", _wheel_mesh(0.40), Vector3(0.72, 0.40, -2.5), dark, Vector3(0, 0, 90))
			_add_mesh(node, "", _wheel_mesh(0.46), Vector3(-0.98, 0.46, 1.8), dark, Vector3(0, 0, 90))
			_add_mesh(node, "", _wheel_mesh(0.46), Vector3(0.98, 0.46, 1.8), dark, Vector3(0, 0, 90))
			_add_box(node, Vector3(0.32, 0.16, 0.06), Vector3(-0.42, 1.05, -2.72), head)
			_add_box(node, Vector3(0.32, 0.16, 0.06), Vector3(0.42, 1.05, -2.72), head)
		"bicycle":
			var frame := _mat(Color("#0F766E"), 0.45, 0.5)
			_add_box(node, Vector3(0.09, 0.55, 1.3), Vector3(0, 0.68, 0), frame)
			_add_box(node, Vector3(0.46, 0.06, 0.06), Vector3(0, 1.02, -0.52), dark)
			_add_box(node, Vector3(0.24, 0.55, 0.24), Vector3(0, 1.25, 0.05), _mat(Color("#F59E0B"), 0.8))
			for wz6 in [-0.56, 0.56]:
				_add_mesh(node, "", _wheel_mesh(0.32), Vector3(0, 0.32, wz6), dark, Vector3(0, 0, 90))
		_:
			var c5: Color = CAR_COLORS[_rng.randi_range(0, CAR_COLORS.size() - 1)]
			var body5 := _mat(c5, 0.35, 0.4)
			_add_box(node, Vector3(0.36, 0.42, 1.7), Vector3(0, 0.72, 0), body5)
			_add_box(node, Vector3(0.3, 0.5, 0.4), Vector3(0, 1.05, -0.55), body5)
			_add_box(node, Vector3(0.5, 0.06, 0.06), Vector3(0, 1.12, -0.7), dark)
			_add_box(node, Vector3(0.18, 0.22, 0.06), Vector3(0, 0.85, -0.87), head)
			_add_box(node, Vector3(0.5, 0.36, 0.5), Vector3(0, 0.86, 0.62), _mat(Color("#1B1B1B"), 0.7))
			_add_box(node, Vector3(0.28, 0.16, 0.05), Vector3(0, 0.85, 0.9), tail)
			for wz5 in [-0.68, 0.68]:
				_add_mesh(node, "", _wheel_mesh(0.3), Vector3(0, 0.3, wz5), dark, Vector3(0, 0, 90))
			if _rng.randf() < 0.5:
				_add_box(node, Vector3(0.42, 0.5, 0.5), Vector3(0, 0.62, -0.15), _mat(Color("#D9C9A0"), 0.8))

func _place(v: Dictionary, delta: float) -> void:
	var spd_now := float(v.get("cur_speed", v["speed"]))
	v["progress"] = fposmod(float(v["progress"]) + float(v["dir"]) * spd_now * delta, _loop_len)
	var info: Dictionary = WorldData.point_along_loop(v["progress"], v["offset"])
	var pos: Vector3 = info["pos"]
	var tangent: Vector3 = info["dir"]
	var dir: Vector3 = tangent * float(v["dir"])
	var node: Node3D = v["node"]
	if not is_instance_valid(node):
		return
	node.position = Vector3(pos.x, 0.075, pos.z)
	node.rotation.y = WorldData.heading_yaw(dir)

func _physics_process(delta: float) -> void:
	if not active:
		return
	var dt: float = minf(delta, 0.05)
	# Intelligent spacing: brake smoothly behind slower vehicles in the same lane/direction.
	var player_prog := -1.0
	var player_valid := (player_bus != null and is_instance_valid(player_bus) and not player_bus.is_remote)
	if player_valid:
		player_prog = WorldData.nearest_lane_progress(player_bus.global_position)
	for v in vehicles:
		var node: Node3D = v["node"]
		if not is_instance_valid(node):
			continue
		v["hit_cd"] = maxf(0.0, float(v["hit_cd"]) - dt)
		v["honk_cd"] = maxf(0.0, float(v["honk_cd"]) - dt)
		v["stopped"] = maxf(0.0, float(v.get("stopped", 0.0)) - dt)
		var vdir: float = float(v["dir"])
		var desire: float = float(v.get("target_speed", v["speed"]))
		var vprog: float = float(v["progress"])
		var vlen: float = float(v["len"])
		# Check lead traffic vehicle in same direction & close lateral offset
		for other in vehicles:
			if other == v or float(other["dir"]) != vdir:
				continue
			if absf(float(other["offset"]) - float(v["offset"])) > 1.8:
				continue
			var gap: float = fposmod((float(other["progress"]) - vprog) * vdir, _loop_len)
			var safe_gap: float = (vlen + float(other["len"])) * 0.5 + 8.5
			if gap > 0.1 and gap < safe_gap + 10.0:
				var other_spd := float(other.get("cur_speed", other["speed"]))
				if gap < safe_gap:
					desire = minf(desire, 0.0)
				else:
					desire = minf(desire, other_spd * clampf((gap - safe_gap) / 10.0, 0.25, 1.0))
		# Yield / brake behind player bus if moving in same direction
		if player_valid and vdir > 0.0 and player_prog >= 0.0:
			var pgap: float = fposmod(player_prog - vprog, _loop_len)
			if pgap > 0.5 and pgap < 19.0:
				var lateral_dist := Vector2(node.position.x - player_bus.global_position.x, node.position.z - player_bus.global_position.z).length()
				if lateral_dist < 18.0:
					desire = minf(desire, maxf(0.0, player_bus.speed * 0.85) if pgap > 10.0 else 0.0)
		# Polite yield when player honks nearby
		if player_valid and player_bus.horn_down and node.position.distance_to(player_bus.global_position) < 28.0:
			desire *= 0.65
		var cur_spd := float(v.get("cur_speed", v["speed"]))
		var accel_rate := 5.5 if desire > cur_spd else 9.0
		v["cur_speed"] = move_toward(cur_spd, desire, accel_rate * dt)
		v["speed"] = v["cur_speed"]
		_place(v, dt)
	# Interaction with the player bus
	if player_bus == null or not is_instance_valid(player_bus) or player_bus.is_remote:
		return
	var bp: Vector3 = player_bus.global_position
	var bus_fwd: Vector3 = player_bus.get_forward()
	var bus_vel: Vector3 = bus_fwd * player_bus.speed
	for v2 in vehicles:
		var n2: Node3D = v2["node"]
		if not is_instance_valid(n2):
			continue
		var p: Vector3 = n2.position
		var dx: float = bp.x - p.x
		var dz: float = bp.z - p.z
		var dist: float = sqrt(dx * dx + dz * dz)
		var reach: float = float(v2["len"]) * 0.5 + 6.2
		if dist > reach + 14.0:
			continue
		# Vehicle-local coordinates relative to traffic vehicle
		var vf: Vector3 = -n2.global_transform.basis.z
		var vr: Vector3 = n2.global_transform.basis.x
		var rel: Vector3 = Vector3(dx, 0, dz)
		var lz: float = rel.dot(vf)
		var lx: float = rel.dot(vr)
		var half_w: float = float(v2["width"]) * 0.5 + player_bus.half_width - 0.15
		if absf(lz) < reach and absf(lx) < half_w:
			# Overlap: push the bus gently sideways and count a hit.
			if float(v2["hit_cd"]) <= 0.0 and _hits_enabled:
				v2["hit_cd"] = 2.2
				var vvel: float = float(v2["speed"]) * float(v2["dir"])
				var rel_speed: float = absf(player_bus.speed - vvel)
				var strength: float = clampf(rel_speed * 0.35 + 1.5, 1.5, 12.0)
				vehicle_hit.emit(strength, str(v2["kind"]))
				player_bus.external_impact(strength)
			if float(v2["hit_cd"]) > 1.2:
				# Busy collision window: nudge the bus away laterally.
				var push_dir: float = signf(lx)
				if push_dir == 0.0:
					push_dir = 1.0
				player_bus.global_position += vr * push_dir * 1.6 * dt
		elif dist < 26.0 and float(v2["honk_cd"]) <= 0.0 and player_bus.speed > 3.0:
			if _honk(v2):
				v2["honk_cd"] = _rng.randf_range(6.0, 15.0)

func _honk(v: Dictionary) -> bool:
	var node: Node3D = v["node"]
	if not is_instance_valid(node):
		return false
	var p: AudioStreamPlayer3D = v.get("honk_player")
	if p == null:
		p = AudioStreamPlayer3D.new()
		p.stream = AudioManager.get_stream("horn_dual" if v["kind"] != "bike" else "horn_electric")
		p.max_distance = 48.0
		p.unit_size = 9.0
		p.volume_db = -7.0
		p.pitch_scale = 1.0 + _rng.randf_range(-0.08, 0.12)
		p.bus = "SFX"
		node.add_child(p)
		v["honk_player"] = p
	p.play()
	return true

func _process(delta: float) -> void:
	_honk_cd = maxf(0.0, _honk_cd - delta)

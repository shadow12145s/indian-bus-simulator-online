class_name PassengerSystem
extends Node3D
## Passengers for one bus: deterministic waiting queues at every stop, stylised
## original 3D people, animated boarding (queue -> bus door) and alighting
## (bus door -> shelter), on-board destinations and capacity accounting.

signal announce(text: String)

const MAX_VISIBLE_QUEUE := 8
const SHIRTS := [
	Color("#E4572E"), Color("#2E86AB"), Color("#3BB273"), Color("#F2C230"), Color("#8E44AD"), Color("#E84393"),
	Color("#16A085"), Color("#D35400"), Color("#F5F5F5"), Color("#C0392B"), Color("#2980B9"), Color("#F39C12"),
	Color("#6C5CE7"), Color("#00B894"), Color("#FD79A8"),
]
const BOTTOMS := [Color("#2C3E50"), Color("#7F8C8D"), Color("#F5F5F0"), Color("#34495E"), Color("#D4C7A8"), Color("#1E1E1E")]
const SKINS := [Color("#8D5524"), Color("#A86B3C"), Color("#C68642"), Color("#E0AC69"), Color("#6B4226"), Color("#B97A56")]
const HAIRS := [Color("#141414"), Color("#1F1A17"), Color("#2B2118"), Color("#4A3B33")]
const BASE_QUEUE := {"city_stand": 12, "railway": 9, "dhaba": 6, "village": 8, "forest": 5}

static var _mat_cache: Dictionary = {}

var _bus: BusController
var _anchors: Dictionary = {}
var _queue_nodes: Dictionary = {}   # stop_id -> Array[Node3D]
var _walkers: Array = []
var _walkers_root: Node3D
var _rng := RandomNumberGenerator.new()
var _mesh_torso: CapsuleMesh
var _mesh_head: SphereMesh
var _mesh_hair: SphereMesh
var _mesh_legs: BoxMesh
var _mesh_dupatta: BoxMesh

var route_stops: Array = []
var queues: Dictionary = {}          # stop_id -> waiting count
var destinations: Array = []         # route stop index for each passenger on board
var capacity := 52
var total_boarded := 0
var total_alighted := 0

func setup(bus: BusController, anchors: Dictionary) -> void:
	_bus = bus
	_anchors = anchors
	_walkers_root = Node3D.new()
	_walkers_root.name = "PassengersRoot"
	add_child(_walkers_root)
	_mesh_torso = CapsuleMesh.new()
	_mesh_torso.radius = 0.21
	_mesh_torso.height = 0.86
	_mesh_torso.radial_segments = 8
	_mesh_torso.rings = 3
	_mesh_head = SphereMesh.new()
	_mesh_head.radius = 0.155
	_mesh_head.height = 0.34
	_mesh_head.radial_segments = 8
	_mesh_head.rings = 4
	_mesh_hair = SphereMesh.new()
	_mesh_hair.radius = 0.165
	_mesh_hair.height = 0.2
	_mesh_hair.radial_segments = 8
	_mesh_hair.rings = 3
	_mesh_legs = BoxMesh.new()
	_mesh_legs.size = Vector3(0.3, 0.62, 0.2)
	_mesh_dupatta = BoxMesh.new()
	_mesh_dupatta.size = Vector3(0.5, 0.42, 0.3)

func _pick(arr: Array) -> Variant:
	## RandomNumberGenerator has no choice(); pick a random element ourselves.
	return arr[_rng.randi_range(0, arr.size() - 1)]

func _mat(color: Color) -> StandardMaterial3D:
	var key := color.to_html(false)
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.86
	m.metallic = 0.0
	_mat_cache[key] = m
	return m

func _make_person(parent: Node3D, pos: Vector3, yaw: float) -> Node3D:
	var p := Node3D.new()
	p.position = pos
	p.rotation.y = yaw
	parent.add_child(p)
	var female: bool = _rng.randf() < 0.42
	var kid: bool = _rng.randf() < 0.08
	var shirt_col: Color = _pick(SHIRTS) as Color
	var bottom_col: Color = _pick(BOTTOMS) as Color
	var skin_col: Color = _pick(SKINS) as Color
	var legs := MeshInstance3D.new()
	legs.mesh = _mesh_legs
	legs.material_override = _mat(bottom_col if not female else (_pick(SHIRTS) as Color).darkened(0.25))
	legs.position = Vector3(0, 0.31, 0)
	p.add_child(legs)
	var torso := MeshInstance3D.new()
	torso.mesh = _mesh_torso
	torso.material_override = _mat(shirt_col)
	torso.position = Vector3(0, 1.04, 0)
	p.add_child(torso)
	if female:
		var dup := MeshInstance3D.new()
		dup.mesh = _mesh_dupatta
		dup.material_override = _mat(_pick(SHIRTS) as Color)
		dup.position = Vector3(0, 0.62, 0.02)
		p.add_child(dup)
	var head := MeshInstance3D.new()
	head.mesh = _mesh_head
	head.material_override = _mat(skin_col)
	head.position = Vector3(0, 1.6, 0)
	p.add_child(head)
	var hair := MeshInstance3D.new()
	hair.mesh = _mesh_hair
	hair.material_override = _mat(_pick(HAIRS) as Color)
	hair.position = Vector3(0, 1.71, -0.015)
	p.add_child(hair)
	var arms := MeshInstance3D.new()
	var am := BoxMesh.new()
	am.size = Vector3(0.54, 0.2, 0.18)
	arms.mesh = am
	arms.material_override = _mat(shirt_col)
	arms.position = Vector3(0, 1.3, 0)
	p.add_child(arms)
	var s := (_rng.randf_range(0.86, 1.05)) * (0.72 if kid else 1.0)
	p.scale = Vector3(s, s, s)
	return p

func _queue_pos(stop_id: String, index: int) -> Vector3:
	var st: Dictionary = WorldData.STOPS.get(stop_id, {})
	if st.is_empty():
		return Vector3.ZERO
	var lane: Vector3 = st["lane"]
	var anchor: Vector3 = _anchors.get(stop_id, lane + Vector3(0, 0, 4.0))
	var lateral: Vector3 = anchor - lane
	lateral.y = 0.0
	lateral = lateral.normalized() if lateral.length() > 0.01 else Vector3(0, 0, 1)
	var dirv: Vector3 = st["dir"]
	dirv.y = 0.0
	dirv = dirv.normalized() if dirv.length() > 0.01 else Vector3(0, 0, -1)
	var row: int = index / 4
	var col: int = index % 4
	return lane + lateral * (4.9 + float(row) * 1.05) + dirv * (float(col) - 1.5) * 0.85

func _door_world(inside: bool = false) -> Vector3:
	if _bus == null or not is_instance_valid(_bus):
		return Vector3.ZERO
	var x: float = -(_bus.half_width - 0.25) if inside else -(_bus.half_width + 0.55)
	return _bus.global_transform * Vector3(x, 0.02, -_bus.body_length * 0.5 + 2.4)

func reset_for_route(stops: Array, seed_val: int, bus_capacity: int) -> void:
	clear_all()
	route_stops = stops.duplicate()
	capacity = maxi(1, bus_capacity)
	_rng.seed = seed_val
	destinations.clear()
	queues.clear()
	total_boarded = 0
	total_alighted = 0
	# Deterministic counts first (so visual RNG never changes gameplay numbers).
	for i in range(route_stops.size()):
		var sid: String = route_stops[i]
		var n: int = 0
		if i < route_stops.size() - 1:
			n = int(BASE_QUEUE.get(sid, 6)) + _rng.randi_range(-1, 2)
			n = maxi(1, n)
		queues[sid] = n
	for i2 in range(route_stops.size()):
		_sync_visible(route_stops[i2])

func _sync_visible(stop_id: String) -> void:
	var nodes: Array = _queue_nodes.get(stop_id, [])
	var target: int = mini(int(queues.get(stop_id, 0)), MAX_VISIBLE_QUEUE)
	var st: Dictionary = WorldData.STOPS.get(stop_id, {})
	var yaw: float = WorldData.stop_yaw(stop_id) + PI if not st.is_empty() else 0.0
	while nodes.size() < target:
		var idx: int = nodes.size()
		var person := _make_person(_walkers_root, _queue_pos(stop_id, idx), yaw + _rng.randf_range(-0.35, 0.35))
		nodes.append(person)
	_queue_nodes[stop_id] = nodes

func clear_all() -> void:
	for sid in _queue_nodes:
		for n in _queue_nodes[sid]:
			if is_instance_valid(n):
				n.queue_free()
	_queue_nodes.clear()
	for w in _walkers:
		if is_instance_valid(w["node"]):
			w["node"].queue_free()
	_walkers.clear()

func space_left() -> int:
	return maxi(0, capacity - destinations.size())

func on_board() -> int:
	return destinations.size()

func waiting_at(stop_id: String) -> int:
	return int(queues.get(stop_id, 0))

func remaining_pickups(stop_id: String) -> int:
	## Passengers at a stop who still want to travel (0 at the final stop).
	return int(queues.get(stop_id, 0)) if int(queues.get(stop_id, 0)) > 0 else 0

func pick_destination(stop_index: int) -> int:
	var last: int = route_stops.size() - 1
	if stop_index + 1 >= last:
		return last
	var r: float = _rng.randf()
	if r < 0.58:
		return stop_index + 1
	if r < 0.82:
		return stop_index + 2
	return _rng.randi_range(stop_index + 1, last)

func board_from(stop_id: String, stop_index: int, max_count: int) -> int:
	## Moves passengers from the stop queue into the bus. Returns how many boarded.
	if stop_index >= route_stops.size() - 1 or stop_index < 0:
		return 0
	var avail: int = int(queues.get(stop_id, 0))
	var n: int = mini(max_count, mini(avail, space_left()))
	if n <= 0:
		return 0
	var nodes: Array = _queue_nodes.get(stop_id, [])
	var door_out: Vector3 = _door_world(false)
	var door_in: Vector3 = _door_world(true)
	for k in range(n):
		queues[stop_id] = int(queues.get(stop_id, 0)) - 1
		destinations.append(pick_destination(stop_index))
		total_boarded += 1
		var person: Node3D
		if not nodes.is_empty():
			person = nodes.pop_front()
		else:
			person = _make_person(_walkers_root, _queue_pos(stop_id, 0), 0.0)
			person.position = _queue_pos(stop_id, 0)
		_queue_nodes[stop_id] = nodes
		var from: Vector3 = person.position
		var mid: Vector3 = Vector3(door_out.x, 0.02, door_out.z)
		# Two-leg walk: queue -> door outside -> step inside and vanish.
		_start_walk(person, from, mid, clampf(from.distance_to(mid) / 3.0, 0.7, 2.4), "board", door_in)
	_sync_visible(stop_id)
	announce.emit("%d passenger%s boarded." % [n, "" if n == 1 else "s"])
	return n

func alight_at(stop_index: int) -> int:
	## Removes everyone destined for stop_index and animates them out of the bus.
	var count_alight := 0
	var keep: Array = []
	for d in destinations:
		if int(d) == stop_index:
			count_alight += 1
		else:
			keep.append(d)
	if count_alight <= 0:
		return 0
	destinations = keep
	total_alighted += count_alight
	var sid: String = str(route_stops[stop_index]) if stop_index >= 0 and stop_index < route_stops.size() else ""
	var door_out: Vector3 = _door_world(false)
	var target_center: Vector3 = _queue_pos(sid, 2) if sid != "" else door_out + Vector3(0, 0, 4.0)
	var shown: int = mini(count_alight, 10)
	for k in range(shown):
		var start: Vector3 = Vector3(door_out.x, 0.02, door_out.z)
		var person := _make_person(_walkers_root, start, 0.0)
		person.scale = Vector3.ONE * 0.25
		var dest: Vector3 = target_center + Vector3(_rng.randf_range(-2.2, 2.2), 0.0, _rng.randf_range(-1.4, 1.4))
		_start_walk(person, start, dest, clampf(start.distance_to(dest) / 2.6, 0.9, 2.6), "alight", Vector3.ZERO)
	announce.emit("%d passenger%s alighted." % [count_alight, "" if count_alight == 1 else "s"])
	return count_alight

func alight_remaining() -> int:
	## Clears the whole bus (route end / reset).
	var n: int = destinations.size()
	destinations.clear()
	total_alighted += n
	return n

func _start_walk(node: Node3D, from: Vector3, to: Vector3, duration: float, mode: String, inside_target: Vector3) -> void:
	var dirv: Vector3 = to - from
	dirv.y = 0.0
	if dirv.length() > 0.05:
		node.rotation.y = WorldData.heading_yaw(dirv.normalized())
	_walkers.append({
		"node": node, "from": from, "to": to, "inside": inside_target, "t": 0.0, "dur": maxf(duration, 0.2),
		"mode": mode, "leg": 0, "phase": _rng.randf() * TAU, "linger": 0.0,
	})

func _process(delta: float) -> void:
	if _walkers.is_empty():
		return
	var i := _walkers.size() - 1
	while i >= 0:
		var w: Dictionary = _walkers[i]
		var node: Node3D = w["node"]
		if not is_instance_valid(node):
			_walkers.remove_at(i)
			i -= 1
			continue
		var mode: String = w["mode"]
		if mode == "linger":
			w["linger"] = float(w["linger"]) - delta
			if float(w["linger"]) <= 0.0:
				w["mode"] = "fade"
			i -= 1
			continue
		if mode == "fade":
			var s: float = maxf(0.0, node.scale.x - delta * 1.6)
			node.scale = Vector3(s, maxf(0.01, s), s)
			if s <= 0.02:
				node.queue_free()
				_walkers.remove_at(i)
			i -= 1
			continue
		w["t"] = float(w["t"]) + delta / float(w["dur"])
		var t: float = float(w["t"])
		var step_len: float = maxf(0.05, (w["to"] as Vector3).distance_to(w["from"]))
		if mode == "board" and t >= 1.0 and int(w["leg"]) == 0 and (w["inside"] as Vector3).length() > 0.01:
			# Continue from the door outside to just inside the bus.
			w["from"] = w["to"]
			w["to"] = w["inside"]
			w["inside"] = Vector3.ZERO
			w["leg"] = 1
			w["t"] = 0.0
			w["dur"] = 0.32
			i -= 1
			continue
		if t >= 1.0:
			if mode == "board":
				node.queue_free()
				_walkers.remove_at(i)
			elif mode == "alight":
				node.position = w["to"]
				node.scale = Vector3.ONE * 0.95
				w["mode"] = "linger"
				w["linger"] = _rng.randf_range(1.6, 3.2)
			i -= 1
			continue
		var k: float = t * t * (3.0 - 2.0 * t)
		var pos: Vector3 = (w["from"] as Vector3).lerp(w["to"], k)
		pos.y = 0.02 + absf(sin(t * float(w["dur"]) * 7.5 + float(w["phase"]))) * 0.045
		node.position = pos
		if mode == "alight":
			var sc: float = lerpf(0.25, 0.95, clampf(t * 3.0, 0.0, 1.0))
			node.scale = Vector3(sc, sc, sc)
		elif int(w["leg"]) == 1:
			var sc2: float = lerpf(1.0, 0.35, clampf(t, 0.0, 1.0))
			node.scale = Vector3(sc2, sc2, sc2)
		i -= 1

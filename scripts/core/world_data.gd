class_name WorldData
extends RefCounted
## Pure geometry + route helpers for the open-world map. Safe to use in headless tests.

const LANE_OFFSET := 3.4
const SAMPLE_SPACING := 4.0
const WORLD_BOUNDS := Rect2(-330.0, -235.0, 590.0, 520.0)

## Clockwise national highway loop (x, z). Travel direction: west side north → top east → east south → bottom west.
const LOOP_POINTS := [
	Vector2(-150.0, 95.0), Vector2(-150.0, -75.0), Vector2(-100.0, -150.0),
	Vector2(100.0, -150.0), Vector2(150.0, -95.0), Vector2(150.0, 75.0),
	Vector2(105.0, 130.0), Vector2(55.0, 130.0), Vector2(0.0, 145.0),
	Vector2(-65.0, 145.0), Vector2(-120.0, 125.0), Vector2(-150.0, 95.0),
]

const CITY_Z := [-90.0, -30.0, 30.0, 90.0]
const CITY_X := [-295.0, -235.0, -185.0]

const STOPS := {
	"city_stand": {
		"name": "City Bus Stand", "hindi": "सिटी बस स्टैंड", "code": "CBS",
		"lane": Vector3(-153.4, 0.0, 52.5), "dir": Vector3(0.0, 0.0, -1.0),
		"shelter_offset": Vector3(-8.2, 0.0, 0.0), "flavor": "The morning rush begins here.",
	},
	"railway": {
		"name": "Railway Station", "hindi": "रेलवे स्टेशन", "code": "RYS",
		"lane": Vector3(-52.0, 0.0, -153.4), "dir": Vector3(1.0, 0.0, 0.0),
		"shelter_offset": Vector3(0.0, 0.0, -8.2), "flavor": "Passengers step off the train and straight onto your bus.",
	},
	"dhaba": {
		"name": "Highway Dhaba", "hindi": "हाईवे ढाबा", "code": "DHB",
		"lane": Vector3(153.4, 0.0, -50.0), "dir": Vector3(0.0, 0.0, 1.0),
		"shelter_offset": Vector3(8.2, 0.0, 0.0), "flavor": "Chai, parathas and truckers heading home.",
	},
	"village": {
		"name": "Village Chaupal", "hindi": "गाँव का चौपाल", "code": "VIL",
		"lane": Vector3(70.0, 0.0, 133.4), "dir": Vector3(-1.0, 0.0, 0.0),
		"shelter_offset": Vector3(0.0, 0.0, 8.2), "flavor": "The heart of rural Bharat.",
	},
	"forest": {
		"name": "Forest Range", "hindi": "वन विभाग चौकी", "code": "FOR",
		"lane": Vector3(-79.9, 0.0, 143.2), "dir": Vector3(-0.94, 0.0, -0.34),
		"shelter_offset": Vector3(-2.4, 0.0, 6.8), "flavor": "Sal trees, fresh air and a quiet forest post.",
	},
	"ghat": {
		"name": "River Ghat", "hindi": "नदी घाट स्टैंड", "code": "RGH",
		"lane": Vector3(153.4, 0.0, 52.0), "dir": Vector3(0.0, 0.0, 1.0),
		"shelter_offset": Vector3(8.2, 0.0, 0.0), "flavor": "Lantern-lit steps overlooking the flowing river.",
	},
	"plaza": {
		"name": "Transport Plaza", "hindi": "ट्रांसपोर्ट नगर", "code": "TPZ",
		"lane": Vector3(26.0, 0.0, -153.4), "dir": Vector3(1.0, 0.0, 0.0),
		"shelter_offset": Vector3(0.0, 0.0, -8.2), "flavor": "Weighbridge, diesel pumps and interstate coaches.",
	},
	"hilltop": {
		"name": "Hilltop Bypass", "hindi": "पहाड़ी मोड़", "code": "HTP",
		"lane": Vector3(-134.0, 0.0, -108.0), "dir": Vector3(0.55, 0.0, -0.83),
		"shelter_offset": Vector3(-7.0, 0.0, -3.5), "flavor": "Sweeping mountain views at sunset.",
	},
}

const FUEL_STATIONS := [
	{"name": "IndianOil Highway Fuels", "pos": Vector3(8.0, 0.0, -171.0), "radius": 13.0, "near": "toll"},
	{"name": "BharatPetro Village Stop", "pos": Vector3(118.0, 0.0, 150.0), "radius": 12.0, "near": "village"},
]

const TOLL_POS := Vector3(70.0, 0.0, -150.0)
const RAILWAY_STATION_POS := Vector3(-52.0, 0.0, -206.0)
const FLYOVER_X := 150.5
const FLYOVER_Z_START := -32.0
const FLYOVER_Z_RAMP_END := -4.0
const FLYOVER_Z_DECK_END := 34.0
const FLYOVER_Z_END := 62.0
const FLYOVER_HEIGHT := 5.0
const FLYOVER_WIDTH := 15.0
const RIVER_Z := 180.0
const RIVER_WIDTH := 22.0

static var _cache_samples := {}
static var _cache_progress := {}
static var _cache_offset := {}

# ---------------------------------------------------------------------------
# Basic geometry helpers
# ---------------------------------------------------------------------------

static func loop_points_v3() -> Array:
	var arr: Array = []
	for p in LOOP_POINTS:
		arr.append(Vector3(p.x, 0.0, p.y))
	return arr

static func loop_length() -> float:
	var total := 0.0
	for i in range(LOOP_POINTS.size() - 1):
		total += Vector2(LOOP_POINTS[i]).distance_to(Vector2(LOOP_POINTS[i + 1]))
	return total

static func polyline_length(points: Array) -> float:
	var total := 0.0
	for i in range(points.size() - 1):
		total += Vector2(points[i].x, points[i].z).distance_to(Vector2(points[i + 1].x, points[i + 1].z))
	return total

static func offset_polyline(points: Array, offset: float, closed: bool) -> Array:
	## Offsets a 3D XZ polyline to the LEFT of travel direction by `offset` metres (negative = right).
	var n := points.size()
	if n < 2 or is_zero_approx(offset):
		return points.duplicate()
	var out: Array = []
	var normals: Array = []
	var seg_count := n if closed else n - 1
	for i in range(seg_count):
		var a: Vector3 = points[i]
		var b: Vector3 = points[(i + 1) % n]
		var d := Vector3(b.x - a.x, 0.0, b.z - a.z)
		if d.length() < 0.0001:
			normals.append(Vector3.ZERO)
		else:
			d = d.normalized()
			normals.append(Vector3(d.z, 0.0, -d.x))
	for i in range(n):
		var n_prev: Vector3
		var n_next: Vector3
		if closed:
			n_prev = normals[(i - 1 + seg_count) % seg_count]
			n_next = normals[i % seg_count]
		else:
			if i == 0:
				n_prev = normals[0]
				n_next = normals[0]
			elif i == n - 1:
				n_prev = normals[seg_count - 1]
				n_next = normals[seg_count - 1]
			else:
				n_prev = normals[i - 1]
				n_next = normals[i]
		var miter := n_prev + n_next
		if miter.length() < 0.0001:
			miter = n_next
		else:
			miter = miter.normalized()
		var denom: float = maxf(0.35, miter.dot(n_next))
		var p: Vector3 = points[i] + miter * (offset / denom)
		out.append(p)
	return out

static func heading_yaw(dir: Vector3) -> float:
	## Yaw so that a Godot node's forward (-Z) points along `dir`.
	return atan2(-dir.x, -dir.z)

static func sample_closed(points: Array, dist: float) -> Dictionary:
	## Position + tangent at a distance along a closed polyline.
	var total := 0.0
	var count := points.size()
	for i in range(count):
		var a: Vector3 = points[i]
		var b: Vector3 = points[(i + 1) % count]
		var seg_len := a.distance_to(b)
		if seg_len < 0.0001:
			continue
		if dist <= total + seg_len or i == count - 1:
			var t: float = clampf((dist - total) / seg_len, 0.0, 1.0)
			return {"pos": a.lerp(b, t), "dir": (b - a).normalized(), "seg": i, "t": t}
		total += seg_len
	return {"pos": points[0], "dir": Vector3(0, 0, -1), "seg": 0, "t": 0.0}

static func loop_lane_samples(offset: float = LANE_OFFSET) -> PackedVector3Array:
	## Evenly spaced lane-centre samples in travel direction, with left-side driving offset.
	var key := snappedf(offset, 0.01)
	if _cache_samples.has(key):
		return _cache_samples[key]
	var lane_pts := offset_polyline(loop_points_v3(), offset, true)
	var samples := PackedVector3Array()
	var total := loop_length()
	var d := 0.0
	while d < total - 0.01:
		samples.append(sample_closed(lane_pts, d)["pos"])
		d += SAMPLE_SPACING
	# Center the cached sample ring so index -> progress is deterministic.
	_cache_samples[key] = samples
	return samples

static func nearest_lane_progress(pos: Vector3, offset: float = LANE_OFFSET) -> float:
	## Returns progress in metres along the left lane of the loop and the nearest lane point.
	var samples := loop_lane_samples(offset)
	var total := loop_length()
	var best := INF
	var best_i := 0
	for i in range(samples.size()):
		var s := samples[i]
		var dx := s.x - pos.x
		var dz := s.z - pos.z
		var d2 := dx * dx + dz * dz
		if d2 < best:
			best = d2
			best_i = i
	return fposmod(best_i * SAMPLE_SPACING, total)

static func nearest_lane_info(pos: Vector3) -> Dictionary:
	var samples := loop_lane_samples(LANE_OFFSET)
	var total := loop_length()
	var best := INF
	var best_i := 0
	for i in range(samples.size()):
		var s := samples[i]
		var dx := s.x - pos.x
		var dz := s.z - pos.z
		var d2 := dx * dx + dz * dz
		if d2 < best:
			best = d2
			best_i = i
	var prog := fposmod(best_i * SAMPLE_SPACING, total)
	var nxt := samples[(best_i + 1) % samples.size()]
	var cur := samples[best_i]
	return {"progress": prog, "distance": sqrt(best), "point": cur, "dir": (nxt - cur).normalized()}

static func stop_progress(stop_id: String) -> float:
	if _cache_progress.has(stop_id):
		return _cache_progress[stop_id]
	var st: Dictionary = STOPS.get(stop_id, {})
	if st.is_empty():
		return 0.0
	var p := nearest_lane_progress(st["lane"])
	_cache_progress[stop_id] = p
	return p

static func stop_yaw(stop_id: String) -> float:
	var st: Dictionary = STOPS.get(stop_id, {})
	if st.is_empty():
		return 0.0
	return heading_yaw(st["dir"])

static func route_distance(route_id: String) -> float:
	## Distance along the loop from first to last stop of a route.
	var route: Dictionary = GameData.get_route(route_id)
	var stops: Array = route["stops"]
	var total := 0.0
	if stops.size() < 2:
		return 0.0
	var prev := stop_progress(stops[0])
	var loop_len := loop_length()
	for i in range(1, stops.size()):
		var cur := stop_progress(stops[i])
		var delta := fposmod(cur - prev, loop_len)
		total += delta
		prev = cur
	return total

static func route_segment_distances(route_id: String) -> Array:
	## Distance from each stop to the next one (last stop has 0.0).
	var route: Dictionary = GameData.get_route(route_id)
	var stops: Array = route["stops"]
	var out: Array = []
	var loop_len := loop_length()
	for i in range(stops.size()):
		if i == stops.size() - 1:
			out.append(0.0)
		else:
			out.append(fposmod(stop_progress(stops[i + 1]) - stop_progress(stops[i]), loop_len))
	return out

static func route_length_km(route_id: String) -> float:
	return route_distance(route_id) / 1000.0

static func directions_to_next(current_progress: float, target_stop: String) -> float:
	return fposmod(stop_progress(target_stop) - current_progress, loop_length())

# ---------------------------------------------------------------------------
# Roads (visual + surface classification)
# ---------------------------------------------------------------------------

static func road_definitions() -> Array:
	var roads: Array = []
	roads.append({"name": "NH-48 Loop", "points": loop_points_v3(), "width": 14.0, "kind": "highway", "closed": true, "lanes": true})
	for z in CITY_Z:
		roads.append({"name": "City Road z%+.0f" % z, "points": [Vector3(-300, 0, z), Vector3(-150, 0, z)], "width": 10.0, "kind": "city", "closed": false, "lanes": true})
	for x in CITY_X:
		roads.append({"name": "City Road x%+.0f" % x, "points": [Vector3(x, 0, -140), Vector3(x, 0, 130)], "width": 10.0, "kind": "city", "closed": false, "lanes": true})
	roads.append({"name": "Station Link", "points": [Vector3(-52, 0, -150), Vector3(-52, 0, -200)], "width": 9.0, "kind": "city", "closed": false, "lanes": true})
	roads.append({"name": "Village Main Road", "points": [Vector3(70, 0, 130), Vector3(70, 0, 230)], "width": 8.0, "kind": "rural", "closed": false, "lanes": false})
	roads.append({"name": "Village West Lane", "points": [Vector3(70, 0, 154), Vector3(18, 0, 154)], "width": 5.2, "kind": "village", "closed": false, "lanes": false})
	roads.append({"name": "Village East Lane", "points": [Vector3(70, 0, 158), Vector3(124, 0, 158)], "width": 5.6, "kind": "village", "closed": false, "lanes": false})
	roads.append({"name": "Forest Trail", "points": [Vector3(-111, 0, 129), Vector3(-118, 0, 174), Vector3(-100, 0, 230)], "width": 6.4, "kind": "forest", "closed": false, "lanes": false})
	roads.append({"name": "West Forest Link", "points": [Vector3(-150, 0, 92), Vector3(-250, 0, 72)], "width": 6.8, "kind": "forest", "closed": false, "lanes": false})
	roads.append({"name": "Flyover Underpass Road", "points": [Vector3(118, 0, 20), Vector3(245, 0, 20)], "width": 9.0, "kind": "city", "closed": false, "lanes": false})
	roads.append({"name": "River Ghat Promenade", "points": [Vector3(150, 0, 75), Vector3(188, 0, 128), Vector3(176, 0, 166), Vector3(96, 0, 166)], "width": 7.4, "kind": "rural", "closed": false, "lanes": true})
	roads.append({"name": "Transport Plaza Loop", "points": [Vector3(-12, 0, -150), Vector3(-12, 0, -188), Vector3(54, 0, -188), Vector3(54, 0, -150)], "width": 8.0, "kind": "city", "closed": false, "lanes": true})
	roads.append({"name": "Hilltop Scenic Spur", "points": [Vector3(-150, 0, -75), Vector3(-198, 0, -122), Vector3(-198, 0, -168), Vector3(-100, 0, -150)], "width": 7.6, "kind": "highway", "closed": false, "lanes": true})
	return roads

static func nearest_road_info(pos: Vector3, max_dist: float = 30.0) -> Dictionary:
	## Brute-force nearest road centreline; called at low frequency for surface grip/audio.
	var best := max_dist
	var best_kind := "offroad"
	var best_width := 0.0
	for road in road_definitions():
		var pts: Array = road["points"]
		var closed: bool = road["closed"]
		var count := pts.size()
		var segs := count if closed else count - 1
		for i in range(segs):
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[(i + 1) % count]
			var abx := b.x - a.x
			var abz := b.z - a.z
			var len2 := abx * abx + abz * abz
			if len2 < 0.0001:
				continue
			var t: float = clampf(((pos.x - a.x) * abx + (pos.z - a.z) * abz) / len2, 0.0, 1.0)
			var px := a.x + abx * t
			var pz := a.z + abz * t
			var d := Vector2(px, pz).distance_to(Vector2(pos.x, pos.z))
			if d < best and d <= float(road["width"]) * 0.5 + 1.4:
				best = d
				best_kind = road["kind"]
				best_width = road["width"]
	return {"on_road": best_kind != "offroad", "kind": best_kind, "distance": best, "width": best_width}

static func point_along_loop(dist: float, offset: float = LANE_OFFSET) -> Dictionary:
	## Position + tangent at any distance on the loop's left lane.
	var lane_pts := offset_polyline(loop_points_v3(), offset, true)
	return sample_closed(lane_pts, fposmod(dist, loop_length()))

static func all_stop_ids() -> Array:
	return STOPS.keys()

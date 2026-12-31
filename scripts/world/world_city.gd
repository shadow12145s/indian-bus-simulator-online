class_name WorldCity
extends RefCounted
## Procedural Indian city west of the highway loop: colourful multi-storey
## buildings with shutters, signboards, balconies, rooftop tanks, lit windows,
## streetlights and pavement trees.

const BUILDING_COLORS := [
	Color("#E8D5B5"), Color("#D9A47C"), Color("#C9D6E3"), Color("#E7B7B0"), Color("#F2E3A0"),
	Color("#B8D8C8"), Color("#F4EFE6"), Color("#D6B8A0"), Color("#E9C46A"), Color("#A8DADC"),
	Color("#F1C6A7"), Color("#CBB7E6"),
]
const SHOP_NAMES := [
	"SHARMA TEA STALL", "GUPTA ELECTRONICS", "APNA BAZAAR", "VERMA MEDICALS",
	"SINGH TEXTILES", "MAA BHAGWATI KIRANA", "ROYAL TAILORS", "JAIN SWEETS & NAMKEEN",
	"BHARAT MOBILE POINT", "ANNAPURNA BHOJNALAYA", "KOHLI HARDWARE", "LAXMI FURNITURE",
	"BALAJI AUTO PARTS", "SHREE RAM BOOK DEPOT", "PUNJAB DAIRY", "NEW STAR CYCLE STORE",
]
const AWNING_COLORS := [Color("#C0392B"), Color("#1F6F8B"), Color("#2E7D32"), Color("#E67E22"), Color("#6C3483"), Color("#B7950B")]
const SHUTTER_COLORS := [Color("#546E7A"), Color("#3E6B8A"), Color("#4E7C6B"), Color("#8A5A44"), Color("#5D6D7E")]

static func build(world: Node3D, kit: WorldKit, iw: IndianWorld) -> void:
	var city := kit.group(world, "City")
	var rng := RandomNumberGenerator.new()
	rng.seed = 20260101
	var cols := [-274.0, -254.0, -212.0, -168.0]
	var bands := [-115.0, -60.0, 0.0, 60.0, 115.0]
	var lit_tf: Array = []
	var dark_tf: Array = []
	var tank_mat := kit.mat(Color("#22262B"), 0.6, 0.2)
	var tank_stand_mat := kit.mat(Color("#5A5F66"), 0.55, 0.5)
	var dark_board := kit.mat(Color("#13213B"), 0.55, 0.1)
	var red_mat := kit.mat(Color("#C62828"), 0.5, 0.1, Color("#C62828"), 0.15)
	var white_mat := kit.mat(Color("#F5F5F0"), 0.7, 0.0)
	var shop_idx := 0
	for bi in range(bands.size()):
		for ci in range(cols.size()):
			var bx: float = cols[ci]
			var bz: float = bands[bi]
			var width: float = rng.randf_range(12.5, 16.5)
			var depth: float = rng.randf_range(12.5, 16.5)
			var height: float = rng.randf_range(9.0, 19.0)
			if ci == 0 and bi == 0:
				# City Hospital
				width = 15.0
				depth = 16.0
				height = 24.0
			elif ci == 1 and bi == 3:
				width = 16.0
				depth = 15.0
				height = 21.0
			elif ci == 2 and bi == 2:
				width = 17.0
				depth = 16.0
				height = 26.0
			elif rng.randf() < 0.28:
				height = rng.randf_range(20.0, 30.0)
			var col: Color = BUILDING_COLORS[rng.randi_range(0, BUILDING_COLORS.size() - 1)]
			var bmat: StandardMaterial3D = kit.pbr_mat("city_plaster" if (ci + bi) % 2 == 0 else "brick_wall", col, 0.86, 0.28, 0.85)
			var trim_mat: StandardMaterial3D = kit.pbr_mat("concrete_weathered", col.darkened(0.28), 0.82, 0.32, 0.7)
			var shop_name: String = SHOP_NAMES[shop_idx % SHOP_NAMES.size()]
			shop_idx += 1
			if ci == 0 and bi == 0:
				col = Color("#F3F4F6")
				bmat = kit.mat(col, 0.82, 0.0)
				trim_mat = kit.mat(Color("#CBD5E1"), 0.8, 0.0)
				shop_name = "CITY HOSPITAL"
			elif ci == 1 and bi == 3:
				col = Color("#F2C94C")
				bmat = kit.mat(col, 0.78, 0.0)
				trim_mat = kit.mat(Color("#B7791F"), 0.8, 0.0)
				shop_name = "MAYA CINEMA"
			elif ci == 2 and bi == 2:
				col = Color("#E8E1D5")
				bmat = kit.mat(col, 0.8, 0.0)
				shop_name = "APNA BAZAAR MALL"
			# Main block (with collision)
			kit.box_col(city, Vector3(width, height, depth), Vector3(bx, height * 0.5, bz), bmat, Vector3.ZERO, "Building_%d_%d" % [bi, ci])
			# Plinth and parapet
			kit.box(city, Vector3(width + 0.5, 0.7, depth + 0.5), Vector3(bx, 0.35, bz), trim_mat)
			kit.box(city, Vector3(width + 0.25, 0.55, 0.35), Vector3(bx, height + 0.27, bz + depth * 0.5 - 0.1), trim_mat)
			kit.box(city, Vector3(width + 0.25, 0.55, 0.35), Vector3(bx, height + 0.27, bz - depth * 0.5 + 0.1), trim_mat)
			kit.box(city, Vector3(0.35, 0.55, depth + 0.25), Vector3(bx + width * 0.5 - 0.1, height + 0.27, bz), trim_mat)
			kit.box(city, Vector3(0.35, 0.55, depth + 0.25), Vector3(bx - width * 0.5 + 0.1, height + 0.27, bz), trim_mat)
			# Floor bands (balcony slabs) every 3rd floor
			var floors := int((height - 5.0) / 3.0)
			for f in range(1, floors + 1):
				if f % 2 == 0:
					kit.box(city, Vector3(width + 0.5, 0.16, 0.7), Vector3(bx, 4.9 + float(f) * 3.0, bz + depth * 0.5 + 0.3), trim_mat)
					kit.box(city, Vector3(0.7, 0.16, depth + 0.5), Vector3(bx + width * 0.5 + 0.3, 4.9 + float(f) * 3.0, bz), trim_mat)
			# Ground-floor shutters on both street-facing sides
			var shutter_mat := kit.mat(SHUTTER_COLORS[rng.randi_range(0, SHUTTER_COLORS.size() - 1)], 0.62, 0.35)
			var awn_col: Color = AWNING_COLORS[rng.randi_range(0, AWNING_COLORS.size() - 1)]
			var awn_mat := kit.mat(awn_col, 0.8, 0.0)
			var shop_w: float = width * 0.78
			var n_shutters: int = 2 if width > 13.0 else 1
			for s in range(n_shutters):
				var sx: float = bx + (float(s) - float(n_shutters - 1) * 0.5) * (shop_w / float(n_shutters))
				kit.box(city, Vector3(shop_w / float(n_shutters) - 0.5, 2.7, 0.12), Vector3(sx, 1.9, bz + depth * 0.5 + 0.04), shutter_mat)
			kit.box(city, Vector3(width * 0.9, 0.12, 1.7), Vector3(bx, 3.42, bz + depth * 0.5 + 0.85), awn_mat, Vector3(14.0, 0.0, 0.0))
			kit.box(city, Vector3(width * 0.86, 0.95, 0.2), Vector3(bx, 4.15, bz + depth * 0.5 + 0.12), dark_board)
			kit.label3d(city, shop_name, Vector3(bx, 4.15, bz + depth * 0.5 + 0.25), Vector3.ZERO, 64, 0.0072, Color("#FFE08A"))
			var shop_d: float = depth * 0.78
			var s2: float = depth * 0.34
			kit.box(city, Vector3(0.12, 2.7, shop_d - 0.5), Vector3(bx + width * 0.5 + 0.04, 1.9, bz), shutter_mat)
			kit.box(city, Vector3(1.7, 0.12, depth * 0.9), Vector3(bx + width * 0.5 + 0.85, 3.42, bz), awn_mat, Vector3(0.0, 0.0, -14.0))
			kit.box(city, Vector3(0.2, 0.95, depth * 0.86), Vector3(bx + width * 0.5 + 0.12, 4.15, bz), dark_board)
			kit.label3d(city, shop_name, Vector3(bx + width * 0.5 + 0.25, 4.15, bz), Vector3(0.0, 90.0, 0.0), 64, 0.0072, Color("#FFE08A"))
			if s2 <= 0.0:
				pass
			# Hospital red cross
			if shop_name == "CITY HOSPITAL":
				kit.box(city, Vector3(2.4, 0.7, 0.15), Vector3(bx, height - 2.0, bz + depth * 0.5 + 0.1), red_mat)
				kit.box(city, Vector3(0.7, 2.4, 0.15), Vector3(bx, height - 2.0, bz + depth * 0.5 + 0.1), red_mat)
				kit.label3d(city, "CITY HOSPITAL\nसिटी अस्पताल", Vector3(bx, 6.4, bz + depth * 0.5 + 0.12), Vector3.ZERO, 72, 0.0095, Color("#B91C1C"))
			elif shop_name == "MAYA CINEMA":
				kit.box(city, Vector3(width * 0.8, 2.2, 0.4), Vector3(bx, height - 2.2, bz + depth * 0.5 + 0.3), kit.mat(Color("#8E1B1B"), 0.5, 0.2, Color("#8E1B1B"), 0.15))
				kit.label3d(city, "MAYA CINEMA\nमाया टॉकीज़ • HOUSEFULL", Vector3(bx, height - 2.2, bz + depth * 0.5 + 0.55), Vector3.ZERO, 80, 0.011, Color("#FFE169"))
				var bulbs := [Color("#FFF3B0"), Color("#FF6B6B"), Color("#7AE582"), Color("#74C0FC")]
				for k in range(10):
					kit.sphere(city, 0.14, Vector3(bx - width * 0.4 + float(k) * (width * 0.8 / 9.0), height - 3.45, bz + depth * 0.5 + 0.5), kit.glow(bulbs[k % bulbs.size()], 1.2), 1.0, 6)
			elif shop_name == "APNA BAZAAR MALL":
				kit.label3d(city, "APNA BAZAAR\nअपना बाज़ार मॉल", Vector3(bx, height - 2.4, bz + depth * 0.5 + 0.15), Vector3.ZERO, 88, 0.0115, Color("#0E4D92"))
			# Windows (upper floors) on all four faces
			var row_y := 6.6
			while row_y < height - 1.2:
				var n_w := maxi(1, int((width - 2.0) / 2.7))
				for wi in range(n_w):
					var wx: float = bx - (float(n_w - 1) * 1.35) + float(wi) * 2.7
					var lit := rng.randf() < 0.36
					var tz := kit.xf(Vector3(wx, row_y, bz + depth * 0.5 + 0.06), Vector3.ZERO, Vector3(1.25, 1.55, 0.1))
					if lit:
						lit_tf.append(tz)
					else:
						dark_tf.append(tz)
					var tz2 := kit.xf(Vector3(wx, row_y, bz - depth * 0.5 - 0.06), Vector3.ZERO, Vector3(1.25, 1.55, 0.1))
					if lit:
						lit_tf.append(tz2)
					else:
						dark_tf.append(tz2)
				var n_d := maxi(1, int((depth - 2.0) / 2.7))
				for wi2 in range(n_d):
					var wz: float = bz - (float(n_d - 1) * 1.35) + float(wi2) * 2.7
					var lit2 := rng.randf() < 0.36
					var tx := kit.xf(Vector3(bx + width * 0.5 + 0.06, row_y, wz), Vector3.ZERO, Vector3(0.1, 1.55, 1.25))
					if lit2:
						lit_tf.append(tx)
					else:
						dark_tf.append(tx)
					var tx2 := kit.xf(Vector3(bx - width * 0.5 - 0.06, row_y, wz), Vector3.ZERO, Vector3(0.1, 1.55, 1.25))
					if lit2:
						lit_tf.append(tx2)
					else:
						dark_tf.append(tx2)
				row_y += 3.0
			# Rooftop water tank + stand
			if rng.randf() < 0.75:
				var tx3: float = bx + rng.randf_range(-width * 0.28, width * 0.28)
				var tz3: float = bz + rng.randf_range(-depth * 0.28, depth * 0.28)
				kit.box(city, Vector3(2.0, 0.9, 2.0), Vector3(tx3, height + 0.45, tz3), tank_stand_mat)
				kit.cyl(city, 1.05, 1.7, Vector3(tx3, height + 1.75, tz3), tank_mat, Vector3.ZERO, 1.05, 12)
			# Rooftop billboard on a few buildings
			if (ci + bi) % 4 == 1:
				var bb_mat: Material = [kit.mat(Color("#B71C1C"), 0.6), kit.mat(Color("#0D47A1"), 0.6), kit.mat(Color("#1B5E20"), 0.6)][(ci + bi) % 3]
				var texts := ["INDIAN BUS SIMULATOR", "SAFAR HO YA DOSTI", "BHARAT YATRA • HAR SAFAR MEIN"]
				var by: float = height + 2.4
				for px in [-width * 0.3, width * 0.3]:
					kit.box(city, Vector3(0.22, 4.2, 0.22), Vector3(bx + px, height + 2.1, bz + depth * 0.25), tank_stand_mat)
				kit.box(city, Vector3(width + 3.0, 2.8, 0.25), Vector3(bx, by + 2.6, bz + depth * 0.25 + 0.1), bb_mat)
				kit.label3d(city, texts[(ci + bi) % 3], Vector3(bx, by + 2.6, bz + depth * 0.25 + 0.3), Vector3.ZERO, 96, 0.013, Color("#FFE9A8"), 10, Color("#1B1B1B"))
	# Window multimeshes
	if not dark_tf.is_empty():
		kit.mm_box(city, Vector3.ONE, kit.mat(Color("#243447"), 0.18, 0.55), dark_tf, "DarkWindows", false)
	if not lit_tf.is_empty():
		var lit_mat := kit.glow(Color("#FFD98A"), 0.55)
		iw.lit_window_mats.append(lit_mat)
		kit.mm_box(city, Vector3.ONE, lit_mat, lit_tf, "LitWindows", false)
	_build_street_furniture(city, kit, iw, rng)

static func _build_street_furniture(city: Node3D, kit: WorldKit, iw: IndianWorld, rng: RandomNumberGenerator) -> void:
	var pole_mat := kit.mat(Color("#3A4046"), 0.5, 0.6)
	var lamp_mat := kit.glow(Color("#FFE2A8"), 0.4)
	iw.lamp_mats.append(lamp_mat)
	# Street lights at each city intersection corner
	for z in WorldData.CITY_Z:
		for x in WorldData.CITY_X:
			for sx in [-1.0, 1.0]:
				var p := Vector3(float(x) + float(sx) * 6.6, 0.0, float(z) + 6.6)
				kit.cyl(city, 0.11, 7.6, p + Vector3(0, 3.8, 0), pole_mat, Vector3.ZERO, 0.08, 8)
				kit.box(city, Vector3(1.8, 0.1, 0.1), p + Vector3(-float(sx) * 0.85, 7.55, 0), pole_mat)
				kit.box(city, Vector3(0.55, 0.14, 0.28), p + Vector3(-float(sx) * 1.7, 7.45, 0), lamp_mat)
	# Pavement trees along the city roads
	var trunk_mat := kit.pbr_mat("tree_bark", Color("#5D4037"), 0.95, 0.45, 0.95)
	var leaf_a := kit.pbr_mat("foliage", Color("#2F7D32"), 0.9, 0.35, 0.7)
	var leaf_b := kit.pbr_mat("foliage", Color("#3E9142"), 0.9, 0.35, 0.7)
	var trunk_tf: Array = []
	var leaf_a_tf: Array = []
	var leaf_b_tf: Array = []
	for z2 in WorldData.CITY_Z:
		var x2 := -288.0
		while x2 < -160.0:
			if not (absf(x2 - (-235.0)) < 8.0 or absf(x2 - (-295.0)) < 8.0 or absf(x2 - (-185.0)) < 8.0):
				for side in [-1.0, 1.0]:
					if rng.randf() < 0.65:
						var pos := Vector3(x2 + rng.randf_range(-1.0, 1.0), 0.0, float(z2) + float(side) * 6.6)
						var s := rng.randf_range(0.85, 1.25)
						trunk_tf.append(kit.xf(pos + Vector3(0, 1.6 * s, 0), Vector3.ZERO, Vector3(s, s, s)))
						var leaf_t := kit.xf(pos + Vector3(0, 3.9 * s, 0), Vector3(0, rng.randf_range(0, 180), 0), Vector3(s, s, s))
						if rng.randf() < 0.5:
							leaf_a_tf.append(leaf_t)
						else:
							leaf_b_tf.append(leaf_t)
			x2 += 9.0
	if not trunk_tf.is_empty():
		var tm := CylinderMesh.new()
		tm.top_radius = 0.14
		tm.bottom_radius = 0.22
		tm.height = 3.2
		tm.radial_segments = 6
		tm.rings = 1
		kit.mm_mesh(city, tm, trunk_mat, trunk_tf, "CityTreeTrunks")
		var lm := SphereMesh.new()
		lm.radius = 2.1
		lm.height = 4.2
		lm.radial_segments = 8
		lm.rings = 4
		kit.mm_mesh(city, lm, leaf_a, leaf_a_tf, "CityTreesA")
		kit.mm_mesh(city, lm, leaf_b, leaf_b_tf, "CityTreesB")

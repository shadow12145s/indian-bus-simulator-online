class_name WorldLandmarks
extends RefCounted
## Landmarks of the open world: flyover, toll plaza, railway station + crossing,
## highway dhaba, fuel stations, the five bus-stop shelters, highway lighting,
## Indian road signs, mountains, parked buses and roadside flavour.

static func build(world: Node3D, kit: WorldKit, iw: IndianWorld) -> void:
	var lm := kit.group(world, "Landmarks")
	_build_flyover(lm, kit)
	_build_toll_plaza(lm, kit)
	_build_railway(lm, kit, iw)
	_build_railway_crossing(lm, kit, iw)
	_build_dhaba(lm, kit)
	_build_fuel_stations(lm, kit)
	_build_stops(lm, kit, iw)
	_build_highway_lights(lm, kit, iw)
	_build_signs(lm, kit)
	_build_mountains(lm, kit)
	_build_parked_buses(lm, kit)
	_build_roadside(lm, kit)

# ---------------------------------------------------------------------------
# Flyover (decorative deck over the underpass road; driving stays on ground)
# ---------------------------------------------------------------------------

static func _build_flyover(root: Node3D, kit: WorldKit) -> void:
	var fo := kit.group(root, "Flyover", Vector3(WorldData.FLYOVER_X, 0, 0))
	var cx := 0.0
	var concrete := kit.mat(Color("#A7A49C"), 0.88, 0.0)
	var concrete_dark := kit.mat(Color("#85837D"), 0.9, 0.0)
	var asphalt := kit.mat(Color("#2C3037"), 0.84, 0.0)
	var rail := kit.mat(Color("#D6DAE0"), 0.55, 0.35)
	var yellow := kit.mat(Color("#E8B93A"), 0.7, 0.0)
	var h: float = WorldData.FLYOVER_HEIGHT
	var z0: float = WorldData.FLYOVER_Z_START
	var z1: float = WorldData.FLYOVER_Z_RAMP_END
	var z2: float = WorldData.FLYOVER_Z_DECK_END
	var z3: float = WorldData.FLYOVER_Z_END
	var w: float = WorldData.FLYOVER_WIDTH
	# Flat deck
	kit.box(fo, Vector3(w, 0.55, z2 - z1), Vector3(cx, h, (z1 + z2) * 0.5), concrete)
	kit.box(fo, Vector3(w - 1.2, 0.08, z2 - z1), Vector3(cx, h + 0.31, (z1 + z2) * 0.5), asphalt)
	# Ramps (rotated slabs) south + north
	for ramp in [[z0, z1, 1.0], [z2, z3, -1.0]]:
		var za: float = ramp[0]
		var zb: float = ramp[1]
		var dir: float = ramp[2]
		var run: float = absf(zb - za)
		var length: float = sqrt(run * run + h * h)
		var ang: float = rad_to_deg(atan2(h, run)) * dir
		var mid_z: float = (za + zb) * 0.5
		kit.box(fo, Vector3(w, 0.5, length), Vector3(cx, h * 0.5 - 0.02, mid_z), concrete, Vector3(ang, 0, 0))
		kit.box(fo, Vector3(w - 1.2, 0.08, length - 0.2), Vector3(cx, h * 0.5 + 0.28, mid_z), asphalt, Vector3(ang, 0, 0))
	# Parapets + railings along both edges of the whole structure
	for sx in [-1.0, 1.0]:
		var px: float = cx + float(sx) * (w * 0.5 - 0.3)
		kit.box(fo, Vector3(0.42, 1.0, z2 - z1), Vector3(px, h + 0.78, (z1 + z2) * 0.5), concrete)
		kit.box(fo, Vector3(0.1, 0.1, z2 - z1), Vector3(px, h + 1.55, (z1 + z2) * 0.5), rail)
		for k in range(int((z2 - z1) / 3.0) + 1):
			var rz: float = z1 + float(k) * 3.0
			kit.box(fo, Vector3(0.1, 0.72, 0.1), Vector3(px, h + 1.24, rz), rail)
		for side in [0, 1]:
			var a: float = z0 if side == 0 else z2
			var b: float = z1 if side == 0 else z3
			var run2: float = absf(b - a)
			var length2: float = sqrt(run2 * run2 + h * h)
			var ang2: float = rad_to_deg(atan2(h, run2)) * (1.0 if side == 0 else -1.0)
			kit.box(fo, Vector3(0.38, 0.95, length2), Vector3(px, h * 0.5 + 0.72, (a + b) * 0.5), concrete, Vector3(ang2, 0, 0))
			kit.box(fo, Vector3(0.09, 0.09, length2), Vector3(px, h * 0.5 + 1.46, (a + b) * 0.5), rail, Vector3(ang2, 0, 0))
	# Piers + cap beams under the deck
	for pz in [-2.0, 12.0, 26.0, 40.0]:
		for sx2 in [-1.0, 1.0]:
			kit.box_col(fo, Vector3(1.1, h - 0.4, 1.1), Vector3(cx + float(sx2) * (w * 0.5 - 1.6), (h - 0.4) * 0.5, pz), concrete_dark, Vector3.ZERO, "FlyoverPier")
		kit.box(fo, Vector3(w - 1.0, 0.5, 1.2), Vector3(cx, h - 0.7, pz), concrete_dark)
	# Yellow-black kerb stripes on the outer faces
	for sx3 in [-1.0, 1.0]:
		for k2 in range(10):
			kit.box(fo, Vector3(0.05, 0.5, 1.1), Vector3(cx + float(sx3) * (w * 0.5 - 0.08), 0.55 + (0.0 if k2 % 2 == 0 else 0.0), z0 + float(k2) * 9.2), yellow if k2 % 2 == 0 else kit.mat(Color("#1B1B1B"), 0.7))
	# Name boards on the girder
	for nz in [-14.0, 50.0]:
		kit.box(fo, Vector3(w * 0.62, 1.0, 0.2), Vector3(cx, h * 0.5 + 2.2, nz - 0.9), kit.mat(Color("#0B5D3B"), 0.6))
		kit.label3d(fo, "NH-48 FLYOVER  •  NH-48 फ्लाईओवर", Vector3(cx, h * 0.5 + 2.2, nz - 1.03), Vector3(0, 180, 0), 64, 0.011, Color("#FFF7D6"))
	# Underpass warning board at the road below (z = 20)
	kit.box(fo, Vector3(0.2, 1.0, 4.2), Vector3(cx - 3.0, 4.2, 20.0), kit.mat(Color("#F2C230"), 0.6))
	kit.label3d(fo, "UNDERPASS  •  ऊँचाई 5 मी", Vector3(cx - 3.12, 4.2, 20.0), Vector3(0, 90, 0), 56, 0.011, Color("#1B1B1B"))
	kit.label3d(fo, "UNDERPASS", Vector3(cx - 2.9, 4.2, 20.0), Vector3(0, -90, 0), 56, 0.011, Color("#1B1B1B"))

# ---------------------------------------------------------------------------
# Toll plaza on the bottom highway
# ---------------------------------------------------------------------------

static func _build_toll_plaza(root: Node3D, kit: WorldKit) -> void:
	var tp := kit.group(root, "TollPlaza", WorldData.TOLL_POS)
	var concrete := kit.mat(Color("#B5B2AA"), 0.9, 0.0)
	var roof_m := kit.mat(Color("#E9EDF2"), 0.6, 0.25)
	var blue := kit.mat(Color("#0D47A1"), 0.6, 0.1)
	var white := kit.mat(Color("#F5F5F0"), 0.7, 0.0)
	var red := kit.mat(Color("#C62828"), 0.6, 0.1)
	var dark := kit.mat(Color("#20252B"), 0.7, 0.2)
	# Traffic islands separating the four lanes (highway runs along X here)
	for iz in [-7.0, 0.0, 7.0]:
		kit.box_col(tp, Vector3(21.0, 0.24, 0.9), Vector3(0, 0.12, iz), concrete, Vector3.ZERO, "TollIsland")
		kit.box(tp, Vector3(21.0, 0.05, 0.5), Vector3(0, 0.27, iz), kit.mat(Color("#E8B93A"), 0.7))
	# Booths on each island
	for iz2 in [-7.0, 0.0, 7.0]:
		kit.box_col(tp, Vector3(3.0, 2.7, 1.5), Vector3(0, 1.6, iz2), white, Vector3.ZERO, "TollBooth")
		kit.box(tp, Vector3(3.1, 0.9, 1.56), Vector3(0, 2.0, iz2), blue)
		kit.box(tp, Vector3(2.2, 0.9, 0.06), Vector3(0, 2.0, iz2 + 0.8), kit.mat(Color("#9CC7F5"), 0.15, 0.5))
		kit.box(tp, Vector3(0.32, 1.5, 0.16), Vector3(-1.85, 1.05, iz2 + 0.2), red)
		kit.box(tp, Vector3(0.32, 1.5, 0.16), Vector3(1.85, 1.05, iz2 + 0.2), red)
	# Entrance-side barriers (visual)
	for bz in [-10.5, -3.5, 3.5, 10.5]:
		kit.box(tp, Vector3(0.18, 0.18, 3.2), Vector3(-5.0, 1.15, bz), kit.mat(Color("#F5F5F5"), 0.6))
		kit.box(tp, Vector3(0.24, 0.24, 0.7), Vector3(-5.0, 1.15, bz - 0.9), red)
		kit.box(tp, Vector3(0.24, 0.24, 0.7), Vector3(-5.0, 1.15, bz + 0.9), red)
		kit.box(tp, Vector3(0.12, 1.2, 0.12), Vector3(-5.0, 0.6, bz), dark)
	# Canopy over all lanes
	kit.box(tp, Vector3(11.0, 0.5, 22.0), Vector3(0, 5.6, 0), roof_m)
	kit.box(tp, Vector3(11.4, 0.26, 22.4), Vector3(0, 5.94, 0), blue)
	for cz in [-10.2, 10.2]:
		for cxx in [-4.6, 4.6]:
			kit.cyl(tp, 0.22, 5.4, Vector3(cxx, 2.7, cz), concrete, Vector3.ZERO, 0.2, 10)
	# Fascia signage on both approach sides
	for fx in [-5.6, 5.6]:
		kit.box(tp, Vector3(0.2, 1.5, 22.0), Vector3(fx, 5.6, 0), blue)
		kit.label3d(tp, "TOLL PLAZA  •  टोल प्लाज़ा  •  NH-48", Vector3(fx + (0.12 if fx > 0 else -0.12), 5.6, 0), Vector3(0, 90 if fx > 0 else -90, 0), 110, 0.014, Color("#FFFFFF"))
		kit.label3d(tp, "FASTag / CASH  •  SPEED LIMIT 20", Vector3(fx + (0.12 if fx > 0 else -0.12), 4.7, 0), Vector3(0, 90 if fx > 0 else -90, 0), 56, 0.011, Color("#FFE08A"))
	# Advance warning + speed limit boards (on island noses)
	kit.box(tp, Vector3(4.6, 1.3, 0.16), Vector3(-15.0, 2.6, -7.0), kit.mat(Color("#FFD21F"), 0.6))
	kit.label3d(tp, "TOLL 200 m\nआगे टोल", Vector3(-15.0, 2.6, -6.9), Vector3.ZERO, 64, 0.011, Color("#1B1B1B"))
	kit.box(tp, Vector3(4.6, 1.3, 0.16), Vector3(15.0, 2.6, 7.0), kit.mat(Color("#FFD21F"), 0.6))
	kit.label3d(tp, "TOLL 200 m\nआगे टोल", Vector3(15.0, 2.6, 6.9), Vector3(0, 180, 0), 64, 0.011, Color("#1B1B1B"))
	for pz2 in [-7.0, 7.0]:
		kit.cyl(tp, 0.08, 3.2, Vector3(-15.0, 1.6, pz2 - 0.2) if pz2 < 0 else Vector3(15.0, 1.6, pz2 + 0.2), concrete, Vector3.ZERO, 0.08, 6)

# ---------------------------------------------------------------------------
# Railway station + tracks
# ---------------------------------------------------------------------------

static func _build_railway(root: Node3D, kit: WorldKit, iw: IndianWorld) -> void:
	var rs := kit.group(root, "RailwayStation", WorldData.RAILWAY_STATION_POS)
	var cream := kit.mat(Color("#F2D69B"), 0.86, 0.0)
	var red := kit.mat(Color("#B23A2E"), 0.82, 0.0)
	var platform := kit.mat(Color("#BDB8AC"), 0.92, 0.0)
	var steel := kit.mat(Color("#6E7681"), 0.4, 0.7)
	var sleeper := kit.mat(Color("#5C4636"), 0.95, 0.0)
	var ballast := kit.mat(Color("#7E7B75"), 0.97, 0.0)
	# Station building: front faces +Z (towards the stop lane at z = -153)
	kit.box_col(rs, Vector3(34.0, 7.0, 11.0), Vector3(0, 3.5, 0), cream, Vector3.ZERO, "StationBuilding")
	kit.box(rs, Vector3(35.2, 0.5, 12.2), Vector3(0, 7.25, 0), red)
	kit.box(rs, Vector3(35.8, 0.28, 12.8), Vector3(0, 7.6, 0), kit.mat(Color("#8E2A20"), 0.8))
	kit.box(rs, Vector3(36.0, 0.9, 13.0), Vector3(0, 0.45, 0), kit.mat(Color("#9E9B93"), 0.9))
	# Central entrance porch with columns
	kit.box(rs, Vector3(11.0, 1.0, 3.4), Vector3(0, 5.2, 7.0), red)
	for px in [-4.8, -1.6, 1.6, 4.8]:
		kit.cyl(rs, 0.26, 5.0, Vector3(px, 2.5, 8.5), cream, Vector3.ZERO, 0.22, 10)
	kit.box(rs, Vector3(3.2, 3.4, 0.16), Vector3(0, 1.9, 5.55), kit.mat(Color("#3A2A1E"), 0.7))
	kit.box(rs, Vector3(4.6, 1.4, 0.18), Vector3(0, 6.2, 5.62), kit.mat(Color("#0F2E57"), 0.55))
	kit.label3d(rs, "RAILWAY STATION  •  रेलवे स्टेशन", Vector3(0, 6.2, 5.74), Vector3.ZERO, 96, 0.0115, Color("#FFE9A8"))
	kit.label3d(rs, "रेलवे स्टेशन", Vector3(0, 6.2, 5.48), Vector3(0, 180, 0), 96, 0.012, Color("#FFE9A8"))
	# Windows
	for wx in [-13.0, -9.0, 9.0, 13.0]:
		for wy in [2.2, 5.0]:
			kit.box(rs, Vector3(2.4, 1.5, 0.12), Vector3(wx, wy, 5.56), kit.mat(Color("#27405E"), 0.2, 0.45))
			kit.box(rs, Vector3(2.7, 0.12, 0.2), Vector3(wx, wy - 0.86, 5.62), red)
	# Clock on the porch
	kit.cyl(rs, 0.62, 0.14, Vector3(0, 4.15, 5.7), kit.mat(Color("#F7F3E8"), 0.5), Vector3(90, 0, 0), 0.62, 16)
	kit.box(rs, Vector3(0.06, 0.42, 0.06), Vector3(0, 4.28, 5.8), kit.mat(Color("#1B1B1B"), 0.5))
	kit.box(rs, Vector3(0.32, 0.06, 0.06), Vector3(0.16, 4.15, 5.8), kit.mat(Color("#1B1B1B"), 0.5))
	# Platforms + tracks behind the station (negative Z)
	var tracks_z: float = -16.0
	kit.box(rs, Vector3(120.0, 0.9, 8.0), Vector3(0, 0.45, -8.0), platform)
	kit.box(rs, Vector3(120.0, 0.06, 0.5), Vector3(0, 0.93, -4.2), kit.mat(Color("#F0D24A"), 0.7))
	kit.box(rs, Vector3(400.0, 0.25, 9.0), Vector3(0, 0.12, tracks_z), ballast)
	for rz in [-2.2, 2.2]:
		kit.box(rs, Vector3(400.0, 0.14, 0.14), Vector3(0, 0.36, tracks_z + rz), steel)
	# Sleepers along the track
	var sl_tf: Array = []
	for i in range(160):
		sl_tf.append(kit.xf(Vector3(-200.0 + float(i) * 2.5, 0.28, tracks_z)))
	kit.mm_box(rs, Vector3(0.28, 0.12, 2.6), sleeper, sl_tf, "Sleepers", false)
	# Second track + platform behind
	kit.box(rs, Vector3(400.0, 0.25, 8.0), Vector3(0, 0.1, tracks_z - 9.0), ballast)
	for rz2 in [-2.0, 2.0]:
		kit.box(rs, Vector3(400.0, 0.14, 0.14), Vector3(0, 0.33, tracks_z - 9.0 + rz2), steel)
	kit.box(rs, Vector3(120.0, 0.9, 5.0), Vector3(0, 0.45, tracks_z - 15.5), platform)
	# Foot-over bridge across the tracks
	var fob := kit.group(rs, "FootOverBridge", Vector3(-18.0, 0, tracks_z - 4.0))
	var green := kit.mat(Color("#2E7D5B"), 0.6, 0.3)
	for sz in [-6.5, 6.5]:
		kit.box_col(fob, Vector3(2.4, 7.4, 2.4), Vector3(0, 3.7, sz), green, Vector3.ZERO, "FobTower")
		for corner in [-1.0, 1.0]:
			kit.box(fob, Vector3(0.18, 3.0, 0.18), Vector3(corner, 8.8, sz + corner * 1.0), green)
	kit.box(fob, Vector3(2.6, 0.4, 15.0), Vector3(0, 7.4, 0), green)
	for rz3 in [-7.0, 7.0]:
		kit.box(fob, Vector3(2.6, 1.05, 0.1), Vector3(0, 8.1, rz3), green)
	for rz4 in [-5.2, -2.6, 0.0, 2.6, 5.2]:
		kit.box(fob, Vector3(0.08, 1.05, 0.08), Vector3(1.24, 8.1, rz4), green)
		kit.box(fob, Vector3(0.08, 1.05, 0.08), Vector3(-1.24, 8.1, rz4), green)
	kit.box(fob, Vector3(0.06, 0.06, 15.0), Vector3(1.24, 8.62, 0), green)
	kit.box(fob, Vector3(0.06, 0.06, 15.0), Vector3(-1.24, 8.62, 0), green)
	# Station name board on the platform
	kit.box(rs, Vector3(9.0, 1.5, 0.2), Vector3(8.0, 3.4, -7.0), kit.mat(Color("#FFD21F"), 0.6))
	kit.label3d(rs, "BHARAT NAGAR  |  भारत नगर\nRAILWAY STATION", Vector3(8.0, 3.4, -6.88), Vector3.ZERO, 64, 0.011, Color("#1B1B1B"))
	for bx in [4.0, 12.0]:
		kit.box(rs, Vector3(0.14, 3.2, 0.14), Vector3(bx, 1.6, -7.15), steel)
	# Water tank, benches, trees, parking
	kit.cyl(rs, 2.2, 3.6, Vector3(24.0, 6.4, -3.0), kit.mat(Color("#D9D4C8"), 0.8), Vector3.ZERO, 2.2, 14)
	kit.box(rs, Vector3(5.0, 0.3, 5.0), Vector3(24.0, 8.3, -3.0), red)
	for tx in [-2.0, 2.0]:
		for tz in [-2.0, 2.0]:
			kit.box(rs, Vector3(0.24, 4.7, 0.24), Vector3(24.0 + tx, 2.35, -3.0 + tz), steel)
	for bench_x in [-11.0, -7.0, 11.0, 15.0]:
		kit.box(rs, Vector3(2.4, 0.1, 0.6), Vector3(bench_x, 0.9, -9.0), kit.mat(Color("#7A5230"), 0.85))
		kit.box(rs, Vector3(2.4, 0.55, 0.1), Vector3(bench_x, 1.2, -9.28), kit.mat(Color("#7A5230"), 0.85))
	kit.box(rs, Vector3(0.12, 0.52, 1.4), Vector3(-20.5, 1.0, -9.0), kit.mat(Color("#7A5230"), 0.85))
	# Autos & taxis parked in front of the station (west of porch)
	var auto_grp := kit.group(rs, "AutoStand", Vector3(-22.0, 0, 4.0))
	for i in range(3):
		var a := kit.group(auto_grp, "Auto", Vector3(float(i) * 2.4, 0, float(i % 2) * 2.6), 12.0 * float(i))
		var body_c: Color = [Color("#1B1B1B"), Color("#1B1B1B"), Color("#1B1B1B")][i]
		kit.box(a, Vector3(1.3, 0.9, 2.5), Vector3(0, 0.75, 0), kit.mat(body_c, 0.5, 0.2))
		kit.box(a, Vector3(1.25, 0.7, 1.2), Vector3(0, 1.45, 0.2), kit.mat(Color("#F2C230"), 0.55, 0.1))
		kit.box(a, Vector3(1.3, 0.1, 1.9), Vector3(0, 1.86, 0.1), kit.mat(body_c, 0.5, 0.2))
		for wz in [-0.85, 0.85]:
			kit.cyl(a, 0.26, 0.16, Vector3(0.62, 0.26, wz), kit.mat(Color("#121418"), 0.9), Vector3(0, 0, 90), 0.26, 10)
			kit.cyl(a, 0.26, 0.16, Vector3(-0.62, 0.26, wz), kit.mat(Color("#121418"), 0.9), Vector3(0, 0, 90), 0.26, 10)
		kit.col_body(a, Vector3(1.4, 1.8, 2.6), Vector3(0, 0.9, 0))
	# Station trees
	var trunk := kit.mat(Color("#5D4037"), 0.95)
	var leaf := kit.mat(Color("#2F7D32"), 0.92)
	var leaf2 := kit.mat(Color("#3E9142"), 0.92)
	for tp in [Vector3(-24.0, 0, -2.0), Vector3(26.0, 0, 3.0), Vector3(-30.0, 0, 2.0), Vector3(32.0, 0, -2.0), Vector3(-14.0, 0, 6.5)]:
		kit.cyl(rs, 0.26, 4.0, tp + Vector3(0, 2.0, 0), trunk, Vector3.ZERO, 0.2, 7)
		kit.sphere(rs, 2.6, tp + Vector3(0, 5.4, 0), leaf if int(absf(tp.x)) % 2 == 0 else leaf2, 0.85, 9)

static func _build_railway_crossing(root: Node3D, kit: WorldKit, _iw: IndianWorld) -> void:
	var rc := kit.group(root, "RailwayCrossing", Vector3(-52.0, 0, -186.0))
	var red := kit.mat(Color("#C62828"), 0.55, 0.15)
	var white := kit.mat(Color("#F5F5F0"), 0.6)
	var dark := kit.mat(Color("#1B1F24"), 0.6, 0.4)
	var yellow := kit.mat(Color("#FFD21F"), 0.6)
	# Crossbuck + red lights on both road approaches (the road runs along Z here)
	for side in [-1.0, 1.0]:
		var px: float = 4.4 * float(side)
		kit.cyl(rc, 0.09, 3.4, Vector3(px, 1.7, 0.0), dark, Vector3.ZERO, 0.08, 8)
		for ang in [45.0, -45.0]:
			kit.box(rc, Vector3(1.5, 0.2, 0.08), Vector3(px, 3.1, 0.0), white, Vector3(0, 0, ang))
		kit.sphere(rc, 0.15, Vector3(px - 0.3 * side, 2.55, 0.0), kit.glow(Color("#FF3B30"), 2.2), 1.0, 8)
		kit.sphere(rc, 0.15, Vector3(px + 0.3 * side, 2.55, 0.0), kit.glow(Color("#FF3B30"), 2.2), 1.0, 8)
		kit.box(rc, Vector3(1.7, 0.45, 0.1), Vector3(px, 3.65, 0.0), yellow)
		kit.label3d(rc, "रेलवे क्रॉसिंग", Vector3(px, 3.65, 0.06), Vector3.ZERO, 40, 0.007, Color("#1B1B1B"))
	# Boom barriers (raised, diagonal) — decoration only so the road stays passable
	for side2 in [-1.0, 1.0]:
		kit.box(rc, Vector3(0.5, 1.1, 0.5), Vector3(5.6 * float(side2), 0.55, 5.5), dark)
		kit.box(rc, Vector3(0.16, 0.16, 5.2), Vector3(5.6 * float(side2), 1.3, 3.0), red, Vector3(-52.0, 0.0, 0.0))
	# Speed breaker strips
	kit.box(rc, Vector3(8.6, 0.09, 0.5), Vector3(0, 0.06, 6.2), yellow)
	kit.box(rc, Vector3(8.6, 0.09, 0.5), Vector3(0, 0.06, -6.2), kit.mat(Color("#E5E5E5"), 0.7))
	kit.box(rc, Vector3(8.6, 0.09, 0.5), Vector3(0, 0.06, 6.9), kit.mat(Color("#E5E5E5"), 0.7))
	kit.box(rc, Vector3(8.6, 0.09, 0.5), Vector3(0, 0.06, -6.9), yellow)

# ---------------------------------------------------------------------------
# Highway Dhaba
# ---------------------------------------------------------------------------

static func _build_dhaba(root: Node3D, kit: WorldKit) -> void:
	var dh := kit.group(root, "HighwayDhaba", Vector3(166.0, 0, -44.0), -90.0)
	# Local frame: +X points... group rotated -90 about Y: local +Z -> world -X? We just build facing local +Z
	# and place it east of the highway with its front turned toward the road (west, world -X).
	var wall := kit.mat(Color("#E9C46A"), 0.88, 0.0)
	var trim := kit.mat(Color("#2E7D5B"), 0.75, 0.0)
	var roof := kit.mat(Color("#8C3B2A"), 0.82, 0.0)
	var wood := kit.mat(Color("#6E4B2E"), 0.88, 0.0)
	var dark := kit.mat(Color("#23282E"), 0.8, 0.2)
	var glass := kit.mat(Color("#9CC7F5"), 0.18, 0.5)
	# Main kitchen block
	kit.box_col(dh, Vector3(11.0, 3.8, 7.0), Vector3(-4.0, 1.9, 0), wall, Vector3.ZERO, "DhabaBuilding")
	kit.box(dh, Vector3(11.6, 0.9, 7.6), Vector3(-4.0, 0.45, 0), kit.mat(Color("#A07850"), 0.9))
	kit.box(dh, Vector3(12.2, 0.24, 8.4), Vector3(-4.0, 4.0, 0.2), roof, Vector3(6.0, 0, 0))
	kit.box(dh, Vector3(9.0, 1.0, 0.18), Vector3(-4.0, 3.35, 3.6), kit.mat(Color("#C62828"), 0.6))
	kit.label3d(dh, "HIGHWAY DHABA  •  हाईवे ढाबा", Vector3(-4.0, 3.35, 3.72), Vector3.ZERO, 72, 0.0105, Color("#FFF3C4"))
	kit.label3d(dh, "हाईवे ढाबा", Vector3(-4.0, 3.35, 3.48), Vector3(0, 180, 0), 72, 0.011, Color("#FFF3C4"))
	# Open dining terrace: tin roof on posts
	kit.box(dh, Vector3(11.0, 0.16, 7.0), Vector3(4.5, 3.25, 5.6), kit.mat(Color("#9AA3AD"), 0.55, 0.5), Vector3(9.0, 0, 0))
	for px in [0.0, 4.5, 9.0]:
		for pz in [2.5, 8.8]:
			kit.cyl(dh, 0.1, 3.1, Vector3(px, 1.55, pz), wood, Vector3.ZERO, 0.09, 8)
	# Charpai dining cots
	for i in range(4):
		var cx: float = 1.4 + float(i % 2) * 4.0
		var cz: float = 4.0 + float(i / 2) * 3.4
		kit.box(dh, Vector3(1.25, 0.1, 2.2), Vector3(cx, 0.72, cz), wood)
		for lx in [-0.52, 0.52]:
			for lz in [-0.95, 0.95]:
				kit.box(dh, Vector3(0.09, 0.68, 0.09), Vector3(cx + lx, 0.34, cz + lz), wood)
	# Tandoor + cooking counter
	kit.cyl(dh, 0.55, 0.95, Vector3(-9.2, 0.48, 3.2), kit.mat(Color("#7A4A2B"), 0.9), Vector3.ZERO, 0.5, 12)
	kit.cyl(dh, 0.3, 0.2, Vector3(-9.2, 1.0, 3.2), kit.glow(Color("#FF7A1A"), 1.8), Vector3.ZERO, 0.3, 10)
	kit.box(dh, Vector3(3.4, 0.9, 0.9), Vector3(-5.2, 0.85, 4.2), kit.mat(Color("#B5651D"), 0.8))
	# Hand pumps, sign, truck parking
	kit.cyl(dh, 0.12, 1.5, Vector3(10.6, 0.75, 2.0), kit.mat(Color("#2E6F6A"), 0.5, 0.5), Vector3.ZERO, 0.11, 8)
	kit.box(dh, Vector3(0.1, 0.1, 0.6), Vector3(10.6, 1.35, 2.3), kit.mat(Color("#2E6F6A"), 0.5, 0.5), Vector3(18, 0, 0))
	# Roadside board near the highway (local +Z is toward the road)
	var board := kit.group(dh, "DhabaBoard", Vector3(-3.0, 0, 12.2))
	for bx in [-2.4, 2.4]:
		kit.box(board, Vector3(0.2, 5.2, 0.2), Vector3(bx, 2.6, 0), wood)
	kit.box(board, Vector3(5.8, 2.8, 0.22), Vector3(0, 4.6, 0), kit.mat(Color("#1F5D3A"), 0.6))
	kit.label3d(board, "HIGHWAY DHABA\nहाईवे ढाबा • चाय-पराठा", Vector3(0, 4.6, 0.14), Vector3.ZERO, 72, 0.011, Color("#FFE9A8"))
	kit.label3d(board, "HIGHWAY DHABA\nCHAI • PARATHA • THALI", Vector3(0, 4.6, -0.14), Vector3(0, 180, 0), 60, 0.010, Color("#FFE9A8"))
	# A parked truck beside the dhaba
	var truck := kit.group(dh, "ParkedTruck", Vector3(8.5, 0, 13.5), 84.0)
	_build_truck_body(truck, kit, Color("#1E88E5"), Color("#F4A300"))
	# Billboard behind the dhaba
	var bb := kit.group(dh, "Billboard", Vector3(-5.0, 0, -7.5))
	for bx2 in [-3.2, 3.2]:
		kit.box(bb, Vector3(0.26, 6.0, 0.26), Vector3(bx2, 3.0, 0), kit.mat(Color("#5A5F66"), 0.6, 0.4))
	kit.box(bb, Vector3(8.4, 4.2, 0.26), Vector3(0, 7.4, 0), kit.mat(Color("#B71C1C"), 0.6))
	kit.label3d(bb, "INDIAN BUS SIMULATOR ONLINE\nसफ़र हो या दोस्ती", Vector3(0, 7.4, -0.16), Vector3(0, 180, 0), 92, 0.013, Color("#FFE9A8"))
	kit.label3d(bb, "INDIAN BUS SIMULATOR ONLINE", Vector3(0, 7.4, 0.16), Vector3.ZERO, 80, 0.013, Color("#FFE9A8"))

static func _build_truck_body(parent: Node3D, kit: WorldKit, body_col: Color, art_col: Color) -> void:
	var body := kit.mat(body_col, 0.6, 0.25)
	var art := kit.mat(art_col, 0.6, 0.2)
	var dark := kit.mat(Color("#1A1D22"), 0.75, 0.2)
	var chrome := kit.mat(Color("#D7DEE6"), 0.25, 0.9)
	# Cargo box, cab, chassis (truck faces local -Z)
	kit.box_col(parent, Vector3(2.5, 2.9, 6.6), Vector3(0, 2.45, 2.0), body, Vector3.ZERO, "TruckCargo")
	kit.box(parent, Vector3(2.56, 1.2, 6.0), Vector3(0, 2.3, 2.0), art)
	kit.box(parent, Vector3(2.3, 2.1, 2.1), Vector3(0, 1.95, -2.6), body)
	kit.box(parent, Vector3(2.1, 0.8, 0.1), Vector3(0, 2.35, -3.68), kit.mat(Color("#1E2E3E"), 0.2, 0.4))
	kit.box(parent, Vector3(2.6, 0.35, 9.4), Vector3(0, 0.72, 0.2), dark)
	kit.box(parent, Vector3(2.62, 0.3, 0.3), Vector3(0, 0.72, -4.4), chrome)
	kit.box(parent, Vector3(2.1, 0.55, 0.1), Vector3(0, 1.2, -4.6), dark)
	for sx in [-1.0, 1.0]:
		kit.sphere(parent, 0.17, Vector3(sx * 0.9, 1.15, -4.68), kit.glow(Color("#FFE9A8"), 1.4), 1.0, 8)
	for wz in [-3.2, 1.6, 2.9]:
		for sx2 in [-1.05, 1.05]:
			kit.cyl(parent, 0.52, 0.34, Vector3(sx2, 0.52, wz), dark, Vector3(0, 0, 90), 0.52, 14)
			kit.cyl(parent, 0.3, 0.36, Vector3(sx2, 0.52, wz), art, Vector3(0, 0, 90), 0.3, 10)
	# Decorations: roof horns, hanging garland, "HORN OK PLEASE"
	kit.label3d(parent, "HORN OK PLEASE", Vector3(0, 1.22, 4.4), Vector3.ZERO, 72, 0.012, Color("#FFD54F"), 8, Color("#7A1F1F"))
	kit.label3d(parent, "बुरी नज़र वाले तेरा मुँह काला", Vector3(0, 3.75, 5.34), Vector3(0, 0, 0), 56, 0.011, Color("#FFF3C4"), 8, Color("#7A1F1F"))
	kit.box(parent, Vector3(0.5, 0.34, 0.5), Vector3(-0.7, 4.05, -2.4), art)
	kit.box(parent, Vector3(0.5, 0.34, 0.5), Vector3(0.7, 4.05, -2.4), art)

# ---------------------------------------------------------------------------
# Fuel stations
# ---------------------------------------------------------------------------

static func _build_fuel_stations(root: Node3D, kit: WorldKit) -> void:
	for fs in WorldData.FUEL_STATIONS:
		var g := kit.group(root, "FuelStation", fs["pos"])
		var name_s: String = fs["name"]
		var brand: Color = Color("#F26A1B") if name_s.begins_with("Indian") else Color("#1E5FA8")
		var bmat := kit.mat(brand, 0.55, 0.1)
		var white := kit.mat(Color("#F4F6F8"), 0.6, 0.1)
		var steel := kit.mat(Color("#C8D0D8"), 0.4, 0.6)
		var dark := kit.mat(Color("#1F242B"), 0.65, 0.3)
		# Forecourt slab
		kit.box(g, Vector3(26.0, 0.08, 16.0), Vector3(0, 0.04, 0), kit.mat(Color("#9A9C9E"), 0.9))
		# Canopy on 4 pillars
		kit.box(g, Vector3(22.0, 0.75, 12.0), Vector3(0, 5.6, 0), white)
		kit.box(g, Vector3(22.6, 0.36, 12.6), Vector3(0, 5.08, 0), bmat)
		for px in [-8.0, 8.0]:
			for pz in [-4.0, 4.0]:
				kit.box_col(g, Vector3(0.6, 5.0, 0.6), Vector3(px, 2.5, pz), white, Vector3.ZERO, "FuelPillar")
				kit.box(g, Vector3(0.66, 1.0, 0.66), Vector3(px, 0.5, pz), bmat)
		# Dispensers between pillars
		for dx in [-8.0, 0.0, 8.0]:
			kit.box_col(g, Vector3(1.1, 1.8, 2.4), Vector3(dx, 0.98, 0), white, Vector3.ZERO, "Dispenser")
			kit.box(g, Vector3(1.16, 0.35, 2.46), Vector3(dx, 1.95, 0), bmat)
			kit.box(g, Vector3(1.2, 0.3, 0.5), Vector3(dx, 1.45, 0.6), kit.mat(Color("#1B1F24"), 0.4))
			kit.box(g, Vector3(1.2, 0.3, 0.5), Vector3(dx, 1.45, -0.6), kit.mat(Color("#1B1F24"), 0.4))
		# Brand fascia
		kit.box(g, Vector3(22.2, 1.3, 0.25), Vector3(0, 5.6, 6.15), bmat)
		kit.label3d(g, name_s.to_upper(), Vector3(0, 5.6, 6.3), Vector3.ZERO, 96, 0.013, Color("#FFFFFF"))
		kit.label3d(g, name_s.to_upper(), Vector3(0, 5.6, 6.0), Vector3(0, 180, 0), 96, 0.013, Color("#FFFFFF"))
		# Office / convenience store behind
		var off := kit.group(g, "FuelOffice", Vector3(0, 0, -11.0))
		kit.box_col(off, Vector3(10.0, 3.4, 5.0), Vector3(0, 1.7, 0), white, Vector3.ZERO, "Office")
		kit.box(off, Vector3(10.4, 0.35, 5.4), Vector3(0, 3.55, 0), bmat)
		kit.box(off, Vector3(6.0, 1.5, 0.14), Vector3(-1.0, 1.9, 2.54), kit.mat(Color("#9CC7F5"), 0.18, 0.5))
		kit.box(off, Vector3(1.2, 2.2, 0.14), Vector3(3.6, 1.1, 2.54), dark)
		kit.label3d(off, "PETROL  •  DIESEL  •  CNG", Vector3(0, 3.0, 2.56), Vector3.ZERO, 56, 0.011, Color("#1B5E20"))
		# Air / water + price totem near the road
		kit.box(g, Vector3(0.5, 4.2, 1.8), Vector3(-12.5, 2.1, 6.5), dark)
		kit.label3d(g, "PETROL\n₹104.9\nDIESEL\n₹92.4", Vector3(-12.5, 2.6, 6.7), Vector3.ZERO, 48, 0.008, Color("#FFE9A8"))
		kit.label3d(g, "PETROL\n₹104.9\nDIESEL\n₹92.4", Vector3(-12.5, 2.6, 6.3), Vector3(0, 180, 0), 48, 0.008, Color("#FFE9A8"))
		kit.cyl(g, 0.12, 2.6, Vector3(11.5, 1.3, -5.0), steel, Vector3.ZERO, 0.12, 8)

# ---------------------------------------------------------------------------
# Bus-stop shelters + anchors for the passenger system
# ---------------------------------------------------------------------------

static func _build_stops(root: Node3D, kit: WorldKit, iw: IndianWorld) -> void:
	var stops_root := kit.group(root, "BusStops")
	for stop_id in WorldData.STOPS:
		var st: Dictionary = WorldData.STOPS[stop_id]
		var lane: Vector3 = st["lane"]
		var anchor: Vector3 = lane + st["shelter_offset"]
		anchor.y = 0.0
		iw.stop_anchors[stop_id] = anchor
		var yaw: float = WorldData.stop_yaw(stop_id)
		var g := kit.group(stops_root, "Stop_" + stop_id, anchor, rad_to_deg(yaw))
		# In this frame local -X is the kerb side (towards the lane) and local +X is the road.
		# Wait: verify — forward -Z = travel dir; left = -X. Shelter sits on the left, so the road is to local +X.
		var steel := kit.mat(Color("#3A4046"), 0.5, 0.6)
		var roof := kit.mat(Color("#1E6F5C"), 0.7, 0.1)
		var accent := kit.mat(Color("#FFD21F"), 0.6, 0.0)
		var board := kit.mat(Color("#FFF8E7"), 0.7, 0.0)
		var bench_mat := kit.mat(Color("#2F6E8E"), 0.7, 0.1)
		# Roof + posts
		kit.box(g, Vector3(3.0, 0.14, 8.0), Vector3(0.0, 2.85, 0.0), roof, Vector3(0, 0, -4.0))
		kit.box(g, Vector3(0.12, 0.2, 8.0), Vector3(1.45, 2.74, 0.0), accent)
		for pz in [-3.4, 3.4]:
			for px in [-1.1, 1.1]:
				kit.cyl(g, 0.08, 2.8, Vector3(px, 1.4, pz), steel, Vector3.ZERO, 0.08, 8)
		# Back glass panel + bench
		kit.box(g, Vector3(0.08, 1.7, 6.4), Vector3(-1.2, 1.5, 0.0), kit.mat(Color("#8FB8CC"), 0.15, 0.4))
		kit.box(g, Vector3(0.55, 0.1, 4.6), Vector3(-0.8, 0.55, 0.0), bench_mat)
		for bz in [-2.0, 2.0]:
			kit.box(g, Vector3(0.5, 0.52, 0.12), Vector3(-0.8, 0.28, bz), steel)
		# Stop pole + name board on the kerb side, facing both ways
		kit.cyl(g, 0.07, 3.2, Vector3(1.75, 1.6, -4.3), steel, Vector3.ZERO, 0.07, 8)
		kit.box(g, Vector3(0.14, 1.1, 2.6), Vector3(1.75, 2.75, -4.3), kit.mat(Color("#C62828"), 0.6))
		kit.label3d(g, "%s\n%s" % [st["name"], st["code"]], Vector3(1.84, 2.75, -4.3), Vector3(0, 90, 0), 58, 0.0085, Color("#FFF8E7"))
		kit.label3d(g, "%s\n%s" % [st["name"], st["code"]], Vector3(1.66, 2.75, -4.3), Vector3(0, -90, 0), 58, 0.0085, Color("#FFF8E7"))
		# Large rooftop display board with Hindi + English name
		kit.box(g, Vector3(0.16, 1.15, 6.6), Vector3(1.2, 3.55, 0.0), board)
		kit.box(g, Vector3(0.2, 0.18, 6.7), Vector3(1.2, 4.18, 0.0), roof)
		kit.label3d(g, "%s  •  %s" % [st["name"], st["hindi"]], Vector3(1.3, 3.6, 0.0), Vector3(0, 90, 0), 58, 0.009, Color("#123B38"))
		kit.label3d(g, "%s  •  %s" % [st["hindi"], st["name"]], Vector3(1.1, 3.6, 0.0), Vector3(0, -90, 0), 58, 0.009, Color("#123B38"))
		for sz in [-3.0, 3.0]:
			kit.cyl(g, 0.06, 4.2, Vector3(1.2, 2.1, sz), steel, Vector3.ZERO, 0.06, 6)
		# Yellow kerb paint along the stop box on the road edge
		kit.box(g, Vector3(0.35, 0.12, 22.0), Vector3(10.6, 0.07, 0.0), accent if stop_id != "forest" else kit.mat(Color("#E5E5E5"), 0.7))
		# Queue markers (passengers line up on these decals)
		for q in range(4):
			kit.box(g, Vector3(0.9, 0.02, 0.9), Vector3(2.4, 0.035, -1.6 + float(q) * 1.1), kit.mat(Color("#F0D24A"), 0.8))

# ---------------------------------------------------------------------------
# Highway street lighting (batched, emissive lamps animate at night)
# ---------------------------------------------------------------------------

static func _build_highway_lights(root: Node3D, kit: WorldKit, iw: IndianWorld) -> void:
	var lights_grp := kit.group(root, "HighwayLights")
	var pole_mat := kit.mat(Color("#3A4046"), 0.5, 0.6)
	var lamp_mat := kit.glow(Color("#FFE2A8"), 0.25)
	iw.lamp_mats.append(lamp_mat)
	var pole_tf: Array = []
	var arm_tf: Array = []
	var lamp_tf: Array = []
	var lane_pts: Array = WorldData.offset_polyline(WorldData.loop_points_v3(), 8.4, true)
	var total: float = WorldData.polyline_length(lane_pts) + lane_pts[0].distance_to(lane_pts[lane_pts.size() - 1])
	var d := 18.0
	while d < total:
		var s: Dictionary = WorldData.sample_closed(lane_pts, d)
		var pos: Vector3 = s["pos"]
		var dir: Vector3 = s["dir"]
		var yaw: float = atan2(dir.x, dir.z)
		var xf := kit.xf(pos, Vector3(0, rad_to_deg(yaw) + 90.0, 0))
		pole_tf.append(xf)
		d += 46.0
	if not pole_tf.is_empty():
		var pm := CylinderMesh.new()
		pm.top_radius = 0.1
		pm.bottom_radius = 0.16
		pm.height = 8.6
		pm.radial_segments = 8
		pm.rings = 1
		var pole_mesh := pm.duplicate() as CylinderMesh
		# Pole instance origin at base: lift instances by 4.3 via mesh offset using ArrayMesh is complex;
		# simply place poles with a vertical offset baked into the transforms.
		var lifted: Array = []
		for t in pole_tf:
			lifted.append(Transform3D(t.basis, t.origin + Vector3(0, 4.3, 0)))
		kit.mm_mesh(lights_grp, pole_mesh, pole_mat, lifted, "HighwayPoles")
		var arm_mesh := BoxMesh.new()
		arm_mesh.size = Vector3(2.4, 0.1, 0.1)
		for t in pole_tf:
			arm_tf.append(Transform3D(t.basis, t.origin + t.basis.x * 1.2 + Vector3(0, 8.55, 0)))
		kit.mm_mesh(lights_grp, arm_mesh, pole_mat, arm_tf, "HighwayArms", false)
		var lamp_mesh := BoxMesh.new()
		lamp_mesh.size = Vector3(0.62, 0.14, 0.3)
		for t in pole_tf:
			lamp_tf.append(Transform3D(t.basis, t.origin + t.basis.x * 2.3 + Vector3(0, 8.44, 0)))
		kit.mm_mesh(lights_grp, lamp_mesh, lamp_mat, lamp_tf, "HighwayLamps", false)

# ---------------------------------------------------------------------------
# Indian road signs & roadside details
# ---------------------------------------------------------------------------

static func _sign_post(parent: Node3D, kit: WorldKit, pos: Vector3, yaw_deg: float, lines: Array, bg: Color, fg: Color, w: float = 3.2, h: float = 0.9, pole_h: float = 3.2, both_sides: bool = false) -> void:
	var g := kit.group(parent, "RoadSign", pos, yaw_deg)
	var steel := kit.mat(Color("#8A9099"), 0.45, 0.65)
	var bg_mat := kit.mat(bg, 0.6)
	kit.cyl(g, 0.065, pole_h, Vector3(0, pole_h * 0.5, 0), steel, Vector3.ZERO, 0.065, 8)
	kit.box(g, Vector3(w, h, 0.08), Vector3(0, pole_h - h * 0.4, 0), bg_mat)
	kit.box(g, Vector3(w - 0.16, h - 0.16, 0.1), Vector3(0, pole_h - h * 0.4, 0), kit.mat(bg.lightened(0.06), 0.6))
	var txt: String = "\n".join(PackedStringArray(lines))
	kit.label3d(g, txt, Vector3(0, pole_h - h * 0.4, 0.07), Vector3.ZERO, 64, 0.0105, fg)
	if both_sides:
		kit.label3d(g, txt, Vector3(0, pole_h - h * 0.4, -0.07), Vector3(0, 180, 0), 64, 0.0105, fg)

static func _build_signs(root: Node3D, kit: WorldKit) -> void:
	var signs := kit.group(root, "RoadSigns")
	var green := Color("#0B6B3A")
	var yellow := Color("#FFD21F")
	var white := Color("#F7F7F2")
	var blue := Color("#0D47A1")
	var red := Color("#C62828")
	var ink := Color("#14202B")
	# Highway direction boards (placed on the left verge, facing the travelling bus)
	_sign_post(signs, kit, Vector3(-160.5, 0, 78.0), -90.0, ["NH-48  •  CITY BUS STAND", "सिटी बस स्टैंड  ↑"], green, Color.WHITE, 4.2, 1.5, 4.4)
	_sign_post(signs, kit, Vector3(-158.0, 0, -14.0), -90.0, ["NH-48  |  RAILWAY STATION", "रेलवे स्टेशन  •  TOLL 2 km"], green, Color.WHITE, 4.2, 1.5, 4.4)
	_sign_post(signs, kit, Vector3(-66.0, 0, -162.5), 90.0, ["RAILWAY STATION  >", "रेलवे स्टेशन  •  200 m"], green, Color.WHITE, 4.0, 1.3, 4.0)
	_sign_post(signs, kit, Vector3(154.0, 0, -126.0), -60.0, ["TOLL PLAZA 2 km", "टोल प्लाज़ा  |  DHABA"], green, Color.WHITE, 3.8, 1.3, 4.0)
	_sign_post(signs, kit, Vector3(160.0, 0, -76.0), 140.0, ["HIGHWAY DHABA  >", "हाईवे ढाबा  •  300 m"], green, Color.WHITE, 3.8, 1.3, 4.0)
	_sign_post(signs, kit, Vector3(160.0, 0, 118.0), 112.0, ["VILLAGE CHAUPAL  >", "गाँव का चौपाल  •  1 km"], green, Color.WHITE, 3.8, 1.3, 4.0)
	_sign_post(signs, kit, Vector3(12.0, 0, 151.8), -100.0, ["FOREST RANGE  >", "वन विभाग चौकी"], green, Color.WHITE, 3.8, 1.3, 4.0)
	# Speed limit boards
	_sign_post(signs, kit, Vector3(-158.5, 0, 118.0), -75.0, ["SPEED LIMIT", "गति सीमा 60"], white, red, 1.5, 1.9, 3.4)
	_sign_post(signs, kit, Vector3(158.5, 0, -100.0), 100.0, ["SPEED LIMIT", "गति सीमा 80"], white, red, 1.5, 1.9, 3.4)
	_sign_post(signs, kit, Vector3(-150.5, 0, 128.0), 20.0, ["40", "ग्रामीण क्षेत्र"], white, red, 1.3, 1.4, 3.0, true)
	# Village name board at the panchayat boundary
	_sign_post(signs, kit, Vector3(78.5, 0, 128.0), 16.0, ["RAMGARH VILLAGE", "रामगढ़ गाँव  •  Pop. 3,420"], yellow, ink, 4.4, 1.7, 4.2)
	_sign_post(signs, kit, Vector3(60.0, 0, 139.0), 165.0, ["RAMGARH", "रामगढ़"], yellow, ink, 3.4, 1.3, 3.6, true)
	# Cattle / speed-breaker warnings
	_sign_post(signs, kit, Vector3(63.6, 0, 124.0), 30.0, ["CATTLE ZONE", "पशुधन क्षेत्र"], yellow, ink, 2.6, 1.2, 3.2)
	_sign_post(signs, kit, Vector3(64.0, 0, 160.0), 172.0, ["SPEED BREAKER", "गति अवरोधक"], yellow, ink, 2.8, 1.2, 3.2)
	_sign_post(signs, kit, Vector3(62.0, 0, 100.0), 10.0, ["GO SLOW  •  BRIDGE", "धीमे चलें  •  पुल"], yellow, ink, 3.0, 1.2, 3.2)
	_sign_post(signs, kit, Vector3(-100.0, 0, 150.0), 52.0, ["FOREST AREA", "वन क्षेत्र  •  NO HORN"], yellow, ink, 3.6, 1.4, 3.4)
	_sign_post(signs, kit, Vector3(-156.0, 0, -30.0), -80.0, ["KEEP LEFT", "बाईं ओर रहें"], blue, Color.WHITE, 2.8, 1.2, 3.2)
	_sign_post(signs, kit, Vector3(156.5, 0, 60.0), 95.0, ["KEEP LEFT", "बाईं ओर रहें"], blue, Color.WHITE, 2.8, 1.2, 3.2)
	_sign_post(signs, kit, Vector3(17.0, 0, -166.0), 100.0, ["NH-48  |  SPEED 80", "सुरक्षित ड्राइविंग ही जीवन है"], yellow, ink, 4.6, 1.4, 4.0)
	# Big start gantry near City Bus Stand
	var gantry := kit.group(signs, "Gantry", Vector3(-150.0, 0, 84.0))
	var steel2 := kit.mat(Color("#5A626B"), 0.5, 0.55)
	for gx in [-8.4, 8.4]:
		kit.box(gantry, Vector3(0.5, 7.6, 0.5), Vector3(gx, 3.8, 0), steel2)
		kit.box(gantry, Vector3(1.0, 0.4, 1.0), Vector3(gx, 0.2, 0), steel2)
	kit.box(gantry, Vector3(17.8, 0.5, 0.6), Vector3(0, 7.5, 0), steel2)
	kit.box(gantry, Vector3(11.0, 2.0, 0.25), Vector3(0, 7.5, 0.1), kit.mat(Color("#0B3D91"), 0.6))
	kit.label3d(gantry, "INDIAN BUS SIMULATOR ONLINE", Vector3(0, 7.5, 0.26), Vector3(0, 0, 0), 110, 0.0125, Color("#FFE9A8"))
	kit.label3d(gantry, "इंडियन बस सिम्युलेटर ऑनलाइन", Vector3(0, 7.5, -0.06), Vector3(0, 180, 0), 90, 0.0125, Color("#FFE9A8"))

# ---------------------------------------------------------------------------
# Distant mountains / aravali-style ridges (pure scenery beyond the bounds)
# ---------------------------------------------------------------------------

static func _build_mountains(root: Node3D, kit: WorldKit) -> void:
	var mt := kit.group(root, "Mountains")
	var rock := kit.mat(Color("#6E7B6A"), 0.96, 0.0)
	var rock2 := kit.mat(Color("#7E8A79"), 0.96, 0.0)
	var dry := kit.mat(Color("#8A8468"), 0.96, 0.0)
	var specs := [
		[Vector3(330, 0, -170), 110.0, 82.0, 0], [Vector3(370, 0, -40), 130.0, 96.0, 1],
		[Vector3(330, 0, 150), 120.0, 74.0, 2], [Vector3(240, 0, 330), 150.0, 88.0, 0],
		[Vector3(40, 0, 350), 170.0, 104.0, 1], [Vector3(-140, 0, 345), 140.0, 92.0, 2],
		[Vector3(-330, 0, 280), 130.0, 84.0, 0], [Vector3(-400, 0, 100), 150.0, 112.0, 1],
		[Vector3(-380, 0, -90), 135.0, 90.0, 2], [Vector3(-250, 0, -300), 160.0, 98.0, 0],
		[Vector3(-30, 0, -340), 150.0, 84.0, 1], [Vector3(170, 0, -330), 130.0, 80.0, 2],
		[Vector3(-205, 0, 232), 62.0, 36.0, 3], [Vector3(-225, 0, 186), 54.0, 30.0, 0],
	]
	var i := 0
	for s in specs:
		var m: StandardMaterial3D = [rock, rock2, dry, kit.mat(Color("#4E7A52"), 0.96)][int(s[3])]
		var base_r: float = s[1]
		var height: float = s[2]
		kit.cyl(mt, base_r, height, Vector3(s[0].x, height * 0.5 - 4.0, s[0].z), m, Vector3(0, float(i) * 23.0, 0), base_r * 0.12, 9)
		if i % 2 == 0:
			kit.cyl(mt, base_r * 0.72, height * 0.8, Vector3(s[0].x + base_r * 0.45, height * 0.4 - 4.0, s[0].z + base_r * 0.2), rock2, Vector3(0, float(i) * 41.0, 0), base_r * 0.08, 8)
		i += 1
	# A few roadside boulders near the forest for depth
	var boulder := kit.mat(Color("#7C776C"), 0.95)
	for k in range(16):
		var bx := -160.0 + float((k * 53) % 290)
		var bz := 108.0 + float((k * 37) % 150)
		if bool(WorldData.nearest_road_info(Vector3(bx, 0, bz))["on_road"]):
			continue
		kit.sphere(mt, 0.9 + float(k % 4) * 0.45, Vector3(bx, 0.3, bz), boulder, 0.62, 7).rotation_degrees = Vector3(0, float(k) * 31.0, 0)

# ---------------------------------------------------------------------------
# Parked / decorative buses (static, non-drivable)
# ---------------------------------------------------------------------------

static func _build_parked_buses(root: Node3D, kit: WorldKit) -> void:
	var pb := kit.group(root, "ParkedBuses")
	# Depot buses at the City Bus Stand lay-by (west of the stand road)
	var specs := [
		[Vector3(-176.5, 0, 44.0), 0.0, Color("#D7261E"), Color("#F5E6C8")],
		[Vector3(-176.5, 0, 58.0), 180.0, Color("#0D47A1"), Color("#F5F5F5")],
		[Vector3(-176.5, 0, 72.0), 0.0, Color("#00897B"), Color("#E0F2F1")],
		[Vector3(170.0, 0, -66.0), 8.0, Color("#6A1B9A"), Color("#FFD54F")],
	]
	for s in specs:
		var g := kit.group(pb, "ParkedBus", s[0], float(s[1]))
		_simple_bus(g, kit, s[2], s[3])
	# Depot shed near the bus stand
	var shed := kit.group(pb, "DepotShed", Vector3(-181.0, 0, 58.0))
	var steel := kit.mat(Color("#5A626B"), 0.5, 0.55)
	var roof := kit.mat(Color("#2D6A8A"), 0.7, 0.2)
	for pz in [-17.0, 0.0, 17.0]:
		for px in [-6.0, 6.0]:
			kit.box(shed, Vector3(0.45, 6.2, 0.45), Vector3(px, 3.1, pz), steel)
	kit.box(shed, Vector3(14.0, 0.35, 38.0), Vector3(0, 6.3, 0), roof, Vector3(0, 0, -3.0))
	kit.box(shed, Vector3(13.0, 1.6, 37.0), Vector3(-2.0, 7.2, 0), kit.mat(Color("#D9DEE3"), 0.6, 0.2), Vector3(0, 0, -3.0))
	kit.label3d(shed, "BSTC DEPOT  •  बस डिपो", Vector3(4.9, 6.5, 0), Vector3(0, 90, 0), 80, 0.011, Color("#FFE9A8"))
	kit.label3d(shed, "BSTC DEPOT", Vector3(4.9, 6.5, 0), Vector3(0, -90, 0), 80, 0.011, Color("#FFE9A8"))

static func _simple_bus(parent: Node3D, kit: WorldKit, body_col: Color, accent_col: Color) -> void:
	# A simplified static bus body: 11.2 x 2.5 x 3.1 facing local -Z.
	var body := kit.mat(body_col, 0.42, 0.25)
	var accent := kit.mat(accent_col, 0.45, 0.15)
	var glass := kit.mat(Color("#16222E"), 0.12, 0.5)
	var dark := kit.mat(Color("#14171C"), 0.8, 0.1)
	var rail := kit.mat(Color("#C9D1D9"), 0.35, 0.8)
	kit.box_col(parent, Vector3(2.5, 2.55, 11.2), Vector3(0, 2.0, 0), body, Vector3.ZERO, "ParkedBusBody")
	kit.box(parent, Vector3(2.54, 0.5, 11.24), Vector3(0, 3.05, 0), accent)
	kit.box(parent, Vector3(2.56, 0.3, 11.26), Vector3(0, 1.12, 0), accent)
	kit.box(parent, Vector3(2.56, 0.35, 11.28), Vector3(0, 0.62, 0), dark)
	# Side windows
	for side in [-1.0, 1.0]:
		kit.box(parent, Vector3(0.06, 0.95, 9.6), Vector3(float(side) * 1.26, 2.25, 0.25), glass)
		for k in range(8):
			kit.box(parent, Vector3(0.08, 1.0, 0.12), Vector3(float(side) * 1.27, 2.25, -3.9 + float(k) * 1.2), body)
	# Windscreen + rear glass
	kit.box(parent, Vector3(2.3, 1.35, 0.08), Vector3(0, 2.2, -5.62), glass)
	kit.box(parent, Vector3(2.2, 0.95, 0.08), Vector3(0, 2.3, 5.62), glass)
	# Lights + bumpers
	for sx in [-0.92, 0.92]:
		kit.box(parent, Vector3(0.42, 0.22, 0.08), Vector3(sx, 1.2, -5.63), kit.mat(Color("#FFF1C1"), 0.3, 0.2, Color("#FFE2A8"), 0.3))
		kit.box(parent, Vector3(0.42, 0.24, 0.08), Vector3(sx, 1.3, 5.63), kit.mat(Color("#C62828"), 0.4, 0.1, Color("#C62828"), 0.2))
	kit.box(parent, Vector3(2.56, 0.26, 0.2), Vector3(0, 0.66, -5.66), dark)
	kit.box(parent, Vector3(2.56, 0.26, 0.2), Vector3(0, 0.66, 5.66), dark)
	# Destination board
	kit.label3d(parent, "CITY EXPRESS  •  सिटी एक्सप्रेस", Vector3(0, 3.04, -5.6), Vector3.ZERO, 64, 0.011, Color("#FFE08A"))
	# Wheels
	for wz in [-3.55, 3.35]:
		for sx2 in [-1.1, 1.1]:
			kit.cyl(parent, 0.52, 0.34, Vector3(sx2, 0.52, wz), dark, Vector3(0, 0, 90), 0.52, 14)
			kit.cyl(parent, 0.3, 0.36, Vector3(sx2, 0.52, wz), rail, Vector3(0, 0, 90), 0.3, 10)
	# Roof rack
	for rk in [-3.5, 0.0, 3.5]:
		kit.box(parent, Vector3(2.2, 0.07, 0.07), Vector3(0, 3.42, rk), rail)

# ---------------------------------------------------------------------------
# Roadside flavour: milestone stones, bushes, hay stacks, tractors, potholes
# ---------------------------------------------------------------------------

static func _build_roadside(root: Node3D, kit: WorldKit) -> void:
	var rs := kit.group(root, "Roadside")
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242
	# NH-48 kilometre stones on the left verge of the loop
	var stone := kit.mat(Color("#F2C230"), 0.85)
	var white := kit.mat(Color("#F5F5F0"), 0.85)
	var pts: Array = WorldData.offset_polyline(WorldData.loop_points_v3(), 9.6, true)
	var total: float = WorldData.polyline_length(pts) + pts[0].distance_to(pts[pts.size() - 1])
	var km := 0
	var d := 30.0
	while d < total - 10.0:
		var s: Dictionary = WorldData.sample_closed(pts, d)
		var pos: Vector3 = s["pos"]
		var dir: Vector3 = s["dir"]
		var yaw := rad_to_deg(atan2(-dir.x, -dir.z))
		var g := kit.group(rs, "Milestone", Vector3(pos.x, 0, pos.z), yaw)
		kit.box(g, Vector3(0.42, 0.5, 0.22), Vector3(0, 0.22, 0), white)
		kit.cyl(g, 0.22, 0.42, Vector3(0, 0.66, 0), white, Vector3.ZERO, 0.22, 12).rotation_degrees = Vector3(90, 0, 0)
		kit.label3d(g, "NH-48\n%d km" % (128 + km), Vector3(0, 0.7, 0.125), Vector3.ZERO, 44, 0.006, Color("#1B1B1B"))
		kit.label3d(g, "NH-48", Vector3(0, 0.7, -0.125), Vector3(0, 180, 0), 44, 0.006, Color("#1B1B1B"))
		km += 2
		d += 96.0
	# Bushes + small rocks scattered over the countryside (batched)
	var bush_tf: Array = []
	var rock_tf: Array = []
	for i in range(420):
		var bx := rng.randf_range(-300.0, 250.0)
		var bz := rng.randf_range(-215.0, 275.0)
		var p := Vector3(bx, 0, bz)
		var info := WorldData.nearest_road_info(p, 30.0)
		if bool(info["on_road"]):
			continue
		# Keep city blocks and village core clear
		if bx < -158.0 and bx > -300.0 and bz > -128.0 and bz < 128.0:
			continue
		if Vector3(70, 0, 150).distance_to(p) < 12.0:
			continue
		var scl := rng.randf_range(0.7, 1.7)
		if i % 3 == 0:
			rock_tf.append(kit.xf(Vector3(bx, 0.18 * scl, bz), Vector3(0, rng.randf_range(0, 180), 0), Vector3(scl, scl * 0.6, scl)))
		else:
			bush_tf.append(kit.xf(Vector3(bx, 0.55 * scl, bz), Vector3(0, rng.randf_range(0, 180), 0), Vector3(scl * 1.25, scl * 0.85, scl * 1.25)))
	if not bush_tf.is_empty():
		var bm := SphereMesh.new()
		bm.radius = 0.85
		bm.height = 1.2
		bm.radial_segments = 7
		bm.rings = 3
		kit.mm_mesh(rs, bm, kit.mat(Color("#4F7D3A"), 0.95), bush_tf, "Bushes", false)
	if not rock_tf.is_empty():
		var rm := SphereMesh.new()
		rm.radius = 0.6
		rm.height = 0.9
		rm.radial_segments = 6
		rm.rings = 3
		kit.mm_mesh(rs, rm, kit.mat(Color("#8A8579"), 0.95), rock_tf, "Rocks", false)
	# Hay stacks near the village fields
	var hay := kit.mat(Color("#D9B44A"), 0.95)
	for hp in [Vector3(20, 0, 216), Vector3(34, 0, 224), Vector3(100, 0, 224), Vector3(118, 0, 214), Vector3(16, 0, 136), Vector3(126, 0, 132)]:
		kit.cyl(rs, 1.5, 1.7, hp + Vector3(0, 0.85, 0), hay, Vector3.ZERO, 0.9, 10)
	# Tractor near the village fields
	var tr := kit.group(rs, "Tractor", Vector3(46, 0, 214.0), 28.0)
	var tr_m := kit.mat(Color("#1E88E5"), 0.55, 0.2)
	kit.box(tr, Vector3(1.1, 0.8, 2.2), Vector3(0, 1.0, 0), tr_m)
	kit.box(tr, Vector3(0.95, 0.9, 0.9), Vector3(0, 1.75, -0.55), kit.mat(Color("#E8B93A"), 0.6))
	kit.box(tr, Vector3(1.0, 0.1, 1.0), Vector3(0, 2.25, -0.55), tr_m)
	kit.box(tr, Vector3(0.12, 0.7, 0.12), Vector3(0, 3.1, 0.9), kit.mat(Color("#2B2F36"), 0.6))
	for wz in [-0.95, 0.95]:
		kit.cyl(tr, 0.72, 0.36, Vector3(-0.78, 0.72, wz), kit.mat(Color("#14171C"), 0.9), Vector3(0, 0, 90), 0.72, 14)
		kit.cyl(tr, 0.34, 0.34, Vector3(-0.8, 0.72, wz), kit.mat(Color("#D9DEE3"), 0.4, 0.8), Vector3(0, 0, 90), 0.34, 10)
		kit.cyl(tr, 0.4, 0.28, Vector3(0.72, 0.4, wz * 1.15), kit.mat(Color("#14171C"), 0.9), Vector3(0, 0, 90), 0.4, 12)
	# Roadside chai stalls (tiny) along the highway
	var chai_pts := [Vector3(-160.0, 0, 20.0), Vector3(160.5, 0, 96.0), Vector3(-30.0, 0, 160.0), Vector3(132.0, 0, -160.0)]
	for ci in range(chai_pts.size()):
		var cp: Vector3 = chai_pts[ci]
		var g2 := kit.group(rs, "ChaiStall", cp, 25.0 * float(ci))
		var wood := kit.mat(Color("#7A5230"), 0.9)
		var tin := kit.mat(Color("#B0B7BE"), 0.5, 0.5)
		var cloth := kit.mat([Color("#E4572E"), Color("#2E86AB"), Color("#3BB273"), Color("#F2C230")][ci], 0.85)
		kit.box(g2, Vector3(3.2, 0.08, 2.2), Vector3(0, 0.95, 0), wood)
		for px in [-1.5, 1.5]:
			for pz in [-0.95, 0.95]:
				kit.box(g2, Vector3(0.1, 0.95, 0.1), Vector3(px, 0.48, pz), wood)
		kit.box(g2, Vector3(3.8, 0.1, 2.9), Vector3(0, 2.35, 0), tin, Vector3(0, 0, 5))
		for px2 in [-1.7, 1.7]:
			kit.box(g2, Vector3(0.08, 2.2, 0.08), Vector3(px2, 1.15, -1.2), wood)
			kit.box(g2, Vector3(0.08, 2.2, 0.08), Vector3(px2, 1.15, 1.2), wood)
		kit.box(g2, Vector3(3.5, 0.8, 0.06), Vector3(0, 2.2, 1.3), cloth)
		kit.label3d(g2, "CHAI  •  चाय  ₹10", Vector3(0, 2.2, 1.35), Vector3.ZERO, 48, 0.009, Color("#FFF8E7"))
		kit.cyl(g2, 0.22, 0.32, Vector3(-0.9, 1.15, 0), kit.mat(Color("#4A4F55"), 0.5, 0.5), Vector3.ZERO, 0.2, 10)
		kit.cyl(g2, 0.2, 0.26, Vector3(1.0, 1.12, 0.1), kit.mat(Color("#4A4F55"), 0.5, 0.5), Vector3.ZERO, 0.18, 10)
		for sp in [Vector3(-0.6, 0.5, 2.1), Vector3(0.7, 0.5, 2.2)]:
			kit.cyl(g2, 0.22, 0.06, sp, wood, Vector3.ZERO, 0.22, 8)
			kit.cyl(g2, 0.05, 0.5, sp - Vector3(0, 0.27, 0), wood, Vector3.ZERO, 0.05, 6)
	# Potholes / patches on rural road (visual)
	var patch_m := kit.mat(Color("#3A3A38"), 0.96)
	for pp in [Vector3(68.5, 0.088, 168.0), Vector3(71.5, 0.088, 196.0), Vector3(-108.0, 0.088, 148.0), Vector3(66.5, 0.085, 118.0)]:
		kit.cyl(rs, 0.55, 0.02, pp, patch_m, Vector3.ZERO, 0.55, 10)
	# Rural road speed bumps at village entry/exit
	for bz2 in [140.0, 190.0, 224.0]:
		kit.box(rs, Vector3(8.6, 0.12, 0.7), Vector3(70, 0.07, bz2), kit.mat(Color("#E8B93A"), 0.75), Vector3.ZERO, "SpeedBump")

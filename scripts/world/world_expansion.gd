class_name WorldExpansion
extends RefCounted
## v2.0 Extended World Landmarks for the 3 new Indian bus stops:
## 1. River Ghat Promenade (`ghat`) — lantern-lit sandstone arches, steps, pavilion & shelter
## 2. Transport Plaza (`plaza`) — weighbridge gantry, parked trucks, diesel canopy & shelter
## 3. Hilltop Bypass (`hilltop`) — mountain viewpoint pavilion, railings, stone wall & shelter

static func build(world: Node3D, kit: WorldKit, iw: IndianWorld) -> void:
	var exp_root := kit.group(world, "ExpansionV2")
	_build_river_ghat(exp_root, kit, iw)
	_build_transport_plaza(exp_root, kit, iw)
	_build_hilltop_bypass(exp_root, kit, iw)
	_build_extra_shelters(exp_root, kit, iw)

static func _build_extra_shelters(root: Node3D, kit: WorldKit, iw: IndianWorld) -> void:
	var steel := kit.pbr_mat("brushed_metal", Color("#37474F"), 0.55, 0.4, 0.6, 0.6)
	var roof := kit.pbr_mat("painted_corrugated", Color("#0D47A1"), 0.5, 0.35, 0.7, 0.25)
	var bench_m := kit.pbr_mat("teak_wood", Color("#795548"), 0.85, 0.45, 0.8)
	var lamp_m := kit.glow(Color("#FFE4A3"), 0.8)
	iw.lamp_mats.append(lamp_m)
	for stop_id in ["ghat", "plaza", "hilltop"]:
		var st: Dictionary = WorldData.STOPS[stop_id]
		var lane: Vector3 = st["lane"]
		var offset: Vector3 = st["shelter_offset"]
		var dir: Vector3 = st["dir"]
		var yaw := rad_to_deg(WorldData.heading_yaw(dir))
		var shelter := kit.group(root, "Shelter_" + stop_id, lane + offset, yaw)
		iw.stop_anchors[stop_id] = lane + offset * 0.45
		kit.box(shelter, Vector3(2.8, 0.16, 7.6), Vector3(0, 0.08, 0), kit.pbr_mat("concrete_weathered", Color("#B0ACA2"), 0.9, 0.3, 0.8))
		for pz in [-3.1, 3.1]:
			kit.cyl(shelter, 0.1, 2.9, Vector3(0.95, 1.5, pz), steel, Vector3.ZERO, 0.09, 8)
			kit.cyl(shelter, 0.1, 3.0, Vector3(-0.95, 1.55, pz), steel, Vector3.ZERO, 0.09, 8)
		kit.box(shelter, Vector3(3.1, 0.16, 8.2), Vector3(0, 3.05, 0), roof, Vector3(0, 0, -5))
		kit.box(shelter, Vector3(0.14, 2.2, 6.2), Vector3(-1.02, 1.45, 0), kit.mat(Color("#E9EEF2"), 0.72))
		kit.box(shelter, Vector3(0.75, 0.12, 4.4), Vector3(-0.45, 0.56, 0), bench_m)
		kit.box(shelter, Vector3(0.12, 0.12, 4.4), Vector3(0.0, 2.9, 0), lamp_m)
		kit.label3d(shelter, "%s\n%s" % [str(st["name"]).to_upper(), str(st["hindi"])], Vector3(1.18, 3.12, 0), Vector3(0, 90, 0), 56, 0.0082, Color("#FFF6D6"), 8, Color("#0A192F"))
		kit.label3d(shelter, str(st["code"]), Vector3(0.0, 2.42, 3.92), Vector3.ZERO, 72, 0.009, Color("#FFD54F"))

static func _build_river_ghat(root: Node3D, kit: WorldKit, iw: IndianWorld) -> void:
	var g := kit.group(root, "RiverGhat", Vector3(166.0, 0, 152.0))
	var sandstone := kit.pbr_mat("sandstone_carved", Color("#C99E72"), 0.88, 0.28, 1.0)
	var stone_dark := kit.pbr_mat("concrete_weathered", Color("#8C7A68"), 0.9, 0.3, 0.85)
	var gold := kit.mat(Color("#E8B93A"), 0.35, 0.8)
	var lantern := kit.glow(Color("#FFC966"), 1.6)
	iw.lamp_mats.append(lantern)
	# Promenade terrace overlooking the river
	kit.box(g, Vector3(44.0, 0.35, 16.0), Vector3(0, 0.17, 10.0), sandstone)
	for i in range(6):
		kit.box(g, Vector3(40.0, 0.18, 1.1), Vector3(0, 0.25 - float(i) * 0.11, 18.0 + float(i) * 0.95), stone_dark)
	# Decorative chhatri pavilion
	var pav := kit.group(g, "ChhatriPavilion", Vector3(-12.0, 0.35, 8.0))
	kit.box(pav, Vector3(6.8, 0.45, 6.8), Vector3(0, 0.22, 0), sandstone)
	for px in [-2.6, 2.6]:
		for pz in [-2.6, 2.6]:
			kit.cyl(pav, 0.28, 3.8, Vector3(px, 2.2, pz), sandstone, Vector3.ZERO, 0.24, 10)
	kit.box(pav, Vector3(6.6, 0.35, 6.6), Vector3(0, 4.2, 0), sandstone)
	kit.sphere(pav, 2.4, Vector3(0, 5.2, 0), sandstone, 0.72, 12)
	kit.cyl(pav, 0.14, 1.4, Vector3(0, 6.8, 0), gold, Vector3.ZERO, 0.04, 8)
	# Warm lantern pillars along the ghat edge
	for lx in [-18.0, -6.0, 6.0, 18.0]:
		kit.cyl(g, 0.18, 2.6, Vector3(lx, 1.3, 16.8), sandstone, Vector3.ZERO, 0.14, 8)
		kit.sphere(g, 0.26, Vector3(lx, 2.8, 16.8), lantern, 1.0, 8)
	# Ghat archway sign
	for ax in [-4.5, 4.5]:
		kit.box_col(g, Vector3(0.7, 5.6, 0.7), Vector3(ax, 2.8, -1.0), sandstone, Vector3.ZERO, "GhatArchPillar")
	kit.box(g, Vector3(10.6, 1.1, 0.5), Vector3(0, 5.8, -1.0), sandstone)
	kit.label3d(g, "नदी घाट  •  RIVER GHAT", Vector3(0, 5.8, -1.28), Vector3(0, 180, 0), 76, 0.009, Color("#FFF4CE"))
	kit.label3d(g, "RIVER GHAT PROMENADE", Vector3(0, 5.8, -0.72), Vector3.ZERO, 70, 0.0082, Color("#FFF4CE"))

static func _build_transport_plaza(root: Node3D, kit: WorldKit, iw: IndianWorld) -> void:
	var p := kit.group(root, "TransportPlaza", Vector3(22.0, 0, -172.0))
	var concrete := kit.pbr_mat("concrete_weathered", Color("#A4A29B"), 0.9, 0.2, 0.85)
	var steel := kit.pbr_mat("brushed_metal", Color("#4D565E"), 0.48, 0.35, 0.65, 0.7)
	var yellow := kit.mat(Color("#EAB308"), 0.65, 0.0)
	var blue := kit.mat(Color("#1565C0"), 0.55, 0.15)
	var lamp := kit.glow(Color("#FFF1C1"), 1.3)
	iw.lamp_mats.append(lamp)
	# Paved concrete truck/coach yard
	kit.box(p, Vector3(58.0, 0.06, 26.0), Vector3(0, 0.03, 0), concrete)
	# Weighbridge gantry
	for gx in [-6.5, 6.5]:
		kit.box_col(p, Vector3(0.6, 5.8, 0.6), Vector3(gx, 2.9, -4.0), yellow, Vector3.ZERO, "GantryPillar")
	kit.box(p, Vector3(14.5, 1.3, 0.45), Vector3(0, 5.9, -4.0), blue)
	kit.label3d(p, "TRANSPORT NAGAR  •  ट्रांसपोर्ट नगर", Vector3(0, 5.9, -3.72), Vector3.ZERO, 72, 0.009, Color("#FFFFFF"))
	kit.label3d(p, "WEIGHBRIDGE & BUS BAY", Vector3(0, 5.9, -4.28), Vector3(0, 180, 0), 62, 0.0082, Color("#FFE08A"))
	# High-mast plaza floodlights
	for mx in [-24.0, 24.0]:
		kit.cyl(p, 0.22, 11.5, Vector3(mx, 5.75, 10.0), steel, Vector3.ZERO, 0.13, 8)
		kit.box(p, Vector3(2.4, 0.32, 0.6), Vector3(mx, 11.6, 10.0), lamp)
	# Two static logistics trucks in the bay
	for tx in [-16.0, 16.0]:
		var tr := kit.group(p, "PlazaTruck", Vector3(tx, 0, -9.5), 180.0 if tx > 0 else 0.0)
		kit.box_col(tr, Vector3(2.4, 2.2, 6.4), Vector3(0, 1.8, 1.2), kit.pbr_mat("painted_corrugated", Color("#D84315") if tx < 0 else Color("#2E7D32"), 0.55, 0.4, 0.7), Vector3.ZERO, "TruckCargo")
		kit.box(tr, Vector3(2.3, 1.9, 2.1), Vector3(0, 1.45, -2.9), yellow)
		for wz in [-2.6, 0.5, 3.0]:
			for wx in [-1.1, 1.1]:
				kit.cyl(tr, 0.48, 0.32, Vector3(wx, 0.48, wz), kit.mat(Color("#15181E"), 0.9), Vector3(0, 0, 90), 0.48, 10)

static func _build_hilltop_bypass(root: Node3D, kit: WorldKit, iw: IndianWorld) -> void:
	var h := kit.group(root, "HilltopBypass", Vector3(-198.0, 0, -148.0))
	var rock := kit.pbr_mat("mountain_rock", Color("#76756D"), 0.96, 0.22, 1.1)
	var stone := kit.pbr_mat("sandstone_carved", Color("#C2AE92"), 0.88, 0.3, 0.9)
	var rail := kit.mat(Color("#E5E7EB"), 0.5, 0.45)
	var orange := kit.mat(Color("#EA580C"), 0.6, 0.0)
	var lamp := kit.glow(Color("#FFDCA0"), 1.2)
	iw.lamp_mats.append(lamp)
	# Elevated scenic rocky terrace + safety barrier
	kit.box(h, Vector3(18.0, 0.55, 30.0), Vector3(-12.0, 0.27, 0.0), rock)
	for rz in range(-12, 13, 4):
		kit.box(h, Vector3(0.28, 0.95, 0.28), Vector3(-3.5, 0.95, float(rz)), rail)
	kit.box(h, Vector3(0.22, 0.2, 26.0), Vector3(-3.5, 1.35, 0.0), rail)
	# Chevron hairpin warning signs
	for cz in [-12.0, 0.0, 12.0]:
		kit.box(h, Vector3(0.18, 1.1, 1.1), Vector3(-19.5, 1.5, cz), orange)
		kit.label3d(h, ">>>", Vector3(-19.35, 1.5, cz), Vector3(0, 90, 0), 56, 0.009, Color("#FFFFFF"))
	# Viewpoint stone gazebo
	var gaz := kit.group(h, "ViewpointGazebo", Vector3(-13.5, 0.55, 0.0))
	for px in [-2.8, 2.8]:
		for pz in [-2.8, 2.8]:
			kit.cyl(gaz, 0.22, 3.2, Vector3(px, 1.6, pz), stone, Vector3.ZERO, 0.18, 8)
	kit.box(gaz, Vector3(6.8, 0.3, 6.8), Vector3(0, 3.3, 0), stone)
	kit.cyl(gaz, 3.9, 1.6, Vector3(0, 4.2, 0), kit.mat(Color("#B45309"), 0.78), Vector3.ZERO, 0.25, 8)
	kit.sphere(gaz, 0.24, Vector3(0, 3.0, 0), lamp, 1.0, 8)
	kit.label3d(gaz, "SUNSET VIEWPOINT\nपहाड़ी व्यूपॉइंट", Vector3(3.45, 2.8, 0), Vector3(0, 90, 0), 58, 0.0085, Color("#FFF3D0"), 6, Color("#111827"))

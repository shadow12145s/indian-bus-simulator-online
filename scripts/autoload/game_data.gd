extends Node
## Central game database: bus catalogue, routes, customisation options, upgrade curves
## and input map registration. Pure data + helper functions, no scene dependencies.

const GAME_TITLE := "INDIAN BUS SIMULATOR ONLINE"
const GAME_VERSION := "3.0.0"
const BUS_ORDER: Array[String] = ["ordinary", "mini", "deluxe", "school", "ac_seater", "sleeper", "electric", "volvo"]
const PART_ORDER: Array[String] = ["engine", "brakes", "suspension"]
const MAX_UPGRADE_LEVEL := 3
const MAX_PLAYERS := 20
const DEFAULT_PORT := 7777

const WEATHERS := {
	"sunny": {"name": "Sunny", "hindi": "धूप", "grip": 1.0, "fog": 0.0015, "rain": 0.0, "sun": 1.15, "desc": "Clear skies, ideal for highway cruising."},
	"cloudy": {"name": "Cloudy", "hindi": "बादल", "grip": 0.96, "fog": 0.0032, "rain": 0.0, "sun": 0.78, "desc": "Overcast skies, soft ambient light and cooler air."},
	"rain": {"name": "Rain", "hindi": "बारिश", "grip": 0.78, "fog": 0.007, "rain": 0.55, "sun": 0.65, "desc": "Wet roads, longer braking distance. Wipers on."},
	"heavy_rain": {"name": "Heavy Rain", "hindi": "भारी बारिश", "grip": 0.62, "fog": 0.014, "rain": 1.0, "sun": 0.45, "desc": "Monsoon downpour. Reduce speed and keep distance."},
	"fog": {"name": "Fog", "hindi": "कोहरा", "grip": 0.86, "fog": 0.055, "rain": 0.0, "sun": 0.55, "desc": "Thick winter fog. Use headlights and crawl carefully."},
}

const TIMES := {
	"sunrise": {"name": "Sunrise", "hindi": "सूर्योदय", "hour": 6.2},
	"morning": {"name": "Morning", "hindi": "सुबह", "hour": 7.5},
	"noon": {"name": "Afternoon", "hindi": "दोपहर", "hour": 13.0},
	"evening": {"name": "Evening", "hindi": "संध्या", "hour": 16.5},
	"sunset": {"name": "Sunset", "hindi": "शाम", "hour": 17.6},
	"night": {"name": "Night", "hindi": "रात", "hour": 21.5},
}

const BUSES := {
	"ordinary": {
		"id": "ordinary", "name": "Sarathi Ordinary", "hindi": "सारथी साधारण बस",
		"tagline": "The trusted backbone of Indian state transport.",
		"price": 0, "unlock_level": 1, "seats": 52,
		"length": 11.2, "width": 2.52, "height": 3.22,
		"wb_front": 3.65, "wb_rear": 3.35, "wheel_x": 1.16, "wheel_y": 0.52, "wheel_radius": 0.52,
		"mass": 12500.0, "max_torque": 1050.0, "peak_rpm": 1400.0, "idle_rpm": 600.0, "redline_rpm": 2400.0,
		"gearbox": "manual", "gears": [5.6, 3.2, 1.95, 1.3, 1.0], "reverse_ratio": 5.2, "final_drive": 4.4,
		"top_speed_kph": 88.0, "max_steer_deg": 35.0, "brake_force": 62000.0,
		"suspension_stiffness": 22.0, "suspension_damping": 0.38, "suspension_travel": 0.2,
		"drag_area": 7.2, "engine_type": "diesel", "default_paint": "#D7261E", "default_accent": "#F5E6C8",
		"style": "ordinary", "ac": false, "roof_rack": true, "horn": "dual",
	},
	"mini": {
		"id": "mini", "name": "Chhota Metro", "hindi": "छोटा मेट्रो मिनी बस",
		"tagline": "Nimble city shuttle for crowded lanes.",
		"price": 150000, "unlock_level": 1, "seats": 22,
		"length": 8.4, "width": 2.35, "height": 2.95,
		"wb_front": 2.95, "wb_rear": 2.45, "wheel_x": 1.08, "wheel_y": 0.48, "wheel_radius": 0.48,
		"mass": 7800.0, "max_torque": 620.0, "peak_rpm": 1500.0, "idle_rpm": 620.0, "redline_rpm": 2600.0,
		"gearbox": "manual", "gears": [5.2, 3.0, 1.8, 1.2, 0.9], "reverse_ratio": 4.9, "final_drive": 4.3,
		"top_speed_kph": 95.0, "max_steer_deg": 40.0, "brake_force": 43000.0,
		"suspension_stiffness": 24.0, "suspension_damping": 0.36, "suspension_travel": 0.2,
		"drag_area": 5.4, "engine_type": "diesel", "default_paint": "#1565C0", "default_accent": "#F4F6F8",
		"style": "mini", "ac": false, "roof_rack": false, "horn": "dual",
	},
	"deluxe": {
		"id": "deluxe", "name": "Rajdhani Deluxe", "hindi": "राजधानी डीलक्स",
		"tagline": "Long-haul comfort with muscular torque.",
		"price": 185000, "unlock_level": 2, "seats": 45,
		"length": 11.4, "width": 2.52, "height": 3.28,
		"wb_front": 3.72, "wb_rear": 3.42, "wheel_x": 1.16, "wheel_y": 0.53, "wheel_radius": 0.53,
		"mass": 13000.0, "max_torque": 1180.0, "peak_rpm": 1350.0, "idle_rpm": 600.0, "redline_rpm": 2400.0,
		"gearbox": "manual", "gears": [6.1, 3.4, 2.05, 1.35, 1.0, 0.78], "reverse_ratio": 5.4, "final_drive": 4.1,
		"top_speed_kph": 105.0, "max_steer_deg": 34.0, "brake_force": 68000.0,
		"suspension_stiffness": 26.0, "suspension_damping": 0.4, "suspension_travel": 0.2,
		"drag_area": 7.4, "engine_type": "diesel", "default_paint": "#0D47A1", "default_accent": "#F7F9FC",
		"style": "deluxe", "ac": true, "roof_rack": false, "horn": "air",
	},
	"school": {
		"id": "school", "name": "Vidya School Bus", "hindi": "विद्या स्कूल बस",
		"tagline": "Every child home safe. Governed for discipline.",
		"price": 240000, "unlock_level": 2, "seats": 44,
		"length": 9.6, "width": 2.42, "height": 3.05,
		"wb_front": 3.1, "wb_rear": 2.85, "wheel_x": 1.12, "wheel_y": 0.5, "wheel_radius": 0.5,
		"mass": 11000.0, "max_torque": 900.0, "peak_rpm": 1400.0, "idle_rpm": 620.0, "redline_rpm": 2400.0,
		"gearbox": "manual", "gears": [5.4, 3.1, 1.9, 1.3, 1.0], "reverse_ratio": 5.0, "final_drive": 4.25,
		"top_speed_kph": 80.0, "max_steer_deg": 37.0, "brake_force": 60000.0,
		"suspension_stiffness": 23.0, "suspension_damping": 0.4, "suspension_travel": 0.2,
		"drag_area": 6.2, "engine_type": "diesel", "default_paint": "#FFC107", "default_accent": "#151515",
		"style": "school", "ac": false, "roof_rack": false, "horn": "musical",
	},
	"ac_seater": {
		"id": "ac_seater", "name": "Sugam AC Seater", "hindi": "सुगम एसी सीटर",
		"tagline": "Cool cabins, smooth automatic shifts.",
		"price": 360000, "unlock_level": 3, "seats": 47,
		"length": 11.5, "width": 2.52, "height": 3.3,
		"wb_front": 3.75, "wb_rear": 3.45, "wheel_x": 1.16, "wheel_y": 0.53, "wheel_radius": 0.53,
		"mass": 13400.0, "max_torque": 1220.0, "peak_rpm": 1300.0, "idle_rpm": 600.0, "redline_rpm": 2400.0,
		"gearbox": "automatic", "gears": [3.6, 2.1, 1.45, 1.05, 0.82, 0.65], "reverse_ratio": 4.0, "final_drive": 4.0,
		"top_speed_kph": 110.0, "max_steer_deg": 34.0, "brake_force": 72000.0,
		"suspension_stiffness": 27.0, "suspension_damping": 0.42, "suspension_travel": 0.2,
		"drag_area": 7.5, "engine_type": "diesel", "default_paint": "#00897B", "default_accent": "#E0F2F1",
		"style": "ac", "ac": true, "roof_rack": false, "horn": "air",
	},
	"sleeper": {
		"id": "sleeper", "name": "Raatrani Sleeper", "hindi": "रात्राणी स्लीपर",
		"tagline": "Overnight berths for long highway dreams.",
		"price": 410000, "unlock_level": 4, "seats": 36,
		"length": 12.0, "width": 2.54, "height": 3.48,
		"wb_front": 3.9, "wb_rear": 3.55, "wheel_x": 1.17, "wheel_y": 0.54, "wheel_radius": 0.54,
		"mass": 14500.0, "max_torque": 1320.0, "peak_rpm": 1250.0, "idle_rpm": 580.0, "redline_rpm": 2350.0,
		"gearbox": "manual", "gears": [6.3, 3.5, 2.1, 1.4, 1.0, 0.76], "reverse_ratio": 5.5, "final_drive": 4.05,
		"top_speed_kph": 100.0, "max_steer_deg": 33.0, "brake_force": 76000.0,
		"suspension_stiffness": 20.0, "suspension_damping": 0.34, "suspension_travel": 0.22,
		"drag_area": 8.4, "engine_type": "diesel", "default_paint": "#6A1B9A", "default_accent": "#FFD54F",
		"style": "sleeper", "ac": true, "roof_rack": false, "horn": "air",
	},
	"electric": {
		"id": "electric", "name": "Vidyut Electric", "hindi": "विद्युत इलेक्ट्रिक बस",
		"tagline": "Silent torque, zero tailpipe. The future is here.",
		"price": 480000, "unlock_level": 5, "seats": 40,
		"length": 11.4, "width": 2.52, "height": 3.3,
		"wb_front": 3.74, "wb_rear": 3.44, "wheel_x": 1.16, "wheel_y": 0.53, "wheel_radius": 0.53,
		"mass": 14200.0, "max_torque": 2200.0, "peak_rpm": 600.0, "idle_rpm": 0.0, "redline_rpm": 4500.0,
		"gearbox": "automatic", "gears": [2.4, 1.0], "reverse_ratio": 2.2, "final_drive": 5.2,
		"top_speed_kph": 90.0, "max_steer_deg": 36.0, "brake_force": 78000.0,
		"suspension_stiffness": 27.0, "suspension_damping": 0.42, "suspension_travel": 0.2,
		"drag_area": 7.0, "engine_type": "electric", "default_paint": "#00A86B", "default_accent": "#F1FFF8",
		"style": "electric", "ac": true, "roof_rack": false, "horn": "electric",
	},
	"volvo": {
		"id": "volvo", "name": "Samrat Luxury Coach", "hindi": "सम्राट लक्ज़री कोच",
		"tagline": "Flagship intercity coach. 120 km/h poise.",
		"price": 520000, "unlock_level": 6, "seats": 41,
		"length": 12.2, "width": 2.55, "height": 3.55,
		"wb_front": 3.95, "wb_rear": 3.6, "wheel_x": 1.17, "wheel_y": 0.54, "wheel_radius": 0.54,
		"mass": 15200.0, "max_torque": 1650.0, "peak_rpm": 1200.0, "idle_rpm": 560.0, "redline_rpm": 2300.0,
		"gearbox": "automatic", "gears": [3.4, 1.95, 1.3, 0.95, 0.74, 0.58], "reverse_ratio": 3.8, "final_drive": 3.85,
		"top_speed_kph": 120.0, "max_steer_deg": 36.0, "brake_force": 85000.0,
		"suspension_stiffness": 32.0, "suspension_damping": 0.46, "suspension_travel": 0.19,
		"drag_area": 7.6, "engine_type": "diesel", "default_paint": "#B71C1C", "default_accent": "#F5F5F5",
		"style": "volvo", "ac": true, "roof_rack": false, "horn": "air",
	},
}

const ROUTES := {
	"city_express": {
		"id": "city_express", "name": "City Express", "hindi": "सिटी एक्सप्रेस",
		"desc": "City Bus Stand → Railway Station → Village Chaupal → Forest Range. A perfect first shift.",
		"stops": ["city_stand", "railway", "village", "forest"],
		"reward": 22000, "base_fare": 120, "required_level": 1, "time_limit": 0,
		"recommended_bus": "ordinary", "difficulty": "Easy",
	},
	"school_trip": {
		"id": "school_trip", "name": "School Morning Trip", "hindi": "स्कूल की सुबह",
		"desc": "City Bus Stand → Railway Station → Village Chaupal. Gentle driving keeps satisfaction high.",
		"stops": ["city_stand", "railway", "village"],
		"reward": 18000, "base_fare": 70, "required_level": 1, "time_limit": 0,
		"recommended_bus": "school", "difficulty": "Easy",
	},
	"village_link": {
		"id": "village_link", "name": "Village Link", "hindi": "ग्राम लिंक",
		"desc": "Railway Station → Highway Dhaba → Village → Forest → City Bus Stand.",
		"stops": ["railway", "dhaba", "village", "forest", "city_stand"],
		"reward": 26000, "base_fare": 95, "required_level": 1, "time_limit": 0,
		"recommended_bus": "mini", "difficulty": "Medium",
	},
	"highway_king": {
		"id": "highway_king", "name": "Highway King", "hindi": "हाईवे किंग",
		"desc": "Full NH-48 loop with five stops. Includes the flyover, toll plaza and forest stretch.",
		"stops": ["city_stand", "railway", "dhaba", "village", "forest"],
		"reward": 34000, "base_fare": 150, "required_level": 2, "time_limit": 0,
		"recommended_bus": "deluxe", "difficulty": "Medium",
	},
	"night_sleeper": {
		"id": "night_sleeper", "name": "Night Sleeper Run", "hindi": "नाइट स्लीपर रन",
		"desc": "An evening premium run from Railway Station to City Bus Stand via all highway stops.",
		"stops": ["railway", "dhaba", "village", "forest", "city_stand"],
		"reward": 42000, "base_fare": 190, "required_level": 4, "time_limit": 0,
		"recommended_bus": "sleeper", "difficulty": "Challenging",
	},
	"river_ghat_shuttle": {
		"id": "river_ghat_shuttle", "name": "River Ghat Shuttle", "hindi": "नदी घाट शटल",
		"desc": "Village Chaupal → River Ghat → Highway Dhaba → Transport Plaza. Breezy lakeside cruise.",
		"stops": ["village", "ghat", "dhaba", "plaza"],
		"reward": 29000, "base_fare": 135, "required_level": 2, "time_limit": 0,
		"recommended_bus": "ac_seater", "difficulty": "Medium",
	},
	"hilltop_express": {
		"id": "hilltop_express", "name": "Hilltop Express", "hindi": "हिलटॉप एक्सप्रेस",
		"desc": "City Bus Stand → Hilltop Bypass → Railway Station → Transport Plaza.",
		"stops": ["city_stand", "hilltop", "railway", "plaza"],
		"reward": 38000, "base_fare": 165, "required_level": 3, "time_limit": 0,
		"recommended_bus": "electric", "difficulty": "Medium",
	},
	"grand_bharat_tour": {
		"id": "grand_bharat_tour", "name": "Grand Bharat Tour", "hindi": "ग्रैंड भारत टूर",
		"desc": "All 8 major stops around NH-48: City, Hilltop, Railway, Plaza, Dhaba, Ghat, Village & Forest.",
		"stops": ["city_stand", "hilltop", "railway", "plaza", "dhaba", "ghat", "village", "forest"],
		"reward": 68000, "base_fare": 240, "required_level": 5, "time_limit": 0,
		"recommended_bus": "volvo", "difficulty": "Challenging",
	},
}

const UPGRADE_EFFECTS := {
	"engine": {"torque": [1.0, 1.12, 1.25, 1.4], "top_speed": [1.0, 1.02, 1.04, 1.06]},
	"brakes": {"force": [1.0, 1.12, 1.25, 1.4]},
	"suspension": {"stiffness": [1.0, 1.08, 1.16, 1.25], "damping": [1.0, 1.05, 1.1, 1.16]},
}
const UPGRADE_COSTS := [35000, 65000, 110000]
const UPGRADE_NAMES := {"engine": "Engine & Turbo", "brakes": "Brake System", "suspension": "Suspension"}

const PAINT_SWATCHES := [
	{"name": "Kesari Red", "color": "#D7261E"}, {"name": "Royal Blue", "color": "#0D47A1"},
	{"name": "Emerald", "color": "#00897B"}, {"name": "Marigold", "color": "#FFC107"},
	{"name": "Pearl White", "color": "#ECEFF1"}, {"name": "Midnight", "color": "#151B2E"},
	{"name": "Sleeper Purple", "color": "#6A1B9A"}, {"name": "Electric Green", "color": "#00A86B"},
	{"name": "Sunset Orange", "color": "#F4511E"}, {"name": "Desert Beige", "color": "#C8A97E"},
]
const ACCENT_SWATCHES := [
	{"name": "Ivory", "color": "#F5F0E1"}, {"name": "Jet Black", "color": "#141414"},
	{"name": "Gold", "color": "#FFD54F"}, {"name": "Silver", "color": "#CFD8DC"},
	{"name": "Rust", "color": "#BF360C"}, {"name": "Sky", "color": "#81D4FA"},
]
const INTERIORS := {
	"slate": {"name": "Slate Grey", "color": "#4B5563", "trim": "#1F2937"},
	"maroon": {"name": "Maroon Royale", "color": "#7B1E3A", "trim": "#2A0F1C"},
	"cream": {"name": "Cream Classic", "color": "#D8C7A3", "trim": "#5B4636"},
	"teal": {"name": "Teal Breeze", "color": "#0F766E", "trim": "#123B38"},
	"royal": {"name": "Royal Blue", "color": "#1E3A8A", "trim": "#111B3A"},
}
const WHEELS := {
	"steel": {"name": "Steel Hub", "color": "#9AA3AD", "metal": 0.65},
	"alloy": {"name": "Alloy", "color": "#D7DEE6", "metal": 0.9},
	"chrome": {"name": "Chrome", "color": "#F4F7FA", "metal": 1.0},
	"black": {"name": "Blackout", "color": "#1B1E24", "metal": 0.45},
}
const HEADLIGHTS := {
	"halogen": {"name": "Halogen", "color": "#FFE2A8", "energy": 2.8, "range": 34.0},
	"projector": {"name": "Projector", "color": "#F4F7FF", "energy": 3.6, "range": 40.0},
	"led": {"name": "LED Matrix", "color": "#EAF6FF", "energy": 4.4, "range": 48.0},
}
const HORNS := {
	"dual": {"name": "Dual Tone", "hz": [415.0, 523.0], "desc": "Classic Indian dual horn."},
	"air": {"name": "Air Horn", "hz": [285.0, 357.0], "desc": "Deep highway air horn."},
	"musical": {"name": "Melodic Multi", "hz": [440.0, 554.0, 659.0], "desc": "Cheerful multi-tone horn."},
	"electric": {"name": "Electric Chirp", "hz": [640.0, 850.0], "desc": "Soft electric bus horn."},
}
const DASHBOARDS := {
	"classic": {"name": "Classic Analog", "color": "#1C1F26"},
	"digital": {"name": "Digital Blue", "color": "#0E2A47"},
	"wood": {"name": "Wood Trim", "color": "#4A2C1A"},
}
const DECORATIONS := {
	"none": {"name": "Clean", "desc": "Factory finish, no extras."},
	"garland": {"name": "Marigold Garland", "desc": "Fresh phool-mala across the windshield."},
	"tricolour": {"name": "Tricolour Flags", "desc": "Small flags on both mirrors."},
	"namaste": {"name": "Namaste Board", "desc": "Hand-painted 'Namaste' on the visor."},
}

func _ready() -> void:
	_setup_input_map()

func _setup_input_map() -> void:
	var bindings := {
		"accelerate": [KEY_W, KEY_UP],
		"brake": [KEY_S, KEY_DOWN],
		"steer_left": [KEY_A, KEY_LEFT],
		"steer_right": [KEY_D, KEY_RIGHT],
		"handbrake": [KEY_SPACE],
		"horn": [KEY_H],
		"gear_up": [KEY_E],
		"gear_down": [KEY_Q],
		"reverse_toggle": [KEY_R],
		"gear_mode": [KEY_M],
		"toggle_doors": [KEY_F],
		"headlights": [KEY_L],
		"indicators": [KEY_T],
		"hazard_lights": [KEY_Y],
		"camera_next": [KEY_V],
		"wipers": [KEY_P],
		"ignition": [KEY_I],
		"chat": [KEY_ENTER],
		"pause_game": [KEY_ESCAPE],
	}
	for action in bindings:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		for key in bindings[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)

func get_bus(id: String) -> Dictionary:
	return BUSES.get(id, BUSES["ordinary"])

func get_route(id: String) -> Dictionary:
	return ROUTES.get(id, ROUTES["city_express"])

func route_ids() -> Array:
	return ROUTES.keys()

func default_upgrades() -> Dictionary:
	return {"engine": 0, "brakes": 0, "suspension": 0}

func default_custom(bus_id: String) -> Dictionary:
	var spec := get_bus(bus_id)
	return {
		"paint": spec["default_paint"], "accent": spec["default_accent"], "interior": "slate",
		"wheels": "steel", "headlights": "halogen", "horn": "dual", "dashboard": "classic",
		"decoration": "none", "plate": "DL 01 AB 4821", "company": "Bharat Yatra",
		"route_board": "CITY EXPRESS",
	}

func get_stats(bus_id: String, upgrades: Dictionary = {}) -> Dictionary:
	## Returns effective performance numbers after upgrades.
	var spec := get_bus(bus_id)
	var e: int = clampi(int(upgrades.get("engine", 0)), 0, MAX_UPGRADE_LEVEL)
	var b: int = clampi(int(upgrades.get("brakes", 0)), 0, MAX_UPGRADE_LEVEL)
	var s: int = clampi(int(upgrades.get("suspension", 0)), 0, MAX_UPGRADE_LEVEL)
	var out := spec.duplicate(true)
	out["max_torque"] = float(spec["max_torque"]) * float(UPGRADE_EFFECTS["engine"]["torque"][e])
	out["top_speed_kph"] = float(spec["top_speed_kph"]) * float(UPGRADE_EFFECTS["engine"]["top_speed"][e])
	out["brake_force"] = float(spec["brake_force"]) * float(UPGRADE_EFFECTS["brakes"]["force"][b])
	out["suspension_stiffness"] = float(spec["suspension_stiffness"]) * float(UPGRADE_EFFECTS["suspension"]["stiffness"][s])
	out["suspension_damping"] = float(spec["suspension_damping"]) * float(UPGRADE_EFFECTS["suspension"]["damping"][s])
	out["upgrades"] = {"engine": e, "brakes": b, "suspension": s}
	return out

func next_upgrade_cost(part: String, current_level: int) -> int:
	if current_level >= MAX_UPGRADE_LEVEL:
		return -1
	var idx: int = clampi(current_level, 0, UPGRADE_COSTS.size() - 1)
	var base: int = int(UPGRADE_COSTS[idx])
	match part:
		"brakes":
			return int(round(base * 0.85 / 1000.0) * 1000)
		"suspension":
			return int(round(base * 0.9 / 1000.0) * 1000)
		_:
			return base

func xp_for_level(level: int) -> int:
	## Cumulative XP needed to reach `level` (level 1 = 0 XP).
	var l: int = maxi(level, 1) - 1
	return int(l * 1500 + l * l * 350)

func level_for_xp(xp: int) -> int:
	var lvl := 1
	while lvl < 50 and xp >= xp_for_level(lvl + 1):
		lvl += 1
	return lvl

func format_money(amount: int) -> String:
	## Indian numbering: ₹1,23,456
	var neg := amount < 0
	var s := str(absi(amount))
	var out := ""
	if s.length() <= 3:
		out = s
	else:
		out = s.substr(s.length() - 3)
		var rest := s.substr(0, s.length() - 3)
		while rest.length() > 2:
			out = rest.substr(rest.length() - 2) + "," + out
			rest = rest.substr(0, rest.length() - 2)
		if rest.length() > 0:
			out = rest + "," + out
	return ("-₹" if neg else "₹") + out

func clean_text(raw: String, max_len: int = 20) -> String:
	## Strip markup, control characters and angle brackets from user-facing custom text.
	var s := raw.strip_edges()
	for bad in ["[", "]", "{", "}", "<", ">", "\\", "\"", "\n", "\r", "\t"]:
		s = s.replace(bad, "")
	while s.find("  ") != -1:
		s = s.replace("  ", " ")
	if s.length() > max_len:
		s = s.substr(0, max_len).strip_edges()
	return s

func difficulty_color(diff: String) -> Color:
	match diff:
		"Easy": return Color("#34D399")
		"Medium": return Color("#FBBF24")
		_ : return Color("#FB7185")

func _to_color(hex: String, fallback: Color = Color.WHITE) -> Color:
	if hex.is_valid_html_color():
		return Color(hex)
	return fallback

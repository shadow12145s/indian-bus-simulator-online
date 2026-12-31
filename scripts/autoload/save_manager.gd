extends Node
## Persistent career profile, garage, upgrades, customization and driver payroll.

signal profile_changed
signal money_changed(delta: int)
signal leveled_up(new_level: int)
signal driver_income_collected(amount: int)

const SAVE_PATH := "user://profile.json"
const PROFILE_VERSION := 1
const HIRE_COST := 30000
const DRIVER_INCOME_PER_SEC := 1400.0 / 60.0
const MAX_PENDING_INCOME := 250000.0
const MAX_OFFLINE_SECONDS := 4.0 * 3600.0
const DRIVER_NAMES := ["Gurpreet Singh", "Ramesh Yadav", "Suresh Patil", "Mohan Lal", "Dinesh Kumar", "Prakash Rao", "Imran Khan", "Babulal Gurjar", "Vijay Thakur", "Santosh Kamble"]
const DEFAULT_PLATE := "DL 01 AB 4821"

var profile: Dictionary = {}
var _dirty_save_timer := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_profile()

func default_profile() -> Dictionary:
	var custom := GameData.default_custom("ordinary")
	custom["company"] = "Bharat Yatra"
	return {
		"version": PROFILE_VERSION,
		"player_name": "Driver",
		"company_name": "Bharat Yatra Travels",
		"money": 35000,
		"xp": 0,
		"selected_bus": "ordinary",
		"owned_buses": {
			"ordinary": {"upgrades": GameData.default_upgrades(), "custom": custom},
		},
		"routes_completed": {},
		"stats": {"trips": 0, "distance_km": 0.0, "passengers": 0, "earnings": 0, "perfect_stops": 0, "collisions": 0, "fares": 0},
		"drivers": [],
		"pending_income": 0.0,
		"created_unix": int(Time.get_unix_time_from_system()),
		"last_seen_unix": int(Time.get_unix_time_from_system()),
	}

func load_profile() -> void:
	profile = default_profile()
	if FileAccess.file_exists(SAVE_PATH):
		var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
		if f != null:
			var txt := f.get_as_text()
			var parsed: Variant = JSON.parse_string(txt)
			if parsed is Dictionary:
				_merge_loaded(parsed)
	_apply_offline_income()
	profile["last_seen_unix"] = int(Time.get_unix_time_from_system())

func _merge_loaded(loaded: Dictionary) -> void:
	var base := default_profile()
	for key in base:
		if loaded.has(key):
			if key == "owned_buses" and loaded[key] is Dictionary:
				_merge_buses(loaded[key])
			elif key == "stats" and loaded[key] is Dictionary:
				for sk in base["stats"]:
					if loaded[key].has(sk):
						base["stats"][sk] = loaded[key][sk]
			else:
				base[key] = loaded[key]
	base["money"] = int(base.get("money", 35000))
	base["xp"] = int(base.get("xp", 0))
	base["pending_income"] = float(base.get("pending_income", 0.0))
	if not base["owned_buses"].has("ordinary"):
		base["owned_buses"]["ordinary"] = {"upgrades": GameData.default_upgrades(), "custom": GameData.default_custom("ordinary")}
	if not base["owned_buses"].has(str(base.get("selected_bus", "ordinary"))):
		base["selected_bus"] = "ordinary"
	profile = base

func _merge_buses(saved: Dictionary) -> void:
	# Handled in _merge_loaded after base is created via a temporary holder.
	_loaded_buses = {}
	for bus_id in saved:
		if not GameData.BUSES.has(bus_id) or not (saved[bus_id] is Dictionary):
			continue
		var src: Dictionary = saved[bus_id]
		var entry := {"upgrades": GameData.default_upgrades(), "custom": GameData.default_custom(bus_id)}
		if src.get("upgrades") is Dictionary:
			for part in GameData.PART_ORDER:
				entry["upgrades"][part] = clampi(int(src["upgrades"].get(part, 0)), 0, GameData.MAX_UPGRADE_LEVEL)
		if src.get("custom") is Dictionary:
			for ck in entry["custom"]:
				if src["custom"].has(ck):
					entry["custom"][ck] = str(src["custom"][ck])
		_loaded_buses[bus_id] = entry

var _loaded_buses: Dictionary = {}

func _apply_offline_income() -> void:
	# _loaded_buses flow: if load used it, fold it in.
	if not _loaded_buses.is_empty():
		profile["owned_buses"] = _loaded_buses.duplicate(true)
		_loaded_buses = {}
	var drivers: Array = profile.get("drivers", [])
	if drivers.is_empty():
		return
	var last := int(profile.get("last_seen_unix", Time.get_unix_time_from_system()))
	var now := int(Time.get_unix_time_from_system())
	var offline: float = clampf(float(now - last), 0.0, MAX_OFFLINE_SECONDS)
	profile["pending_income"] = minf(MAX_PENDING_INCOME, float(profile.get("pending_income", 0.0)) + offline * DRIVER_INCOME_PER_SEC * drivers.size())

func save_profile() -> void:
	profile["last_seen_unix"] = int(Time.get_unix_time_from_system())
	if not _loaded_buses.is_empty():
		profile["owned_buses"] = _loaded_buses.duplicate(true)
		_loaded_buses = {}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(profile, "\t"))
	_dirty_save_timer = 0.0

func reset_profile() -> void:
	profile = default_profile()
	save_profile()
	profile_changed.emit()
	money_changed.emit(0)

func _notify_changed() -> void:
	save_profile()
	profile_changed.emit()

func _process(delta: float) -> void:
	var drivers: Array = profile.get("drivers", [])
	if not drivers.is_empty() and _loaded_buses.is_empty():
		profile["pending_income"] = minf(MAX_PENDING_INCOME, float(profile.get("pending_income", 0.0)) + DRIVER_INCOME_PER_SEC * float(drivers.size()) * delta)
		_dirty_save_timer += delta
		if _dirty_save_timer > 30.0:
			save_profile()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		save_profile()

# ---------------------------------------------------------------------------
# Identity + progression
# ---------------------------------------------------------------------------

func player_name() -> String:
	return str(profile.get("player_name", "Driver"))

func set_identity(new_name: String, new_company: String) -> void:
	var nm := GameData.clean_text(new_name, 18)
	var cp := GameData.clean_text(new_company, 24)
	if nm.length() >= 2:
		profile["player_name"] = nm
	if cp.length() >= 2:
		profile["company_name"] = cp
	_notify_changed()

func get_bus_condition(bus_id: String) -> float:
	var owned: Dictionary = profile.get("owned_buses", {})
	if not owned.has(bus_id):
		return 100.0
	return clampf(float(owned[bus_id].get("condition", 100.0)), 0.0, 100.0)

func set_bus_condition(bus_id: String, value: float) -> void:
	var owned: Dictionary = profile.get("owned_buses", {})
	if not owned.has(bus_id):
		return
	owned[bus_id]["condition"] = clampf(value, 10.0, 100.0)
	_notify_changed()

func repair_cost(bus_id: String) -> int:
	var wear := 100.0 - get_bus_condition(bus_id)
	return int(round(wear * 120.0))

func repair_bus(bus_id: String) -> Dictionary:
	var cost := repair_cost(bus_id)
	if cost <= 0:
		return {"ok": false, "reason": "Bus is already in top condition."}
	if not spend(cost):
		return {"ok": false, "reason": "Not enough money for repairs."}
	set_bus_condition(bus_id, 100.0)
	return {"ok": true, "cost": cost}

func get_money() -> int:
	return int(profile.get("money", 0))

func get_xp() -> int:
	return int(profile.get("xp", 0))

func get_level() -> int:
	return GameData.level_for_xp(get_xp())

func xp_progress() -> Dictionary:
	var lvl := get_level()
	var cur_floor := GameData.xp_for_level(lvl)
	var next_floor := GameData.xp_for_level(lvl + 1)
	var span: int = maxi(1, next_floor - cur_floor)
	var into: int = clampi(get_xp() - cur_floor, 0, span)
	return {"level": lvl, "into": into, "needed": span, "ratio": float(into) / float(span), "current_floor": cur_floor, "next_floor": next_floor}

func add_money(amount: int, _reason: String = "") -> void:
	profile["money"] = int(profile.get("money", 0)) + amount
	money_changed.emit(amount)
	_notify_changed()

func spend(amount: int) -> bool:
	if amount < 0:
		return false
	if get_money() < amount:
		return false
	profile["money"] = get_money() - amount
	money_changed.emit(-amount)
	_notify_changed()
	return true

func add_xp(amount: int) -> bool:
	## Returns true if the player leveled up.
	var before := get_level()
	profile["xp"] = maxi(0, get_xp() + amount)
	var after := get_level()
	if after > before:
		leveled_up.emit(after)
	_notify_changed()
	return after > before

# ---------------------------------------------------------------------------
# Garage
# ---------------------------------------------------------------------------

func owns_bus(bus_id: String) -> bool:
	return profile.get("owned_buses", {}).has(bus_id)

func selected_bus_id() -> String:
	var sel := str(profile.get("selected_bus", "ordinary"))
	if not owns_bus(sel):
		sel = "ordinary"
	return sel

func selected_bus_spec() -> Dictionary:
	return GameData.get_bus(selected_bus_id())

func bus_entry(bus_id: String) -> Dictionary:
	return profile.get("owned_buses", {}).get(bus_id, {})

func bus_entry_or_default(bus_id: String) -> Dictionary:
	if owns_bus(bus_id):
		return _ensure_entry(bus_id)
	return {"upgrades": GameData.default_upgrades(), "custom": GameData.default_custom(bus_id)}

func _ensure_entry(bus_id: String) -> Dictionary:
	if not profile.has("owned_buses"):
		profile["owned_buses"] = {}
	if not profile["owned_buses"].has(bus_id):
		profile["owned_buses"][bus_id] = {"upgrades": GameData.default_upgrades(), "custom": GameData.default_custom(bus_id)}
	var entry: Dictionary = profile["owned_buses"][bus_id]
	if not (entry.get("upgrades") is Dictionary):
		entry["upgrades"] = GameData.default_upgrades()
	if not (entry.get("custom") is Dictionary):
		entry["custom"] = GameData.default_custom(bus_id)
	for part in GameData.PART_ORDER:
		if not entry["upgrades"].has(part):
			entry["upgrades"][part] = 0
	var defaults := GameData.default_custom(bus_id)
	for ck in defaults:
		if not entry["custom"].has(ck):
			entry["custom"][ck] = defaults[ck]
	# Company defaults to the player's company unless explicitly customised.
	if str(entry["custom"].get("company", "")) == "Bharat Yatra" and str(profile.get("company_name", "")).length() >= 2:
		var short_company := str(profile["company_name"]).split(" ")[0]
		entry["custom"]["company"] = short_company
	return entry

func get_upgrades(bus_id: String = "") -> Dictionary:
	var id := bus_id if bus_id != "" else selected_bus_id()
	return bus_entry_or_default(id)["upgrades"].duplicate(true)

func get_custom(bus_id: String = "") -> Dictionary:
	var id := bus_id if bus_id != "" else selected_bus_id()
	return bus_entry_or_default(id)["custom"].duplicate(true)

func buy_bus(bus_id: String) -> Dictionary:
	## Returns {ok, reason}. Bus must exist, not be owned, meet level and afford price.
	if not GameData.BUSES.has(bus_id):
		return {"ok": false, "reason": "Unknown bus model."}
	if owns_bus(bus_id):
		return {"ok": false, "reason": "You already own this bus."}
	var spec: Dictionary = GameData.get_bus(bus_id)
	if get_level() < int(spec["unlock_level"]):
		return {"ok": false, "reason": "Reach Level %d to unlock this bus." % int(spec["unlock_level"])}
	var price: int = int(spec["price"])
	if get_money() < price:
		return {"ok": false, "reason": "Not enough money. You need %s more." % GameData.format_money(price - get_money())}
	profile["money"] = get_money() - price
	_ensure_entry(bus_id)
	profile["selected_bus"] = bus_id
	money_changed.emit(-price)
	_notify_changed()
	return {"ok": true, "reason": "Purchased %s!" % spec["name"]}

func select_bus(bus_id: String) -> bool:
	if not owns_bus(bus_id):
		return false
	profile["selected_bus"] = bus_id
	_notify_changed()
	return true

func upgrade_cost(bus_id: String, part: String) -> int:
	if not GameData.PART_ORDER.has(part):
		return -1
	var lvl := int(get_upgrades(bus_id).get(part, 0))
	return GameData.next_upgrade_cost(part, lvl)

func upgrade_bus(bus_id: String, part: String) -> Dictionary:
	if not owns_bus(bus_id):
		return {"ok": false, "reason": "Buy this bus first."}
	if not GameData.PART_ORDER.has(part):
		return {"ok": false, "reason": "Unknown upgrade."}
	var entry := _ensure_entry(bus_id)
	var lvl := int(entry["upgrades"].get(part, 0))
	if lvl >= GameData.MAX_UPGRADE_LEVEL:
		return {"ok": false, "reason": "Already at maximum level."}
	var cost := GameData.next_upgrade_cost(part, lvl)
	if get_money() < cost:
		return {"ok": false, "reason": "Not enough money. You need %s more." % GameData.format_money(cost - get_money())}
	profile["money"] = get_money() - cost
	entry["upgrades"][part] = lvl + 1
	money_changed.emit(-cost)
	_notify_changed()
	return {"ok": true, "reason": "%s upgraded to Level %d!" % [GameData.UPGRADE_NAMES[part], lvl + 1]}

func set_custom(bus_id: String, key: String, value: String) -> bool:
	if not owns_bus(bus_id):
		return false
	var entry := _ensure_entry(bus_id)
	var clean := value
	match key:
		"paint", "accent":
			if not clean.is_valid_html_color():
				return false
		"interior":
			if not GameData.INTERIORS.has(clean): return false
		"wheels":
			if not GameData.WHEELS.has(clean): return false
		"headlights":
			if not GameData.HEADLIGHTS.has(clean): return false
		"horn":
			if not GameData.HORNS.has(clean): return false
		"dashboard":
			if not GameData.DASHBOARDS.has(clean): return false
		"decoration":
			if not GameData.DECORATIONS.has(clean): return false
		"plate":
			clean = GameData.clean_text(clean.to_upper(), 14)
			if clean.length() < 4: return false
		"company":
			clean = GameData.clean_text(clean, 18)
			if clean.length() < 2: return false
		"route_board":
			clean = GameData.clean_text(clean.to_upper(), 20)
			if clean.length() < 2: return false
		_:
			return false
	entry["custom"][key] = clean
	_notify_changed()
	return true

# ---------------------------------------------------------------------------
# Routes, rewards, XP
# ---------------------------------------------------------------------------

func record_route(result: Dictionary) -> Dictionary:
	## Applies route completion rewards. Returns {money, xp, leveled_up, new_level}.
	var total: int = int(result.get("reward_total", 0))
	var xp_gain: int = int(result.get("xp", 250))
	var prev_level := get_level()
	profile["money"] = get_money() + total
	profile["xp"] = get_xp() + xp_gain
	var stats: Dictionary = profile["stats"]
	stats["trips"] = int(stats.get("trips", 0)) + 1
	stats["distance_km"] = float(stats.get("distance_km", 0.0)) + float(result.get("distance_km", 0.0))
	stats["passengers"] = int(stats.get("passengers", 0)) + int(result.get("passengers", 0))
	stats["earnings"] = int(stats.get("earnings", 0)) + total
	stats["fares"] = int(stats.get("fares", 0)) + int(result.get("fares", 0))
	stats["perfect_stops"] = int(stats.get("perfect_stops", 0)) + int(result.get("perfect_stops", 0))
	stats["collisions"] = int(stats.get("collisions", 0)) + int(result.get("collisions", 0))
	var rid := str(result.get("route_id", "city_express"))
	var routes: Dictionary = profile["routes_completed"]
	var prev: Dictionary = routes.get(rid, {"count": 0, "best_satisfaction": 0, "best_reward": 0})
	prev["count"] = int(prev.get("count", 0)) + 1
	prev["best_satisfaction"] = maxf(float(prev.get("best_satisfaction", 0)), float(result.get("satisfaction", 0)))
	prev["best_reward"] = maxi(int(prev.get("best_reward", 0)), total)
	prev["last_completed"] = int(Time.get_unix_time_from_system())
	routes[rid] = prev
	var new_level := get_level()
	var did_level := new_level > prev_level
	if did_level:
		leveled_up.emit(new_level)
	money_changed.emit(total)
	_notify_changed()
	return {"money": total, "xp": xp_gain, "leveled_up": did_level, "new_level": new_level}

func route_completion(route_id: String) -> Dictionary:
	return profile.get("routes_completed", {}).get(route_id, {"count": 0, "best_satisfaction": 0.0, "best_reward": 0})

# ---------------------------------------------------------------------------
# AI Drivers (passive income)
# ---------------------------------------------------------------------------

func drivers() -> Array:
	return profile.get("drivers", [])

func driver_for_bus(bus_id: String) -> Dictionary:
	for d in drivers():
		if str(d.get("bus_id", "")) == bus_id:
			return d
	return {}

func free_buses_for_drivers() -> Array:
	## Owned buses that don't have a driver and aren't the currently selected bus.
	var out: Array = []
	for bus_id in profile.get("owned_buses", {}):
		if bus_id == selected_bus_id():
			continue
		if driver_for_bus(bus_id).is_empty():
			out.append(bus_id)
	return out

func hire_driver(bus_id: String) -> Dictionary:
	if not owns_bus(bus_id):
		return {"ok": false, "reason": "You don't own this bus."}
	if not driver_for_bus(bus_id).is_empty():
		return {"ok": false, "reason": "This bus already has a driver."}
	if bus_id == selected_bus_id():
		return {"ok": false, "reason": "Your active bus can't be assigned to a driver."}
	if get_money() < HIRE_COST:
		return {"ok": false, "reason": "Hiring costs %s. Not enough money." % GameData.format_money(HIRE_COST)}
	var used_names := {}
	for d in drivers():
		used_names[str(d.get("name", ""))] = true
	var chosen := ""
	for nm in DRIVER_NAMES:
		if not used_names.has(nm):
			chosen = nm
			break
	if chosen == "":
		chosen = "Driver %d" % (drivers().size() + 1)
	profile["money"] = get_money() - HIRE_COST
	var list: Array = profile.get("drivers", [])
	list.append({"bus_id": bus_id, "name": chosen, "hired_at": int(Time.get_unix_time_from_system())})
	profile["drivers"] = list
	money_changed.emit(-HIRE_COST)
	_notify_changed()
	return {"ok": true, "reason": "%s hired for %s." % [chosen, GameData.get_bus(bus_id)["name"]]}

func fire_driver(bus_id: String) -> bool:
	var list: Array = profile.get("drivers", [])
	for i in range(list.size()):
		if str(list[i].get("bus_id", "")) == bus_id:
			list.remove_at(i)
			profile["drivers"] = list
			_notify_changed()
			return true
	return false

func pending_income() -> float:
	return float(profile.get("pending_income", 0.0))

func collect_driver_income() -> int:
	var amount := int(floor(pending_income()))
	if amount <= 0:
		return 0
	profile["pending_income"] = pending_income() - float(amount)
	profile["money"] = get_money() + amount
	profile["stats"]["earnings"] = int(profile["stats"].get("earnings", 0)) + amount
	money_changed.emit(amount)
	driver_income_collected.emit(amount)
	_notify_changed()
	return amount

extends Control
## Offline shift launcher: pick a route, weather and time of day, then drive.

signal navigate(screen: String)
signal launch_game(config: Dictionary)

const WEATHER_IDS := ["sunny", "cloudy", "rain", "heavy_rain", "fog"]
const TIME_IDS := ["sunrise", "morning", "noon", "evening", "sunset", "night"]
const FREE_ROAM := "free_roam"

var _route_id := "city_express"
var _weather := "sunny"
var _time := "noon"
var _routes_box: VBoxContainer
var _setup_box: VBoxContainer
var _weather_info: Label

func _ready() -> void:
	theme = UIFactory.make_theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()

func _build() -> void:
	add_child(MenuKit.scrim(false, 0.7))
	var m := UIFactory.margin(_build_root(), 30, 20, 30, 18)
	UIFactory.full_rect(m)
	add_child(m)

func _build_root() -> Control:
	var v := UIFactory.vbox(14)
	var header := UIFactory.screen_header("DRIVING SHIFTS", "शिफ्ट चुनें", "Pick a route, weather and time of day, then take your bus out on the road.", func() -> void: navigate.emit("home"))
	var money := UIFactory.chip("BALANCE  " + GameData.format_money(SaveManager.get_money()), UIFactory.C_GOLD, false)
	money.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(UIFactory.spacer(true, false))
	header.add_child(money)
	v.add_child(header)
	var body := UIFactory.hbox(16)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(body)
	# Left: route list
	var left_panel := UIFactory.panel("GlassPanel")
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_stretch_ratio = 1.45
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(left_panel)
	var scroll := UIFactory.scroll_box()
	left_panel.add_child(scroll)
	_routes_box = UIFactory.vbox(10)
	_routes_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_routes_box)
	# Right: setup
	var right := UIFactory.panel("GlassPanel")
	right.custom_minimum_size.x = 404
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	var rscroll := UIFactory.scroll_box()
	right.add_child(rscroll)
	_setup_box = UIFactory.vbox(8)
	_setup_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rscroll.add_child(_setup_box)
	_fill_routes()
	_fill_setup()
	return v

func _is_unlocked(route: Dictionary) -> bool:
	return SaveManager.get_level() >= int(route.get("required_level", 1))

func _fill_routes() -> void:
	UIFactory.clear(_routes_box)
	var ids: Array = GameData.route_ids()
	for rid in ids:
		if str(rid) == FREE_ROAM:
			continue
		_routes_box.add_child(_route_card(str(rid), GameData.get_route(str(rid))))
	_routes_box.add_child(_route_card(FREE_ROAM, {
		"name": "Free Roam", "hindi": "फ्री रोम",
		"desc": "No timetable and no pressure. Explore the city, highways, village, forest and toll plaza at your own pace.",
		"stops": [], "reward": 0, "base_fare": 0, "required_level": 1, "difficulty": "Relaxed",
	}))

func _route_card(rid: String, rt: Dictionary) -> PanelContainer:
	var selected: bool = rid == _route_id
	var unlocked: bool = _is_unlocked(rt)
	var card := UIFactory.panel("CardPanel")
	if selected:
		card.add_theme_stylebox_override("panel", UIFactory.stylebox(Color(0.105, 0.16, 0.24, 0.97), 16, UIFactory.alpha(UIFactory.C_AMBER, 0.9), 2, 16, 13, 6, Color(0, 0, 0, 0.3)))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := UIFactory.hbox(14)
	card.add_child(h)
	var v := UIFactory.vbox(5)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	# Title row
	var title_row := UIFactory.hbox(10)
	title_row.add_child(UIFactory.label(str(rt["name"]), "SubheadingLabel", 18, UIFactory.C_TEXT if unlocked else UIFactory.C_DIM))
	title_row.add_child(UIFactory.label(str(rt.get("hindi", "")), "HindiLabel", 13, UIFactory.C_AMBER if unlocked else UIFactory.C_DIM))
	var diff := str(rt.get("difficulty", "Easy"))
	title_row.add_child(UIFactory.chip(diff.to_upper(), GameData.difficulty_color(diff), false))
	v.add_child(title_row)
	# Description
	var desc := UIFactory.wrapped(str(rt.get("desc", "")), "MutedLabel", 420)
	desc.add_theme_font_size_override("font_size", 13)
	v.add_child(desc)
	# Stops chain
	var stops: Array = rt.get("stops", [])
	if stops.size() > 0:
		var names: Array = []
		for sid in stops:
			var info: Dictionary = WorldData.STOPS.get(str(sid), {})
			names.append(str(info.get("name", sid)))
		var chain := UIFactory.label("  ·  ".join(PackedStringArray(names)), "SmallLabel", 12, Color("#BFD4EE"))
		chain.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		chain.custom_minimum_size.x = 420
		v.add_child(chain)
	# Meta row
	var meta := UIFactory.hbox(14)
	if rid == FREE_ROAM:
		meta.add_child(_meta("PAYOUT", "No payout", UIFactory.C_MUTED))
		meta.add_child(_meta("PURPOSE", "Practice & sightseeing", UIFactory.C_TEXT))
	else:
		meta.add_child(_meta("DISTANCE", MenuKit.fmt_km(WorldData.route_distance(rid)), UIFactory.C_TEXT))
		meta.add_child(_meta("BASE FARE", GameData.format_money(int(rt.get("base_fare", 0))), UIFactory.C_TEXT))
		meta.add_child(_meta("PAYOUT", GameData.format_money(int(rt.get("reward", 0))) + "+", UIFactory.C_GOLD))
		var rec := SaveManager.route_completion(rid)
		if int(rec.get("count", 0)) > 0:
			meta.add_child(_meta("CLEARED", "%d× · best %d%%" % [int(rec.get("count", 0)), int(round(float(rec.get("best_satisfaction", 0.0))))], UIFactory.C_GREEN))
	v.add_child(meta)
	# Action column
	var action := UIFactory.vbox(6)
	action.custom_minimum_size.x = 126
	action.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(action)
	if not unlocked:
		var lock := UIFactory.chip("LOCKED", UIFactory.C_DIM, false)
		lock.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		action.add_child(lock)
		var need := UIFactory.label("Driver Level %d" % int(rt.get("required_level", 1)), "SmallLabel", 12, UIFactory.C_AMBER)
		need.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		action.add_child(need)
	elif selected:
		var chip := UIFactory.chip("SELECTED", UIFactory.C_AMBER, true)
		chip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		action.add_child(chip)
	else:
		var btn := UIFactory.button("SELECT", "GhostButton", 42, 118)
		btn.pressed.connect(func() -> void:
			_route_id = rid
			_fill_routes()
			_fill_setup())
		action.add_child(btn)
	return card

func _meta(title: String, value: String, color: Color) -> VBoxContainer:
	var v := UIFactory.vbox(0)
	v.add_child(UIFactory.label(title, "SmallLabel", 11, UIFactory.C_DIM))
	v.add_child(UIFactory.label(value, "SmallLabel", 13, color))
	return v

func _fill_setup() -> void:
	UIFactory.clear(_setup_box)
	var route: Dictionary = _route_data()
	var unlocked: bool = _is_unlocked(route)
	_setup_box.add_child(MenuKit.section("SHIFT SETUP"))
	# Bus card
	var bus_id := SaveManager.selected_bus_id()
	var spec := SaveManager.selected_bus_spec()
	var bus_card := UIFactory.panel("SoftPanel")
	var bv := UIFactory.vbox(6)
	bus_card.add_child(bv)
	var brow := UIFactory.hbox(8)
	brow.add_child(UIFactory.label(str(spec["name"]), "SubheadingLabel", 16, UIFactory.C_TEXT))
	brow.add_child(UIFactory.spacer(true, false))
	var change := UIFactory.button("CHANGE", "SmallButton", 30, 76)
	change.pressed.connect(func() -> void: navigate.emit("buses"))
	brow.add_child(change)
	bv.add_child(brow)
	bv.add_child(UIFactory.label("%d seats · %s gearbox · %d km/h top speed" % [int(spec["seats"]), "Automatic" if str(spec["gearbox"]) == "automatic" else "Manual", int(spec["top_speed_kph"])], "SmallLabel", 12, UIFactory.C_MUTED))
	if bus_id == "school" and _route_id != "school_trip" and _route_id != FREE_ROAM:
		bv.add_child(UIFactory.label("School buses are governed to 80 km/h — great for calm shifts.", "SmallLabel", 12, UIFactory.C_AMBER))
	_setup_box.add_child(bus_card)

	# Weather
	_setup_box.add_child(MenuKit.section("WEATHER"))
	var wgrid := GridContainer.new()
	wgrid.columns = 3
	wgrid.add_theme_constant_override("h_separation", 6)
	wgrid.add_theme_constant_override("v_separation", 6)
	var wgroup := ButtonGroup.new()
	for wid in WEATHER_IDS:
		var w: Dictionary = GameData.WEATHERS[wid]
		var b := UIFactory.button(str(w["name"]), "ChipButton", 34)
		b.add_theme_font_size_override("font_size", 12)
		b.toggle_mode = true
		b.button_group = wgroup
		b.button_pressed = wid == _weather
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.toggled.connect(func(on: bool) -> void:
			if on:
				_weather = wid
				_update_weather_info())
		wgrid.add_child(b)
	_setup_box.add_child(wgrid)
	_weather_info = UIFactory.label("", "SmallLabel", 12, UIFactory.C_MUTED)
	_weather_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_weather_info.custom_minimum_size.x = 340
	_setup_box.add_child(_weather_info)
	_update_weather_info()

	# Time
	_setup_box.add_child(MenuKit.section("TIME OF DAY"))
	var tgrid := GridContainer.new()
	tgrid.columns = 3
	tgrid.add_theme_constant_override("h_separation", 6)
	tgrid.add_theme_constant_override("v_separation", 6)
	var tgroup := ButtonGroup.new()
	for tid in TIME_IDS:
		var t: Dictionary = GameData.TIMES[tid]
		var tb := UIFactory.button(str(t["name"]), "ChipButton", 34)
		tb.add_theme_font_size_override("font_size", 12)
		tb.toggle_mode = true
		tb.button_group = tgroup
		tb.button_pressed = tid == _time
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.toggled.connect(func(on: bool) -> void:
			if on:
				_time = tid)
		tgrid.add_child(tb)
	_setup_box.add_child(tgrid)

	# Payout preview
	var pay := UIFactory.panel("InsetPanel")
	var pv := UIFactory.vbox(6)
	pay.add_child(pv)
	if _route_id == FREE_ROAM:
		pv.add_child(MenuKit.kv("Payout", "None — practice mode", UIFactory.C_MUTED))
		pv.add_child(MenuKit.kv("Traffic & passengers", "On (no boarding)", UIFactory.C_TEXT))
	else:
		pv.add_child(MenuKit.kv("Base route payout", GameData.format_money(int(route.get("reward", 0))), UIFactory.C_GOLD))
		pv.add_child(MenuKit.kv("Passenger fares", "Up to %s in tickets" % GameData.format_money(int(route.get("base_fare", 0)) * 30), UIFactory.C_TEXT))
		pv.add_child(MenuKit.kv("Stops", str((route.get("stops", []) as Array).size()), UIFactory.C_TEXT))
		pv.add_child(MenuKit.kv("Perfect stop bonus", "+%s each" % GameData.format_money(750), UIFactory.C_GREEN))
	_setup_box.add_child(pay)

	var launch := UIFactory.button(">>  START SHIFT", "PrimaryButton", 48)
	launch.disabled = not unlocked
	launch.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	launch.pressed.connect(_launch)
	_setup_box.add_child(launch)
	if not unlocked:
		_setup_box.add_child(UIFactory.label("Reach Driver Level %d to unlock this shift." % int(route.get("required_level", 1)), "SmallLabel", 12, UIFactory.C_RED))
	else:
		var tip := UIFactory.label("Tip: slow down before the stop, park inside the yellow bay and open the doors (DOOR button / F). Smooth braking keeps passengers happy.", "SmallLabel", 12, UIFactory.C_MUTED)
		tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tip.custom_minimum_size.x = 340
		_setup_box.add_child(tip)

func _update_weather_info() -> void:
	if _weather_info == null:
		return
	var w: Dictionary = GameData.WEATHERS[_weather]
	_weather_info.text = "%s · %s — road grip %d%% · %s" % [str(w["name"]), str(w["hindi"]), int(round(float(w["grip"]) * 100.0)), str(w["desc"])]

func _route_data() -> Dictionary:
	if _route_id == FREE_ROAM:
		return {"name": "Free Roam", "required_level": 1, "reward": 0, "base_fare": 0, "stops": []}
	return GameData.get_route(_route_id)

func _launch() -> void:
	var rt := _route_data()
	if not _is_unlocked(rt):
		return
	launch_game.emit({
		"online": false,
		"route_id": _route_id,
		"weather": _weather,
		"time": _time,
		"seed": (int(Time.get_unix_time_from_system()) & 0x7FFFFFFF) ^ int(Time.get_ticks_msec()),
	})

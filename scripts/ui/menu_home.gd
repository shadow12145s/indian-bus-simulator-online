extends Control
## Home screen: hero title, main actions and live career summary.

signal navigate(screen: String)
signal launch_game(config: Dictionary)

var _confirm_exit: Control

func _ready() -> void:
	theme = UIFactory.make_theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()

func _build() -> void:
	add_child(MenuKit.scrim(true))
	var m := UIFactory.margin(_build_body(), 40, 18, 36, 16)
	UIFactory.full_rect(m)
	add_child(m)
	_confirm_exit = _build_exit_confirm()
	add_child(_confirm_exit)

func _build_body() -> Control:
	var h := UIFactory.hbox(24)
	UIFactory.full_rect(h)
	var left := UIFactory.vbox(0)
	left.custom_minimum_size.x = 500
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 0.95
	h.add_child(left)

	# --- Brand strip -------------------------------------------------------
	var brand := UIFactory.hbox(10)
	brand.add_child(UIFactory.chip("INDIA'S OPEN-WORLD BUS SIMULATOR", UIFactory.C_AMBER, true))
	brand.add_child(UIFactory.chip("v" + GameData.GAME_VERSION, UIFactory.C_MUTED, false))
	brand.add_child(UIFactory.spacer(true, false))
	left.add_child(brand)
	left.add_child(UIFactory.spacer(false, false, Vector2(0, 10)))

	# --- Hero title --------------------------------------------------------
	var hero := UIFactory.label("INDIAN BUS", "HeroLabel", 52)
	hero.add_theme_color_override("font_color", UIFactory.C_TEXT)
	left.add_child(hero)
	var hero_row := UIFactory.hbox(12)
	var hero2 := UIFactory.label("SIMULATOR", "HeroLabel", 52, UIFactory.C_AMBER)
	hero_row.add_child(hero2)
	var online_tag := UIFactory.panel("WarnPanel")
	var ot := UIFactory.label("ONLINE", "SubheadingLabel", 15, Color("#FFE2B8"))
	online_tag.add_child(ot)
	online_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hero_row.add_child(online_tag)
	left.add_child(hero_row)
	left.add_child(UIFactory.spacer(false, false, Vector2(0, 4)))
	left.add_child(UIFactory.label("भारत की सड़कों पर · अपनी बस, अपना साम्राज्य", "HindiLabel", 15, UIFactory.C_GOLD))
	left.add_child(UIFactory.spacer(false, false, Vector2(0, 6)))
	var tag := UIFactory.wrapped("Drive 8 original Indian buses across city roads, highways, villages and forest ghats. Pick up real passengers, run your transport company, and convoy online with up to 20 drivers.", "MutedLabel", 460)
	tag.add_theme_font_size_override("font_size", 13)
	left.add_child(tag)

	# --- Selected bus line -------------------------------------------------
	var bus_row := UIFactory.hbox(8)
	var spec := SaveManager.selected_bus_spec()
	bus_row.add_child(UIFactory.label("YOUR BUS", "SmallLabel", 11, UIFactory.C_DIM))
	bus_row.add_child(UIFactory.label(str(spec["name"]), "SubheadingLabel", 15, UIFactory.C_TEXT))
	bus_row.add_child(UIFactory.label("· %d seats · %d km/h" % [int(spec["seats"]), int(spec["top_speed_kph"])], "SmallLabel", 12, UIFactory.C_MUTED))
	left.add_child(UIFactory.spacer(false, false, Vector2(0, 8)))
	left.add_child(bus_row)
	left.add_child(UIFactory.spacer(false, false, Vector2(0, 8)))

	# --- Actions -----------------------------------------------------------
	var btn_w := 452.0
	var start_btn := UIFactory.button("START DRIVING", "PrimaryButton", 50, btn_w)
	start_btn.tooltip_text = "Career shifts: pick a route, weather and time."
	start_btn.pressed.connect(func() -> void: navigate.emit("play"))
	left.add_child(_fixed(start_btn, btn_w))
	left.add_child(UIFactory.spacer(false, false, Vector2(0, 8)))

	var online_row := UIFactory.hbox(10)
	var online_btn := UIFactory.button("ONLINE MULTIPLAYER", "TealButton", 44, btn_w - 150.0)
	online_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	online_btn.pressed.connect(func() -> void: navigate.emit("online"))
	online_row.add_child(online_btn)
	var online_chip := UIFactory.chip("UP TO 20 DRIVERS", UIFactory.C_TEAL, false)
	online_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	online_row.add_child(online_chip)
	left.add_child(_fixed(online_row, btn_w))
	left.add_child(UIFactory.spacer(false, false, Vector2(0, 8)))

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	var actions := [
		["GARAGE", "garage", "Upgrade, paint and customise your buses, and hire AI drivers."],
		["BUS SHOWROOM", "buses", "Compare and buy all 8 buses, from the Sarathi to the Samrat coach."],
		["SETTINGS", "settings", "Audio, graphics quality, touch controls and camera defaults."],
		["PROFILE", "profile", "Your driver identity, career stats and progress."],
	]
	for a in actions:
		var b := UIFactory.button(str(a[0]), "GhostButton", 42, 0)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.tooltip_text = str(a[2])
		var target: String = str(a[1])
		b.pressed.connect(func() -> void: navigate.emit(target))
		grid.add_child(b)
	left.add_child(_fixed(grid, btn_w))

	var exit_row := UIFactory.hbox(10)
	var exit_btn := UIFactory.button("EXIT GAME", "DangerButton", 38, 126)
	exit_btn.pressed.connect(_ask_exit)
	exit_row.add_child(exit_btn)
	var credit := UIFactory.label("Original world, HD baked assets & audio · Godot 4.8", "SmallLabel", 11, UIFactory.C_DIM)
	credit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	exit_row.add_child(credit)
	left.add_child(UIFactory.spacer(false, false, Vector2(0, 8)))
	left.add_child(exit_row)

	left.add_child(UIFactory.spacer(true, true))

	# --- Bottom stats ------------------------------------------------------
	var tiles := UIFactory.hbox(10)
	var pending := SaveManager.pending_income()
	var trips := int(SaveManager.profile.get("stats", {}).get("trips", 0))
	tiles.add_child(_tile("BANK BALANCE", GameData.format_money(SaveManager.get_money()), UIFactory.C_GOLD, 148))
	tiles.add_child(_tile("DRIVER LEVEL", "Lv %d" % SaveManager.get_level(), UIFactory.C_TEAL, 128))
	tiles.add_child(_tile("BUSES OWNED", "%d / 8" % (SaveManager.profile.get("owned_buses", {}) as Dictionary).size(), UIFactory.C_BLUE, 128))
	if pending >= 1.0:
		tiles.add_child(_tile("DRIVER INCOME", GameData.format_money(int(pending)), UIFactory.C_GREEN, 148))
	else:
		tiles.add_child(_tile("SHIFTS DONE", str(trips), UIFactory.C_TEXT, 128))
	left.add_child(tiles)

	# Right side stays clear so the 3D showroom bus is visible behind the UI.
	h.add_child(UIFactory.spacer(true, false))
	return h

func _fixed(c: Control, width: float) -> Control:
	c.custom_minimum_size.x = width
	c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return c

func _tile(title: String, value: String, color: Color, width: float) -> PanelContainer:
	var p := UIFactory.panel("SoftPanel")
	p.custom_minimum_size.x = width
	var v := UIFactory.vbox(1)
	v.add_child(UIFactory.label(title, "SmallLabel", 11, UIFactory.C_DIM))
	v.add_child(UIFactory.label(value, "SubheadingLabel", 19, color))
	p.add_child(v)
	return p

func _build_exit_confirm() -> Control:
	var overlay := ColorRect.new()
	overlay.color = Color(0.01, 0.02, 0.04, 0.72)
	UIFactory.full_rect(overlay)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.visible = false
	var center := CenterContainer.new()
	UIFactory.full_rect(center)
	overlay.add_child(center)
	var sheet := UIFactory.panel("SheetPanel")
	sheet.custom_minimum_size.x = 460
	center.add_child(sheet)
	var v := UIFactory.vbox(12)
	sheet.add_child(v)
	v.add_child(UIFactory.label("LEAVE THE DRIVER'S SEAT?", "TitleLabel", 26))
	v.add_child(UIFactory.wrapped("Your career, buses and customisations are saved automatically. The app will close.", "MutedLabel", 400))
	var row := UIFactory.hbox(10)
	v.add_child(row)
	var stay := UIFactory.button("KEEP DRIVING", "PrimaryButton", 50)
	stay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stay.pressed.connect(func() -> void: overlay.visible = false)
	row.add_child(stay)
	var quit_btn := UIFactory.button("EXIT GAME", "DangerButton", 50)
	quit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quit_btn.pressed.connect(_do_exit)
	row.add_child(quit_btn)
	return overlay

func _ask_exit() -> void:
	SaveManager.save_profile()
	_confirm_exit.visible = true

func _do_exit() -> void:
	SaveManager.save_profile()
	Settings.save_settings()
	get_tree().quit()

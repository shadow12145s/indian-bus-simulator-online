extends Control
## Driver profile: identity, level progress, career stats and reset.

signal navigate(screen: String)
signal launch_game(config: Dictionary)

var _body: HBoxContainer
var _msg: Label
var _confirm_reset: Control

func _ready() -> void:
	theme = UIFactory.make_theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()

func _build() -> void:
	add_child(MenuKit.scrim(false, 0.76))
	var m := UIFactory.margin(_build_root(), 30, 20, 30, 18)
	UIFactory.full_rect(m)
	add_child(m)
	_confirm_reset = _build_reset_confirm()
	add_child(_confirm_reset)

func _build_root() -> Control:
	var v := UIFactory.vbox(12)
	var header := UIFactory.screen_header("DRIVER PROFILE", "ड्राइवर प्रोफ़ाइल", "Your identity on the road, career progress and lifetime statistics.", func() -> void: navigate.emit("home"))
	header.add_child(UIFactory.spacer(true, false))
	var money := UIFactory.chip("BALANCE  " + GameData.format_money(SaveManager.get_money()), UIFactory.C_GOLD, false)
	money.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(money)
	v.add_child(header)
	_msg = UIFactory.label("", "SmallLabel", 13, UIFactory.C_GREEN)
	_msg.custom_minimum_size = Vector2(0, 18)
	v.add_child(_msg)
	_body = UIFactory.hbox(14)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_body)
	_fill()
	return v

func _fill() -> void:
	UIFactory.clear(_body)
	# ---------------- Left: identity + level ------------------------------
	var left := UIFactory.panel("GlassPanel")
	left.custom_minimum_size.x = 450
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(left)
	var lscroll := UIFactory.scroll_box()
	left.add_child(lscroll)
	var lv := UIFactory.vbox(10)
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lscroll.add_child(lv)

	lv.add_child(MenuKit.section("DRIVER CARD"))
	var card_row := UIFactory.hbox(14)
	var badge := UIFactory.badge(SaveManager.player_name().substr(0, 1).to_upper(), UIFactory.C_AMBER, 64, 28)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	card_row.add_child(badge)
	var idv := UIFactory.vbox(2)
	idv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_row.add_child(idv)
	idv.add_child(UIFactory.label(SaveManager.player_name(), "TitleLabel", 26))
	idv.add_child(UIFactory.label(str(SaveManager.profile.get("company_name", "Bharat Yatra Travels")), "MutedLabel", 14))
	idv.add_child(UIFactory.label("Level %d driver  ·  %s XP" % [SaveManager.get_level(), str(SaveManager.get_xp())], "SmallLabel", 12, UIFactory.C_AMBER))
	lv.add_child(card_row)

	var prog := SaveManager.xp_progress()
	lv.add_child(MenuKit.stat_row("Progress to Level %d" % (int(prog["level"]) + 1), "%d / %d XP" % [int(prog["into"]), int(prog["needed"])], float(prog["ratio"]), UIFactory.C_TEAL, UIFactory.C_TEXT))
	lv.add_child(UIFactory.divider())

	lv.add_child(MenuKit.section("EDIT IDENTITY"))
	lv.add_child(UIFactory.label("Driver name (shown to other players online)", "MutedLabel", 13))
	var name_edit := LineEdit.new()
	name_edit.text = SaveManager.player_name()
	name_edit.max_length = 18
	name_edit.placeholder_text = "Driver name"
	name_edit.custom_minimum_size = Vector2(0, 46)
	lv.add_child(name_edit)
	lv.add_child(UIFactory.label("Company name", "MutedLabel", 13))
	var comp_edit := LineEdit.new()
	comp_edit.text = str(SaveManager.profile.get("company_name", "Bharat Yatra Travels"))
	comp_edit.max_length = 24
	comp_edit.placeholder_text = "Company / travel agency"
	comp_edit.custom_minimum_size = Vector2(0, 46)
	lv.add_child(comp_edit)
	var save_btn := UIFactory.button("SAVE IDENTITY", "PrimaryButton", 50)
	save_btn.pressed.connect(func() -> void:
		var nm := GameData.clean_text(name_edit.text, 18)
		var cp := GameData.clean_text(comp_edit.text, 24)
		if nm.length() < 2:
			_show_msg("Driver name needs at least 2 characters (letters, numbers, spaces).", false)
			return
		if cp.length() < 2:
			_show_msg("Company name needs at least 2 characters.", false)
			return
		SaveManager.set_identity(nm, cp)
		_show_msg("Profile saved. You will appear online as %s of %s." % [nm, cp], true)
		_fill())
	lv.add_child(save_btn)
	var note := UIFactory.wrapped("Markup characters like < > [ ] are removed automatically. Names are sanitised again by the server for online rooms.", "SmallLabel", 360)
	note.add_theme_color_override("font_color", UIFactory.C_DIM)
	lv.add_child(note)

	lv.add_child(UIFactory.divider())
	lv.add_child(MenuKit.section("DANGER ZONE"))
	lv.add_child(UIFactory.wrapped("Resetting erases your money, buses, upgrades, drivers and route records, and restores the starter profile.", "SmallLabel", 360))
	var reset_btn := UIFactory.button("RESET PROGRESS", "DangerButton", 46, 190)
	reset_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	reset_btn.pressed.connect(func() -> void: _confirm_reset.visible = true)
	lv.add_child(reset_btn)

	# ---------------- Right: career stats --------------------------------
	var right := UIFactory.panel("GlassPanel")
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(right)
	var rscroll := UIFactory.scroll_box()
	right.add_child(rscroll)
	var rv := UIFactory.vbox(12)
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rscroll.add_child(rv)

	var stats: Dictionary = SaveManager.profile.get("stats", {})
	rv.add_child(MenuKit.section("LIFETIME CAREER"))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(_tile("SHIFTS COMPLETED", str(int(stats.get("trips", 0))), UIFactory.C_TEXT))
	grid.add_child(_tile("TOTAL EARNINGS", GameData.format_money(int(stats.get("earnings", 0))), UIFactory.C_GOLD))
	grid.add_child(_tile("PASSENGERS CARRIED", str(int(stats.get("passengers", 0))), UIFactory.C_TEAL))
	grid.add_child(_tile("DISTANCE DRIVEN", "%.1f km" % float(stats.get("distance_km", 0.0)), UIFactory.C_BLUE))
	grid.add_child(_tile("PERFECT STOPS", str(int(stats.get("perfect_stops", 0))), UIFactory.C_GREEN))
	grid.add_child(_tile("COLLISIONS", str(int(stats.get("collisions", 0))), UIFactory.C_RED if int(stats.get("collisions", 0)) > 0 else UIFactory.C_TEXT))
	grid.add_child(_tile("TICKET FARES", GameData.format_money(int(stats.get("fares", 0))), UIFactory.C_AMBER))
	grid.add_child(_tile("BUSES OWNED", "%d / %d" % [(SaveManager.profile.get("owned_buses", {}) as Dictionary).size(), GameData.BUS_ORDER.size()], UIFactory.C_TEXT))
	grid.add_child(_tile("AI DRIVERS", str(SaveManager.drivers().size()), UIFactory.C_TEAL))
	rv.add_child(grid)

	rv.add_child(UIFactory.divider())
	rv.add_child(MenuKit.section("ROUTE RECORDS"))
	var routes_done: Dictionary = SaveManager.profile.get("routes_completed", {})
	var any := false
	for rid in GameData.route_ids():
		var rid_s := str(rid)
		var rt: Dictionary = GameData.get_route(rid_s)
		var rec: Dictionary = routes_done.get(rid_s, {})
		var count := int(rec.get("count", 0))
		var unlocked: bool = SaveManager.get_level() >= int(rt.get("required_level", 1))
		var row_panel := UIFactory.panel("SoftPanel")
		row_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var h := UIFactory.hbox(10)
		row_panel.add_child(h)
		var nv := UIFactory.vbox(2)
		nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(nv)
		nv.add_child(UIFactory.label(str(rt["name"]), "SubheadingLabel", 15, UIFactory.C_TEXT if unlocked else UIFactory.C_DIM))
		var sub := "%s  ·  %s  ·  payout %s" % [str(rt["hindi"]), str(rt["difficulty"]), GameData.format_money(int(rt.get("reward", 0)))]
		nv.add_child(UIFactory.label(sub, "SmallLabel", 12, UIFactory.C_MUTED))
		if count > 0:
			any = true
			var best_chip := UIFactory.chip("%d×  ·  BEST %d%%" % [count, int(round(float(rec.get("best_satisfaction", 0.0))))], UIFactory.C_GREEN, false)
			best_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(best_chip)
		elif not unlocked:
			var lock_chip := UIFactory.chip("LEVEL %d" % int(rt.get("required_level", 1)), UIFactory.C_DIM, false)
			lock_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(lock_chip)
		else:
			var new_chip := UIFactory.chip("NOT CLEARED YET", UIFactory.C_AMBER, false)
			new_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(new_chip)
		rv.add_child(row_panel)
	if not any:
		rv.add_child(UIFactory.label("Complete your first shift from the START DRIVING screen to set a route record.", "SmallLabel", 12, UIFactory.C_DIM))

func _tile(title: String, value: String, color: Color) -> PanelContainer:
	var p := UIFactory.panel("SoftPanel")
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := UIFactory.vbox(2)
	v.add_child(UIFactory.label(title, "SmallLabel", 11, UIFactory.C_DIM))
	v.add_child(UIFactory.label(value, "SubheadingLabel", 19, color))
	p.add_child(v)
	return p

func _show_msg(text: String, ok: bool) -> void:
	_msg.add_theme_color_override("font_color", UIFactory.C_GREEN if ok else UIFactory.C_RED)
	_msg.text = text

func _build_reset_confirm() -> Control:
	var overlay := ColorRect.new()
	overlay.color = Color(0.01, 0.02, 0.04, 0.76)
	UIFactory.full_rect(overlay)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.visible = false
	var center := CenterContainer.new()
	UIFactory.full_rect(center)
	overlay.add_child(center)
	var sheet := UIFactory.panel("SheetPanel")
	sheet.custom_minimum_size.x = 480
	center.add_child(sheet)
	var v := UIFactory.vbox(12)
	sheet.add_child(v)
	v.add_child(UIFactory.label("RESET ALL PROGRESS?", "TitleLabel", 26, UIFactory.C_RED))
	v.add_child(UIFactory.wrapped("This cannot be undone. You will go back to ₹35,000, the starter Sarathi bus and Level 1. Your settings are not affected.", "MutedLabel", 420))
	var row := UIFactory.hbox(10)
	v.add_child(row)
	var keep := UIFactory.button("KEEP MY CAREER", "PrimaryButton", 50)
	keep.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	keep.pressed.connect(func() -> void: overlay.visible = false)
	row.add_child(keep)
	var wipe := UIFactory.button("YES, RESET", "DangerButton", 50)
	wipe.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wipe.pressed.connect(func() -> void:
		overlay.visible = false
		SaveManager.reset_profile()
		_show_msg("Profile reset. Welcome back, rookie driver!", true)
		_fill())
	row.add_child(wipe)
	return overlay

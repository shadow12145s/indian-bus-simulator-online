extends Control
## Bus showroom: browse all 8 buses, compare live stats, buy and select.

signal navigate(screen: String)
signal launch_game(config: Dictionary)
signal bus_preview(bus_id: String)

var _view_id := "ordinary"
var _list_box: VBoxContainer
var _detail_box: VBoxContainer
var _msg: Label

func _ready() -> void:
	theme = UIFactory.make_theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	_view_id = SaveManager.selected_bus_id()
	_build()
	call_deferred("_emit_preview")

func _emit_preview() -> void:
	bus_preview.emit(_view_id)

func _build() -> void:
	add_child(MenuKit.scrim(false, 0.72))
	var m := UIFactory.margin(_build_root(), 30, 20, 30, 18)
	UIFactory.full_rect(m)
	add_child(m)

func _build_root() -> Control:
	var v := UIFactory.vbox(12)
	var header := UIFactory.screen_header("BUS SHOWROOM", "बस शोरूम", "Eight original Indian buses — compare, buy, then choose the one you drive.", func() -> void: navigate.emit("home"))
	header.add_child(UIFactory.spacer(true, false))
	var lvl := UIFactory.chip("DRIVER LEVEL %d" % SaveManager.get_level(), UIFactory.C_TEAL, false)
	lvl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(lvl)
	var money := UIFactory.chip("BALANCE  " + GameData.format_money(SaveManager.get_money()), UIFactory.C_GOLD, false)
	money.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(money)
	v.add_child(header)
	var body := UIFactory.hbox(14)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(body)
	# Catalogue list
	var list_panel := UIFactory.panel("GlassPanel")
	list_panel.custom_minimum_size.x = 470
	list_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(list_panel)
	var lscroll := UIFactory.scroll_box()
	list_panel.add_child(lscroll)
	_list_box = UIFactory.vbox(8)
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lscroll.add_child(_list_box)
	# Details
	var detail_panel := UIFactory.panel("GlassPanel")
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(detail_panel)
	var dscroll := UIFactory.scroll_box()
	detail_panel.add_child(dscroll)
	_detail_box = UIFactory.vbox(12)
	_detail_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dscroll.add_child(_detail_box)
	_fill_list()
	_fill_detail()
	return v

func _fill_list() -> void:
	UIFactory.clear(_list_box)
	for bid in GameData.BUS_ORDER:
		var spec: Dictionary = GameData.get_bus(bid)
		var owned: bool = SaveManager.owns_bus(bid)
		var selected := SaveManager.selected_bus_id() == bid
		var unlocked: bool = SaveManager.get_level() >= int(spec["unlock_level"])
		var viewing: bool = bid == _view_id
		var card := UIFactory.panel("CardPanel")
		if viewing:
			card.add_theme_stylebox_override("panel", UIFactory.stylebox(Color(0.105, 0.16, 0.24, 0.97), 16, UIFactory.alpha(UIFactory.C_AMBER, 0.9), 2, 14, 10, 4, Color(0, 0, 0, 0.25)))
		var h := UIFactory.hbox(10)
		card.add_child(h)
		# Colour bar of the bus default paint
		var swatch := ColorRect.new()
		swatch.color = UIFactory.to_color(str(spec["default_paint"]))
		swatch.custom_minimum_size = Vector2(7, 0)
		h.add_child(swatch)
		var vb := UIFactory.vbox(2)
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(vb)
		var r1 := UIFactory.hbox(8)
		r1.add_child(UIFactory.label(str(spec["name"]), "SubheadingLabel", 16, UIFactory.C_TEXT if (owned or unlocked) else UIFactory.C_DIM))
		r1.add_child(UIFactory.label(str(spec["hindi"]), "HindiLabel", 12, UIFactory.C_AMBER))
		vb.add_child(r1)
		var r2 := UIFactory.hbox(10)
		r2.add_child(UIFactory.label("%d seats" % int(spec["seats"]), "SmallLabel", 12, UIFactory.C_MUTED))
		r2.add_child(UIFactory.label("%d km/h" % int(spec["top_speed_kph"]), "SmallLabel", 12, UIFactory.C_MUTED))
		r2.add_child(UIFactory.label(str(spec["gearbox"]).capitalize(), "SmallLabel", 12, UIFactory.C_MUTED))
		vb.add_child(r2)
		# Status chip
		var chip: PanelContainer
		if selected:
			chip = UIFactory.chip("ACTIVE", UIFactory.C_GREEN, true)
		elif owned:
			chip = UIFactory.chip("OWNED", UIFactory.C_TEAL, false)
		elif not unlocked:
			chip = UIFactory.chip("LV %d" % int(spec["unlock_level"]), UIFactory.C_DIM, false)
		else:
			chip = UIFactory.chip(GameData.format_money(int(spec["price"])), UIFactory.C_GOLD, false)
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(chip)
		var pick := UIFactory.button("VIEW", "SmallButton", 34, 66)
		pick.pressed.connect(func() -> void:
			_view_id = bid
			_fill_list()
			_fill_detail()
			bus_preview.emit(_view_id))
		h.add_child(pick)
		_list_box.add_child(card)

func _fill_detail() -> void:
	UIFactory.clear(_detail_box)
	var bid := _view_id
	var spec: Dictionary = GameData.get_bus(bid)
	var owned: bool = SaveManager.owns_bus(bid)
	var selected := SaveManager.selected_bus_id() == bid
	var unlocked: bool = SaveManager.get_level() >= int(spec["unlock_level"])
	var stats := GameData.get_stats(bid, SaveManager.get_upgrades(bid) if owned else {})
	# Title block
	var title_row := UIFactory.hbox(10)
	title_row.add_child(UIFactory.label(str(spec["name"]), "TitleLabel", 30))
	title_row.add_child(UIFactory.label(str(spec["hindi"]), "HindiLabel", 16, UIFactory.C_AMBER))
	_detail_box.add_child(title_row)
	var tagline := UIFactory.wrapped(str(spec["tagline"]), "MutedLabel", 500)
	tagline.add_theme_font_size_override("font_size", 15)
	_detail_box.add_child(tagline)
	var chips := UIFactory.hbox(8)
	chips.add_child(UIFactory.chip(str(spec["gearbox"]).to_upper() + " GEARBOX", UIFactory.C_TEAL, false))
	chips.add_child(UIFactory.chip(("ELECTRIC" if str(spec["engine_type"]) == "electric" else str(spec["engine_type"]).to_upper()) + " ENGINE", UIFactory.C_BLUE, false))
	if bool(spec.get("ac", false)):
		chips.add_child(UIFactory.chip("AIR CONDITIONED", UIFactory.C_TEAL, false))
	if bool(spec.get("roof_rack", false)):
		chips.add_child(UIFactory.chip("ROOF LUGGAGE RACK", UIFactory.C_MUTED, false))
	chips.add_child(UIFactory.chip(str(spec["style"]).to_upper() + " BODY", UIFactory.C_MUTED, false))
	_detail_box.add_child(chips)

	# Stat bars
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_box.add_child(grid)
	var torque: float = float(stats["max_torque"])
	var top: float = float(stats["top_speed_kph"])
	var brake: float = float(stats["brake_force"])
	var seats: float = float(stats["seats"])
	var susp: float = float(stats["suspension_stiffness"])
	var torque_n: float = clampf(torque / 2200.0, 0.05, 1.0)
	var top_n: float = clampf(top / 125.0, 0.05, 1.0)
	var brake_n: float = clampf(brake / 86000.0, 0.05, 1.0)
	var seats_n: float = clampf(seats / 52.0, 0.05, 1.0)
	var susp_n: float = clampf(susp / 32.0, 0.05, 1.0)
	grid.add_child(_stat("ENGINE TORQUE", "%d Nm%s" % [int(round(torque)), ("  (+%d%%)" % int(round((torque / float(spec["max_torque"]) - 1.0) * 100.0))) if torque > float(spec["max_torque"]) + 1.0 else ""], torque_n, UIFactory.C_AMBER))
	grid.add_child(_stat("TOP SPEED", "%d km/h" % int(round(top)), top_n, UIFactory.C_SAFFRON))
	grid.add_child(_stat("BRAKING FORCE", "%d kN" % int(round(brake / 1000.0)), brake_n, UIFactory.C_RED))
	grid.add_child(_stat("SEATS", "%d passengers" % int(seats), seats_n, UIFactory.C_TEAL))
	grid.add_child(_stat("SUSPENSION", "%d%% stiffness" % int(round(susp)), susp_n, UIFactory.C_BLUE))
	grid.add_child(_stat("BODY LENGTH", "%.1f m · %.2f m wide" % [float(spec["length"]), float(spec["width"])], clampf(float(spec["length"]) / 12.4, 0.05, 1.0), UIFactory.C_MUTED))

	# Spec sheet
	var sheet := UIFactory.panel("InsetPanel")
	var sv := UIFactory.vbox(5)
	sheet.add_child(sv)
	sv.add_child(MenuKit.kv("Kerb weight", "%d kg" % int(spec["mass"])))
	sv.add_child(MenuKit.kv("Peak torque @ RPM", "%d Nm @ %d rpm" % [int(spec["max_torque"]), int(spec["peak_rpm"])]))
	sv.add_child(MenuKit.kv("Gear ratios", "%d gears · final drive %.2f" % [(spec["gears"] as Array).size(), float(spec["final_drive"])]))
	sv.add_child(MenuKit.kv("Turning circle", "Wheelbase %.2f m · max steer %.0f°" % [float(spec["wb_front"]) + float(spec["wb_rear"]), float(spec["max_steer_deg"])]))
	sv.add_child(MenuKit.kv("Brake system", "%d kN with wet-road grip scaling" % int(round(brake / 1000.0))))
	_detail_box.add_child(sheet)

	# Action area
	_msg = MenuKit.message_label()
	_detail_box.add_child(_msg)
	var row := UIFactory.hbox(10)
	_detail_box.add_child(row)
	var price: int = int(spec["price"])
	if selected:
		var active := UIFactory.button("ACTIVE BUS  ·  SELECTED", "TealButton", 54)
		active.disabled = true
		active.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(active)
	elif owned:
		var sel_btn := UIFactory.button("SELECT THIS BUS", "PrimaryButton", 54, 240)
		sel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sel_btn.pressed.connect(func() -> void:
			SaveManager.select_bus(bid)
			_fill_list()
			_fill_detail()
			bus_preview.emit(bid))
		row.add_child(sel_btn)
		var owned_chip := UIFactory.chip("OWNED · IN YOUR GARAGE", UIFactory.C_TEAL, false)
		owned_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(owned_chip)
	elif not unlocked:
		var lock_btn := UIFactory.button("LOCKED  ·  REACH DRIVER LEVEL %d" % int(spec["unlock_level"]), "GhostButton", 54)
		lock_btn.disabled = true
		lock_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lock_btn)
	else:
		var can_afford: bool = SaveManager.get_money() >= price
		var buy_btn := UIFactory.button("BUY FOR " + GameData.format_money(price), "PrimaryButton", 54, 280)
		buy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buy_btn.disabled = not can_afford
		buy_btn.pressed.connect(func() -> void:
			var bought: bool = bool(SaveManager.buy_bus(bid).get("ok", false))
			var note := ""
			if bought:
				note = "Purchased! %s is now your active bus. Upgrades and customisation are in the Garage." % str(spec["name"])
			else:
				note = "Purchase failed — check your balance and driver level."
			_fill_list()
			_fill_detail()
			if _msg != null:
				_msg.add_theme_color_override("font_color", UIFactory.C_GREEN if bought else UIFactory.C_RED)
				_msg.text = note
			if bought:
				bus_preview.emit(bid))
		row.add_child(buy_btn)
		if not can_afford:
			var need := UIFactory.label("You need %s more. Complete shifts to earn." % GameData.format_money(price - SaveManager.get_money()), "SmallLabel", 12, UIFactory.C_AMBER)
			need.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			need.custom_minimum_size.x = 220
			need.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(need)

func _stat(title: String, value: String, fraction: float, color: Color) -> VBoxContainer:
	var sb := MenuKit.stat_row(title, value, fraction, color, UIFactory.C_TEXT)
	sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sb.custom_minimum_size.x = 280
	return sb

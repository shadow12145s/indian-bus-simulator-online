extends Control
## Garage: performance upgrades, full visual customisation and AI driver income.

signal navigate(screen: String)
signal launch_game(config: Dictionary)
signal bus_preview(bus_id: String)

const TABS := [["upgrades", "UPGRADES"], ["style", "STYLE & LIVERY"], ["drivers", "DRIVERS & INCOME"]]
const PART_DESC := {
	"engine": "More torque and a higher top speed for quick overtakes and loaded hill climbs.",
	"brakes": "Stronger brakes shorten your stopping distance — vital in rain, fog and heavy traffic.",
	"suspension": "Stiffer, better-damped springs cut body roll and keep passengers comfortable.",
}
const TEXT_FIELDS := [
	["plate", "NUMBER PLATE", 14, "DL 01 AB 4821"],
	["company", "COMPANY NAME", 18, "Bharat Yatra"],
	["route_board", "ROUTE BOARD", 20, "CITY EXPRESS"],
]

var _bus_id := "ordinary"
var _tab := "upgrades"
var _tabs_row: HBoxContainer
var _content: VBoxContainer
var _msg: Label
var _money_chip: PanelContainer
var _bus_select_holder: HBoxContainer

func _ready() -> void:
	theme = UIFactory.make_theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	_bus_id = SaveManager.selected_bus_id()
	_build()
	call_deferred("_emit_preview")

func _emit_preview() -> void:
	bus_preview.emit(_bus_id)

func _build() -> void:
	add_child(MenuKit.scrim(false, 0.74))
	var m := UIFactory.margin(_build_root(), 30, 20, 30, 18)
	UIFactory.full_rect(m)
	add_child(m)
	_rebuild()

func _build_root() -> Control:
	var v := UIFactory.vbox(10)
	var header := UIFactory.screen_header("GARAGE", "गैराज", "Upgrade performance, customise looks and build passive income with AI drivers.", func() -> void: navigate.emit("home"))
	header.add_child(UIFactory.spacer(true, false))
	_money_chip = UIFactory.chip("BALANCE  " + GameData.format_money(SaveManager.get_money()), UIFactory.C_GOLD, false)
	_money_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(_money_chip)
	v.add_child(header)
	# Toolbar: working bus + tabs
	var bar := UIFactory.hbox(10)
	bar.add_child(UIFactory.label("WORKING ON", "SmallLabel", 12, UIFactory.C_DIM))
	_bus_select_holder = UIFactory.hbox(8)
	bar.add_child(_bus_select_holder)
	bar.add_child(UIFactory.spacer(true, false))
	v.add_child(bar)
	var tab_panel := UIFactory.panel("HudPanel")
	_tabs_row = UIFactory.hbox(8)
	tab_panel.add_child(_tabs_row)
	tab_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(tab_panel)
	_msg = UIFactory.label("", "SmallLabel", 13, UIFactory.C_GREEN)
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg.custom_minimum_size = Vector2(0, 18)
	v.add_child(_msg)
	var body := UIFactory.panel("GlassPanel")
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(body)
	var scroll := UIFactory.scroll_box()
	body.add_child(scroll)
	_content = UIFactory.vbox(12)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_content)
	return v

func _set_msg(text: String, ok: bool = true) -> void:
	if _msg == null:
		return
	_msg.add_theme_color_override("font_color", UIFactory.C_GREEN if ok else UIFactory.C_RED)
	_msg.text = text

func _rebuild() -> void:
	if _money_chip != null:
		UIFactory.clear(_money_chip)
		_money_chip.add_child(UIFactory.label("BALANCE  " + GameData.format_money(SaveManager.get_money()), "SmallLabel", 12, UIFactory.C_GOLD))
	if _bus_select_holder != null:
		UIFactory.clear(_bus_select_holder)
		_bus_select_holder.add_child(_make_bus_select())
	if _tabs_row != null:
		UIFactory.clear(_tabs_row)
		var group := ButtonGroup.new()
		for t in TABS:
			var tid: String = str(t[0])
			var b := UIFactory.button(str(t[1]), "ChipButton", 40)
			b.toggle_mode = true
			b.button_group = group
			b.button_pressed = tid == _tab
			b.pressed.connect(func() -> void:
				if _tab != tid:
					_tab = tid
					_set_msg("")
					_rebuild())
			_tabs_row.add_child(b)
	if _content != null:
		UIFactory.clear(_content)
		match _tab:
			"style":
				_fill_style()
			"drivers":
				_fill_drivers()
			_:
				_fill_upgrades()

func _make_bus_select() -> OptionButton:
	var ob := OptionButton.new()
	ob.custom_minimum_size = Vector2(260, 38)
	var owned: Array = []
	for bid in GameData.BUS_ORDER:
		if SaveManager.owns_bus(bid):
			owned.append(bid)
	var sel := 0
	for i in range(owned.size()):
		var bid: String = owned[i]
		ob.add_item("%s  (%d seats)" % [str(GameData.get_bus(bid)["name"]), int(GameData.get_bus(bid)["seats"])], i)
		if bid == _bus_id:
			sel = i
	ob.selected = sel
	ob.item_selected.connect(func(idx: int) -> void:
		if idx >= 0 and idx < owned.size():
			_bus_id = str(owned[idx])
			_set_msg("")
			_rebuild()
			bus_preview.emit(_bus_id))
	return ob

# ===========================================================================
# Upgrades
# ===========================================================================

func _fill_upgrades() -> void:
	var upg: Dictionary = SaveManager.get_upgrades(_bus_id)
	var spec: Dictionary = GameData.get_bus(_bus_id)
	_content.add_child(UIFactory.label("PERFORMANCE UPGRADES  ·  %s" % str(spec["name"]).to_upper(), "SmallLabel", 12, UIFactory.C_AMBER))
	for part in GameData.PART_ORDER:
		var pid: String = str(part)
		var lvl: int = clampi(int(upg.get(pid, 0)), 0, GameData.MAX_UPGRADE_LEVEL)
		var cost: int = SaveManager.upgrade_cost(_bus_id, pid)
		var card := UIFactory.panel("CardPanel")
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var h := UIFactory.hbox(16)
		card.add_child(h)
		var left := UIFactory.vbox(6)
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(left)
		var title_row := UIFactory.hbox(10)
		title_row.add_child(UIFactory.label(str(GameData.UPGRADE_NAMES[pid]), "SubheadingLabel", 17))
		for i in range(GameData.MAX_UPGRADE_LEVEL):
			var pip := Panel.new()
			pip.custom_minimum_size = Vector2(42, 9)
			pip.add_theme_stylebox_override("panel", UIFactory.stylebox(UIFactory.C_AMBER if i < lvl else Color(1, 1, 1, 0.1), 5, Color(0, 0, 0, 0), 0, 0, 0))
			pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			title_row.add_child(pip)
		title_row.add_child(UIFactory.label("LEVEL %d / %d" % [lvl, GameData.MAX_UPGRADE_LEVEL], "SmallLabel", 12, UIFactory.C_MUTED))
		left.add_child(title_row)
		var desc := UIFactory.wrapped(str(PART_DESC.get(pid, "")), "MutedLabel", 520)
		desc.add_theme_font_size_override("font_size", 13)
		left.add_child(desc)
		var eff_now := _effect_text(pid, lvl)
		var eff_next := _effect_text(pid, mini(lvl + 1, GameData.MAX_UPGRADE_LEVEL))
		var eff_row := UIFactory.hbox(10)
		eff_row.add_child(UIFactory.label("NOW", "SmallLabel", 11, UIFactory.C_DIM))
		eff_row.add_child(UIFactory.label(eff_now, "SmallLabel", 13, UIFactory.C_TEXT))
		if lvl < GameData.MAX_UPGRADE_LEVEL:
			eff_row.add_child(UIFactory.label("NEXT", "SmallLabel", 11, UIFactory.C_DIM))
			eff_row.add_child(UIFactory.label(eff_next, "SmallLabel", 13, UIFactory.C_GREEN))
		left.add_child(eff_row)
		var right := UIFactory.vbox(6)
		right.custom_minimum_size.x = 230
		right.alignment = BoxContainer.ALIGNMENT_CENTER
		h.add_child(right)
		if lvl >= GameData.MAX_UPGRADE_LEVEL:
			right.add_child(UIFactory.chip("MAX LEVEL REACHED", UIFactory.C_GREEN, false))
		else:
			right.add_child(UIFactory.label("Cost  " + GameData.format_money(cost), "SubheadingLabel", 16, UIFactory.C_GOLD))
			var btn := UIFactory.button("UPGRADE", "PrimaryButton", 46)
			btn.disabled = SaveManager.get_money() < cost
			btn.pressed.connect(func() -> void:
				var res := SaveManager.upgrade_bus(_bus_id, pid)
				_set_msg(str(res.get("reason", "")), bool(res.get("ok", false)))
				_rebuild()
				bus_preview.emit(_bus_id))
			right.add_child(btn)
			if SaveManager.get_money() < cost:
				right.add_child(UIFactory.label("Need %s more" % GameData.format_money(cost - SaveManager.get_money()), "SmallLabel", 12, UIFactory.C_AMBER))
		_content.add_child(card)
	var stats := GameData.get_stats(_bus_id, upg)
	var note := UIFactory.label("Upgraded stats apply to every offline and online shift with this bus: %d Nm torque · %d km/h top speed · %d kN brakes · stiffness %d." % [int(round(float(stats["max_torque"]))), int(round(float(stats["top_speed_kph"]))), int(round(float(stats["brake_force"]) / 1000.0)), int(round(float(stats["suspension_stiffness"])))], "SmallLabel", 12, UIFactory.C_MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(note)

func _effect_text(part: String, lvl: int) -> String:
	var l := clampi(lvl, 0, GameData.MAX_UPGRADE_LEVEL)
	match part:
		"engine":
			var tq: int = int(round((float(GameData.UPGRADE_EFFECTS["engine"]["torque"][l]) - 1.0) * 100.0))
			var ts: int = int(round((float(GameData.UPGRADE_EFFECTS["engine"]["top_speed"][l]) - 1.0) * 100.0))
			return "+%d%% torque · +%d%% top speed" % [tq, ts]
		"brakes":
			var bf: int = int(round((float(GameData.UPGRADE_EFFECTS["brakes"]["force"][l]) - 1.0) * 100.0))
			return "+%d%% brake force" % bf
		_:
			var st: int = int(round((float(GameData.UPGRADE_EFFECTS["suspension"]["stiffness"][l]) - 1.0) * 100.0))
			var dp: int = int(round((float(GameData.UPGRADE_EFFECTS["suspension"]["damping"][l]) - 1.0) * 100.0))
			return "+%d%% stiffness · +%d%% damping" % [st, dp]

# ===========================================================================
# Style & livery
# ===========================================================================

func _fill_style() -> void:
	var cust: Dictionary = SaveManager.get_custom(_bus_id)
	_content.add_child(UIFactory.label("PAINT & LIVERY  ·  %s" % str(GameData.get_bus(_bus_id)["name"]).to_upper(), "SmallLabel", 12, UIFactory.C_AMBER))
	# Paint swatches
	_content.add_child(UIFactory.label("Body paint", "MutedLabel", 13))
	var pgrid := GridContainer.new()
	pgrid.columns = 5
	pgrid.add_theme_constant_override("h_separation", 8)
	pgrid.add_theme_constant_override("v_separation", 8)
	for sw in GameData.PAINT_SWATCHES:
		var hex := str(sw["color"])
		var b := MenuKit.swatch_button(UIFactory.to_color(hex), str(cust.get("paint", "")).to_upper() == hex.to_upper(), Vector2(116, 40))
		b.tooltip_text = str(sw["name"])
		b.pressed.connect(func() -> void: _apply_custom("paint", hex, "Body paint set to %s" % str(sw["name"])))
		pgrid.add_child(b)
	_content.add_child(pgrid)
	var cur_paint := UIFactory.label("Current: %s" % _swatch_name(GameData.PAINT_SWATCHES, str(cust.get("paint", ""))), "SmallLabel", 12, UIFactory.C_MUTED)
	_content.add_child(cur_paint)
	# Accent swatches
	_content.add_child(UIFactory.label("Accent / stripe colour", "MutedLabel", 13))
	var agrid := GridContainer.new()
	agrid.columns = 6
	agrid.add_theme_constant_override("h_separation", 8)
	agrid.add_theme_constant_override("v_separation", 8)
	for sw2 in GameData.ACCENT_SWATCHES:
		var hex2 := str(sw2["color"])
		var b2 := MenuKit.swatch_button(UIFactory.to_color(hex2), str(cust.get("accent", "")).to_upper() == hex2.to_upper(), Vector2(94, 36))
		b2.tooltip_text = str(sw2["name"])
		b2.pressed.connect(func() -> void: _apply_custom("accent", hex2, "Accent colour set to %s" % str(sw2["name"])))
		agrid.add_child(b2)
	_content.add_child(agrid)
	_content.add_child(UIFactory.divider())
	# Option groups
	_option_group("Interior trim", "interior", GameData.INTERIORS, str(cust.get("interior", "slate")))
	_option_group("Wheel rims", "wheels", GameData.WHEELS, str(cust.get("wheels", "steel")))
	_option_group("Headlight kit", "headlights", GameData.HEADLIGHTS, str(cust.get("headlights", "halogen")))
	_option_group("Horn tone", "horn", GameData.HORNS, str(cust.get("horn", "dual")))
	_option_group("Dashboard", "dashboard", GameData.DASHBOARDS, str(cust.get("dashboard", "classic")))
	_option_group("Decorations", "decoration", GameData.DECORATIONS, str(cust.get("decoration", "none")))
	_content.add_child(UIFactory.divider())
	# Text fields
	_content.add_child(UIFactory.label("IDENTITY & SIGNAGE", "SmallLabel", 12, UIFactory.C_AMBER))
	for f in TEXT_FIELDS:
		var key: String = str(f[0])
		var title: String = str(f[1])
		var maxlen: int = int(f[2])
		var row := UIFactory.hbox(10)
		var lbl := UIFactory.label(title, "MutedLabel", 13)
		lbl.custom_minimum_size.x = 150
		row.add_child(lbl)
		var edit := LineEdit.new()
		edit.text = str(cust.get(key, ""))
		edit.max_length = maxlen
		edit.placeholder_text = str(f[3])
		edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		edit.custom_minimum_size = Vector2(300, 42)
		row.add_child(edit)
		var save_btn := UIFactory.button("SAVE", "SmallButton", 42, 78)
		save_btn.pressed.connect(func() -> void:
			var ok := SaveManager.set_custom(_bus_id, key, edit.text)
			if ok:
				_set_msg("%s saved." % title.capitalize(), true)
			else:
				_set_msg("%s is not valid. Use %d–%d letters or digits." % [title, 2 if key != "plate" else 4, maxlen], false)
			_rebuild()
			bus_preview.emit(_bus_id))
		row.add_child(save_btn)
		_content.add_child(row)

func _swatch_name(list: Array, hex: String) -> String:
	for sw in list:
		if str(sw["color"]).to_upper() == hex.to_upper():
			return str(sw["name"])
	return hex

func _option_group(title: String, key: String, options: Dictionary, current: String) -> void:
	_content.add_child(UIFactory.label(title, "MutedLabel", 13))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var group := ButtonGroup.new()
	var order: Array = options.keys()
	for oid in order:
		var okey: String = str(oid)
		var opt: Dictionary = options[okey]
		var b := UIFactory.button(str(opt.get("name", okey)), "ChipButton", 38)
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = okey == current
		b.tooltip_text = str(opt.get("desc", opt.get("name", okey)))
		b.pressed.connect(func() -> void:
			if okey != current:
				_apply_custom(key, okey, "%s: %s" % [title, str(opt.get("name", okey))]))
		flow.add_child(b)
	_content.add_child(flow)

func _apply_custom(key: String, value: String, ok_text: String) -> void:
	var ok := SaveManager.set_custom(_bus_id, key, value)
	_set_msg(ok_text + " — saved." if ok else "Could not save that change.", ok)
	_rebuild()
	bus_preview.emit(_bus_id)

# ===========================================================================
# Drivers & passive income
# ===========================================================================

func _fill_drivers() -> void:
	var pending := SaveManager.pending_income()
	var drivers: Array = SaveManager.drivers()
	# Income card
	var top := UIFactory.panel("CardPanel")
	top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var th := UIFactory.hbox(16)
	top.add_child(th)
	var tv := UIFactory.vbox(4)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	th.add_child(tv)
	tv.add_child(UIFactory.label("DRIVER INCOME WAITING", "SmallLabel", 12, UIFactory.C_DIM))
	tv.add_child(UIFactory.label(GameData.format_money(int(floor(pending))), "BigMoneyLabel", 30, UIFactory.C_GOLD))
	tv.add_child(UIFactory.label("%d driver(s) earning ₹1,400 per minute each — even while the app is closed (offline income capped at 4 hours)." % drivers.size(), "SmallLabel", 12, UIFactory.C_MUTED))
	var collect := UIFactory.button("COLLECT", "PrimaryButton", 52, 190)
	collect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	collect.disabled = pending < 1.0
	collect.pressed.connect(func() -> void:
		var got := SaveManager.collect_driver_income()
		_set_msg("Collected %s from your drivers." % GameData.format_money(got), got > 0)
		_rebuild())
	th.add_child(collect)
	_content.add_child(top)

	# Hired drivers
	_content.add_child(UIFactory.label("YOUR DRIVERS", "SmallLabel", 12, UIFactory.C_AMBER))
	if drivers.is_empty():
		_content.add_child(UIFactory.label("No drivers hired yet. Buy a second bus in the showroom, then assign a driver to it here.", "MutedLabel", 13))
	else:
		for d in drivers:
			var dbid := str(d.get("bus_id", "ordinary"))
			var spec: Dictionary = GameData.get_bus(dbid)
			var card := UIFactory.panel("SoftPanel")
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var h := UIFactory.hbox(12)
			card.add_child(h)
			var sw := ColorRect.new()
			sw.color = UIFactory.to_color(str(spec["default_paint"]))
			sw.custom_minimum_size = Vector2(6, 0)
			h.add_child(sw)
			var v := UIFactory.vbox(2)
			v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(v)
			v.add_child(UIFactory.label(str(d.get("name", "Driver")), "SubheadingLabel", 16))
			v.add_child(UIFactory.label("Driving %s · earns ₹1,400 / min" % str(spec["name"]), "SmallLabel", 12, UIFactory.C_MUTED))
			var fire := UIFactory.button("DISMISS", "DangerButton", 40, 110)
			fire.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var driver_name := str(d.get("name", "Driver"))
			fire.pressed.connect(func() -> void:
				if SaveManager.fire_driver(dbid):
					_set_msg("%s was dismissed." % driver_name, true)
				_rebuild())
			h.add_child(fire)
			_content.add_child(card)

	# Hire candidates
	_content.add_child(UIFactory.label("HIRE A DRIVER  ·  %s ONE-TIME" % GameData.format_money(SaveManager.HIRE_COST), "SmallLabel", 12, UIFactory.C_AMBER))
	var free: Array = SaveManager.free_buses_for_drivers()
	if free.is_empty():
		var hint := UIFactory.label("Every spare bus already has a driver, or you own no spare bus. Buy another bus in the showroom, then make sure a different bus is your ACTIVE bus so this one stays free for a driver.", "MutedLabel", 13)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_content.add_child(hint)
	else:
		for fbid in free:
			var bid: String = str(fbid)
			var spec2: Dictionary = GameData.get_bus(bid)
			var card2 := UIFactory.panel("SoftPanel")
			card2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var h2 := UIFactory.hbox(12)
			card2.add_child(h2)
			var v2 := UIFactory.vbox(2)
			v2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h2.add_child(v2)
			v2.add_child(UIFactory.label(str(spec2["name"]), "SubheadingLabel", 16))
			v2.add_child(UIFactory.label("Idle in your garage · %d seats" % int(spec2["seats"]), "SmallLabel", 12, UIFactory.C_MUTED))
			var hire := UIFactory.button("HIRE DRIVER", "TealButton", 42, 150)
			hire.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			hire.disabled = SaveManager.get_money() < SaveManager.HIRE_COST
			hire.pressed.connect(func() -> void:
				var res := SaveManager.hire_driver(bid)
				_set_msg(str(res.get("reason", "")), bool(res.get("ok", false)))
				_rebuild())
			h2.add_child(hire)
			_content.add_child(card2)
		if SaveManager.get_money() < SaveManager.HIRE_COST:
			_content.add_child(UIFactory.label("Hiring costs %s — you need %s more." % [GameData.format_money(SaveManager.HIRE_COST), GameData.format_money(SaveManager.HIRE_COST - SaveManager.get_money())], "SmallLabel", 12, UIFactory.C_AMBER))

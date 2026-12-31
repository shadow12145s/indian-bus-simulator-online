extends Control
## Settings: audio, graphics, touch controls, camera defaults and controls reference.

signal navigate(screen: String)
signal launch_game(config: Dictionary)

const KEY_HELP := [
	["W / S", "Throttle / brake"],
	["A / D", "Steer left / right"],
	["Space", "Handbrake"],
	["E / Q", "Shift up / down (manual)"],
	["R", "Toggle reverse (below 7 km/h)"],
	["M", "Switch gearbox: manual / automatic"],
	["F", "Open / close doors (stopped)"],
	["L", "Headlights"],
	["T", "Indicator: left / right / off"],
	["Y", "Hazard lights"],
	["P", "Wipers"],
	["I", "Start / stop engine (ignition)"],
	["V", "Next camera"],
	["H", "Horn (hold)"],
	["Enter", "Open chat (online)"],
	["Esc", "Pause menu"],
]

var _body: HBoxContainer
var _msg: Label

func _ready() -> void:
	theme = UIFactory.make_theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()

func _build() -> void:
	add_child(MenuKit.scrim(false, 0.76))
	var m := UIFactory.margin(_build_root(), 30, 20, 30, 18)
	UIFactory.full_rect(m)
	add_child(m)

func _build_root() -> Control:
	var v := UIFactory.vbox(12)
	var header := UIFactory.screen_header("SETTINGS", "सेटिंग्स", "Tune audio, graphics, controls and touch layout. Changes are saved instantly.", func() -> void: navigate.emit("home"))
	header.add_child(UIFactory.spacer(true, false))
	var reset := UIFactory.button("RESET TO DEFAULTS", "GhostButton", 42, 200)
	reset.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	reset.pressed.connect(func() -> void:
		Settings.reset_defaults()
		_msg.text = "Settings restored to defaults."
		_fill())
	header.add_child(reset)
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
	# ---- Left column: audio + controls ------------------------------------
	var left_panel := UIFactory.panel("GlassPanel")
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(left_panel)
	var lscroll := UIFactory.scroll_box()
	left_panel.add_child(lscroll)
	var lv := UIFactory.vbox(10)
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lscroll.add_child(lv)
	lv.add_child(MenuKit.section("AUDIO"))
	_slider(lv, "Master volume", "master_volume", 0.0, 1.0, 0.05, "pct")
	_slider(lv, "Engine & vehicle sounds", "engine_volume", 0.0, 1.0, 0.05, "pct")
	_slider(lv, "Horns, rain & interface", "sfx_volume", 0.0, 1.0, 0.05, "pct")
	_slider(lv, "Background music", "music_volume", 0.0, 1.0, 0.05, "pct")
	_slider(lv, "World ambience", "ambience_volume", 0.0, 1.0, 0.05, "pct")
	lv.add_child(UIFactory.divider())
	lv.add_child(MenuKit.section("TOUCH CONTROLS"))
	_check(lv, "Show touch controls in game", "show_touch", "Turn off if you drive with a keyboard or gamepad.")
	_slider(lv, "Control size", "touch_scale", 0.75, 1.3, 0.05, "pct")
	_slider(lv, "Control opacity", "touch_opacity", 0.4, 1.0, 0.05, "pct")
	_check(lv, "Steering wheel on the left", "steer_on_left", "Off: steering wheel on the right, pedals on the left.")
	_option(lv, "Steering control style", "steer_mode", ["Steering Wheel", "Left / Right Buttons"], ["wheel", "buttons"], "Choose drag steering wheel or tap left/right buttons.")
	_slider(lv, "Steering sensitivity", "steer_sensitivity", 0.6, 1.4, 0.05, "x")
	lv.add_child(UIFactory.divider())
	lv.add_child(MenuKit.section("KEYBOARD CONTROLS"))
	var kgrid := GridContainer.new()
	kgrid.columns = 2
	kgrid.add_theme_constant_override("h_separation", 18)
	kgrid.add_theme_constant_override("v_separation", 4)
	for k in KEY_HELP:
		var key_lbl := UIFactory.label(str(k[0]), "SmallLabel", 12, UIFactory.C_AMBER)
		key_lbl.custom_minimum_size.x = 86
		kgrid.add_child(key_lbl)
		kgrid.add_child(UIFactory.label(str(k[1]), "SmallLabel", 12, UIFactory.C_TEXT))
	lv.add_child(kgrid)

	# ---- Right column: graphics + camera + about --------------------------
	var right_panel := UIFactory.panel("GlassPanel")
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(right_panel)
	var rscroll := UIFactory.scroll_box()
	right_panel.add_child(rscroll)
	var rv := UIFactory.vbox(10)
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rscroll.add_child(rv)
	rv.add_child(MenuKit.section("GRAPHICS"))
	_option(rv, "Quality preset", "quality", ["Low", "Medium", "High", "Ultra"], ["low", "medium", "high", "ultra"], "Low and Medium suit budget phones; High adds draw distance, denser traffic and sharper shadows; Ultra unlocks 4K shadow atlas, bloom, wet reflections, mist & max traffic.")
	_slider(rv, "3D render scale", "render_scale", 0.6, 1.0, 0.05, "pct")
	_slider(rv, "Rain particle budget", "rain_budget", 0.25, 2.0, 0.25, "x")
	_check(rv, "Dynamic shadows", "shadows", "Disable for extra speed on older devices.")
	_check(rv, "Wet road & water reflections", "reflections", "Fresnel sky/puddle reflections on rivers and rain-soaked asphalt.")
	_check(rv, "Cinematic bloom / glow", "bloom", "Soft highlight halo on headlights, streetlamps, sun & signals.")
	_check(rv, "Volumetric mist & light shafts", "volumetric_mist", "Drifting forest/river mist and atmospheric haze layers.")
	_check(rv, "Dynamic day-night cycle", "dynamic_cycle", "Slowly advances time of day during driving sessions.")
	_option(rv, "Frame rate target", "target_fps", ["30 FPS (Battery Saver)", "60 FPS (Balanced)", "90 FPS (Smooth)", "120 FPS (Flagship)"], [30, 60, 90, 120], "Caps frame rate for stable Android frame pacing and thermals.")
	_check(rv, "Show FPS counter", "show_fps", "")
	rv.add_child(UIFactory.divider())
	rv.add_child(MenuKit.section("DEFAULT GAME CAMERA"))
	_option(rv, "Starting camera", "camera_mode", BusCamera.MODE_NAMES, [0, 1, 2, 3, 4, 5], "Chase, Cockpit, Driver Seat, Front, Passenger and Cinematic. Cycle in-game with the CAM button or V.")
	rv.add_child(UIFactory.divider())
	rv.add_child(MenuKit.section("ABOUT"))
	rv.add_child(MenuKit.kv("Game", "%s  v%s" % [GameData.GAME_TITLE.capitalize(), GameData.GAME_VERSION]))
	rv.add_child(MenuKit.kv("Engine", "Godot %s" % str(Engine.get_version_info().get("string", "4.x"))))
	rv.add_child(MenuKit.kv("Renderer", "GL Compatibility (Android + desktop)"))
	rv.add_child(MenuKit.kv("Multiplayer", "Authoritative ENet server · UDP port %d" % GameData.DEFAULT_PORT))
	rv.add_child(MenuKit.kv("Save file", "user://profile.json"))
	var counts := AssetBank.baked_asset_count()
	var pack_text := "Baked HD pack active (%d textures, %d HDRI skies, %d audio, %d music tracks)." % [counts["textures"], counts["skies"], counts["audio"], counts["music"]] if AssetBank.has_baked_pack() else "Procedural fallback mode (no baked HD pack found)."
	var about := UIFactory.label(pack_text + " Fonts: Poppins and Noto Sans Devanagari (SIL Open Font License).", "SmallLabel", 12, UIFactory.C_MUTED)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(about)

func _fmt(mode: String, val: float) -> String:
	match mode:
		"pct":
			return "%d%%" % int(round(val * 100.0))
		"x":
			return "%.2fx" % val
		_:
			return str(val)

func _slider(parent: VBoxContainer, title: String, key: String, minv: float, maxv: float, step: float, mode: String) -> void:
	var wrap := UIFactory.vbox(2)
	var top := UIFactory.hbox(8)
	var lbl := UIFactory.label(title, "MutedLabel", 13)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(lbl)
	var val_lbl := UIFactory.label(_fmt(mode, float(Settings.get_value(key))), "SmallLabel", 13, UIFactory.C_AMBER)
	top.add_child(val_lbl)
	wrap.add_child(top)
	var s := HSlider.new()
	s.min_value = minv
	s.max_value = maxv
	s.step = step
	s.value = float(Settings.get_value(key))
	s.custom_minimum_size = Vector2(0, 26)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.focus_mode = Control.FOCUS_NONE
	s.value_changed.connect(func(val: float) -> void:
		Settings.set_value(key, val)
		val_lbl.text = _fmt(mode, val))
	wrap.add_child(s)
	parent.add_child(wrap)

func _check(parent: VBoxContainer, title: String, key: String, hint: String = "") -> void:
	var c := CheckButton.new()
	c.text = title
	c.button_pressed = bool(Settings.get_value(key))
	c.focus_mode = Control.FOCUS_NONE
	c.add_theme_font_size_override("font_size", 14)
	c.toggled.connect(func(on: bool) -> void: Settings.set_value(key, on))
	parent.add_child(c)
	if hint != "":
		var h := UIFactory.label(hint, "SmallLabel", 12, UIFactory.C_DIM)
		h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		parent.add_child(h)

func _option(parent: VBoxContainer, title: String, key: String, labels: Array, values: Array, hint: String = "") -> void:
	var lbl := UIFactory.label(title, "MutedLabel", 13)
	parent.add_child(lbl)
	var ob := OptionButton.new()
	ob.custom_minimum_size = Vector2(0, 42)
	ob.focus_mode = Control.FOCUS_NONE
	var sel := 0
	var cur: Variant = Settings.get_value(key)
	for i in range(labels.size()):
		ob.add_item(str(labels[i]), i)
		if str(values[i]) == str(cur):
			sel = i
	ob.selected = sel
	ob.item_selected.connect(func(idx: int) -> void:
		if idx >= 0 and idx < values.size():
			Settings.set_value(key, values[idx]))
	parent.add_child(ob)
	if hint != "":
		var h := UIFactory.label(hint, "SmallLabel", 12, UIFactory.C_DIM)
		h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		parent.add_child(h)

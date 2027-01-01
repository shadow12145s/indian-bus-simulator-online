extends Control
## Home screen v3.1: displays the official Indian Bus Simulator logo,
## sunset-lit hero 3D bus showroom, top currency/career strip, and sleek bottom action bar
## inspired by the supplied reference layout.

signal navigate(screen: String)
signal launch_game(config: Dictionary)

var _confirm_exit: Control

func _ready() -> void:
	theme = UIFactory.make_theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()

func _build() -> void:
	# Subtle bottom + left vignette so the 3D hero bus dominates the center viewport.
	var top_fade := ColorRect.new()
	top_fade.color = Color(0.02, 0.03, 0.07, 0.45)
	top_fade.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_fade.custom_minimum_size = Vector2(0, 88)
	top_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top_fade)

	var bot_fade := ColorRect.new()
	bot_fade.color = Color(0.02, 0.03, 0.07, 0.62)
	bot_fade.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_fade.offset_top = -126
	bot_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bot_fade)

	var m := UIFactory.margin(_build_body(), 28, 16, 28, 18)
	UIFactory.full_rect(m)
	add_child(m)
	_confirm_exit = _build_exit_confirm()
	add_child(_confirm_exit)

func _build_body() -> Control:
	var root := UIFactory.vbox(0)
	UIFactory.full_rect(root)

	# --- Top bar: Official Logo + Currency / Career Pills -------------------
	var top := UIFactory.hbox(12)
	root.add_child(top)

	var logo_rect := TextureRect.new()
	logo_rect.name = "GameLogo"
	logo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo_rect.custom_minimum_size = Vector2(180, 96)
	var logo_tex := _load_logo()
	if logo_tex != null:
		logo_rect.texture = logo_tex
	top.add_child(logo_rect)

	var brand_v := UIFactory.vbox(2)
	brand_v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var ver_row := UIFactory.hbox(8)
	ver_row.add_child(UIFactory.chip("OPEN-WORLD BUS SIM", UIFactory.C_AMBER, true))
	ver_row.add_child(UIFactory.chip("v" + GameData.GAME_VERSION, UIFactory.C_MUTED, false))
	brand_v.add_child(ver_row)
	var spec := SaveManager.selected_bus_spec()
	brand_v.add_child(UIFactory.label("YOUR BUS: %s  (%d seats · %d km/h)" % [str(spec["name"]), int(spec["seats"]), int(spec["top_speed_kph"])], "SmallLabel", 12, Color("#F3F6FC")))
	brand_v.add_child(UIFactory.label("भारत की सड़कों पर · अपनी बस, अपना साम्राज्य", "HindiLabel", 13, UIFactory.C_GOLD))
	top.add_child(brand_v)

	top.add_child(UIFactory.spacer(true, false))

	var pending := SaveManager.pending_income()
	var trips := int(SaveManager.profile.get("stats", {}).get("trips", 0))
	top.add_child(_stat_pill("BALANCE", GameData.format_money(SaveManager.get_money()), UIFactory.C_GOLD))
	top.add_child(_stat_pill("LEVEL", "Lv %d" % SaveManager.get_level(), UIFactory.C_TEAL))
	top.add_child(_stat_pill("FLEET", "%d / 8" % (SaveManager.profile.get("owned_buses", {}) as Dictionary).size(), UIFactory.C_BLUE))
	if pending >= 1.0:
		top.add_child(_stat_pill("INCOME", GameData.format_money(int(pending)), UIFactory.C_GREEN))
	else:
		top.add_child(_stat_pill("SHIFTS", str(trips), UIFactory.C_TEXT))

	# Open middle showcase so the sunset-lit 3D bus shines unobstructed
	root.add_child(UIFactory.spacer(true, true))

	# --- Bottom Reference Action Bar ---------------------------------------
	var bar := UIFactory.hbox(10)
	root.add_child(bar)

	var settings_btn := UIFactory.button("SETTINGS", "GhostButton", 54, 134)
	settings_btn.add_theme_stylebox_override("normal", UIFactory.stylebox(Color(0.09, 0.34, 0.72, 0.92), 10, Color(0.45, 0.72, 1.0, 0.85), 2, 12, 8, 4, Color(0, 0, 0, 0.35)))
	settings_btn.pressed.connect(func() -> void: navigate.emit("settings"))
	bar.add_child(settings_btn)

	var garage_btn := UIFactory.button("GARAGE", "GhostButton", 54, 130)
	garage_btn.add_theme_stylebox_override("normal", UIFactory.stylebox(Color(0.11, 0.38, 0.78, 0.92), 10, Color(0.48, 0.75, 1.0, 0.85), 2, 12, 8, 4, Color(0, 0, 0, 0.35)))
	garage_btn.pressed.connect(func() -> void: navigate.emit("garage"))
	bar.add_child(garage_btn)

	var show_btn := UIFactory.button("SHOWROOM", "GhostButton", 54, 146)
	show_btn.add_theme_stylebox_override("normal", UIFactory.stylebox(Color(0.38, 0.17, 0.68, 0.92), 10, Color(0.75, 0.56, 1.0, 0.85), 2, 12, 8, 4, Color(0, 0, 0, 0.35)))
	show_btn.pressed.connect(func() -> void: navigate.emit("buses"))
	bar.add_child(show_btn)

	var online_btn := UIFactory.button("ONLINE (20)", "TealButton", 54, 152)
	online_btn.pressed.connect(func() -> void: navigate.emit("online"))
	bar.add_child(online_btn)

	var profile_btn := UIFactory.button("PROFILE", "GhostButton", 54, 120)
	profile_btn.pressed.connect(func() -> void: navigate.emit("profile"))
	bar.add_child(profile_btn)

	var exit_btn := UIFactory.button("EXIT", "DangerButton", 54, 86)
	exit_btn.pressed.connect(_ask_exit)
	bar.add_child(exit_btn)

	bar.add_child(UIFactory.spacer(true, false))

	var play_btn := UIFactory.button(">>  PLAY", "PrimaryButton", 62, 232)
	play_btn.add_theme_font_size_override("font_size", 24)
	play_btn.add_theme_stylebox_override("normal", UIFactory.stylebox(Color(0.98, 0.68, 0.08, 0.98), 12, Color(1.0, 0.92, 0.58, 1.0), 3, 18, 10, 8, Color(0.98, 0.58, 0.0, 0.45)))
	play_btn.pressed.connect(func() -> void: navigate.emit("play"))
	bar.add_child(play_btn)

	return root

func _load_logo() -> Texture2D:
	if ResourceLoader.exists("res://assets/logo.jpg"):
		var res := ResourceLoader.load("res://assets/logo.jpg")
		if res is Texture2D:
			return res
	if FileAccess.file_exists("res://assets/logo.jpg"):
		var img := Image.load_from_file("res://assets/logo.jpg")
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null

func _stat_pill(title: String, value: String, color: Color) -> PanelContainer:
	var p := UIFactory.panel("SoftPanel")
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.custom_minimum_size.x = 104
	var v := UIFactory.vbox(0)
	v.add_child(UIFactory.label(title, "SmallLabel", 10, UIFactory.C_DIM))
	v.add_child(UIFactory.label(value, "SubheadingLabel", 15, color))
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

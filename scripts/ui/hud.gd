class_name GameHud
extends CanvasLayer
## In-game HUD: route objective, passengers/satisfaction, money, weather/time,
## live minimap, custom speedometer, touch controls, online chat, pause menu and
## route results sheet. Runs with PROCESS_MODE_ALWAYS so pause menus stay usable.

signal pause_requested(paused: bool)
signal restart_requested()
signal leave_requested()
signal chat_submitted(text: String)
signal touch_action(action: String)
signal horn_changed(held: bool)

var bus: BusController
var route_manager: RouteManager
var passengers: PassengerSystem
var weather: WeatherController
var camera: BusCamera
var is_online := false
var online_players := 1
var online_status := ""
var touch: TouchControls
var minimap: Minimap
var speedo: Speedometer

var _root: Control
var _route_label: Label
var _objective_label: Label
var _progress: ProgressBar
var _passenger_label: Label
var _satisfaction_label: Label
var _fare_label: Label
var _money_label: Label
var _env_label: Label
var _online_label: Label
var _fps_label: Label
var _hint_panel: PanelContainer
var _hint_label: Label
var _hint_timer := 0.0
var _status_panel: PanelContainer
var _status_label: Label
var _pause_overlay: Control
var _pause_buttons: VBoxContainer
var _results_overlay: Control
var _results_box: VBoxContainer
var _chat_button: Button
var _chat_panel: PanelContainer
var _chat_log: VBoxContainer
var _chat_scroll: ScrollContainer
var _chat_input: LineEdit
var _chat_send: Button
var _retry_btn: Button
var _refresh_timer := 0.0
var _rpm_flash := 0.0
var _satisfaction_value := 82.0
var _fares_value := 0

func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()

func _build() -> void:
	_root = Control.new()
	_root.name = "HudRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build_top_left()
	_build_top_right()
	_build_minimap()
	_build_bottom()
	_build_hint()
	_build_status()
	_build_chat()
	_build_touch()
	_build_pause()
	_build_results()

# ---------------------------------------------------------------------------
# Panels
# ---------------------------------------------------------------------------

func _label(text: String, variation: String = "", size: int = 0, color: Variant = null) -> Label:
	return UIFactory.label(text, variation, size, color)

func _build_top_left() -> void:
	var panel := UIFactory.panel("HudPanel")
	panel.name = "RoutePanel"
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	panel.position = Vector2(18, 16)
	panel.custom_minimum_size = Vector2(392, 0)
	_root.add_child(panel)
	var v := UIFactory.vbox(6)
	panel.add_child(v)
	var top := UIFactory.hbox(8)
	v.add_child(top)
	top.add_child(UIFactory.chip("SHIFT", UIFactory.C_AMBER, true))
	_route_label = _label("City Express", "SubheadingLabel", 16)
	_route_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_route_label)
	_fps_label = _label("", "SmallLabel", 11, UIFactory.C_DIM)
	top.add_child(_fps_label)
	_objective_label = _label("Drive to the next stop", "CenterLabel", 15, UIFactory.C_TEXT)
	_objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_objective_label.custom_minimum_size.x = 350
	_objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(_objective_label)
	_progress = ProgressBar.new()
	_progress.min_value = 0.0
	_progress.max_value = 1.0
	_progress.value = 0.0
	_progress.show_percentage = false
	_progress.custom_minimum_size = Vector2(0, 10)
	v.add_child(_progress)
	var row := UIFactory.hbox(14)
	v.add_child(row)
	_passenger_label = _label("PASSENGERS  0 / 52", "SmallLabel", 12, UIFactory.C_TEXT)
	row.add_child(_passenger_label)
	_satisfaction_label = _label("SATISFACTION  82%", "SmallLabel", 12, UIFactory.C_GREEN)
	row.add_child(_satisfaction_label)
	_fare_label = _label("FARES  ₹0", "SmallLabel", 12, UIFactory.C_GOLD)
	_fare_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fare_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_fare_label)

func _build_top_right() -> void:
	var panel := UIFactory.panel("HudPanel")
	panel.name = "InfoPanel"
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	panel.position = Vector2(-336, 16)
	panel.custom_minimum_size = Vector2(318, 0)
	_root.add_child(panel)
	var v := UIFactory.vbox(6)
	panel.add_child(v)
	var row := UIFactory.hbox(8)
	v.add_child(row)
	_env_label = _label("Sunny  ·  Afternoon", "SmallLabel", 12, UIFactory.C_TEXT)
	_env_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_env_label)
	var cam_btn := UIFactory.button("CAM", "SmallButton", 32, 52)
	cam_btn.pressed.connect(func() -> void: touch_action.emit("camera"))
	row.add_child(cam_btn)
	var pause_btn := UIFactory.button("II", "SmallButton", 32, 46)
	pause_btn.tooltip_text = "Pause"
	pause_btn.pressed.connect(_open_pause)
	row.add_child(pause_btn)
	var row2 := UIFactory.hbox(8)
	v.add_child(row2)
	_money_label = _label("₹35,000", "PriceLabel", 18, UIFactory.C_GOLD)
	_money_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_child(_money_label)
	_online_label = _label("", "SmallLabel", 12, UIFactory.C_TEAL)
	_online_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row2.add_child(_online_label)
	_online_label.visible = false

func _build_minimap() -> void:
	minimap = Minimap.new()
	minimap.name = "Minimap"
	minimap.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	minimap.position = Vector2(-234, 108)
	minimap.size = Vector2(214, 186)
	_root.add_child(minimap)

func _build_bottom() -> void:
	speedo = Speedometer.new()
	speedo.name = "Speedometer"
	speedo.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	speedo.position = Vector2(-118, -186)
	speedo.size = Vector2(236, 168)
	_root.add_child(speedo)

func _build_hint() -> void:
	_hint_panel = UIFactory.panel("WarnPanel")
	_hint_panel.name = "HintToast"
	_hint_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_hint_panel.position = Vector2(-280, 96)
	_hint_panel.custom_minimum_size = Vector2(560, 0)
	_hint_panel.modulate.a = 0.0
	_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hint_panel)
	_hint_label = _label("", "CenterLabel", 14, Color("#FFE8C2"))
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.custom_minimum_size.x = 520
	_hint_panel.add_child(_hint_label)

func _build_status() -> void:
	_status_panel = UIFactory.panel("HudPanel")
	_status_panel.name = "StatusBanner"
	_status_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_status_panel.position = Vector2(-210, 16)
	_status_panel.custom_minimum_size = Vector2(420, 0)
	_status_panel.visible = false
	_status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_status_panel)
	_status_label = _label("", "CenterLabel", 13, UIFactory.C_TEAL)
	_status_panel.add_child(_status_label)

func _build_chat() -> void:
	_chat_button = UIFactory.button("CHAT", "SmallButton", 36, 82)
	_chat_button.name = "ChatToggle"
	_chat_button.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_chat_button.position = Vector2(18, 152)
	_chat_button.visible = false
	_chat_button.pressed.connect(_toggle_chat)
	_root.add_child(_chat_button)
	_chat_panel = UIFactory.panel("HudPanel")
	_chat_panel.name = "ChatPanel"
	_chat_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_chat_panel.position = Vector2(18, 194)
	_chat_panel.custom_minimum_size = Vector2(360, 216)
	_chat_panel.visible = false
	_root.add_child(_chat_panel)
	var v := UIFactory.vbox(6)
	_chat_panel.add_child(v)
	var head := UIFactory.hbox(6)
	v.add_child(head)
	var title := _label("ROOM CHAT", "SmallLabel", 12, UIFactory.C_AMBER)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close_btn := UIFactory.button("×", "SmallButton", 28, 32)
	close_btn.pressed.connect(_toggle_chat)
	head.add_child(close_btn)
	_chat_scroll = UIFactory.scroll_box()
	_chat_scroll.custom_minimum_size = Vector2(330, 112)
	v.add_child(_chat_scroll)
	_chat_log = UIFactory.vbox(2)
	_chat_log.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chat_scroll.add_child(_chat_log)
	var row := UIFactory.hbox(6)
	v.add_child(row)
	_chat_input = LineEdit.new()
	_chat_input.placeholder_text = "Type a message…"
	_chat_input.max_length = NetRules.MAX_CHAT_LEN
	_chat_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chat_input.custom_minimum_size.y = 38
	_chat_input.text_submitted.connect(_submit_chat)
	_chat_input.focus_exited.connect(_on_chat_focus_exited)
	row.add_child(_chat_input)
	_chat_send = UIFactory.button("SEND", "TealButton", 38, 68)
	_chat_send.pressed.connect(func() -> void: _submit_chat(_chat_input.text))
	row.add_child(_chat_send)

func _build_touch() -> void:
	touch = TouchControls.new()
	touch.name = "TouchControls"
	_root.add_child(touch)
	touch.action_pressed.connect(func(a: String) -> void: touch_action.emit(a))
	touch.horn_changed.connect(func(held: bool) -> void: horn_changed.emit(held))

func _build_pause() -> void:
	_pause_overlay = ColorRect.new()
	_pause_overlay.name = "PauseOverlay"
	_pause_overlay.color = Color(0.01, 0.02, 0.04, 0.72)
	_pause_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_overlay.visible = false
	_root.add_child(_pause_overlay)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.add_child(center)
	var sheet := UIFactory.panel("SheetPanel")
	sheet.custom_minimum_size = Vector2(560, 0)
	center.add_child(sheet)
	var v := UIFactory.vbox(12)
	sheet.add_child(v)
	v.add_child(_label("PAUSED", "TitleLabel", 34))
	v.add_child(_label("शिफ्ट रुका हुआ है  ·  Take a chai break", "HindiLabel", 14, UIFactory.C_MUTED))
	v.add_child(UIFactory.divider())
	_pause_buttons = UIFactory.vbox(10)
	v.add_child(_pause_buttons)
	var resume := UIFactory.button("▶  RESUME DRIVE", "PrimaryButton", 54)
	resume.pressed.connect(_close_pause)
	_pause_buttons.add_child(resume)
	_retry_btn = UIFactory.button("↻  RESTART SHIFT", "", 48)
	_retry_btn.pressed.connect(func() -> void:
		_close_pause(false)
		restart_requested.emit())
	_pause_buttons.add_child(_retry_btn)
	var leave := UIFactory.button("EXIT TO MAIN MENU", "DangerButton", 48)
	leave.pressed.connect(func() -> void: leave_requested.emit())
	_pause_buttons.add_child(leave)
	v.add_child(UIFactory.divider())
	var keys := _label("Keyboard: W/S throttle & brake · A/D steer · Space handbrake · E/Q gears · R reverse · F doors · L lights · T indicators · V camera · H horn · Enter chat", "SmallLabel", 12, UIFactory.C_MUTED)
	keys.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	keys.custom_minimum_size.x = 510
	v.add_child(keys)

func _build_results() -> void:
	_results_overlay = ColorRect.new()
	_results_overlay.name = "ResultsOverlay"
	_results_overlay.color = Color(0.01, 0.02, 0.04, 0.80)
	_results_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_results_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_results_overlay.visible = false
	_root.add_child(_results_overlay)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_results_overlay.add_child(center)
	var sheet := UIFactory.panel("SheetPanel")
	sheet.custom_minimum_size = Vector2(680, 0)
	center.add_child(sheet)
	var scroll := UIFactory.scroll_box()
	scroll.custom_minimum_size = Vector2(630, 540)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sheet.add_child(scroll)
	_results_box = UIFactory.vbox(12)
	_results_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_results_box)

# ---------------------------------------------------------------------------
# Public API
# ---------------------------------------------------------------------------

func bind_world(p_bus: BusController, p_route: RouteManager, p_passengers: PassengerSystem, p_weather: WeatherController, p_camera: BusCamera, p_online: bool) -> void:
	bus = p_bus
	route_manager = p_route
	passengers = p_passengers
	weather = p_weather
	camera = p_camera
	is_online = p_online
	if _chat_button != null:
		_chat_button.visible = p_online
	_retry_btn.visible = not p_online
	if route_manager != null:
		for sig in [["hint", "_on_route_hint"], ["objective_changed", "_on_route_changed"], ["route_completed", "_on_route_completed"], ["route_rejected", "_on_route_rejected"]]:
			var sname: String = sig[0]
			var mname: String = sig[1]
			if not route_manager.is_connected(sname, Callable(self, mname)):
				route_manager.connect(sname, Callable(self, mname))
	# Chat wiring (online only)
	if is_online:
		if not NetworkManager.chat_received.is_connected(_on_chat_received):
			NetworkManager.chat_received.connect(_on_chat_received)
		if not NetworkManager.room_left.is_connected(_on_room_left):
			NetworkManager.room_left.connect(_on_room_left)
		if not NetworkManager.kicked.is_connected(_on_kicked):
			NetworkManager.kicked.connect(_on_kicked)
		if not NetworkManager.reconnecting.is_connected(_on_reconnecting):
			NetworkManager.reconnecting.connect(_on_reconnecting)
		if not NetworkManager.reconnected.is_connected(_on_reconnected):
			NetworkManager.reconnected.connect(_on_reconnected)
		_set_route_name("ONLINE  ·  " + str(GameData.get_route(str(NetworkManager.room_info.get("route_id", "city_express")))["name"]))
	else:
		_route_label.text = ""
	if touch != null:
		touch.action_pressed.connect(_on_touch_action_refresh)
	_refresh_static()

func _on_touch_action_refresh(_a: String) -> void:
	pass

func _process(delta: float) -> void:
	if _hint_timer > 0.0:
		_hint_timer -= delta
		if _hint_timer <= 0.0:
			var tw := create_tween()
			tw.tween_property(_hint_panel, "modulate:a", 0.0, 0.4)
	if bus == null or not is_instance_valid(bus):
		return
	# Hint fade in
	if _hint_timer > 0.0 and _hint_panel.modulate.a < 0.99:
		_hint_panel.modulate.a = move_toward(_hint_panel.modulate.a, 1.0, delta * 6.0)
	_refresh_timer -= delta
	if _refresh_timer <= 0.0:
		_refresh_timer = 0.08
		_refresh_static()
	_refresh_speed()

func _refresh_static() -> void:
	if bus == null or not is_instance_valid(bus):
		return
	if route_manager != null and is_instance_valid(route_manager):
		if route_manager.phase == RouteManager.Phase.NONE or route_manager.phase == RouteManager.Phase.DONE:
			if not is_online:
				_route_label.text = "FREE ROAM" if route_manager.route_id == "free_roam" else str(route_manager.route.get("name", "Shift"))
			_objective_label.text = "Free roam — explore the highways, village and forest." if route_manager.route_id == "free_roam" else "Shift complete!"
			_progress.value = 0.0 if route_manager.route_id == "free_roam" else route_manager.overall_fraction()
		else:
			if not is_online:
				_route_label.text = "%s  ·  %s" % [str(route_manager.route.get("name", "Shift")), str(route_manager.route.get("hindi", ""))]
			_objective_label.text = route_manager.objective_text()
			_progress.value = route_manager.overall_fraction()
		if _fares_value != route_manager.fares_earned:
			_fares_value = route_manager.fares_earned
			_fare_label.text = "FARES  " + GameData.format_money(_fares_value)
		if not is_equal_approx(_satisfaction_value, route_manager.satisfaction):
			_satisfaction_value = route_manager.satisfaction
			_satisfaction_label.text = "SATISFACTION  %d%%" % int(round(_satisfaction_value))
			_satisfaction_label.add_theme_color_override("font_color", UIFactory.C_GREEN if _satisfaction_value >= 75.0 else (UIFactory.C_AMBER if _satisfaction_value >= 50.0 else UIFactory.C_RED))
	if passengers != null and is_instance_valid(passengers):
		_passenger_label.text = "PASSENGERS  %d / %d" % [passengers.on_board(), passengers.capacity]
	_money_label.text = GameData.format_money(SaveManager.get_money())
	if weather != null and is_instance_valid(weather):
		var wn: String = str(GameData.WEATHERS[weather.weather_id]["name"])
		var tn: String = str(GameData.TIMES[weather.time_id]["name"])
		_env_label.text = "%s  ·  %s" % [wn, tn]
	if _online_label.visible:
		_online_label.text = "%d online · %d ms" % [online_players, NetworkManager.latency_ms]
	_fps_label.text = ("%d FPS" % int(Engine.get_frames_per_second())) if bool(Settings.get_value("show_fps")) else ""
	if minimap != null:
		minimap.player_pos = bus.global_position
		minimap.player_yaw = bus.rotation.y
		minimap.traffic_points.clear()
		if route_manager != null and route_manager.phase != RouteManager.Phase.DONE and route_manager.phase != RouteManager.Phase.NONE:
			minimap.target_pos = route_manager.next_stop_world()
			minimap.has_target = true
		else:
			minimap.has_target = false

func _refresh_speed() -> void:
	if speedo == null:
		return
	speedo.speed_kph = absf(bus.speed) * 3.6
	speedo.max_kph = maxf(60.0, ceil((bus.top_speed_kph + 8.0) / 20.0) * 20.0)
	speedo.rpm = bus.engine_rpm
	speedo.redline = bus.redline_rpm
	speedo.gear_label = bus.gear_label()
	speedo.gear_mode = "AUTO" if bus.gearbox == "automatic" else "MANUAL"
	speedo.indicator_left = bus.indicator_left
	speedo.indicator_right = bus.indicator_right
	speedo.hazard = bus.hazard_on
	speedo.door_open = bus.door_open
	speedo.lights_on = bus.lights_on
	speedo.handbrake = bus.handbrake_input
	speedo.engine_on = bus.engine_on
	speedo.fuel_pct = bus.fuel
	speedo.is_electric = bus.engine_type == "electric"
	speedo.condition_pct = bus.condition
	if touch != null:
		touch.state_flags["engine_on"] = bus.engine_on
		touch.state_flags["ind_left"] = bus.indicator_left
		touch.state_flags["ind_right"] = bus.indicator_right
		touch.state_flags["hazard"] = bus.hazard_on
		touch.state_flags["doors"] = bus.door_open
		touch.state_flags["lights"] = bus.lights_on
		touch.state_flags["wipers"] = bus.wipers_on
		touch.state_flags["reverse"] = bus.gear == -1

func _set_route_name(text: String) -> void:
	_route_label.text = text

# ---------------------------------------------------------------------------
# Hints / status / chat
# ---------------------------------------------------------------------------

func show_hint(text: String, seconds: float = 3.6, style: String = "WarnPanel") -> void:
	if _hint_label == null:
		return
	_hint_label.text = text
	if _hint_panel.get_theme_stylebox("panel") != null and style != "":
		_hint_panel.theme_type_variation = style
	_hint_timer = seconds
	_hint_panel.modulate.a = 1.0

func _on_route_hint(text: String) -> void:
	show_hint(text, 3.6)

func _on_route_changed() -> void:
	_refresh_timer = 0.0

func set_status(text: String) -> void:
	online_status = text
	if _status_panel != null:
		_status_panel.visible = text != ""
		_status_label.text = text

func _on_reconnecting(attempt: int) -> void:
	set_status("Reconnecting to server… attempt %d" % attempt)

func _on_reconnected() -> void:
	set_status("Reconnected — online driving resumed.")
	show_hint("Back online! Your room and position were restored.", 4.0, "GoodPanel")
	var t := get_tree().create_timer(4.0, true, false, true)
	t.timeout.connect(func() -> void:
		if online_status.begins_with("Reconnected"):
			set_status(""))

func _on_room_left(reason: String) -> void:
	if reason != "left" and is_online:
		show_hint("Removed from room: " + reason.replace("_", " "), 4.0)
		leave_requested.emit()

func _on_kicked(reason: String) -> void:
	show_hint("Kicked by server: " + reason, 4.0)
	leave_requested.emit()

func _toggle_chat() -> void:
	if _chat_panel == null:
		return
	_chat_panel.visible = not _chat_panel.visible
	if _chat_panel.visible:
		_chat_input.grab_focus()
		if touch != null:
			touch.set_enabled(false)
	else:
		_chat_input.release_focus()
		if touch != null:
			touch.set_enabled(true)

func open_chat() -> void:
	if not is_online:
		return
	_chat_panel.visible = true
	_chat_button.visible = false
	_chat_input.grab_focus()
	if touch != null:
		touch.set_enabled(false)

func close_chat() -> void:
	if _chat_panel == null:
		return
	if _chat_panel.visible:
		_chat_panel.visible = false
		_chat_input.release_focus()
		if touch != null and not _pause_overlay.visible and not _results_overlay.visible:
			touch.set_enabled(true)
	if _chat_button != null:
		_chat_button.visible = is_online

func is_chat_open() -> bool:
	return _chat_panel != null and _chat_panel.visible

func _on_chat_focus_exited() -> void:
	# Keep the log open if a send button tap moved focus; input loss alone hides nothing.
	pass

func _submit_chat(text: String) -> void:
	var clean := NetRules.sanitize_chat(text)
	if clean.strip_edges() == "":
		close_chat()
		return
	chat_submitted.emit(clean)
	_chat_input.text = ""
	close_chat()

func _on_chat_received(entry: Dictionary) -> void:
	if _chat_log == null:
		return
	var line := RichTextLabel.new()
	line.bbcode_enabled = true
	line.fit_content = true
	line.scroll_active = false
	line.custom_minimum_size.x = 310
	line.add_theme_font_size_override("normal_font_size", 12)
	line.add_theme_font_override("normal_font", UIFactory.font("regular"))
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if bool(entry.get("system", false)):
		line.text = "[color=#FFD166]• %s[/color]" % str(entry.get("text", ""))
	else:
		line.text = "[color=#7DD3FC][b]%s[/b][/color]  %s" % [str(entry.get("from", "Driver")), str(entry.get("text", ""))]
	_chat_log.add_child(line)
	while _chat_log.get_child_count() > 40:
		var old := _chat_log.get_child(0)
		_chat_log.remove_child(old)
		old.queue_free()
	var scroll_to_bottom := func() -> void:
		if is_instance_valid(_chat_scroll):
			await get_tree().process_frame
			if is_instance_valid(_chat_scroll):
				_chat_scroll.scroll_vertical = int(_chat_scroll.get_v_scroll_bar().max_value)
	scroll_to_bottom.call_deferred()
	if not _chat_panel.visible:
		show_hint("%s: %s" % [str(entry.get("from", "Room")) if not bool(entry.get("system", false)) else "Room", str(entry.get("text", ""))], 3.0, "HudPanel")

func _on_route_rejected(reason: String) -> void:
	show_hint("Route not confirmed: " + reason, 5.0, "DangerPanel")

# ---------------------------------------------------------------------------
# Pause
# ---------------------------------------------------------------------------

func _open_pause() -> void:
	if _results_overlay.visible or _pause_overlay.visible:
		return
	close_chat()
	_pause_overlay.visible = true
	if touch != null:
		touch.set_enabled(false)
	pause_requested.emit(true)

func _close_pause(emit_signal: bool = true) -> void:
	if not _pause_overlay.visible:
		return
	_pause_overlay.visible = false
	if touch != null:
		touch.set_enabled(true)
	if emit_signal:
		pause_requested.emit(false)

func is_paused_menu_open() -> bool:
	return _pause_overlay.visible

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.is_action_pressed("pause_game"):
			if is_chat_open():
				close_chat()
				get_viewport().set_input_as_handled()
			elif _results_overlay.visible:
				return
			elif _pause_overlay.visible:
				_close_pause()
				get_viewport().set_input_as_handled()
			else:
				_open_pause()
				get_viewport().set_input_as_handled()
		elif event.is_action_pressed("chat"):
			if is_online and not _results_overlay.visible and not _pause_overlay.visible:
				if not is_chat_open():
					open_chat()
				else:
					_submit_chat(_chat_input.text)
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if is_chat_open():
			# Tapping outside the chat panel closes it (mouse users on desktop).
			var mp: Vector2 = event.position
			var r := Rect2(_chat_panel.global_position, _chat_panel.size).grow(10.0)
			if not r.has_point(mp) and not Rect2(_chat_button.global_position, _chat_button.size).grow(6.0).has_point(mp):
				close_chat()

# ---------------------------------------------------------------------------
# Results
# ---------------------------------------------------------------------------

func show_results(summary: Dictionary) -> void:
	_results_overlay.visible = true
	if touch != null:
		touch.set_enabled(false)
	close_chat()
	UIFactory.clear(_results_box)
	var online: bool = bool(summary.get("online", false))
	_results_box.add_child(_label("SHIFT COMPLETE", "TitleLabel", 32, UIFactory.C_GOLD))
	_results_box.add_child(_label("%s  ·  %s" % [str(summary.get("route_name", "Route")), "Online validated" if online else "Career shift"], "MutedLabel", 14))
	_results_box.add_child(UIFactory.divider())
	# Payout breakdown
	var pay := UIFactory.panel("SoftPanel")
	_results_box.add_child(pay)
	var pv := UIFactory.vbox(8)
	pay.add_child(pv)
	var rows := [
		["Base route payout", int(summary.get("base", 0)), UIFactory.C_TEXT],
		["Passenger fares (%d tickets)" % int(summary.get("fares", 0)), int(summary.get("fares", 0)), UIFactory.C_TEXT],
		["Satisfaction bonus (%d%%)" % int(round(float(summary.get("satisfaction", 0.0)))), int(summary.get("satisfaction_bonus", 0)), UIFactory.C_TEXT],
		["Perfect stop bonus (%d × ₹750)" % int(summary.get("perfect_stops", 0)), int(summary.get("perfect_bonus", 0)), UIFactory.C_TEXT],
	]
	for r in rows:
		var h := UIFactory.hbox(10)
		var left := _label(str(r[0]), "MutedLabel", 14)
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(left)
		h.add_child(_label("+ " + GameData.format_money(int(r[1])), "SubheadingLabel", 15, r[2]))
		pv.add_child(h)
	pv.add_child(UIFactory.divider())
	var total_row := UIFactory.hbox(10)
	var tl := _label("TOTAL EARNINGS", "SubheadingLabel", 17)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	total_row.add_child(tl)
	total_row.add_child(_label(GameData.format_money(int(summary.get("total", 0))), "BigMoneyLabel", 30, UIFactory.C_GOLD))
	pv.add_child(total_row)
	# Stats grid
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_results_box.add_child(grid)
	grid.add_child(UIFactory.stat_tile("PASSENGERS", str(int(summary.get("passengers", 0))), UIFactory.C_TEXT, 190))
	grid.add_child(UIFactory.stat_tile("PERFECT STOPS", str(int(summary.get("perfect_stops", 0))), UIFactory.C_GREEN, 190))
	grid.add_child(UIFactory.stat_tile("DISTANCE", "%.1f km" % float(summary.get("distance_km", 0.0)), UIFactory.C_BLUE, 190))
	grid.add_child(UIFactory.stat_tile("SATISFACTION", "%d%%" % int(round(float(summary.get("satisfaction", 0.0)))), UIFactory.C_GREEN if float(summary.get("satisfaction", 0.0)) >= 75.0 else UIFactory.C_AMBER, 190))
	grid.add_child(UIFactory.stat_tile("COLLISIONS", str(int(summary.get("collisions", 0))), UIFactory.C_RED if int(summary.get("collisions", 0)) > 0 else UIFactory.C_GREEN, 190))
	grid.add_child(UIFactory.stat_tile("XP EARNED", "+%d XP" % int(summary.get("xp", 0)), UIFactory.C_TEAL, 190))
	# Level progress
	var lvl: int = int(summary.get("new_level", SaveManager.get_level()))
	var prog := SaveManager.xp_progress()
	_results_box.add_child(_label("DRIVER LEVEL %d  ·  %d / %d XP to next level" % [lvl, int(prog["into"]), int(prog["needed"])], "SmallLabel", 12, UIFactory.C_MUTED))
	var pb := ProgressBar.new()
	pb.min_value = 0.0
	pb.max_value = 1.0
	pb.value = float(prog["ratio"])
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(0, 10)
	_results_box.add_child(pb)
	if bool(summary.get("leveled_up", false)):
		_results_box.add_child(_label("LEVEL UP! You reached Driver Level %d — new buses and routes may be unlocked." % lvl, "GoodLabel", 15, UIFactory.C_GREEN))
	# Buttons
	var btn_row := UIFactory.hbox(10)
	_results_box.add_child(btn_row)
	var again := UIFactory.button("↻  DRIVE AGAIN", "GhostButton", 52, 200)
	again.disabled = online
	if online:
		again.tooltip_text = "Leave the online room to drive this route again."
	again.pressed.connect(func() -> void:
		hide_results()
		restart_requested.emit())
	btn_row.add_child(again)
	var cont := UIFactory.button("COLLECT & CONTINUE  →", "PrimaryButton", 52)
	cont.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cont.pressed.connect(func() -> void:
		hide_results()
		if online:
			NetworkManager.leave_room()
		leave_requested.emit())
	btn_row.add_child(cont)

func hide_results() -> void:
	_results_overlay.visible = false
	if touch != null and not _pause_overlay.visible:
		touch.set_enabled(true)

func _on_route_completed(summary: Dictionary) -> void:
	show_results(summary)

func is_results_visible() -> bool:
	return _results_overlay.visible

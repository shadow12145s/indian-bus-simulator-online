extends Control
## Online multiplayer: connect to a real ENet server, browse/create/join rooms,
## then wait in the room lobby until the host starts the convoy.

signal navigate(screen: String)
signal launch_game(config: Dictionary)

const WEATHER_IDS := ["sunny", "rain", "heavy_rain", "fog"]
const TIME_IDS := ["morning", "noon", "sunset", "night"]

var _root: VBoxContainer
var _notice := ""
var _notice_ok := true
var _connecting := false
var _joining := false

# Form state survives rebuilds (room list refreshes can arrive at any moment).
var _addr_text := ""
var _port_text := "7777"
var _room_name_text := ""
var _code_text := ""
var _create_public := true
var _create_route := "city_express"
var _create_weather := "sunny"
var _create_time := "noon"

func _ready() -> void:
	theme = UIFactory.make_theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	_addr_text = str(Settings.get_value("last_server"))
	_port_text = str(int(Settings.get_value("last_port")))
	_room_name_text = "%s's Bus" % SaveManager.player_name()
	_build()
	_connect_signals()
	_rebuild()

func _connect_signals() -> void:
	NetworkManager.connected_to_server.connect(_on_connected)
	NetworkManager.connection_failed.connect(_on_connection_failed)
	NetworkManager.disconnected_from_server.connect(_on_disconnected)
	NetworkManager.rooms_updated.connect(_on_rooms_updated)
	NetworkManager.room_joined.connect(_on_room_joined)
	NetworkManager.room_left.connect(_on_room_left)
	NetworkManager.lobby_updated.connect(_on_lobby_updated)
	NetworkManager.server_error.connect(_on_server_error)
	NetworkManager.reconnecting.connect(_on_reconnecting)
	NetworkManager.reconnected.connect(_on_reconnected)
	NetworkManager.kicked.connect(_on_kicked)

func _build() -> void:
	add_child(MenuKit.scrim(false, 0.76))
	var m := UIFactory.margin(_build_shell(), 30, 20, 30, 18)
	UIFactory.full_rect(m)
	add_child(m)

func _build_shell() -> Control:
	_root = UIFactory.vbox(12)
	return _root

func _set_notice(text: String, ok: bool = false) -> void:
	_notice = text
	_notice_ok = ok

func _view_state() -> String:
	if NetworkManager.in_room():
		return "lobby"
	if NetworkManager.mode == NetworkManager.Mode.CLIENT:
		return "browse"
	return "connect"

func _rebuild() -> void:
	UIFactory.clear(_root)
	var st := _view_state()
	if st == "lobby":
		_build_lobby()
	elif st == "browse":
		_build_browse()
	else:
		_build_connect()

# ===========================================================================
# Connect view
# ===========================================================================

func _build_connect() -> void:
	var header := UIFactory.screen_header("ONLINE MULTIPLAYER", "ऑनलाइन मल्टीप्लेयर", "Real internet convoys on a dedicated server — no bots, no fake players.", func() -> void:
		NetworkManager.disconnect_from_server()
		navigate.emit("home"))
	header.add_child(UIFactory.spacer(true, false))
	header.add_child(UIFactory.chip("ENET UDP  ·  UP TO 20 DRIVERS", UIFactory.C_TEAL, false))
	_root.add_child(header)
	if _notice != "":
		_root.add_child(_notice_label())
	var body := UIFactory.hbox(14)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_root.add_child(body)

	# Connect card
	var left := UIFactory.panel("GlassPanel")
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.05
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(left)
	var lv := UIFactory.vbox(12)
	left.add_child(lv)
	lv.add_child(MenuKit.section("STEP 1  ·  CONNECT TO A SERVER"))
	lv.add_child(UIFactory.label("Server address", "MutedLabel", 13))
	var addr := LineEdit.new()
	addr.text = _addr_text
	addr.placeholder_text = "Public IP, VPS hostname or 127.0.0.1"
	addr.custom_minimum_size = Vector2(0, 48)
	addr.max_length = 120
	addr.text_changed.connect(func(t: String) -> void: _addr_text = t)
	lv.add_child(addr)
	var port_row := UIFactory.hbox(12)
	var pv := UIFactory.vbox(6)
	pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pv.add_child(UIFactory.label("UDP port", "MutedLabel", 13))
	var port := LineEdit.new()
	port.text = _port_text
	port.max_length = 5
	port.custom_minimum_size = Vector2(0, 48)
	port.text_changed.connect(func(t: String) -> void: _port_text = t.strip_edges())
	pv.add_child(port)
	port_row.add_child(pv)
	var hint_v := UIFactory.vbox(4)
	hint_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hint_v.add_child(UIFactory.label("Friends on the same Wi-Fi or VPN?", "SmallLabel", 12, UIFactory.C_TEXT))
	hint_v.add_child(UIFactory.label("Use 127.0.0.1 for a server on this device, or the host's LAN address.", "SmallLabel", 12, UIFactory.C_DIM))
	port_row.add_child(hint_v)
	lv.add_child(port_row)
	lv.add_child(UIFactory.spacer(false, false, Vector2(0, 4)))
	var connect_btn := UIFactory.button("CONNECTING…" if _connecting else "CONNECT TO SERVER", "TealButton", 58)
	connect_btn.disabled = _connecting or _addr_text.strip_edges() == ""
	connect_btn.pressed.connect(_do_connect)
	lv.add_child(connect_btn)
	if _connecting:
		var cancel := UIFactory.button("CANCEL", "GhostButton", 44)
		cancel.pressed.connect(func() -> void:
			_connecting = false
			NetworkManager.disconnect_from_server()
			_set_notice("Connection cancelled.", false)
			_rebuild())
		lv.add_child(cancel)
	lv.add_child(UIFactory.spacer(false, true))
	var tip := UIFactory.wrapped("You need a running Indian Bus Simulator Online server (server/dedicated_server.tscn). The project's Colab/VPS guide in docs/MULTIPLAYER.md shows how to start one on a free cloud VM or a home PC, and how to forward UDP port 7777.", "SmallLabel", 420)
	tip.add_theme_color_override("font_color", UIFactory.C_DIM)
	lv.add_child(tip)

	# Info column
	var right := UIFactory.panel("GlassPanel")
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	var rscroll := UIFactory.scroll_box()
	right.add_child(rscroll)
	var rv := UIFactory.vbox(10)
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rscroll.add_child(rv)
	rv.add_child(MenuKit.section("HOW ONLINE WORKS"))
	_info(rv, "1", "Connect", "Enter the address of any Indian Bus Simulator Online dedicated server. Your driver name, company and selected bus are registered on the server.")
	_info(rv, "2", "Pick a room", "Join a public room from the live list, enter a private room code, or host your own room with up to 20 drivers.")
	_info(rv, "3", "Ready up", "Everyone marks ready in the lobby. The host then starts the drive and all drivers spawn on the same route, weather and time of day.")
	_info(rv, "4", "Drive together", "Positions, buses, horns, indicators, doors and weather are synced live. You can see each other on the road and on the minimap.")
	_info(rv, "5", "Earn safely", "The server is authoritative: it validates speed, pickups and route results before paying out, and you can only complete the shift once per room.")
	rv.add_child(UIFactory.divider())
	rv.add_child(MenuKit.section("SERVER LIMITS"))
	rv.add_child(MenuKit.kv("Players per room", "20"))
	rv.add_child(MenuKit.kv("Chat filter", "English + Hindi abuse filter, 5 msgs / 6 s"))
	rv.add_child(MenuKit.kv("Reconnect grace", "90 seconds after a dropped connection"))
	rv.add_child(MenuKit.kv("State sync", "10 updates / second per driver"))

func _info(parent: VBoxContainer, num: String, title: String, text: String) -> void:
	var h := UIFactory.hbox(12)
	var b := UIFactory.badge(num, UIFactory.C_TEAL, 40, 16)
	b.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(b)
	var v := UIFactory.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	v.add_child(UIFactory.label(title, "SubheadingLabel", 16))
	var d := UIFactory.wrapped(text, "SmallLabel", 380)
	d.add_theme_color_override("font_color", UIFactory.C_MUTED)
	v.add_child(d)
	parent.add_child(h)

func _notice_label() -> Label:
	var l := UIFactory.label(_notice, "SmallLabel", 14, UIFactory.C_GREEN if _notice_ok else UIFactory.C_RED)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 300
	return l

func _do_connect() -> void:
	var addr := _addr_text.strip_edges()
	if addr == "":
		_set_notice("Enter the server address first.", false)
		_rebuild()
		return
	var port := int(_port_text) if _port_text != "" else 7777
	if port < 1 or port > 65535:
		port = 7777
	Settings.set_value("last_server", addr)
	Settings.set_value("last_port", port)
	_connecting = true
	_set_notice("Connecting to %s:%d…" % [addr, port], true)
	NetworkManager.connect_to_server(addr, port)
	_rebuild()

# ===========================================================================
# Browse view
# ===========================================================================

func _build_browse() -> void:
	var header := UIFactory.screen_header("ONLINE LOBBY", "ऑनलाइन लॉबी", "Connected to %s:%d — pick a public room, enter a code or host your own." % [NetworkManager.server_address, NetworkManager.server_port], _go_home_from_online)
	header.add_child(UIFactory.spacer(true, false))
	var ping := UIFactory.chip("PING %d ms" % NetworkManager.latency_ms, UIFactory.C_TEAL, false)
	ping.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(ping)
	var disc := UIFactory.button("DISCONNECT", "GhostButton", 40, 132)
	disc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	disc.pressed.connect(func() -> void:
		NetworkManager.disconnect_from_server()
		_set_notice("Disconnected from server.", false)
		_rebuild())
	header.add_child(disc)
	_root.add_child(header)
	if _notice != "":
		_root.add_child(_notice_label())
	var body := UIFactory.hbox(14)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_root.add_child(body)

	# Public rooms
	var left := UIFactory.panel("GlassPanel")
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.35
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(left)
	var lv := UIFactory.vbox(10)
	left.add_child(lv)
	var lhead := UIFactory.hbox(10)
	lhead.add_child(MenuKit.section("PUBLIC ROOMS"))
	lhead.add_child(UIFactory.spacer(true, false))
	var refresh := UIFactory.button("REFRESH", "SmallButton", 36, 104)
	refresh.pressed.connect(func() -> void:
		NetworkManager.request_rooms()
		_set_notice("Refreshing room list…", true)
		_rebuild())
	lhead.add_child(refresh)
	lv.add_child(lhead)
	var scroll := UIFactory.scroll_box()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_child(scroll)
	var list := UIFactory.vbox(8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var rooms: Array = NetworkManager.servers_rooms
	if rooms.is_empty():
		var empty := UIFactory.wrapped("No public rooms right now. Create one on the right, or ask a friend for their room code. Public rooms appear here automatically.", "MutedLabel", 420)
		list.add_child(empty)
	else:
		for r in rooms:
			list.add_child(_room_card(r))

	# Create / join column
	var right_v := UIFactory.vbox(12)
	right_v.custom_minimum_size.x = 440
	right_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(right_v)
	var create := UIFactory.panel("GlassPanel")
	create.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_v.add_child(create)
	var crscroll := UIFactory.scroll_box()
	create.add_child(crscroll)
	var cv := UIFactory.vbox(10)
	cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	crscroll.add_child(cv)
	cv.add_child(MenuKit.section("HOST A ROOM"))
	cv.add_child(UIFactory.label("Room name", "MutedLabel", 13))
	var name_edit := LineEdit.new()
	name_edit.text = _room_name_text
	name_edit.max_length = 28
	name_edit.placeholder_text = "Sunday Highway Convoy"
	name_edit.custom_minimum_size = Vector2(0, 44)
	name_edit.text_changed.connect(func(t: String) -> void: _room_name_text = t)
	cv.add_child(name_edit)
	var pub := CheckButton.new()
	pub.text = "Public room (show in the server list)"
	pub.button_pressed = _create_public
	pub.focus_mode = Control.FOCUS_NONE
	pub.add_theme_font_size_override("font_size", 14)
	pub.toggled.connect(func(on: bool) -> void: _create_public = on)
	cv.add_child(pub)
	cv.add_child(_picker("route"))
	cv.add_child(_picker("weather"))
	cv.add_child(_picker("time"))
	var create_btn := UIFactory.button("CREATE ROOM", "PrimaryButton", 52)
	create_btn.disabled = _joining
	create_btn.pressed.connect(func() -> void:
		_joining = true
		_set_notice("Creating room…", true)
		NetworkManager.create_room(_room_name_text.strip_edges(), _create_public, _create_route, _create_weather, _create_time)
		_rebuild())
	cv.add_child(create_btn)
	cv.add_child(UIFactory.divider())
	cv.add_child(MenuKit.section("JOIN WITH A ROOM CODE"))
	var jrow := UIFactory.hbox(8)
	var code_edit := LineEdit.new()
	code_edit.text = _code_text
	code_edit.max_length = 8
	code_edit.placeholder_text = "e.g. K7M2QX"
	code_edit.custom_minimum_size = Vector2(0, 46)
	code_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code_edit.text_changed.connect(func(t: String) -> void: _code_text = t.to_upper())
	jrow.add_child(code_edit)
	var join_btn := UIFactory.button("JOIN", "TealButton", 46, 110)
	join_btn.disabled = _joining
	join_btn.pressed.connect(func() -> void:
		var c := _code_text.strip_edges().to_upper()
		if c == "":
			_set_notice("Enter a room code first.", false)
			_rebuild()
			return
		_joining = true
		_set_notice("Joining room %s…" % c, true)
		NetworkManager.join_room(c)
		_rebuild())
	jrow.add_child(join_btn)
	cv.add_child(jrow)

func _picker(kind: String) -> VBoxContainer:
	var title := "Route"
	var ids: Array = GameData.route_ids()
	var current := _create_route
	if kind == "weather":
		title = "Weather"
		ids = WEATHER_IDS
		current = _create_weather
	elif kind == "time":
		title = "Time of day"
		ids = TIME_IDS
		current = _create_time
	var v := UIFactory.vbox(4)
	v.add_child(UIFactory.label(title, "MutedLabel", 13))
	var ob := OptionButton.new()
	ob.custom_minimum_size = Vector2(0, 42)
	ob.focus_mode = Control.FOCUS_NONE
	var sel := 0
	for i in range(ids.size()):
		var id := str(ids[i])
		var text := id
		if kind == "route":
			var rt: Dictionary = GameData.get_route(id)
			text = "%s  ·  %s" % [str(rt["name"]), GameData.format_money(int(rt.get("reward", 0)))]
		elif kind == "weather":
			text = str(GameData.WEATHERS[id]["name"])
		else:
			text = str(GameData.TIMES[id]["name"])
		ob.add_item(text, i)
		if id == current:
			sel = i
	ob.selected = sel
	ob.item_selected.connect(func(idx: int) -> void:
		if idx < 0 or idx >= ids.size():
			return
		var picked := str(ids[idx])
		if kind == "route":
			_create_route = picked
		elif kind == "weather":
			_create_weather = picked
		else:
			_create_time = picked)
	v.add_child(ob)
	return v

func _room_card(r: Dictionary) -> PanelContainer:
	var state := str(r.get("state", "lobby"))
	var count := int(r.get("players", 0))
	var maxp := int(r.get("max_players", 20))
	var rid := str(r.get("route_id", "city_express"))
	var full := count >= maxp
	var driving := state == "driving"
	var card := UIFactory.panel("CardPanel")
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := UIFactory.hbox(12)
	card.add_child(h)
	var v := UIFactory.vbox(4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var r1 := UIFactory.hbox(8)
	r1.add_child(UIFactory.label(str(r.get("name", "Room")), "SubheadingLabel", 17))
	var code_chip := UIFactory.label("  #%s" % str(r.get("code", "")), "SmallLabel", 13, UIFactory.C_DIM)
	code_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r1.add_child(code_chip)
	v.add_child(r1)
	var route_name := str(GameData.get_route(rid)["name"]) if GameData.ROUTES.has(rid) else "Route"
	v.add_child(UIFactory.label("Host %s  ·  %s  ·  %s" % [str(r.get("host", "Driver")), route_name, str(GameData.WEATHERS.get(str(r.get("weather", "sunny")), {}).get("name", "Sunny"))], "SmallLabel", 13, UIFactory.C_MUTED))
	var r2 := UIFactory.hbox(6)
	r2.add_child(UIFactory.chip("%d / %d DRIVERS" % [count, maxp], UIFactory.C_TEAL if not full else UIFactory.C_RED, false))
	if driving:
		r2.add_child(UIFactory.chip("DRIVING NOW", UIFactory.C_AMBER, true))
	else:
		r2.add_child(UIFactory.chip("IN LOBBY", UIFactory.C_GREEN, false))
	v.add_child(r2)
	var btn := UIFactory.button("FULL" if full else ("DRIVING" if driving else "JOIN"), "TealButton" if not (full or driving) else "GhostButton", 44, 104)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.disabled = full or driving
	var code := str(r.get("code", ""))
	btn.pressed.connect(func() -> void:
		_joining = true
		_set_notice("Joining room %s…" % code, true)
		NetworkManager.join_room(code)
		_rebuild())
	h.add_child(btn)
	return card

func _go_home_from_online() -> void:
	if NetworkManager.in_room():
		NetworkManager.leave_room()
	NetworkManager.disconnect_from_server()
	_set_notice("", true)
	navigate.emit("home")

# ===========================================================================
# Lobby view
# ===========================================================================

func _build_lobby() -> void:
	var info: Dictionary = NetworkManager.room_info
	var code := str(info.get("code", ""))
	var players: Array = info.get("players", [])
	var maxp := int(info.get("max_players", 20))
	var host_uid := int(info.get("host_id", -1))
	var me := int(info.get("you", NetworkManager.my_player_id))
	var is_host: bool = NetworkManager.is_host()
	var route_id := str(info.get("route_id", "city_express"))
	var route_data: Dictionary = GameData.get_route(route_id) if GameData.ROUTES.has(route_id) else {}
	var header := UIFactory.screen_header("ROOM LOBBY", "रूम लॉबी", "Share the room code with friends. The host starts the drive when everyone is ready.", _leave_room)
	header.add_child(UIFactory.spacer(true, false))
	var pub_chip := UIFactory.chip("PUBLIC ROOM" if bool(info.get("is_public", true)) else "PRIVATE ROOM · CODE ONLY", UIFactory.C_TEAL if bool(info.get("is_public", true)) else UIFactory.C_AMBER, false)
	pub_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(pub_chip)
	_root.add_child(header)
	if _notice != "":
		_root.add_child(_notice_label())

	var body := UIFactory.hbox(14)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_root.add_child(body)

	# Left: room summary
	var left := UIFactory.panel("GlassPanel")
	left.custom_minimum_size.x = 380
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(left)
	var lv := UIFactory.vbox(10)
	left.add_child(lv)
	lv.add_child(MenuKit.section("ROOM"))
	lv.add_child(UIFactory.label(str(info.get("name", "Room")), "TitleLabel", 28))
	var code_row := UIFactory.hbox(10)
	var code_panel := UIFactory.panel("InsetPanel")
	var code_lbl := UIFactory.label(code, "HeadingLabel", 30, UIFactory.C_GOLD)
	code_lbl.add_theme_constant_override("outline_size", 0)
	code_panel.add_child(code_lbl)
	code_row.add_child(code_panel)
	var copy_btn := UIFactory.button("COPY CODE", "SmallButton", 42, 120)
	copy_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	copy_btn.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(code)
		_set_notice("Room code %s copied to clipboard." % code, true)
		_rebuild())
	code_row.add_child(copy_btn)
	lv.add_child(code_row)
	lv.add_child(UIFactory.divider())
	lv.add_child(MenuKit.kv("Route", str(route_data.get("name", route_id.capitalize())), UIFactory.C_TEXT))
	lv.add_child(MenuKit.kv("Route board", str(route_data.get("hindi", "")), UIFactory.C_AMBER))
	lv.add_child(MenuKit.kv("Stops", str((route_data.get("stops", []) as Array).size()), UIFactory.C_TEXT))
	lv.add_child(MenuKit.kv("Weather", str(GameData.WEATHERS.get(str(info.get("weather", "sunny")), {}).get("name", "Sunny")), UIFactory.C_TEXT))
	lv.add_child(MenuKit.kv("Time of day", str(GameData.TIMES.get(str(info.get("time", "noon")), {}).get("name", "Noon")), UIFactory.C_TEXT))
	lv.add_child(MenuKit.kv("Room mode", "Online convoy · shared seed", UIFactory.C_TEAL))
	lv.add_child(MenuKit.kv("Your bus", str(SaveManager.selected_bus_spec().get("name", "Bus")), UIFactory.C_TEXT))
	lv.add_child(UIFactory.spacer(false, true))
	var rules := UIFactory.wrapped("All drivers must stay on the route's stops. The server checks speed and stops before accepting a route result. Once you finish your shift in this room you can stay to watch, but you cannot complete the same room twice.", "SmallLabel", 320)
	rules.add_theme_color_override("font_color", UIFactory.C_DIM)
	lv.add_child(rules)

	# Right: drivers
	var right := UIFactory.panel("GlassPanel")
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	var rv := UIFactory.vbox(10)
	right.add_child(rv)
	var rhead := UIFactory.hbox(8)
	rhead.add_child(MenuKit.section("DRIVERS IN ROOM"))
	rhead.add_child(UIFactory.label("%d / %d" % [players.size(), maxp], "SubheadingLabel", 16, UIFactory.C_TEAL))
	rhead.add_child(UIFactory.spacer(true, false))
	rv.add_child(rhead)
	var scroll := UIFactory.scroll_box()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(scroll)
	var grid := VBoxContainer.new()
	grid.add_theme_constant_override("separation", 8)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)
	for p in players:
		grid.add_child(_player_row(p, me, host_uid))

	# Footer actions
	var footer := UIFactory.hbox(12)
	rv.add_child(footer)
	var leave_btn := UIFactory.button("LEAVE ROOM", "DangerButton", 54, 190)
	leave_btn.pressed.connect(_leave_room)
	footer.add_child(leave_btn)
	footer.add_child(UIFactory.spacer(true, false))
	var my_ready := false
	for p in players:
		if int(p.get("id", -1)) == me:
			my_ready = bool(p.get("ready", false))
	if is_host:
		var all_ready := true
		var waiting_for := ""
		for p in players:
			if int(p.get("id", -1)) != host_uid and not bool(p.get("ready", false)):
				all_ready = false
				waiting_for = str(p.get("name", "A driver"))
				break
		var start_btn := UIFactory.button("START DRIVE  ·  %d DRIVERS" % players.size(), "PrimaryButton", 54, 320)
		start_btn.disabled = not all_ready or _joining
		start_btn.tooltip_text = "Every other driver must be ready before the host can start." if not all_ready else "Start the online shift for everyone."
		start_btn.pressed.connect(func() -> void:
			if _joining:
				return
			_joining = true
			_set_notice("Starting the drive for everyone…", true)
			NetworkManager.start_game()
			_rebuild())
		footer.add_child(start_btn)
		if not all_ready:
			var wait_lbl := UIFactory.label("Waiting for %s to get ready" % waiting_for, "SmallLabel", 12, UIFactory.C_AMBER)
			wait_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			footer.add_child(wait_lbl)
	else:
		var ready_btn := UIFactory.button("CANCEL READY" if my_ready else "I'M READY", "TealButton" if not my_ready else "GhostButton", 54, 250)
		ready_btn.disabled = _joining
		ready_btn.pressed.connect(func() -> void:
			NetworkManager.set_ready(not my_ready)
			_set_notice("Ready status sent to the server." if not my_ready else "Ready cancelled.", true)
			_rebuild())
		footer.add_child(ready_btn)
		if my_ready:
			var ok_lbl := UIFactory.label("You are ready — waiting for the host to start.", "SmallLabel", 12, UIFactory.C_GREEN)
			ok_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			footer.add_child(ok_lbl)

func _player_row(p: Dictionary, me: int, host_uid: int) -> PanelContainer:
	var uid := int(p.get("id", -1))
	var is_me := uid == me
	var is_host := uid == host_uid or bool(p.get("is_host", false))
	var card := UIFactory.panel("SoftPanel")
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if is_me:
		card.add_theme_stylebox_override("panel", UIFactory.stylebox(Color(0.085, 0.15, 0.22, 0.94), 14, UIFactory.alpha(UIFactory.C_TEAL, 0.7), 2, 14, 9, 0, Color(0, 0, 0, 0.25)))
	var h := UIFactory.hbox(12)
	card.add_child(h)
	var badge := UIFactory.badge(str(p.get("name", "Driver")).substr(0, 1).to_upper(), _remote_color(int(uid)), 42, 17)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(badge)
	var v := UIFactory.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var name_row := UIFactory.hbox(8)
	name_row.add_child(UIFactory.label(str(p.get("name", "Driver")), "SubheadingLabel", 16))
	if is_me:
		name_row.add_child(UIFactory.chip("YOU", UIFactory.C_TEAL, true))
	v.add_child(name_row)
	var bid := str(p.get("bus_id", "ordinary"))
	var bus_name := str(GameData.get_bus(bid).get("name", bid)) if GameData.BUSES.has(bid) else bid
	v.add_child(UIFactory.label("%s  ·  %s" % [str(p.get("company", "Bharat Yatra")), bus_name], "SmallLabel", 12, UIFactory.C_MUTED))
	if is_host:
		var host_chip := UIFactory.chip("HOST", UIFactory.C_GOLD, true)
		host_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(host_chip)
	if not is_host:
		var ready := bool(p.get("ready", false))
		var rchip := UIFactory.chip("READY" if ready else "NOT READY", UIFactory.C_GREEN if ready else UIFactory.C_DIM, ready)
		rchip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(rchip)
	return card

func _remote_color(uid: int) -> Color:
	if uid == NetworkManager.my_player_id:
		return UIFactory.C_AMBER
	var cols: Array = [Color("#60A5FA"), Color("#2DD4BF"), Color("#F472B6"), Color("#FBBF24"), Color("#C084FC"), Color("#4ADE80"), Color("#FB923C")]
	return cols[abs(uid) % cols.size()]

# ===========================================================================
# NetworkManager signal handlers
# ===========================================================================

func _on_connected() -> void:
	_connecting = false
	_joining = false
	_set_notice("", true)
	NetworkManager.request_rooms()
	_rebuild()

func _on_connection_failed(reason: String) -> void:
	_connecting = false
	_joining = false
	_set_notice(reason, false)
	_rebuild()

func _on_disconnected(reason: String) -> void:
	_connecting = false
	_joining = false
	_set_notice(reason if reason != "" else "Disconnected from server.", false)
	_rebuild()

func _on_rooms_updated(_rooms: Array) -> void:
	if not NetworkManager.in_room() and NetworkManager.mode == NetworkManager.Mode.CLIENT:
		_rebuild()

func _on_room_joined(info: Dictionary) -> void:
	_joining = false
	_set_notice("", true)
	if str(info.get("state", "lobby")) != "driving":
		_rebuild()

func _on_lobby_updated(info: Dictionary) -> void:
	if str(info.get("state", "lobby")) == "driving":
		# Main switches to GameWorld; don't rebuild a screen that is being freed.
		return
	_joining = false
	_rebuild()

func _on_room_left(reason: String) -> void:
	_joining = false
	_set_notice("You left the room." if reason == "left" else "Removed from room: %s" % reason, false)
	if NetworkManager.mode == NetworkManager.Mode.CLIENT:
		NetworkManager.request_rooms()
	_rebuild()

func _on_server_error(_code: String, message: String) -> void:
	_connecting = false
	_joining = false
	_set_notice(message, false)
	_rebuild()

func _on_reconnecting(attempt: int) -> void:
	_set_notice("Connection lost — reconnecting (attempt %d)…" % attempt, false)
	_rebuild()

func _on_reconnected() -> void:
	_set_notice("Reconnected to the server.", true)
	_rebuild()

func _on_kicked(reason: String) -> void:
	_set_notice("Removed by server: %s" % reason, false)
	_rebuild()

func _leave_room() -> void:
	if not NetworkManager.in_room():
		_rebuild()
		return
	NetworkManager.leave_room()
	_set_notice("You left the room.", true)
	_rebuild()

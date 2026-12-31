class_name MenuKit
extends RefCounted
## Shared visual helpers for the menu screens so every screen feels like one app.

static func scrim(left_heavy: bool = false, dark: float = 0.62) -> Control:
	if left_heavy:
		var g := UIFactory.gradient_rect(
			[Color(0.012, 0.024, 0.05, 0.97), Color(0.012, 0.024, 0.05, 0.9), Color(0.012, 0.024, 0.05, 0.34), Color(0.012, 0.024, 0.05, 0.04)],
			Vector2(0, 0), Vector2(1, 0), [0.0, 0.4, 0.72, 1.0])
		g.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		return g
	var d: float = clampf(dark, 0.0, 0.95)
	var g2 := UIFactory.gradient_rect(
		[Color(0.012, 0.024, 0.05, minf(0.96, d + 0.2)), Color(0.012, 0.024, 0.05, d), Color(0.012, 0.024, 0.05, minf(0.96, d + 0.14))],
		Vector2(0, 0), Vector2(0, 1), [0.0, 0.4, 1.0])
	g2.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return g2

static func bar(fraction: float, color: Color = UIFactory.C_AMBER, height: float = 8.0) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.min_value = 0.0
	pb.max_value = 1.0
	pb.value = clampf(fraction, 0.0, 1.0)
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(0.0, height)
	pb.add_theme_stylebox_override("fill", UIFactory.stylebox(color, int(maxf(2.0, height * 0.5)), Color(0, 0, 0, 0), 0, 0, 0))
	pb.add_theme_stylebox_override("background", UIFactory.stylebox(Color(1, 1, 1, 0.08), int(maxf(2.0, height * 0.5)), Color(0, 0, 0, 0), 0, 0, 0))
	pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return pb

static func stat_row(title: String, value_text: String, fraction: float, color: Color = UIFactory.C_AMBER, value_color: Variant = null) -> VBoxContainer:
	var v := UIFactory.vbox(4)
	var row := UIFactory.hbox(8)
	var l := UIFactory.label(title, "SmallLabel", 12)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	row.add_child(UIFactory.label(value_text, "SmallLabel", 12, value_color if value_color != null else UIFactory.C_TEXT))
	v.add_child(row)
	v.add_child(bar(fraction, color, 8.0))
	return v

static func kv(key: String, value: String, value_color: Variant = null) -> HBoxContainer:
	var h := UIFactory.hbox(8)
	var k := UIFactory.label(key, "MutedLabel", 13)
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(k)
	h.add_child(UIFactory.label(value, "SmallLabel", 13, value_color if value_color != null else UIFactory.C_TEXT))
	return h

static func section(text: String, color: Color = UIFactory.C_AMBER) -> Label:
	return UIFactory.label(text, "SmallLabel", 12, color)

static func fmt_km(metres: float) -> String:
	return "%.1f km" % (metres / 1000.0)

static func message_label() -> Label:
	var l := UIFactory.label("", "SmallLabel", 13, UIFactory.C_GREEN)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

static func swatch_button(color: Color, selected: bool, size: Vector2 = Vector2(54, 40)) -> Button:
	var b := Button.new()
	b.custom_minimum_size = size
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var border: Color = UIFactory.C_AMBER if selected else Color(1, 1, 1, 0.22)
	b.add_theme_stylebox_override("normal", UIFactory.stylebox(color, 10, border, 3 if selected else 1, 4, 4))
	b.add_theme_stylebox_override("hover", UIFactory.stylebox(color.lightened(0.12), 10, Color(1, 1, 1, 0.75), 2, 4, 4))
	b.add_theme_stylebox_override("pressed", UIFactory.stylebox(color, 10, UIFactory.C_AMBER, 3, 4, 4))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(func() -> void: AudioManager.play_ui("ui_click", -6.0))
	return b

static func locked_color(locked: bool) -> Color:
	return UIFactory.C_DIM if locked else UIFactory.C_TEXT

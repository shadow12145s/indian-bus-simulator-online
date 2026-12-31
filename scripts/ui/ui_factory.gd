class_name UIFactory
extends RefCounted
## Premium UI toolkit for Indian Bus Simulator Online.
## Builds a single cohesive Theme once and offers helper builders so every screen
## shares the same visual language (deep navy glass, saffron accents, teal highlights).

const C_BG := Color("#060D18")
const C_BG_2 := Color("#0B1830")
const C_PANEL := Color(0.055, 0.094, 0.157, 0.92)
const C_PANEL_SOFT := Color(0.086, 0.137, 0.22, 0.88)
const C_CARD := Color(0.09, 0.145, 0.235, 0.9)
const C_BORDER := Color(1, 1, 1, 0.1)
const C_TEXT := Color("#F8FAFC")
const C_MUTED := Color("#9FB0C7")
const C_DIM := Color("#6B7F99")
const C_AMBER := Color("#FF9F1C")
const C_SAFFRON := Color("#FF7A00")
const C_TEAL := Color("#2DD4BF")
const C_GREEN := Color("#34D399")
const C_RED := Color("#F87171")
const C_BLUE := Color("#60A5FA")
const C_GOLD := Color("#FFD166")
const C_INK := Color("#0A1220")

static var _theme: Theme = null
static var _fonts: Dictionary = {}

# ---------------------------------------------------------------------------
# Fonts
# ---------------------------------------------------------------------------

static func font(kind: String = "regular") -> Font:
	if _fonts.has(kind):
		return _fonts[kind]
	var files := {
		"regular": "res://assets/fonts/Poppins-Regular.ttf",
		"medium": "res://assets/fonts/Poppins-Medium.ttf",
		"semibold": "res://assets/fonts/Poppins-SemiBold.ttf",
		"bold": "res://assets/fonts/Poppins-Bold.ttf",
		"extrabold": "res://assets/fonts/Poppins-ExtraBold.ttf",
	}
	var base: FontFile = load(files.get(kind, files["regular"]))
	var noto_path := "res://assets/fonts/NotoSansDevanagari-Bold.ttf" if kind in ["bold", "semibold", "extrabold"] else "res://assets/fonts/NotoSansDevanagari-Regular.ttf"
	var noto: FontFile = load(noto_path)
	var fv := FontVariation.new()
	fv.base_font = base
	fv.fallbacks = [noto]
	_fonts[kind] = fv
	return fv

# ---------------------------------------------------------------------------
# Style boxes
# ---------------------------------------------------------------------------

static func stylebox(bg: Color, radius: int = 14, border_color: Color = Color(0, 0, 0, 0), border_width: int = 0, margin_h: float = 16.0, margin_v: float = 10.0, shadow: int = 0, shadow_color: Color = Color(0, 0, 0, 0.35)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.border_color = border_color
	sb.border_width_left = border_width
	sb.border_width_right = border_width
	sb.border_width_top = border_width
	sb.border_width_bottom = border_width
	sb.content_margin_left = margin_h
	sb.content_margin_right = margin_h
	sb.content_margin_top = margin_v
	sb.content_margin_bottom = margin_v
	if shadow > 0:
		sb.shadow_size = shadow
		sb.shadow_color = shadow_color
		sb.shadow_offset = Vector2(0, 4)
	sb.anti_aliasing = true
	return sb

static func pill_style(bg: Color, radius: int = 20, margin_h: float = 14.0, margin_v: float = 6.0) -> StyleBoxFlat:
	return stylebox(bg, radius, Color(1, 1, 1, 0.12), 1, margin_h, margin_v)

static func make_theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = font("regular")
	t.default_font_size = 15

	# Labels
	t.set_color("font_color", "Label", C_TEXT)
	t.set_font("font", "Label", font("regular"))
	t.set_font_size("font_size", "Label", 15)
	_label_variation(t, "TitleLabel", 34, "bold", C_TEXT)
	_label_variation(t, "HeroLabel", 50, "extrabold", C_TEXT)
	_label_variation(t, "HeadingLabel", 24, "bold", C_TEXT)
	_label_variation(t, "SubheadingLabel", 18, "semibold", C_TEXT)
	_label_variation(t, "MutedLabel", 14, "regular", C_MUTED)
	_label_variation(t, "SmallLabel", 12, "medium", C_MUTED)
	_label_variation(t, "TinyLabel", 11, "semibold", C_DIM)
	_label_variation(t, "AccentLabel", 14, "semibold", C_AMBER)
	_label_variation(t, "TealLabel", 14, "semibold", C_TEAL)
	_label_variation(t, "HindiLabel", 15, "medium", C_MUTED)
	_label_variation(t, "StatLabel", 26, "bold", C_TEXT)
	_label_variation(t, "BigMoneyLabel", 26, "bold", C_GOLD)
	_label_variation(t, "PriceLabel", 18, "bold", C_GOLD)
	_label_variation(t, "DangerLabel", 14, "semibold", C_RED)
	_label_variation(t, "GoodLabel", 14, "semibold", C_GREEN)
	_label_variation(t, "CenterLabel", 14, "medium", C_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_label_variation(t, "ChatLabel", 14, "regular", Color("#DCE7F5"))

	# Buttons (default: subtle dark glass)
	t.set_font("font", "Button", font("semibold"))
	t.set_font_size("font_size", "Button", 15)
	t.set_color("font_color", "Button", C_TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", C_INK)
	t.set_color("font_focus_color", "Button", C_TEXT)
	t.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.28))
	t.set_stylebox("normal", "Button", stylebox(Color(1, 1, 1, 0.055), 12, C_BORDER, 1, 16, 10))
	t.set_stylebox("hover", "Button", stylebox(Color(1, 1, 1, 0.12), 12, Color(1, 1, 1, 0.24), 1, 16, 10))
	t.set_stylebox("pressed", "Button", stylebox(C_AMBER, 12, C_AMBER, 1, 16, 10))
	t.set_stylebox("disabled", "Button", stylebox(Color(1, 1, 1, 0.025), 12, Color(1, 1, 1, 0.05), 1, 16, 10))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())

	# Primary — saffron gradient feel
	t.set_type_variation("PrimaryButton", "Button")
	t.set_font("font", "PrimaryButton", font("bold"))
	t.set_font_size("font_size", "PrimaryButton", 16)
	t.set_color("font_color", "PrimaryButton", C_INK)
	t.set_color("font_hover_color", "PrimaryButton", C_INK)
	t.set_color("font_pressed_color", "PrimaryButton", Color("#3B1A00"))
	t.set_color("font_disabled_color", "PrimaryButton", Color(0.3, 0.25, 0.2, 0.7))
	t.set_stylebox("normal", "PrimaryButton", stylebox(C_AMBER, 14, Color(1, 1, 1, 0.25), 1, 22, 13, 8, Color(1.0, 0.55, 0.1, 0.28)))
	t.set_stylebox("hover", "PrimaryButton", stylebox(Color("#FFB347"), 14, Color(1, 1, 1, 0.45), 1, 22, 13, 10, Color(1.0, 0.6, 0.15, 0.35)))
	t.set_stylebox("pressed", "PrimaryButton", stylebox(Color("#E88A0F"), 14, C_AMBER, 1, 22, 13))
	t.set_stylebox("disabled", "PrimaryButton", stylebox(Color(0.35, 0.32, 0.3, 0.55), 14, Color(1, 1, 1, 0.06), 1, 22, 13))

	# Teal secondary
	t.set_type_variation("TealButton", "Button")
	t.set_font("font", "TealButton", font("semibold"))
	t.set_color("font_color", "TealButton", Color("#052E2B"))
	t.set_color("font_hover_color", "TealButton", Color("#052E2B"))
	t.set_color("font_pressed_color", "TealButton", Color("#052E2B"))
	t.set_color("font_disabled_color", "TealButton", Color(0.3, 0.3, 0.3, 0.6))
	t.set_stylebox("normal", "TealButton", stylebox(C_TEAL, 14, Color(1, 1, 1, 0.25), 1, 20, 12))
	t.set_stylebox("hover", "TealButton", stylebox(Color("#5EEAD4"), 14, Color(1, 1, 1, 0.45), 1, 20, 12))
	t.set_stylebox("pressed", "TealButton", stylebox(Color("#14B8A6"), 14, C_TEAL, 1, 20, 12))
	t.set_stylebox("disabled", "TealButton", stylebox(Color(0.25, 0.4, 0.4, 0.45), 14, Color(1, 1, 1, 0.05), 1, 20, 12))

	# Ghost secondary
	t.set_type_variation("GhostButton", "Button")
	t.set_font("font", "GhostButton", font("semibold"))
	t.set_font_size("font_size", "GhostButton", 14)
	t.set_color("font_color", "GhostButton", C_TEXT)
	t.set_stylebox("normal", "GhostButton", stylebox(Color(1, 1, 1, 0.03), 12, Color(1, 1, 1, 0.16), 1, 16, 9))
	t.set_stylebox("hover", "GhostButton", stylebox(Color(1, 1, 1, 0.1), 12, Color(1, 1, 1, 0.32), 1, 16, 9))
	t.set_stylebox("pressed", "GhostButton", stylebox(C_AMBER, 12, C_AMBER, 1, 16, 9))

	# Danger
	t.set_type_variation("DangerButton", "Button")
	t.set_font("font", "DangerButton", font("semibold"))
	t.set_color("font_color", "DangerButton", Color("#FECACA"))
	t.set_color("font_hover_color", "DangerButton", Color.WHITE)
	t.set_stylebox("normal", "DangerButton", stylebox(Color(0.86, 0.2, 0.2, 0.16), 12, Color(0.97, 0.44, 0.44, 0.45), 1, 16, 10))
	t.set_stylebox("hover", "DangerButton", stylebox(Color(0.86, 0.2, 0.2, 0.35), 12, Color(0.97, 0.44, 0.44, 0.8), 1, 16, 10))
	t.set_stylebox("pressed", "DangerButton", stylebox(Color("#B91C1C"), 12, C_RED, 1, 16, 10))

	# Small / icon button
	t.set_type_variation("SmallButton", "Button")
	t.set_font("font", "SmallButton", font("semibold"))
	t.set_font_size("font_size", "SmallButton", 12)
	t.set_stylebox("normal", "SmallButton", stylebox(Color(1, 1, 1, 0.06), 10, C_BORDER, 1, 10, 6))
	t.set_stylebox("hover", "SmallButton", stylebox(Color(1, 1, 1, 0.14), 10, Color(1, 1, 1, 0.25), 1, 10, 6))
	t.set_stylebox("pressed", "SmallButton", stylebox(C_AMBER, 10, C_AMBER, 1, 10, 6))

	# Toggle chips (used for tabs, weather, time, options)
	t.set_type_variation("ChipButton", "Button")
	t.set_font("font", "ChipButton", font("semibold"))
	t.set_font_size("font_size", "ChipButton", 14)
	t.set_color("font_color", "ChipButton", C_MUTED)
	t.set_color("font_hover_color", "ChipButton", C_TEXT)
	t.set_color("font_pressed_color", "ChipButton", C_INK)
	t.set_stylebox("normal", "ChipButton", stylebox(Color(1, 1, 1, 0.05), 20, Color(1, 1, 1, 0.1), 1, 16, 8))
	t.set_stylebox("hover", "ChipButton", stylebox(Color(1, 1, 1, 0.1), 20, Color(1, 1, 1, 0.22), 1, 16, 8))
	t.set_stylebox("pressed", "ChipButton", stylebox(C_AMBER, 20, Color(1, 1, 1, 0.3), 1, 16, 8))
	t.set_stylebox("disabled", "ChipButton", stylebox(Color(1, 1, 1, 0.02), 20, Color(1, 1, 1, 0.05), 1, 16, 8))

	# Panels
	t.set_stylebox("panel", "PanelContainer", stylebox(C_PANEL, 22, C_BORDER, 1, 20, 18, 18, Color(0, 0, 0, 0.35)))
	_panel_variation(t, "GlassPanel", stylebox(Color(0.04, 0.07, 0.12, 0.78), 22, C_BORDER, 1, 20, 18, 14, Color(0, 0, 0, 0.3)))
	_panel_variation(t, "CardPanel", stylebox(C_CARD, 16, C_BORDER, 1, 16, 14, 0))
	_panel_variation(t, "SoftPanel", stylebox(Color(1, 1, 1, 0.04), 14, Color(1, 1, 1, 0.07), 1, 14, 10, 0))
	_panel_variation(t, "SheetPanel", stylebox(Color(0.035, 0.062, 0.11, 0.97), 24, C_BORDER, 1, 24, 20, 24, Color(0, 0, 0, 0.5)))
	_panel_variation(t, "HudPanel", stylebox(Color(0.03, 0.055, 0.095, 0.78), 18, Color(1, 1, 1, 0.12), 1, 14, 10, 8, Color(0, 0, 0, 0.3)))
	_panel_variation(t, "InsetPanel", stylebox(Color(0, 0, 0, 0.22), 12, Color(1, 1, 1, 0.06), 1, 12, 8, 0))
	_panel_variation(t, "WarnPanel", stylebox(Color(0.45, 0.25, 0.05, 0.45), 14, Color(1.0, 0.63, 0.11, 0.45), 1, 14, 10, 0))
	_panel_variation(t, "GoodPanel", stylebox(Color(0.05, 0.32, 0.25, 0.4), 14, Color(0.2, 0.83, 0.6, 0.4), 1, 14, 10, 0))
	_panel_variation(t, "DangerPanel", stylebox(Color(0.4, 0.08, 0.08, 0.45), 14, Color(0.97, 0.44, 0.44, 0.45), 1, 14, 10, 0))

	# LineEdit
	t.set_font("font", "LineEdit", font("medium"))
	t.set_font_size("font_size", "LineEdit", 15)
	t.set_color("font_color", "LineEdit", C_TEXT)
	t.set_color("font_placeholder_color", "LineEdit", C_DIM)
	t.set_color("caret_color", "LineEdit", C_AMBER)
	t.set_color("selection_color", "LineEdit", Color(1.0, 0.62, 0.11, 0.35))
	t.set_stylebox("normal", "LineEdit", stylebox(Color(0.02, 0.04, 0.075, 0.85), 11, Color(1, 1, 1, 0.1), 1, 14, 10))
	t.set_stylebox("focus", "LineEdit", stylebox(Color(0.02, 0.04, 0.075, 0.95), 11, C_AMBER, 2, 14, 10))
	t.set_stylebox("read_only", "LineEdit", stylebox(Color(1, 1, 1, 0.03), 11, Color(1, 1, 1, 0.05), 1, 14, 10))

	# OptionButton
	t.set_font("font", "OptionButton", font("medium"))
	t.set_font_size("font_size", "OptionButton", 14)
	t.set_color("font_color", "OptionButton", C_TEXT)
	t.set_color("font_hover_color", "OptionButton", Color.WHITE)
	t.set_color("font_pressed_color", "OptionButton", C_TEXT)
	t.set_stylebox("normal", "OptionButton", stylebox(Color(0.02, 0.04, 0.075, 0.85), 11, Color(1, 1, 1, 0.1), 1, 14, 9))
	t.set_stylebox("hover", "OptionButton", stylebox(Color(0.06, 0.1, 0.16, 0.95), 11, Color(1, 1, 1, 0.22), 1, 14, 9))
	t.set_stylebox("pressed", "OptionButton", stylebox(Color(0.06, 0.1, 0.16, 0.95), 11, C_AMBER, 1, 14, 9))
	t.set_stylebox("focus", "OptionButton", StyleBoxEmpty.new())
	t.set_stylebox("panel", "PopupMenu", stylebox(Color(0.035, 0.062, 0.11, 0.98), 12, C_BORDER, 1, 8, 8, 14))
	t.set_font("font", "PopupMenu", font("medium"))
	t.set_font_size("font_size", "PopupMenu", 14)
	t.set_color("font_color", "PopupMenu", C_TEXT)
	t.set_color("font_hover_color", "PopupMenu", C_INK)
	t.set_stylebox("hover", "PopupMenu", stylebox(C_AMBER, 8, C_AMBER, 0, 10, 6))
	t.set_constant("v_separation", "PopupMenu", 6)

	# Sliders
	t.set_stylebox("slider", "HSlider", stylebox(Color(1, 1, 1, 0.1), 4, Color(0, 0, 0, 0), 0, 0, 4))
	t.set_stylebox("grabber_area", "HSlider", stylebox(C_AMBER, 4, Color(0, 0, 0, 0), 0, 0, 4))
	t.set_stylebox("grabber_area_highlight", "HSlider", stylebox(Color("#FFB347"), 4, Color(0, 0, 0, 0), 0, 0, 4))

	# Progress bars
	t.set_stylebox("background", "ProgressBar", stylebox(Color(1, 1, 1, 0.08), 6, Color(0, 0, 0, 0), 0, 0, 5))
	t.set_stylebox("fill", "ProgressBar", stylebox(C_AMBER, 6, Color(0, 0, 0, 0), 0, 0, 5))
	t.set_font_size("font_size", "ProgressBar", 12)
	t.set_color("font_color", "ProgressBar", C_INK)

	# Scroll bars / separators
	t.set_stylebox("scroll", "VScrollBar", stylebox(Color(1, 1, 1, 0.03), 4, Color(0, 0, 0, 0), 0, 0, 3))
	t.set_stylebox("grabber", "VScrollBar", stylebox(Color(1, 1, 1, 0.2), 4, Color(0, 0, 0, 0), 0, 0, 3))
	t.set_stylebox("grabber_highlight", "VScrollBar", stylebox(C_AMBER, 4, Color(0, 0, 0, 0), 0, 0, 3))
	t.set_stylebox("grabber_pressed", "VScrollBar", stylebox(C_AMBER, 4, Color(0, 0, 0, 0), 0, 0, 3))
	t.set_constant("separation", "HSeparator", 12)
	t.set_stylebox("separator", "HSeparator", stylebox(Color(1, 1, 1, 0.08), 1, Color(0, 0, 0, 0), 0, 0, 1))

	# CheckButton uses default icons but matches our colours.
	t.set_font("font", "CheckButton", font("medium"))
	t.set_font_size("font_size", "CheckButton", 14)
	t.set_color("font_color", "CheckButton", C_TEXT)
	t.set_color("font_pressed_color", "CheckButton", C_TEXT)
	t.set_color("font_hover_color", "CheckButton", Color.WHITE)

	# RichTextLabel
	t.set_font("normal_font", "RichTextLabel", font("regular"))
	t.set_font_size("normal_font_size", "RichTextLabel", 14)

	_theme = t
	return t

static func _label_variation(t: Theme, var_name: String, size: int, fnt: String, color: Color, align: int = -1) -> void:
	t.set_type_variation(var_name, "Label")
	t.set_font("font", var_name, font(fnt))
	t.set_font_size("font_size", var_name, size)
	t.set_color("font_color", var_name, color)
	if align >= 0:
		t.set_constant("horizontal_alignment", var_name, align)

static func _panel_variation(t: Theme, var_name: String, sb: StyleBoxFlat) -> void:
	t.set_type_variation(var_name, "PanelContainer")
	t.set_stylebox("panel", var_name, sb)

# ---------------------------------------------------------------------------
# Builders
# ---------------------------------------------------------------------------

static func label(text: String, variation: String = "", size: int = 0, color: Variant = null) -> Label:
	var l := Label.new()
	if variation != "":
		l.theme_type_variation = variation
	l.text = text
	if variation == "CenterLabel":
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if size > 0:
		l.add_theme_font_size_override("font_size", size)
	if color != null:
		l.add_theme_color_override("font_color", color)
	return l

static func wrapped(text: String, variation: String = "MutedLabel", min_width: float = 0.0) -> Label:
	var l := label(text, variation)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if min_width > 0.0:
		l.custom_minimum_size.x = min_width
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

static func button(text: String, variant: String = "", min_height: float = 46.0, min_width: float = 0.0) -> Button:
	var b := Button.new()
	if variant != "":
		b.theme_type_variation = variant
	b.text = text
	b.custom_minimum_size = Vector2(min_width, min_height)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(_click_feedback)
	return b

static func _click_feedback() -> void:
	AudioManager.play_ui("ui_click", -6.0)

static func panel(variation: String = "") -> PanelContainer:
	var p := PanelContainer.new()
	if variation != "":
		p.theme_type_variation = variation
	return p

static func hbox(sep: int = 12) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h

static func vbox(sep: int = 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v

static func spacer(expand_h: bool = true, expand_v: bool = false, min_size: Vector2 = Vector2.ZERO) -> Control:
	var c := Control.new()
	c.custom_minimum_size = min_size
	if expand_h:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if expand_v:
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

static func margin(inner: Control, left: int = 16, top: int = 16, right: int = 16, bottom: int = 16) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", left)
	m.add_theme_constant_override("margin_top", top)
	m.add_theme_constant_override("margin_right", right)
	m.add_theme_constant_override("margin_bottom", bottom)
	m.add_child(inner)
	return m

static func full_rect(c: Control) -> Control:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c

static func chip(text: String, color: Color = C_AMBER, filled: bool = false) -> PanelContainer:
	var p := PanelContainer.new()
	var bg := Color(color.r, color.g, color.b, 0.85 if filled else 0.14)
	p.add_theme_stylebox_override("panel", pill_style(bg, 18, 12, 5))
	var l := label(text, "SmallLabel", 12)
	l.add_theme_color_override("font_color", C_INK if filled else color)
	p.add_child(l)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

static func badge(text: String, color: Color = C_AMBER, size: float = 46.0, font_size: int = 15) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(size, size)
	p.add_theme_stylebox_override("panel", stylebox(Color(color.r, color.g, color.b, 0.16), int(size * 0.28), Color(color.r, color.g, color.b, 0.35), 1, 4, 4))
	var l := label(text, "CenterLabel", font_size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p

static func divider(color: Color = Color(1, 1, 1, 0.08), height: int = 1) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.custom_minimum_size = Vector2(0, height)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

static func gradient_rect(colors: Array, from: Vector2 = Vector2(0, 0), to: Vector2 = Vector2(1, 0), offsets: Array = []) -> TextureRect:
	var g := Gradient.new()
	var cols := PackedColorArray()
	var offs := PackedFloat32Array()
	for i in range(colors.size()):
		cols.append(colors[i])
		if not offsets.is_empty() and i < offsets.size():
			offs.append(float(offsets[i]))
		else:
			offs.append(float(i) / float(maxi(1, colors.size() - 1)))
	g.colors = cols
	g.offsets = offs
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 256
	tex.height = 8
	tex.fill_from = from
	tex.fill_to = to
	var tr := TextureRect.new()
	tr.texture = tex
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr

static func scroll_box() -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return s

static func stat_tile(title: String, value: String, color: Color = C_TEXT, min_width: float = 120.0) -> PanelContainer:
	var p := panel("SoftPanel")
	p.custom_minimum_size.x = min_width
	var v := vbox(2)
	v.add_child(label(title, "SmallLabel"))
	var val := label(value, "StatLabel", 22, color)
	v.add_child(val)
	p.add_child(v)
	return p

static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()

static func to_color(hex: String, fallback: Color = Color.WHITE) -> Color:
	if hex.is_valid_html_color():
		return Color(hex)
	return fallback

static func alpha(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, a)

static func screen_header(title: String, hindi: String, subtitle: String, back_cb: Callable) -> HBoxContainer:
	var h := hbox(14)
	var back := button("←  BACK", "GhostButton", 44, 104)
	back.pressed.connect(back_cb)
	h.add_child(back)
	var vb := vbox(0)
	var title_row := hbox(10)
	title_row.add_child(label(title, "TitleLabel", 30))
	if hindi != "":
		title_row.add_child(label(hindi, "HindiLabel", 15, C_AMBER))
	vb.add_child(title_row)
	if subtitle != "":
		vb.add_child(label(subtitle, "MutedLabel", 13))
	h.add_child(vb)
	return h

static func set_focus_ring(control: Control, color: Color = C_AMBER) -> void:
	control.add_theme_stylebox_override("focus", stylebox(Color(0, 0, 0, 0), 12, color, 2, 12, 8))

extends RefCounted

const TITLE_FONT = preload("res://assets/fonts/cinzel/Cinzel.ttf")
const TEXT := Color("#edf0f2")
const MUTED := Color("#a8b7bd")
const GOLD := Color("#e9c47f")
const READY := Color("#9addbd")
const PANEL := Color("#111d24f7")
const BORDER := Color("#344751")
const FIELD := Color("#192830")

static func build() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 16
	theme.set_color("font_color", "Label", TEXT)
	theme.set_color("font_color", "LineEdit", TEXT)
	theme.set_color("font_placeholder_color", "LineEdit", MUTED)
	theme.set_color("caret_color", "LineEdit", GOLD)
	theme.set_stylebox("normal", "LineEdit", frame(FIELD, BORDER, 9, 12, 8))
	theme.set_stylebox("read_only", "LineEdit", frame(FIELD, BORDER, 9, 12, 8))
	theme.set_stylebox("focus", "LineEdit", focus())
	theme.set_stylebox("panel", "PopupMenu", frame(PANEL, BORDER, 9, 8, 8))
	theme.set_color("font_color", "PopupMenu", TEXT)
	theme.set_stylebox("hover", "PopupMenu", frame(FIELD, BORDER, 6, 6, 5))
	theme.set_constant("separation", "VBoxContainer", 8)
	theme.set_constant("separation", "HBoxContainer", 8)
	theme.set_constant("h_separation", "GridContainer", 12)
	theme.set_constant("v_separation", "GridContainer", 8)
	for type: String in ["Button", "OptionButton", "PrimaryButton", "ModeButton", "QuietButton"]:
		if type.ends_with("Button") and type not in ["Button", "OptionButton"]:
			theme.set_type_variation(type, "Button")
		var primary := type == "PrimaryButton"
		var surface := GOLD if primary else FIELD
		var stroke := GOLD if primary else BORDER
		if type == "QuietButton":
			surface = Color.TRANSPARENT
		theme.set_stylebox("normal", type, frame(surface, stroke, 8, 12, 8))
		theme.set_stylebox("hover", type, frame(stroke.lightened(0.14), stroke, 8, 12, 8))
		theme.set_stylebox("pressed", type, frame(Color("#586053"), GOLD, 8, 12, 8))
		theme.set_stylebox("disabled", type, frame(Color("#202b31"), BORDER, 8, 12, 8))
		theme.set_stylebox("focus", type, focus())
		var color := Color("#201812") if primary else TEXT
		theme.set_color("font_color", type, color)
		theme.set_color("font_hover_color", type, color)
		theme.set_color("font_pressed_color", type, TEXT)
		theme.set_color("font_disabled_color", type, Color("#919fa8"))
	return theme

static func frame(surface: Color, stroke: Color, radius: int, horizontal: int, vertical: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = surface
	box.border_color = stroke
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	box.content_margin_left = horizontal
	box.content_margin_right = horizontal
	box.content_margin_top = vertical
	box.content_margin_bottom = vertical
	return box

static func focus() -> StyleBoxFlat:
	var border := frame(Color.TRANSPARENT, GOLD, 8, 0, 0)
	border.draw_center = false
	border.set_border_width_all(2)
	return border

static func canvas(layer: CanvasLayer) -> Control:
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = build()
	layer.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := TextureRect.new()
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.43, 1.0])
	gradient.colors = PackedColorArray([Color("#0a1118f5"), Color("#0a11186e"), Color("#0a11182b")])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 512
	texture.height = 8
	shade.texture = texture
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return root

static func label(text: String, size: int, color: Color = TEXT, title: bool = false) -> Label:
	var result := Label.new()
	result.text = text
	result.add_theme_font_size_override("font_size", size)
	result.add_theme_color_override("font_color", color)
	if title:
		result.add_theme_font_override("font", TITLE_FONT)
	return result

static func rule() -> ColorRect:
	var line := ColorRect.new()
	line.color = BORDER
	line.custom_minimum_size.y = 1.0
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line

static func button(text: String, variant: StringName = &"Button") -> Button:
	var result := Button.new()
	result.text = text
	result.theme_type_variation = variant
	result.custom_minimum_size.y = 40.0
	return result

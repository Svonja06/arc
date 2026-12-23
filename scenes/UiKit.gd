class_name UiKit
extends RefCounted

const BG := Color(0.027, 0.043, 0.078, 1.0)
const PANEL := Color(0.06, 0.09, 0.15, 0.92)
const CYAN := Color(0.24, 0.94, 1.0, 1.0)
const TEXT := Color(0.90, 0.95, 1.0, 1.0)
const MUTED := Color(0.62, 0.72, 0.82, 1.0)
const DANGER := Color(1.0, 0.42, 0.42, 1.0)
const GOLD := Color(1.0, 0.82, 0.35, 1.0)


static func fill_bg(root: Control) -> ColorRect:
	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	return bg


static func title(text: String, size: int = 48) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", CYAN)
	return label


static func body(text: String, size: int = 18) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", TEXT)
	return label


static func button(text: String, min_size: Vector2 = Vector2(280, 52)) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = min_size
	btn.add_theme_font_size_override("font_size", 20)
	btn.add_theme_color_override("font_color", TEXT)
	btn.add_theme_color_override("font_hover_color", CYAN)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.08, 0.14, 0.22, 0.95)
	normal.border_color = CYAN
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(10)
	normal.content_margin_left = 16
	normal.content_margin_right = 16
	var hover := normal.duplicate()
	hover.bg_color = Color(0.10, 0.22, 0.32, 0.98)
	var pressed := normal.duplicate()
	pressed.bg_color = Color(0.12, 0.28, 0.38, 1.0)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", hover)
	return btn


static func panel() -> PanelContainer:
	var panel_node := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.border_color = Color(CYAN.r, CYAN.g, CYAN.b, 0.45)
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	panel_node.add_theme_stylebox_override("panel", style)
	return panel_node


static func bar(value: float, max_value: float, fill: Color = CYAN) -> ProgressBar:
	var bar_node := ProgressBar.new()
	bar_node.min_value = 0.0
	bar_node.max_value = maxf(max_value, 0.001)
	bar_node.value = value
	bar_node.show_percentage = false
	bar_node.custom_minimum_size = Vector2(220, 18)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.1, 0.16, 1)
	bg.set_corner_radius_all(6)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill
	fg.set_corner_radius_all(6)
	bar_node.add_theme_stylebox_override("background", bg)
	bar_node.add_theme_stylebox_override("fill", fg)
	return bar_node

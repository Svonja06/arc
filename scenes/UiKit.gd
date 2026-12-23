class_name UiKit
extends RefCounted

const BG := Color(0.018, 0.024, 0.045, 1.0)
const PANEL := Color(0.045, 0.055, 0.10, 0.88)
const CYAN := Color(0.24, 0.94, 1.0, 1.0)
const MAGENTA := Color(1.0, 0.32, 0.86, 1.0)
const VIOLET := Color(0.62, 0.42, 1.0, 1.0)
const TEXT := Color(0.93, 0.97, 1.0, 1.0)
const MUTED := Color(0.58, 0.70, 0.82, 1.0)
const DANGER := Color(1.0, 0.38, 0.48, 1.0)
const GOLD := Color(1.0, 0.84, 0.38, 1.0)


static func viewport_size() -> Vector2:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		return tree.root.get_visible_rect().size
	return Vector2(1280, 720)


static func is_portrait() -> bool:
	var size := viewport_size()
	return size.y > size.x * 1.05


static func is_compact() -> bool:
	var size := viewport_size()
	return minf(size.x, size.y) < 780.0 or is_portrait()


static func ui_scale() -> float:
	var size := viewport_size()
	var short_side := minf(size.x, size.y)
	if is_portrait():
		return clampf(short_side / 640.0, 1.12, 1.55)
	if short_side < 780.0:
		return 1.18
	return 1.0


static func scaled_font(size: int) -> int:
	return int(round(float(size) * ui_scale()))


static func scaled_size(size: Vector2) -> Vector2:
	return size * ui_scale()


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
	label.add_theme_font_size_override("font_size", scaled_font(size))
	label.add_theme_color_override("font_color", CYAN)
	label.add_theme_color_override("font_outline_color", Color(CYAN.r, CYAN.g, CYAN.b, 0.35))
	label.add_theme_constant_override("outline_size", 10)
	return label


static func body(text: String, size: int = 18) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", scaled_font(size))
	label.add_theme_color_override("font_color", TEXT)
	return label


static func button(text: String, min_size: Vector2 = Vector2(280, 52)) -> Button:
	return _styled_button(text, min_size, false, false)


static func primary_button(text: String, min_size: Vector2 = Vector2(320, 64)) -> Button:
	return _styled_button(text, min_size, true, false)


static func pill_button(text: String, min_size: Vector2 = Vector2(148, 42)) -> Button:
	return _styled_button(text, min_size, false, true)


static func icon_button(text: String, min_size: Vector2 = Vector2(52, 52)) -> Button:
	var btn := _styled_button(text, min_size, false, true)
	btn.add_theme_font_size_override("font_size", scaled_font(22))
	return btn


static func _styled_button(text: String, min_size: Vector2, primary: bool, pill: bool) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = scaled_size(min_size)
	btn.add_theme_font_size_override("font_size", scaled_font(22 if primary else 18))
	btn.add_theme_color_override("font_color", Color(0.04, 0.07, 0.1, 1) if primary else TEXT)
	btn.add_theme_color_override("font_hover_color", Color(0.02, 0.05, 0.08, 1) if primary else CYAN)
	btn.add_theme_color_override("font_pressed_color", Color(0.02, 0.04, 0.07, 1) if primary else MAGENTA)
	var radius := 22 if pill or primary else 14
	var normal := StyleBoxFlat.new()
	normal.bg_color = CYAN if primary else Color(0.06, 0.09, 0.16, 0.92)
	normal.border_color = Color(1, 1, 1, 0.18) if primary else Color(CYAN.r, CYAN.g, CYAN.b, 0.7)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(radius)
	normal.content_margin_left = 18
	normal.content_margin_right = 18
	normal.shadow_color = Color(CYAN.r, CYAN.g, CYAN.b, 0.28 if primary else 0.12)
	normal.shadow_size = 10 if primary else 4
	var hover := normal.duplicate()
	hover.bg_color = Color(0.55, 0.98, 1.0, 1) if primary else Color(0.10, 0.16, 0.26, 0.96)
	hover.border_color = MAGENTA if not primary else Color(1, 1, 1, 0.4)
	var pressed := normal.duplicate()
	pressed.bg_color = MAGENTA if primary else Color(0.14, 0.10, 0.22, 1.0)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", hover)
	btn.mouse_entered.connect(func(): btn.scale = Vector2(1.03, 1.03))
	btn.mouse_exited.connect(func(): btn.scale = Vector2.ONE)
	btn.pivot_offset = btn.custom_minimum_size * 0.5
	return btn


static func panel() -> PanelContainer:
	var panel_node := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.border_color = Color(CYAN.r, CYAN.g, CYAN.b, 0.42)
	style.set_border_width_all(2)
	style.set_corner_radius_all(18)
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 16
	style.content_margin_bottom = 16
	style.shadow_color = Color(CYAN.r, CYAN.g, CYAN.b, 0.12)
	style.shadow_size = 12
	panel_node.add_theme_stylebox_override("panel", style)
	return panel_node


static func bar(value: float, max_value: float, fill: Color = CYAN) -> ProgressBar:
	var bar_node := ProgressBar.new()
	bar_node.min_value = 0.0
	bar_node.max_value = maxf(max_value, 0.001)
	bar_node.value = value
	bar_node.show_percentage = false
	bar_node.custom_minimum_size = Vector2(220, 12)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.07, 0.09, 0.14, 1)
	bg.set_corner_radius_all(8)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill
	fg.set_corner_radius_all(8)
	bar_node.add_theme_stylebox_override("background", bg)
	bar_node.add_theme_stylebox_override("fill", fg)
	return bar_node


static func swatch(color: Color, selected: bool, locked: bool) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(36, 36)
	btn.text = ""
	var style := StyleBoxFlat.new()
	style.bg_color = color if not locked else color.darkened(0.45)
	style.border_color = Color(1, 1, 1, 0.9) if selected else Color(color.r, color.g, color.b, 0.7)
	style.set_border_width_all(3 if selected else 2)
	style.set_corner_radius_all(18)
	btn.add_theme_stylebox_override("normal", style)
	btn.add_theme_stylebox_override("hover", style)
	btn.add_theme_stylebox_override("pressed", style)
	return btn

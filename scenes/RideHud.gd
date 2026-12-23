class_name RideHud
extends CanvasLayer

signal pause_pressed
signal retry_pressed
signal garage_pressed
signal menu_pressed
signal resume_pressed

var distance_label: Label
var arc_label: Label
var combo_label: Label
var goal_label: Label
var overlay: Control
var overlay_title: Label
var overlay_stats: Label
var overlay_best: Label
var pause_panel: Control
var pause_btn: Button
var _combo_timer: float = 0.0
var _root: Control


func _ready() -> void:
	layer = 15
	_build()
	get_viewport().size_changed.connect(_on_viewport_resized)


func _process(delta: float) -> void:
	if _combo_timer > 0.0:
		_combo_timer -= delta
		if _combo_timer <= 0.0 and combo_label:
			combo_label.text = ""


func pause_rect() -> Rect2:
	if pause_btn == null:
		return Rect2()
	return pause_btn.get_global_rect().grow(12.0)


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	var scale := UiKit.ui_scale()
	var pad := 18.0 * scale
	var dist_size := UiKit.scaled_font(28)
	var arc_size := UiKit.scaled_font(20)
	var goal_size := UiKit.scaled_font(16)
	var pause_side := 64.0 * scale

	distance_label = _hud_label("0 m")
	distance_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	distance_label.offset_left = pad
	distance_label.offset_top = pad * 0.7
	distance_label.offset_right = pad + 280.0 * scale
	distance_label.offset_bottom = pad + 36.0 * scale
	distance_label.add_theme_font_size_override("font_size", dist_size)
	_root.add_child(distance_label)

	arc_label = _hud_label("ARC  0")
	arc_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	arc_label.offset_left = pad
	arc_label.offset_top = pad + 32.0 * scale
	arc_label.offset_right = pad + 280.0 * scale
	arc_label.offset_bottom = pad + 62.0 * scale
	arc_label.add_theme_font_size_override("font_size", arc_size)
	arc_label.add_theme_color_override("font_color", UiKit.CYAN)
	_root.add_child(arc_label)

	combo_label = _hud_label("")
	combo_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	combo_label.anchor_left = 0.5
	combo_label.anchor_right = 0.5
	combo_label.offset_left = -240.0 * scale
	combo_label.offset_right = 240.0 * scale
	combo_label.offset_top = 16.0 * scale
	combo_label.offset_bottom = 58.0 * scale
	combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	combo_label.add_theme_font_size_override("font_size", UiKit.scaled_font(24))
	combo_label.add_theme_color_override("font_color", UiKit.MAGENTA)
	_root.add_child(combo_label)

	goal_label = _hud_label("")
	goal_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	goal_label.offset_left = pad
	goal_label.offset_top = pad + 62.0 * scale
	goal_label.offset_right = pad + 420.0 * scale
	goal_label.offset_bottom = pad + 92.0 * scale
	goal_label.add_theme_font_size_override("font_size", goal_size)
	goal_label.add_theme_color_override("font_color", UiKit.MUTED)
	_root.add_child(goal_label)

	pause_btn = UiKit.icon_button("II", Vector2(pause_side, pause_side))
	pause_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pause_btn.anchor_left = 1.0
	pause_btn.anchor_right = 1.0
	pause_btn.offset_left = -pad - pause_side
	pause_btn.offset_right = -pad
	pause_btn.offset_top = pad * 0.7
	pause_btn.offset_bottom = pad * 0.7 + pause_side
	pause_btn.pressed.connect(func(): pause_pressed.emit())
	_root.add_child(pause_btn)

	overlay = _make_overlay()
	_root.add_child(overlay)
	pause_panel = _make_pause()
	_root.add_child(pause_panel)


func _on_viewport_resized() -> void:
	if _root == null:
		return
	for child in get_children():
		remove_child(child)
		child.free()
	_build()


func update_stats(distance: float, arc: int) -> void:
	distance_label.text = "%d m" % int(distance)
	arc_label.text = "ARC  %d" % arc


func flash_combo(text: String) -> void:
	combo_label.text = text
	_combo_timer = 1.35


func set_goal(label: String, _ratio: float) -> void:
	goal_label.text = label


func show_summary(title: String, stats: Dictionary) -> void:
	overlay_title.text = title
	overlay_stats.text = "%d m     %d flips     %d Arc" % [
		int(stats.get("distance", 0.0)),
		int(stats.get("flips", 0)),
		int(stats.get("arc", 0)),
	]
	overlay_best.visible = bool(stats.get("new_best", false))
	overlay.visible = true
	pause_panel.visible = false
	pause_btn.visible = false


func show_pause(show: bool) -> void:
	pause_panel.visible = show


func hide_overlays() -> void:
	overlay.visible = false
	pause_panel.visible = false
	pause_btn.visible = true


func _hud_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", UiKit.scaled_font(18))
	label.add_theme_color_override("font_color", UiKit.TEXT)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _make_overlay() -> Control:
	var wrap := Control.new()
	wrap.set_anchors_preset(Control.PRESET_FULL_RECT)
	wrap.visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.015, 0.03, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	wrap.add_child(dim)
	var panel := UiKit.panel()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	var half_w := 250.0 * UiKit.ui_scale()
	var half_h := 190.0 * UiKit.ui_scale()
	if UiKit.is_portrait():
		half_w = minf(half_w, UiKit.viewport_size().x * 0.42)
		half_h = 220.0 * UiKit.ui_scale()
	panel.offset_left = -half_w
	panel.offset_right = half_w
	panel.offset_top = -half_h
	panel.offset_bottom = half_h
	wrap.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	overlay_title = UiKit.title("WIPEOUT", 34)
	overlay_best = UiKit.body("NEW BEST", 16)
	overlay_best.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overlay_best.add_theme_color_override("font_color", UiKit.GOLD)
	overlay_best.visible = false
	overlay_stats = UiKit.body("", 20)
	overlay_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(overlay_title)
	v.add_child(overlay_best)
	v.add_child(overlay_stats)
	var retry := UiKit.primary_button("TAP / SPACE TO RETRY", Vector2(320, 56))
	retry.pressed.connect(func(): retry_pressed.emit())
	var garage := UiKit.pill_button("GARAGE", Vector2(200, 48))
	garage.pressed.connect(func(): garage_pressed.emit())
	var menu := UiKit.pill_button("MENU", Vector2(200, 48))
	menu.pressed.connect(func(): menu_pressed.emit())
	v.add_child(retry)
	v.add_child(garage)
	v.add_child(menu)
	return wrap


func _make_pause() -> Control:
	var wrap := Control.new()
	wrap.set_anchors_preset(Control.PRESET_FULL_RECT)
	wrap.visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.015, 0.03, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	wrap.add_child(dim)
	var panel := UiKit.panel()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	var half_w := 190.0 * UiKit.ui_scale()
	var half_h := 150.0 * UiKit.ui_scale()
	if UiKit.is_portrait():
		half_w = minf(half_w, UiKit.viewport_size().x * 0.40)
	panel.offset_left = -half_w
	panel.offset_right = half_w
	panel.offset_top = -half_h
	panel.offset_bottom = half_h
	wrap.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	v.add_child(UiKit.title("Paused", 30))
	var resume := UiKit.primary_button("Resume", Vector2(240, 52))
	resume.pressed.connect(func(): resume_pressed.emit())
	var retry := UiKit.pill_button("Restart", Vector2(200, 46))
	retry.pressed.connect(func(): retry_pressed.emit())
	var menu := UiKit.pill_button("Main Menu", Vector2(200, 46))
	menu.pressed.connect(func(): menu_pressed.emit())
	v.add_child(resume)
	v.add_child(retry)
	v.add_child(menu)
	return wrap

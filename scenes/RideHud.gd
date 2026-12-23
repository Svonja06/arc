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


func _process(delta: float) -> void:
	if _combo_timer > 0.0:
		_combo_timer -= delta
		if _combo_timer <= 0.0 and combo_label:
			combo_label.text = ""


func pause_rect() -> Rect2:
	if pause_btn == null:
		return Rect2()
	return pause_btn.get_global_rect().grow(8.0)


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	distance_label = _hud_label("0 m")
	distance_label.position = Vector2(22, 16)
	distance_label.add_theme_font_size_override("font_size", 26)
	_root.add_child(distance_label)

	arc_label = _hud_label("ARC  0")
	arc_label.position = Vector2(22, 48)
	arc_label.add_theme_color_override("font_color", UiKit.CYAN)
	_root.add_child(arc_label)

	combo_label = _hud_label("")
	combo_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	combo_label.anchor_left = 0.5
	combo_label.anchor_right = 0.5
	combo_label.offset_left = -220
	combo_label.offset_right = 220
	combo_label.offset_top = 18
	combo_label.offset_bottom = 56
	combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	combo_label.add_theme_font_size_override("font_size", 24)
	combo_label.add_theme_color_override("font_color", UiKit.MAGENTA)
	_root.add_child(combo_label)

	goal_label = _hud_label("")
	goal_label.position = Vector2(22, 76)
	goal_label.add_theme_font_size_override("font_size", 15)
	goal_label.add_theme_color_override("font_color", UiKit.MUTED)
	_root.add_child(goal_label)

	pause_btn = UiKit.icon_button("II", Vector2(48, 48))
	pause_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pause_btn.anchor_left = 1.0
	pause_btn.anchor_right = 1.0
	pause_btn.offset_left = -66
	pause_btn.offset_right = -18
	pause_btn.offset_top = 14
	pause_btn.offset_bottom = 62
	pause_btn.pressed.connect(func(): pause_pressed.emit())
	_root.add_child(pause_btn)

	overlay = _make_overlay()
	_root.add_child(overlay)
	pause_panel = _make_pause()
	_root.add_child(pause_panel)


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
	label.add_theme_font_size_override("font_size", 18)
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
	panel.offset_left = -240
	panel.offset_right = 240
	panel.offset_top = -168
	panel.offset_bottom = 176
	wrap.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	overlay_title = UiKit.title("Wrecked", 34)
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
	var garage := UiKit.pill_button("GARAGE", Vector2(200, 44))
	garage.pressed.connect(func(): garage_pressed.emit())
	var menu := UiKit.pill_button("MENU", Vector2(200, 44))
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
	panel.offset_left = -180
	panel.offset_right = 180
	panel.offset_top = -130
	panel.offset_bottom = 140
	wrap.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	v.add_child(UiKit.title("Paused", 30))
	var resume := UiKit.primary_button("Resume", Vector2(240, 50))
	resume.pressed.connect(func(): resume_pressed.emit())
	var retry := UiKit.pill_button("Restart", Vector2(200, 42))
	retry.pressed.connect(func(): retry_pressed.emit())
	var menu := UiKit.pill_button("Main Menu", Vector2(200, 42))
	menu.pressed.connect(func(): menu_pressed.emit())
	v.add_child(resume)
	v.add_child(retry)
	v.add_child(menu)
	return wrap

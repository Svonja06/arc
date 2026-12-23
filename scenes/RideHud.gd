class_name RideHud
extends CanvasLayer

signal pause_pressed
signal retry_pressed
signal garage_pressed
signal menu_pressed
signal resume_pressed

var distance_label: Label
var speed_label: Label
var arc_label: Label
var fuel_bar: ProgressBar
var combo_label: Label
var goal_label: Label
var goal_bar: ProgressBar
var overlay: Control
var overlay_title: Label
var overlay_body: Label
var pause_panel: Control


func _ready() -> void:
	layer = 15
	_build()


func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var top := HBoxContainer.new()
	top.position = Vector2(18, 14)
	top.add_theme_constant_override("separation", 18)
	root.add_child(top)

	distance_label = _hud_label("0 m")
	speed_label = _hud_label("0 km/h")
	arc_label = _hud_label("Arc 0")
	top.add_child(distance_label)
	top.add_child(speed_label)
	top.add_child(arc_label)

	var fuel_box := VBoxContainer.new()
	fuel_box.position = Vector2(18, 52)
	root.add_child(fuel_box)
	var fuel_caption := _hud_label("FUEL")
	fuel_caption.add_theme_font_size_override("font_size", 12)
	fuel_box.add_child(fuel_caption)
	fuel_bar = UiKit.bar(100, 100, Color(1.0, 0.72, 0.22))
	fuel_box.add_child(fuel_bar)

	combo_label = _hud_label("")
	combo_label.position = Vector2(18, 108)
	combo_label.add_theme_color_override("font_color", UiKit.GOLD)
	root.add_child(combo_label)

	goal_label = _hud_label("")
	goal_label.position = Vector2(18, 136)
	root.add_child(goal_label)
	goal_bar = UiKit.bar(0, 1)
	goal_bar.position = Vector2(18, 164)
	goal_bar.visible = false
	root.add_child(goal_bar)

	var pause_btn := UiKit.button("Pause", Vector2(110, 40))
	pause_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pause_btn.anchor_left = 1.0
	pause_btn.anchor_right = 1.0
	pause_btn.offset_left = -128
	pause_btn.offset_right = -18
	pause_btn.offset_top = 14
	pause_btn.offset_bottom = 54
	pause_btn.pressed.connect(func(): pause_pressed.emit())
	root.add_child(pause_btn)

	overlay = _make_overlay()
	root.add_child(overlay)
	pause_panel = _make_pause()
	root.add_child(pause_panel)


func update_stats(distance: float, speed: float, arc: int, fuel: float, capacity: float, combo: int, flips: int) -> void:
	distance_label.text = "%d m" % int(distance)
	speed_label.text = "%d km/h" % int(speed)
	arc_label.text = "Arc %d" % arc
	fuel_bar.max_value = capacity
	fuel_bar.value = fuel
	if combo > 0:
		combo_label.text = "FLIP COMBO x%d   total %d" % [combo, flips]
	elif flips > 0:
		combo_label.text = "Flips %d" % flips
	else:
		combo_label.text = ""


func set_goal(label: String, ratio: float) -> void:
	goal_label.text = label
	goal_bar.visible = not label.is_empty()
	goal_bar.value = ratio


func show_summary(title: String, body: String) -> void:
	overlay_title.text = title
	overlay_body.text = body
	overlay.visible = true
	pause_panel.visible = false


func show_pause(show: bool) -> void:
	pause_panel.visible = show


func hide_overlays() -> void:
	overlay.visible = false
	pause_panel.visible = false


func _hud_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", UiKit.TEXT)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _make_overlay() -> Control:
	var wrap := Control.new()
	wrap.set_anchors_preset(Control.PRESET_FULL_RECT)
	wrap.visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	wrap.add_child(dim)
	var panel := UiKit.panel()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -220
	panel.offset_right = 220
	panel.offset_top = -150
	panel.offset_bottom = 160
	wrap.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	overlay_title = UiKit.title("Run Over", 32)
	overlay_body = UiKit.body("", 18)
	overlay_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(overlay_title)
	v.add_child(overlay_body)
	var retry := UiKit.button("Retry")
	retry.pressed.connect(func(): retry_pressed.emit())
	var garage := UiKit.button("Garage")
	garage.pressed.connect(func(): garage_pressed.emit())
	var menu := UiKit.button("Main Menu")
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
	dim.color = Color(0.02, 0.03, 0.06, 0.65)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	wrap.add_child(dim)
	var panel := UiKit.panel()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -180
	panel.offset_right = 180
	panel.offset_top = -120
	panel.offset_bottom = 130
	wrap.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	v.add_child(UiKit.title("Paused", 30))
	var resume := UiKit.button("Resume")
	resume.pressed.connect(func(): resume_pressed.emit())
	var retry := UiKit.button("Restart")
	retry.pressed.connect(func(): retry_pressed.emit())
	var menu := UiKit.button("Main Menu")
	menu.pressed.connect(func(): menu_pressed.emit())
	v.add_child(resume)
	v.add_child(retry)
	v.add_child(menu)
	return wrap

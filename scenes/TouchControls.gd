class_name TouchControls
extends CanvasLayer

signal gas_changed(value: float)
signal brake_changed(value: float)

var gas: float = 0.0
var brake: float = 0.0
var _gas_btn: Button
var _brake_btn: Button


func _ready() -> void:
	layer = 20
	var show := DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or OS.has_feature("web")
	if not show and not bool(SaveManager.data.get("settings", {}).get("touch_controls", true)):
		visible = false
	_brake_btn = _make_pedal("BRAKE / TILT", true)
	_gas_btn = _make_pedal("GAS", false)
	_layout()
	get_viewport().size_changed.connect(_layout)


func _make_pedal(text: String, left: bool) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 18)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.14, 0.22, 0.72)
	style.border_color = Color(0.24, 0.94, 1.0, 0.8)
	style.set_border_width_all(2)
	style.set_corner_radius_all(18)
	btn.add_theme_stylebox_override("normal", style)
	btn.add_theme_stylebox_override("hover", style)
	btn.add_theme_stylebox_override("pressed", style)
	add_child(btn)
	if left:
		btn.button_down.connect(func(): _set_brake(1.0))
		btn.button_up.connect(func(): _set_brake(0.0))
	else:
		btn.button_down.connect(func(): _set_gas(1.0))
		btn.button_up.connect(func(): _set_gas(0.0))
	return btn


func _layout() -> void:
	var size := get_viewport().get_visible_rect().size
	var w := clampf(size.x * 0.22, 120.0, 200.0)
	var h := clampf(size.y * 0.18, 78.0, 120.0)
	_brake_btn.position = Vector2(18, size.y - h - 18)
	_brake_btn.size = Vector2(w, h)
	_gas_btn.position = Vector2(size.x - w - 18, size.y - h - 18)
	_gas_btn.size = Vector2(w, h)


func _set_gas(value: float) -> void:
	gas = value
	gas_changed.emit(gas)


func _set_brake(value: float) -> void:
	brake = value
	brake_changed.emit(brake)

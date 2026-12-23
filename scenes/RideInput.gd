class_name RideInput
extends Node

## Whole-screen Rider hold: throttle on the ground, backflip in the air. No pedals.

signal hold_changed(held: bool)
signal retry_tapped

var held: bool = false
var pointer_held: bool = false
var enabled: bool = true
var ignore_rect: Rect2 = Rect2()
var retry_mode: bool = false


func _ready() -> void:
	set_process(true)
	set_process_unhandled_input(true)


func _process(_delta: float) -> void:
	_refresh_held()


func _unhandled_input(event: InputEvent) -> void:
	if retry_mode and _is_retry_event(event):
		retry_tapped.emit()
		get_viewport().set_input_as_handled()
		return
	if not enabled:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _blocked(touch.position):
				return
			pointer_held = true
		else:
			pointer_held = false
		_refresh_held()
	elif event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index != MOUSE_BUTTON_LEFT:
			return
		if mouse.pressed:
			if _blocked(mouse.position):
				return
			pointer_held = true
		else:
			pointer_held = false
		_refresh_held()


func keyboard_held() -> bool:
	return Input.is_action_pressed("accelerate")


func _refresh_held() -> void:
	var next := enabled and (pointer_held or keyboard_held() or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not _mouse_blocked())
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and _mouse_blocked():
		pointer_held = false
		next = enabled and keyboard_held()
	if next != held:
		held = next
		hold_changed.emit(held)
	else:
		held = next


func _mouse_blocked() -> bool:
	return _blocked(get_viewport().get_mouse_position())


func _blocked(pos: Vector2) -> bool:
	if ignore_rect.size != Vector2.ZERO and ignore_rect.has_point(pos):
		return true
	return false


func _is_retry_event(event: InputEvent) -> bool:
	if event.is_action_pressed("accelerate") or event.is_action_pressed("restart"):
		return true
	if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		return not _blocked((event as InputEventScreenTouch).position)
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		return mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT and not _blocked(mouse.position)
	return false


static func action_keys() -> PackedStringArray:
	return PackedStringArray(["Space", "Up", "W", "Right", "D"])

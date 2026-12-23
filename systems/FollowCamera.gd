class_name FollowCamera
extends Camera2D

## Smooth follow camera with speed-based lookahead and zoom.

@export var follow_lerp: float = 6.5
@export var lookahead_factor: float = 0.28
@export var min_zoom: float = 0.72
@export var max_zoom: float = 1.08

var target: Node2D
var _look: Vector2 = Vector2.ZERO


func _ready() -> void:
	enabled = true
	position_smoothing_enabled = false
	make_current()


func set_target(node: Node2D) -> void:
	target = node
	if target:
		global_position = target.global_position + Vector2(80, -40)


func _physics_process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	var speed := 0.0
	var vel := Vector2.ZERO
	if target.has_method("get_follow_velocity"):
		vel = target.get_follow_velocity()
		speed = vel.length()
	elif target is RigidBody2D:
		vel = (target as RigidBody2D).linear_velocity
		speed = vel.length()
	var lookahead := Vector2(clampf(vel.x * lookahead_factor, -40.0, 220.0), -36.0)
	_look = _look.lerp(lookahead, 1.0 - exp(-follow_lerp * delta))
	var desired := target.global_position + _look
	global_position = global_position.lerp(desired, 1.0 - exp(-follow_lerp * delta))
	var z := clampf(max_zoom - speed / 1400.0, min_zoom, max_zoom)
	zoom = zoom.lerp(Vector2(z, z), 1.0 - exp(-3.0 * delta))

class_name FollowCamera
extends Camera2D

## Smooth follow camera with speed-based lookahead, zoom, and landing shake.

@export var follow_lerp: float = 7.2
@export var lookahead_factor: float = 0.32
@export var min_zoom: float = 0.68
@export var max_zoom: float = 1.05

var target: Node2D
var _look: Vector2 = Vector2.ZERO
var _shake: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	enabled = true
	position_smoothing_enabled = false
	make_current()
	_rng.randomize()


func set_target(node: Node2D) -> void:
	target = node
	if target:
		global_position = target.global_position + Vector2(80, -40)


func add_shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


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
	var lookahead := Vector2(clampf(vel.x * lookahead_factor, -40.0, 280.0), -42.0)
	_look = _look.lerp(lookahead, 1.0 - exp(-follow_lerp * delta))
	var desired := target.global_position + _look
	if _shake > 0.0:
		desired += Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * (_shake * 18.0)
		_shake = maxf(0.0, _shake - delta * 1.8)
	global_position = global_position.lerp(desired, 1.0 - exp(-follow_lerp * delta))
	var z := clampf(max_zoom - speed / 1800.0, min_zoom, max_zoom)
	zoom = zoom.lerp(Vector2(z, z), 1.0 - exp(-3.0 * delta))

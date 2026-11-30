class_name GTACamera
extends Camera2D
## Top-down follow camera (docs/design/02 §5): smooth follow, velocity look-ahead,
## speed based zoom-out (zoom out fast, zoom back in slowly) and screen shake.
## Shake: add_shake(amplitude_px, duration_s) or the legacy trauma based shake(0..1).

@export var target: Node2D
@export var follow_speed: float = 10.0
@export var look_ahead_time: float = 0.35
@export var max_look_ahead: float = 96.0
@export var look_ahead_rate: float = 4.0
@export_group("Zoom")
## Godot zoom: bigger = closer. 1.0 = 480x270 world px on screen.
@export var zoom_on_foot: float = 1.0
@export var zoom_in_car: float = 1.0
@export var zoom_fast: float = 0.75
@export var zoom_speed_ref: float = 260.0
@export var zoom_out_rate: float = 2.5
@export var zoom_in_rate: float = 1.5
@export_group("Shake")
## Crash shake: amplitude = clamp((v - threshold) / 40, 0, 4) px for 0.18 s.
@export var crash_shake_threshold: float = 80.0
@export var crash_shake_duration: float = 0.18
@export var max_shake_offset: float = 6.0
@export var shake_decay: float = 2.2

var trauma: float = 0.0
var shake_amplitude: float = 0.0
var shake_time: float = 0.0
var _shake_duration: float = 0.0
var _look: Vector2 = Vector2.ZERO
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	position_smoothing_enabled = false
	ignore_rotation = true
	zoom = Vector2.ONE * zoom_on_foot
	make_current()


func set_target(node: Node2D, snap: bool = false) -> void:
	target = node
	if snap:
		snap_to_target()


func snap_to_target() -> void:
	if target:
		global_position = target.global_position
		_look = Vector2.ZERO


func shake(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)


func add_shake(amplitude: float, duration: float) -> void:
	if amplitude >= shake_amplitude or shake_time <= 0.0:
		shake_amplitude = amplitude
		shake_time = duration
		_shake_duration = duration


func crash_shake(impact_speed: float) -> void:
	var amp := clampf((impact_speed - crash_shake_threshold) / 40.0, 0.0, 4.0)
	if amp > 0.0:
		add_shake(amp, crash_shake_duration)


func get_target_velocity() -> Vector2:
	if target is CharacterBody2D:
		return (target as CharacterBody2D).velocity
	return Vector2.ZERO


func get_desired_zoom() -> float:
	if not (target is VehicleController):
		return zoom_on_foot
	var t := clampf(get_target_velocity().length() / zoom_speed_ref, 0.0, 1.0)
	return lerpf(zoom_in_car, zoom_fast, t)


func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	var vel := get_target_velocity()
	var desired_look := (vel * look_ahead_time).limit_length(max_look_ahead)
	_look = _look.lerp(desired_look, 1.0 - exp(-look_ahead_rate * delta))
	global_position = global_position.lerp(target.global_position + _look, 1.0 - exp(-follow_speed * delta))
	var want := get_desired_zoom()
	var rate := zoom_out_rate if want < zoom.x else zoom_in_rate
	var z := lerpf(zoom.x, want, 1.0 - exp(-rate * delta))
	zoom = Vector2(z, z)
	var s := 0.0
	if trauma > 0.0:
		trauma = maxf(0.0, trauma - shake_decay * delta)
		s = trauma * trauma * max_shake_offset
	if shake_time > 0.0:
		shake_time = maxf(0.0, shake_time - delta)
		s = maxf(s, shake_amplitude * (shake_time / maxf(_shake_duration, 0.001)))
	offset = Vector2(roundf(_rng.randf_range(-s, s)), roundf(_rng.randf_range(-s, s))) if s > 0.0 else Vector2.ZERO

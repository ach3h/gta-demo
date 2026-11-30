class_name SkidMarks
extends Node2D
## FIFO pool of tyre-mark segments drawn on the ground in one canvas item
## (docs/design/02 §3.2: max 400 segments, #141018 @ 50 %, 30 s fade).

const GROUP := "skid_marks"

@export var max_segments: int = 400
@export var color: Color = Color(Color8(0x14, 0x10, 0x18), 0.5)
@export var width: float = 2.0
@export var fade_time: float = 30.0

var _segments: Array[PackedVector2Array] = []
var _times: PackedFloat64Array = PackedFloat64Array()
var _clock: float = 0.0
var _dirty: bool = false


func _ready() -> void:
	add_to_group(GROUP)
	z_as_relative = false
	z_index = -18


static func find(tree: SceneTree) -> SkidMarks:
	if tree == null:
		return null
	return tree.get_first_node_in_group(GROUP) as SkidMarks


func add_mark(from: Vector2, to: Vector2) -> void:
	if from.distance_squared_to(to) < 0.25:
		return
	_segments.append(PackedVector2Array([to_local(from), to_local(to)]))
	_times.append(_clock)
	if _segments.size() > max_segments:
		_segments.remove_at(0)
		_times.remove_at(0)
	_dirty = true


func get_segment_count() -> int:
	return _segments.size()


func clear_marks() -> void:
	_segments.clear()
	_times.clear()
	queue_redraw()


func _process(delta: float) -> void:
	_clock += delta
	while not _times.is_empty() and _clock - _times[0] > fade_time:
		_segments.remove_at(0)
		_times.remove_at(0)
		_dirty = true
	if _dirty or (not _segments.is_empty() and Engine.get_process_frames() % 30 == 0):
		_dirty = false
		queue_redraw()


func _draw() -> void:
	for i in _segments.size():
		var age := clampf((_clock - _times[i]) / fade_time, 0.0, 1.0)
		draw_line(_segments[i][0], _segments[i][1], Color(color, color.a * (1.0 - age)), width)

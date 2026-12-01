class_name TimeFX
extends Node
## Hit-stop and slow motion on Engine.time_scale, timed in real time (gta6/05 J2 / U3):
##  * hitstop(ms): time_scale 0.05 for ms; within 0.3 s only one (the longest) runs.
##    kill 50 ms, heavy crash 60 ms, explosion 80 ms, run-over 40 ms.
##  * slowmo(scale, seconds): WASTED / BUSTED (0.3 for 1.5 s); hit-stops are ignored meanwhile.
## The previous time_scale is restored afterwards. Mission timers use scaled delta, so the
## frozen time is automatically not counted.

const GROUP := "time_fx"
const HITSTOP_SCALE := 0.05
const THROTTLE := 0.3

static var enabled: bool = true

var hitstops: int = 0
var _saved: float = 1.0
var _end_ms: int = 0
var _last_start_ms: int = -100000
var _cur_len_ms: int = 0
var _active: bool = false
var _slowmo: bool = false


static func find(tree: SceneTree) -> TimeFX:
	return tree.get_first_node_in_group(GROUP) as TimeFX if tree else null


static func hit(tree: SceneTree, ms: int) -> void:
	var t := find(tree)
	if t:
		t.hitstop(ms)


func _ready() -> void:
	add_to_group(GROUP)
	process_mode = Node.PROCESS_MODE_ALWAYS


func is_active() -> bool:
	return _active


func hitstop(ms: int) -> bool:
	if not enabled or _slowmo or ms <= 0:
		return false
	var now := Time.get_ticks_msec()
	if _active:
		# same 0.3 s window: keep the longest
		if ms > _cur_len_ms:
			_end_ms = _last_start_ms + ms
			_cur_len_ms = ms
		return false
	if now - _last_start_ms < int(THROTTLE * 1000.0):
		return false
	_saved = Engine.time_scale
	Engine.time_scale = HITSTOP_SCALE * _saved
	_active = true
	_last_start_ms = now
	_cur_len_ms = ms
	_end_ms = now + ms
	hitstops += 1
	return true


func slowmo(scale: float, seconds: float) -> void:
	if _active:
		Engine.time_scale = _saved
		_active = false
	if not _slowmo:
		_saved = Engine.time_scale
	_slowmo = true
	Engine.time_scale = scale * _saved
	_end_ms = Time.get_ticks_msec() + int(seconds * 1000.0)


func end_slowmo() -> void:
	if _slowmo:
		_slowmo = false
		Engine.time_scale = _saved


func _process(_delta: float) -> void:
	if (_active or _slowmo) and Time.get_ticks_msec() >= _end_ms:
		Engine.time_scale = _saved
		_active = false
		_slowmo = false


func _exit_tree() -> void:
	if _active or _slowmo:
		Engine.time_scale = _saved
		_active = false
		_slowmo = false

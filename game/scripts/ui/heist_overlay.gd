class_name HeistOverlay
extends Control
## M10 bank interior as a full-screen UI overlay (gta6/03 §8, no level switch):
##   a  控制大厅  hold E 2.0 s (hostages 6 -> 0)
##   b1 钻孔      rhythm QTE: press E while the needle is inside each of 3 windows
##   b2 线缆摄像头 4-step direction sequence (Nicole's hint), wrong key restarts
##   b3 稳住门    hold E to push the needle, keep it in the middle zone for 3.0 s
##   c  抢现金    E = bag one bundle (1.5 s each, 10 max), Space (handbrake) = leave
## Every QTE failure costs 5 s of the police timer (T_police = 60 s x towers, shown at
## (216, 24) in teal, magenta + blinking under 15 s). Timer zero = "SWAT 突入！" ->
## emergency. Leaving with 10 bundles and time left = perfect.

signal finished(result: Dictionary)

enum Phase { A, B1, B2, B3, C, DONE }

const PHASE_NAMES := ["控制大厅", "钻孔", "线缆摄像头", "稳住金库门", "抢现金", ""]
const PENALTY := 5.0
const MAX_BUNDLES := 10
const DIRS := ["move_up", "move_right", "move_down", "move_left"]
const DIR_GLYPH := ["↑", "→", "↓", "←"]

var manager: MissionManager
var towers: int = 1
var phase: int = Phase.A
var progress: float = 0.0
var hostages: int = 6
var needle: float = 0.0
var window_index: int = 0
var windows: Array[float] = [0.22, 0.52, 0.8]
var sequence: Array[int] = []
var seq_index: int = 0
var door: float = 0.5
var door_hold: float = 0.0
var bundles: int = 0
var bag_timer: float = 0.0
var failures: int = 0
var message: String = ""
var _msg_time: float = 0.0
var _clock: float = 0.0
var _rng := RandomNumberGenerator.new()
var _font: Font


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_font = get_theme_default_font()
	_rng.seed = 1062
	_new_sequence()


func time_left() -> float:
	return manager.timer_left if manager else 60.0


func _new_sequence() -> void:
	sequence.clear()
	for i in 4:
		sequence.append(_rng.randi_range(0, 3))
	seq_index = 0


func _penalty(text: String) -> void:
	failures += 1
	if manager and manager.timer_left > 0.0:
		manager.timer_left = maxf(0.01, manager.timer_left - PENALTY)
	_say(text + "  -5 s")


func _say(t: String) -> void:
	message = t
	_msg_time = 1.4


func _advance() -> void:
	phase += 1
	progress = 0.0
	needle = 0.0
	if phase == Phase.DONE:
		pass


func _process(delta: float) -> void:
	_clock += delta
	_msg_time = maxf(0.0, _msg_time - delta)
	if phase == Phase.DONE:
		return
	match phase:
		Phase.A:
			if Input.is_action_pressed("interact"):
				progress += delta
			else:
				progress = maxf(0.0, progress - delta * 2.0)
			hostages = 6 - int(clampf(progress / 2.0, 0.0, 1.0) * 6.0)
			if progress >= 2.0:
				_say("大厅控制住了")
				_advance()
		Phase.B1:
			needle = fmod(needle + delta * 0.5, 1.0)
			if Input.is_action_just_pressed("interact"):
				if absf(needle - windows[window_index]) <= 0.0625:
					window_index += 1
					if window_index >= windows.size():
						window_index = 0
						_say("钻透了")
						_advance()
				else:
					window_index = 0
					_penalty("钻头卡住")
		Phase.B2:
			for i in DIRS.size():
				if Input.is_action_just_pressed(DIRS[i]):
					if i == sequence[seq_index]:
						seq_index += 1
						if seq_index >= sequence.size():
							_say("锁芯对上了")
							_advance()
					else:
						_new_sequence()
						_penalty("锁芯错位")
					break
		Phase.B3:
			var push := 0.55 if Input.is_action_pressed("interact") else -0.45
			door = clampf(door + (push + sin(_clock * 3.1) * 0.25) * delta, 0.0, 1.0)
			if door > 0.4 and door < 0.6:
				door_hold += delta
				if door_hold >= 3.0:
					_say("门稳住了")
					_advance()
			else:
				door_hold = 0.0
				if door <= 0.0 or door >= 1.0:
					door = 0.5
					_penalty("门滑开了")
		Phase.C:
			bag_timer = maxf(0.0, bag_timer - delta)
			if bag_timer <= 0.0 and bundles < MAX_BUNDLES and Input.is_action_just_pressed("interact"):
				bag_timer = 1.5
				bundles += 1
			if Input.is_action_just_pressed("handbrake"):
				leave()
	queue_redraw()


func leave() -> void:
	## Space in phase c: perfect when all 10 bundles are bagged and the timer is running.
	var perfect := bundles >= MAX_BUNDLES and time_left() > 0.0
	_finish("perfect" if perfect else "emergency")


func timeout() -> void:
	## Police timer hit zero: "SWAT 突入！" -> emergency ending.
	if phase != Phase.DONE:
		_say("SWAT 突入！")
		_finish("emergency")


func auto_finish(outcome: String, bag: int = MAX_BUNDLES) -> void:
	## Tests / debug.
	bundles = bag
	_finish(outcome)


func _finish(outcome: String) -> void:
	if phase == Phase.DONE:
		return
	phase = Phase.DONE
	finished.emit({"outcome": outcome, "bundles": bundles, "failures": failures})


func _draw() -> void:
	var vp := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vp), Color(GBAPalette.INK, 0.94))
	# vault frame
	draw_rect(Rect2(40, 44, vp.x - 80, vp.y - 88), GBAPalette.NIGHT)
	draw_rect(Rect2(40, 44, vp.x - 80, vp.y - 88), GBAPalette.STEEL, false, 1.0)
	_t(Vector2(48, 62), "Sinfrontera 国民银行 · " + PHASE_NAMES[mini(phase, 5)], GBAPalette.YELLOW)
	# police timer (216, 24)
	var tl := time_left()
	var col := GBAPalette.TEAL
	if tl < 15.0:
		col = GBAPalette.MAGENTA if int(_clock * 4.0) % 2 == 0 else GBAPalette.PINK_L
	draw_rect(Rect2(216, 12, 48, 16), Color(GBAPalette.INK, 0.9))
	_t(Vector2(220, 25), "%02d:%02d" % [int(tl / 60.0), int(tl) % 60], col)
	_t(Vector2(vp.x - 148, 62), "基站 %d · 失误 %d" % [towers, failures], GBAPalette.SILVER)
	var cx := vp.x * 0.5
	match phase:
		Phase.A:
			_t(Vector2(60, 100), "按住 E 喝止人质", GBAPalette.WHITE)
			_t(Vector2(60, 118), "人质 %d" % hostages, GBAPalette.SALMON)
			_bar(Rect2(60, 128, 200, 8), progress / 2.0, GBAPalette.YELLOW)
		Phase.B1:
			_t(Vector2(60, 100), "指针进窗口时按 E（%d/3）" % window_index, GBAPalette.WHITE)
			var r := Rect2(60, 120, vp.x - 120, 12)
			draw_rect(r, GBAPalette.SLATE)
			for i in windows.size():
				var wc := GBAPalette.LIME if i < window_index else (GBAPalette.TEAL if i == window_index else GBAPalette.ASPHALT_L)
				draw_rect(Rect2(r.position.x + (windows[i] - 0.0625) * r.size.x, r.position.y, 0.125 * r.size.x, r.size.y), wc)
			draw_rect(Rect2(r.position.x + needle * r.size.x - 1, r.position.y - 3, 2, r.size.y + 6), GBAPalette.YELLOW)
		Phase.B2:
			_t(Vector2(60, 100), "Nicole：照这个顺序拨", GBAPalette.WHITE)
			for i in sequence.size():
				var c := GBAPalette.LIME if i < seq_index else GBAPalette.WHITE
				draw_rect(Rect2(cx - 70 + i * 36, 116, 28, 28), GBAPalette.SLATE)
				_t(Vector2(cx - 62 + i * 36, 135), DIR_GLYPH[sequence[i]], c)
		Phase.B3:
			_t(Vector2(60, 100), "按住 E 让指针停在中区 3 秒", GBAPalette.WHITE)
			var r2 := Rect2(60, 120, vp.x - 120, 12)
			draw_rect(r2, GBAPalette.SLATE)
			draw_rect(Rect2(r2.position.x + 0.4 * r2.size.x, r2.position.y, 0.2 * r2.size.x, r2.size.y), GBAPalette.TEAL_D)
			draw_rect(Rect2(r2.position.x + door * r2.size.x - 1, r2.position.y - 3, 2, r2.size.y + 6), GBAPalette.YELLOW)
			_bar(Rect2(60, 140, 200, 6), door_hold / 3.0, GBAPalette.LIME)
		Phase.C:
			_t(Vector2(60, 100), "E 装钱 · 空格 撤离", GBAPalette.WHITE)
			_t(Vector2(60, 118), "现金 %d/%d" % [bundles, MAX_BUNDLES], GBAPalette.LIME)
			for i in MAX_BUNDLES:
				draw_rect(Rect2(60 + i * 18, 128, 14, 8), GBAPalette.LIME if i < bundles else GBAPalette.SLATE)
			if bag_timer > 0.0:
				_bar(Rect2(60, 142, 120, 4), 1.0 - bag_timer / 1.5, GBAPalette.YELLOW)
	if message != "":
		_t(Vector2(60, vp.y - 60), message, GBAPalette.ORANGE)


func _t(pos: Vector2, text: String, col: Color) -> void:
	draw_string(_font, pos + Vector2(1, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, GBAPalette.INK)
	draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, col)


func _bar(r: Rect2, ratio: float, col: Color) -> void:
	draw_rect(r.grow(1), GBAPalette.INK)
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(ratio, 0.0, 1.0), r.size.y)), col)

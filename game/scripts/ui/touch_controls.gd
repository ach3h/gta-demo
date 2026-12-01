class_name TouchControls
extends Control
## Mobile touch controls (gta6/05 W1b, pulled into this round; layout from assets/manifest.json
## `touch_ui`, 480x270 logical px, anchored to the bottom corners so landscape and portrait
## viewports both work):
##  * left: floating virtual stick (art touch_joystick_base / knob, max travel 14 px; the
##    whole lower-left area is the touch zone). On foot = 360° movement, pushed to the rim =
##    run. Driving = steering assist: the stick direction is the target heading, the car
##    steers towards it with throttle (or reverses when the target is behind).
##  * right: fire / vehicle (enter-exit = interact) / handbrake / weapon (next) / interact
##    (switch character), plus a small pause button next to the mission timer.
##  * shop rows (热铅枪械 menu) can be tapped to buy.
## Buttons inject Input.action_press / action_release, the input map is untouched except the
## left mouse button being removed from `fire` while touch is active (emulated mouse taps
## would otherwise shoot). Shown when GameSettings.touch_active(); mouse drives it too so a
## desktop browser / tests can try it ("触屏操作: 开").

const ART := "res://assets/ui/"
const MAX_TRAVEL := 14.0
const BTN_RADIUS := 16.0
## id: [action, centre (480x270 layout), art name]
const BUTTONS := {
	"fire": ["fire", Vector2(448, 228), "fire"],
	"vehicle": ["interact", Vector2(448, 196), "vehicle"],
	"handbrake": ["handbrake", Vector2(418, 248), "handbrake"],
	"weapon": ["weapon_next", Vector2(418, 216), "weapon"],
	"interact": ["switch_character", Vector2(388, 248), "interact"],
}
const JOY_CENTER := Vector2(52, 214)
const MOVE_ACTIONS: Array[String] = ["move_up", "move_down", "move_left", "move_right"]

var game: GameWorld
var active: bool = false
## Current stick vector (length 0..1, screen space) and pressed buttons (tests read these).
var stick: Vector2 = Vector2.ZERO
var pressed: Dictionary = {}
var joy_origin: Vector2 = Vector2.ZERO
var _joy_index: int = -999
var _btn_index: Dictionary = {}
var _tex: Dictionary = {}
var _removed_fire_events: Array[InputEvent] = []
var _last_touch_ms: int = -100000
var _held: Dictionary = {}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = false
	for id: String in BUTTONS:
		var art := String(BUTTONS[id][2])
		_tex[id + "_normal"] = _load(ART + "touch/btn_%s_normal.png" % art)
		_tex[id + "_pressed"] = _load(ART + "touch/btn_%s_pressed.png" % art)
	_tex["base"] = _load(ART + "touch_joystick_base.png")
	_tex["knob"] = _load(ART + "touch_joystick_knob.png")


static func _load(path: String) -> Texture2D:
	return load(path) if ResourceLoader.exists(path) else null


func _exit_tree() -> void:
	_set_active(false)


# ---------------------------------------------------------------- layout
func _vp() -> Vector2:
	return get_viewport_rect().size


func layout_pos(p: Vector2, right_side: bool) -> Vector2:
	## Manifest coordinates (480x270) anchored to the bottom-right / bottom-left corner.
	var vp := _vp()
	return Vector2(vp.x - (480.0 - p.x) if right_side else p.x, vp.y - (270.0 - p.y))


func button_center(id: String) -> Vector2:
	return layout_pos(BUTTONS[id][1], true)


func pause_button_rect() -> Rect2:
	return Rect2(floorf(_vp().x * 0.5) + 30, 12, 16, 16)


func joy_default() -> Vector2:
	return layout_pos(JOY_CENTER, false)


func joy_zone() -> Rect2:
	## Lower-left 45 % of the width, below the top HUD rows (radar moves up in touch mode).
	var vp := _vp()
	return Rect2(0, maxf(130.0, vp.y * 0.45), vp.x * 0.45, vp.y)


func get_button_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for id: String in BUTTONS:
		out.append(Rect2(button_center(id) - Vector2(12, 12), Vector2(24, 24)))
	out.append(Rect2(joy_default() - Vector2(24, 24), Vector2(48, 48)))
	out.append(pause_button_rect())
	return out


# ---------------------------------------------------------------- activation
func _set_active(on: bool) -> void:
	if on == active:
		return
	active = on
	if on:
		for ev in InputMap.action_get_events("fire"):
			if ev is InputEventMouseButton:
				_removed_fire_events.append(ev)
				InputMap.action_erase_event("fire", ev)
	else:
		for ev in _removed_fire_events:
			InputMap.action_add_event("fire", ev)
		_removed_fire_events.clear()
		release_all()
	visible = on


func release_all() -> void:
	for a in MOVE_ACTIONS:
		Input.action_release(a)
	for id: String in pressed.keys():
		Input.action_release(String(BUTTONS[id][0]))
	pressed.clear()
	_btn_index.clear()
	_held.clear()
	_joy_index = -999
	stick = Vector2.ZERO
	if game and game.player:
		game.player.touch_run = false


func _process(_delta: float) -> void:
	_set_active(GameSettings.touch_active())
	if not active:
		return
	_apply_stick()
	queue_redraw()


# ---------------------------------------------------------------- input
func _input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		_last_touch_ms = Time.get_ticks_msec()
		if touch(t.index, t.position, t.pressed):
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		_last_touch_ms = Time.get_ticks_msec()
		if drag(d.index, d.position):
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and Time.get_ticks_msec() - _last_touch_ms > 800:
		var m := event as InputEventMouseButton
		if m.button_index == MOUSE_BUTTON_LEFT and touch(-1, m.position, m.pressed):
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and Time.get_ticks_msec() - _last_touch_ms > 800:
		var mm := event as InputEventMouseMotion
		if mm.button_mask & MOUSE_BUTTON_MASK_LEFT and drag(-1, mm.position):
			get_viewport().set_input_as_handled()


func _tap_hud(pos: Vector2) -> bool:
	## gta6/05 J5: tap the weapon box to reload; D5: tap the job chip to start a side job.
	if game == null or game.get("hud") == null:
		return false
	var hud := game.get("hud") as GameHUD
	if hud.weapon_rect.size != Vector2.ZERO and hud.weapon_rect.grow(3).has_point(pos):
		var p := game.get("player") as PlayerController
		if p:
			p.request_reload()
		return true
	if hud.job_rect.size != Vector2.ZERO and hud.job_rect.grow(3).has_point(pos):
		var sj := SideJobs.find(get_tree())
		if sj:
			sj.request_start()
		return true
	return false


func touch(index: int, pos: Vector2, is_pressed: bool) -> bool:
	## One finger down / up (public for tests). Returns true when the touch was used.
	if is_pressed:
		if pause_button_rect().grow(4).has_point(pos):
			if game:
				game.open_pause()
			return true
		if _tap_shop(pos):
			return true
		if _tap_hud(pos):
			return true
		for id: String in BUTTONS:
			if button_center(id).distance_to(pos) <= BTN_RADIUS:
				_press_button(id, index)
				return true
		if _joy_index == -999 and joy_zone().has_point(pos):
			_joy_index = index
			joy_origin = pos if joy_default().distance_to(pos) > 24.0 else joy_default()
			_update_stick(pos)
			return true
		return false
	if index == _joy_index:
		_joy_index = -999
		stick = Vector2.ZERO
		_apply_stick()
		return true
	if _btn_index.has(index):
		var id := String(_btn_index[index])
		_btn_index.erase(index)
		pressed.erase(id)
		Input.action_release(String(BUTTONS[id][0]))
		return true
	return false


func drag(index: int, pos: Vector2) -> bool:
	if index == _joy_index:
		_update_stick(pos)
		return true
	return _btn_index.has(index)


func _press_button(id: String, index: int) -> void:
	pressed[id] = true
	_btn_index[index] = id
	Input.action_press(String(BUTTONS[id][0]))


func _tap_shop(pos: Vector2) -> bool:
	if game == null or game.hud == null or game.player == null:
		return false
	var shop := game.player.nearby_shop
	var r := game.hud.shop_rect
	if shop == null or not shop.menu_open or r.size.x <= 0.0 or not r.has_point(pos):
		return false
	var row := int((pos.y - r.position.y - 3.0) / 13.0)
	if row >= 1 and row <= 5:
		shop.buy_slot(row - 1, game.player)
	elif row == 6:
		shop.close_menu()
	return true


func _update_stick(pos: Vector2) -> void:
	var v := (pos - joy_origin) / MAX_TRAVEL
	stick = v.limit_length(1.0)
	_apply_stick()


func set_stick(v: Vector2) -> void:
	## Tests / automation: set the stick directly (length <= 1).
	stick = v.limit_length(1.0)
	_apply_stick()


func _hold(action: String, strength: float) -> void:
	if strength > 0.05:
		Input.action_press(action, clampf(strength, 0.0, 1.0))
		_held[action] = true
	elif _held.has(action):
		Input.action_release(action)
		_held.erase(action)


func _apply_stick() -> void:
	var p := game.player if game else null
	var m := stick.length()
	if p and p.is_driving() and is_instance_valid(p.current_vehicle):
		p.touch_run = false
		var c := drive_inputs(stick, p.current_vehicle.global_rotation, p.current_vehicle.get_forward_speed())
		_hold("move_up", c.x)
		_hold("move_down", -c.x)
		_hold("move_right", c.y)
		_hold("move_left", -c.y)
		return
	if p:
		p.touch_run = m >= 0.95
	_hold("move_right", stick.x)
	_hold("move_left", -stick.x)
	_hold("move_down", stick.y)
	_hold("move_up", -stick.y)


static func drive_inputs(v: Vector2, heading: float, forward_speed: float) -> Vector2:
	## Steering assist: returns (throttle -1..1, steer -1..1) that turn the car towards the
	## stick direction. Target behind the car (> 125°) while slow -> reverse towards it.
	var m := v.length()
	if m < 0.2:
		return Vector2.ZERO
	var target := v.angle()
	var diff := angle_difference(heading, target)
	if absf(diff) > deg_to_rad(125.0) and forward_speed < 60.0:
		var back := angle_difference(heading + PI, target)
		return Vector2(-m, clampf(-back / 0.6, -1.0, 1.0))
	var steer := clampf(diff / 0.6, -1.0, 1.0)
	var throttle := m * (1.0 if absf(diff) < deg_to_rad(100.0) else 0.4)
	return Vector2(throttle, steer)


# ---------------------------------------------------------------- drawing
func _draw() -> void:
	if not active:
		return
	var p := game.player if game else null
	var driving := p != null and p.is_driving()
	# stick
	var base_c := joy_origin if _joy_index != -999 else joy_default()
	var base: Texture2D = _tex.get("base")
	var knob: Texture2D = _tex.get("knob")
	var knob_c := base_c + stick * MAX_TRAVEL
	if base:
		draw_texture(base, base_c - base.get_size() * 0.5, Color(1, 1, 1, 0.9))
	else:
		draw_arc(base_c, 22, 0, TAU, 24, Color(GBAPalette.WHITE, 0.5), 2.0)
	if knob:
		draw_texture(knob, (knob_c - knob.get_size() * 0.5).floor())
	else:
		draw_circle(knob_c, 10, Color(GBAPalette.WHITE, 0.6))
	# buttons (handbrake dimmed on foot; vehicle button lit when a car is in reach / driving)
	for id: String in BUTTONS:
		var c := button_center(id)
		var on := pressed.has(id)
		var t: Texture2D = _tex.get(id + ("_pressed" if on else "_normal"))
		var a := 1.0
		if id == "handbrake" and not driving:
			a = 0.4
		if id == "vehicle" and p and not on and (p.nearby_vehicle != null or driving) and int(Time.get_ticks_msec() / 300.0) % 2 == 0:
			t = _tex.get(id + "_pressed")
		if t:
			draw_texture(t, c - t.get_size() * 0.5, Color(1, 1, 1, a))
		else:
			draw_circle(c, 12, Color(GBAPalette.UI_BG, 0.6 * a))
	# pause button
	var pr := pause_button_rect()
	draw_rect(pr, Color(GBAPalette.INK, 0.7))
	draw_rect(pr, Color(GBAPalette.WHITE, 0.8), false, 1.0)
	draw_rect(Rect2(pr.position + Vector2(5, 4), Vector2(2, 8)), GBAPalette.WHITE)
	draw_rect(Rect2(pr.position + Vector2(9, 4), Vector2(2, 8)), GBAPalette.WHITE)

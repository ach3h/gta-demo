class_name HostileNPC
extends CharacterBody2D
## Armed on-foot NPC (gta6/02 §3 factions, gta6/03 M4 / M8 / M10 numbers):
##   * IDLE: stands guard; detects the player (on foot or in a car) inside a vision cone
##     (`vision_deg`, `vision_range`) with line of sight, or when shot at / hit.
##   * ALERT: closes to `engage_range` and fires `weapon` (Combat.WEAPONS) at the player.
##   * DOWN: killed (bullets) or run over; stays flat for 8 s then disappears.
## Lives on the PEDESTRIAN layer so cars knock it down like a pedestrian. Gang factions
## never add wanted heat (`no_wanted`), police factions do ("kill_police").

signal alerted(npc: HostileNPC)
signal died(npc: HostileNPC)

enum State { IDLE, ALERT, DOWN }

const GROUP := "hostiles"

@export var faction: String = "gang_salton"
@export var weapon: String = "pistol"
@export var max_hp: float = 60.0
@export var vision_deg: float = 90.0
@export var vision_range: float = 160.0
@export var engage_range: float = 110.0
@export var move_speed: float = 60.0
@export var tag: String = ""
## Starts alerted (M8 surround officers, SWAT).
@export var start_alert: bool = false

var hp: float = 60.0
var state: int = State.IDLE
var killed: bool = false
var no_wanted: bool = true
var visual: ActorVisual
var player: PlayerController
var _shot_timer: float = 0.0
var _burst_left: int = 0
var _look_timer: float = 0.0
var _down_timer: float = 0.0
## gta6/05 D7: a fist knock-down that did not kill floors the NPC for a moment (not fatal).
var stun_timer: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group(GROUP)
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = PhysicsLayers.PEDESTRIAN
	collision_mask = PhysicsLayers.STATIC_ALL
	z_index = 3
	hp = max_hp
	no_wanted = not is_police()
	_rng.seed = get_instance_id()
	_shot_timer = _rng.randf_range(0.2, 0.8)
	var cs := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = 3.5
	cs.shape = c
	add_child(cs)
	visual = ActorVisual.new()
	visual.name = "Visual"
	add_child(visual)
	visual.setup(faction)
	if start_alert:
		alert()


func is_police() -> bool:
	return faction == "vcpd" or faction == "vcpd_corrupt" or faction == "swat"


func is_down() -> bool:
	return state == State.DOWN


func _player() -> PlayerController:
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as PlayerController
	return player


func alert() -> void:
	if state != State.IDLE:
		return
	state = State.ALERT
	alerted.emit(self)


func can_see_player() -> bool:
	var p := _player()
	if p == null:
		return false
	var target := p.get_focus_body().global_position
	var to := target - global_position
	if to.length() > vision_range:
		return false
	if state == State.IDLE and absf(wrapf(to.angle() - rotation, -PI, PI)) > deg_to_rad(vision_deg * 0.5):
		return false
	return Combat.has_line_of_sight(get_world_2d(), global_position, target)


func stun(seconds: float, push: Vector2 = Vector2.ZERO) -> void:
	if killed:
		return
	stun_timer = maxf(stun_timer, seconds)
	velocity = push * 0.5
	visual.set_down(true)


func is_stunned() -> bool:
	return stun_timer > 0.0


func _physics_process(delta: float) -> void:
	if stun_timer > 0.0 and not killed:
		stun_timer -= delta
		velocity = velocity.move_toward(Vector2.ZERO, 300.0 * delta)
		move_and_slide()
		if stun_timer <= 0.0:
			visual.set_down(false)
			alert()
		return
	match state:
		State.IDLE:
			_look_timer -= delta
			if _look_timer <= 0.0:
				_look_timer = 0.15
				if can_see_player():
					alert()
			visual.animate(delta, false)
		State.ALERT:
			_engage(delta)
		State.DOWN:
			_down_timer -= delta
			velocity = velocity.move_toward(Vector2.ZERO, 400.0 * delta)
			move_and_slide()
			if _down_timer <= 0.0:
				queue_free()


func _engage(delta: float) -> void:
	var p := _player()
	if p == null:
		return
	if is_police():
		# officers stand down once the player has lost the stars (spray / escape)
		var wm := WantedManager.find(get_tree())
		if wm and wm.level == 0:
			state = State.IDLE
			velocity = Vector2.ZERO
			return
	var target := p.get_focus_body().global_position
	var to := target - global_position
	rotation = to.angle()
	var sees := false
	_look_timer -= delta
	if to.length() < Combat.weapon(weapon)["range"]:
		sees = Combat.has_line_of_sight(get_world_2d(), global_position, target)
	if to.length() > engage_range or not sees:
		velocity = to.normalized() * move_speed
	else:
		velocity = Vector2.ZERO
	move_and_slide()
	visual.animate(delta, velocity.length() > 1.0)
	_shot_timer -= delta
	if _shot_timer <= 0.0 and sees:
		Combat.fire(self, p, weapon, _rng)
		var w := Combat.weapon(weapon)
		_burst_left -= 1
		if _burst_left > 0:
			_shot_timer = 0.08
		else:
			_burst_left = int(w["burst"])
			_shot_timer = float(w["interval"])


func apply_damage(amount: float) -> bool:
	## Returns true when this hit killed the NPC. Any hit alerts it.
	if killed:
		return false
	hp -= amount
	if hp <= 0.0:
		_die(Vector2.ZERO, true)
		return true
	alert()
	return false


func knock_down(impact_velocity: Vector2, by_player: bool) -> void:
	## Run over: always fatal for the demo (keeps gang fights short). Only the player's
	## car counts as "kill_police" (a cruiser backing over its own officer does not).
	if killed:
		return
	_die(impact_velocity * 0.7, by_player)


func _die(push: Vector2, by_player: bool = true) -> void:
	killed = true
	state = State.DOWN
	_down_timer = 8.0
	velocity = push
	collision_layer = 0
	visual.set_down(true)
	if is_police() and by_player:
		var wm := WantedManager.find(get_tree())
		if wm:
			wm.report_crime("kill_police")
	died.emit(self)

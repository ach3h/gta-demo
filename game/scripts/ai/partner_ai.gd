class_name PartnerAI
extends CharacterBody2D
## AI partner / crew member (gta6/02 §4.2): Lucia or Jason (whoever is not controlled),
## Raul, Felipe ...
##   * FOLLOW: walks after the player on foot (keeps ~24 px), boards the player's car
##     when the player gets in (runs to the door, teleports in after 2.5 s) and leaves
##     with the player.
##   * GUNNER: FOLLOW + shoots hostiles and chasing police within 176 px (Lucia / Jason
##     smg 3 rounds / 0.6 s / 40 %, Raul pistol 0.8 s / 55 %); shooting police reports
##     "partner_shoot_police" (+40 heat, 1★ floor).
##   * IDLE: stays put (pick-up points such as NPC_LUCIA_M8).
## Never dies: after `down_damage` damage it is DOWN for 8 s, then gets up at full HP.

signal boarded(vehicle: VehicleController)
signal left_vehicle(vehicle: VehicleController)
signal went_down

enum Mode { IDLE, FOLLOW, GUNNER }

const GROUP := "partners"
const BOARD_TIMEOUT := 2.5

@export var character_id: String = "lucia"
@export var mode: Mode = Mode.FOLLOW
@export var weapon: String = "smg"
@export var follow_distance: float = 24.0
@export var run_speed: float = 80.0
@export var down_damage: float = 60.0
@export var down_time: float = 8.0
@export var tag: String = ""

var player: PlayerController
var vehicle: VehicleController
var visual: ActorVisual
var damage_taken: float = 0.0
var down_timer: float = 0.0
var _board_target: VehicleController
var _board_timer: float = 0.0
var _shot_timer: float = 0.0
var _burst_left: int = 0
var _target_timer: float = 0.0
var _target: Node2D
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group(GROUP)
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = 0
	collision_mask = PhysicsLayers.STATIC_ALL
	z_index = 4
	_rng.seed = get_instance_id()
	var cs := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = 3.5
	cs.shape = c
	add_child(cs)
	visual = ActorVisual.new()
	visual.name = "Visual"
	add_child(visual)
	visual.setup(character_id)


func set_character(id: String) -> void:
	character_id = id
	visual.setup(id)


func get_display_name() -> String:
	match character_id:
		"jason": return "Cole"
		"lucia", "lucia_prison": return "Nina"
		"raul": return "Rocco"
		"felipe": return "Tito"
		"cal": return "Dusty"
		"karim": return "Kip"
		"nicole": return "Hana"
		"boobie": return "Bishop"
		"brian": return "Buck"
		"randy": return "Rurik"
		"drequan": return "Ty"
		"valentina": return "Celeste"
		"andrea": return "Gigi"
		"mendez": return "Kroll"
	return "同伙"


func is_down() -> bool:
	return down_timer > 0.0


func is_in_vehicle() -> bool:
	return vehicle != null and is_instance_valid(vehicle)


func _player() -> PlayerController:
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as PlayerController
	return player


# ---------------------------------------------------------------- vehicle
func board(v: VehicleController) -> void:
	if v == null or is_in_vehicle():
		return
	vehicle = v
	_board_target = null
	if not v.passengers.has(self):
		v.passengers.append(self)
	visible = false
	collision_mask = 0
	global_position = v.global_position
	boarded.emit(v)


func leave_vehicle() -> void:
	if not is_in_vehicle():
		vehicle = null
		return
	var v := vehicle
	v.passengers.erase(self)
	vehicle = null
	global_position = v.get_door_point(false)
	visible = true
	collision_mask = PhysicsLayers.STATIC_ALL
	left_vehicle.emit(v)


func request_board(v: VehicleController) -> void:
	## Run to the passenger door, get in when close (or after BOARD_TIMEOUT).
	if mode == Mode.IDLE or is_in_vehicle():
		return
	_board_target = v
	_board_timer = BOARD_TIMEOUT


# ---------------------------------------------------------------- tick
func _physics_process(delta: float) -> void:
	if down_timer > 0.0:
		down_timer -= delta
		if down_timer <= 0.0:
			damage_taken = 0.0
			visual.set_down(false)
		return
	var p := _player()
	if is_in_vehicle():
		global_position = vehicle.global_position
		if vehicle.is_destroyed():
			leave_vehicle()
		elif p and p.current_vehicle != vehicle and mode != Mode.IDLE:
			leave_vehicle()
	elif _board_target != null:
		_run_to_board(delta)
	elif mode != Mode.IDLE and p:
		if p.is_driving():
			request_board(p.current_vehicle)
		else:
			_follow(delta, p)
	if mode == Mode.GUNNER:
		_gunner(delta)


func _run_to_board(delta: float) -> void:
	if not is_instance_valid(_board_target) or _board_target.is_destroyed():
		_board_target = null
		return
	_board_timer -= delta
	var door := _board_target.get_door_point(false)
	var to := door - global_position
	if to.length() < 10.0 or _board_timer <= 0.0:
		board(_board_target)
		return
	velocity = to.normalized() * run_speed
	rotation = to.angle()
	move_and_slide()
	visual.animate(delta, true)


func _follow(delta: float, p: PlayerController) -> void:
	var to := p.global_position - global_position
	if to.length() > 320.0:
		global_position = p.global_position - Vector2.RIGHT.rotated(p.rotation) * follow_distance
		return
	if to.length() > follow_distance:
		velocity = to.normalized() * (run_speed if to.length() > 64.0 else p.walk_speed)
		rotation = to.angle()
	else:
		velocity = Vector2.ZERO
	move_and_slide()
	visual.animate(delta, velocity.length() > 1.0)


func _gunner(delta: float) -> void:
	_target_timer -= delta
	if _target_timer <= 0.0:
		_target_timer = 0.3
		_target = find_target()
	if _target == null or not is_instance_valid(_target):
		return
	_shot_timer -= delta
	if _shot_timer > 0.0:
		return
	var w := Combat.weapon(weapon)
	var hit := Combat.fire(self, _target, weapon, _rng)
	if (_target is VehicleController and (_target as VehicleController).is_police) or (_target is HostileNPC and (_target as HostileNPC).is_police()):
		var wm := WantedManager.find(get_tree())
		if wm and hit:
			wm.report_crime("partner_shoot_police")
	_burst_left -= 1
	if _burst_left > 0:
		_shot_timer = 0.08
	else:
		_burst_left = int(w["burst"])
		_shot_timer = float(w["interval"])


func find_target() -> Node2D:
	## Closest hostile on foot or chasing AI car (police with siren / gang) in range + LOS.
	## Police are only fair game while the player is wanted (no re-raising cleared stars).
	var w := Combat.weapon(weapon)
	var best: Node2D = null
	var best_d := float(w["range"])
	var wm := WantedManager.find(get_tree())
	var police_ok := wm != null and wm.level > 0
	for node in get_tree().get_nodes_in_group(HostileNPC.GROUP):
		var h := node as HostileNPC
		if h and not h.is_down() and h.state == HostileNPC.State.ALERT and (police_ok or not h.is_police()):
			var d := global_position.distance_to(h.global_position)
			if d < best_d and Combat.has_line_of_sight(get_world_2d(), global_position, h.global_position):
				best_d = d
				best = h
	for node in get_tree().get_nodes_in_group(VehicleController.GROUP):
		var v := node as VehicleController
		if v == null or v.is_destroyed() or v.driver_mode != VehicleController.DriverMode.AI or v == vehicle:
			continue
		if not ((v.siren_on and v.is_police and police_ok) or v.faction.begins_with("gang") or v.faction == "cartel"):
			continue
		var d := global_position.distance_to(v.global_position)
		if d < best_d and Combat.has_line_of_sight(get_world_2d(), global_position, v.global_position):
			best_d = d
			best = v
	return best


func apply_damage(amount: float) -> bool:
	if is_down():
		return false
	damage_taken += amount
	if damage_taken >= down_damage:
		down_timer = down_time
		velocity = Vector2.ZERO
		visual.set_down(true)
		went_down.emit()
	return false

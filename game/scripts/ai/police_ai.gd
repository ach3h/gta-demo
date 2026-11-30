class_name PoliceAI
extends Node
## Chase brain for an AI VehicleController (add as a child of the car). Used for every
## faction that hunts the player by car (gta6/02 §3):
## * police (vcpd / vcpd_corrupt / swat): chase while wanted >= 1, siren on, report line
##   of sight to the WantedManager (keeps stars from decaying), ram the player.
## * gangs (gang_salton, cartel): `force_chase` = true, no siren, never touch the wanted
##   level; an optional passenger shooter (`shooter_weapon`, M4: pistol 55 % / 0.8 s).
## * steering: intercept point when the target is visible, otherwise A* over the
##   RoadWaypoint graph (CityMap.find_road_path); 3 feeler rays for obstacle avoidance,
##   reverse when stuck.

## Line-of-sight range; buildings (WORLD layer) block sight, low obstacles do not.
@export var sight_range: float = 320.0
@export var intercept_time: float = 0.6
@export var feeler_length: float = 46.0
@export var stuck_time: float = 1.1
@export var reverse_time: float = 0.8
## "vcpd", "vcpd_corrupt", "swat", "gang_salton", "cartel".
@export var faction: String = "vcpd"
## Chase regardless of the wanted level (gang chase cars, mission pursuers).
@export var force_chase: bool = false
## "" = nobody shoots from this car, otherwise a Combat.WEAPONS id.
@export var shooter_weapon: String = ""
## Optional top speed cap (px/s) - M4 gang chase cars 190 px/s.
@export var max_speed: float = 0.0

var vehicle: VehicleController
var player: PlayerController
var chasing: bool = false
var sees_player: bool = false
var path: PackedVector2Array = PackedVector2Array()

var _stuck: float = 0.0
var _reverse: float = 0.0
var _reverse_steer: float = 1.0
var _sight_timer: float = 0.0
var _path_timer: float = 0.0
var _shot_timer: float = 0.0
var _burst_left: int = 0
var _city: CityMap
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	vehicle = get_parent() as VehicleController
	_rng.seed = get_instance_id()
	if vehicle:
		vehicle.set_driver_mode(VehicleController.DriverMode.AI)
		if vehicle.faction == "":
			vehicle.faction = faction


func is_police_faction() -> bool:
	return faction == "vcpd" or faction == "vcpd_corrupt" or faction == "swat"


func get_target() -> Node2D:
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as PlayerController
	if player == null:
		return null
	return player.get_focus_body()


func _physics_process(delta: float) -> void:
	if vehicle == null or vehicle.driver_mode != VehicleController.DriverMode.AI:
		return
	if vehicle.is_destroyed():
		vehicle.set_ai_input(0.0, 0.0, true)
		return
	var wm := WantedManager.find(get_tree())
	var target := get_target()
	if force_chase:
		chasing = target != null
	else:
		chasing = wm != null and wm.level > 0 and target != null
	if vehicle.is_police:
		vehicle.siren_on = chasing
	# 3+ stars: cruisers get the design 252 px/s top speed (240 * 1.05).
	vehicle.top_speed_mult = 1.05 if chasing and is_police_faction() and wm != null and wm.level >= 3 else 1.0
	if max_speed > 0.0:
		vehicle.top_speed_mult = minf(vehicle.top_speed_mult, max_speed / maxf(1.0, vehicle.top_speed))
	if not chasing:
		vehicle.set_ai_input(0.0, 0.0, vehicle.get_speed() < 30.0)
		return
	_update_sight(delta, target, wm)
	_update_shooter(delta)
	_drive(delta, target)


func _update_sight(delta: float, target: Node2D, wm: WantedManager) -> void:
	_sight_timer -= delta
	var report := is_police_faction() and wm != null
	if _sight_timer > 0.0:
		if sees_player and report:
			wm.notify_seen()
		return
	_sight_timer = 0.2
	sees_player = false
	var d := vehicle.global_position.distance_to(target.global_position)
	if d > sight_range:
		return
	if Combat.has_line_of_sight(vehicle.get_world_2d(), vehicle.global_position, target.global_position):
		sees_player = true
		if report:
			wm.notify_seen()


func _update_shooter(delta: float) -> void:
	if shooter_weapon == "" or player == null:
		return
	_shot_timer -= delta
	if _shot_timer > 0.0:
		return
	var w := Combat.weapon(shooter_weapon)
	if not sees_player:
		_shot_timer = 0.2
		return
	Combat.fire(vehicle, player, shooter_weapon, _rng)
	_burst_left -= 1
	if _burst_left > 0:
		_shot_timer = 0.08
	else:
		_burst_left = int(w["burst"])
		_shot_timer = float(w["interval"])


func _feeler(angle: float, length: float) -> bool:
	var from := vehicle.global_position
	var to := from + vehicle.get_forward().rotated(angle) * length
	var q := PhysicsRayQueryParameters2D.create(from, to, PhysicsLayers.VEHICLE_STATIC)
	return not vehicle.get_world_2d().direct_space_state.intersect_ray(q).is_empty()


func _aim_point(delta: float, target: Node2D) -> Vector2:
	## Visible / close target: intercept. Otherwise follow the road graph towards it.
	var tvel := Vector2.ZERO
	if target is CharacterBody2D:
		tvel = (target as CharacterBody2D).velocity
	var direct := target.global_position + tvel * intercept_time
	var dist := vehicle.global_position.distance_to(target.global_position)
	if sees_player or dist < 160.0:
		path = PackedVector2Array()
		return direct
	if _city == null or not is_instance_valid(_city):
		_city = CityMap.find(get_tree())
	if _city == null or _city.road_graph.is_empty():
		return direct
	_path_timer -= delta
	if _path_timer <= 0.0 or path.is_empty():
		_path_timer = 1.5
		path = _city.find_road_path(vehicle.global_position, target.global_position)
	while path.size() > 0 and vehicle.global_position.distance_to(path[0]) < 40.0:
		path.remove_at(0)
	return path[0] if path.size() > 0 else direct


func _drive(delta: float, target: Node2D) -> void:
	var aim := _aim_point(delta, target)
	var to := aim - vehicle.global_position
	var dist := to.length()
	var diff := wrapf(to.angle() - vehicle.rotation, -PI, PI)
	var steer := clampf(diff * 2.2, -1.0, 1.0)
	var throttle := 1.0
	var handbrake := false
	if dist < 60.0 and absf(diff) > 1.6:
		throttle = -0.6          # tight: back up and swing round
		steer = -steer
	elif absf(diff) > 1.3 and vehicle.get_speed() > 140.0:
		handbrake = true          # power slide into the turn
	if dist < 40.0 and target is PlayerController:
		throttle = 0.25           # on foot: crawl up to the suspect
	# obstacle avoidance
	var speed_len := feeler_length + vehicle.get_speed() * 0.15
	var hit_c := _feeler(0.0, speed_len)
	var hit_l := _feeler(-0.45, speed_len * 0.8)
	var hit_r := _feeler(0.45, speed_len * 0.8)
	if hit_l and not hit_r:
		steer += 0.9
	elif hit_r and not hit_l:
		steer -= 0.9
	elif hit_c:
		steer += 1.0 if diff >= 0.0 else -1.0
		throttle = minf(throttle, 0.5)
	# stuck detection
	if _reverse > 0.0:
		_reverse -= delta
		vehicle.set_ai_input(-1.0, _reverse_steer, false)
		return
	if throttle > 0.3 and vehicle.get_speed() < 12.0:
		_stuck += delta
		if _stuck > stuck_time:
			_stuck = 0.0
			_reverse = reverse_time
			_reverse_steer = -signf(steer) if steer != 0.0 else 1.0
	else:
		_stuck = 0.0
	vehicle.set_ai_input(throttle, clampf(steer, -1.0, 1.0), handbrake)

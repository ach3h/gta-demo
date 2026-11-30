class_name PursuitTarget
extends Node
## Fleeing AI driver (逼停 / force-stop targets, and NPC drivers that leave the scene,
## e.g. Felipe driving off in M10's emergency ending). Add as a child of a
## VehicleController. Drives along the RoadWaypoint graph away from the player.
##   * `stopped` + forced_stop signal when the car is boxed in / rammed to a halt:
##     speed < 10 px/s for `stop_time` s with the player's car within `box_distance`,
##     or HP below `surrender_hp_ratio`. The driver then gives up (car parked).
##   * `despawn_distance` > 0: the car is freed once that far from the player and off
##     screen (Felipe).

signal forced_stop(vehicle: VehicleController)

@export var cruise_throttle: float = 0.85
@export var stop_time: float = 2.0
@export var box_distance: float = 56.0
@export var surrender_hp_ratio: float = 0.35
@export var despawn_distance: float = 0.0

var vehicle: VehicleController
var stopped: bool = false
var path: PackedVector2Array = PackedVector2Array()
var _slow: float = 0.0
var _repath: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	vehicle = get_parent() as VehicleController
	_rng.seed = get_instance_id()
	if vehicle:
		vehicle.set_driver_mode(VehicleController.DriverMode.AI)


func _physics_process(delta: float) -> void:
	if vehicle == null or stopped:
		return
	if vehicle.driver_mode != VehicleController.DriverMode.AI or vehicle.is_destroyed():
		return
	var player := get_tree().get_first_node_in_group("player") as PlayerController
	var focus := player.get_focus_body().global_position if player else vehicle.global_position
	# surrender check
	var boxed := player != null and player.is_driving() and player.current_vehicle.global_position.distance_to(vehicle.global_position) < box_distance
	_slow = _slow + delta if (vehicle.get_speed() < 10.0 and boxed) else 0.0
	if _slow >= stop_time or vehicle.get_health_ratio() < surrender_hp_ratio:
		stopped = true
		vehicle.set_ai_input(0.0, 0.0, true)
		vehicle.set_driver_mode(VehicleController.DriverMode.NONE)
		forced_stop.emit(vehicle)
		return
	if despawn_distance > 0.0 and vehicle.global_position.distance_to(focus) > despawn_distance:
		vehicle.queue_free()
		return
	# route: farthest reachable waypoint from the player, re-planned every 3 s
	var city := CityMap.find(get_tree())
	_repath -= delta
	if city and (_repath <= 0.0 or path.is_empty()):
		_repath = 3.0
		var best := vehicle.global_position + vehicle.get_forward() * 400.0
		var best_d := -1.0
		for iid: String in city.road_graph:
			var wp: Vector2 = city.road_graph[iid]["position"]
			var d := wp.distance_to(focus) - 0.5 * wp.distance_to(vehicle.global_position)
			if d > best_d:
				best_d = d
				best = wp
		path = city.find_road_path(vehicle.global_position, best)
	while path.size() > 0 and vehicle.global_position.distance_to(path[0]) < 40.0:
		path.remove_at(0)
	var aim := path[0] if path.size() > 0 else vehicle.global_position + vehicle.get_forward() * 100.0
	var diff := wrapf((aim - vehicle.global_position).angle() - vehicle.rotation, -PI, PI)
	vehicle.set_ai_input(cruise_throttle if absf(diff) < 1.4 else 0.3, clampf(diff * 2.0, -1.0, 1.0), false)

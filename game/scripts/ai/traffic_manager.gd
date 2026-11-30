class_name TrafficManager
extends Node
## Ambient civilian traffic pool (owned by PopulationManager). Works on any map that has a
## RoadWaypoint graph (Vice City, Harbor West); without a graph it simply stays idle.
## * keeps up to `max_active` TrafficAI cars alive, spawning at most one per `tick_interval`
##   on a random lane point `spawn_min`..`spawn_max` px from the player, outside the camera
##   view, away from active roadblocks and not overlapping cars / player / walls
##   (one shape query per candidate, max `spawn_attempts` candidates per tick);
## * recycles pool cars beyond `despawn_distance`, or stuck / lost ones that are off screen;
## * carjacked cars leave the pool (TrafficAI.released) and are never recycled by it;
## * never touches mission cars, police, gang chasers or parked cars (they are not pooled);
## * clear() / reset on R, respawn and mission start (off-screen cars only, no pop-in).
## Performance (Web, single thread): manager logic 2x/s, brains sense 10x/s staggered with
## vector maths + one short ray, steering is a few vector ops per physics frame.

signal traffic_spawned(car: VehicleController)
signal traffic_released(car: VehicleController, reason: String)

const GROUP := "traffic_manager"
## Weighted civilian models (no police / mission / special vehicles).
const MODELS := ["compact", "compact", "compact", "taxi", "taxi", "muscle", "van"]

@export var enabled: bool = true
@export var max_active: int = 7
@export var spawn_min: float = 320.0
@export var spawn_max: float = 720.0
@export var despawn_distance: float = 850.0
@export var tick_interval: float = 0.5
@export var spawn_attempts: int = 8
@export var roadblock_clearance: float = 150.0

var city: CityMap
var player: PlayerController
var actors: Node2D
var cars: Array[VehicleController] = []
var rng := RandomNumberGenerator.new()
var spawned_total: int = 0
var recycled_total: int = 0
## [from_id, to_id, length] for every directed RoadWaypoint edge.
var segments: Array = []
var _total_len: float = 0.0
var _timer: float = 0.0


func _ready() -> void:
	add_to_group(GROUP)


static func find(tree: SceneTree) -> TrafficManager:
	return tree.get_first_node_in_group(GROUP) as TrafficManager if tree else null


func setup(map: CityMap, p: PlayerController, actor_root: Node2D) -> void:
	city = map
	player = p
	actors = actor_root
	rng.seed = 7311
	rebuild_segments()


func rebuild_segments() -> void:
	segments.clear()
	_total_len = 0.0
	if city == null:
		return
	var g: Dictionary = city.road_graph
	for iid: Variant in g:
		var node: Dictionary = g[iid]
		var nxt: Variant = node.get("next", [])
		if not (nxt is Array):
			continue
		for n: Variant in nxt:
			var to := String(n)
			if not g.has(to) or to == String(iid):
				continue
			var l := Vector2(node["position"]).distance_to(Vector2(g[to]["position"]))
			if l < 24.0:
				continue
			segments.append([String(iid), to, l])
			_total_len += l


func has_road_graph() -> bool:
	return not segments.is_empty()


func get_active_count() -> int:
	_prune()
	return cars.size()


func _physics_process(delta: float) -> void:
	if city == null or player == null or not enabled:
		return
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = tick_interval
	maintain()


func _prune() -> void:
	var alive: Array[VehicleController] = []
	for c in cars:
		if is_instance_valid(c) and not c.is_queued_for_deletion() and c.traffic_controlled:
			alive.append(c)
	cars = alive


func maintain() -> void:
	_prune()
	var focus := player.get_focus_body().global_position
	for c: VehicleController in cars.duplicate():
		var brain := c.get_node_or_null("TrafficAI") as TrafficAI
		var d := c.global_position.distance_to(focus)
		var off := _off_screen(c.global_position)
		var wreck := c.is_destroyed() and off and d > spawn_min
		if d > despawn_distance or wreck or (brain and brain.wants_recycle(off) and d > 200.0):
			recycle(c)
	if enabled and cars.size() < max_active and has_road_graph():
		try_spawn(focus)


func recycle(c: VehicleController) -> void:
	if c == player.current_vehicle or not c.traffic_controlled:
		return
	cars.erase(c)
	recycled_total += 1
	c.queue_free()


func try_spawn(focus: Vector2) -> VehicleController:
	for attempt in spawn_attempts:
		var seg := _random_segment()
		if seg.is_empty():
			return null
		var t := rng.randf_range(0.2, 0.8)
		var p := lane_point(String(seg[0]), String(seg[1]), t)
		var d := p.distance_to(focus)
		if d < spawn_min or d > spawn_max or not _off_screen(p) or not _spawn_free(p):
			continue
		return spawn_on_segment(String(seg[0]), String(seg[1]), t)
	return null


func spawn_on_segment(from_id: String, to_id: String, t: float = 0.5, vehicle_id: String = "") -> VehicleController:
	## Put a civilian car on the lane of from_id -> to_id (also used by tests).
	if city == null or not city.road_graph.has(from_id) or not city.road_graph.has(to_id):
		return null
	if vehicle_id == "":
		vehicle_id = MODELS[rng.randi_range(0, MODELS.size() - 1)]
	var car := VehicleFactory.create(vehicle_id, rng.randi_range(0, GBAPalette.CAR_COLORS.size() - 1))
	car.name = "Traffic_%s_%d" % [vehicle_id, spawned_total]
	var brain := TrafficAI.new()
	brain.name = "TrafficAI"
	brain.start_route(city, from_id, to_id)
	var a := brain.node_pos(from_id)
	var b := brain.node_pos(to_id)
	car.position = brain.lane_point(from_id, to_id, t)
	car.rotation = (b - a).angle()
	car.velocity = (b - a).normalized() * brain.cruise_speed * 0.5
	car.add_child(brain)
	actors.add_child(car)
	brain.released.connect(_on_released)
	cars.append(car)
	spawned_total += 1
	traffic_spawned.emit(car)
	return car


func _on_released(car: VehicleController, reason: String) -> void:
	cars.erase(car)
	traffic_released.emit(car, reason)


func clear(only_off_screen: bool = false) -> void:
	## Drop pooled cars (R / respawn: all; mission start: only those out of view).
	_prune()
	for c: VehicleController in cars.duplicate():
		if only_off_screen and not _off_screen(c.global_position):
			continue
		recycle(c)
	_timer = tick_interval * 2.0


func lane_point(a: String, b: String, t: float) -> Vector2:
	## Right-hand lane point on a -> b (same rule as TrafficAI.lane_point).
	var pa := Vector2(city.road_graph[a]["position"])
	var pb := Vector2(city.road_graph[b]["position"])
	var shift := (pb - pa).normalized().rotated(PI * 0.5) * TrafficAI.DEFAULT_LANE_OFFSET
	return pa.lerp(pb, t) + shift


func _random_segment() -> Array:
	if segments.is_empty() or _total_len <= 0.0:
		return []
	var r := rng.randf() * _total_len
	for s: Array in segments:
		r -= float(s[2])
		if r <= 0.0:
			return s
	return segments[segments.size() - 1]


func _spawn_free(p: Vector2) -> bool:
	# active roadblocks: keep traffic away from the barrier lines
	var rb := RoadblockManager.find(get_tree())
	if rb:
		for id: Variant in rb.active:
			if Vector2(rb.active[id]["position"]).distance_to(p) < roadblock_clearance:
				return false
	for node in get_tree().get_nodes_in_group(VehicleController.GROUP):
		if (node as Node2D).global_position.distance_squared_to(p) < 48.0 * 48.0:
			return false
	if city.get_world_2d() == null:
		return false
	var shape := RectangleShape2D.new()
	shape.size = Vector2(40, 22)
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = shape
	q.transform = Transform2D(0.0, p)
	q.collision_mask = PhysicsLayers.VEHICLE_STATIC | PhysicsLayers.VEHICLE | PhysicsLayers.PLAYER
	return city.get_world_2d().direct_space_state.intersect_shape(q, 1).is_empty()


func _off_screen(p: Vector2) -> bool:
	var vp := city.get_viewport()
	var cam := vp.get_camera_2d() if vp else null
	if cam == null:
		return true
	var half_size := city.get_viewport_rect().size * 0.5 / cam.zoom + Vector2(32, 32)
	var c := cam.get_screen_center_position()
	return absf(p.x - c.x) > half_size.x or absf(p.y - c.y) > half_size.y

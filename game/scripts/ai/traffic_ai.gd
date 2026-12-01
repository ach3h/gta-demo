class_name TrafficAI
extends Node
## Ambient civilian driver (add as a child of a VehicleController, spawned by TrafficManager).
## * Route: follows the RoadWaypoint graph (CityMap.road_graph, directed `next` links) on the
##   right-hand lane (lane line = segment shifted `lane_offset` px to the right), pure-pursuit
##   steering with a look-ahead that spills onto the next segment -> smooth junction turns.
##   At a fork a random `next` is picked (no U-turn unless it is a dead end).
## * Speed: cruise = min(cruise_speed, speed_limit * 0.75), slows down before sharp turns.
## * Sensing (every `sense_interval` s, staggered, pure vector maths + 1 short ray):
##   cars (incl. roadblock / police cruisers), the player (on foot or driving), pedestrians,
##   hostile NPCs inside the lane band ahead -> follow / stop with `stop_gap`; a short ray
##   in the steering direction catches static obstacles (cones, walls, boardwalk barriers).
##   A player blocking the road gets a horn ("嘀!") instead of being run over.
## * gta6/05 V4 traffic lights: before a junction waypoint the car asks TrafficLights.must_stop
##   and waits at the stop line on red (and on yellow when it can still stop).
## * Deadlock breaker (fallback, e.g. no lights): two cars blocking each other -> the lower
##   instance id goes first.
## * Stuck: reverse-and-steer after `stuck_reverse_after` s; `wants_recycle()` tells the
##   manager to drop it when stuck for long and out of view.
## * Carjack: when the player takes the seat (driver mode != AI) the brain releases the car
##   (signal `released`), spawns a fleeing driver and frees itself; the car becomes an
##   ordinary player car the manager no longer owns.
## No graph / sparse graph: the car stays put (lost = true) and is recycled off screen.

signal released(vehicle: VehicleController, reason: String)
signal honked(vehicle: VehicleController)

const GROUP := "traffic_ai"
const HONK_TEXT := "嘀!"
## Roads are 4 cells (64 px): inner lane centre 8 px right of the centre line, the
## outer (curb) lane is left to parked cars.
const DEFAULT_LANE_OFFSET := 8.0
## Lane offset while overtaking a parked / broken-down car (straddles the centre line).
const OVERTAKE_OFFSET := -4.0

@export var lane_offset: float = DEFAULT_LANE_OFFSET
@export var cruise_speed: float = 115.0
@export var turn_speed: float = 55.0
@export var lookahead: float = 28.0
@export var detect_range: float = 60.0
@export var stop_gap: float = 10.0
@export var sense_interval: float = 0.1
@export var stuck_reverse_after: float = 3.0
@export var honk_after: float = 0.8

var vehicle: VehicleController
var city: CityMap
var from_id: String = ""
var to_id: String = ""
var next_id: String = ""
## Nearest obstacle ahead (Node2D) and its kind: "vehicle", "player", "pedestrian", "static".
var blocker: Node2D = null
var blocker_kind: String = ""
var blocker_dist: float = INF
var blocked_time: float = 0.0
var stuck_time: float = 0.0
var honk_count: int = 0
var scared_time: float = 0.0
var target_speed: float = 0.0
var lost: bool = false
var is_released: bool = false
var spawn_driver_on_carjack: bool = true
## True while waiting at a red light (tests / debug).
var waiting_light: bool = false
var lights_stops: int = 0

var _sense_timer: float = 0.0
var _reverse_left: float = 0.0
var _reverse_steer: float = 1.0
var _honk_cooldown: float = 0.0
var _overtake_left: float = 0.0
var _overtaking: Node2D = null
## True while this car has right of way over a car that is waiting for it (crawl only).
var _priority_pass: bool = false
var overtakes: int = 0
var _honk_label: Label
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group(GROUP)
	vehicle = get_parent() as VehicleController
	_rng.seed = get_instance_id()
	_sense_timer = _rng.randf_range(0.0, sense_interval)
	if vehicle == null:
		return
	vehicle.traffic_controlled = true
	vehicle.set_driver_mode(VehicleController.DriverMode.AI)
	vehicle.driver_changed.connect(_on_driver_changed)
	if city == null:
		city = CityMap.find(get_tree())


func start_route(map: CityMap, a: String, b: String) -> void:
	## Drive the segment a -> b first (call before or after adding to the tree).
	city = map
	from_id = a
	to_id = b
	next_id = choose_next(a, b)
	lost = not _valid(b)


# ---------------------------------------------------------------- graph helpers
func _valid(id: String) -> bool:
	return id != "" and city != null and city.road_graph.has(id)


func node_pos(id: String) -> Vector2:
	return Vector2(city.road_graph[id]["position"])


func lane_shift(a: String, b: String) -> Vector2:
	## Right-hand lane: perpendicular to the right of a -> b (screen y points down).
	if not _valid(a) or not _valid(b):
		return Vector2.ZERO
	var d := node_pos(b) - node_pos(a)
	if d.length_squared() < 1.0:
		return Vector2.ZERO
	return d.normalized().rotated(PI * 0.5) * (OVERTAKE_OFFSET if _overtake_left > 0.0 else lane_offset)


func lane_point(a: String, b: String, t: float) -> Vector2:
	## Point on the lane line of a -> b at fraction t.
	return node_pos(a).lerp(node_pos(b), t) + lane_shift(a, b)


func choose_next(prev: String, cur: String) -> String:
	if not _valid(cur):
		return ""
	var options: Array[String] = []
	for n: Variant in city.road_graph[cur].get("next", []):
		var id := String(n)
		if _valid(id) and id != cur and node_pos(id).distance_squared_to(node_pos(cur)) > 4.0:
			options.append(id)
	if options.size() > 1 and options.has(prev):
		options.erase(prev)
	if options.is_empty():
		return prev if _valid(prev) else ""     # dead end -> U-turn
	return options[_rng.randi_range(0, options.size() - 1)]


func _speed_limit(id: String) -> float:
	var boost := 1.6 if scared_time > 0.0 else 1.0
	if not _valid(id):
		return cruise_speed * boost
	var f: Dictionary = city.road_graph[id].get("fields", {})
	var lim := float(f.get("speed_limit", 0))
	return (minf(cruise_speed, lim * 0.75) if lim > 0.0 else cruise_speed) * boost


func scare(seconds: float = 5.0) -> void:
	## Shot at (gta6/05 D1): floor it for a few seconds (speed limit x1.6).
	scared_time = maxf(scared_time, seconds)


# ---------------------------------------------------------------- driving
func _physics_process(delta: float) -> void:
	if is_released or vehicle == null or not is_instance_valid(vehicle):
		return
	if vehicle.driver_mode != VehicleController.DriverMode.AI:
		release("driver_changed")
		return
	if vehicle.is_destroyed():
		vehicle.set_ai_input(0.0, 0.0, true)
		return
	_honk_cooldown = maxf(0.0, _honk_cooldown - delta)
	scared_time = maxf(0.0, scared_time - delta)
	_update_honk_label(delta)
	_sense_timer -= delta
	if _sense_timer <= 0.0:
		_sense_timer = sense_interval
		sense()
	if city == null or not _valid(to_id):
		lost = true
		vehicle.set_ai_input(0.0, 0.0, true)
		return
	_drive(delta)


func _advance_segment() -> void:
	var nxt := next_id if _valid(next_id) else choose_next(from_id, to_id)
	if nxt == "":
		lost = true
		return
	from_id = to_id
	to_id = nxt
	next_id = choose_next(from_id, to_id)


func get_aim_point() -> Vector2:
	var pos := vehicle.global_position
	if not _valid(from_id):
		return node_pos(to_id)
	var a := node_pos(from_id)
	var b := node_pos(to_id)
	var seg := b - a
	var seg_len := maxf(seg.length(), 1.0)
	var dir := seg / seg_len
	var t := (pos - a).dot(dir) + lookahead
	if t <= seg_len or not _valid(next_id):
		return a + dir * minf(t, seg_len) + lane_shift(from_id, to_id)
	var c := node_pos(next_id)
	var dir2 := (c - b).normalized()
	return b + lane_shift(to_id, next_id) + dir2 * minf(t - seg_len, b.distance_to(c))


func _drive(delta: float) -> void:
	var pos := vehicle.global_position
	# 1) segment bookkeeping
	if not _valid(from_id):
		if pos.distance_to(node_pos(to_id)) < 24.0:
			from_id = to_id
			to_id = choose_next("", from_id)
			next_id = choose_next(from_id, to_id)
			if not _valid(to_id):
				lost = true
				return
	else:
		var a := node_pos(from_id)
		var b := node_pos(to_id)
		var dir := (b - a).normalized()
		var remaining := (b - pos).dot(dir)
		if remaining < lane_offset * 0.5:
			_advance_segment()
			if lost:
				return
		# knocked far off the lane (crash / pushed): head for the nearest waypoint again
		var off := absf((pos - a).dot(dir.rotated(PI * 0.5)) - lane_offset)
		if off > 96.0:
			to_id = city.nearest_waypoint(pos)
			from_id = ""
			next_id = ""
	# 2) target speed
	var desired := _speed_limit(to_id)
	if _valid(from_id) and _valid(next_id):
		var a2 := node_pos(from_id)
		var b2 := node_pos(to_id)
		var d1 := (b2 - a2).normalized()
		var d2 := (node_pos(next_id) - b2).normalized()
		var bend := absf(d1.angle_to(d2))
		if bend > 0.4:
			var remaining2 := (b2 - pos).dot(d1)
			var corner := turn_speed if bend < 2.5 else turn_speed * 0.6
			desired = minf(desired, lerpf(corner, desired, clampf((remaining2 - 24.0) / 96.0, 0.0, 1.0)))
	var aim := get_aim_point()
	var diff := wrapf((aim - pos).angle() - vehicle.rotation, -PI, PI)
	if absf(diff) > 0.9:
		desired = minf(desired, turn_speed * 0.7)
	_overtake_left = maxf(0.0, _overtake_left - delta)
	if _overtake_left <= 0.0:
		_overtaking = null
	if can_overtake() and blocked_time > 1.2:
		_overtake_left = 3.0        # pass the parked / wrecked car on the centre line
		_overtaking = blocker
		overtakes += 1
		blocked_time = 0.0
		sense()
	if _overtake_left > 0.0:
		desired = minf(desired, 50.0)
	if _priority_pass:
		desired = minf(desired, 35.0)   # right of way, but crawl (no damage if bumping)
	var was_waiting := waiting_light
	waiting_light = false
	var tl := _lights()
	if tl and _valid(from_id) and tl.is_junction(to_id):
		var jd := (node_pos(to_id) - node_pos(from_id)).normalized()
		var to_center := (node_pos(to_id) - pos).dot(jd)
		if tl.must_stop(to_id, jd, to_center):
			waiting_light = true
			desired = minf(desired, maxf(0.0, to_center - TrafficLights.STOP_LINE) * 1.8)
			if not was_waiting:
				lights_stops += 1
	if blocker_dist < INF:
		desired = minf(desired, maxf(0.0, blocker_dist - stop_gap) * 1.8)
	target_speed = desired
	var steer := clampf(diff * 2.6, -1.0, 1.0)
	# 3) stuck handling (not when politely waiting for the player)
	if _reverse_left > 0.0:
		_reverse_left -= delta
		vehicle.set_ai_input(-0.8, _reverse_steer, false)
		return
	var speed := vehicle.get_speed()
	if waiting_light or _queued_at_light():
		stuck_time = 0.0
	elif speed < 4.0 and (desired > 20.0 or blocker_kind == "static" or blocker_kind == "vehicle"):
		stuck_time += delta
		if desired > 20.0 and stuck_time > stuck_reverse_after and fmod(stuck_time, stuck_reverse_after) < delta * 1.5:
			_reverse_left = 0.8
			_reverse_steer = -signf(steer) if steer != 0.0 else 1.0
	elif speed > 15.0:
		stuck_time = 0.0
	# 4) speed controller
	var fwd_speed := vehicle.get_forward_speed()
	var throttle := 0.0
	var handbrake := false
	if desired < 4.0:
		if fwd_speed > 6.0:
			throttle = -1.0
		else:
			handbrake = true
	else:
		throttle = clampf((desired - fwd_speed) / 30.0, -1.0, 1.0)
		if throttle < 0.0 and fwd_speed < 6.0:
			throttle = 0.0
	vehicle.set_ai_input(throttle, steer, handbrake)


var _tl_cache: TrafficLights = null


func _queued_at_light() -> bool:
	## Queued behind a car that waits at a red light: patience, not "stuck".
	if blocker_kind != "vehicle" or blocker == null or not is_instance_valid(blocker):
		return false
	var other := blocker.get_node_or_null("TrafficAI") as TrafficAI
	return other != null and (other.waiting_light or other._queued_depth() < 4)


func _queued_depth() -> int:
	var n := 0
	var cur: TrafficAI = self
	while cur and n < 4 and not cur.waiting_light:
		if cur.blocker_kind != "vehicle" or cur.blocker == null or not is_instance_valid(cur.blocker):
			return 99
		cur = cur.blocker.get_node_or_null("TrafficAI") as TrafficAI
		n += 1
	return n if cur and cur.waiting_light else 99


func _lights() -> TrafficLights:
	if _tl_cache == null or not is_instance_valid(_tl_cache):
		_tl_cache = TrafficLights.find(get_tree())
	return _tl_cache


# ---------------------------------------------------------------- sensing
func _band_hit(rel: Vector2, fwd: Vector2, right: Vector2, half_len: float, half_w: float, other_r: float, reach: float, other_lat: float = -1.0) -> float:
	## Distance from our front bumper to the obstacle edge when it lies in the lane band ahead.
	## other_r = obstacle half extent along our heading, other_lat = across it (-1 = other_r).
	var x := rel.dot(fwd)
	if x <= 0.0:
		return INF
	var y := absf(rel.dot(right))
	if y >= half_w + (other_r if other_lat < 0.0 else other_lat):
		return INF
	var d := x - half_len - other_r
	return maxf(0.0, d) if d < reach else INF


func sense() -> void:
	blocker = null
	blocker_kind = ""
	blocker_dist = INF
	_priority_pass = false
	if vehicle == null or not vehicle.is_inside_tree():
		return
	var tree := get_tree()
	var pos := vehicle.global_position
	var fwd := vehicle.get_forward()
	if _valid(to_id) and vehicle.get_speed() > 5.0:
		# look along the steering direction while turning
		var to_aim := get_aim_point() - pos
		if to_aim.length_squared() > 4.0:
			fwd = fwd.lerp(to_aim.normalized(), 0.5).normalized()
	var right := fwd.rotated(PI * 0.5)
	var half_len := vehicle.size.x * 0.5
	var half_w := vehicle.size.y * 0.5
	var reach := detect_range + vehicle.get_speed() * 0.35
	var reach2 := (reach + 40.0) * (reach + 40.0)
	var me := vehicle.get_instance_id()
	for node in tree.get_nodes_in_group(VehicleController.GROUP):
		var v := node as VehicleController
		if v == null or v == vehicle or v == _overtaking:
			continue
		var rel := v.global_position - pos
		if rel.length_squared() > reach2:
			continue
		var s_ang := absf(sin(v.rotation - vehicle.rotation))
		var along := lerpf(v.size.x, v.size.y, s_ang) * 0.5
		var across := lerpf(v.size.y, v.size.x, s_ang) * 0.5
		var d := _band_hit(rel, fwd, right, half_len, half_w, along, reach, across)
		if d >= blocker_dist:
			continue
		var other := v.get_node_or_null("TrafficAI") as TrafficAI
		if other and other.blocker == vehicle and me < v.get_instance_id():
			_priority_pass = true
			continue        # mutual block (junction / turning across): lower id creeps through first
		blocker = v
		blocker_kind = "player" if v.driver_mode == VehicleController.DriverMode.PLAYER else "vehicle"
		blocker_dist = d
	var player := tree.get_first_node_in_group("player") as PlayerController
	if player and not player.is_driving() and player.visible:
		var d2 := _band_hit(player.global_position - pos, fwd, right, half_len, half_w, 6.0, reach)
		if d2 < blocker_dist:
			blocker = player
			blocker_kind = "player"
			blocker_dist = d2
	for group in ["pedestrians", "hostiles", "partners"]:
		for node in tree.get_nodes_in_group(group):
			var n := node as Node2D
			if n == null or n == player or not n.visible:
				continue
			var rel2 := n.global_position - pos
			if rel2.length_squared() > reach2:
				continue
			var d3 := _band_hit(rel2, fwd, right, half_len, half_w, 4.0, reach)
			if d3 < blocker_dist:
				blocker = n
				# the Jason / Lucia companion counts as the player's crew (horn, no overtake)
				blocker_kind = "player" if group == "partners" else "pedestrian"
				blocker_dist = d3
	# one short ray for static obstacles (roadblock cones, walls, barriers)
	var ray_len := clampf(vehicle.get_speed() * 0.4, 18.0, 44.0) + half_len
	var q := PhysicsRayQueryParameters2D.create(pos, pos + fwd * ray_len, PhysicsLayers.VEHICLE_STATIC)
	var hit := vehicle.get_world_2d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		var d4 := maxf(0.0, pos.distance_to(Vector2(hit["position"])) - half_len)
		if d4 < blocker_dist:
			blocker = null
			blocker_kind = "static"
			blocker_dist = d4
	# horn for the player standing in the way
	if blocker_kind == "player" and blocker_dist < stop_gap + 18.0:
		blocked_time += sense_interval
		if blocked_time >= honk_after and _honk_cooldown <= 0.0:
			honk()
	elif blocker_kind != "":
		blocked_time += sense_interval
	else:
		blocked_time = 0.0


func can_overtake() -> bool:
	## Parked (no driver) or wrecked cars ahead are passed; moving traffic, the player and
	## roadblock cruisers are not.
	if _overtake_left > 0.0 or blocker_kind != "vehicle" or blocker == null or not is_instance_valid(blocker):
		return false
	var v := blocker as VehicleController
	if v == null or v.mission_tag == "roadblock":
		return false
	return v.driver_mode == VehicleController.DriverMode.NONE or v.is_destroyed()


func honk() -> void:
	honk_count += 1
	_honk_cooldown = 2.0
	honked.emit(vehicle)
	if vehicle:
		AudioManager.play(get_tree(), "horn", vehicle.global_position, AudioManager.PRIO_OTHER, 1.15)
	if _honk_label == null and vehicle and vehicle.is_inside_tree():
		_honk_label = Label.new()
		_honk_label.name = "Horn"
		_honk_label.text = HONK_TEXT
		_honk_label.add_theme_font_size_override("font_size", 12)
		_honk_label.add_theme_color_override("font_color", GBAPalette.UI_STAR)
		_honk_label.add_theme_color_override("font_shadow_color", GBAPalette.INK)
		_honk_label.z_index = 20
		_honk_label.top_level = true
		vehicle.add_child(_honk_label)
	if _honk_label:
		_honk_label.visible = true
		_honk_label.modulate.a = 1.0


func _update_honk_label(delta: float) -> void:
	if _honk_label == null:
		return
	_honk_label.global_position = vehicle.global_position + Vector2(-8, -26)
	if _honk_label.visible:
		_honk_label.modulate.a -= delta * 1.2
		if _honk_label.modulate.a <= 0.0:
			_honk_label.visible = false


func wants_recycle(off_screen: bool) -> bool:
	## Manager hint: stuck for long (or lost its route) and nobody is watching.
	if not off_screen:
		return false
	return lost or stuck_time > 6.0 or (blocker_kind != "player" and blocked_time > 12.0)


# ---------------------------------------------------------------- carjack / release
func _on_driver_changed(mode: int) -> void:
	if mode != VehicleController.DriverMode.AI and not is_released:
		release("carjacked" if mode == VehicleController.DriverMode.PLAYER else "driver_changed")


func release(reason: String) -> void:
	## Stop controlling the car for good (carjack / mission takeover). Idempotent.
	if is_released:
		return
	is_released = true
	if vehicle and is_instance_valid(vehicle):
		vehicle.traffic_controlled = false
		if vehicle.driver_changed.is_connected(_on_driver_changed):
			vehicle.driver_changed.disconnect(_on_driver_changed)
		if vehicle.driver_mode == VehicleController.DriverMode.AI:
			vehicle.set_ai_input(0.0, 0.0, true)
		if _honk_label and is_instance_valid(_honk_label):
			_honk_label.queue_free()
		if reason == "carjacked" and spawn_driver_on_carjack:
			_spawn_fleeing_driver()
	released.emit(vehicle, reason)
	queue_free()


func _spawn_fleeing_driver() -> void:
	if city == null or not vehicle.is_inside_tree():
		return
	var parent := vehicle.get_parent()
	if parent == null:
		return
	var ped := PedestrianAI.new()
	ped.name = "CarjackedDriver"
	var door := vehicle.get_door_point(false)
	ped.setup(city, city.world_to_cell(door), int(get_instance_id() % 100000))
	ped.position = door
	parent.add_child(ped)
	ped.start_flee(vehicle)

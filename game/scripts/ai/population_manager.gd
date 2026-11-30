class_name PopulationManager
extends Node
## Keeps the street alive: maintains a pedestrian population around the player and
## dispatches / recalls police cars according to the wanted level. Also detects BUSTED.
## Owns the ambient civilian TrafficManager (child node "Traffic").

signal police_spawned(car: VehicleController)
signal busted

@export var pedestrian_count: int = 22
@export var pedestrian_despawn_distance: float = 650.0
## Design 03 §3: 1/2/3 cruisers for 1-3 stars (extended to 4/5 for 4-5 stars).
@export var police_per_star: Array[int] = [0, 1, 2, 3, 4, 5]
## Spawn on a road 400-560 px away and outside the current view.
@export var police_spawn_min: float = 400.0
@export var police_spawn_max: float = 560.0
@export var police_despawn_distance: float = 800.0
## On foot: police car within 16 px (edge) and slower than 40 px/s for 1.0 s.
@export var busted_time_on_foot: float = 1.0
@export var busted_distance_on_foot: float = 16.0
## Driving: player car slower than 15 px/s, boxed in by police for 1.5 s.
@export var busted_time_driving: float = 1.5
## Missions can switch BUSTED off (M8: Méndez's task force does not arrest).
@export var busted_enabled: bool = true
## Faction / car of newly dispatched police ("vcpd", "vcpd_corrupt"; swat_van at 3★ in M10).
@export var police_faction: String = "vcpd"
## Extra swat_van dispatch when wanted >= 3 (M10 emergency ending).
@export var swat_at_three_stars: bool = false
## Ambient civilian traffic on the RoadWaypoint graph (TrafficManager / TrafficAI).
@export var traffic_enabled: bool = true
@export var traffic_max_active: int = 7

var city: CityMap
var player: PlayerController
var actors: Node2D
var wanted: WantedManager
var police_cars: Array[VehicleController] = []
var traffic: TrafficManager
var rng := RandomNumberGenerator.new()

var _ped_timer: float = 0.0
var _police_timer: float = 0.0
var _busted_timer: float = 0.0
var _ped_seed: int = 100


func setup(map: CityMap, p: PlayerController, actor_root: Node2D, wm: WantedManager) -> void:
	city = map
	player = p
	actors = actor_root
	wanted = wm
	rng.seed = 4242
	for i in pedestrian_count:
		spawn_pedestrian(true)
	traffic = TrafficManager.new()
	traffic.name = "Traffic"
	traffic.enabled = traffic_enabled
	traffic.max_active = traffic_max_active
	add_child(traffic)
	traffic.setup(map, p, actor_root)


func _physics_process(delta: float) -> void:
	if city == null or player == null:
		return
	_ped_timer -= delta
	if _ped_timer <= 0.0:
		_ped_timer = 0.7
		_maintain_pedestrians()
	_police_timer -= delta
	if _police_timer <= 0.0:
		_police_timer = 0.5
		_maintain_police()
	_check_busted(delta)


# ---------------------------------------------------------------- pedestrians
func spawn_pedestrian(anywhere: bool = false) -> PedestrianAI:
	var focus := player.get_focus_body().global_position
	for attempt in 30:
		# Vice City: the Ocean Drive boardwalk gets double density (gta6/01 §6.2).
		var kind := CityMap.Cell.BOARDWALK if city.get_cells_of(CityMap.Cell.BOARDWALK).size() > 0 and rng.randf() < 0.25 else CityMap.Cell.SIDEWALK
		var c := city.random_cell_of(kind, rng)
		if c.x < 0:
			return null
		var d := city.cell_to_world(c).distance_to(focus)
		if anywhere or (d > 200.0 and d < 500.0):
			var ped := PedestrianAI.new()
			_ped_seed += 1
			ped.setup(city, c, _ped_seed)
			actors.add_child(ped)
			return ped
		if attempt == 29:
			break
	return null


func _maintain_pedestrians() -> void:
	var focus := player.get_focus_body().global_position
	var alive := 0
	for node in get_tree().get_nodes_in_group(PedestrianAI.GROUP):
		var ped := node as PedestrianAI
		if ped.is_queued_for_deletion():
			continue
		if ped.global_position.distance_to(focus) > pedestrian_despawn_distance and not ped.is_down():
			ped.queue_free()
			continue
		alive += 1
	if alive < pedestrian_count:
		spawn_pedestrian(false)


# ---------------------------------------------------------------- police
func get_desired_police() -> int:
	if wanted == null:
		return 0
	return police_per_star[clampi(wanted.level, 0, police_per_star.size() - 1)]


func _maintain_police() -> void:
	var alive: Array[VehicleController] = []
	for c in police_cars:
		if is_instance_valid(c) and not c.is_queued_for_deletion():
			alive.append(c)
	police_cars = alive
	var focus := player.get_focus_body().global_position
	var desired := get_desired_police()
	if police_cars.size() < desired:
		spawn_police()
	if swat_at_three_stars and wanted and wanted.level >= 3:
		var has_swat := false
		for c in police_cars:
			has_swat = has_swat or c.vehicle_id == "swat_van"
		if not has_swat:
			spawn_police(null, "swat_van", "swat")
	for car in police_cars:
		if car.driver_mode != VehicleController.DriverMode.AI and not car.is_destroyed():
			continue
		var far := car.global_position.distance_to(focus) > police_despawn_distance
		if far and (desired < police_cars.size() or car.is_destroyed() or desired == 0):
			car.queue_free()


func spawn_police(at: Variant = null, vehicle_id: String = "cruiser", faction: String = "") -> VehicleController:
	var focus := player.get_focus_body().global_position
	var pos: Variant = at
	if pos == null:
		pos = _find_police_spawn(focus)
	if pos == null:
		return null
	if faction == "":
		faction = police_faction
	var car := VehicleFactory.create(vehicle_id)
	car.faction = faction
	if faction == "vcpd_corrupt":
		car.art_variant = "corrupt"
	car.position = pos
	var to_player: Vector2 = focus - Vector2(pos)
	var cell := city.world_to_cell(pos)
	var axis := city.get_road_direction(cell)
	if axis == Vector2.ZERO:
		car.rotation = to_player.angle()
	else:
		car.rotation = axis.angle() if axis.dot(to_player) >= 0.0 else (-axis).angle()
	var brain := PoliceAI.new()
	brain.name = "PoliceAI"
	brain.faction = faction
	if faction == "swat":
		brain.shooter_weapon = "smg"
	car.add_child(brain)
	actors.add_child(car)
	police_cars.append(car)
	police_spawned.emit(car)
	return car


func _is_spawn_free(p: Vector2) -> bool:
	var space := city.get_world_2d().direct_space_state
	var shape := RectangleShape2D.new()
	shape.size = Vector2(34, 34)
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = shape
	q.transform = Transform2D(0.0, p)
	q.collision_mask = PhysicsLayers.VEHICLE_STATIC | PhysicsLayers.VEHICLE
	return space.intersect_shape(q, 1).is_empty()


func _off_screen(p: Vector2) -> bool:
	var cam := city.get_viewport().get_camera_2d()
	if cam == null:
		return true
	var half_size := city.get_viewport_rect().size * 0.5 / cam.zoom + Vector2(24, 24)
	var c := cam.get_screen_center_position()
	return absf(p.x - c.x) > half_size.x or absf(p.y - c.y) > half_size.y


func _find_police_spawn(focus: Vector2) -> Variant:
	# 1) designer placed PoliceSpawn points (min_wanted respected)
	var level := wanted.level if wanted else 1
	for e: Dictionary in city.get_entities("PoliceSpawn"):
		var p: Vector2 = e["position"]
		var d := p.distance_to(focus)
		if int(e["fields"].get("min_wanted", 1)) <= level and d >= police_spawn_min and d <= police_spawn_max and _off_screen(p) and _is_spawn_free(p):
			return p
	# 2) any road cell in the ring
	for attempt in 80:
		var c := city.random_cell_of(CityMap.Cell.ROAD, rng)
		var p := city.cell_to_world(c)
		var d := p.distance_to(focus)
		if d < police_spawn_min or d > police_spawn_max or not _off_screen(p):
			continue
		if _is_spawn_free(p):
			return p
	return null


func get_chasing_police() -> Array[VehicleController]:
	var out: Array[VehicleController] = []
	for car in police_cars:
		if is_instance_valid(car) and car.siren_on:
			out.append(car)
	return out


# ---------------------------------------------------------------- busted
func _check_busted(delta: float) -> void:
	if wanted == null or wanted.level == 0 or not busted_enabled:
		_busted_timer = 0.0
		return
	var focus := player.get_focus_body()
	var close := false
	for car in police_cars:
		if not is_instance_valid(car) or car.is_destroyed() or car.driver_mode != VehicleController.DriverMode.AI:
			continue
		var edge := car.global_position.distance_to(focus.global_position) - car.size.x * 0.5
		if player.is_driving():
			if edge <= player.current_vehicle.size.x * 0.5 + 8.0 and player.current_vehicle.get_speed() < 15.0:
				close = true
		elif edge <= busted_distance_on_foot and car.get_speed() < 40.0:
			close = true
		if close:
			break
	var limit := busted_time_driving if player.is_driving() else busted_time_on_foot
	_busted_timer = _busted_timer + delta if close else 0.0
	if _busted_timer >= limit:
		_busted_timer = 0.0
		wanted.clear()
		busted.emit()

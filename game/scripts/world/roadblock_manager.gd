class_name RoadblockManager
extends Node
## Police roadblocks (gta6/01 §4.3 RoadblockPoint, §6.3; gta6/03 M3 / M8 / M10):
##   * automatic: at >= `min_wanted` (3★) up to `max_auto` roadblocks are placed on
##     RoadblockPoints 320-640 px from the player, causeway points first, preferring
##     points ahead of the player's heading. They are removed when the wanted level drops
##     below 3 and the block is off screen.
##   * forced: missions call activate(ids, owner) (M3 third Fleeca, M10 emergency) - the
##     causeway is sealed until release(owner) (mission end / 0★ return).
## A roadblock = 2 parked cruisers across the road (lights flashing, they are physical
## cars the player can ram through - bus mass 4000 shoves them) + 2 traffic cones.

signal roadblock_spawned(rb_id: String)
signal roadblock_removed(rb_id: String)

const GROUP := "roadblock_manager"

@export var min_wanted: int = 3
@export var max_auto: int = 2
@export var auto_min_distance: float = 320.0
@export var auto_max_distance: float = 640.0
@export var enabled: bool = true

var city: CityMap
var player: PlayerController
var actors: Node2D
var wanted: WantedManager
## rb_id -> {"owner": String, "nodes": Array[Node], "position": Vector2}
var active: Dictionary = {}
var _timer: float = 0.0


func _ready() -> void:
	add_to_group(GROUP)


static func find(tree: SceneTree) -> RoadblockManager:
	return tree.get_first_node_in_group(GROUP) as RoadblockManager if tree else null


func setup(map: CityMap, p: PlayerController, actor_root: Node2D, wm: WantedManager) -> void:
	city = map
	player = p
	actors = actor_root
	wanted = wm


func get_points() -> Array:
	return city.get_entities("RoadblockPoint") if city else []


func get_point(rb_id: String) -> Dictionary:
	for e: Dictionary in get_points():
		if String(e["fields"].get("rb_id", "")) == rb_id:
			return e
	return {}


func is_active(rb_id: String) -> bool:
	return active.has(rb_id)


func activate(ids: Array, owner_id: String) -> int:
	## Force roadblocks on (mission action `activate_roadblocks`). Returns how many exist now.
	var n := 0
	for id: Variant in ids:
		var e := get_point(String(id))
		if e.is_empty():
			continue
		if active.has(String(id)):
			active[String(id)]["owner"] = owner_id
		else:
			_spawn(e, owner_id)
		n += 1
	return n


func release(owner_id: String) -> void:
	## Drop every roadblock owned by a mission (the "unlock" of the causeways).
	for id: String in active.keys():
		if active[id]["owner"] == owner_id:
			remove(id)


func remove(rb_id: String) -> void:
	if not active.has(rb_id):
		return
	for n: Variant in active[rb_id]["nodes"]:
		if is_instance_valid(n) and not (n == player.current_vehicle):
			(n as Node).queue_free()
	active.erase(rb_id)
	roadblock_removed.emit(rb_id)


func clear_all() -> void:
	for id: String in active.keys():
		remove(id)


func _physics_process(delta: float) -> void:
	if city == null or player == null or wanted == null:
		return
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = 0.5
	var focus := player.get_focus_body()
	# drop auto blocks once the heat is gone and they are out of sight
	for id: String in active.keys():
		if active[id]["owner"] == "auto" and wanted.level < min_wanted and focus.global_position.distance_to(active[id]["position"]) > 300.0:
			remove(id)
	if not enabled or wanted.level < min_wanted:
		return
	var auto_count := 0
	for id: String in active:
		if active[id]["owner"] == "auto":
			auto_count += 1
		else:
			return  # a mission owns the roadblocks right now (M3 / M10): no extra auto blocks
	if auto_count >= max_auto:
		return
	var pick := choose_auto_point(focus.global_position, Vector2.RIGHT.rotated(focus.global_rotation))
	if not pick.is_empty():
		_spawn(pick, "auto")


func choose_auto_point(from: Vector2, heading: Vector2) -> Dictionary:
	## Best free RoadblockPoint in the 320-640 px ring: causeway first, then most "ahead".
	var best: Dictionary = {}
	var best_score := -INF
	for e: Dictionary in get_points():
		var id := String(e["fields"].get("rb_id", ""))
		if active.has(id) or int(e["fields"].get("min_wanted", 3)) > wanted.level:
			continue
		var to: Vector2 = Vector2(e["position"]) - from
		var d := to.length()
		if d < auto_min_distance or d > auto_max_distance:
			continue
		var score := heading.dot(to.normalized()) + (2.0 if bool(e["fields"].get("causeway", false)) else 0.0)
		if score > best_score:
			best_score = score
			best = e
	return best


func _spawn(e: Dictionary, owner_id: String) -> void:
	var id := String(e["fields"].get("rb_id", "RB"))
	var pos: Vector2 = e["position"]
	var angle := deg_to_rad(float(e["fields"].get("angle_deg", 0.0)))
	# angle = direction the barrier line runs (90 = north-south across an east-west road)
	var along := Vector2.RIGHT.rotated(angle)
	var nodes: Array = []
	for side in [-1.0, 1.0]:
		var car := VehicleFactory.create("cruiser")
		car.faction = "vcpd"
		car.position = pos + along * 18.0 * side
		car.rotation = angle + PI * 0.5 * side
		car.mission_tag = "roadblock"
		actors.add_child(car)
		car.siren_on = true
		nodes.append(car)
	for side in [-1.0, 1.0]:
		var cone := StreetProp.new()
		cone.prop_id = "traffic_cone"
		cone.position = pos + along * 40.0 * side
		actors.add_child(cone)
		nodes.append(cone)
	active[id] = {"owner": owner_id, "nodes": nodes, "position": pos}
	roadblock_spawned.emit(id)

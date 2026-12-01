class_name TrafficLights
extends Node2D
## gta6/05 P2 V4: traffic lights at road graph junctions (waypoints with >= 3 neighbours).
## Fixed phase per junction: east-west green 8 s / yellow 2 s / red 10 s while north-south is
## red 10 s / green 8 s / yellow 2 s (20 s cycle, small per-junction offset). TrafficAI asks
## must_stop() before a junction and waits at the stop line (STOP_LINE px before the centre);
## yellow only stops cars that can still stop. The player crossing on red inside police sight
## reports "run_red_light" (+3 heat, the hit_vehicle level). Each junction draws 4 small pixel
## signal heads on the corners (no extra textures, no Light2D).

const GROUP := "traffic_lights"
const GREEN := 8.0
const YELLOW := 2.0
const CYCLE := 20.0
const STOP_LINE := 38.0
const BOX := 30.0
const CORNER := 36.0

## [{id, pos, offset}]
var junctions: Array[Dictionary] = []
var _by_id: Dictionary = {}
var clock: float = 0.0
var enabled: bool = true
var red_runs: int = 0
var city: CityMap
var _player_in: String = ""


func _ready() -> void:
	add_to_group(GROUP)
	z_index = 3


static func find(tree: SceneTree) -> TrafficLights:
	return tree.get_first_node_in_group(GROUP) as TrafficLights if tree else null


func setup(map: CityMap) -> void:
	city = map
	junctions.clear()
	_by_id.clear()
	var nb := {}
	for a: String in map.road_graph:
		for n: Variant in map.road_graph[a].get("next", []):
			var b := String(n)
			if not map.road_graph.has(b) or b == a:
				continue
			if not nb.has(a):
				nb[a] = {}
			if not nb.has(b):
				nb[b] = {}
			(nb[a] as Dictionary)[b] = true
			(nb[b] as Dictionary)[a] = true
	var i := 0
	for id: String in nb:
		if (nb[id] as Dictionary).size() >= 3:
			var j := {"id": id, "pos": Vector2(map.road_graph[id]["position"]), "offset": float((i * 7) % 20)}
			junctions.append(j)
			_by_id[id] = j
			i += 1
	queue_redraw()


func is_junction(id: String) -> bool:
	return _by_id.has(id)


static func axis_of(dir: Vector2) -> String:
	return "ew" if absf(dir.x) >= absf(dir.y) else "ns"


static func phase_at(t: float, axis: String) -> String:
	## "green" | "yellow" | "red" for a junction-local time t.
	var c := fposmod(t, CYCLE)
	if axis == "ew":
		return "green" if c < GREEN else ("yellow" if c < GREEN + YELLOW else "red")
	if c < GREEN + YELLOW:
		return "red"
	return "green" if c < GREEN + YELLOW + GREEN else "yellow"


func phase(id: String, axis: String) -> String:
	if not enabled or not _by_id.has(id):
		return "green"
	return phase_at(clock + float(_by_id[id]["offset"]), axis)


func must_stop(junction_id: String, approach_dir: Vector2, dist_to_center: float) -> bool:
	## Car heading `approach_dir` with `dist_to_center` px to go: stop at the line?
	if not enabled or not _by_id.has(junction_id):
		return false
	if dist_to_center < STOP_LINE - 6.0:
		return false               # already in the box: clear it
	var ph := phase(junction_id, axis_of(approach_dir))
	if ph == "red":
		return true
	return ph == "yellow" and dist_to_center > STOP_LINE + 24.0


func _physics_process(delta: float) -> void:
	clock += delta
	if int(clock * 4.0) != int((clock - delta) * 4.0):
		queue_redraw()
	_check_player()


func _check_player() -> void:
	var p := get_tree().get_first_node_in_group("player") as PlayerController
	if p == null or not p.is_driving() or not enabled:
		_player_in = ""
		return
	var v := p.current_vehicle
	var inside := ""
	for j in junctions:
		if v.global_position.distance_to(Vector2(j["pos"])) < BOX:
			inside = String(j["id"])
			break
	if inside != "" and inside != _player_in and v.get_speed() > 30.0:
		if phase(inside, axis_of(v.velocity)) == "red":
			red_runs += 1
			var wm := WantedManager.find(get_tree())
			if wm:
				wm.report_crime("run_red_light")
	_player_in = inside


func _signal_color(ph: String) -> Color:
	match ph:
		"green": return GBAPalette.GRASS_C
		"yellow": return GBAPalette.YELLOW
	return GBAPalette.RED_L


func _draw() -> void:
	for j in junctions:
		var c := Vector2(j["pos"])
		var id := String(j["id"])
		# corners: NE/SW face the north-south traffic, NW/SE the east-west traffic
		for k in 4:
			var corner := c + Vector2(CORNER if k % 3 == 0 else -CORNER, CORNER if k >= 2 else -CORNER)
			var axis := "ns" if k % 2 == 0 else "ew"
			var ph := phase(id, axis)
			draw_rect(Rect2(corner + Vector2(-1, -1), Vector2(3, 7)), GBAPalette.INK)
			draw_rect(Rect2(corner + Vector2(-2, -6), Vector2(5, 6)), GBAPalette.SLATE)
			draw_rect(Rect2(corner + Vector2(-1, -5), Vector2(3, 4)), _signal_color(ph))

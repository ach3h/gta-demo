class_name SideJobs
extends Node
## gta6/05 P2 D5: vehicle side jobs (taxi / ambulance / vigilante). Press G (`side_job`, or tap
## the HUD job chip on touch) in a taxi / ambulance / police cruiser while no mission runs.
## Each job has 10 levels of rising difficulty; level n is a runtime MissionManager mission
## (GPS, objective, timer, result card) paying $100 x n. Success chains into the next level
## after the result card while you stay in the car; any fail (timer, car wrecked / abandoned,
## WASTED / BUSTED) ends the run. Best levels are saved in MissionVars (`job_<kind>_best`).
## Ambulance and cruiser are parked at the hospital / police lot on worlds that have them.

const GROUP := "side_jobs"
const MAX_LEVEL := 10
const KINDS := {
	"taxi": {"vehicles": ["taxi"], "title": "夜班出租", "chip": "出租"},
	"ambulance": {"vehicles": ["ambulance"], "title": "急救快车", "chip": "急救"},
	"vigilante": {"vehicles": ["cruiser"], "title": "治安巡逻", "chip": "治安"},
}

var game: Node
var manager: MissionManager
var kind: String = ""
var level: int = 0
var pending_next: bool = false
var completed_levels: int = 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group(GROUP)
	_rng.seed = 20260501


static func find(tree: SceneTree) -> SideJobs:
	return tree.get_first_node_in_group(GROUP) as SideJobs if tree else null


func setup(g: Node, mm: MissionManager) -> void:
	game = g
	manager = mm
	mm.mission_succeeded.connect(_on_success)
	mm.mission_failed.connect(_on_fail)
	_park_job_vehicles()


func _park_job_vehicles() -> void:
	var c := manager.city()
	if c == null:
		return
	var spots := [["LM_HOSPITAL_ENTRY", "ambulance", 0], ["LM_POLICE_ENTRY", "cruiser", 1]]
	for s: Array in spots:
		var p: Variant = c.get_point(String(s[0]))
		if p == null:
			continue
		var at := c.nearest_passable(Vector2(p) + Vector2(0, 24), true, 8)
		var v: VehicleController = game.call("spawn_vehicle", {"position": at, "fields": {"vehicle_id": s[1], "angle_deg": 0.0}})
		v.mission_tag = "job_park_%s" % s[1]


func player() -> PlayerController:
	return get_tree().get_first_node_in_group("player") as PlayerController


func kind_for_vehicle(v: VehicleController) -> String:
	if v == null:
		return ""
	for k: String in KINDS:
		if (KINDS[k]["vehicles"] as Array).has(v.vehicle_id):
			return k
	return ""


func available_kind() -> String:
	## Job the player could start right now ("" when none).
	var p := player()
	if p == null or not p.is_driving() or manager == null or manager.state != MissionManager.State.IDLE:
		return ""
	return kind_for_vehicle(p.current_vehicle)


func is_running() -> bool:
	return kind != "" and manager != null and manager.is_runtime() and manager.mission_id.begins_with("job_")


func chip_text() -> String:
	var k := available_kind()
	if k != "":
		return "G %s Lv%d" % [KINDS[k]["chip"], clampi(int(manager.vars.get_var("job_%s_best" % k, 0)) + 1, 1, MAX_LEVEL)]
	if is_running():
		return "%s %d/%d" % [KINDS[kind]["chip"], level, MAX_LEVEL]
	return ""


func request_start() -> bool:
	var k := available_kind()
	if k == "":
		return false
	kind = k
	return start_level(1)


func start_level(n: int) -> bool:
	level = clampi(n, 1, MAX_LEVEL)
	pending_next = false
	var m := build_mission(kind, level)
	if m.is_empty():
		kind = ""
		return false
	manager.add_runtime_mission(m)
	return manager.start_mission(String(m["id"]))


func _physics_process(_delta: float) -> void:
	if Input.is_action_just_pressed("side_job") and not get_tree().paused:
		request_start()
	if pending_next and manager.state == MissionManager.State.IDLE:
		pending_next = false
		if available_kind() == kind:
			start_level(level + 1)
		else:
			kind = ""


func _on_success(id: String, _reward: int = 0) -> void:
	if not id.begins_with("job_") or kind == "":
		return
	completed_levels += 1
	var key := "job_%s_best" % kind
	manager.vars.set_var(key, maxi(int(manager.vars.get_var(key, 0)), level))
	if level >= MAX_LEVEL:
		manager.hint("%s 全部 %d 关完成!" % [KINDS[kind]["title"], MAX_LEVEL])
		kind = ""
	else:
		pending_next = true


func _on_fail(id: String, _reason: String) -> void:
	if id.begins_with("job_"):
		kind = ""
		pending_next = false


# ----------------------------------------------------------------- level generation

func _road_points() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var c := manager.city()
	for id: String in c.road_graph:
		out.append(Vector2(c.road_graph[id]["position"]))
	# mid-points of segments give more variety
	for id: String in c.road_graph:
		for n: Variant in c.road_graph[id].get("next", []):
			if c.road_graph.has(String(n)) and String(n) > id:
				out.append((Vector2(c.road_graph[id]["position"]) + Vector2(c.road_graph[String(n)]["position"])) * 0.5)
	return out


func pick_point(from: Vector2, min_d: float, max_d: float) -> Vector2:
	var pts := _road_points()
	var ok: Array[Vector2] = []
	for p in pts:
		var d := p.distance_to(from)
		if d >= min_d and d <= max_d:
			ok.append(p)
	if ok.is_empty():
		var best := pts[0]
		for p in pts:
			if absf(p.distance_to(from) - (min_d + max_d) * 0.5) < absf(best.distance_to(from) - (min_d + max_d) * 0.5):
				best = p
		return best
	return ok[_rng.randi() % ok.size()]


static func _w(p: Vector2) -> Array:
	return [snappedf(p.x, 0.1), snappedf(p.y, 0.1)]


func build_mission(k: String, n: int) -> Dictionary:
	var p := player()
	if p == null:
		return {}
	var at := p.get_focus_body().global_position
	var title := "%s %d/%d" % [KINDS[k]["title"], n, MAX_LEVEL]
	var m := {"id": "job_%s_%d" % [k, n], "title": title, "chapter": 0, "runtime": true,
		"reward": {"base": 100 * n}, "stars_on_success": 0,
		"setup": [{"action": "tag_player_vehicle", "tag": "job_car"}, {"action": "set_flag", "key": "entered_job_car", "value": true}],
		"fail_conditions": ["wasted", "busted", "timer_zero", "vehicle_destroyed:job_car", "vehicle_abandoned:job_car:8"],
		"steps": []}
	match k:
		"taxi", "ambulance":
			var pick := pick_point(at, 160.0 + 30.0 * n, 420.0 + 50.0 * n)
			var drop: Vector2
			var hospital: Variant = manager.city().get_point("LM_HOSPITAL_ENTRY")
			if k == "ambulance" and hospital != null:
				drop = manager.city().nearest_passable(Vector2(hospital) + Vector2(0, 24), true, 8)
			else:
				drop = pick_point(pick, 260.0 + 40.0 * n, 560.0 + 60.0 * n)
			var t1 := 14.0 + at.distance_to(pick) * 1.5 / (90.0 + 6.0 * n)
			var t2 := 10.0 + pick.distance_to(drop) * 1.5 / (90.0 + 6.0 * n)
			var who := "乘客" if k == "taxi" else "伤员"
			m["steps"] = [
				{"id": "pickup", "type": "reach_zone", "target": {"world": _w(pick), "size_tiles": 4}, "require_vehicle_tag": "job_car", "stop_speed": 25,
					"text": "接%s（停稳）" % who, "complete_text": "%s上车了" % who,
					"on_start": [{"action": "start_timer", "seconds": int(t1)}],
					"on_complete": [{"action": "start_timer", "seconds": int(t2)}]},
				{"id": "dropoff", "type": "reach_zone", "target": {"world": _w(drop), "size_tiles": 4}, "require_vehicle_tag": "job_car", "stop_speed": 25,
					"text": "送%s到%s（停稳）" % [who, "米拉索综合医院" if k == "ambulance" and hospital != null else "目的地"], "complete_text": "送达!"},
			]
		"vigilante":
			var sp := pick_point(at, 140.0, 240.0 + 20.0 * n)
			var car: String = ["compact", "taxi", "muscle", "van", "muscle"][mini(int(n / 2.0), 4)]
			m["setup"].append_array([
				{"action": "spawn_vehicle", "world": _w(sp), "vehicle_id": car, "tag": "suspect", "angle_deg": rad_to_deg((sp - at).angle())},
				{"action": "make_fleeing", "tag": "suspect", "throttle": minf(0.6 + 0.04 * n, 1.0)},
				{"action": "start_timer", "seconds": int(110 - 5 * n)},
			])
			m["steps"] = [{"id": "stop", "type": "force_stop", "vehicle_tag": "suspect", "text": "逼停嫌犯车辆", "complete_text": "嫌犯落网!"}]
	return m

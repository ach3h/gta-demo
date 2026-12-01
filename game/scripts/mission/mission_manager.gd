class_name MissionManager
extends Node
## Data driven mission runner (gta6/03 §0, gta6/04 §5). Missions are JSON files in
## res://data/missions/ (delivery_01 structure, gta6 step / action extensions).
##
## States: IDLE -> ACTIVE (step n) -> OBJECTIVE_COMPLETE (1.5 s card) -> ... -> SUCCESS
## (settlement) | FAILED (reason, Enter = retry). Only one mission is non-IDLE at a time.
## Givers: every mission's `trigger` (point_id / tile) becomes a ring; standing in it
## (on foot when requires_on_foot, 0★ when requires_wanted_clear) starts the first
## unlocked mission of that giver (chain order, `requires` + `requires_var`).
## Step types: enter_vehicle, leave_zone, reach_zone, interact_hold, robbery,
## spray_vehicle, lose_wanted, lose_gang, swap_vehicle, reach_npc, force_stop,
## heist_overlay, wait, branch, kill_hostiles (gta6/05 D6 rampages / D8 shoot-outs).
## Actions: see _run_action(). gta6/05 P1 V1: optional `time_of_day` ("day" / "dusk" /
## "night") locks the DayNightCycle while the mission runs. Runtime missions (side jobs D5,
## rampages D6) are registered with add_runtime_mission() and have no giver ring.
## MissionVars (heist_towers, heist_outcome, completed list) persist to
## user://gta6_progress.json.

signal mission_started(id: String)
signal step_started(id: String, index: int, text: String)
signal objective_completed(id: String, text: String)
signal mission_succeeded(id: String, reward: int)
signal mission_failed(id: String, reason: String)
signal story_card_requested(card_id: String)

enum State { IDLE, ACTIVE, OBJECTIVE_COMPLETE, SUCCESS, FAILED }

const GROUP := "mission_manager"
const MISSION_DIR := "res://data/missions/"
const STATE_NAMES := ["Idle", "Active", "ObjectiveComplete", "Success", "Failed"]
const OBJECTIVE_PAUSE := 1.5
const RESULT_TIME := 4.0
const GANG_LOSE_DISTANCE := 480.0
const GANG_LOSE_TIME := 5.0
## Chain order for the debug menu / giver priority (gta6/03 §0.1).
const CHAIN := ["gta6_m1", "gta6_m1_vc", "gta6_m5", "gta6_m4", "gta6_m7", "gta6_m3", "gta6_m8", "gta6_m6", "gta6_m10"]

var game: Node
var map_key: String = ""
var missions: Dictionary = {}
var order: Array[String] = []
var vars := MissionVars.new()
var state: int = State.IDLE
var mission: Dictionary = {}
var mission_id: String = ""
var step_index: int = -1
var step: Dictionary = {}
var objective_text: String = ""
var hint_text: String = ""
var timer_left: float = -1.0
var elapsed: float = 0.0
var cash_bag: int = 0
var last_reward: int = 0
var last_fail_reason: String = ""
var last_result: Dictionary = {}
var hold_progress: float = 0.0
var hold_label: String = ""
## Node tags (vehicles / NPCs) spawned or adopted by the running mission.
var tags: Dictionary = {}
var flags: Dictionary = {}
var spawned: Array[Node] = []
var gang_nodes: Array[Node] = []
var nav_target: Variant = null
var nav_targets: Array[Vector2] = []
var givers: Array[Dictionary] = []
var cooldowns: Dictionary = {}
var debug_skip_prereq: bool = false
var auto_start_enabled: bool = true
var allow_switch: bool = true
## Hostiles killed during the running mission (kill_hostiles steps).
var kill_count: int = 0
var runtime_ids: Array[String] = []

var _pause_timer: float = 0.0
var _hint_timer: float = 0.0
var _step_state: Dictionary = {}
var _abandon: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _markers: Array[WorldMarker] = []
var _last_mission_id: String = ""
var _overlay_result: Dictionary = {}


func _ready() -> void:
	add_to_group(GROUP)
	_rng.seed = 6006


static func find(tree: SceneTree) -> MissionManager:
	return tree.get_first_node_in_group(GROUP) as MissionManager if tree else null


# ================================================================ setup
func setup(world: Node, key: String) -> void:
	game = world
	map_key = key
	vars.load_saved()
	load_missions()
	_build_givers()
	for id in order:
		for a: Dictionary in missions[id].get("world", []):
			_run_action(a)


func load_missions(dir: String = MISSION_DIR) -> void:
	missions.clear()
	order.clear()
	var files: Array[String] = []
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f in d.get_files():
		var fname := f.trim_suffix(".remap")
		if fname.ends_with(".json"):
			files.append(fname)
	files.sort()
	var all_ids: Array[String] = []
	for f in files:
		var text := FileAccess.get_file_as_string(dir + f)
		var data: Variant = JSON.parse_string(text)
		if typeof(data) != TYPE_DICTIONARY or not (data as Dictionary).has("id"):
			push_warning("mission file %s is not a mission" % f)
			continue
		var m: Dictionary = data
		var maps: Array = m.get("maps", [])
		if not maps.is_empty() and not maps.has(map_key):
			continue
		missions[String(m["id"])] = m
		all_ids.append(String(m["id"]))
	for id: String in CHAIN:
		if missions.has(id):
			order.append(id)
	for id in all_ids:
		if not order.has(id):
			order.append(id)


func add_runtime_mission(m: Dictionary) -> void:
	## Side job / rampage level generated at runtime (no giver ring, not in the chain).
	var id := String(m["id"])
	missions[id] = m
	if not runtime_ids.has(id):
		runtime_ids.append(id)


func is_runtime(id: String = "") -> bool:
	return runtime_ids.has(id if id != "" else mission_id)


func get_mission(id: String) -> Dictionary:
	return missions.get(id, {})


func is_unlocked(id: String) -> bool:
	var m := get_mission(id)
	if m.is_empty():
		return false
	if debug_skip_prereq:
		return true
	for req: Variant in m.get("requires", []):
		if not vars.is_done(String(req)):
			return false
	var rv: Dictionary = m.get("requires_var", {})
	for k: String in rv:
		if float(vars.get_var(k, 0)) < float(rv[k]):
			return false
	return true


func lock_reason(id: String) -> String:
	var m := get_mission(id)
	for req: Variant in m.get("requires", []):
		if not vars.is_done(String(req)):
			return "先完成「%s」" % String(get_mission(String(req)).get("title", req))
	if not is_unlocked(id):
		return String(m.get("locked_text", "还不能接这个任务"))
	return ""


func _build_givers() -> void:
	givers.clear()
	for m in _markers:
		if is_instance_valid(m):
			m.queue_free()
	_markers.clear()
	var by_key := {}
	for id in order:
		var t: Dictionary = missions[id].get("trigger", {})
		var pos: Variant = resolve_pos(t)
		if pos == null:
			continue
		var key := "%d,%d" % [int(Vector2(pos).x), int(Vector2(pos).y)]
		if not by_key.has(key):
			by_key[key] = {"position": pos, "radius": float(t.get("radius_px", 24)), "missions": [], "giver": String(missions[id].get("giver", ""))}
			givers.append(by_key[key])
		(by_key[key]["missions"] as Array).append(id)
	for g in givers:
		var mk := WorldMarker.new()
		mk.radius = g["radius"]
		mk.position = g["position"]
		mk.label = String(g["giver"]).substr(0, 1).to_upper()
		g["marker"] = mk
		_markers.append(mk)
		if game and game.get("actors"):
			(game.get("actors") as Node).add_child(mk)


func giver_mission(g: Dictionary) -> String:
	## First unlocked, not completed mission of this giver, else the last replayable one.
	var replay := ""
	for id: String in g["missions"]:
		if not is_unlocked(id):
			continue
		if not vars.is_done(id):
			return id
		replay = id
	return replay


# ================================================================ helpers
func city() -> CityMap:
	return game.get("city") as CityMap


func player() -> PlayerController:
	return game.get("player") as PlayerController


func wanted() -> WantedManager:
	return game.get("wanted") as WantedManager


func population() -> PopulationManager:
	return game.get("population") as PopulationManager


func roadblocks() -> RoadblockManager:
	return game.get("roadblocks") as RoadblockManager


func companion() -> PartnerAI:
	return game.get("companion") as PartnerAI


func _hud() -> Node:
	return game.get("hud")


func resolve_pos(d: Dictionary) -> Variant:
	var c := city()
	if c == null:
		return null
	if d.has("point_id"):
		var p: Variant = c.get_point(String(d["point_id"]))
		if p != null:
			return p
		var ent := c.find_entity("CarSpawn", "point_id", String(d["point_id"]))
		if not ent.is_empty():
			return ent["position"]
	if d.has("tile"):
		return c.tile_center(d["tile"])
	if d.has("world"):
		return Vector2(float(d["world"][0]), float(d["world"][1]))
	if d.has("zone_id"):
		var r := c.get_zone_rect(String(d["zone_id"]))
		if r.size != Vector2.ZERO:
			return r.get_center()
	if d.has("rect"):
		return c.tile_rect(d["rect"]).get_center()
	if d.has("tag") and tags.has(String(d["tag"])) and is_instance_valid(tags[String(d["tag"])]):
		return (tags[String(d["tag"])] as Node2D).global_position
	return null


func resolve_rect(d: Dictionary) -> Rect2:
	var c := city()
	if d.has("rect"):
		return c.tile_rect(d["rect"])
	if d.has("zone_id"):
		return c.get_zone_rect(String(d["zone_id"]))
	var p: Variant = resolve_pos(d)
	if p == null:
		return Rect2()
	var s := float(d.get("size_tiles", 3)) * c.grid_size
	return Rect2(Vector2(p) - Vector2(s, s) * 0.5, Vector2(s, s))


func tagged(tag: String) -> Node:
	var n: Variant = tags.get(tag)
	if n != null and is_instance_valid(n):
		return n
	return null


func tagged_vehicle(tag: String) -> VehicleController:
	if tag == "any":
		return player().current_vehicle
	return tagged(tag) as VehicleController


func _text(d: Dictionary, key: String = "text") -> String:
	var t := String(d.get(key, ""))
	if t.contains("{"):
		t = t.replace("{towers}", str(int(vars.get_var("heist_towers", 0))))
		t = t.replace("{count}", str(int(_step_state.get("count", 0))))
		t = t.replace("{total}", str(int(d.get("count", 0))))
	return t


func hint(text: String, sec: float = 2.0) -> void:
	hint_text = text
	_hint_timer = sec


func is_running() -> bool:
	return state != State.IDLE


func get_state_name() -> String:
	return STATE_NAMES[state]


func police_sees_player() -> bool:
	var wm := wanted()
	return wm != null and wm.level > 0 and wm.is_seen()


# ================================================================ start / stop
func can_start(id: String) -> bool:
	return state == State.IDLE and missions.has(id) and is_unlocked(id) and float(cooldowns.get(id, 0.0)) <= 0.0


func start_mission(id: String, force: bool = false) -> bool:
	if not missions.has(id):
		return false
	if state != State.IDLE:
		if not force:
			return false
		abort_mission()
	if not force and not can_start(id):
		return false
	mission = missions[id]
	mission_id = id
	_last_mission_id = id
	state = State.ACTIVE
	tags.clear()
	flags.clear()
	spawned.clear()
	gang_nodes.clear()
	_abandon.clear()
	timer_left = -1.0
	elapsed = 0.0
	cash_bag = 0
	hold_progress = 0.0
	allow_switch = bool(mission.get("allow_switch", true))
	kill_count = 0
	var dn := DayNightCycle.find(get_tree())
	if dn and String(mission.get("time_of_day", "")) != "":
		dn.lock_for_mission(String(mission["time_of_day"]))
	if mission.has("max_wanted"):
		wanted().max_level = int(mission["max_wanted"])
	_apply_cast()
	var pop := population()
	if pop and pop.traffic:
		pop.traffic.clear(true)    # fresh traffic pool, no pop-in of visible cars
	mission_started.emit(id)
	_show_briefing()
	for a: Dictionary in mission.get("setup", []):
		_run_action(a)
	_enter_step(0)
	return true


func _apply_cast() -> void:
	## Protagonist + partner (gta6/02 §4.1 per-mission cast).
	var p := player()
	var prot := String(mission.get("protagonist", ""))
	var comp := companion()
	var partner: Dictionary = mission.get("partner", {})
	var pid := String(partner.get("npc_id", ""))
	var role := String(partner.get("role", "TextOnly"))
	if prot != "":
		var look := _outfit(prot)
		if p.character_id != look:
			var other := p.character_id
			p.set_character(look)
			if comp and (other == "jason" or other.begins_with("lucia")):
				comp.set_character(_outfit("jason" if prot.begins_with("lucia") else "lucia"))
	if comp:
		var uses_comp := pid == "jason" or pid == "lucia"
		_set_companion_active(uses_comp)
		if uses_comp:
			comp.set_character(_outfit(pid))
			comp.mode = PartnerAI.Mode.GUNNER if role == "Gunner" else (PartnerAI.Mode.IDLE if role == "Idle" else PartnerAI.Mode.FOLLOW)
			comp.weapon = "smg"
			if role != "Idle" and comp.global_position.distance_to(p.global_position) > 64.0 and not comp.is_in_vehicle():
				comp.global_position = p.global_position + Vector2(-16, 10)
			tags["partner"] = comp


func _outfit(id: String) -> String:
	if id == "lucia" and String(vars.get_var("lucia_outfit", "")) == "prison":
		return "lucia_prison"
	return id


func _set_companion_active(on: bool) -> void:
	var comp := companion()
	if comp == null:
		return
	if not on and comp.is_in_vehicle():
		comp.leave_vehicle()
	comp.visible = on
	comp.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	if on:
		comp.mode = PartnerAI.Mode.FOLLOW


func _show_briefing() -> void:
	var hud := _hud()
	if hud and hud.has_method("show_briefing"):
		var b: Dictionary = mission.get("briefing", {})
		hud.call("show_briefing", String(b.get("speaker", mission.get("giver_name", ""))), String(b.get("portrait", mission.get("protagonist", ""))),
			String(mission.get("title", mission_id)), _text(b))


func abort_mission() -> void:
	## Stop without result (debug / force start of another mission).
	if state == State.IDLE:
		return
	_cleanup(false)
	state = State.IDLE
	mission = {}
	mission_id = ""


func _cleanup(success: bool) -> void:
	var p := player()
	var keep: Array = mission.get("keep_on_success", ["mission_car"]) if success else []
	for t: String in tags.keys():
		var n := tagged(t)
		if n == null or n == companion():
			continue
		if n is VehicleController:
			var v := n as VehicleController
			if v == p.current_vehicle or keep.has(t) or flags.get("adopted_" + t, false):
				v.mission_tag = ""
				if success:
					v.secure_after_delivery()   # delivered wreck must not burn out next to the player
				continue
		if n is PartnerAI and (n as PartnerAI).is_in_vehicle():
			(n as PartnerAI).leave_vehicle()
		n.queue_free()
	for n in spawned:
		if is_instance_valid(n) and n != p.current_vehicle and not (n is VehicleController and keep.has((n as VehicleController).mission_tag)):
			n.queue_free()
	spawned.clear()
	gang_nodes.clear()
	tags.clear()
	timer_left = -1.0
	hold_progress = 0.0
	nav_target = null
	nav_targets.clear()
	var pop := population()
	if pop:
		pop.busted_enabled = true
		pop.police_faction = "vcpd"
		pop.swat_at_three_stars = false
	var rb := roadblocks()
	if rb:
		rb.release(mission_id)
	for s in get_tree().get_nodes_in_group(SprayShop.GROUP):
		(s as SprayShop).cost_override = -1
		(s as SprayShop).refuse_text = ""
	var wm := wanted()
	if wm:
		wm.min_level = 0
		wm.lock_timer = 0.0
		wm.max_level = WantedManager.MAX_LEVEL
	var hud := _hud()
	if hud and hud.has_method("close_heist"):
		hud.call("close_heist")
	_set_world_paused(false)
	_set_companion_active(companion() != null)
	allow_switch = true
	var dn := DayNightCycle.find(get_tree())
	if dn:
		dn.unlock()


func _enter_step(index: int) -> void:
	var steps: Array = mission.get("steps", [])
	if index >= steps.size():
		_succeed()
		return
	step_index = index
	step = steps[index]
	_step_state = {"count": 0, "done": [], "hold": 0.0, "time": 0.0}
	hold_progress = 0.0
	state = State.ACTIVE
	if String(step.get("type", "")) == "kill_hostiles" and not bool(step.get("keep_kills", false)):
		kill_count = 0
	for a: Dictionary in step.get("on_start", []):
		_run_action(a)
	if String(step.get("type", "")) == "spray_vehicle" and step.has("cost_override"):
		for s in get_tree().get_nodes_in_group(SprayShop.GROUP):
			(s as SprayShop).cost_override = int(step["cost_override"])
	if String(step.get("type", "")) == "interact_hold" and step.has("targets") and int(step.get("pick_random", 0)) > 0:
		var pool: Array = (step["targets"] as Array).duplicate()
		var picks: Array = []
		for i in mini(int(step["pick_random"]), pool.size()):
			picks.append(pool.pop_at(_rng.randi_range(0, pool.size() - 1)))
		_step_state["targets"] = picks
		if bool(step.get("rest_are_decoys", false)):
			_step_state["decoys"] = pool
		if picks.size() > 0:
			flags["picked"] = String((picks[0] as Dictionary).get("id", ""))
	objective_text = _text(step)
	step_started.emit(mission_id, index, objective_text)
	if String(step.get("type", "")) == "branch":
		_do_branch()


func _step_index_by_id(id: String) -> int:
	var steps: Array = mission.get("steps", [])
	for i in steps.size():
		if String((steps[i] as Dictionary).get("id", "")) == id:
			return i
	return -1


func _do_branch() -> void:
	var key := String(step.get("var", ""))
	var value := str(vars.get_var(key, flags.get(key, "")))
	var cases: Dictionary = step.get("cases", {})
	var target := String(cases.get(value, step.get("default", "")))
	var idx := _step_index_by_id(target)
	if idx < 0:
		fail("branch: no step for %s=%s" % [key, value])
		return
	_enter_step(idx)


func complete_step() -> void:
	## Current objective done: on_complete actions, 1.5 s ObjectiveComplete card, next.
	if state != State.ACTIVE:
		return
	for a: Dictionary in step.get("on_complete", []):
		_run_action(a)
		if state != State.ACTIVE:
			return
	hold_progress = 0.0
	var ct := _text(step, "complete_text")
	if String(step.get("type", "")) == "spray_vehicle":
		for s in get_tree().get_nodes_in_group(SprayShop.GROUP):
			(s as SprayShop).cost_override = -1
	objective_completed.emit(mission_id, ct)
	if ct != "":
		hint(ct, OBJECTIVE_PAUSE)
	state = State.OBJECTIVE_COMPLETE
	_pause_timer = OBJECTIVE_PAUSE if ct != "" else 0.01


func _next_step() -> void:
	var nxt := String(step.get("next", ""))
	if nxt == "end":
		_succeed()
	elif nxt != "":
		_enter_step(_step_index_by_id(nxt))
	else:
		_enter_step(step_index + 1)


func debug_complete_step() -> void:
	## F2: force the current objective (also resolves the heist overlay as "perfect").
	if state == State.ACTIVE:
		var t := String(step.get("type", ""))
		if t == "heist_overlay":
			on_heist_finished({"outcome": "perfect", "bundles": 10})
			return
		if t == "interact_hold" or t == "robbery":
			_step_state["count"] = int(step.get("count", 1)) - 1
		complete_step()
	elif state == State.OBJECTIVE_COMPLETE:
		_pause_timer = 0.0


func fail(reason: String) -> void:
	if state == State.IDLE or state == State.SUCCESS or state == State.FAILED:
		return
	last_fail_reason = reason
	var id := mission_id
	_cleanup(false)
	state = State.FAILED
	_pause_timer = RESULT_TIME
	cooldowns[id] = float(mission.get("fail_retry_cooldown_sec", 10))
	last_result = {"id": id, "title": String(mission.get("title", id)), "success": false, "reason": reason}
	var hud := _hud()
	if hud and hud.has_method("show_result"):
		hud.call("show_result", last_result)
	mission_failed.emit(id, reason)


func compute_reward() -> Dictionary:
	var r: Dictionary = mission.get("reward", {})
	var out := {"base": int(r.get("base", 0)), "time": 0, "hp": 0, "cash": 0, "bonus": 0}
	if timer_left > 0.0:
		out["time"] = int(r.get("per_second_left", 0)) * int(floorf(timer_left))
	var vt := String(r.get("vehicle_tag", "mission_car"))
	var v := tagged_vehicle(vt)
	if v and int(r.get("vehicle_hp_bonus_max", 0)) > 0:
		out["hp"] = int(roundf(v.get_health_ratio() * float(r["vehicle_hp_bonus_max"])))
	if bool(r.get("cash_bag", false)):
		out["cash"] = cash_bag
	if r.has("per_var"):
		var pv: Dictionary = r["per_var"]
		var n := int(vars.get_var(String(pv["key"]), 0))
		out["base"] = int(pv.get("mult", 0)) * n
		if pv.has("max") and n >= int(pv["max"]):
			out["bonus"] = int(pv.get("max_bonus", 0))
	if r.has("by_var"):
		var bv: Dictionary = r["by_var"]
		out["base"] = int((bv["values"] as Dictionary).get(str(vars.get_var(String(bv["key"]), "")), out["base"]))
	out["total"] = int(out["base"]) + int(out["time"]) + int(out["hp"]) + int(out["cash"]) + int(out["bonus"])
	return out


func _succeed() -> void:
	var id := mission_id
	var reward := compute_reward()
	last_reward = int(reward["total"])
	player().add_money(last_reward)
	vars.mark_done(id)
	vars.money = player().money
	for a: Dictionary in mission.get("on_success", []):
		_run_action(a)
	var text := String(mission.get("success_text", "任务完成"))
	if mission.has("success_text_by_var"):
		var sv: Dictionary = mission["success_text_by_var"]
		text = String((sv["values"] as Dictionary).get(str(vars.get_var(String(sv["key"]), "")), text))
	text = text.replace("{towers}", str(int(vars.get_var("heist_towers", 0))))
	last_result = {"id": id, "title": String(mission.get("title", id)), "success": true, "reward": reward, "text": text, "time": elapsed}
	_cleanup(true)
	state = State.SUCCESS
	_pause_timer = RESULT_TIME
	cooldowns[id] = float(mission.get("replay_cooldown_sec", 60))
	vars.save()
	var hud := _hud()
	if hud and hud.has_method("show_result"):
		hud.call("show_result", last_result)
	mission_succeeded.emit(id, last_reward)
	for c: Variant in mission.get("story_cards_after", []):
		request_story_card(String(c))


func retry_last() -> bool:
	if state != State.FAILED or _last_mission_id == "":
		return false
	state = State.IDLE
	cooldowns[_last_mission_id] = 0.0
	var m := get_mission(_last_mission_id)
	var pos: Variant = resolve_pos(m.get("trigger", {}))
	var p := player()
	if pos != null:
		if p.is_driving():
			p.force_exit()
		game.call("place_player_safely", Vector2(pos))
	wanted().clear()
	return start_mission(_last_mission_id, true)


func request_story_card(card_id: String) -> void:
	story_card_requested.emit(card_id)
	var hud := _hud()
	if hud and hud.has_method("show_story_card"):
		hud.call("show_story_card", card_id)


# ================================================================ game events
func on_player_wasted() -> void:
	if state == State.ACTIVE or state == State.OBJECTIVE_COMPLETE:
		# the mission car blowing up with the player inside reports the car, not WASTED
		if state == State.ACTIVE and _check_fail_conditions(0.0):
			return
		fail("你倒下了")


func on_player_busted() -> void:
	if state == State.ACTIVE or state == State.OBJECTIVE_COMPLETE:
		fail("你被铐上了")


func on_vehicle_sprayed(v: VehicleController, _shop: SprayShop) -> void:
	if state != State.ACTIVE or String(step.get("type", "")) != "spray_vehicle":
		return
	var want := tagged_vehicle(String(step.get("vehicle_tag", "any")))
	if want == null or v == want:
		complete_step()


func on_heist_finished(result: Dictionary) -> void:
	_overlay_result = result
	vars.set_var("heist_outcome", String(result.get("outcome", "emergency")))
	vars.set_var("heist_bundles", int(result.get("bundles", 0)))
	_set_world_paused(false)
	var hud := _hud()
	if hud and hud.has_method("close_heist"):
		hud.call("close_heist")
	if state == State.ACTIVE and String(step.get("type", "")) == "heist_overlay":
		complete_step()


# ================================================================ tick
func _physics_process(delta: float) -> void:
	if game == null:
		return
	for id: String in cooldowns.keys():
		cooldowns[id] = maxf(0.0, float(cooldowns[id]) - delta)
	_hint_timer = maxf(0.0, _hint_timer - delta)
	if _hint_timer <= 0.0:
		hint_text = ""
	match state:
		State.IDLE:
			_update_givers()
		State.ACTIVE:
			_tick_active(delta)
		State.OBJECTIVE_COMPLETE:
			_tick_timer(delta)
			_pause_timer -= delta
			if _pause_timer <= 0.0:
				_next_step()
		State.SUCCESS, State.FAILED:
			_pause_timer -= delta
			if state == State.FAILED and Input.is_action_just_pressed("confirm"):
				retry_last()
			elif _pause_timer <= 0.0:
				state = State.IDLE
				mission = {}
				mission_id = ""
	_update_markers()


func _update_givers() -> void:
	if not auto_start_enabled:
		return
	var p := player()
	for g in givers:
		var id := giver_mission(g)
		if id == "" or float(cooldowns.get(id, 0.0)) > 0.0:
			continue
		var t: Dictionary = missions[id].get("trigger", {})
		if p.get_focus_body().global_position.distance_to(g["position"]) > float(g["radius"]):
			continue
		if bool(t.get("requires_on_foot", false)) and p.is_driving():
			hint("步行进入任务点")
			continue
		if bool(t.get("requires_wanted_clear", true)) and wanted().level > 0:
			hint("先甩掉警察再接任务")
			continue
		start_mission(id)
		return
	# locked-giver hint ("先装好基站")
	for g in givers:
		if p.get_focus_body().global_position.distance_to(g["position"]) <= float(g["radius"]) and giver_mission(g) == "":
			for id: String in g["missions"]:
				if not vars.is_done(id):
					hint(lock_reason(id))
					break


func _update_markers() -> void:
	for g in givers:
		var mk := g.get("marker") as WorldMarker
		if mk and is_instance_valid(mk):
			var id := giver_mission(g)
			mk.visible = state == State.IDLE and id != "" and float(cooldowns.get(id, 0.0)) <= 0.0


func _tick_timer(delta: float) -> void:
	if timer_left > 0.0:
		timer_left = maxf(0.0, timer_left - delta)
		if timer_left <= 0.0:
			_on_timer_zero()


func _on_timer_zero() -> void:
	if state != State.ACTIVE and state != State.OBJECTIVE_COMPLETE:
		return
	var t := String(step.get("type", ""))
	if bool(step.get("timeout_completes", false)) and state == State.ACTIVE:
		complete_step()
		return
	if t == "heist_overlay":
		var hud := _hud()
		if hud and hud.has_method("heist_timeout"):
			hud.call("heist_timeout")
		return
	if (mission.get("fail_conditions", []) as Array).has("timer_zero"):
		fail("超时")


func _tick_active(delta: float) -> void:
	elapsed += delta
	_tick_timer(delta)
	if state != State.ACTIVE:
		return
	_step_state["time"] = float(_step_state["time"]) + delta
	if _check_fail_conditions(delta):
		return
	nav_target = null
	nav_targets.clear()
	match String(step.get("type", "")):
		"enter_vehicle": _st_enter_vehicle()
		"leave_zone": _st_leave_zone()
		"reach_zone": _st_reach_zone()
		"interact_hold": _st_interact_hold(delta)
		"robbery": _st_robbery(delta)
		"spray_vehicle": _st_spray()
		"lose_wanted": _st_lose_wanted()
		"lose_gang": _st_lose_gang(delta)
		"swap_vehicle": _st_swap_vehicle()
		"reach_npc": _st_reach_npc()
		"force_stop": _st_force_stop()
		"heist_overlay": pass
		"kill_hostiles": _st_kill_hostiles()
		"wait":
			if float(_step_state["time"]) >= float(step.get("seconds", 1.0)):
				complete_step()


func _check_fail_conditions(delta: float) -> bool:
	for fc: Variant in mission.get("fail_conditions", []):
		var fcs := String(fc)
		if fcs.contains("@"):
			# "cond@s5a,s5b": only while one of those steps runs
			var scope := fcs.get_slice("@", 1).split(",")
			fcs = fcs.get_slice("@", 0)
			if not scope.has(String(step.get("id", ""))):
				continue
		var parts := fcs.split(":")
		match parts[0]:
			"vehicle_destroyed":
				var v := tagged(parts[1]) as VehicleController
				if tags.has(parts[1]) and (v == null or v.is_destroyed()):
					fail("任务车被毁")
					return true
			"vehicle_abandoned":
				var v2 := tagged(parts[1]) as VehicleController
				if v2 == null or not flags.get("entered_" + parts[1], false):
					continue
				var limit := float(parts[2]) if parts.size() > 2 else 15.0
				var t := float(_abandon.get(parts[1], 0.0))
				t = 0.0 if player().current_vehicle == v2 else t + delta
				_abandon[parts[1]] = t
				if t >= limit:
					fail("弃车太久")
					return true
				if t > 0.5:
					hint("回到车上！(%d)" % int(ceilf(limit - t)), 0.3)
			"tag_destroyed_any":
				var ok := false
				for tag in parts.slice(1):
					var v3 := tagged(tag) as VehicleController
					ok = ok or (v3 != null and not v3.is_destroyed())
				if not ok and flags.get("escape_ready", false):
					fail("撤离车被毁")
					return true
	return false


# ---------------------------------------------------------------- step evaluators
func _player_vehicle_ok(tag: String) -> bool:
	var p := player()
	if tag == "":
		return true
	if tag == "on_foot":
		return not p.is_driving()
	if tag == "any_vehicle" or tag == "any":
		return p.is_driving()
	return p.is_driving() and p.current_vehicle == tagged(tag)


func _st_enter_vehicle() -> void:
	var tag := String(step.get("vehicle_tag", "any"))
	var v := tagged_vehicle(tag) if tag != "any" else null
	if v:
		nav_target = v.global_position
	if _player_vehicle_ok(tag):
		flags["entered_" + tag] = true
		complete_step()


func _st_leave_zone() -> void:
	var r := resolve_rect(step.get("target", {}))
	var tag := String(step.get("vehicle_tag", ""))
	if not _player_vehicle_ok(tag):
		var v := tagged(tag) as Node2D
		if v:
			nav_target = v.global_position
		return
	flags["entered_" + tag] = true
	if not r.has_point(player().get_focus_body().global_position):
		complete_step()


func _st_reach_zone() -> void:
	var target: Dictionary = step.get("target", {})
	var r := resolve_rect(target)
	nav_target = r.get_center()
	var tag := String(step.get("require_vehicle_tag", step.get("vehicle_tag", "")))
	var p := player()
	var body := p.get_focus_body()
	if tag != "" and tag != "any_vehicle" and tag != "on_foot" and not _player_vehicle_ok(tag):
		var v := tagged(tag) as Node2D
		if v and is_instance_valid(v):
			nav_target = v.global_position
			if r.has_point(body.global_position):
				hint("开着任务车过来！", 0.5)
		return
	if not r.has_point(body.global_position):
		return
	if not _player_vehicle_ok(tag):
		hint("步行进去" if tag == "on_foot" else "得开车进来", 0.5)
		return
	if step.has("fail_if_wanted") and wanted().level > 0:
		fail(String(step["fail_if_wanted"]))
		return
	if bool(step.get("require_wanted_clear", false)) and wanted().level > 0:
		hint("条子还跟着呢！先甩掉他们", 0.5)
		return
	for f: Variant in step.get("require_flags", []):
		if not flags.get(String(f), false):
			hint(String(step.get("flags_hint", "还差一步")), 0.5)
			return
	if bool(step.get("require_no_gang", false)) and _gang_near(GANG_LOSE_DISTANCE):
		hint("帮派的人还跟着！", 0.5)
		return
	if step.has("stop_speed") and p.is_driving() and p.current_vehicle.get_speed() >= float(step["stop_speed"]):
		hint("停稳车", 0.3)
		return
	complete_step()


func _hold_targets() -> Array:
	if _step_state.has("targets"):
		return _step_state["targets"]
	return step.get("targets", [step.get("target", {})])


func _hold_meter(delta: float, active: bool, hold_sec: float) -> bool:
	## Hold `interact`: progress up; released -> back at 2x speed (gta6/03 §0.2).
	var h := float(_step_state["hold"])
	if active and Input.is_action_pressed("interact"):
		h += delta
	elif active and bool(_step_state.get("auto_hold", false)):
		h += delta
	else:
		h = maxf(0.0, h - delta * 2.0)
	_step_state["hold"] = h
	hold_progress = clampf(h / maxf(0.01, hold_sec), 0.0, 1.0)
	if h >= hold_sec:
		_step_state["hold"] = 0.0
		hold_progress = 0.0
		return true
	return false


func set_auto_hold(on: bool) -> void:
	## Tests / headless: treat `interact` as held while in range.
	_step_state["auto_hold"] = on


func _st_interact_hold(delta: float) -> void:
	var p := player()
	var radius := float(step.get("radius_px", 16))
	var hold_sec := float(step.get("hold_sec", 2.0))
	var total := int(step.get("count", 1))
	var done: Array = _step_state["done"]
	var near_id := ""
	var near_d := INF
	var decoys: Array = (_step_state.get("decoys", []) as Array) + (step.get("decoys", []) as Array)
	var decoy_text := {}
	for t: Dictionary in decoys:
		decoy_text[String(t.get("id", ""))] = String(t.get("text", step.get("decoy_text", "空的")))
	for t: Dictionary in _hold_targets() + decoys:
		var id := String(t.get("id", t.get("point_id", str(t.get("tile", "")))))
		if done.has(id):
			continue
		var pos: Variant = resolve_pos(t)
		if pos == null:
			continue
		nav_targets.append(pos)
		var dd := p.global_position.distance_to(pos)
		if not p.is_driving() and dd <= radius and dd < near_d:
			near_id = id
			near_d = dd
	if nav_targets.size() > 0 and not bool(step.get("hide_nav", false)):
		nav_target = nav_targets[0]
	hold_label = String(step.get("hold_label", "按住 E"))
	var active := near_id != ""
	if active and step.has("seen_crime") and _police_near(p.global_position, 200.0):
		if not _step_state.get("seen_reported", false):
			_step_state["seen_reported"] = true
			wanted().report_crime(String(step["seen_crime"]))
	if _hold_meter(delta, active, hold_sec):
		done.append(near_id)
		if decoy_text.has(near_id):
			hint(String(decoy_text[near_id]))
			return
		_step_state["count"] = int(_step_state["count"]) + 1
		_step_state["seen_reported"] = false
		flags["last_hold"] = near_id
		for a: Dictionary in step.get("on_each", []):
			_run_action(a)
		objective_text = _text(step)
		if int(_step_state["count"]) >= total:
			complete_step()
		elif step.has("each_text"):
			hint(_text(step, "each_text"))


func _police_near(pos: Vector2, dist: float) -> bool:
	for node in get_tree().get_nodes_in_group(VehicleController.GROUP):
		var v := node as VehicleController
		if v.is_police and not v.is_destroyed() and v.global_position.distance_to(pos) < dist and Combat.has_line_of_sight(v.get_world_2d(), v.global_position, pos):
			return true
	for node in get_tree().get_nodes_in_group(HostileNPC.GROUP):
		var h := node as HostileNPC
		if h.is_police() and not h.is_down() and h.global_position.distance_to(pos) < dist:
			return true
	return false


func _st_robbery(delta: float) -> void:
	## M3: hold 4 s within 16 px of a RobberyTarget with the getaway car within 64 px.
	var p := player()
	var c := city()
	var total := int(step.get("count", 3))
	var done: Array = _step_state["done"]
	var kind := String(step.get("target_type", "fleeca"))
	var car := tagged_vehicle(String(step.get("vehicle_tag", "mission_car")))
	var near_id := ""
	var targets: Array = []
	if step.has("targets"):
		# inline targets (gta6/05 D8: shops without a RobberyTarget entity)
		for tg: Dictionary in step["targets"]:
			targets.append({"fields": {"target_id": String(tg.get("id", "")), "type": kind}, "position": resolve_pos(tg)})
	else:
		targets = c.get_entities("RobberyTarget")
	for e: Dictionary in targets:
		var id := String(e["fields"].get("target_id", ""))
		if String(e["fields"].get("type", "")) != kind or done.has(id) or e["position"] == null:
			continue
		var pos: Vector2 = e["position"]
		nav_targets.append(pos)
		if not p.is_driving() and p.global_position.distance_to(pos) <= float(step.get("radius_px", 16)):
			near_id = id
	if nav_targets.size() > 0:
		var best := nav_targets[0]
		for t in nav_targets:
			if t.distance_to(p.global_position) < best.distance_to(p.global_position):
				best = t
		nav_target = best
	hold_label = "抢劫中"
	var active := near_id != ""
	if active and car and car.global_position.distance_to(p.global_position) > float(step.get("car_within_px", 64)):
		hint("把车停近一点（64 px 内）", 0.4)
		active = false
	if active and police_sees_player():
		_step_state["seen_t"] = float(_step_state.get("seen_t", 0.0)) + delta
		if float(_step_state["seen_t"]) >= 1.0:
			_step_state["seen_t"] = 0.0
			wanted().report_crime("robbery_seen")
	if _hold_meter(delta, active, float(step.get("hold_sec", 4.0))):
		done.append(near_id)
		var n := int(_step_state["count"]) + 1
		_step_state["count"] = n
		cash_bag += int(step.get("cash_each", 1500))
		var floors: Array = step.get("star_floors", [1, 2, 3])
		wanted().raise_to(int(floors[mini(n, floors.size()) - 1]))
		hint("+$%d  %s %d/%d" % [int(step.get("cash_each", 1500)), String(step.get("count_label", "阳光带")), n, total])
		var on_n: Dictionary = step.get("on_count", {})
		for a: Dictionary in on_n.get(str(n), []):
			_run_action(a)
		objective_text = _text(step)
		if n >= total:
			complete_step()


func _st_spray() -> void:
	var v := tagged_vehicle(String(step.get("vehicle_tag", "any")))
	var best: Variant = null
	for s in get_tree().get_nodes_in_group(SprayShop.GROUP):
		var sh := s as SprayShop
		if sh.refuse_text == "":
			nav_targets.append(sh.global_position)
			if best == null or sh.global_position.distance_to(player().get_focus_body().global_position) < Vector2(best).distance_to(player().get_focus_body().global_position):
				best = sh.global_position
	nav_target = best
	if v and v.sprayed and bool(step.get("accept_sprayed", false)):
		complete_step()


func _st_lose_wanted() -> void:
	if wanted().level == 0 and float(_step_state["time"]) > 0.2:
		complete_step()
		return
	if step.has("timeout") and float(_step_state["time"]) >= float(step["timeout"]):
		fail(String(step.get("timeout_text", "没能甩掉警察")))


func _gang_near(dist: float, vehicles_only: bool = true) -> bool:
	## gta6/03 §0.2 lose_gang: every hostile gang *vehicle* > 480 px away (or destroyed).
	var focus := player().get_focus_body().global_position
	for n in gang_nodes:
		if not is_instance_valid(n):
			continue
		if vehicles_only and not (n is VehicleController):
			continue
		if n is VehicleController and ((n as VehicleController).is_destroyed()):
			continue
		if n is HostileNPC and (n as HostileNPC).is_down():
			continue
		if (n as Node2D).global_position.distance_to(focus) <= dist:
			return true
	return false


func gang_heat() -> int:
	## HUD skull counter: alerted gang members + live gang cars.
	var n := 0
	for g in gang_nodes:
		if not is_instance_valid(g):
			continue
		if g is VehicleController and not (g as VehicleController).is_destroyed():
			n += 1
		elif g is HostileNPC and not (g as HostileNPC).is_down() and (g as HostileNPC).state == HostileNPC.State.ALERT:
			n += 1
	return n


func _st_lose_gang(delta: float) -> void:
	if _gang_near(GANG_LOSE_DISTANCE):
		_step_state["clear_t"] = 0.0
	else:
		_step_state["clear_t"] = float(_step_state.get("clear_t", 0.0)) + delta
		if float(_step_state["clear_t"]) >= GANG_LOSE_TIME:
			for g in gang_nodes:
				if is_instance_valid(g) and g is VehicleController:
					var brain := g.get_node_or_null("PoliceAI") as PoliceAI
					if brain:
						brain.force_chase = false
			complete_step()


func _st_swap_vehicle() -> void:
	var tag := String(step.get("vehicle_tag", ""))
	var v := tagged_vehicle(tag)
	if v:
		nav_target = v.global_position
	if not _player_vehicle_ok(tag):
		return
	if police_sees_player():
		hint(String(step.get("seen_text", "被看见了，先甩开！")), 0.5)
		return
	flags["entered_" + tag] = true
	if bool(step.get("clears_wanted", true)):
		wanted().clear()
	complete_step()


func _st_kill_hostiles() -> void:
	var need := int(step.get("count", 1))
	objective_text = "%s  %d/%d" % [_text(step), mini(kill_count, need), need]
	for n in spawned:
		if is_instance_valid(n) and n is HostileNPC and not (n as HostileNPC).is_down():
			nav_targets.append((n as Node2D).global_position)
	if not nav_targets.is_empty():
		var p := player().get_focus_body().global_position
		var best := nav_targets[0]
		for t in nav_targets:
			if t.distance_to(p) < best.distance_to(p):
				best = t
		nav_target = best
	if kill_count >= need:
		complete_step()


func on_hostile_died(_h: HostileNPC) -> void:
	if state == State.ACTIVE or state == State.OBJECTIVE_COMPLETE:
		kill_count += 1


func _st_reach_npc() -> void:
	var n := tagged(String(step.get("npc_tag", "partner"))) as Node2D
	if n == null:
		return
	nav_target = n.global_position
	if player().get_focus_body().global_position.distance_to(n.global_position) <= float(step.get("radius_px", 24)):
		complete_step()


func _st_force_stop() -> void:
	var v := tagged(String(step.get("vehicle_tag", ""))) as VehicleController
	if v == null:
		return
	nav_target = v.global_position
	var brain := v.get_node_or_null("PursuitTarget") as PursuitTarget
	if v.is_destroyed() or (brain and brain.stopped):
		complete_step()


# ================================================================ actions
func needs_gun(m: Dictionary) -> bool:
	## Missions with shooters / weapons / an explicit ensure_weapon (gta6/05 Q5-2 anti soft-lock).
	if bool(m.get("ensure_weapon", false)):
		return true
	var text := JSON.stringify(m)
	return text.contains("\"ensure_weapon\"") or text.contains("\"shooter") or text.contains("\"weapon\"") or text.contains("\"spawn_hostiles\"") or text.contains("\"spawn_wave\"")


func ensure_weapon(amount: int = 34) -> bool:
	## Give a pistol + `amount` rounds when the player has no usable gun. Returns true if given.
	var p := player()
	if p == null or p.weapons.has_any_gun():
		return false
	p.weapons.give("pistol", amount)
	p.weapons.select_id("pistol")
	hint("任务保底：发放手枪 +%d 发" % amount, 2.5)
	return true


func ensure_weapon_if_needed() -> bool:
	if mission.is_empty() or not needs_gun(mission):
		return false
	return ensure_weapon()


func run_actions(list: Array) -> void:
	for a: Dictionary in list:
		_run_action(a)


func _run_action(a: Dictionary) -> void:
	var c := city()
	var p := player()
	var wm := wanted()
	match String(a.get("action", "")):
		"set_min_wanted":
			wm.raise_to(int(a.get("stars", 1)))
		"lock_wanted":
			wm.lock_level(int(a.get("stars", 3)), float(a.get("seconds", 20)))
		"clear_wanted":
			wm.clear()
		"force_police_spawn":
			_force_police(a)
		"activate_parked_police":
			var r := resolve_rect(a)
			for node in get_tree().get_nodes_in_group(VehicleController.GROUP):
				var v := node as VehicleController
				if v.is_police and v.driver_mode == VehicleController.DriverMode.NONE and r.has_point(v.global_position) and v.mission_tag != "roadblock":
					var brain := PoliceAI.new()
					brain.name = "PoliceAI"
					v.add_child(brain)
					population().police_cars.append(v)
		"start_timer":
			var secs := float(a.get("seconds", 60))
			if a.has("seconds_per_var"):
				secs = float(a.get("seconds_per", 60)) * float(vars.get_var(String(a["seconds_per_var"]), 0))
			timer_left = secs
		"stop_timer":
			timer_left = -1.0
		"spawn_vehicle":
			_spawn_vehicle(a)
		"spawn_npc":
			_spawn_npc(a)
		"spawn_hostiles":
			for t: Variant in a.get("tiles", []):
				var h := _make_hostile(a, c.tile_center(t))
				if bool(a.get("gang", true)):
					gang_nodes.append(h)
		"spawn_chase":
			_spawn_chase(a)
		"spawn_surround":
			_spawn_surround(a)
		"spawn_wave":
			var ws := WaveSpawner.new()
			ws.manager = self
			ws.waves = a.get("waves", [])
			game.add_child(ws)
			spawned.append(ws)
		"set_busted_enabled":
			population().busted_enabled = bool(a.get("value", true))
		"set_police_faction":
			population().police_faction = String(a.get("faction", "vcpd"))
		"swat_at_three_stars":
			population().swat_at_three_stars = bool(a.get("value", true))
		"spray_shop_refuse":
			for s in get_tree().get_nodes_in_group(SprayShop.GROUP):
				if (s as SprayShop).shop_id == String(a.get("shop_id", "")):
					(s as SprayShop).refuse_text = String(a.get("text", "今天不接！"))
		"spawn_spray_shop":
			var r2 := resolve_rect(a)
			var shop := SprayShop.new()
			shop.shop_id = String(a.get("shop_id", "SPRAY"))
			shop.size = r2.size
			shop.position = r2.get_center()
			shop.cost = int(a.get("cost", 100))
			game.call("add_spray_shop", shop)
		"activate_roadblocks":
			roadblocks().activate(a.get("ids", []), mission_id)
		"release_roadblocks":
			roadblocks().release(mission_id)
		"set_var":
			vars.set_var(String(a["key"]), a.get("value", 0))
		"set_var_max":
			vars.set_var(String(a["key"]), maxi(int(vars.get_var(String(a["key"]), 0)), int(flags.get(String(a.get("from_flag", "")), a.get("value", 0)))))
		"add_var":
			vars.add_var(String(a["key"]), float(a.get("value", 1)))
		"add_flag_count":
			flags[String(a["key"])] = int(flags.get(String(a["key"]), 0)) + int(a.get("value", 1))
		"set_flag":
			flags[String(a["key"])] = a.get("value", true)
		"story_card":
			request_story_card(String(a.get("card_id", "")))
		"secure_vehicle":
			# hand-over: stop a burning delivery car's fire countdown (M4 fix)
			var sv := tagged_vehicle(String(a.get("tag", "mission_car")))
			if sv:
				sv.secure_after_delivery(float(a.get("seconds", 4.0)))
		"notify":
			hint(_text(a), float(a.get("seconds", 2.5)))
		"set_protagonist":
			p.set_character(_outfit(String(a.get("id", "jason"))))
		"partner_board":
			for bt: Variant in a.get("tags", [a.get("tag", "partner")]):
				var pa := tagged(String(bt)) as PartnerAI
				if pa and p.is_driving():
					if pa.is_in_vehicle() and pa.vehicle != p.current_vehicle:
						pa.leave_vehicle()
					pa.board(p.current_vehicle)
		"set_partner_mode":
			var pb := tagged(String(a.get("tag", "partner"))) as PartnerAI
			if pb:
				pb.mode = _mode_of(String(a.get("mode", "Follow")))
				if a.has("weapon"):
					pb.weapon = String(a["weapon"])
		"place_partner":
			var pc := tagged(String(a.get("tag", "partner"))) as PartnerAI
			var pp: Variant = resolve_pos(a)
			if pc and pp != null:
				if pc.is_in_vehicle():
					pc.leave_vehicle()
				pc.global_position = pp
		"give_armor":
			if p.health < float(a.get("if_hp_below", 1000)):
				p.armor = maxf(p.armor, float(a.get("amount", 50)))
		"vehicle_drive_away":
			var dv := tagged_vehicle(String(a.get("tag", "")))
			if dv:
				var runner := PursuitTarget.new()
				runner.name = "PursuitTarget"
				runner.despawn_distance = 600.0
				dv.add_child(runner)
				tags.erase(String(a.get("tag", "")))
				spawned.append(dv)
		"make_fleeing":
			# D5 / D8: tagged car flees along the road graph until rammed to a halt (force_stop)
			var fv := tagged_vehicle(String(a.get("tag", "")))
			if fv and fv.get_node_or_null("PursuitTarget") == null:
				var flee := PursuitTarget.new()
				flee.name = "PursuitTarget"
				flee.cruise_throttle = float(a.get("throttle", 0.85))
				fv.faction = String(a.get("faction", "suspect"))
				fv.add_child(flee)
		"open_heist":
			_set_world_paused(true)
			var hud := _hud()
			if hud and hud.has_method("open_heist"):
				hud.call("open_heist", self, int(vars.get_var("heist_towers", 0)))
		"remove_tag":
			var rn := tagged(String(a.get("tag", "")))
			if rn and rn != p.current_vehicle:
				rn.queue_free()
			tags.erase(String(a.get("tag", "")))
		"teleport_player":
			var tp: Variant = resolve_pos(a)
			if tp != null:
				if p.is_driving():
					p.force_exit()
				p.global_position = tp
		"add_cash":
			cash_bag += int(a.get("amount", 0))
		"tag_player_vehicle":
			if p.is_driving():
				tags[String(a.get("tag", "mission_car"))] = p.current_vehicle
				flags["adopted_" + String(a.get("tag", "mission_car"))] = true
				p.current_vehicle.mission_tag = String(a.get("tag", "mission_car"))
		"fail_if_var_below":
			if float(vars.get_var(String(a["key"]), 0)) < float(a.get("value", 1)):
				fail(String(a.get("text", "条件不足")))
		"ensure_weapon":
			ensure_weapon(int(a.get("amount", 34)))
		"give_weapon":
			var gp := player()
			if gp:
				gp.weapons.give(String(a.get("id", "smg")), int(a.get("amount", 90)))
				if bool(a.get("select", true)):
					gp.weapons.select_id(String(a.get("id", "smg")))
		"alert_hostiles":
			for n in spawned:
				if is_instance_valid(n) and n is HostileNPC:
					(n as HostileNPC).alert()
		_:
			push_warning("unknown mission action %s" % String(a.get("action", "")))


func _mode_of(s: String) -> PartnerAI.Mode:
	match s:
		"Gunner": return PartnerAI.Mode.GUNNER
		"Idle": return PartnerAI.Mode.IDLE
	return PartnerAI.Mode.FOLLOW


func _set_world_paused(on: bool) -> void:
	## Heist overlay: street AI, population and wanted decay stop (gta6/03 M10 QA).
	var mode := Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	for key in ["actors", "population", "wanted", "roadblocks"]:
		var n := game.get(key) as Node
		if n:
			n.process_mode = mode


func _force_police(a: Dictionary) -> void:
	var pop := population()
	var c := city()
	var focus := player().get_focus_body().global_position
	var count := int(a.get("count", 1))
	var points: Array = a.get("points", [])
	for i in count:
		var pos: Variant = null
		if i < points.size():
			pos = resolve_pos({"point_id": points[i]} if typeof(points[i]) == TYPE_STRING else {"tile": points[i]})
		if pos == null:
			var dist := float(a.get("distance", 400))
			var best_d := INF
			for attempt in 120:
				var cell := c.random_cell_of(CityMap.Cell.ROAD, _rng)
				var wp := c.cell_to_world(cell)
				var d := absf(wp.distance_to(focus) - dist)
				if d < best_d and pop._is_spawn_free(wp):
					best_d = d
					pos = wp
		if pos != null:
			var car := pop.spawn_police(pos, String(a.get("vehicle_id", "cruiser")), String(a.get("faction", "")))
			if car:
				spawned.append(car)


func _spawn_vehicle(a: Dictionary) -> VehicleController:
	var c := city()
	var e: Dictionary = {}
	if a.has("point_id"):
		e = c.find_entity("CarSpawn", "point_id", String(a["point_id"])).duplicate(true)
	if e.is_empty() and bool(a.get("at_last_hold", false)):
		for t: Dictionary in _hold_targets():
			if String(t.get("id", "")) == String(flags.get("last_hold", "")) and t.has("car_tile"):
				e = {"type": "CarSpawn", "position": c.nearest_passable(c.tile_center(t["car_tile"]), true), "fields": {"angle_deg": float(t.get("car_angle", 0))}}
	if e.is_empty():
		var pos: Variant = resolve_pos(a)
		if pos == null:
			push_warning("spawn_vehicle: no position for %s" % str(a))
			return null
		e = {"type": "CarSpawn", "position": pos, "fields": {}}
	var f: Dictionary = e["fields"]
	for k in ["vehicle_id", "color_variant", "angle_deg", "color"]:
		if a.has(k):
			f[k] = a[k]
	if a.has("angle_deg"):
		f["angle_deg"] = a["angle_deg"]
	elif a.has("point_id") and not f.has("angle_deg"):
		f["angle_deg"] = c.get_point_angle(String(a["point_id"]))
	var v: VehicleController = game.call("spawn_vehicle", e, String(a.get("art_variant", "")))
	var tag := String(a.get("tag", "mission_car"))
	v.mission_tag = tag
	tags[tag] = v
	return v


func _spawn_npc(a: Dictionary) -> Node:
	var pos: Variant = resolve_pos(a)
	if pos == null:
		pos = player().global_position + Vector2(20, 0)
	var role := String(a.get("role", "Follow"))
	var faction := String(a.get("faction", "ally"))
	var tag := String(a.get("tag", a.get("npc_id", "npc")))
	if faction == "ally" or faction == "crew":
		var pa := PartnerAI.new()
		pa.character_id = String(a.get("npc_id", "raul"))
		pa.mode = _mode_of(role)
		pa.weapon = String(a.get("weapon", "pistol"))
		pa.tag = tag
		pa.position = pos
		(game.get("actors") as Node).add_child(pa)
		if bool(a.get("board", false)) and player().is_driving():
			pa.board(player().current_vehicle)
		tags[tag] = pa
		return pa
	var h := _make_hostile(a, pos)
	tags[tag] = h
	return h


func _make_hostile(a: Dictionary, pos: Vector2) -> HostileNPC:
	var h := HostileNPC.new()
	h.faction = String(a.get("faction", "gang_salton"))
	h.weapon = String(a.get("weapon", "pistol"))
	h.max_hp = float(a.get("hp", 60))
	h.vision_deg = float(a.get("vision_deg", 90))
	h.vision_range = float(a.get("vision_range", 160))
	h.start_alert = bool(a.get("start_alert", false))
	h.rotation = deg_to_rad(float(a.get("angle_deg", _rng.randf_range(0, 360))))
	h.position = pos
	h.alerted.connect(_on_hostile_alerted)
	h.died.connect(on_hostile_died)
	(game.get("actors") as Node).add_child(h)
	spawned.append(h)
	return h


func _on_hostile_alerted(h: HostileNPC) -> void:
	if not h.is_police():
		flags["gang_alerted"] = true
	# one alerted member alerts the whole crew
	for n in spawned:
		if is_instance_valid(n) and n is HostileNPC and (n as HostileNPC).faction == h.faction and (n as Node2D).global_position.distance_to(h.global_position) < 200.0:
			(n as HostileNPC).alert()


func spawn_chase_car(pos: Vector2, a: Dictionary) -> VehicleController:
	var car := VehicleFactory.create(String(a.get("vehicle_id", "compact")), int(a.get("color_variant", 4)))
	car.faction = String(a.get("faction", "gang_salton"))
	car.position = pos
	car.rotation = (player().get_focus_body().global_position - pos).angle()
	var brain := PoliceAI.new()
	brain.name = "PoliceAI"
	brain.faction = car.faction
	brain.force_chase = true
	brain.shooter_weapon = String(a.get("shooter_weapon", "pistol"))
	brain.max_speed = float(a.get("max_speed", 0))
	car.add_child(brain)
	(game.get("actors") as Node).add_child(car)
	(game as Node).call("_wire_vehicle", car)
	spawned.append(car)
	gang_nodes.append(car)
	return car


func _spawn_chase(a: Dictionary) -> void:
	var count := int(a.get("count", 1))
	if a.has("count_if_flag"):
		var cf: Dictionary = a["count_if_flag"]
		if flags.get(String(cf["flag"]), false):
			count = int(cf["count"])
	var from: Array = a.get("from", [])
	for i in count:
		var pos: Variant = null
		if from.size() > 0:
			var f: Variant = from[i % from.size()]
			pos = resolve_pos({"point_id": f} if typeof(f) == TYPE_STRING else {"tile": f})
		if pos == null:
			pos = player().get_focus_body().global_position + Vector2(200, 0).rotated(_rng.randf() * TAU)
		spawn_chase_car(pos, a)


func _spawn_surround(a: Dictionary) -> void:
	## M8: corrupt task-force cruisers on the given points + foot officers next to them.
	var pop := population()
	var foot := int(a.get("foot_per_car", 1))
	var faction := String(a.get("faction", "vcpd_corrupt"))
	for pid: Variant in a.get("points", []):
		var pos: Variant = resolve_pos({"point_id": pid})
		if pos == null:
			continue
		var car := pop.spawn_police(pos, String(a.get("vehicle_id", "cruiser")), faction)
		if car:
			spawned.append(car)
		for i in foot:
			var h := _make_hostile({"faction": faction, "weapon": String(a.get("foot_weapon", "cop_pistol")), "hp": 60, "start_alert": true}, Vector2(pos) + Vector2(0, 22).rotated(i * 2.1))
			h.engage_range = 90.0

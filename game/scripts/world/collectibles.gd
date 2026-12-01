class_name Collectibles
extends Node2D
## gta6/05 P2 D6: 20 hidden packages ("霓虹徽章", $100 each; all 20 -> $5,000 + a full weapon
## kit that also restocks at the safehouse), 6 stunt jumps (ramps on long straights; hit one
## fast enough -> short slow-mo air time, $50-300 by speed, counted once each) and 4 rampages
## ("火力狂欢": walk into the skull on foot at 0★ -> timed kill count as a runtime mission).
## Positions are deterministic per map (seeded), progress lives in MissionVars values
## (`badges`, `jumps`, `rampages` arrays) so it is saved with the game.

const GROUP := "collectibles"
const PACKAGES := 20
const JUMPS := 6
const RAMPAGES := 4
const PACKAGE_CASH := 100
const ALL_BONUS := 5000
const JUMP_MIN_SPEED := 120.0
const RAMPAGE_ZONES := ["ZN_CHOP_YARD", "ZN_PORT_APRON", "ZN_VENTURE_LOT", "ZN_RAMP_E2"]

## [{id, pos}]
var packages: Array[Dictionary] = []
## [{id, pos, dir}]
var jumps: Array[Dictionary] = []
## [{id, pos}]
var rampages: Array[Dictionary] = []
var city: CityMap
var manager: MissionManager
var jump_active: bool = false
var last_jump_reward: int = 0
var _jump_t: float = 0.0
var _jump_len: float = 0.0
var _jump_car: VehicleController
var _jump_id: String = ""
var _clock: float = 0.0
var _rampage_id: String = ""
var _safehouse_cd: float = 0.0


func _ready() -> void:
	add_to_group(GROUP)
	z_index = 2


static func find(tree: SceneTree) -> Collectibles:
	return tree.get_first_node_in_group(GROUP) as Collectibles if tree else null


func setup(map: CityMap, mm: MissionManager) -> void:
	city = map
	manager = mm
	mm.mission_succeeded.connect(_on_mission_success)
	_place_packages()
	_place_jumps()
	_place_rampages()
	queue_redraw()


func _vars() -> MissionVars:
	return manager.vars


func _list(key: String) -> Array:
	var v: Variant = _vars().get_var(key, [])
	return v if v is Array else []


func count(key: String) -> int:
	return _list(key).size()


func has_done(key: String, id: String) -> bool:
	return _list(key).has(id)


func _mark(key: String, id: String) -> int:
	var l := _list(key).duplicate()
	if not l.has(id):
		l.append(id)
	_vars().set_var(key, l)
	return l.size()


# ------------------------------------------------------------------ placement
func _place_packages() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(city.level_identifier) + 2026
	var cands: Array[Vector2i] = []
	for y in range(2, city.height - 2, 3):
		for x in range(2, city.width - 2, 3):
			var c := Vector2i(x, y)
			if city.is_walkable(c) and not city.is_road(c):
				cands.append(c)
	var picked: Array[Vector2] = []
	var tries := 0
	while picked.size() < PACKAGES and tries < 4000 and not cands.is_empty():
		tries += 1
		var p := city.cell_to_world(cands[rng.randi() % cands.size()])
		var ok := true
		for q in picked:
			if q.distance_to(p) < 150.0:
				ok = false
				break
		if ok:
			picked.append(p)
	for i in picked.size():
		packages.append({"id": "pk%02d" % i, "pos": picked[i]})


func _place_jumps() -> void:
	var segs: Array = []
	for a: String in city.road_graph:
		for n: Variant in city.road_graph[a].get("next", []):
			var b := String(n)
			if not city.road_graph.has(b):
				continue
			var pa := Vector2(city.road_graph[a]["position"])
			var pb := Vector2(city.road_graph[b]["position"])
			segs.append([pa.distance_to(pb), pa, pb])
	segs.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]))
	for s: Array in segs:
		if jumps.size() >= JUMPS:
			break
		var mid := (Vector2(s[1]) + Vector2(s[2])) * 0.5
		var dir := (Vector2(s[2]) - Vector2(s[1])).normalized()
		var dup := false
		for j in jumps:
			if Vector2(j["pos"]).distance_to(mid) < 200.0:
				dup = true
		if not dup:
			jumps.append({"id": "jp%d" % jumps.size(), "pos": mid + dir.orthogonal() * 8.0, "dir": dir})


func _place_rampages() -> void:
	var i := 0
	for z: String in RAMPAGE_ZONES:
		var r := city.get_zone_rect(z)
		if r.size != Vector2.ZERO:
			rampages.append({"id": "rp%d" % i, "pos": city.nearest_passable(r.get_center(), false, 6)})
			i += 1
	# maps without these zones: use spread-out packages spots
	var k := 3
	while rampages.size() < RAMPAGES and k < packages.size():
		rampages.append({"id": "rp%d" % rampages.size(), "pos": Vector2(packages[k]["pos"]) + Vector2(24, 0)})
		k += 5


# ------------------------------------------------------------------ runtime
func player() -> PlayerController:
	return get_tree().get_first_node_in_group("player") as PlayerController


func _physics_process(delta: float) -> void:
	_clock += delta
	var p := player()
	if p == null or manager == null:
		return
	var at := p.get_focus_body().global_position
	for pk in packages:
		if at.distance_squared_to(Vector2(pk["pos"])) < 196.0 and not has_done("badges", String(pk["id"])):
			collect_package(String(pk["id"]))
	if jump_active:
		_tick_jump(delta)
	elif p.is_driving():
		_check_jump(p.current_vehicle)
	if not p.is_driving() and manager.state == MissionManager.State.IDLE and WantedManager.find(get_tree()) and WantedManager.find(get_tree()).level == 0:
		for r in rampages:
			if at.distance_squared_to(Vector2(r["pos"])) < 144.0:
				start_rampage(String(r["id"]))
				break
	_safehouse_cd -= delta
	if _safehouse_cd <= 0.0 and not p.is_driving() and bool(_vars().get_var("badges_all", false)):
		var sh: Variant = city.get_point("LM_SAFEHOUSE_ENTRY")
		if sh != null and at.distance_to(Vector2(sh)) < 24.0 and restock_safehouse(p):
			_safehouse_cd = 120.0
			manager.hint("安全屋军火补给：弹药全满 + 护甲", 2.5)
	if int(_clock * 6.0) != int((_clock - delta) * 6.0):
		queue_redraw()


func collect_package(id: String) -> void:
	if has_done("badges", id):
		return
	var n := _mark("badges", id)
	var p := player()
	p.add_money(PACKAGE_CASH)
	AudioManager.play(get_tree(), "cash", p.get_focus_body().global_position)
	manager.hint("霓虹徽章 %d/%d  +$%d" % [n, PACKAGES, PACKAGE_CASH], 2.5)
	if n >= PACKAGES and not bool(_vars().get_var("badges_all", false)):
		_vars().set_var("badges_all", true)
		p.add_money(ALL_BONUS)
		give_full_kit(p)
		manager.hint("全部 %d 枚霓虹徽章! +$%d  安全屋军火补给已解锁" % [PACKAGES, ALL_BONUS], 4.0)
	_save()


static func give_full_kit(p: PlayerController) -> void:
	for id: String in ["pistol", "smg", "shotgun", "grenade"]:
		var d := WeaponInventory.def(id)
		p.weapons.give(id, int(d.get("max", d.get("pack", 30))))
	p.armor = p.max_armor


func restock_safehouse(p: PlayerController) -> bool:
	## Called when the player reaches / respawns at the safehouse after all packages.
	if not bool(_vars().get_var("badges_all", false)):
		return false
	give_full_kit(p)
	return true


func _check_jump(v: VehicleController) -> void:
	var fwd := v.get_forward()
	var speed := v.velocity.dot(fwd)
	if speed < JUMP_MIN_SPEED:
		return
	for j in jumps:
		var jp := Vector2(j["pos"])
		if v.global_position.distance_squared_to(jp) < 196.0 and absf(fwd.dot(Vector2(j["dir"]))) > 0.85:
			start_jump(v, String(j["id"]), speed)
			return


func start_jump(v: VehicleController, id: String, speed: float) -> void:
	jump_active = true
	_jump_car = v
	_jump_id = id
	_jump_t = 0.0
	_jump_len = clampf(speed / 260.0, 0.5, 1.0)
	last_jump_reward = clampi(50 + int((speed - JUMP_MIN_SPEED) * 2.0), 50, 300)
	var gw := get_tree().get_first_node_in_group(GameWorld.GROUP)
	var tfx: Variant = gw.get("time_fx") if gw else null
	if tfx:
		tfx.call("slowmo", 0.45, _jump_len)
	AudioManager.play(get_tree(), "stunt", v.global_position)


func _tick_jump(delta: float) -> void:
	_jump_t += delta
	if _jump_car == null or not is_instance_valid(_jump_car):
		jump_active = false
		return
	var k := clampf(_jump_t / _jump_len, 0.0, 1.0)
	var lift := sin(k * PI)
	_jump_car.scale = Vector2.ONE * (1.0 + 0.3 * lift)
	if k >= 1.0:
		_jump_car.scale = Vector2.ONE
		jump_active = false
		var first := not has_done("jumps", _jump_id)
		var n := _mark("jumps", _jump_id)
		player().add_money(last_jump_reward)
		manager.hint("特技飞跃! +$%d%s" % [last_jump_reward, ("  (%d/%d)" % [n, JUMPS]) if first else ""], 2.5)
		_save()


func start_rampage(id: String) -> bool:
	if manager.state != MissionManager.State.IDLE:
		return false
	var r: Dictionary = {}
	for x in rampages:
		if String(x["id"]) == id:
			r = x
	if r.is_empty():
		return false
	var c: Vector2 = r["pos"]
	var tiles: Array = []
	for i in 12:
		var off := Vector2.from_angle(TAU * i / 12.0) * (70.0 + 20.0 * (i % 3))
		var cell := city.world_to_cell(city.nearest_passable(c + off, false, 5))
		tiles.append([cell.x, cell.y])
	var weapon: String = ["smg", "shotgun", "pistol", "grenade"][rampages.find(r) % 4]
	var m := {"id": "rampage_%s" % id, "title": "火力狂欢", "runtime": true, "chapter": 0,
		"reward": {"base": 1000}, "stars_on_success": 0, "max_wanted": 0,
		"setup": [{"action": "give_weapon", "id": weapon, "amount": 120 if weapon != "grenade" else 10},
			{"action": "spawn_hostiles", "tiles": tiles, "faction": "gang_salton", "weapon": "pistol", "hp": 40, "start_alert": true},
			{"action": "start_timer", "seconds": 60}],
		"fail_conditions": ["wasted", "busted", "timer_zero"],
		"steps": [{"id": "kill", "type": "kill_hostiles", "count": 10, "text": "60 秒内击倒灰狗帮", "complete_text": "火力狂欢完成!"}]}
	_rampage_id = id
	manager.add_runtime_mission(m)
	return manager.start_mission(String(m["id"]))


func _on_mission_success(id: String, _reward: int = 0) -> void:
	if id.begins_with("rampage_"):
		var n := _mark("rampages", id.trim_prefix("rampage_"))
		manager.hint("火力狂欢 %d/%d" % [n, RAMPAGES], 2.5)
		_save()


func _save() -> void:
	var gw := get_tree().get_first_node_in_group(GameWorld.GROUP)
	if gw:
		gw.call("request_save")


# ------------------------------------------------------------------ drawing
func _draw() -> void:
	var cam := get_viewport().get_camera_2d()
	var view := Rect2(cam.get_screen_center_position() - Vector2(300, 200), Vector2(600, 400)) if cam else Rect2(-1e6, -1e6, 2e6, 2e6)
	var bob := sin(_clock * 3.0) * 1.5
	for pk in packages:
		var p := Vector2(pk["pos"])
		if not view.has_point(p) or has_done("badges", String(pk["id"])):
			continue
		var q := p + Vector2(0, bob)
		draw_colored_polygon(PackedVector2Array([q + Vector2(0, -5), q + Vector2(4, 0), q + Vector2(0, 5), q + Vector2(-4, 0)]), GBAPalette.PINK_L)
		draw_rect(Rect2(q - Vector2(1, 1), Vector2(2, 2)), GBAPalette.WHITE)
	for j in jumps:
		var p := Vector2(j["pos"])
		if not view.has_point(p):
			continue
		var d := Vector2(j["dir"])
		var n := d.orthogonal()
		var done := has_done("jumps", String(j["id"]))
		var pts := PackedVector2Array([p - d * 8 - n * 10, p + d * 8 - n * 10, p + d * 8 + n * 10, p - d * 8 + n * 10])
		draw_colored_polygon(pts, GBAPalette.SLATE)
		for s in 3:
			var a := p - d * 6 + d * (5.0 * s)
			draw_line(a - n * 9, a + n * 9, GBAPalette.YELLOW if not done else GBAPalette.SILVER, 2.0)
	for r in rampages:
		var p := Vector2(r["pos"])
		if not view.has_point(p):
			continue
		var done := has_done("rampages", String(r["id"]))
		var col := GBAPalette.RED_L if not done else GBAPalette.SILVER
		var q := p + Vector2(0, bob)
		draw_circle(q, 5.0, col)
		draw_rect(Rect2(q + Vector2(-3, -2), Vector2(2, 2)), GBAPalette.INK)
		draw_rect(Rect2(q + Vector2(1, -2), Vector2(2, 2)), GBAPalette.INK)
		draw_rect(Rect2(q + Vector2(-2, 2), Vector2(4, 1)), GBAPalette.INK)

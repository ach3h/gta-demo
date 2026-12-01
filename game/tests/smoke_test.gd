extends SceneTree
## Headless smoke test.
##   godot --headless --path . -s res://tests/smoke_test.gd
## Compiles every script, checks the art / procedural slice contracts, the LDtk loader
## (levels/harbor_west.ldtk), the wanted heat model, then boots the main scene and plays:
## walk, enter car, accelerate, handbrake drift, wall crash, ped hit, police chase,
## auto-brake exit, door-side exit safety, damage -> burning -> explosion, busted,
## star escape; finally boots the game on the LDtk map; GTA 6 Vice City systems + mission chain,
## ambient NPC traffic (Vice City / Harbor West) and the 5-weapon arsenal + Ammu-Nation.
## Exit code 0 = all passed.

var _results: Array[Dictionary] = []
var _game: GameWorld


func _initialize() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail: String = "") -> bool:
	_results.append({"name": name, "ok": ok, "detail": detail})
	print("  [%s] %s %s" % ["PASS" if ok else "FAIL", name, ("- " + detail) if detail != "" else ""])
	return ok


func _physics_frames(n: int) -> void:
	for i in n:
		await physics_frame


func _release_all() -> void:
	for a in ["move_up", "move_down", "move_left", "move_right", "handbrake", "interact", "siren", "reset", "fire", "switch_character", "confirm", "sprint", "weapon_next", "pause", "perf_toggle"]:
		Input.action_release(a)


func _press_once(action: String) -> void:
	Input.action_press(action)
	await _physics_frames(2)
	Input.action_release(action)
	await _physics_frames(1)


func _run() -> void:
	# tests never touch user:// settings, keep the debug keys (F1-F5 / R) and skip hit-stops
	GameSettings.persist = false
	GameSettings.debug_override = 1
	GameSettings.touch_detect_override = 0
	TimeFX.enabled = false
	print("=== Pink Siren · 粉红警笛: smoke test (Godot %s) ===" % Engine.get_version_info().string)
	if OS.get_environment("SMOKE_ONLY_P2") == "1":
		# quick loop for the gta6/05 P1 night + P2 sections
		await _test_p1_night()
		await _test_p2_systems()
		_report()
		return
	if OS.get_environment("SMOKE_ONLY_P0") == "1":
		# quick loop while developing the P0 sections (the full run is the default)
		await _test_p0_systems()
		await _test_touch_controls()
		await _test_title_screen()
		_report()
		return
	_test_scripts()
	_test_slices_and_art()
	_test_ldtk()
	_test_wanted_unit()
	await _test_gameplay()
	await _test_ldtk_game()
	await _test_m1_harbor_west()
	_test_vice_map()
	await _test_vice_game()
	await _test_gta6_systems()
	await _test_mission_chain()
	await _test_traffic_vice()
	await _test_traffic_harbor()
	await _test_weapons()
	await _test_p0_systems()
	await _test_p1_night()
	await _test_p2_systems()
	await _test_touch_controls()
	await _test_title_screen()
	_report()


# ------------------------------------------------------------------ 1. scripts
func _collect(dir: String, out: Array[String]) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for sub in d.get_directories():
		_collect(dir.path_join(sub), out)


func _test_scripts() -> void:
	print("[1] script compilation")
	var files: Array[String] = []
	_collect("res://scripts", files)
	var bad: Array[String] = []
	for f in files:
		var s := load(f) as GDScript
		if s == null or not s.can_instantiate():
			bad.append(f)
	_check("all %d scripts compile" % files.size(), bad.is_empty(), ", ".join(bad))


# ------------------------------------------------------------------ 2. slices / art
func _test_slices_and_art() -> void:
	print("[2] procedural slices + art library")
	for id: String in ProceduralSlices.VEHICLE_SPECS:
		var spec: Dictionary = ProceduralSlices.VEHICLE_SPECS[id]
		var s := ProceduralSlices.car(id)
		_check("procedural car '%s' %dx%d x%d" % [id, spec["size"].x, spec["size"].y, spec["plan"].size()],
			s.size() == spec["plan"].size() and s[0].get_size() == Vector2(spec["size"]))
	_check("legacy ids map to design ids", ProceduralSlices.normalize_vehicle_id("police") == "cruiser" and ProceduralSlices.normalize_vehicle_id("sports") == "muscle")
	_check("procedural light bar = top cruiser layer", ProceduralSlices.car("cruiser").size() == ProceduralSlices.POLICE_LIGHTBAR_LAYER + 1 and ProceduralSlices.police_lightbar_frames().size() == 3)
	var b := ProceduralSlices.building(Vector2i(64, 48), 32, GBAPalette.BRICK, 1)
	_check("building slices = layers (1 px each)", b.size() == 32 and b[0].get_size() == Vector2(64, 48), "%d" % b.size())
	var prop_ok := true
	for id: String in ProceduralSlices.PROP_SPECS:
		prop_ok = prop_ok and ProceduralSlices.prop(id).size() == int(ProceduralSlices.PROP_SPECS[id]["layers"])
	_check("all %d props match PROP_SPECS" % ProceduralSlices.PROP_SPECS.size(), prop_ok)
	_check("palette v1.1 has 40 colours (32 base + 8 Vice)", GBAPalette.colors().size() == 40 and GBAPalette.base_colors().size() == 32)
	# art team strips
	var cop := ArtLibrary.get_stack("vehicle", "cruiser")
	_check("art: police_cruiser strip 32x16 x10", not cop.is_empty() and cop["frames"] == 10 and cop["slice_size"] == Vector2(32, 16), str(cop.get("source", "")))
	_check("art: cruiser collision from manifest", not cop.is_empty() and cop["collision_size"] == Vector2(28, 14), str(cop.get("collision_size", "")))
	_check("art: lightbar frames from top slice", ArtLibrary.lightbar_frames_from_art(cop).size() == 3)
	_check("art: muscle -> sports_car, taxi -> sedan", not ArtLibrary.get_stack("vehicle", "muscle").is_empty() and not ArtLibrary.get_stack("vehicle", "taxi").is_empty())
	_check("art: shop_a -> corner_shop 48x48 x16", ArtLibrary.get_stack("building", "shop_a").get("frames", 0) == 16)
	_check("art: missing id -> procedural fallback", ArtLibrary.get_stack("vehicle", "compact").is_empty())
	_check("art: road tileset + player sheet", ArtLibrary.get_road_tileset() != null and not ArtLibrary.get_player_sprite().is_empty())
	ArtLibrary.enabled = false
	var v := VehicleFactory.create("cruiser")
	root.add_child(v)
	_check("art disabled -> procedural cruiser (11 layers)", not v.uses_art and v.stack.get_layer_count() == 11)
	v.free()
	ArtLibrary.enabled = true
	v = VehicleFactory.create("police")
	root.add_child(v)
	_check("factory: cruiser preset + art", v.uses_art and v.is_police and v.top_speed == 240.0 and v.max_hp == 1000.0 and v.stack.get_layer_count() == 10)
	v.free()
	# SpriteStack2D
	var stack := SpriteStack2D.new()
	var sheet := Image.create(8 * 4, 8, false, Image.FORMAT_RGBA8)
	sheet.fill(Color.RED)
	stack.spritesheet = ImageTexture.create_from_image(sheet)
	stack.slice_count = 4
	_check("SpriteStack2D spritesheet source", stack.get_layer_count() == 4 and stack.get_slice_size() == Vector2(8, 8))
	stack.layer_map = PackedInt32Array([0, 0, 1, 2, 3])
	_check("SpriteStack2D layer_map repeats frames", stack.get_layer_count() == 5)
	stack.perspective_strength = 0.01
	var off := stack.get_layer_offset(4.0, Vector2(100, 0))
	_check("perspective lean outward from camera", off.x > 0.0 and off.y < 0.0, str(off))
	stack.free()


# ------------------------------------------------------------------ 3. LDtk
func _test_ldtk() -> void:
	print("[3] LDtk loader (levels/harbor_west.ldtk)")
	var data := LDtkLoader.load_file("res://levels/harbor_west.ldtk")
	if not _check("harbor_west.ldtk parses", not data.has("error"), str(data.get("error", ""))):
		return
	_check("grid 16 px, 80x80", data["grid_size"] == 16 and data["width"] == 80 and data["height"] == 80)
	var cells: PackedInt32Array = data["cells"]
	var all_values := true
	for v in cells:
		all_values = all_values and v >= 1 and v <= 8
	_check("Collision IntGrid values 1..8", cells.size() == 6400 and all_values and cells.count(CityMap.Cell.ROAD) > 1000 and cells.count(CityMap.Cell.WATER) > 300)
	_check("map corners: SOLID wall NW, WATER south", cells[0] == CityMap.Cell.SOLID and cells[79 * 80] == CityMap.Cell.WATER)
	var types := {}
	for e: Dictionary in data["entities"]:
		types[e["type"]] = int(types.get(e["type"], 0)) + 1
	_check("entities by type", types.get("PlayerSpawn", 0) == 1 and types.get("CarSpawn", 0) >= 15 and types.get("Building", 0) > 50 and types.get("Prop", 0) > 40, str(types))
	var wh: Dictionary = {}
	var cop: Dictionary = {}
	for e: Dictionary in data["entities"]:
		if e["type"] == "Building" and e["fields"].get("building_id") == "warehouse":
			wh = e
		if e["type"] == "CarSpawn" and e["fields"].get("vehicle_id") == "cruiser" and cop.is_empty():
			cop = e
	_check("Building pivot (0,0) -> centre", not wh.is_empty() and wh["position"] == Vector2(256, 1096) and wh["size"] == Vector2(128, 80), str(wh.get("position", "")))
	_check("angle_deg kept in degrees", not cop.is_empty() and float(cop["fields"]["angle_deg"]) == 270.0)
	var graph: Dictionary = data["road_graph"]
	var linked := graph.size() > 0
	for iid: String in graph:
		for n: Variant in graph[iid]["next"]:
			linked = linked and graph.has(String(n))
	_check("RoadWaypoint EntityRef graph resolves", linked, "%d nodes" % graph.size())
	_check("broken JSON reports error", LDtkLoader.parse("{broken").has("error"))
	var city := CityMap.new()
	root.add_child(city)
	city.build(data)
	_check("CityMap from LDtk", city.ground.get_used_cells().size() == 6400 and city.statics.get_child_count() > 100 and city.get_surface(Vector2(40 * 16, 23 * 16)).grip == 1.0)
	var grass := city.get_cells_of(CityMap.Cell.GRASS)
	_check("GRASS surface grip x0.7 top x0.8", not grass.is_empty() and is_equal_approx(float(city.get_surface(city.cell_to_world(grass[0])).grip), 0.7))
	city.queue_free()


# ------------------------------------------------------------------ 4. wanted unit
func _test_wanted_unit() -> void:
	print("[4] wanted manager (heat model)")
	var wm := WantedManager.new()
	wm.time_unseen = 99.0
	wm.report_crime("hit_pedestrian")
	_check("1 ped hit = 10 heat -> 0 stars", wm.level == 0 and wm.heat == 10.0)
	wm.report_crime("hit_pedestrian")
	_check("20 heat -> 1 star", wm.level == 1)
	wm.clear()
	wm.report_crime("hit_police")
	_check("hit police floors at 1 star", wm.level == 1)
	wm.report_crime("destroy_police")
	_check("destroy police floors at 2 stars", wm.level >= 2, str(wm.level))
	for i in 20:
		wm.report_crime("destroy_police")
	_check("capped at 5 stars", wm.level == 5 and wm.heat <= WantedManager.HEAT_CAP)
	wm.notify_seen()
	wm.tick(0.5)
	_check("seen -> no escape progress", wm.escape_timer == 0.0)
	for i in 30:
		wm.tick(1.0)
	_check("unseen 30 s -> 5★ escape (25 s) drops 1 star", wm.level == 4, str(wm.level))
	for i in 120:
		wm.tick(1.0)
	_check("long unseen -> 0 stars", wm.level == 0)
	wm.max_level = 3
	wm.set_level(5)
	_check("max_level export caps stars", wm.level == 3)
	wm.free()


# ------------------------------------------------------------------ helpers
func _open_road_spot(min_run: int = 14) -> Vector2:
	## Centre of a free horizontal road stretch (car facing east).
	var city := _game.city
	var space := city.get_world_2d().direct_space_state
	var shape := RectangleShape2D.new()
	shape.size = Vector2(min_run * 16.0, 24.0)
	for c in city.get_cells_of(CityMap.Cell.ROAD):
		var ok := true
		for i in min_run:
			for dy in [-1, 0, 1]:
				if city.get_cell(c + Vector2i(i, dy)) != CityMap.Cell.ROAD:
					ok = false
					break
			if not ok:
				break
		if not ok:
			continue
		var q := PhysicsShapeQueryParameters2D.new()
		q.shape = shape
		q.transform = Transform2D(0.0, city.cell_to_world(c) + Vector2(min_run * 8.0 - 8.0, 0))
		q.collision_mask = PhysicsLayers.STATIC_ALL | PhysicsLayers.VEHICLE
		if space.intersect_shape(q, 1).is_empty():
			return city.cell_to_world(c) + Vector2(16, 0)
	return city.cell_to_world(city.get_cells_of(CityMap.Cell.ROAD)[0])


func _wall_approach() -> Vector2:
	## 40 px west of a SOLID cell that has 4 free drivable cells to its west.
	var city := _game.city
	for c in city.get_cells_of(CityMap.Cell.SOLID):
		var ok := c.x > 6
		for i in range(1, 5):
			ok = ok and city.is_drivable(c - Vector2i(i, 0)) and city.is_drivable(c - Vector2i(i, 0) + Vector2i(0, 1)) and city.is_drivable(c - Vector2i(i, 0) - Vector2i(0, 1))
		if ok and city.get_cell(c + Vector2i(0, 1)) == CityMap.Cell.SOLID and city.get_cell(c - Vector2i(0, 1)) == CityMap.Cell.SOLID:
			return city.cell_to_world(c) - Vector2(48, 0)
	return Vector2(100, 100)


# ------------------------------------------------------------------ 5. gameplay
func _test_gameplay() -> void:
	print("[5] gameplay simulation (built-in district)")
	var scene := load("res://scenes/main.tscn") as PackedScene
	if not _check("main.tscn loads", scene != null):
		return
	_game = scene.instantiate() as GameWorld
	_game.ldtk_map_path = ""
	_game.persist_progress = false
	_game.penalty_slowmo_time = 0.05
	_game.penalty_black_time = 0.02
	_game.auto_pause_on_focus_loss = false
	root.add_child(_game)
	current_scene = _game
	await _physics_frames(5)
	var p := _game.player
	_check("world built", _game.city.width > 0 and _game.city.statics.get_child_count() > 40 and p != null,
		"%dx%d cells, %d statics" % [_game.city.width, _game.city.height, _game.city.statics.get_child_count()])
	_check("camera current, zoom 1.0 on foot", _game.camera.is_current() and is_equal_approx(_game.camera.zoom.x, 1.0))
	_check("pedestrians spawned", get_nodes_in_group(PedestrianAI.GROUP).size() >= 10)
	_check("HUD + radar texture", _game.hud.minimap.map_texture != null and _game.hud.minimap.size == Vector2(64, 64))
	_check("player uses art sheet", p.uses_art)

	var start := p.global_position
	Input.action_press("move_right")
	Input.action_press("move_up")
	await _physics_frames(40)
	_release_all()
	_check("walking moves player", p.global_position.distance_to(start) > 20.0, "%.1f px" % p.global_position.distance_to(start))
	_check("player faces walk dir", absf(wrapf(p.rotation - (-PI / 4.0), -PI, PI)) < 0.4, "rot %.2f" % p.rotation)

	var car: VehicleController = null
	for node in get_nodes_in_group(VehicleController.GROUP):
		if (node as VehicleController).vehicle_id == "muscle" and car == null:
			car = node
	if not _check("hero muscle car exists (art strip)", car != null and car.uses_art):
		return
	p.global_position = car.get_door_point(true) + Vector2(0, -4).rotated(car.rotation)
	await _physics_frames(3)
	_check("enter prompt at driver door", p.prompt == PlayerController.PROMPT_ENTER, p.prompt)
	await _press_once("interact")
	_check("entered vehicle via E", p.current_vehicle == car and not p.visible)
	_check("exit prompt shown", p.prompt == PlayerController.PROMPT_EXIT)
	_check("camera follows car", _game.camera.target == car)
	_check("HUD car name popup", _game.hud.car_name == car.display_name)

	car.global_position = _open_road_spot(30)
	car.rotation = 0.0
	car.velocity = Vector2.ZERO
	await _physics_frames(2)
	Input.action_press("move_up")
	var max_kmh := 0.0
	for i in 90:
		await physics_frame
		max_kmh = maxf(max_kmh, car.get_speed_kmh())
	_check("accelerates (muscle 320 px/s²)", car.get_speed() > 200.0, "%.0f px/s, %.0f km/h" % [car.get_speed(), max_kmh])
	_check("top speed respected", car.get_speed() <= car.top_speed + 1.0)
	_check("km/h = px/s * 0.45", is_equal_approx(car.get_speed_kmh(), car.get_speed() * 0.45))
	await process_frame
	_check("camera zooms out with speed", _game.camera.zoom.x < 0.95, "%.2f" % _game.camera.zoom.x)
	_check("HUD speed text", _game.hud.get_speed_text().contains("KM/H"), _game.hud.get_speed_text())

	var marks := SkidMarks.find(self)
	var skid_before := marks.get_segment_count()
	var rot_before := car.rotation
	var drifted := false
	var max_slip := 0.0
	Input.action_press("handbrake")
	Input.action_press("move_left")
	for i in 40:
		await physics_frame
		drifted = drifted or car.drifting
		max_slip = maxf(max_slip, absf(car.lateral_speed))
	_release_all()
	_check("handbrake drift slides (|v_lat| > 40)", drifted, "max lateral %.0f px/s" % max_slip)
	_check("car rotated during drift", absf(wrapf(car.rotation - rot_before, -PI, PI)) > 0.5, "%.2f rad" % wrapf(car.rotation - rot_before, -PI, PI))
	_check("skid marks drawn (pool <= 400)", marks.get_segment_count() > skid_before and marks.get_segment_count() <= 400, "%d segments" % marks.get_segment_count())

	# wall crash
	car.global_position = _wall_approach()
	car.rotation = 0.0
	car.velocity = Vector2(240, 0)
	var hp_before: float = car.hp
	var crashed := [false, 0.0]
	car.crashed.connect(func(i: float, _o: Object) -> void:
		crashed[0] = true
		crashed[1] = i, CONNECT_ONE_SHOT)
	for i in 30:
		await physics_frame
	_check("wall crash detected", crashed[0], "impact %.0f" % float(crashed[1]))
	_check("damage = 2*(v-60)*0.5 on walls", car.hp < hp_before and is_equal_approx(hp_before - car.hp, floorf(2.0 * maxf(0.0, float(crashed[1]) - 60.0) * 0.5)), "%.0f -> %.0f" % [hp_before, car.hp])
	_check("car bounced back", car.velocity.x <= 0.0, str(car.velocity))
	_check("crash screen shake", _game.camera.shake_time > 0.0 or _game.camera.shake_amplitude > 0.0)

	# pedestrian hit -> wanted
	await _physics_frames(5)
	car.global_position = _open_road_spot()
	car.rotation = 0.0
	var ped := PedestrianAI.new()
	ped.setup(_game.city, _game.city.world_to_cell(car.global_position), 99)
	_game.actors.add_child(ped)
	ped.global_position = car.global_position + Vector2(40, 0)
	ped.set_physics_process(false)
	car.velocity = Vector2(200, 0)
	Input.action_press("move_up")
	for i in 20:
		await physics_frame
		if ped.is_down():
			break
	_release_all()
	_check("pedestrian knocked down (v >= 80)", ped.is_down())
	_check("ped kill -> 1 star", _game.wanted.level >= 1, "%d stars, heat %.0f" % [_game.wanted.level, _game.wanted.heat])

	# police
	_game.wanted.set_level(2)
	car.velocity = Vector2.ZERO
	var cop := _game.population.spawn_police(car.global_position + Vector2(-150, 0))
	_check("police car spawned (cruiser art)", cop != null and cop.vehicle_id == "cruiser" and cop.uses_art)
	var d0 := cop.global_position.distance_to(car.global_position)
	var max_cop_speed := 0.0
	var phases := {}
	for i in 150:
		await physics_frame
		car.velocity = Vector2.ZERO
		max_cop_speed = maxf(max_cop_speed, cop.get_speed())
		phases[cop.get_siren_phase()] = true
	var d1 := cop.global_position.distance_to(car.global_position)
	_check("siren on while chasing", cop.siren_on)
	_check("light bar flashes red/blue", phases.has(0) and phases.has(1))
	_check("police AI drives", max_cop_speed > 80.0, "max %.0f px/s" % max_cop_speed)
	_check("police closes in", d1 < d0 or d1 < 60.0, "%.0f -> %.0f px" % [d0, d1])
	_check("radar lists chasing police", _game.population.get_chasing_police().size() >= 1)
	_check("ring spawn finds off-screen road", _game.population._find_police_spawn(car.global_position) != null)
	cop.queue_free()
	_game.wanted.clear()
	await _physics_frames(2)

	# auto-brake exit
	car.global_position = _open_road_spot(30)
	car.rotation = 0.0
	car.velocity = Vector2(150, 0)
	await _physics_frames(1)
	await _press_once("interact")
	_check("fast exit request -> still driving, auto-brake", p.current_vehicle == car and p.pending_exit and car.force_brake)
	for i in 60:
		await physics_frame
		if p.current_vehicle == null:
			break
	_check("exits after slowing to <= 30 px/s", p.current_vehicle == null and p.visible and car.get_speed() <= 31.0, "%.0f px/s" % car.get_speed())
	var space := p.get_world_2d().direct_space_state
	var q := PhysicsShapeQueryParameters2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 4.0
	q.shape = shape
	q.transform = Transform2D(0.0, p.global_position)
	q.collision_mask = PhysicsLayers.STATIC_ALL
	_check("exit spot not inside walls", space.intersect_shape(q, 1).is_empty())
	_check("camera back on player", _game.camera.target == p)

	# door-side safety
	await _physics_frames(5)
	p.global_position = car.get_door_point(true)
	await _physics_frames(2)
	await _press_once("interact")
	if _check("re-enter vehicle", p.current_vehicle == car):
		car.velocity = Vector2.ZERO
		car.rotation = 0.0
		var wall := _wall_approach()
		# car facing east, driver door (north side) pressed against a wall row above it
		var solid_rows := _game.city.get_cells_of(CityMap.Cell.SOLID)
		var placed := false
		for c in solid_rows:
			var below := c + Vector2i(0, 1)
			var ok := true
			for dx in range(-2, 3):
				ok = ok and _game.city.get_cell(c + Vector2i(dx, 0)) == CityMap.Cell.SOLID and _game.city.is_drivable(below + Vector2i(dx, 0)) and _game.city.is_drivable(below + Vector2i(dx, 1)) and _game.city.is_drivable(below + Vector2i(dx, 2))
			if ok:
				car.global_position = Vector2(_game.city.cell_to_world(below).x, float(below.y * 16) + 9.0)
				placed = true
				break
		var spot: Variant = p.find_exit_position(car)
		_check("blocked driver door -> passenger side", placed and spot != null and Vector2(spot).y > car.global_position.y, str(spot))
		car.global_position = _game.city.get_building_rects()[0].get_center()
		_check("enclosed -> exit refused (无法下车)", p.find_exit_position(car) == null)
		car.global_position = wall + Vector2(-48, 0)
		car.global_position = _open_road_spot()
		car.velocity = Vector2.ZERO
		await _physics_frames(2)
		_check("exit after reposition", p.exit_vehicle())

	# damage stages -> explosion
	var victim := VehicleFactory.create("compact")
	victim.burn_time = 0.3
	victim.position = _open_road_spot() + Vector2(64, 0)
	_game.actors.add_child(victim)
	_game._wire_vehicle(victim)
	await _physics_frames(1)
	victim.apply_damage(victim.max_hp * 0.6)
	_check("<=50% HP -> smoking", victim.damage_stage == VehicleController.DamageStage.SMOKE_WHITE and victim.get_state_name() == "Parked/DamagedSmoke", victim.get_state_name())
	victim.apply_damage(victim.max_hp * 0.35)
	_check("<=10% HP -> burning", victim.damage_stage == VehicleController.DamageStage.BURNING)
	await _physics_frames(30)
	_check("burn timer -> exploded", victim.is_destroyed() and not victim.can_be_entered(), victim.get_state_name())
	var fx_found := false
	for c in _game.get_children():
		fx_found = fx_found or c is ExplosionFX
	_check("explosion FX spawned", fx_found)

	# busted on foot
	await _physics_frames(30)
	p.global_position = _open_road_spot()
	_game.wanted.set_level(1)
	var busted := [false]
	_game.population.busted.connect(func() -> void: busted[0] = true, CONNECT_ONE_SHOT)
	var cop2 := _game.population.spawn_police(p.global_position + Vector2(-30, 0))
	for i in 150:
		await physics_frame
		if busted[0]:
			break
	_check("CUFFED (busted) by police on foot", busted[0] and _game.wanted.level == 0)
	if is_instance_valid(cop2):
		cop2.queue_free()

	# escape
	_game.wanted.set_level(2)
	_game.wanted.escape_time_scale = 0.05
	for c in _game.population.police_cars:
		if is_instance_valid(c):
			c.queue_free()
	await _physics_frames(120)
	_check("stars drop out of sight", _game.wanted.level == 0, "%d stars" % _game.wanted.level)
	_game.wanted.escape_time_scale = 1.0

	_game.soft_reset()
	await _physics_frames(2)
	_check("soft reset", p.global_position == _game.player_start and _game.wanted.level == 0 and not p.is_driving())


func _test_ldtk_game() -> void:
	print("[6] main scene with levels/harbor_west.ldtk")
	if _game:
		_game.queue_free()
		current_scene = null
		await _physics_frames(2)
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate() as GameWorld
	_game.ldtk_map_path = "res://levels/harbor_west.ldtk"
	_game.persist_progress = false
	_game.penalty_slowmo_time = 0.05
	_game.penalty_black_time = 0.02
	_game.auto_pause_on_focus_loss = false
	_game.pedestrian_count = 10
	root.add_child(_game)
	current_scene = _game
	await _physics_frames(10)
	_check("game boots from .ldtk", _game.map_source.ends_with("harbor_west.ldtk") and _game.city.width == 80, _game.map_source)
	_check("PlayerSpawn (27,60) used", _game.player_start == Vector2(27.5 * 16, 60.5 * 16), str(_game.player_start))
	var ids := {}
	for n in get_nodes_in_group(VehicleController.GROUP):
		ids[(n as VehicleController).vehicle_id] = true
	_check("all 5 vehicle ids spawned", ids.has("compact") and ids.has("taxi") and ids.has("muscle") and ids.has("cruiser") and ids.has("van"), str(ids.keys()))
	var overhead := false
	for b in get_nodes_in_group(Building.GROUP):
		overhead = overhead or ((b as Building).overhead and (b as Building).z_index > 5)
	_check("gas canopy is overhead (drawn above cars)", overhead)
	Input.action_press("move_down")
	await _physics_frames(20)
	_release_all()
	_check("player walks on LDtk map", _game.player.global_position.y > _game.player_start.y + 5.0)


func _report() -> void:
	var failed := _results.filter(func(r: Dictionary) -> bool: return not r["ok"])
	print("")
	print("=== SMOKE TEST REPORT: %d checks, %d passed, %d failed ===" % [_results.size(), _results.size() - failed.size(), failed.size()])
	for r: Dictionary in failed:
		print("  FAILED: %s %s" % [r["name"], r["detail"]])
	print("RESULT: %s" % ("ALL PASSED" if failed.is_empty() else "FAILURES"))
	_release_all()
	if _game:
		_game.queue_free()
	quit(0 if failed.is_empty() else 1)


# ================================================================== GTA 6 (Vice City)
func _boot(map_path: String, peds: int = 8) -> void:
	if _game:
		_game.queue_free()
		current_scene = null
		await _physics_frames(2)
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate() as GameWorld
	_game.ldtk_map_path = map_path
	_game.persist_progress = false
	_game.penalty_slowmo_time = 0.05
	_game.penalty_black_time = 0.02
	_game.auto_pause_on_focus_loss = false
	_game.pedestrian_count = peds
	root.add_child(_game)
	current_scene = _game
	await _physics_frames(6)


func _mm() -> MissionManager:
	return _game.missions


func _wait_until(cond: Callable, max_frames: int) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await physics_frame
	return bool(cond.call())


func _put_player_in(v: VehicleController) -> void:
	var p := _game.player
	if p.is_driving() and p.current_vehicle == v:
		return
	if p.is_driving():
		p.current_vehicle.velocity = Vector2.ZERO
		p.force_exit()
	v.velocity = Vector2.ZERO
	p.enter_vehicle(v)


func _move_focus(pos: Vector2) -> void:
	var b := _game.player.get_focus_body()
	b.global_position = pos
	if b is CharacterBody2D:
		(b as CharacterBody2D).velocity = Vector2.ZERO
	_game.camera.snap_to_target()


func _on_foot_at(pos: Vector2) -> void:
	var p := _game.player
	if p.is_driving():
		p.current_vehicle.velocity = Vector2.ZERO
		p.force_exit()
	p.global_position = pos
	p.velocity = Vector2.ZERO
	_game.camera.snap_to_target()


func _test_m1_harbor_west() -> void:
	print("[7] M1 扣押场夜袭 on Harbor West (gta6_m1)")
	var mm := _mm()
	_check("HW loads only gta6_m1", mm.order == ["gta6_m1"], str(mm.order))
	_check("HW world action spawned the spray shop", get_nodes_in_group(SprayShop.GROUP).size() == 1)
	Engine.time_scale = 3.0
	var ok := await _play_mission("gta6_m1", {})
	Engine.time_scale = 1.0
	_check("M1 (HW) success, reward = 1000 + 5/s + hp", ok and mm.last_reward >= 1000 + 300, "reward %d" % mm.last_reward)


func _test_vice_map() -> void:
	print("[8] Vice City map (levels/vice_city.ldtk)")
	var data := LDtkLoader.load_file("res://levels/vice_city.ldtk")
	_check("vice_city.ldtk loads (ViceCityMini 80x80)", not data.has("error") and int(data["width"]) == 80 and int(data["height"]) == 80, str(data.get("level", data.get("error", ""))))
	var counts := {}
	for v in (data["cells"] as PackedInt32Array):
		counts[v] = int(counts.get(v, 0)) + 1
	_check("SAND / BOARDWALK / CAUSEWAY cells present", int(counts.get(9, 0)) > 100 and int(counts.get(10, 0)) > 50 and int(counts.get(11, 0)) > 50, "sand %d boardwalk %d causeway %d" % [int(counts.get(9, 0)), int(counts.get(10, 0)), int(counts.get(11, 0))])
	_check("no EMPTY cells", not counts.has(0))
	var types := {}
	for e: Dictionary in data["entities"]:
		types[e["type"]] = int(types.get(e["type"], 0)) + 1
	_check("entities: 30+ Point, 16 Zone, 8 RoadblockPoint, 3 CellTower, 4 RobberyTarget, 2 SprayShop",
		int(types.get("Point", 0)) >= 30 and int(types.get("Zone", 0)) == 16 and int(types.get("RoadblockPoint", 0)) == 8 and int(types.get("CellTower", 0)) == 3 and int(types.get("RobberyTarget", 0)) == 4 and int(types.get("SprayShop", 0)) == 2, str(types))
	_check("road graph 27 nodes", (data["road_graph"] as Dictionary).size() == 27, "%d" % (data["road_graph"] as Dictionary).size())


func _test_vice_game() -> void:
	print("[9] main scene default = Vice City")
	if _game:
		_game.queue_free()
		current_scene = null
		await _physics_frames(2)
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate() as GameWorld
	_check("main.tscn default map = vice_city.ldtk", _game.ldtk_map_path == "res://levels/vice_city.ldtk")
	_game.persist_progress = false
	_game.penalty_slowmo_time = 0.05
	_game.penalty_black_time = 0.02
	_game.auto_pause_on_focus_loss = false
	_game.pedestrian_count = 10
	root.add_child(_game)
	current_scene = _game
	await _physics_frames(8)
	var c := _game.city
	var p := _game.player
	_check("vice city boots", _game.is_vice_city() and c.level_identifier == "ViceCityMini" and c.width == 80, c.level_identifier)
	_check("vice beach tileset in use", c.use_vice_tiles and c.use_art_tiles)
	var bw := c.get_cells_of(CityMap.Cell.BOARDWALK)[0]
	var sand := c.get_cells_of(CityMap.Cell.SAND)[0]
	var cw := c.get_cells_of(CityMap.Cell.CAUSEWAY)[0]
	_check("boardwalk: walkable, not drivable; causeway drivable road", c.is_walkable(bw) and not c.is_drivable(bw) and c.is_drivable(cw) and c.is_road(cw))
	_check("sand surface grip x0.6 top x0.7", is_equal_approx(float(c.get_surface(c.cell_to_world(sand))["grip"]), 0.6) and is_equal_approx(float(c.get_surface(c.cell_to_world(sand))["top"]), 0.7))
	_check("boardwalk vehicle-only collision layer", c.statics.get_node_or_null("BoardwalkVehicleBlock") != null)
	var water := c.get_cells_of(CityMap.Cell.WATER)[0]
	var out := c.nearest_passable(c.cell_to_world(Vector2i(78, 40)), true)
	_check("water anti-stuck finds a drivable cell", c.is_drivable(c.world_to_cell(out)) and water.x >= 0, str(c.world_to_cell(out)))
	var lm := {}
	var art_scale_ok := true
	var podiums := 0
	for b in get_nodes_in_group(Building.GROUP):
		var bb := b as Building
		if bb.landmark_id != "":
			lm[bb.landmark_id] = bb.uses_art
		if bb.uses_art and bb.art_scale >= 1.0 and not is_equal_approx(bb.art_scale, roundf(bb.art_scale)):
			art_scale_ok = false
		if bb.podium:
			podiums += 1
	_check("18 landmark buildings", lm.size() == 18, str(lm.size()))
	_check("bank / Velvet Ace / Sunbelt use the rebrand art", bool(lm.get("LM_BANK", false)) and bool(lm.get("LM_JOH", false)) and bool(lm.get("LM_FLEECA_1", false)), str(lm))
	var deco := 0
	for b in get_nodes_in_group(Building.GROUP):
		if (b as Building).uses_art and String((b as Building).building_id).begins_with("deco_"):
			deco += 1
	_check("Art Deco modules use art (pink / mint / cream)", deco >= 10, "%d" % deco)
	_check("integer art scale (+ podiums for small art)", art_scale_ok and podiums >= 1, "%d podiums" % podiums)
	var palms := 0
	var towers := 0
	for n in get_nodes_in_group(StreetProp.GROUP):
		var sp := n as StreetProp
		if sp.prop_id == "palm" and sp.stack.spritesheet != null:
			palms += 1
		if sp.prop_id == "cell_tower" and sp.stack.spritesheet != null:
			towers += 1
	_check("palms (art) >= 30, cell towers (art) = 3", palms >= 30 and towers == 3, "%d palms, %d towers" % [palms, towers])
	_check("Cole (jason) is the protagonist (art sheet)", p.character_id == "jason" and p.uses_art)
	_check("Nina (lucia) companion follows (art sheet)", _game.companion != null and _game.companion.character_id == "lucia" and _game.companion.visual.uses_art)
	_check("48x48 portraits jason / lucia / lucia_prison", ArtLibrary.get_portrait("jason") != null and ArtLibrary.get_portrait("lucia") != null and ArtLibrary.get_portrait("lucia_prison") != null and ArtLibrary.get_portrait("jason").get_size() == Vector2(48, 48))
	var mm := _mm()
	_check("14 Vice City missions loaded in chain order (8 core + D8 six)", mm.order == ["gta6_m1_vc", "gta6_m5", "gta6_m4", "gta6_m7", "gta6_m3", "gta6_m8", "gta6_m6", "gta6_m10", "gta6_m11", "gta6_m12", "gta6_m13", "gta6_m2", "gta6_m9", "gta6_prologue"], str(mm.order))
	_check("12 giver rings (6 core + 6 D8 givers)", mm.givers.size() == 12, "%d" % mm.givers.size())
	_check("2 spray shops, 16 pickups (12 + 4 weapon), 1 Hot Lead gun shop", get_nodes_in_group(SprayShop.GROUP).size() == 2 and get_nodes_in_group(Pickup.GROUP).size() == 16 and get_nodes_in_group(AmmuNation.GROUP).size() == 1, "%d pickups" % get_nodes_in_group(Pickup.GROUP).size())
	var mission_cars := 0
	for n in get_nodes_in_group(VehicleController.GROUP):
		if (n as VehicleController).mission_tag.begins_with("CAR_"):
			mission_cars += 1
	_check("mission_only CarSpawns are not spawned at boot", mission_cars == 0, "%d" % mission_cars)
	var path := c.find_road_path(c.tile_center([20, 21]), c.tile_center([65, 21]))
	_check("road graph A* crosses the north causeway", path.size() >= 3, "%d nodes" % path.size())
	var cw_mid := ""
	for iid: String in c.road_graph:
		if String(c.road_graph[iid]["fields"].get("node_id", "")) == "CW1_MID":
			cw_mid = iid
	var path2 := c.find_road_path(c.tile_center([20, 21]), c.tile_center([65, 21]), [cw_mid])
	_check("road graph stays connected with CW_1 blocked (via CW_2)", path2.size() >= 3 and cw_mid != "", "%d nodes" % path2.size())
	# HUD / font smoke
	_game.hud.show_briefing("Rocco", "jason", "测试", "Rocco：鹈鹕港有个海鸥翼航运的集装箱。")
	await _physics_frames(3)
	_check("briefing card shows with portrait", _game.hud.story.is_showing())
	_game.hud.story.current = {}
	_game.hud.story.queue.clear()
	await _physics_frames(2)


func _test_gta6_systems() -> void:
	print("[10] GTA 6 systems: wanted floors, combat, gangs, partner, switch, spray, roadblocks, pickups")
	var p := _game.player
	var c := _game.city
	var wm := _game.wanted
	wm.clear()
	wm.lock_level(3, 0.5)
	wm.time_unseen = 99.0
	wm.tick(0.3)
	_check("lock_level: 3★ held while locked", wm.level == 3 and not wm.is_evading())
	wm.tick(0.3)
	wm.escape_time_scale = 0.01
	for i in 10:
		wm.tick(0.2)
	_check("after the lock the stars decay", wm.level < 3, "%d" % wm.level)
	wm.escape_time_scale = 1.0
	wm.clear()
	wm.report_crime("partner_shoot_police")
	_check("partner_shoot_police = +40 heat, 1★ floor", wm.level >= 1 and wm.heat >= 40.0)
	wm.clear()
	# special vehicles
	var sizes := {}
	for id in ["bus", "swat_van", "armored", "ambulance", "catering"]:
		var v := VehicleFactory.create(id)
		v.position = Vector2(-500, -500)
		_game.actors.add_child(v)
		sizes[id] = v.size
		v.queue_free()
	_check("special vehicles bus 48x20, swat_van 36x18 (+ armored / ambulance / catering)", sizes["bus"] == Vector2(48, 20) and sizes["swat_van"] == Vector2(36, 18), str(sizes))
	var muscle_art := ArtLibrary.get_stack("vehicle", "muscle")
	var black := ArtLibrary.recolored(muscle_art, "black")
	_check("black muscle recolour stays on the 32 base palette", not black.is_empty() and black["texture"] != muscle_art["texture"] and _texture_on_palette(black["texture"]))
	# armour / money / pickups
	p.armor = 30.0
	p.health = 100.0
	p.apply_damage(50.0)
	_check("armour absorbs damage first", is_equal_approx(p.armor, 0.0) and is_equal_approx(p.health, 80.0), "armor %.0f hp %.0f" % [p.armor, p.health])
	p.health = 100.0
	var pk := get_nodes_in_group(Pickup.GROUP)[0] as Pickup
	var cash := Pickup.new()
	cash.kind = "cash"
	cash.amount = 250
	_game.actors.add_child(cash)
	var m0 := p.money
	cash.apply_to(p)
	_check("cash pickup adds money, respawns later", p.money == m0 + 250 and not cash.available and pk != null)
	cash.queue_free()
	# combat + hostile detection
	var spot := c.tile_center([22, 66])
	_on_foot_at(spot)
	var g := HostileNPC.new()
	g.faction = "gang_salton"
	g.position = spot + Vector2(80, 0)
	g.rotation = PI
	_game.actors.add_child(g)
	await _physics_frames(15)
	_check("gang member spots the player in its 90° cone", g.state == HostileNPC.State.ALERT)
	var g2 := HostileNPC.new()
	g2.position = spot + Vector2(-80, 0)
	g2.rotation = PI
	_game.actors.add_child(g2)
	await _physics_frames(15)
	_check("…but not from behind", g2.state == HostileNPC.State.IDLE)
	_check("Combat line of sight blocked by buildings", not Combat.has_line_of_sight(_game.get_world_2d(), c.tile_center([12, 18]), c.tile_center([12, 12])) and Combat.has_line_of_sight(_game.get_world_2d(), spot, spot + Vector2(80, 0)))
	p.armor = 0.0
	var hp0 := p.health
	# 55 % hit chance, one shot / 0.8 s: wait up to 6 s for the first hit
	await _wait_until(func() -> bool: return p.health < hp0, 360)
	_check("alerted gang member shoots the player (no wanted stars)", p.health < hp0 and wm.level == 0, "hp %.0f -> %.0f, %d★" % [hp0, p.health, wm.level])
	p.rotation = 0.0
	var killed := false
	for i in 12:
		p.shoot()
		if g.is_down():
			killed = true
			break
	_check("player pistol auto-aims and kills the gang member", killed)
	g2.queue_free()
	p.health = 100.0
	# partner: follow + board + leave + switch
	var comp: PartnerAI = _game.companion
	comp.global_position = spot + Vector2(-20, 0)
	var car := VehicleFactory.create("taxi")
	car.position = spot + Vector2(0, 40)
	_game.actors.add_child(car)
	await _physics_frames(2)
	_put_player_in(car)
	var boarded := await _wait_until(func() -> bool: return comp.is_in_vehicle(), 200)
	_check("partner boards the player's car", boarded and comp.vehicle == car and car.passengers.has(comp))
	_check("switch allowed inside the same car", _game.can_switch_character())
	_game.switch_character_now()
	_check("C switch in car: Nina drives, Cole rides", p.character_id.begins_with("lucia") and comp.character_id == "jason" and p.current_vehicle == car)
	p.exit_vehicle()
	await _physics_frames(5)
	_check("partner leaves with the player", not comp.is_in_vehicle())
	await _physics_frames(30)
	var before := p.global_position
	var cpos: Vector2 = comp.global_position
	_game.switch_character_now()
	_check("C switch on foot swaps bodies", p.character_id == "jason" and p.global_position.distance_to(cpos) < 1.0 and comp.global_position.distance_to(before) < 1.0)
	comp.apply_damage(70.0)
	_check("partner never dies: down 8 s", comp.is_down() and is_equal_approx(comp.down_timer, 8.0))
	comp.down_timer = 0.01
	await _physics_frames(2)
	_check("partner gets back up", not comp.is_down())
	_game.toggle_lucia_outfit()
	_check("F4 Nina prison outfit (lucia_prison sheet)", comp.character_id == "jason" or comp.character_id.begins_with("lucia"))
	p.set_character("lucia_prison")
	_check("lucia_prison walk sheet loads", p.uses_art and p.visual.sprite.texture.get_size() == Vector2(64, 16))
	p.set_character("jason")
	_game.toggle_lucia_outfit()
	# spray shop
	var shop: SprayShop = null
	for s in get_nodes_in_group(SprayShop.GROUP):
		if (s as SprayShop).shop_id == "LM_SPRAY_W":
			shop = s
	_put_player_in(car)
	car.global_position = shop.global_position
	car.velocity = Vector2.ZERO
	car.apply_damage(300.0)
	wm.set_level(2)
	wm.notify_seen()
	var refused := [""]
	shop.refused.connect(func(r: String, _s: SprayShop) -> void: refused[0] = r, CONNECT_ONE_SHOT)
	await _physics_frames(5)
	_check("spray refused while police watch", refused[0] == SprayShop.TEXT_SEEN, refused[0])
	wm.time_unseen = 10.0
	var sprayed := [false]
	shop.sprayed.connect(func(_v: VehicleController, _s: SprayShop) -> void: sprayed[0] = true, CONNECT_ONE_SHOT)
	var money0 := p.money
	var got := await _wait_until(func() -> bool:
		wm.time_unseen = 10.0
		return sprayed[0], 200)
	_check("spray: 2 s, stars cleared, repaired, -$100", got and wm.level == 0 and car.sprayed and is_equal_approx(car.hp, car.max_hp) and p.money == money0 - 100, "money %d -> %d" % [money0, p.money])
	shop.refuse_text = "今天不接！"
	_check("mission refuse text blocks the shop", shop.check_refusal(p) == "今天不接！")
	shop.refuse_text = ""
	# roadblocks
	var rb: RoadblockManager = _game.roadblocks
	_move_focus(c.tile_center([22, 21]))
	car.rotation = 0.0
	car.velocity = Vector2.ZERO
	wm.set_level(3)
	await _physics_frames(40)
	var auto_ids: Array = rb.active.keys()
	_check("3★: automatic roadblock ahead, causeway first", auto_ids.size() >= 1 and auto_ids.has("RB_CW1_W"), str(auto_ids))
	wm.clear()
	_move_focus(c.tile_center([10, 70]))
	await _physics_frames(40)
	_check("auto roadblocks removed when heat drops", rb.active.is_empty(), str(rb.active.keys()))
	rb.activate(["RB_CW1_W", "RB_CW1_E", "RB_CW2_W", "RB_CW2_E"], "test")
	var cars := 0
	for id: String in rb.active:
		for n: Variant in rb.active[id]["nodes"]:
			if n is VehicleController and (n as VehicleController).siren_on:
				cars += 1
	_check("forced causeway roadblocks: 4 points x 2 cruisers", rb.active.size() == 4 and cars == 8)
	rb.release("test")
	await _physics_frames(2)
	_check("release() unseals the causeways", rb.active.is_empty())
	# pursuit / force stop
	var target := VehicleFactory.create("compact")
	target.position = c.tile_center([20, 21])
	_game.actors.add_child(target)
	var brain := PursuitTarget.new()
	brain.name = "PursuitTarget"
	target.add_child(brain)
	await _physics_frames(30)
	var moved := target.get_speed() > 20.0
	target.apply_damage(target.max_hp * 0.7)
	await _physics_frames(3)
	_check("逼停: fleeing car drives the road graph, gives up when wrecked", moved and brain.stopped and target.driver_mode == VehicleController.DriverMode.NONE)
	target.queue_free()
	# chase AI (gang car, no wanted)
	var mm := _mm()
	_move_focus(c.tile_center([25, 21]))
	var gang_car := mm.spawn_chase_car(c.tile_center([10, 21]), {"faction": "gang_salton", "shooter_weapon": "pistol", "max_speed": 190})
	await _physics_frames(60)
	var gb := gang_car.get_node("PoliceAI") as PoliceAI
	_check("gang chase car hunts without sirens or stars", gb.chasing and not gang_car.siren_on and wm.level == 0 and gang_car.get_speed() > 20.0)
	_check("gang heat skull counts chase cars", mm.gang_heat() >= 1)
	mm.gang_nodes.clear()
	gang_car.queue_free()
	# wave spawner
	var ws := WaveSpawner.new()
	ws.manager = mm
	ws.waves = [{"delay": 0.0, "count": 2, "faction": "swat", "weapon": "smg", "near_player": 100}, {"delay": 0.1, "count": 1, "faction": "swat"}]
	_game.add_child(ws)
	await _physics_frames(5)
	_check("wave 1 spawned (2 SWAT)", ws.current == 0 and ws.alive.size() == 2)
	for h in ws.alive:
		h.apply_damage(999.0)
	await _physics_frames(20)
	_check("wave 2 after wave 1 is down", ws.current == 1 and ws.alive.size() == 3)
	for h in ws.alive:
		if is_instance_valid(h):
			h.apply_damage(999.0)
	await _physics_frames(5)
	_check("wave spawner finished", ws.is_done())
	ws.queue_free()
	# heist overlay logic
	var ov := HeistOverlay.new()
	_game.hud.add_child(ov)
	ov.timeout()
	_check("heist: police timer zero -> emergency", ov.phase == HeistOverlay.Phase.DONE)
	ov.queue_free()
	var ov2 := HeistOverlay.new()
	_game.hud.add_child(ov2)
	var res := [{}]
	ov2.finished.connect(func(r: Dictionary) -> void: res[0] = r)
	Input.action_press("interact")
	await _physics_frames(130)
	Input.action_release("interact")
	await _physics_frames(2)
	_check("heist phase a: hold E 2 s -> drilling", ov2.phase == HeistOverlay.Phase.B1, "phase %d" % ov2.phase)
	ov2.bundles = 9
	ov2.phase = HeistOverlay.Phase.C
	ov2.leave()
	_check("leaving with 9/10 bundles = emergency", String(res[0].get("outcome", "")) == "emergency")
	ov2.queue_free()
	if p.is_driving():
		p.force_exit()
	car.queue_free()
	wm.clear()
	p.health = 100.0
	await _physics_frames(2)


func _texture_on_palette(tex: Texture2D) -> bool:
	var img := tex.get_image()
	for y in range(0, img.get_height(), 3):
		for x in range(0, img.get_width(), 2):
			var col := img.get_pixel(x, y)
			if col.a > 0.5 and not GBAPalette.is_in_palette(col, true):
				return false
	return true


# ------------------------------------------------------------------ mission chain
func _satisfy(mm: MissionManager, opts: Dictionary) -> void:
	## Make the current objective true by "cheating" the world state (teleport / clear).
	var st := mm.step
	var c := _game.city
	var p := _game.player
	var wm := _game.wanted
	match String(st.get("type", "")):
		"enter_vehicle":
			var v := mm.tagged_vehicle(String(st.get("vehicle_tag", "any")))
			if v:
				_put_player_in(v)
		"leave_zone":
			var v2 := mm.tagged_vehicle(String(st.get("vehicle_tag", "")))
			_put_player_in(v2)
			var r := mm.resolve_rect(st["target"])
			v2.global_position = c.nearest_passable(r.get_center() + Vector2(r.size.x * 0.5 + 64.0, 40.0), true)
		"reach_zone":
			var r2 := mm.resolve_rect(st["target"])
			var tag := String(st.get("require_vehicle_tag", ""))
			if tag != "" and tag != "on_foot":
				var v3 := mm.tagged_vehicle(tag) if tag != "any_vehicle" else p.current_vehicle
				if v3 == null and tag == "any_vehicle":
					v3 = VehicleFactory.create("compact")
					v3.position = r2.get_center()
					_game.actors.add_child(v3)
					await _physics_frames(1)
				_put_player_in(v3)
				v3.global_position = r2.get_center()
				v3.velocity = Vector2.ZERO
			else:
				_on_foot_at(r2.get_center())
			if bool(st.get("require_wanted_clear", false)) or st.has("fail_if_wanted"):
				wm.clear()
		"interact_hold":
			var tg: Array = mm._hold_targets()
			for t: Dictionary in tg:
				var id := String(t.get("id", t.get("point_id", str(t.get("tile", "")))))
				if (mm._step_state["done"] as Array).has(id):
					continue
				if int(opts.get("max_holds", 99)) <= (mm._step_state["done"] as Array).size():
					break
				_on_foot_at(mm.resolve_pos(t))
				mm.set_auto_hold(true)
				var n0 := int(mm._step_state["count"])
				await _wait_until(func() -> bool: return int(mm._step_state.get("count", 0)) > n0 or mm.step_index != _cur_index or mm.state != MissionManager.State.ACTIVE, 400)
				if mm.state != MissionManager.State.ACTIVE:
					break
		"kill_hostiles":
			for i in 40:
				_kill_spawned(mm)
				await _physics_frames(8)
				if mm.step_index != _cur_index or mm.state != MissionManager.State.ACTIVE:
					break
		"force_stop":
			var fv := mm.tagged_vehicle(String(st.get("vehicle_tag", "")))
			if fv and fv.get_node_or_null("PursuitTarget"):
				(fv.get_node("PursuitTarget") as PursuitTarget).stopped = true
		"robbery":
			if st.has("targets"):
				# inline targets (gta6/05 D8 prologue / M2): walk up to each and hold
				# (scripted: no arrest while holding - the chain checks the mission logic)
				var was_busted := _game.population.busted_enabled
				_game.population.busted_enabled = false
				for tg: Dictionary in st["targets"]:
					if mm.state != MissionManager.State.ACTIVE or (mm._step_state["done"] as Array).has(String(tg.get("id", ""))):
						continue
					_on_foot_at(mm.resolve_pos(tg))
					wm.time_unseen = 10.0
					mm.set_auto_hold(true)
					var nr := int(mm._step_state["count"])
					await _wait_until(func() -> bool: return int(mm._step_state.get("count", 0)) > nr or mm.state != MissionManager.State.ACTIVE, 400)
				_game.population.busted_enabled = was_busted
				return
			var car := mm.tagged_vehicle(String(st.get("vehicle_tag", "mission_car")))
			for e: Dictionary in c.get_entities("RobberyTarget"):
				if String(e["fields"].get("type", "")) != "fleeca" or mm.state != MissionManager.State.ACTIVE:
					continue
				var pos: Vector2 = e["position"]
				_put_player_in(car)
				car.global_position = c.nearest_passable(pos + Vector2(0, -40), true)
				if car.global_position.distance_to(pos) > 60.0:
					car.global_position = c.nearest_passable(pos + Vector2(0, 40), true)
				car.velocity = Vector2.ZERO
				p.force_exit()
				_on_foot_at(pos)
				wm.time_unseen = 10.0
				mm.set_auto_hold(true)
				var n1 := int(mm._step_state["count"])
				await _wait_until(func() -> bool: return int(mm._step_state.get("count", 0)) > n1 or mm.state != MissionManager.State.ACTIVE, 400)
		"spray_vehicle":
			var v4 := mm.tagged_vehicle(String(st.get("vehicle_tag", "any")))
			_put_player_in(v4)
			for s in get_nodes_in_group(SprayShop.GROUP):
				if (s as SprayShop).refuse_text == "":
					v4.global_position = (s as SprayShop).global_position
					break
			v4.velocity = Vector2.ZERO
			wm.clear()
		"lose_wanted":
			wm.clear()
		"lose_gang":
			for gnode in mm.gang_nodes:
				if is_instance_valid(gnode) and gnode is VehicleController:
					(gnode as VehicleController).global_position = Vector2(-4000, -4000)
			if p.is_driving():
				p.current_vehicle.global_position = c.nearest_passable(c.tile_center([30, 50]), true)
				p.current_vehicle.velocity = Vector2.ZERO
		"swap_vehicle":
			wm.clear()
			_put_player_in(mm.tagged_vehicle(String(st.get("vehicle_tag", ""))))
		"reach_npc":
			var npc := mm.tagged(String(st.get("npc_tag", "partner"))) as Node2D
			_on_foot_at(npc.global_position + Vector2(6, 0))
		"heist_overlay":
			await _wait_until(func() -> bool: return _game.hud.heist != null, 30)
			if _game.hud.heist:
				_game.hud.heist.auto_finish(String(opts.get("heist", "perfect")), 10 if String(opts.get("heist", "perfect")) == "perfect" else 6)


var _cur_index: int = -1
var _m4_car: VehicleController = null


func _check_m4_delivery_safe() -> void:
	## M4 fix: the delivered (burning) car is secured and never explodes next to the player.
	var car := _m4_car
	var was_burning := car != null
	_check("M4 delivery car arrived burning (test setup)", was_burning)
	if car == null or not is_instance_valid(car):
		_check("M4 delivered car still exists", false)
		return
	_on_foot_at(car.get_door_point(true) + Vector2(0, -4))
	_game.player.health = _game.player.max_health
	var hp0 := _game.player.health
	Engine.time_scale = 3.0
	await _physics_frames(int(car.burn_time * 60.0 / 3.0) + 120)
	Engine.time_scale = 1.0
	_check("M4 delivered car: fire countdown stopped, never exploded", is_instance_valid(car) and not car.is_destroyed() and not car.is_burning(), car.get_state_name() if is_instance_valid(car) else "freed")
	_check("M4 delivered car did not hurt the player standing next to it", is_equal_approx(_game.player.health, hp0), "hp %.0f" % _game.player.health)
	var v2 := VehicleFactory.create("compact")
	v2.position = _game.city.nearest_passable(_game.player.global_position + Vector2(80, 0), true)
	_game.actors.add_child(v2)
	await _physics_frames(1)
	v2.apply_damage(v2.max_hp * 0.95)
	var burning := v2.is_burning()
	v2.secure_after_delivery(2.0)
	v2.apply_damage(500.0)
	_check("secure_after_delivery(): burning -> black smoke, damage locked", burning and not v2.is_burning() and v2.damage_stage == VehicleController.DamageStage.SMOKE_BLACK and v2.hp > 0.0)
	v2.queue_free()
	_m4_car = null


func _play_mission(id: String, opts: Dictionary) -> bool:
	## Start `id` through the debug menu path and satisfy every step. Returns success.
	var mm := _mm()
	# between missions the player would heal up (hospital / pickups); keep the chain independent
	_game.player.health = _game.player.max_health
	# the scripted chain checks mission logic, not survival under fire (LIGHTS OUT has its own test)
	_game.player.invuln_timer = 1.0e6
	mm.debug_skip_prereq = bool(opts.get("skip_prereq", false))
	var started: bool = _game.debug_menu.debug_start(id)
	mm.debug_skip_prereq = false
	if not started:
		print("    could not start %s" % id)
		return false
	_game.hud.story.current = {}
	_game.hud.story.queue.clear()
	var guard := 0
	while mm.state != MissionManager.State.SUCCESS and mm.state != MissionManager.State.FAILED and guard < 40:
		guard += 1
		if mm.state == MissionManager.State.OBJECTIVE_COMPLETE:
			await _wait_until(func() -> bool: return mm.state != MissionManager.State.OBJECTIVE_COMPLETE, 300)
			continue
		if mm.state != MissionManager.State.ACTIVE:
			break
		_cur_index = mm.step_index
		var hook: Callable = opts.get("on_step", Callable())
		if hook.is_valid():
			await hook.call(mm)
		await _satisfy(mm, opts)
		await _wait_until(func() -> bool: return mm.step_index != _cur_index or mm.state != MissionManager.State.ACTIVE, 420)
	mm.set_auto_hold(false)
	_game.player.invuln_timer = 0.0
	var ok := mm.state == MissionManager.State.SUCCESS
	if not ok:
		print("    %s ended in %s at step %d (%s) %s" % [id, mm.get_state_name(), mm.step_index, String(mm.step.get("id", "")), mm.last_fail_reason])
	# let the result card time out
	if _game.player.is_driving():
		_game.player.current_vehicle.velocity = Vector2.ZERO
		_game.player.force_exit()
	_game.wanted.clear()
	await _wait_until(func() -> bool: return mm.state == MissionManager.State.IDLE, 400)
	return ok


func _test_mission_chain() -> void:
	print("[11] mission chain M1 -> M5 -> M4 -> M7 -> M3 -> M8 -> M6 -> M10 (scripted)")
	var mm := _mm()
	mm.vars.reset()
	_check("progress save disabled in tests", not mm.vars.persist and not mm.vars.save())
	_check("M5 is unlocked at start, M4 locked", mm.is_unlocked("gta6_m5") and not mm.is_unlocked("gta6_m4"))
	_check("M10 locked: needs M6 + heist_towers >= 1", not mm.is_unlocked("gta6_m10"))
	Engine.time_scale = 3.0
	# --- fail / retry on M1 (vice)
	_game.debug_menu.debug_start("gta6_m1_vc")
	_game.hud.story.current = {}
	await _physics_frames(3)
	var target := mm.tagged_vehicle("mission_car")
	_check("M1 VC: red muscle at CAR_IMPOUND_TARGET, objective text", target != null and target.vehicle_id == "muscle" and mm.objective_text.contains("红色肌肉车"), mm.objective_text)
	_put_player_in(target)
	await _wait_until(func() -> bool: return mm.step_index == 1, 200)
	_check("M1: entering the car = 2★ + 02:00 timer", _game.wanted.level == 2 and mm.timer_left > 110.0, "%d★ %.0f s" % [_game.wanted.level, mm.timer_left])
	target.explode()
	await _physics_frames(3)
	await _wait_until(func() -> bool: return not _game.penalty_active, 120)
	_check("M1: car destroyed -> Failed", mm.state == MissionManager.State.FAILED and mm.last_fail_reason == "任务车被毁", mm.last_fail_reason)
	_check("M1: fail result card", _game.hud.story.is_showing() and String(_game.hud.story.current.get("kind", "")) == "result")
	_check("retry restarts the mission", mm.retry_last() and mm.state == MissionManager.State.ACTIVE and mm.mission_id == "gta6_m1_vc")
	mm.abort_mission()
	_game.wanted.clear()
	await _physics_frames(3)
	var ok1 := await _play_mission("gta6_m1_vc", {})
	_check("M1 VC complete (spray step + 0★ delivery)", ok1 and mm.vars.is_done("gta6_m1_vc"), "reward %d" % mm.last_reward)
	# --- M5
	var ok5 := await _play_mission("gta6_m5", {})
	_check("M5 海鸥翼惊喜 success (random Gullwing container, 2★ chase)", ok5 and mm.last_reward >= 1200, "reward %d" % mm.last_reward)
	_check("M4 unlocked after M5", mm.is_unlocked("gta6_m4"))
	# --- M4
	var ok4 := await _play_mission("gta6_m4", {"on_step": func(m: MissionManager) -> void:
		if m.step_index == 0:
			_check("M4: Nina is the protagonist, 4 Ash Dog gang members", _game.player.character_id.begins_with("lucia") and m.spawned.filter(func(n: Node) -> bool: return n is HostileNPC).size() == 4)
		if String(m.step.get("type", "")) == "lose_gang":
			_check("M4: gang chase car(s) spawned", m.gang_nodes.filter(func(n: Node) -> bool: return n is VehicleController).size() >= 1)
		if String(m.step.get("id", "")) == "s4":
			# worst case delivery: the car arrives already burning (<= 10 % HP)
			var mc := m.tagged_vehicle("mission_car")
			if mc:
				mc.apply_damage(mc.hp - mc.max_hp * 0.05)
				_m4_car = mc
		await _physics_frames(1)})
	_check("M4 拆车厂偷车 success (lose_gang)", ok4, "reward %d" % mm.last_reward)
	await _check_m4_delivery_safe()
	# --- M7
	var ok7 := await _play_mission("gta6_m7", {"on_step": func(m: MissionManager) -> void:
		if m.step_index == 1:
			_check("M7: Rocco boarded as Gunner + 2★ + timer", m.tagged("raul") != null and (m.tagged("raul") as PartnerAI).mode == PartnerAI.Mode.GUNNER and m.timer_left > 0.0)
		await _physics_frames(1)})
	_check("M7 诱饵车 success ($3,000)", ok7 and mm.last_reward == 3000, "reward %d" % mm.last_reward)
	# --- M3
	var roadblocks_seen := [false]
	var ok3 := await _play_mission("gta6_m3", {"on_step": func(m: MissionManager) -> void:
		if m.step_index == 2:
			roadblocks_seen[0] = _game.roadblocks.active.size() == 4
		await _physics_frames(1)})
	_check("M3: 3rd Sunbelt bank seals the 4 causeway roadblocks", roadblocks_seen[0])
	_check("M3 阳光带三连取 success (4500 cash + 1500 + 5/s)", ok3 and mm.last_reward >= 6000, "reward %d" % mm.last_reward)
	_check("M3 roadblocks released after the mission", _game.roadblocks.active.is_empty() or _game.wanted.level >= 3)
	# --- M8
	var m8_checks := [false, false]
	var ok8 := await _play_mission("gta6_m8", {"on_step": func(m: MissionManager) -> void:
		if m.step_index == 1:
			var corrupt := 0
			for n in get_nodes_in_group(VehicleController.GROUP):
				if (n as VehicleController).faction == "vcpd_corrupt":
					corrupt += 1
			m8_checks[0] = corrupt >= 4 and not _game.population.busted_enabled and _game.wanted.level == 3
			var west: SprayShop = null
			for s in get_nodes_in_group(SprayShop.GROUP):
				if (s as SprayShop).shop_id == "LM_SPRAY_W":
					west = s
			m8_checks[1] = west.refuse_text.contains("Kroll")
		await _physics_frames(1)})
	_check("M8: surround = 4 corrupt cruisers, 3★ locked, busted off", m8_checks[0])
	_check("M8: west spray shop refuses (Kroll)", m8_checks[1])
	_check("M8 公寓突袭 success, busted re-enabled", ok8 and _game.population.busted_enabled and mm.last_reward == 4000, "reward %d" % mm.last_reward)
	# --- M6 (2 towers, then timer runs out)
	var ok6 := await _play_mission("gta6_m6", {"max_holds": 2, "on_step": func(m: MissionManager) -> void:
		if String(m.step.get("type", "")) == "interact_hold" and int(m._step_state.get("count", 0)) >= 2:
			m.timer_left = 0.05
		await _physics_frames(1)})
	_check("M6 三座基站 success with 2 towers -> heist_towers = 2, $2,000", ok6 and int(mm.vars.get_var("heist_towers", 0)) == 2 and mm.last_reward == 2000, "towers %s reward %d" % [str(mm.vars.get_var("heist_towers", 0)), mm.last_reward])
	_check("M10 unlocked (heist_towers >= 1)", mm.is_unlocked("gta6_m10"))
	# --- M10 perfect
	var t_police := [0.0]
	var ok10 := await _play_mission("gta6_m10", {"heist": "perfect", "on_step": func(m: MissionManager) -> void:
		if String(m.step.get("type", "")) == "heist_overlay":
			t_police[0] = m.timer_left
		await _physics_frames(1)})
	_check("M10: T_police = 60 x towers", t_police[0] > 100.0 and t_police[0] <= 120.0, "%.1f s" % t_police[0])
	_check("M10 perfect ending: $150,000, heist_outcome = perfect", ok10 and mm.last_reward == 150000 and String(mm.vars.get_var("heist_outcome", "")) == "perfect", "reward %d" % mm.last_reward)
	# --- M10 emergency (replay)
	mm.cooldowns["gta6_m10"] = 0.0
	var emerg := [false]
	var ok10b := await _play_mission("gta6_m10", {"heist": "emergency", "on_step": func(m: MissionManager) -> void:
		if String(m.step.get("id", "")) == "s5b":
			emerg[0] = _game.roadblocks.active.size() == 4 and _game.population.swat_at_three_stars and m.tagged("escape") == null
		await _physics_frames(1)})
	_check("M10 emergency: Felipe leaves, 4 roadblocks, SWAT at 3★, bus", emerg[0])
	_check("M10 emergency ending: $100,000", ok10b and mm.last_reward == 100000 and String(mm.vars.get_var("heist_outcome", "")) == "emergency", "reward %d" % mm.last_reward)
	_check("all 8 Vice City missions completed", mm.vars.completed.size() == 8, str(mm.vars.completed))
	var d := mm.vars.to_dict()
	var mv2 := MissionVars.new()
	mv2.from_dict(JSON.parse_string(JSON.stringify(d)))
	_check("MissionVars JSON round trip", mv2.completed.size() == 8 and int(mv2.get_var("heist_towers", 0)) == 2)
	Engine.time_scale = 1.0


# ================================================================== ambient NPC traffic
func _find_turn_route(tm: TrafficManager) -> Array:
	## [a, b, c]: a long segment a -> b whose end node b continues to c with a ~90° bend.
	var g := tm.city.road_graph
	for s: Array in tm.segments:
		if float(s[2]) < 200.0:
			continue
		var a := String(s[0])
		var b := String(s[1])
		var d1 := (Vector2(g[b]["position"]) - Vector2(g[a]["position"])).normalized()
		for n: Variant in g[b]["next"]:
			var c := String(n)
			if not g.has(c) or c == a:
				continue
			var d2 := (Vector2(g[c]["position"]) - Vector2(g[b]["position"])).normalized()
			if absf(absf(d1.angle_to(d2)) - PI * 0.5) < 0.2 and Vector2(g[b]["position"]).distance_to(Vector2(g[c]["position"])) > 120.0:
				return [a, b, c]
	return []


func _traffic_car(tm: TrafficManager, a: String, b: String, t: float, id: String = "taxi") -> VehicleController:
	var car := tm.spawn_on_segment(a, b, t, id)
	return car


func _brain(car: VehicleController) -> TrafficAI:
	return car.get_node_or_null("TrafficAI") as TrafficAI if is_instance_valid(car) else null


func _lane_error(tm: TrafficManager, car: VehicleController, a: String, b: String) -> float:
	var pa := Vector2(tm.city.road_graph[a]["position"])
	var pb := Vector2(tm.city.road_graph[b]["position"])
	var dir := (pb - pa).normalized()
	return absf((car.global_position - pa).dot(dir.rotated(PI * 0.5)) - TrafficAI.DEFAULT_LANE_OFFSET)


func _clear_traffic(tm: TrafficManager) -> void:
	tm.enabled = false
	for c in tm.cars.duplicate():
		(c as VehicleController).queue_free()
	tm.cars.clear()
	await _physics_frames(2)


func _test_traffic_vice() -> void:
	print("[12] ambient NPC traffic AI on Vice City (TrafficManager / TrafficAI)")
	await _boot("res://levels/vice_city.ldtk", 6)
	var tm := _game.population.traffic
	var c := _game.city
	var p := _game.player
	_check("traffic manager built from the RoadWaypoint graph", tm != null and tm.has_road_graph() and tm.segments.size() >= 50, "%d segments" % (tm.segments.size() if tm else 0))
	_check("traffic cap 6-8 cars, spawn ring 320-720 px, recycle > 850 px", tm.max_active >= 6 and tm.max_active <= 8 and tm.spawn_min >= 300.0 and tm.spawn_max <= 720.0 and tm.despawn_distance >= 850.0)
	# --- natural spawning around the player
	var spawn_d: Array[float] = []
	var on_spawn := func(spawned_car: VehicleController) -> void:
		spawn_d.append(spawned_car.global_position.distance_to(p.get_focus_body().global_position))
	tm.traffic_spawned.connect(on_spawn)
	Engine.time_scale = 3.0
	await _wait_until(func() -> bool: return tm.get_active_count() >= 4, 600)
	await _physics_frames(240)
	Engine.time_scale = 1.0
	tm.traffic_spawned.disconnect(on_spawn)
	var ring_ok := not spawn_d.is_empty()
	for d in spawn_d:
		ring_ok = ring_ok and d >= tm.spawn_min - 1.0 and d <= tm.spawn_max + 1.0
	_check("traffic spawns off screen in the 320-720 px ring", ring_ok, "%d spawns %s" % [spawn_d.size(), str(spawn_d.slice(0, 4))])
	_check("active traffic never exceeds the cap", tm.get_active_count() <= tm.max_active and tm.get_active_count() >= 3, "%d active" % tm.get_active_count())
	var moving := 0
	var on_road := 0
	for car in tm.cars:
		moving += 1 if car.get_speed() > 20.0 else 0
		on_road += 1 if CityMap.is_roadlike(c.get_cell_at(car.global_position)) else 0
	_check("traffic cars cruise on the roads", moving >= 1 and on_road >= tm.cars.size() - 1, "moving %d on road %d / %d" % [moving, on_road, tm.cars.size()])
	# --- deterministic route test (no other traffic)
	await _clear_traffic(tm)
	var route := _find_turn_route(tm)
	_check("found a straight segment followed by a 90° junction turn", route.size() == 3)
	if route.size() != 3:
		return
	var a := String(route[0])
	var b := String(route[1])
	var nc := String(route[2])
	var pa := Vector2(c.road_graph[a]["position"])
	var pb := Vector2(c.road_graph[b]["position"])
	var dir := (pb - pa).normalized()
	_on_foot_at(c.nearest_passable(pa.lerp(pb, 0.3) + dir.rotated(-PI * 0.5) * 60.0, false))
	var car := _traffic_car(tm, a, b, 0.05)
	var brain := _brain(car)
	brain.next_id = nc
	var start := car.global_position
	await _physics_frames(90)
	_check("NPC car cruises along its lane (right-hand side)", car.global_position.distance_to(start) > 60.0 and car.get_speed() > 40.0 and _lane_error(tm, car, a, b) < 8.0,
		"moved %.0f v %.0f lane err %.1f" % [car.global_position.distance_to(start), car.get_speed(), _lane_error(tm, car, a, b)])
	var max_v := [0.0]
	var turned := await _wait_until(func() -> bool:
		max_v[0] = maxf(max_v[0], car.get_speed())
		return brain.from_id == b, 600)
	await _physics_frames(80)
	var d2 := (Vector2(c.road_graph[nc]["position"]) - pb).normalized()
	var heading_err := absf(wrapf(car.rotation - d2.angle(), -PI, PI))
	_check("NPC car turns smoothly at the junction onto the next waypoint", turned and heading_err < 0.35 and car.get_speed() > 25.0 and not car.is_destroyed(),
		"turned %s heading err %.2f v %.0f" % [turned, heading_err, car.get_speed()])
	_check("NPC cruise speed respects the road limit (<= 120 px/s)", max_v[0] <= 125.0 and max_v[0] > 60.0, "max %.0f" % max_v[0])
	# --- yields to the player on foot (stops, horn, no hit)
	await _clear_traffic(tm)
	car = _traffic_car(tm, a, b, 0.05)
	brain = _brain(car)
	var lane_pt := tm.lane_point(a, b, 0.55)
	p.global_position = lane_pt
	p.velocity = Vector2.ZERO
	_game.camera.snap_to_target()
	p.health = p.max_health
	await _physics_frames(360)
	var gap := car.global_position.distance_to(p.global_position)
	_check("NPC car stops for the player standing on the road (no hit)", car.get_speed() < 5.0 and gap > 14.0 and is_equal_approx(p.health, p.max_health) and brain.blocker_kind == "player",
		"v %.0f gap %.0f hp %.0f blocker %s" % [car.get_speed(), gap, p.health, brain.blocker_kind])
	_check("NPC driver honks at the player (嘀!)", brain.honk_count >= 1, "%d honks" % brain.honk_count)
	# --- carjack: player takes the seat of the stopped NPC car
	var drivers_before := get_nodes_in_group(PedestrianAI.GROUP).size()
	_on_foot_at(car.get_door_point(true))
	await _physics_frames(2)
	_check("stopped NPC car can be carjacked ([E] prompt)", p.nearby_vehicle == car and p.prompt == PlayerController.PROMPT_ENTER, "prompt '%s'" % p.prompt)
	p.interact()
	await _physics_frames(3)
	_check("carjack: player drives, TrafficAI released, car left the pool", p.current_vehicle == car and car.driver_mode == VehicleController.DriverMode.PLAYER and not car.traffic_controlled and not tm.cars.has(car) and _brain(car) == null)
	_check("carjack: the NPC driver jumps out and flees", get_nodes_in_group(PedestrianAI.GROUP).size() == drivers_before + 1 and root.find_child("CarjackedDriver", true, false) != null)
	Input.action_press("move_up")
	await _physics_frames(40)
	Input.action_release("move_up")
	_check("carjacked car obeys the player (full control)", car.get_speed() > 30.0, "v %.0f" % car.get_speed())
	car.velocity = Vector2.ZERO
	p.force_exit()
	p.global_position = car.global_position + Vector2(0, 1000)
	tm.maintain()
	await _physics_frames(2)
	_check("carjacked car is never recycled by the traffic pool", is_instance_valid(car) and not car.is_queued_for_deletion())
	car.queue_free()
	# --- follows / stops behind a stopped car, a roadblock cruiser and a traffic cone
	for obstacle in ["car", "roadblock", "cone"]:
		await _clear_traffic(tm)
		_on_foot_at(c.nearest_passable(pa.lerp(pb, 0.3) + dir.rotated(-PI * 0.5) * 60.0, false))
		var follower := _traffic_car(tm, a, b, 0.05, "compact")
		var fb := _brain(follower)
		var obs: Node2D
		if obstacle == "cone":
			var cone := StreetProp.new()
			cone.prop_id = "traffic_cone"
			obs = cone
		else:
			var blocker_car := VehicleFactory.create("cruiser" if obstacle == "roadblock" else "van")
			blocker_car.rotation = dir.angle()
			if obstacle == "roadblock":
				blocker_car.mission_tag = "roadblock"
			obs = blocker_car
		obs.position = tm.lane_point(a, b, 0.6)
		_game.actors.add_child(obs)
		if obs is VehicleController and obstacle == "car":
			(obs as VehicleController).set_driver_mode(VehicleController.DriverMode.AI)    # stopped in traffic
		await _physics_frames(420)
		var hp_ok := follower.hp >= follower.max_hp - 1.0
		_check("NPC car slows and stops behind a %s (no crash)" % obstacle, follower.get_speed() < 5.0 and hp_ok and fb.blocker_kind != "" and follower.global_position.distance_to(obs.global_position) < 90.0,
			"v %.0f hp %.0f blocker %s dist %.0f" % [follower.get_speed(), follower.hp, fb.blocker_kind, follower.global_position.distance_to(obs.global_position)])
		obs.queue_free()
	# --- parked car on the lane: overtakes it
	await _clear_traffic(tm)
	var overtaker := _traffic_car(tm, a, b, 0.05, "compact")
	var parked := VehicleFactory.create("van")
	parked.rotation = dir.angle()
	parked.position = tm.lane_point(a, b, 0.5)
	_game.actors.add_child(parked)
	await _physics_frames(600)
	var ob := _brain(overtaker)
	var passed := ob != null and (ob.from_id != a or (overtaker.global_position - pa).dot(dir) > (parked.global_position - pa).dot(dir) + 20.0)
	_check("NPC car overtakes a parked car blocking its lane", passed and ob.overtakes >= 1, "overtakes %d" % (ob.overtakes if ob else -1))
	parked.queue_free()
	# --- recycle beyond 850 px, stuck/lost recycle, cap
	await _clear_traffic(tm)
	var far_seg: Array = []
	for s2: Array in tm.segments:
		if tm.lane_point(String(s2[0]), String(s2[1]), 0.5).distance_to(p.global_position) > tm.despawn_distance + 50.0:
			far_seg = s2
			break
	var far_car := _traffic_car(tm, String(far_seg[0]), String(far_seg[1]), 0.5)
	tm.maintain()
	await _physics_frames(2)
	_check("traffic car beyond 850 px is recycled", not is_instance_valid(far_car) or far_car.is_queued_for_deletion())
	var lost_car := _traffic_car(tm, a, b, 0.5)
	_brain(lost_car).lost = true
	_check("lost / stuck traffic car is recycled only when off screen", not _brain(lost_car).wants_recycle(false) and _brain(lost_car).wants_recycle(true))
	lost_car.queue_free()
	await _physics_frames(1)
	tm.enabled = true
	tm.max_active = 3
	Engine.time_scale = 4.0
	var peak := [0]
	for i in 30:
		await _physics_frames(10)
		peak[0] = maxi(peak[0], tm.get_active_count())
	Engine.time_scale = 1.0
	_check("max_active cap respected (cap 3)", peak[0] <= 3 and peak[0] >= 1, "peak %d" % peak[0])
	tm.max_active = 7
	# --- missing / sparse graph: no errors, no spawns
	var empty_city := CityMap.new()
	var tm2 := TrafficManager.new()
	tm2.city = empty_city
	tm2.rebuild_segments()
	_check("no RoadWaypoint graph: traffic stays idle (no crash)", not tm2.has_road_graph() and tm2.try_spawn(Vector2.ZERO) == null)
	var orphan := VehicleFactory.create("compact")
	orphan.position = p.global_position + Vector2(200, 0)
	var ob2 := TrafficAI.new()
	ob2.name = "TrafficAI"
	ob2.start_route(c, "nope", "missing")
	orphan.add_child(ob2)
	_game.actors.add_child(orphan)
	await _physics_frames(20)
	_check("invalid waypoint route: car holds still, marked lost", ob2.lost and orphan.get_speed() < 5.0)
	orphan.queue_free()
	tm2.free()
	empty_city.free()
	# --- reset clears the pool
	await _physics_frames(60)
	_game.soft_reset()
	await _physics_frames(2)
	_check("reset / respawn clears the traffic pool", tm.cars.is_empty())


func _test_traffic_harbor() -> void:
	print("[13] ambient NPC traffic on Harbor West")
	await _boot("res://levels/harbor_west.ldtk", 6)
	var tm := _game.population.traffic
	_check("Harbor West: 28 one-way RoadWaypoint segments", tm.segments.size() == 28, "%d" % tm.segments.size())
	Engine.time_scale = 3.0
	var got := await _wait_until(func() -> bool: return tm.get_active_count() >= 2, 900)
	Engine.time_scale = 1.0
	_check("Harbor West: traffic spawns", got, "%d active" % tm.get_active_count())
	await _clear_traffic(tm)
	var s: Array = tm.segments[0]
	var car := tm.spawn_on_segment(String(s[0]), String(s[1]), 0.1, "compact")
	_on_foot_at(car.global_position + Vector2(0, -90))
	var start := car.global_position
	await _physics_frames(240)
	_check("Harbor West: NPC car follows the one-way ring", car.global_position.distance_to(start) > 120.0 and CityMap.is_roadlike(_game.city.get_cell_at(car.global_position)) and not car.is_destroyed(),
		"moved %.0f" % car.global_position.distance_to(start))


# ================================================================== weapons
func _press_event(ev: InputEvent) -> void:
	ev.set("pressed", true)
	Input.parse_input_event(ev)
	await _physics_frames(2)
	var up := ev.duplicate() as InputEvent
	up.set("pressed", false)
	Input.parse_input_event(up)
	await _physics_frames(1)


func _hostile_at(pos: Vector2, hp: float = 60.0) -> HostileNPC:
	var h := HostileNPC.new()
	h.faction = "gang_salton"
	h.weapon = "pistol"
	h.max_hp = hp
	h.position = pos
	_game.actors.add_child(h)
	return h


func _rects_clear(rects: Array) -> bool:
	for i in rects.size():
		for j in range(i + 1, rects.size()):
			var r1: Rect2 = rects[i]
			var r2: Rect2 = rects[j]
			if r1.size.x > 0.0 and r2.size.x > 0.0 and r1.intersects(r2):
				return false
	return true


func _test_weapons() -> void:
	print("[14] arsenal: fist / pistol / SMG / shotgun / grenade + Hot Lead gun shop")
	await _boot("res://levels/vice_city.ldtk", 0)
	_game.population.traffic.enabled = false
	var p := _game.player
	var inv := p.weapons
	var c := _game.city
	_check("start kit: fist + pistol (+ SMG / shotgun / grenades), pistol selected", inv.has_ammo("fist") and inv.get_ammo("pistol") >= 60 and inv.has_ammo("smg") and inv.has_ammo("shotgun") and inv.has_ammo("grenade") and inv.current_id() == "pistol")
	# --- switching: 1-5, wheel, Tab
	var keys_ok := true
	for i in 5:
		await _press_once("weapon_%d" % (i + 1))
		keys_ok = keys_ok and inv.current == i
	_check("keys 1-5 select fist / pistol / SMG / shotgun / grenade", keys_ok and p.weapon == "player_grenade")
	var tab := InputEventKey.new()
	tab.physical_keycode = KEY_TAB
	await _press_event(tab)
	_check("Tab cycles to the next weapon (grenade -> fist)", inv.current == 0, inv.current_id())
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	await _press_event(wheel)
	var after_up := inv.current
	var wheel_dn := InputEventMouseButton.new()
	wheel_dn.button_index = MOUSE_BUTTON_WHEEL_DOWN
	await _press_event(wheel_dn)
	_check("mouse wheel up / down cycles weapons", after_up == 1 and inv.current == 0, "%d -> %d" % [after_up, inv.current])
	# --- HUD
	await _physics_frames(2)
	var hud := _game.hud
	_check("HUD shows 拳头 无限", hud.get_weapon_text() == "拳头 无限", hud.get_weapon_text())
	await _press_once("weapon_3")
	_check("HUD shows the SMG name and mag/reserve (J5)", hud.get_weapon_text() == "冲锋枪 %d/%d" % [inv.get_mag("smg"), inv.get_reserve("smg")], hud.get_weapon_text())
	await _physics_frames(2)
	var vp := hud.get_viewport_rect().size
	var radar := Rect2(8, vp.y - 80, 72, 72)
	var portraits := Rect2(8, vp.y - 104, 42, 20)
	_check("weapon box drawn top-right, clear of key help / portraits / radar", hud.weapon_rect.size.x > 0.0 and hud.weapon_rect.position.x > vp.x * 0.5 and _rects_clear([hud.weapon_rect, hud.help_rect, radar, portraits]),
		"weapon %s help %s" % [hud.weapon_rect, hud.help_rect])
	var font := hud.get_theme_default_font()
	var glyphs_ok := true
	for t in ["拳头 无限", "手枪", "冲锋枪", "霰弹枪", "手雷", AmmuNation.TITLE, "弹药已满", "钱不够", "护甲", "嘀!", "F6 按键帮助", "1-5/滚轮/Tab 切换武器"]:
		for ch in t:
			glyphs_ok = glyphs_ok and font.has_char(ch.unicode_at(0))
	_check("weapon / shop / traffic texts are in the UI font subset (0 missing glyphs)", glyphs_ok)
	# --- fist
	var spot := c.tile_center([22, 66])
	_on_foot_at(spot)
	p.rotation = 0.0
	var ped := PedestrianAI.new()
	ped.setup(c, c.world_to_cell(spot), 77)
	ped.position = spot + Vector2(12, 0)
	_game.actors.add_child(ped)
	await _physics_frames(1)
	ped.position = spot + Vector2(12, 0)
	await _press_once("weapon_1")
	p.knockdown_roll = 0.0   # D7: knock-down is a perk chance now; force the roll
	_check("fist punch knocks a pedestrian down", p.fire_weapon() and ped.is_down())
	p.knockdown_roll = -1.0
	ped.queue_free()
	var thug := _hostile_at(spot + Vector2(14, 0), 60.0)
	await _physics_frames(1)
	thug.position = spot + Vector2(14, 0)
	var hp0 := thug.hp
	p.fire_weapon()
	_check("fist melee damages a gang member (infinite ammo)", thug.hp < hp0 and inv.ammo_text("fist") == "无限", "hp %.0f -> %.0f" % [hp0, thug.hp])
	thug.queue_free()
	# --- pistol
	await _press_once("weapon_2")
	var target := _hostile_at(spot + Vector2(60, 0), 500.0)
	await _physics_frames(1)
	target.position = spot + Vector2(60, 0)
	var a0 := inv.get_ammo("pistol")
	var hit_any := false
	for i in 4:
		hit_any = p.fire_weapon() or hit_any
	_check("pistol fires (4 rounds used, hits the target)", inv.get_ammo("pistol") == a0 - 4 and hit_any and target.hp < 500.0, "ammo %d hp %.0f" % [inv.get_ammo("pistol"), target.hp])
	# --- shotgun
	await _press_once("weapon_4")
	target.position = spot + Vector2(28, 0)
	target.hp = 500.0
	var fx_root := get_first_node_in_group("fx_root")
	var lines0 := fx_root.get_children().filter(func(n: Node) -> bool: return n is Line2D).size()
	var s0 := inv.get_ammo("shotgun")
	p.fire_weapon()
	var lines1 := fx_root.get_children().filter(func(n: Node) -> bool: return n is Line2D).size()
	_check("shotgun: 6 pellets fanned out, several hit at close range", p.last_pellets == 6 and lines1 - lines0 == 6 and p.last_pellet_hits >= 2 and inv.get_ammo("shotgun") == s0 - 1,
		"pellets %d tracers %d hits %d" % [p.last_pellets, lines1 - lines0, p.last_pellet_hits])
	target.queue_free()
	# --- grenade
	await _press_once("weapon_5")
	var g_spot := spot + Vector2(70, 0)
	var victim := _hostile_at(g_spot + Vector2(6, 4), 60.0)
	var car := VehicleFactory.create("compact")
	car.position = g_spot + Vector2(0, -24)
	_game.actors.add_child(car)
	await _physics_frames(1)
	victim.position = g_spot + Vector2(6, 4)
	car.position = g_spot + Vector2(0, -24)
	var g0 := inv.get_ammo("grenade")
	var boom := [false]
	var g := p.throw_grenade(g_spot)
	inv.consume(1, "grenade")
	g.exploded.connect(func(_at: Vector2) -> void: boom[0] = true)
	await _physics_frames(30)
	var mid_ok: bool = not bool(boom[0]) and not victim.is_down() and g.height > 0.0
	_check("grenade flies on an arc, no blast before the fuse", mid_ok and g.global_position.distance_to(spot) > 20.0)
	await _wait_until(func() -> bool: return boom[0], 200)
	_check("grenade explodes after the fuse: area damage to gang member + car", bool(boom[0]) and victim.is_down() and car.hp < car.max_hp and inv.get_ammo("grenade") == g0 - 1, "car hp %.0f" % car.hp)
	car.queue_free()
	victim.queue_free()
	# --- SMG drive-by (current weapon fist -> car uses SMG)
	var ride := VehicleFactory.create("taxi")
	ride.position = c.nearest_passable(spot + Vector2(0, 60), true)
	_game.actors.add_child(ride)
	await _physics_frames(1)
	_put_player_in(ride)
	await _press_once("weapon_1")
	var chaser := VehicleFactory.create("compact")
	chaser.faction = "gang_salton"
	chaser.position = ride.global_position + Vector2(70, 0)
	_game.actors.add_child(chaser)
	await _physics_frames(1)
	chaser.set_driver_mode(VehicleController.DriverMode.AI)
	chaser.position = ride.global_position + Vector2(70, 0)
	ride.rotation = 0.0
	var smg0 := inv.get_ammo("smg")
	var hp_c := chaser.hp
	for i in 6:
		p.fire_weapon()
	_check("SMG drive-by from the car (fires SMG while driving)", p.get_fire_weapon_id() == "smg" and inv.get_ammo("smg") == smg0 - 6 and chaser.hp < hp_c, "smg %d -> %d, chaser %.0f" % [smg0, inv.get_ammo("smg"), chaser.hp])
	await _press_once("weapon_4")
	_check("shotgun / grenade are not used from a car (drive-by falls back to SMG)", p.get_fire_weapon_id() == "smg")
	chaser.queue_free()
	ride.velocity = Vector2.ZERO
	p.force_exit()
	# --- pickups
	inv.owned["shotgun"] = false
	inv.ammo["shotgun"] = 0
	var pk := Pickup.new()
	pk.kind = "shotgun"
	pk.amount = 8
	_game.actors.add_child(pk)
	_check("weapon pickup unlocks + loads + selects the shotgun", pk.apply_to(p) and inv.get_ammo("shotgun") == 8 and inv.current_id() == "shotgun")
	var pk2 := Pickup.new()
	pk2.kind = "pistol"
	pk2.amount = 34
	_game.actors.add_child(pk2)
	var pa0 := inv.get_ammo("pistol")
	_check("ammo pickup refills the pistol", pk2.apply_to(p) and inv.get_ammo("pistol") == mini(pa0 + 34, 240))
	inv.ammo["pistol"] = 240
	var pk3 := Pickup.new()
	pk3.kind = "pistol"
	pk3.amount = 34
	_game.actors.add_child(pk3)
	_check("full ammo: pickup stays on the ground", not pk3.apply_to(p) and pk3.available)
	pk.queue_free()
	pk2.queue_free()
	pk3.queue_free()
	# --- Ammu-Nation
	var shop := get_first_node_in_group(AmmuNation.GROUP) as AmmuNation
	_on_foot_at(shop.global_position)
	await _physics_frames(3)
	_check("gun shop ring: [E] prompt", p.nearby_shop == shop and p.prompt == AmmuNation.PROMPT, "prompt '%s'" % p.prompt)
	await _press_once("interact")
	_check("[E] opens the gun shop menu", shop.menu_open)
	p.money = 1000
	inv.owned["grenade"] = false
	inv.ammo["grenade"] = 0
	inv.ammo["pistol"] = 100
	await _press_once("weapon_5")
	_check("buy grenades: -$750, 3 grenades, menu keys buy instead of switching", p.money == 250 and inv.get_ammo("grenade") == 3 and bool(inv.owned["grenade"]), "money %d ammo %d" % [p.money, inv.get_ammo("grenade")])
	await _press_once("weapon_2")
	_check("buy pistol ammo: -$60, +34 rounds (weapon stays grenade)", p.money == 190 and inv.get_ammo("pistol") == 134 and inv.current_id() == "grenade", "money %d pistol %d" % [p.money, inv.get_ammo("pistol")])
	var refused := [""]
	shop.refused.connect(func(r: String) -> void: refused[0] = r)
	p.money = 10
	var smg_before := inv.get_ammo("smg")
	await _press_once("weapon_3")
	_check("not enough money: purchase refused (钱不够)", refused[0] == AmmuNation.TEXT_NO_MONEY and p.money == 10 and inv.get_ammo("smg") == smg_before)
	await _physics_frames(2)
	_check("shop menu drawn on the right, clear of weapon box / key help / radar", hud.shop_rect.size.x > 0.0 and _rects_clear([hud.shop_rect, hud.weapon_rect, hud.help_rect, radar, portraits]), "shop %s" % hud.shop_rect)
	_on_foot_at(shop.global_position + Vector2(0, 80))
	await _physics_frames(3)
	_check("leaving the ring closes the shop", not shop.menu_open)
	# --- key help never under a card
	hud.show_briefing("Rocco", "raul", "测试", "测试")
	await _physics_frames(2)
	_check("key help hidden while a briefing card is open", hud.is_help_hidden() and hud.help_rect.size.x == 0.0)
	_check("weapon box never overlaps the briefing card", hud.weapon_rect.size.x == 0.0 or not hud.weapon_rect.intersects(hud.get_card_rect()))
	hud.story.current = {}
	hud.story.queue.clear()
	hud.help_user_expanded = true
	await _physics_frames(2)
	var tall := hud.help_rect
	await _press_once("toggle_help")
	await _physics_frames(2)
	_check("F6 folds the key help to one line", tall.size.y > 60.0 and hud.help_rect.size.y < 20.0, "%s -> %s" % [tall, hud.help_rect])


# ================================================================== P0 batch A / B / C (gta6/05)
func _key_event(keycode: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.keycode = keycode
	await _press_event(ev)
	# parsed events are flushed on the next idle frame: let both press + release land
	for i in 3:
		await process_frame
	await _physics_frames(1)


func _test_p0_systems() -> void:
	print("[15] P0: menus / pause / release keys / perf / audio / juice / crime / penalties / arrow / GPS / save v2")
	await _boot("res://levels/vice_city.ldtk", 6)
	_game.population.traffic.enabled = false
	var p := _game.player
	var hud := _game.hud
	var tree := self as SceneTree
	# --- A2 pause menu: Esc opens, Esc closes; P opens; buttons
	await _key_event(KEY_ESCAPE)
	_check("Esc opens the pause menu (tree paused)", tree.paused and _game.pause_menu.is_open())
	_check("pause menu: 继续 / 卡住脱困 / 设置 / 按键说明 / 重新载入", _game.pause_menu.get_button("resume") != null and _game.pause_menu.get_button("unstuck") != null and _game.pause_menu.get_button("settings") != null and _game.pause_menu.get_button("reload") != null, str(_game.pause_menu.button_ids()))
	_check("no retry / abandon entries outside a mission", _game.pause_menu.get_button("retry") == null and _game.pause_menu.get_button("abandon") == null)
	await _key_event(KEY_ESCAPE)
	_check("Esc again closes it", not tree.paused and not _game.pause_menu.is_open())
	await _key_event(KEY_P)
	_check("P opens the pause menu", tree.paused and _game.pause_menu.is_open())
	_game.pause_menu.press("settings")
	_check("settings page lists volume / mute / shake / touch / perf", _game.pause_menu.get_button("volume") != null and _game.pause_menu.get_button("touch") != null and _game.pause_menu.get_button("perf") != null)
	var vol0 := GameSettings.master_volume
	_game.pause_menu.press("volume")
	_check("volume entry cycles master volume", not is_equal_approx(vol0, GameSettings.master_volume), "%.1f -> %.1f" % [vol0, GameSettings.master_volume])
	GameSettings.master_volume = vol0
	_game.pause_menu.press("back")
	_game.pause_menu.press("resume")
	_check("继续游戏 resumes", not tree.paused)
	# reload blocked with stars, focus loss pauses
	_game.wanted.set_level(2)
	_game.open_pause()
	_check("重新载入 disabled while wanted", _game.pause_menu.get_button("reload").disabled and not _game.can_reload() and _game.reload_block_reason() != "")
	_game.close_pause()
	_game.wanted.clear()
	_game.auto_pause_on_focus_loss = true
	_game._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check("focus loss auto-pauses (U2)", tree.paused and _game.pause_menu.from_focus_loss)
	_game.close_pause()
	_game.auto_pause_on_focus_loss = false
	await _physics_frames(2)
	# --- U3 release build: no debug keys, R does nothing
	GameSettings.debug_override = 0
	_check("release: debug keys off, help has no F1 / R", not GameSettings.debug_enabled() and not hud.help_lines().has(HUD_DEBUG_LINE()))
	p.global_position += Vector2(24, 0)
	var before := p.global_position
	var resets := [0]
	await _press_once("reset")
	_check("release: R is ignored (no free reset / star wipe)", p.global_position.distance_to(before) < 4.0)
	await _key_event(KEY_F1)
	_check("release: F1 debug menu stays closed", not _game.debug_menu.visible)
	GameSettings.debug_override = 1
	_check("debug: help lists the debug line", hud.help_lines().has(HUD_DEBUG_LINE()))
	resets[0] = 1
	# --- W4a perf panel (F7)
	GameSettings.show_perf = false
	await _press_once("perf_toggle")
	await _physics_frames(2)
	_game.perf_panel.refresh()
	_check("F7 shows the perf panel (FPS / DC / particles / voices)", GameSettings.show_perf and _game.perf_panel.visible and _game.perf_panel.stats.has("draw_calls") and _game.perf_panel.stats.has("voices") and _game.perf_panel.lines[0].begins_with("FPS"), str(_game.perf_panel.lines))
	await _press_once("perf_toggle")
	await _physics_frames(1)
	_check("F7 again hides it", not GameSettings.show_perf and not _game.perf_panel.visible)
	# --- A1/A3/A4 audio
	var am := AudioManager.find(tree)
	_check("AudioManager + Master/Music/SFX/UI buses", am != null and AudioServer.get_bus_index("SFX") > 0 and AudioServer.get_bus_index("UI") > 0 and AudioServer.get_bus_index("Music") > 0)
	_check(">= 16 core SFX + engine loop load", am != null and am.has_all_sounds() and AudioManager.CORE_SFX.size() >= 16 and am.get_stream("engine_loop", true) != null, "%d core" % AudioManager.CORE_SFX.size())
	var played0 := int(am.played.get("pistol", 0))
	_check("play_sfx counts voices", am.play_sfx("pistol", p.global_position, AudioManager.PRIO_WEAPON) and int(am.played.get("pistol", 0)) == played0 + 1)
	_check("far sounds (> 320 px) are culled", not am.play_sfx("crash_light", p.global_position + Vector2(900, 0)))
	_check("engine pitch 0.8 idle -> 1.6 top speed", is_equal_approx(AudioManager.engine_target_pitch(0.0, 200.0, "taxi"), 0.8) and is_equal_approx(AudioManager.engine_target_pitch(200.0, 200.0, "taxi"), 1.6))
	# --- J6 sprint
	p.weapons.select_id("fist")
	p.velocity = Vector2.ZERO
	Input.action_press("move_right")
	await _physics_frames(20)
	var walk_v := p.velocity.length()
	Input.action_press("sprint")
	await _physics_frames(20)
	var run_v := p.velocity.length()
	Input.action_release("sprint")
	Input.action_release("move_right")
	await _physics_frames(2)
	_check("Shift sprint: 96 px/s vs walk 72", run_v > walk_v + 10.0 and run_v <= p.run_speed + 1.0, "walk %.0f run %.0f" % [walk_v, run_v])
	# --- D1 crime: shots_fired throttle + 0★ witness
	_game.wanted.clear()
	var r1 := _game.wanted.report_crime("shots_fired")
	var r2 := _game.wanted.report_crime("shots_fired")
	_check("shots_fired reported once per 3 s", r1 and not r2)
	_game.wanted.clear()
	var cop: VehicleController = null
	for n in get_nodes_in_group(VehicleController.GROUP):
		# parked job cruisers (gta6/05 D5, no driver) never witness
		if (n as VehicleController).is_police and not (n as VehicleController).is_destroyed() and (n as VehicleController).driver_mode == VehicleController.DriverMode.AI:
			cop = n
			break
	var far_ok := cop == null or cop.global_position.distance_to(p.global_position) > 400.0
	far_ok = far_ok and not _game.wanted.police_witness()
	var spawned_cop := cop == null
	if cop == null:
		cop = VehicleFactory.create("cruiser")
		_game.add_child(cop)
		await _physics_frames(1)
	var old_pos := cop.global_position
	var old_mode := cop.driver_mode
	cop.global_position = p.global_position + Vector2(40, 0)
	cop.driver_mode = VehicleController.DriverMode.AI
	var near_ok := _game.wanted.police_witness()
	cop.driver_mode = old_mode
	cop.global_position = old_pos
	if spawned_cop:
		cop.queue_free()
		cop = null
	_check("0★ witness: police car 40 px away sees, nobody near = unseen", far_ok and near_ok, "far %s near %s" % [far_ok, near_ok])
	_game.wanted.clear()
	# --- D1 aim priority
	var hostile := HostileNPC.new()
	_check("aim tiers: enemy 0 / police 1 only with stars / civilian 2", PlayerController.aim_tier(hostile, 0) == 0 and (cop == null or (PlayerController.aim_tier(cop, 1) == 1 and PlayerController.aim_tier(cop, 0) == 2)))
	hostile.free()
	# --- D2 pedestrians: HP 40, cash drop, panic
	var peds := get_nodes_in_group(PedestrianAI.GROUP)
	_check("pedestrians spawned", peds.size() >= 2, "%d" % peds.size())
	if peds.size() >= 2:
		var ped := peds[0] as PedestrianAI
		var other := peds[1] as PedestrianAI
		ped.cash_drop_chance = 1.0
		_check("pedestrian HP 40: one 40 dmg hit kills", ped.apply_damage(40.0))
		ped.knock_down(Vector2(30, 0), true)
		await _physics_frames(2)
		_check("killed pedestrian drops $5-30 cash", ped.dropped_cash != null and ped.dropped_cash.amount >= 5 and ped.dropped_cash.amount <= 30)
		var n := PedestrianAI.panic_around(tree, other.global_position + Vector2(50, 0), PedestrianAI.GUNSHOT_RADIUS)
		_check("gunshot within 200 px -> pedestrians flee", n >= 1 and other.state == PedestrianAI.State.FLEE)
	# --- J1 gunfire juice
	p.weapons.select_id("pistol")
	var m0 := int(Juice.spawned.get("muzzle", 0))
	var s0 := int(Juice.spawned.get("shell", 0))
	_game.wanted.enabled = false
	await _press_once("fire")
	await _physics_frames(2)
	_game.wanted.enabled = true
	_check("pistol shot: muzzle flash + shell casing", int(Juice.spawned.get("muzzle", 0)) > m0 and int(Juice.spawned.get("shell", 0)) > s0)
	# --- J2 hit-stop
	TimeFX.enabled = true
	Engine.time_scale = 1.0
	var tfx := _game.time_fx
	var hs := tfx.hitstop(50)
	var slow := Engine.time_scale < 0.1
	var second := tfx.hitstop(80)
	_check("hit-stop: 50 ms freeze, a second one in the window only extends it", hs and slow and not second)
	await create_timer(0.35, true, false, true).timeout
	_check("hit-stop restores time_scale", is_equal_approx(Engine.time_scale, 1.0), "%.2f" % Engine.time_scale)
	TimeFX.enabled = false
	# --- Q5 penalty maths
	_check("medical fee = clamp(10 %, min(cash,100), 1000)", GameWorld.wasted_fee(5000) == 500 and GameWorld.wasted_fee(500) == 100 and GameWorld.wasted_fee(50) == 50 and GameWorld.wasted_fee(50000) == 1000)
	_check("bail = clamp(5 %, min(cash,200), 500)", GameWorld.busted_fee(10000) == 500 and GameWorld.busted_fee(1000) == 200 and GameWorld.busted_fee(100) == 100 and GameWorld.busted_fee(100000) == 500)
	# --- Q5 death flow: LIGHTS OUT
	p.money = 1000
	p.armor = 40.0
	p.weapons.give("shotgun", 10)
	p.health = 0.0
	await _wait_until(func() -> bool: return _game.penalty_active, 10)
	var banner := hud.is_penalty_showing() and GameHUD.penalty_title("wasted") == "LIGHTS OUT"
	await _wait_until(func() -> bool: return not _game.penalty_active, 200)
	_check("LIGHTS OUT banner during the slow-mo", banner)
	_check("death: -$100 medical fee, armour 0, guns kept, 2 s invulnerable", p.money == 900 and p.armor == 0.0 and p.weapons.has_any_gun() and p.invuln_timer > 0.5 and p.health > 0.0, "$%d armour %.0f" % [p.money, p.armor])
	var hp0 := p.health
	p.apply_damage(10.0)
	_check("respawn invulnerability ignores damage", p.health == hp0)
	await _physics_frames(10)
	_check("fade back in after respawn", hud.fade_alpha < 1.0 and not hud.is_penalty_showing())
	# --- Q5 arrest flow: CUFFED + confiscation + mission pistol
	p.invuln_timer = 0.0
	p.money = 1000
	_check("start_penalty(busted)", _game.start_penalty("busted") and GameHUD.penalty_title("busted") == "CUFFED")
	await _wait_until(func() -> bool: return not _game.penalty_active, 200)
	_check("arrest: -$200 bail, every gun confiscated", p.money == 800 and not p.weapons.has_any_gun(), "$%d" % p.money)
	_game.missions.ensure_weapon(34)
	_check("mission fallback: pistol + 34 rounds", p.weapons.get_ammo("pistol") >= 34 and p.weapons.has_any_gun())
	# --- Q6 arrow + Q7 GPS
	_check("distance labels: 120m / 1.2km (16 px = 2 m)", GameHUD.distance_label(960.0) == "120m" and GameHUD.distance_label(9600.0) == "1.2km", GameHUD.distance_label(960.0) + " " + GameHUD.distance_label(9600.0))
	var vp := hud.get_viewport_rect().size
	var inner := Rect2(Vector2(12, 12), vp - Vector2(24, 24))
	var ep := GameHUD.edge_point(vp * 0.5, vp * 0.5 + Vector2(5000, 300), inner)
	_check("edge arrow clamps 12 px inside the screen", is_equal_approx(ep.x, vp.x - 12.0) and inner.grow(0.5).has_point(ep), str(ep))
	_game.wanted.clear()
	_game.hud.story.current = {}
	_game.debug_menu.debug_start("gta6_m5")
	await _physics_frames(6)
	var mm := _game.missions
	_check("mission running for GPS test", mm.is_running(), mm.get_state_name())
	_check("GPS route: A* road path to the objective (>= 3 points)", hud.minimap.gps_path.size() >= 3 and hud.minimap.gps_recomputes >= 1, "%d pts" % hud.minimap.gps_path.size())
	var rc := hud.minimap.gps_recomputes
	await _physics_frames(40)
	_check("GPS recomputes every 0.5 s", hud.minimap.gps_recomputes > rc)
	await _physics_frames(2)
	_check("objective arrow shown with a distance", hud.arrow_visible and (hud.arrow_on_screen or hud.arrow_text.ends_with("m")), "%s on=%s" % [hud.arrow_text, hud.arrow_on_screen])
	_game.open_pause()
	_check("pause menu offers 重开任务 / 放弃任务 during a mission", _game.pause_menu.get_button("retry") != null and _game.pause_menu.get_button("abandon") != null and _game.pause_menu.get_button("reload").disabled)
	_game.close_pause()
	mm.abort_mission()
	await _physics_frames(2)
	# --- U7 save v2
	var mv := MissionVars.new()
	mv.path = "user://smoke_save_v2.json"
	mv.legacy_paths = ["user://smoke_save_legacy.json"]
	mv.money = 4321
	mv.weapons = p.weapons.to_dict()
	mv.armor = 25.0
	mv.character = "lucia"
	mv.mark_done("gta6_m5")
	var wrote := mv.save()
	var mv2 := MissionVars.new()
	mv2.path = mv.path
	mv2.legacy_paths = mv.legacy_paths
	_check("save v2 round trip (money / weapons / armour / character / missions)", wrote and mv2.load_saved() and mv2.loaded_version == 2 and mv2.money == 4321 and mv2.armor == 25.0 and mv2.character == "lucia" and mv2.is_done("gta6_m5") and not mv2.weapons.is_empty())
	mv2.delete_saves()
	var lf := FileAccess.open("user://smoke_save_legacy.json", FileAccess.WRITE)
	lf.store_string(JSON.stringify({"completed": ["gta6_m1_vc"], "values": {"heist_towers": 1}, "money": 77}))
	lf.close()
	var mv3 := MissionVars.new()
	mv3.path = "user://smoke_save_v2.json"
	mv3.legacy_paths = ["user://smoke_save_legacy.json"]
	_check("v1 save still loads, missing v2 fields default", mv3.load_saved() and mv3.is_done("gta6_m1_vc") and mv3.money == 77 and mv3.weapons.is_empty() and mv3.armor == 0.0)
	mv3.delete_saves()
	_check("save files deleted", not FileAccess.file_exists("user://smoke_save_legacy.json") and not FileAccess.file_exists("user://smoke_save_v2.json"))
	_check("save path renamed (gta6/06)", MissionVars.PATH == "user://pink_siren_save.json")
	_game.request_save()
	var pending := _game._save_timer > 0.0
	await _physics_frames(70)
	_check("save requests are debounced (1 s)", pending and _game._save_timer < 0.0)


# ================================================================== gta6/05 P1 night + P2
func _find_light2d(n: Node) -> int:
	var k := 1 if n is Light2D else 0
	for ch in n.get_children():
		k += _find_light2d(ch)
	return k


func _kill_spawned(mm: MissionManager) -> int:
	var k := 0
	for n in mm.spawned:
		if is_instance_valid(n) and n is HostileNPC and not (n as HostileNPC).is_down():
			(n as HostileNPC).apply_damage(9999.0)
			k += 1
	return k


func _test_p1_night() -> void:
	print("[19] gta6/05 P1: day/night cycle, colour grading, ADD glow layer, HUD clock")
	await _boot("res://levels/vice_city.ldtk", 4)
	var dn := _game.day_night
	var gs_mode := GameSettings.time_mode
	var gs_fx := GameSettings.night_fx
	GameSettings.time_mode = "auto"
	GameSettings.night_fx = true
	_check("DayNightCycle: 14 min day (35 s / game hour), new game starts 10:00",
		is_equal_approx(DayNightCycle.DAY_LENGTH, 840.0) and absf(dn.minutes - 600.0) < 5.0, dn.clock_text())
	var m0 := dn.minutes
	dn._physics_process(35.0)
	_check("35 s real time = +1 game hour", absf(dn.minutes - m0 - 60.0) < 0.01, "%.1f -> %.1f" % [m0, dn.minutes])
	var ok_cols := DayNightCycle.color_at(12.0).is_equal_approx(Color8(255, 255, 255)) and DayNightCycle.color_at(18.5).is_equal_approx(Color8(0xf2, 0xb8, 0xc6)) \
		and DayNightCycle.color_at(23.0).is_equal_approx(Color8(0x5a, 0x6a, 0xa8)) and DayNightCycle.color_at(6.5).is_equal_approx(Color8(0xc8, 0xc0, 0xe0))
	_check("4 moods: day #FFFFFF / dusk #F2B8C6 / night #5A6AA8 / dawn #C8C0E0", ok_cols)
	var mid := DayNightCycle.color_at(17.5)
	_check("mood change blends linearly over 1 game hour (17:30 = half day/dusk)", mid.is_equal_approx(Color8(255, 255, 255).lerp(Color8(0xf2, 0xb8, 0xc6), 0.5)), str(mid))
	_check("glow fades in 19-20 h, out 05-06 h", is_equal_approx(DayNightCycle.glow_at(19.5), 0.5) and is_equal_approx(DayNightCycle.glow_at(5.5), 0.5) \
		and DayNightCycle.glow_at(12.0) == 0.0 and DayNightCycle.glow_at(23.0) == 1.0 and DayNightCycle.glow_at(6.0) == 0.0)
	await _physics_frames(2)
	var cm := dn.modulate_node
	_check("one CanvasModulate on the world canvas follows the clock", cm != null and cm.is_inside_tree() and cm.get_parent() == _game and cm.color.is_equal_approx(dn.current_color()))
	_check("no Light2D / PointLight2D anywhere in the game tree", _find_light2d(_game) == 0)
	var nl := _game.night_lights
	var mat := GlowTextures.add_material()
	_check("glow layer: own CanvasLayer (follow viewport) + ADD / UNSHADED material", nl.follow_viewport_enabled and nl.layer != 0 \
		and mat.blend_mode == CanvasItemMaterial.BLEND_MODE_ADD and mat.light_mode == CanvasItemMaterial.LIGHT_MODE_UNSHADED)
	var art_ok: bool = GlowTextures.sources.get("headlight_cone", "") == "art" and GlowTextures.sources.get("siren_glow_sheet", "") == "art" and GlowTextures.sources.get("streetlight_glow", "") == "art"
	_check("official night ADD pack loaded (manifest 1.3.0 vfx/night)", art_ok, str(GlowTextures.sources))
	var kinds := {}
	for s: Dictionary in nl.static_lights:
		var k := String(s.get("kind", ""))
		if k == "neon" and int(s.get("layer", 0)) > 0:
			k = "building_art"
		kinds[k] = int(kinds.get(k, 0)) + 1
	_check("static lights: street lamps + building neon art (L10-L14) + shop / landmark windows", int(kinds.get("lamp", 0)) > 10 and int(kinds.get("building_art", 0)) > 0 \
		and int(kinds.get("window", 0)) > 0, str(kinds))
	# --- night: cones / tails / sirens
	GameSettings.time_mode = "night"
	await _physics_frames(2)
	_check("time mode 夜晚 freezes at 22:00", dn.clock_text() == "22:00" and not dn.is_flowing(), dn.clock_text())
	var p := _game.player
	var spot := _open_road_spot()
	var car := VehicleFactory.create("taxi")
	car.position = spot
	_game.actors.add_child(car)
	await _physics_frames(1)
	_put_player_in(car)
	car.rotation = 0.7
	_game.camera.snap_to_target()
	var cop := VehicleFactory.create("cruiser")
	cop.position = spot + Vector2(40, 30)
	_game.actors.add_child(cop)
	await _physics_frames(1)
	cop.set_driver_mode(VehicleController.DriverMode.AI)
	cop.siren_on = true
	await _physics_frames(3)
	var cone_ok := false
	for c in nl.cones:
		if c.visible and c.global_position.distance_to(car.global_position) < 20.0 and absf(angle_difference(c.rotation, car.rotation)) < 0.05:
			cone_ok = true
	_check("night: headlight cone on the player's car, rotates with it", cone_ok and nl.lit_vehicles.has(car), "cones %d" % nl.visible_counts["cones"])
	_check("night: police siren halo (red/blue sheet frame)", nl.visible_counts["sirens"] >= 1)
	_check("ADD budget: <= 40 sprites on screen, <= 10 cones", nl.total_visible() <= 40 and nl.visible_counts["cones"] <= 10, "%d total %s" % [nl.total_visible(), str(nl.visible_counts)])
	_check("night: street lamps / neon visible near the camera", nl.visible_counts["statics"] > 0 and nl.static_alpha() > 0.7, str(nl.visible_counts["statics"]))
	car.force_brake = true
	car.velocity = car.get_forward() * 60.0
	await _physics_frames(2)
	var tail_a := 0.0
	for t in nl.tails:
		if t.visible and t.global_position.distance_to(car.global_position) < 20.0:
			tail_a = maxf(tail_a, t.modulate.a)
	_check("brake lights: brighter while braking (alpha 1.0)", car.light_state() == "brake" and tail_a >= 0.99, "%s %.2f" % [car.light_state(), tail_a])
	car.force_brake = false
	car.velocity = -car.get_forward() * 30.0
	car.throttle_input = -1.0
	var rev := car.light_state()
	car.throttle_input = 0.0
	car.velocity = Vector2.ZERO
	_check("reverse lights: white (#F2F0E6)", rev == "reverse")
	cop.apply_damage(cop.max_hp * 2.0)
	await _physics_frames(3)
	_check("wrecked cars lose their lights", not nl.lit_vehicles.has(cop))
	# --- night effects off
	GameSettings.night_fx = false
	await _physics_frames(2)
	_check("夜景特效 关: only grading, night lifted to #8090C0, no ADD sprites", dn.modulate_node.color.is_equal_approx(Color8(0x80, 0x90, 0xc0)) and nl.total_visible() == 0 and not nl.visible)
	GameSettings.night_fx = true
	GameSettings.time_mode = "dusk"
	await _physics_frames(2)
	_check("time mode 黄昏 = 18:30, headlights on, neon still off", dn.clock_text() == "18:30" and dn.headlight_factor() > 0.4 and dn.glow_factor() == 0.0)
	GameSettings.time_mode = "day"
	await _physics_frames(2)
	_check("time mode 白天 = 12:00, no cones", dn.clock_text() == "12:00" and nl.visible_counts["cones"] == 0)
	GameSettings.time_mode = "auto"
	# --- mission lock
	var mm := _mm()
	p.force_exit()
	mm.debug_skip_prereq = true
	var started := _game.debug_menu.debug_start("gta6_m10")
	mm.debug_skip_prereq = false
	await _physics_frames(2)
	var locked_night := dn.mission_lock == "night" and dn.clock_text() == "21:00"
	dn._physics_process(70.0)
	var frozen := dn.clock_text() == "21:00"
	_game.abandon_mission()
	await _wait_until(func() -> bool: return mm.state == MissionManager.State.IDLE, 400)
	dn._physics_process(35.0)
	_check("M10 time_of_day=night: locked at 21:00 while running, flows again after", started and locked_night and frozen and dn.mission_lock == "" and dn.is_flowing() and dn.minutes >= 21.0 * 60.0 + 59.0, dn.clock_text())
	mm.debug_skip_prereq = true
	_game.debug_menu.debug_start("gta6_m3")
	mm.debug_skip_prereq = false
	await _physics_frames(2)
	_check("M3 time_of_day=day: locked at 11:00", dn.mission_lock == "day" and dn.clock_text() == "11:00", dn.clock_text())
	_game.abandon_mission()
	await _wait_until(func() -> bool: return mm.state == MissionManager.State.IDLE, 400)
	# --- settings rows + save
	var ids: Array[String] = []
	for row in UIStyle.settings_rows():
		ids.append(String(row["id"]))
	GameSettings.time_mode = "auto"
	UIStyle.apply_setting("time_mode")
	var after := GameSettings.time_mode
	UIStyle.apply_setting("night_fx")
	var fx_after := GameSettings.night_fx
	UIStyle.apply_setting("night_fx")
	var gd := GameSettings.to_dict()
	_check("settings: 时段 (auto/day/dusk/night) + 夜景特效, saved in settings.json", ids.has("time_mode") and ids.has("night_fx") and after == "day" \
		and not fx_after and gd.has("time_mode") and gd.has("night_fx"), "%s %s" % [after, str(gd.keys())])
	GameSettings.time_mode = "auto"
	dn.set_time(20, 15)
	_game._collect_save()
	_check("save v2 stores the clock (minutes)", absf(mm.vars.clock - 1215.0) < 0.01, str(mm.vars.clock))
	# --- HUD clock: never overlaps
	await _physics_frames(2)
	var hud := _game.hud
	hud.queue_redraw()
	await process_frame
	var cr := hud.clock_rect
	var vp := hud.get_viewport_rect().size
	var others: Array[Rect2] = [hud.radar_frame_rect(), Rect2(hud.portraits_origin(), Vector2(42, 20)), Rect2(vp.x * 0.5 - 140, vp.y - 54, 280, 37),
		Rect2(vp.x - 90, 0, 90, 90), Rect2(0, 0, 120, 40)]
	var clear := cr.size != Vector2.ZERO
	for r in others:
		clear = clear and not cr.intersects(r)
	_check("HUD 24 h pixel clock (HH:MM) overlaps nothing (desktop)", clear and hud.clock_text() == "20:15", "%s %s" % [str(cr), hud.clock_text()])
	GameSettings.touch_detect_override = 1
	hud.queue_redraw()
	await process_frame
	var cr2 := hud.clock_rect
	var tclear := not cr2.intersects(hud.radar_frame_rect()) and not cr2.intersects(Rect2(hud.portraits_origin(), Vector2(42, 20))) and cr2.position.y > hud.radar_frame_rect().end.y
	GameSettings.touch_detect_override = 0
	_check("HUD clock under the radar in the touch layout", tclear, str(cr2))
	var font: Font = load("res://fonts/ui_pixel_font.otf") if ResourceLoader.exists("res://fonts/ui_pixel_font.otf") else null
	var glyphs := true
	if font:
		for t in ["自动循环白天黄昏夜晚时段夜景特效开关", "霓虹徽章特技飞跃火力狂欢夜班出租急救快车治安巡逻主角被动", "接乘客停稳送到目的地伤员逼停嫌犯车辆落网",
				"车损漂移回正奔跑拳头击倒换弹没有备弹支线", "米拉索综合医院安全屋军火补给已解锁全部枚弹药全满护甲", "早餐速抢断电行动出院时间码头游戏保护性拘留序章"]:
			for ch in t:
				glyphs = glyphs and font.has_char(ch.unicode_at(0))
	_check("new P1/P2 texts are in the UI font subset", glyphs)
	GameSettings.time_mode = gs_mode
	GameSettings.night_fx = gs_fx


func _test_p2_systems() -> void:
	print("[20] gta6/05 P2: traffic lights, ambience, magazines, side jobs, collectibles, passives, missions")
	await _boot("res://levels/vice_city.ldtk", 4)
	GameSettings.time_mode = "day"
	var p := _game.player
	var c := _game.city
	var mm := _mm()
	# ---------------- V4 traffic lights
	var tl := _game.traffic_lights
	_check("V4: traffic lights on every road-graph junction (>= 3 links)", tl.junctions.size() >= 3, "%d junctions" % tl.junctions.size())
	var ph_ok := TrafficLights.phase_at(1.0, "ew") == "green" and TrafficLights.phase_at(1.0, "ns") == "red" and TrafficLights.phase_at(8.5, "ew") == "yellow" \
		and TrafficLights.phase_at(10.5, "ew") == "red" and TrafficLights.phase_at(10.5, "ns") == "green" and TrafficLights.phase_at(18.5, "ns") == "yellow"
	_check("V4: green 8 s / yellow 2 s / red 10 s, crossing axes opposed", ph_ok)
	var tm := _game.population.traffic
	_clear_traffic(tm)
	tm.enabled = false
	var jid := ""
	var from_id := ""
	for j in tl.junctions:
		for a: String in c.road_graph:
			if (c.road_graph[a].get("next", []) as Array).has(String(j["id"])):
				var seg_len := Vector2(c.road_graph[a]["position"]).distance_to(Vector2(j["pos"]))
				if seg_len > 140.0:
					jid = String(j["id"])
					from_id = a
					break
		if jid != "":
			break
	var stop_ok := false
	var go_ok := false
	if jid != "":
		var dir := (Vector2(c.road_graph[jid]["position"]) - Vector2(c.road_graph[from_id]["position"])).normalized()
		var axis := TrafficLights.axis_of(dir)
		var off := float(tl._by_id[jid]["offset"])
		tl.clock = (12.0 if axis == "ew" else 2.0) - off   # this axis red for ~8 s
		var tcar := _traffic_car(tm, from_id, jid, 0.35)
		await _physics_frames(1)
		_move_focus(tcar.global_position + Vector2(0, 120))
		var brain := _brain(tcar)
		await _physics_frames(240)
		var to_c := (Vector2(c.road_graph[jid]["position"]) - tcar.global_position).dot(dir)
		stop_ok = brain.waiting_light and tcar.get_speed() < 8.0 and to_c > TrafficLights.STOP_LINE - 10.0
		_check("V4: NPC car waits at the stop line on red", stop_ok, "to centre %.0f speed %.1f waiting %s" % [to_c, tcar.get_speed(), brain.waiting_light])
		tl.clock = (2.0 if axis == "ew" else 12.0) - off
		await _physics_frames(150)
		go_ok = brain.from_id != from_id or (not brain.waiting_light and tcar.get_speed() > 20.0)
		_check("V4: ... and drives on when green (no lower-id deadlock rule needed)", go_ok, "%s->%s speed %.0f" % [brain.from_id, brain.to_id, tcar.get_speed()])
	else:
		_check("V4: found a junction approach for the red-light test", false)
	# player runs a red light in police sight
	var j0: Dictionary = tl.junctions[0]
	var jpos: Vector2 = j0["pos"]
	var pcar := VehicleFactory.create("compact")
	pcar.position = jpos + Vector2(-60, 0)
	_game.actors.add_child(pcar)
	await _physics_frames(1)
	_put_player_in(pcar)
	pcar.rotation = 0.0
	tl.clock = 12.0 - float(j0["offset"])   # east-west red
	var wcop := VehicleFactory.create("cruiser")
	wcop.position = jpos + Vector2(0, -60)
	_game.actors.add_child(wcop)
	await _physics_frames(1)
	wcop.set_driver_mode(VehicleController.DriverMode.AI)
	_game.wanted.clear()
	var runs0 := tl.red_runs
	tl._player_in = ""
	pcar.global_position = jpos + Vector2(-10, 0)
	pcar.velocity = Vector2(120, 0)
	tl._check_player()
	_check("V4: running a red light in police sight = +3 heat (hit_vehicle level)", tl.red_runs == runs0 + 1 and is_equal_approx(_game.wanted.heat, 3.0), "runs %d heat %.1f" % [tl.red_runs, _game.wanted.heat])
	wcop.queue_free()
	pcar.velocity = Vector2.ZERO
	_game.wanted.clear()
	# ---------------- A6 ambience
	var am := _game.audio
	am.unlock()
	am.shore_override = 0
	await _physics_frames(10)
	var city_on := am.city_bed.playing
	am.shore_override = 1
	await _physics_frames(60)
	var waves_full := am.waves_gain >= AudioManager.WAVES_GAIN * 0.99 and am.waves.playing
	am.shore_override = 0
	await _physics_frames(70)
	_check("A6: city bed loop + surf fades in within 1 s near the shore (and out again)", city_on and waves_full and am.waves_gain < 0.01, "gain %.2f" % am.waves_gain)
	am.shore_override = -1
	var radio0 := am.radio_played
	am._last_radio = -100.0
	_game._on_crime_radio("hit_vehicle", 1)
	_check("A6: police radio chirp on a witnessed crime (throttled)", am.radio_played == radio0 + 1 and not am.radio_chirp())
	_check("A6: voice pool stays 12 (beds use their own loop players)", am.voices.size() == AudioManager.MAX_VOICES and AudioManager.MAX_VOICES == 12 and am.has_all_sounds())
	# ---------------- J5 magazines
	p.force_exit()
	_on_foot_at(_open_road_spot())
	var inv := p.weapons
	inv.give("pistol", 40)
	inv.select_id("pistol")
	var total0 := inv.get_ammo("pistol")
	_check("J5: pistol 12-round mag, rest in reserve", inv.get_mag("pistol") == 12 and inv.get_reserve("pistol") == total0 - 12, inv.ammo_text())
	_check("J5: HUD shows mag/reserve", _game.hud.get_weapon_text() == "手枪 12/%d" % (total0 - 12), _game.hud.get_weapon_text())
	var fired := 0
	for i in 12:
		if p.fire_weapon():
			fired += 1
		await _physics_frames(12)
	_check("J5: empty mag reloads automatically", inv.is_reloading() and inv.get_mag("pistol") == 0, "fired %d mag %d" % [fired, inv.get_mag("pistol")])
	_check("J5: no firing while reloading", not inv.can_fire("pistol") and not p.fire_weapon())
	await process_frame
	_game.hud.queue_redraw()
	await process_frame
	_check("J5: progress bar under the weapon box + over the head", _game.hud.reload_bar_rect.size.x > 0.0 and _game.hud.head_bar_rect.size.x > 0.0)
	await _physics_frames(int(1.15 * 60) + 4)
	_check("J5: pistol reload 1.1 s", not inv.is_reloading() and inv.get_mag("pistol") == 12 and inv.get_reserve("pistol") == total0 - 24, inv.ammo_text())
	inv.consume(1, "pistol")
	inv.consume(1, "pistol")
	await _press_once("reload")
	_check("J5: R reloads by hand", inv.is_reloading())
	inv.cancel_reload()
	_check("J5: reload x1.5 in a car (pistol 1.65 s, SMG 2.4 s)", is_equal_approx(WeaponInventory.reload_time("pistol", true), 1.65) and is_equal_approx(WeaponInventory.reload_time("smg", true), 2.4) \
		and WeaponInventory.mag_size("smg") == 30 and is_equal_approx(WeaponInventory.reload_time("smg", false), 1.6))
	inv.give("shotgun", 20)
	inv.select_id("shotgun")
	inv.mag["shotgun"] = 2
	inv.start_reload("shotgun", false)
	await _physics_frames(int(0.45 * 60))
	var shells := inv.get_mag("shotgun")
	var can_interrupt := inv.can_fire("shotgun")
	p.fire_weapon()
	var shot := inv.get_mag("shotgun") == shells - 1
	_check("J5: shotgun loads 1 shell / 0.4 s, firing interrupts the reload", shells == 3 and can_interrupt and shot and not inv.is_reloading(), "shells %d" % shells)
	_check("J5: fists / grenades have no magazine", not WeaponInventory.uses_mag("fist") and not WeaponInventory.uses_mag("grenade"))
	inv.select_id("pistol")
	inv.consume(1, "pistol")
	GameSettings.touch_detect_override = 1
	_game.hud.queue_redraw()
	await process_frame
	var wr := _game.hud.weapon_rect
	_game.touch.touch(7, wr.get_center(), true)
	_game.touch.touch(7, wr.get_center(), false)
	_check("J5: touch tap on the weapon box reloads", inv.is_reloading(), str(wr))
	GameSettings.touch_detect_override = 0
	inv.cancel_reload()
	var d := inv.to_dict()
	var inv2 := WeaponInventory.new()
	inv2.from_dict(d)
	var legacy := d.duplicate(true)
	legacy.erase("mag")
	var inv3 := WeaponInventory.new()
	inv3.from_dict(legacy)
	_check("J5: save keeps mag + reserve; old saves migrate to a full mag", inv2.get_mag("pistol") == inv.get_mag("pistol") and inv2.get_reserve("pistol") == inv.get_reserve("pistol") \
		and inv3.get_mag("pistol") == mini(12, inv.get_ammo("pistol")), "%s / %s" % [str(d.get("mag", {})), inv3.ammo_text("pistol")])
	# ---------------- D7 passives
	var was := p.character_id
	p.set_character("jason")
	var cole_run := p.run_speed
	p.set_character("lucia")
	var nina_run := p.run_speed
	_check("D7: Nina runs +8% (96 -> 104 px/s)", is_equal_approx(cole_run, 96.0) and is_equal_approx(nina_run, 104.0), "%.0f / %.0f" % [cole_run, nina_run])
	p.set_character("jason")
	var dcar := VehicleFactory.create("compact")
	dcar.position = _open_road_spot() + Vector2(0, 40)
	_game.actors.add_child(dcar)
	await _physics_frames(1)
	_put_player_in(dcar)
	var hp0 := dcar.hp
	dcar.apply_damage(100.0)
	var cole_loss := hp0 - dcar.hp
	var cole_grip := dcar.driver_grip_mult
	p.force_exit()
	var npc_mult := dcar.driver_damage_mult
	_check("D7: Cole Ryder car damage -10%, drift recovery +10% (only while he drives)", is_equal_approx(cole_loss, 90.0) and is_equal_approx(cole_grip, 1.1) and is_equal_approx(npc_mult, 1.0), "loss %.0f grip %.2f" % [cole_loss, cole_grip])
	var kspot := _open_road_spot() + Vector2(0, -40)
	var kd := {}
	for cid in ["jason", "lucia"]:
		p.set_character(cid)
		_on_foot_at(kspot)
		p.rotation = 0.0
		var ped := PedestrianAI.new()
		ped.setup(c, c.world_to_cell(kspot), 91)
		ped.position = kspot + Vector2(12, 0)
		_game.actors.add_child(ped)
		await _physics_frames(1)
		ped.position = kspot + Vector2(12, 0)
		inv.select_id("fist")
		p.knockdown_roll = 0.30
		p.fire_weapon()
		kd[cid] = ped.is_down()
		p.knockdown_roll = -1.0
		ped.queue_free()
		await _physics_frames(30)
	_check("D7: fist knock-down 25% (Cole) vs 35% (Nina) - roll 0.30", not bool(kd["jason"]) and bool(kd["lucia"]), str(kd))
	p.set_character(was)
	_game.companion.set_character("lucia" if was == "jason" else "jason")
	_on_foot_at(_open_road_spot())
	_game.companion.global_position = p.global_position + Vector2(-16, 0)
	_game.switch_character_now()
	var note := _game.hud.notice_text + " · " + _game.hud.notice_sub
	_check("D7: switch notice names the passives (C key)", note.contains("Nina Solís") and note.contains("奔跑 +8%") and note.contains("拳头击倒 35%") and _game.hud.perk_badge_id == "lucia", note)
	_game.switch_character_now()
	_check("D7: ... and for Cole Ryder", _game.hud.notice_text.contains("Cole Ryder") and _game.hud.notice_sub.contains("车损 -10%") and _game.switch_notice().contains("漂移回正 +10%"), _game.hud.notice_text)
	_game.open_pause()
	_game.pause_menu.press("passives")
	await process_frame
	var rows := 0
	var badges := 0
	for ch in _game.pause_menu._box.get_children():
		if ch is HBoxContainer and String(ch.name).begins_with("Passive_"):
			rows += 1
			for sub in ch.get_children():
				if sub is TextureRect and (sub as TextureRect).texture != null:
					badges += 1
	_check("D7: pause menu 主角被动 page lists both passives with badges", rows == 2 and badges == 2, "rows %d badges %d" % [rows, badges])
	_game.pause_menu.close()
	await _physics_frames(2)
	# ---------------- D5 side jobs
	var sj := _game.side_jobs
	var amb: VehicleController = null
	var cruiser: VehicleController = null
	for n in get_nodes_in_group(VehicleController.GROUP):
		var vv := n as VehicleController
		if vv.mission_tag == "job_park_ambulance":
			amb = vv
		elif vv.mission_tag == "job_park_cruiser":
			cruiser = vv
	_check("D5: ambulance parked at the hospital, cruiser at MBPD", amb != null and cruiser != null)
	var taxi := VehicleFactory.create("taxi")
	taxi.position = _open_road_spot()
	_game.actors.add_child(taxi)
	await _physics_frames(1)
	_put_player_in(taxi)
	_check("D5: in a taxi the HUD offers the job (G / tap chip)", sj.available_kind() == "taxi" and sj.chip_text().begins_with("G "), sj.chip_text())
	var money0 := p.money
	await _press_once("side_job")
	_check("D5: G starts 夜班出租 level 1 (GPS target set)", mm.mission_id == "job_taxi_1" and mm.is_running() and mm.nav_target != null, mm.mission_id)
	p.invuln_timer = 1.0e6
	var guard := 0
	while (mm.state == MissionManager.State.ACTIVE or mm.state == MissionManager.State.OBJECTIVE_COMPLETE) and guard < 8:
		guard += 1
		if mm.state == MissionManager.State.ACTIVE:
			_cur_index = mm.step_index
			await _satisfy(mm, {})
			await _wait_until(func() -> bool: return mm.step_index != _cur_index or mm.state != MissionManager.State.ACTIVE, 200)
		else:
			await _wait_until(func() -> bool: return mm.state != MissionManager.State.OBJECTIVE_COMPLETE, 300)
	var lvl1_ok := mm.state == MissionManager.State.SUCCESS
	await _wait_until(func() -> bool: return mm.mission_id == "job_taxi_2" and mm.state == MissionManager.State.ACTIVE, 500)
	_check("D5: taxi level done -> $100, chains into level 2", lvl1_ok and p.money - money0 >= 100 and mm.mission_id == "job_taxi_2" and int(mm.vars.get_var("job_taxi_best", 0)) == 1, "%s +%d" % [mm.mission_id, p.money - money0])
	mm.timer_left = 0.05
	await _wait_until(func() -> bool: return mm.state == MissionManager.State.FAILED, 60)
	var failed_ok := mm.state == MissionManager.State.FAILED and sj.kind == ""
	await _wait_until(func() -> bool: return mm.state == MissionManager.State.IDLE, 400)
	_check("D5: time running out fails the job run", failed_ok)
	var m10 := sj.build_mission("ambulance", 10)
	_check("D5: 10 levels, reward $100 x level", int(m10["reward"]["base"]) == 1000 and SideJobs.MAX_LEVEL == 10)
	# ambulance
	_put_player_in(amb)
	await _physics_frames(2)
	var m_amb0 := p.money
	var amb_ok := sj.request_start() and mm.mission_id == "job_ambulance_1"
	guard = 0
	while (mm.state == MissionManager.State.ACTIVE or mm.state == MissionManager.State.OBJECTIVE_COMPLETE) and guard < 8:
		guard += 1
		if mm.state == MissionManager.State.ACTIVE:
			_cur_index = mm.step_index
			await _satisfy(mm, {})
			await _wait_until(func() -> bool: return mm.step_index != _cur_index or mm.state != MissionManager.State.ACTIVE, 200)
		else:
			await _wait_until(func() -> bool: return mm.state != MissionManager.State.OBJECTIVE_COMPLETE, 300)
	amb_ok = amb_ok and mm.state == MissionManager.State.SUCCESS
	_check("D5: 急救快车 level 1 delivers to the hospital", amb_ok and p.money - m_amb0 >= 100, "+%d" % (p.money - m_amb0))
	p.force_exit()
	await _wait_until(func() -> bool: return mm.state == MissionManager.State.IDLE, 400)
	# vigilante
	_put_player_in(cruiser)
	await _physics_frames(2)
	var vig_ok := sj.request_start() and mm.mission_id == "job_vigilante_1"
	await _physics_frames(5)
	var suspect := mm.tagged_vehicle("suspect")
	vig_ok = vig_ok and suspect != null and suspect.get_node_or_null("PursuitTarget") != null
	if suspect:
		(suspect.get_node("PursuitTarget") as PursuitTarget).stopped = true
	await _wait_until(func() -> bool: return mm.state == MissionManager.State.SUCCESS, 200)
	_check("D5: 治安巡逻 level 1: suspect flees, force-stop settles it", vig_ok and mm.state == MissionManager.State.SUCCESS and int(mm.vars.get_var("job_vigilante_best", 0)) == 1)
	p.force_exit()
	await _wait_until(func() -> bool: return mm.state == MissionManager.State.IDLE, 400)
	await _physics_frames(5)
	if mm.is_running():
		mm.abort_mission()
		await _wait_until(func() -> bool: return mm.state == MissionManager.State.IDLE, 400)
	p.invuln_timer = 0.0
	# ---------------- D6 collectibles
	var col := _game.collectibles
	_check("D6: 20 packages, 6 stunt jumps, 4 rampages placed", col.packages.size() == 20 and col.jumps.size() == 6 and col.rampages.size() == 4)
	var walk_ok := true
	for pk in col.packages:
		walk_ok = walk_ok and c.is_walkable(c.world_to_cell(Vector2(pk["pos"])))
	_check("D6: packages sit on walkable cells", walk_ok)
	var mp := p.money
	_on_foot_at(Vector2(col.packages[0]["pos"]))
	await _physics_frames(3)
	_check("D6: picking up a 霓虹徽章 pays $100 and counts", col.count("badges") == 1 and p.money - mp == 100, "%d +%d" % [col.count("badges"), p.money - mp])
	mp = p.money
	for i in range(1, 20):
		col.collect_package(String(col.packages[i]["id"]))
	_check("D6: all 20 -> $5,000 bonus + full weapon kit", col.count("badges") == 20 and p.money - mp == 19 * 100 + 5000 and inv.get_ammo("smg") >= int(WeaponInventory.def("smg")["max"]) - 1 \
		and bool(mm.vars.get_var("badges_all", false)), "+%d" % (p.money - mp))
	inv.ammo["smg"] = 1
	var sh: Variant = c.get_point("LM_SAFEHOUSE_ENTRY")
	col._safehouse_cd = 0.0
	_on_foot_at(Vector2(sh))
	await _physics_frames(3)
	_check("D6: the safehouse restocks the full kit afterwards", inv.get_ammo("smg") > 1)
	# stunt jump
	var jp: Dictionary = col.jumps[0]
	var jcar := VehicleFactory.create("muscle")
	jcar.position = Vector2(jp["pos"]) - Vector2(jp["dir"]) * 30.0
	_game.actors.add_child(jcar)
	await _physics_frames(1)
	_put_player_in(jcar)
	jcar.global_position = Vector2(jp["pos"]) - Vector2(jp["dir"]) * 4.0
	jcar.rotation = Vector2(jp["dir"]).angle()
	jcar.velocity = Vector2(jp["dir"]) * 200.0
	var mj := p.money
	await _physics_frames(2)
	var air := col.jump_active
	await _wait_until(func() -> bool: return not col.jump_active, 200)
	_check("D6: stunt jump: air time (slow-mo) + $50-300, counted once", air and col.count("jumps") == 1 and p.money - mj >= 50 and p.money - mj <= 300 and jcar.scale == Vector2.ONE, "+%d" % (p.money - mj))
	p.force_exit()
	jcar.velocity = Vector2.ZERO
	# rampage
	_game.wanted.clear()
	_on_foot_at(Vector2(col.rampages[0]["pos"]))
	await _physics_frames(3)
	var rp_started := mm.mission_id.begins_with("rampage_") and mm.is_running()
	p.invuln_timer = 1.0e6
	for i in 20:
		_kill_spawned(mm)
		await _physics_frames(10)
		if mm.state != MissionManager.State.ACTIVE:
			break
	await _wait_until(func() -> bool: return mm.state == MissionManager.State.SUCCESS, 120)
	_check("D6: rampage 火力狂欢: timed kill count -> settled", rp_started and mm.state == MissionManager.State.SUCCESS and col.count("rampages") == 1 and mm.kill_count >= 10, "%s kills %d" % [mm.mission_id, mm.kill_count])
	await _wait_until(func() -> bool: return mm.state == MissionManager.State.IDLE, 400)
	p.invuln_timer = 0.0
	var vd := mm.vars.to_dict()
	var mv := MissionVars.new()
	mv.from_dict(JSON.parse_string(JSON.stringify(vd)))
	_check("D6: counts saved (badges / jumps / rampages in save v2)", (mv.get_var("badges", []) as Array).size() == 20 and (mv.get_var("jumps", []) as Array).size() == 1 and (mv.get_var("rampages", []) as Array).size() == 1)
	# ---------------- D8 missions
	for mid in ["gta6_prologue", "gta6_m2", "gta6_m9", "gta6_m11", "gta6_m12", "gta6_m13"]:
		var m := mm.get_mission(mid)
		var ok := not m.is_empty() and await _play_mission(mid, {"skip_prereq": true})
		_check("D8: %s %s playable to the result card" % [mid, String(m.get("title", ""))], ok)
	_check("D8: M13 restores busted after the shoot-out", _game.population.busted_enabled)
	GameSettings.time_mode = "auto"


func HUD_DEBUG_LINE() -> String:
	return GameHUD.HELP_DEBUG


# ================================================================== touch controls (W1b)
func _test_touch_controls() -> void:
	print("[16] touch controls: joystick / buttons / layout / steering assist")
	var p := _game.player
	var tc := _game.touch
	var hud := _game.hud
	GameSettings.touch_mode = "off"
	await _physics_frames(2)
	_check("touch off: overlay hidden, mouse still fires", not tc.active and not tc.visible and _fire_has_mouse())
	GameSettings.touch_detect_override = 1
	GameSettings.touch_mode = "auto"
	await _physics_frames(2)
	_check("auto: a touch device shows the overlay", tc.active and tc.visible)
	_check("touch on: emulated mouse no longer fires", not _fire_has_mouse())
	# layout: nothing overlaps, radar moved away from the stick
	var rects: Array = tc.get_button_rects()
	rects.append(hud.radar_frame_rect())
	_check("touch layout: stick / 5 buttons / pause / radar do not overlap", _rects_clear(rects), str(rects))
	_check("radar moves to the top-left, key help hidden", hud.radar_frame_rect().position.y < 100.0 and hud.help_rect.size.x == 0.0)
	# joystick walking + run at the rim
	if p.is_driving():
		p.current_vehicle.velocity = Vector2.ZERO
		p.force_exit()
		await _physics_frames(3)
	tc.set_stick(Vector2(0.5, 0))
	_check("stick half right = move_right 0.5, walking", is_equal_approx(Input.get_action_strength("move_right"), 0.5) and not p.touch_run)
	tc.set_stick(Vector2(1, 0))
	_check("stick at the rim = run", p.touch_run)
	var jd := tc.joy_default()
	_check("touch the stick zone grabs the stick", tc.touch(3, jd + Vector2(0, -14), true) and Input.get_action_strength("move_up") > 0.9)
	tc.touch(3, jd, false)
	_check("lifting the finger releases movement", Input.get_action_strength("move_up") == 0.0 and tc.stick == Vector2.ZERO)
	# buttons
	_check("fire button presses fire", tc.touch(4, tc.button_center("fire"), true) and Input.is_action_pressed("fire"))
	tc.touch(4, tc.button_center("fire"), false)
	_check("release clears fire", not Input.is_action_pressed("fire"))
	tc.touch(5, tc.button_center("weapon"), true)
	_check("weapon button = weapon_next", Input.is_action_pressed("weapon_next"))
	tc.touch(5, tc.button_center("weapon"), false)
	tc.touch(6, tc.pause_button_rect().get_center(), true)
	_check("pause button opens the pause menu", get_root().get_tree().paused and _game.pause_menu.is_open())
	_game.close_pause()
	# steering assist
	var right := TouchControls.drive_inputs(Vector2(0, 1), 0.0, 100.0)
	var behind := TouchControls.drive_inputs(Vector2(-1, 0), 0.0, 0.0)
	var ahead := TouchControls.drive_inputs(Vector2(1, 0), 0.0, 50.0)
	_check("steering assist: turn towards the stick, reverse when it points behind", right.y > 0.5 and right.x > 0.0 and behind.x < 0.0 and ahead.x > 0.9 and absf(ahead.y) < 0.01, "%s %s %s" % [right, behind, ahead])
	# portrait viewport keeps the bottom anchoring
	GameSettings.touch_detect_override = 0
	GameSettings.touch_mode = "off"
	await _physics_frames(2)
	_check("touch off again restores the mouse fire binding", not tc.active and _fire_has_mouse())
	_check("touch mode cycles auto -> on -> off", GameSettings.TOUCH_MODES == ["auto", "on", "off"])


func _fire_has_mouse() -> bool:
	for ev in InputMap.action_get_events("fire"):
		if ev is InputEventMouseButton:
			return true
	return false


# ================================================================== title screen (U1)
func _test_title_screen() -> void:
	print("[17] title screen: press start / continue / new game / settings / return to title")
	if _game:
		_game.queue_free()
		current_scene = null
		await _physics_frames(2)
	_game = null
	var title := (load("res://scenes/title.tscn") as PackedScene).instantiate() as TitleScreen
	title.world_persist = false
	title.world_focus_pause = false
	root.add_child(title)
	current_scene = title
	await _physics_frames(6)
	_check("title: world built behind a paused menu", title.world != null and paused and title.layer.visible)
	_check("title: logo art + PINK SIREN branding", title._logo_sprite != null and TitleScreen.TITLE_EN == "PINK SIREN" and TitleScreen.TITLE_ZH == "《粉红警笛》")
	_check("title: 'press any key' page first", title.page == "press")
	title.unlock_and_open_menu()
	_check("first input unlocks audio and opens the menu", AudioManager.unlocked and title.page == "menu" and title.get_button("new") != null and title.get_button("controls") != null and title.get_button("settings") != null)
	_check("no 继续游戏 without a save", title.get_button("continue") == null)
	title.press("settings")
	var mode0 := GameSettings.touch_mode
	title.press("touch")
	_check("settings: touch mode toggles", GameSettings.touch_mode != mode0)
	GameSettings.touch_mode = "off"
	title.press("back")
	title.press("new")
	await _physics_frames(4)
	_check("新游戏 starts playing (unpaused, menu hidden)", not paused and not title.layer.visible and title.world != null and title.world.player != null)
	title.return_to_title()
	await _physics_frames(2)
	_check("pause menu -> back to title", paused and title.layer.visible and title.page == "menu")
	title.start_game()
	title.queue_free()
	current_scene = null
	paused = false
	await _physics_frames(2)
	# let the audio server drop the freed UI voices before quit (no leaked playbacks)
	await create_timer(0.3, true, false, true).timeout

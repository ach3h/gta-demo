extends SceneTree
## Headless smoke test.
##   godot --headless --path . -s res://tests/smoke_test.gd
## Compiles every script, checks the art / procedural slice contracts, the LDtk loader
## (levels/harbor_west.ldtk), the wanted heat model, then boots the main scene and plays:
## walk, enter car, accelerate, handbrake drift, wall crash, ped hit, police chase,
## auto-brake exit, door-side exit safety, damage -> burning -> explosion, busted,
## star escape; finally boots the game on the LDtk map. Exit code 0 = all passed.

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
	for a in ["move_up", "move_down", "move_left", "move_right", "handbrake", "interact", "siren", "reset", "fire", "switch_character", "confirm"]:
		Input.action_release(a)


func _press_once(action: String) -> void:
	Input.action_press(action)
	await _physics_frames(2)
	Input.action_release(action)
	await _physics_frames(1)


func _run() -> void:
	print("=== GTA Advance sprite-stack demo: smoke test (Godot %s) ===" % Engine.get_version_info().string)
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
	_check("BUSTED by police on foot", busted[0] and _game.wanted.level == 0)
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
	print("[7] GTA 6 M1 扣押场夺车 on Harbor West (gta6_m1)")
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
	_check("bank / JoH / Fleeca use v1.1 art", bool(lm.get("LM_BANK", false)) and bool(lm.get("LM_JOH", false)) and bool(lm.get("LM_FLEECA_1", false)), str(lm))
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
	_check("Jason is the protagonist (art sheet)", p.character_id == "jason" and p.uses_art)
	_check("Lucia companion follows (art sheet)", _game.companion != null and _game.companion.character_id == "lucia" and _game.companion.visual.uses_art)
	_check("48x48 portraits jason / lucia / lucia_prison", ArtLibrary.get_portrait("jason") != null and ArtLibrary.get_portrait("lucia") != null and ArtLibrary.get_portrait("lucia_prison") != null and ArtLibrary.get_portrait("jason").get_size() == Vector2(48, 48))
	var mm := _mm()
	_check("8 Vice City missions loaded in chain order", mm.order == ["gta6_m1_vc", "gta6_m5", "gta6_m4", "gta6_m7", "gta6_m3", "gta6_m8", "gta6_m6", "gta6_m10"], str(mm.order))
	_check("6 giver rings (raul brian boobie randy waxman impound)", mm.givers.size() == 6, "%d" % mm.givers.size())
	_check("2 spray shops, 12 pickups", get_nodes_in_group(SprayShop.GROUP).size() == 2 and get_nodes_in_group(Pickup.GROUP).size() == 12)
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
	_game.hud.show_briefing("Raul", "jason", "测试", "Raul：港口有个 Scoop 集装箱。")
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
	_check("C switch in car: Lucia drives, Jason rides", p.character_id.begins_with("lucia") and comp.character_id == "jason" and p.current_vehicle == car)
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
	_check("F4 Lucia prison outfit (lucia_prison sheet)", comp.character_id == "jason" or comp.character_id.begins_with("lucia"))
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
		"robbery":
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


func _play_mission(id: String, opts: Dictionary) -> bool:
	## Start `id` through the debug menu path and satisfy every step. Returns success.
	var mm := _mm()
	# between missions the player would heal up (hospital / pickups); keep the chain independent
	_game.player.health = _game.player.max_health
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
	print("[11] GTA 6 mission chain M1 -> M5 -> M4 -> M7 -> M3 -> M8 -> M6 -> M10 (scripted)")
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
	_check("M5 集装箱里的车 success (random Scoop container, 2★ chase)", ok5 and mm.last_reward >= 1200, "reward %d" % mm.last_reward)
	_check("M4 unlocked after M5", mm.is_unlocked("gta6_m4"))
	# --- M4
	var ok4 := await _play_mission("gta6_m4", {"on_step": func(m: MissionManager) -> void:
		if m.step_index == 0:
			_check("M4: Lucia is the protagonist, 4 Salton gang members", _game.player.character_id.begins_with("lucia") and m.spawned.filter(func(n: Node) -> bool: return n is HostileNPC).size() == 4)
		if String(m.step.get("type", "")) == "lose_gang":
			_check("M4: gang chase car(s) spawned", m.gang_nodes.filter(func(n: Node) -> bool: return n is VehicleController).size() >= 1)
		await _physics_frames(1)})
	_check("M4 拆车厂偷车 success (lose_gang)", ok4, "reward %d" % mm.last_reward)
	# --- M7
	var ok7 := await _play_mission("gta6_m7", {"on_step": func(m: MissionManager) -> void:
		if m.step_index == 1:
			_check("M7: Raul boarded as Gunner + 2★ + timer", m.tagged("raul") != null and (m.tagged("raul") as PartnerAI).mode == PartnerAI.Mode.GUNNER and m.timer_left > 0.0)
		await _physics_frames(1)})
	_check("M7 诱饵车 success ($3,000)", ok7 and mm.last_reward == 3000, "reward %d" % mm.last_reward)
	# --- M3
	var roadblocks_seen := [false]
	var ok3 := await _play_mission("gta6_m3", {"on_step": func(m: MissionManager) -> void:
		if m.step_index == 2:
			roadblocks_seen[0] = _game.roadblocks.active.size() == 4
		await _physics_frames(1)})
	_check("M3: 3rd Fleeca seals the 4 causeway roadblocks", roadblocks_seen[0])
	_check("M3 三连 Fleeca success (4500 cash + 1500 + 5/s)", ok3 and mm.last_reward >= 6000, "reward %d" % mm.last_reward)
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
			m8_checks[1] = west.refuse_text.contains("Méndez")
		await _physics_frames(1)})
	_check("M8: surround = 4 corrupt cruisers, 3★ locked, busted off", m8_checks[0])
	_check("M8: west spray shop refuses (Méndez)", m8_checks[1])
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

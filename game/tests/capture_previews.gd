extends SceneTree
## Renders a few gameplay frames to previews/*.png (needs a display / xvfb, not --headless):
##   xvfb-run -a godot --path . --rendering-driver opengl3 -s res://tests/capture_previews.gd

var _game: GameWorld


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png("res://previews/%s.png" % file)
	print("saved previews/%s.png %s" % [file, img.get_size()])


func _run() -> void:
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_game.ldtk_map_path = ""
	_game.persist_progress = false
	root.add_child(_game)
	current_scene = _game
	await _frames(30)
	await _shot("01_on_foot")
	var p := _game.player
	var car: VehicleController
	for n in get_nodes_in_group(VehicleController.GROUP):
		if (n as VehicleController).vehicle_id == "muscle":
			car = n
	p.global_position = car.global_position + Vector2(0, -16)
	await _frames(5)
	await _shot("02_enter_prompt")
	p.enter_vehicle(car)
	Input.action_press("move_up")
	await _frames(70)
	await _shot("03_speeding")
	Input.action_press("handbrake")
	Input.action_press("move_left")
	await _frames(25)
	await _shot("04_drift")
	Input.action_release("handbrake")
	Input.action_release("move_left")
	_game.wanted.set_level(3)
	_game.population.spawn_police(car.global_position + Vector2(-120, 0))
	await _frames(60)
	await _shot("05_police_chase")
	_release()
	_game.queue_free()
	await _frames(2)
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_game.ldtk_map_path = "res://levels/harbor_west.ldtk"
	_game.persist_progress = false
	root.add_child(_game)
	current_scene = _game
	await _frames(20)
	await _shot("06_harbor_west_spawn")
	_game.player.global_position = Vector2(62 * 16, 47.5 * 16)
	_game.camera.snap_to_target()
	await _frames(20)
	await _shot("07_harbor_west_gas_station")
	_game.player.global_position = Vector2(20 * 16, 28 * 16)
	_game.camera.snap_to_target()
	await _frames(20)
	await _shot("08_harbor_west_police")
	await _vice_city_shots()
	quit()


func _clear_cards() -> void:
	_game.hud.story.dismiss()


func _drive_at(car: VehicleController, tile: Array, angle_deg: float) -> void:
	var p := _game.player
	if not p.is_driving():
		p.enter_vehicle(car)
	car.global_position = _game.city.tile_center(tile)
	car.rotation = deg_to_rad(angle_deg)
	car.velocity = Vector2.ZERO
	_game.camera.snap_to_target()


func _vice_city_shots() -> void:
	## GTA 6 Vice City previews (09+): beach, briefing / portraits, robbery ring, causeway
	## roadblock, police chase, gang chase, heist overlay, M8 surround.
	_game.queue_free()
	await _frames(2)
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_game.persist_progress = false
	root.add_child(_game)
	current_scene = _game
	await _frames(20)
	_clear_cards()
	var p := _game.player
	var c := _game.city
	var mm := _game.missions
	mm.auto_start_enabled = false
	# 09 Ocean Beach: sand, boardwalk, palms, surf
	p.global_position = c.nearest_passable(c.tile_center([73, 44]), false)
	_game.companion.global_position = p.global_position + Vector2(-14, 8)
	_game.camera.snap_to_target()
	await _frames(30)
	await _shot("09_vice_ocean_beach")
	# 10 briefing card with portrait + Jason / Lucia HUD portraits
	p.global_position = c.tile_center([13, 16])
	_game.companion.global_position = p.global_position + Vector2(-14, 8)
	_game.camera.snap_to_target()
	_game.hud.show_briefing("Raul", "jason", "三连 Fleeca", "Raul：三家 Fleeca，一家都不能漏。车停门口，进去，出来，走人。")
	await _frames(20)
	await _shot("10_vice_briefing_portraits")
	_clear_cards()
	# 11 robbery hold ring (M3 at Fleeca #1)
	mm.start_mission("gta6_m3", true)
	_clear_cards()
	var getaway := mm.tagged_vehicle("mission_car")
	var bank: Vector2 = c.get_point("LM_FLEECA_1_ENTRY")
	mm.debug_complete_step()
	await _frames(100)
	_clear_cards()
	getaway.global_position = c.nearest_passable(bank + Vector2(-40, -8), true)
	getaway.rotation = 0.0
	p.global_position = bank
	_game.camera.snap_to_target()
	mm.set_auto_hold(true)
	await _frames(110)
	await _shot("11_vice_robbery_ring")
	mm.abort_mission()
	_game.wanted.clear()
	_clear_cards()
	await _frames(5)
	# 12 causeway roadblock (north causeway, west end)
	var car := VehicleFactory.create("muscle", 0)
	_game.actors.add_child(car)
	_game.spawn_vehicle({"position": c.tile_center([30, 30]), "fields": {"vehicle_id": "compact"}})
	_drive_at(car, [37, 21], 0.0)
	_game.roadblocks.activate(["RB_CW1_W"], "preview")
	await _frames(25)
	await _shot("12_vice_causeway_roadblock")
	_game.roadblocks.release("preview")
	# 13 police chase on the Vice City streets (2 stars)
	_drive_at(car, [30, 21], 180.0)
	_game.wanted.set_level(2)
	_game.population.spawn_police(c.tile_center([38, 21]))
	Input.action_press("move_up")
	await _frames(45)
	await _shot("13_vice_police_chase")
	_release()
	_game.wanted.clear()
	await _frames(5)
	# 14 gang chase (M4 Salton chop shop: skull counter + gang cars)
	mm.start_mission("gta6_m4", true)
	_clear_cards()
	mm.debug_complete_step()
	await _frames(100)
	var target := mm.tagged_vehicle("mission_car")
	if p.is_driving():
		p.force_exit()
	p.global_position = target.global_position
	p.enter_vehicle(target)
	await _frames(120)
	_clear_cards()
	target.global_position = c.nearest_passable(c.tile_center([17, 50]), true)
	target.rotation = deg_to_rad(90)
	_game.camera.snap_to_target()
	await _frames(40)
	await _shot("14_vice_gang_chase")
	mm.abort_mission()
	_clear_cards()
	# 15 heist overlay (M10 interior UI)
	mm.timer_left = 118.0
	_game.hud.open_heist(mm, 2)
	await _frames(20)
	await _shot("15_vice_heist_overlay")
	_game.hud.close_heist()
	mm.timer_left = -1.0
	# 16 M8 surround (corrupt task force, 3 stars locked)
	if p.is_driving():
		p.force_exit()
	mm.start_mission("gta6_m8", true)
	_clear_cards()
	p.global_position = c.get_point("VENTURE_DOOR")
	mm.debug_complete_step()
	await _frames(40)
	p.global_position = c.tile_center([16, 59])
	_game.camera.snap_to_target()
	await _frames(30)
	await _shot("16_vice_m8_surround")
	mm.abort_mission()
	_game.wanted.clear()
	_clear_cards()
	await _traffic_and_weapon_shots()


func _traffic_and_weapon_shots() -> void:
	## 17 ambient NPC traffic (lanes, junction, horn at the player), key help expanded;
	## 18 arsenal: Ammu-Nation menu + weapon HUD + grenade blast.
	var p := _game.player
	var c := _game.city
	var tm := _game.population.traffic
	if p.is_driving():
		p.current_vehicle.velocity = Vector2.ZERO
		p.force_exit()
	tm.clear()
	tm.enabled = false
	var centre := c.tile_center([24, 21])
	p.global_position = centre + Vector2(-26, -40)
	_game.companion.global_position = p.global_position + Vector2(-14, 6)
	_game.camera.snap_to_target()
	var n := 0
	for s: Array in tm.segments:
		var a := String(s[0])
		var b := String(s[1])
		for t in [0.25, 0.7]:
			var q := tm.lane_point(a, b, t)
			if q.distance_to(centre) < 190.0 and n < 7:
				tm.spawn_on_segment(a, b, t)
				n += 1
	await _frames(60)
	# one car meets the player on the road -> stops and honks
	if not tm.cars.is_empty():
		var lead: VehicleController = tm.cars[0]
		p.global_position = lead.global_position + lead.get_forward() * 46.0
	_game.hud.help_user_expanded = true
	await _frames(70)
	await _shot("17_vice_traffic")
	tm.enabled = true
	_game.hud.help_user_expanded = null
	# 18 weapons: Ammu-Nation + grenade
	var shop := get_first_node_in_group(AmmuNation.GROUP) as AmmuNation
	p.global_position = shop.global_position
	p.rotation = 0.0
	_game.companion.global_position = p.global_position + Vector2(-10, 14)
	_game.camera.snap_to_target()
	await _frames(5)
	shop.open_menu()
	p.select_weapon(4)
	var dummy := VehicleFactory.create("compact", 1)
	dummy.position = c.nearest_passable(shop.global_position + Vector2(70, -40), true)
	_game.actors.add_child(dummy)
	p.throw_grenade(dummy.global_position + Vector2(-10, 10))
	await _frames(98)
	await _shot("18_vice_weapons")


func _release() -> void:
	for a in ["move_up", "move_down", "move_left", "move_right", "handbrake"]:
		Input.action_release(a)

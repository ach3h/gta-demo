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
	GameSettings.persist = false
	GameSettings.touch_detect_override = 0
	TimeFX.enabled = false
	if OS.get_environment("CAPTURE_ONLY_P2") == "1":
		await _boot_vice()
		await _p1p2_shots()
		quit()
		return
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_game.ldtk_map_path = ""
	_game.persist_progress = false
	_game.penalty_slowmo_time = 0.05
	_game.penalty_black_time = 0.02
	_game.auto_pause_on_focus_loss = false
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
	_game.penalty_slowmo_time = 0.05
	_game.penalty_black_time = 0.02
	_game.auto_pause_on_focus_loss = false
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
	await _boot_vice()
	await _p1p2_shots()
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
	_game.penalty_slowmo_time = 0.05
	_game.penalty_black_time = 0.02
	_game.auto_pause_on_focus_loss = false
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
	_game.hud.show_briefing("Rocco", "jason", "阳光带三连取", "Rocco：三家阳光带储蓄，一家都不能漏。车停门口，进去，出来，走人。")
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
	shop.close_menu()
	await _p0_shots()


func _p0_shots() -> void:
	## gta6/05 P0 + gta6/06 rename: 19 pause menu + perf panel, 20 gunfire juice + cash drop,
	## 21 off-screen objective arrow + GPS line, 22 damage vignette + hit arc, 23 LIGHTS OUT,
	## 24 CUFFED, 25 touch overlay (landscape), 26 touch overlay (portrait), 27 title menu.
	var p := _game.player
	var c := _game.city
	var mm := _game.missions
	if p.is_driving():
		p.current_vehicle.velocity = Vector2.ZERO
		p.force_exit()
	p.input_enabled = true
	p.weapon_enabled = true
	_game.population.traffic.enabled = false
	# 19 pause + perf
	p.global_position = c.nearest_passable(c.tile_center([24, 21]), false)
	_game.camera.snap_to_target()
	GameSettings.show_perf = true
	await _frames(20)
	_game.open_pause()
	await _frames(10)
	await _shot("19_pause_menu_perf")
	_game.close_pause()
	GameSettings.show_perf = false
	# 20 gunfire: muzzle flash, tracer, shell casings, spark, pedestrian down + cash
	var ped: PedestrianAI = null
	for n in get_nodes_in_group(PedestrianAI.GROUP):
		if not (n as PedestrianAI).is_down():
			ped = n
			break
	if ped:
		ped.set_physics_process(false)
		ped.global_position = p.global_position + Vector2(56, 0)
		ped.cash_drop_chance = 1.0
	p.rotation = 0.0
	p.select_weapon(2)
	_game.wanted.enabled = false
	Input.action_press("fire")
	await _frames(14)
	await _shot("20_gunfire_juice")
	Input.action_release("fire")
	await _frames(20)
	await _shot("20b_pedestrian_cash_drop")
	_game.wanted.enabled = true
	_game.wanted.clear()
	# 21 objective arrow at the screen edge + GPS route on the radar
	_clear_cards()
	mm.start_mission("gta6_m5", true)
	_clear_cards()
	await _frames(10)
	p.global_position = c.nearest_passable(c.tile_center([30, 20]), false)
	_game.camera.snap_to_target()
	await _frames(40)
	await _shot("21_edge_arrow_gps")
	mm.abort_mission()
	_clear_cards()
	await _frames(5)
	# 22 damage vignette + direction arc
	p.health = 24.0
	p.hit_from = p.global_position + Vector2(-80, -30)
	p.apply_damage(4.0)
	await _frames(6)
	await _shot("22_damage_vignette")
	p.health = p.max_health
	# 23 LIGHTS OUT / 24 CUFFED (long slow-mo for the capture)
	_game.penalty_slowmo_time = 3.0
	p.money = 2500
	_game.start_penalty("wasted")
	await _frames(40)
	await _shot("23_lights_out")
	await _wait_penalty()
	_game.start_penalty("busted")
	await _frames(40)
	await _shot("24_cuffed")
	await _wait_penalty()
	_game.penalty_slowmo_time = 0.05
	# 25 / 26 touch overlay, landscape + portrait
	GameSettings.touch_mode = "on"
	var car: VehicleController = null
	for n in get_nodes_in_group(VehicleController.GROUP):
		var v := n as VehicleController
		if not v.is_police and not v.is_destroyed() and v.global_position.distance_to(p.global_position) < 2000.0:
			car = v
			break
	if car:
		car.global_position = c.nearest_passable(p.global_position + Vector2(24, 0), true)
		car.rotation = 0.0
		p.enter_vehicle(car)
		_game.camera.snap_to_target()
	await _frames(20)
	_game.touch.set_stick(Vector2(0.7, -0.5))
	await _frames(20)
	await _shot("25_touch_landscape")
	_game.touch.set_stick(Vector2.ZERO)
	get_root().size = Vector2i(540, 960)
	await _frames(20)
	await _shot("26_touch_portrait")
	get_root().size = Vector2i(1440, 810)
	GameSettings.touch_mode = "off"
	await _frames(5)
	# 27 title screen with the PINK SIREN logo
	_game.queue_free()
	await _frames(2)
	var title := (load("res://scenes/title.tscn") as PackedScene).instantiate() as TitleScreen
	title.world_persist = false
	title.world_focus_pause = false
	root.add_child(title)
	current_scene = title
	await _frames(30)
	await _shot("27a_title_press_start")
	title.unlock_and_open_menu()
	await _frames(10)
	await _shot("27_title_menu")
	_game = null


func _boot_vice() -> void:
	if _game:
		_game.queue_free()
		await _frames(2)
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_game.persist_progress = false
	_game.penalty_slowmo_time = 0.05
	_game.penalty_black_time = 0.02
	_game.auto_pause_on_focus_loss = false
	root.add_child(_game)
	current_scene = _game
	await _frames(20)
	_clear_cards()
	_game.missions.auto_start_enabled = false


func _measure_fps(frames: int) -> float:
	var t0 := Time.get_ticks_usec()
	await _frames(frames)
	return frames / maxf(0.001, (Time.get_ticks_usec() - t0) / 1000000.0)


func _p1p2_shots() -> void:
	## gta6/05 P1 night + P2: 28 night neon + headlight cones + siren halos, 29 dusk, 30 reload
	## bar + mag/reserve, 31 character switch passive notice, 32 pause passive page,
	## 33 traffic lights + taxi job chip, 34 collectibles (badge / ramp / rampage skull).
	get_root().size = Vector2i(1440, 810)
	var p := _game.player
	var c := _game.city
	_game.population.traffic.enabled = false
	var car := VehicleFactory.create("taxi")
	car.position = c.tile_center([31, 7])
	_game.actors.add_child(car)
	await _frames(1)
	_drive_at(car, [31, 7], 0.0)
	# a cruiser with its siren on + an AI car with lights
	var cop := VehicleFactory.create("cruiser")
	cop.position = c.tile_center([37, 6])
	cop.rotation = PI
	_game.actors.add_child(cop)
	var npc := VehicleFactory.create("compact")
	npc.position = c.tile_center([24, 8])
	_game.actors.add_child(npc)
	await _frames(2)
	cop.set_driver_mode(VehicleController.DriverMode.AI)
	cop.siren_on = true
	npc.set_driver_mode(VehicleController.DriverMode.AI)
	npc.force_brake = true
	GameSettings.time_mode = "day"
	await _frames(30)
	var fps_day := await _measure_fps(120)
	GameSettings.time_mode = "night"
	await _frames(30)
	var fps_night := await _measure_fps(120)
	print("FPS day %.1f night %.1f (ADD sprites %d, cones %d)" % [fps_day, fps_night, _game.night_lights.total_visible(), _game.night_lights.visible_counts["cones"]])
	await _shot("28_night_neon_cones_sirens")
	# 29 dusk among the art deco blocks
	GameSettings.time_mode = "dusk"
	_drive_at(car, [58, 33], 90.0)
	cop.global_position = c.tile_center([57, 38])
	cop.rotation = -PI * 0.5
	await _frames(30)
	await _shot("29_dusk")
	# 30 reload bar + mag/reserve (night, on foot)
	GameSettings.time_mode = "night"
	car.velocity = Vector2.ZERO
	p.force_exit()
	cop.siren_on = false
	p.global_position = c.nearest_passable(c.tile_center([31, 9]), false)
	_game.camera.snap_to_target()
	p.weapons.give("pistol", 60)
	p.weapons.select_id("pistol")
	p.weapons.consume(7, "pistol")
	p.request_reload()
	await _frames(30)
	await _shot("30_reload_bar_mag_reserve")
	p.weapons.cancel_reload()
	# 31 switch notice with the passive line + badge
	GameSettings.time_mode = "day"
	_game.companion.global_position = p.global_position + Vector2(-16, 6)
	_game.switch_character_now()
	await _frames(12)
	await _shot("31_switch_passive_notice")
	# 32 pause menu passive page
	_game.open_pause()
	_game.pause_menu.press("passives")
	await _frames(10)
	await _shot("32_pause_passives")
	_game.close_pause()
	_game.hud.notify("", 0.0)
	_game.hud._perk_badge_time = 0.0
	await _frames(5)
	# 33 traffic lights + taxi job chip (G)
	var tl := _game.traffic_lights
	var j: Dictionary = tl.junctions[0]
	for jj in tl.junctions:
		if Vector2(jj["pos"]).distance_to(c.tile_center([31, 7])) < Vector2(j["pos"]).distance_to(c.tile_center([31, 7])):
			j = jj
	_drive_at(car, [0, 0], 0.0)
	car.global_position = Vector2(j["pos"]) + Vector2(-70, 8)
	_game.camera.snap_to_target()
	await _frames(20)
	await _shot("33_traffic_lights_job_chip")
	# 34 collectibles: neon badge, stunt ramp, rampage skull
	car.velocity = Vector2.ZERO
	p.force_exit()
	var col := _game.collectibles
	var jp: Dictionary = col.jumps[0]
	p.global_position = c.nearest_passable(Vector2(jp["pos"]) + Vector2(0, -40), false)
	var pk: Dictionary = col.packages[0]
	var best := 1.0e9
	for k in col.packages:
		var dd := Vector2(k["pos"]).distance_to(Vector2(jp["pos"]))
		if dd < best:
			best = dd
			pk = k
	_game.camera.snap_to_target()
	_game.hud._car_name_time = 0.0
	await _frames(20)
	await _shot("34_stunt_ramp")
	p.global_position = Vector2(col.rampages[0]["pos"]) + Vector2(-40, 0)
	_game.camera.snap_to_target()
	await _frames(20)
	await _shot("35_rampage_marker")
	p.global_position = Vector2(pk["pos"]) + Vector2(-30, 0)
	_game.camera.snap_to_target()
	await _frames(20)
	await _shot("36_neon_badge_package")
	GameSettings.time_mode = "auto"
	get_root().size = Vector2i(480, 270)


func _wait_penalty() -> void:
	for i in 600:
		if not _game.penalty_active:
			break
		await process_frame
	await _frames(20)


func _release() -> void:
	for a in ["move_up", "move_down", "move_left", "move_right", "handbrake"]:
		Input.action_release(a)

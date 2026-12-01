class_name GameWorld
extends Node2D
## Main scene root: builds the city (an LDtk file, default the GTA 6 Vice City map, or the
## built-in district), spawns the player, parked cars, population/police, roadblocks,
## spray shops, pickups, the Jason/Lucia companion, the MissionManager, camera and HUD,
## and wires the signals (death -> hospital, arrest -> police station).
## gta6/05 P0: pause menu (Esc / P / touch) + auto-pause on focus loss, debug keys only in
## debug builds (GameSettings.debug_enabled), R no longer reloads in release (reload lives in
## the pause menu, disabled with stars / during a mission), perf panel (F7), audio manager,
## hit-stop, death / arrest penalties with the classic slow-mo + desaturate + banner show
## (LIGHTS OUT -10 % cash keeps guns / CUFFED -5 % cash confiscates guns), save v2 with a
## 1 s debounce and touch controls.
## gta6/05 P1/P2: day/night clock + CanvasModulate grading (DayNightCycle), the ADD glow layer
## (NightLights, its own CanvasLayer, no Light2D), traffic lights (V4), vehicle side jobs (D5),
## collectibles / stunt jumps / rampages (D6) and character passives in the switch notice (D7).

## .ldtk file to load; "" = built-in test district.
@export_file("*.ldtk", "*.json") var ldtk_map_path: String = "res://levels/vice_city.ldtk"
@export var ldtk_level: String = ""
@export var pedestrian_count: int = 22
@export var use_mph: bool = false
## Save / load the v2 progress save (MissionVars.PATH, tests switch this off).
@export var persist_progress: bool = true
## Start money when there is no save.
@export var start_money: int = 500
## Mission id to start right away ("" = free roam). Also: command line `-- --mission=<id>`.
@export var start_mission: String = ""

var wanted: WantedManager
var city: CityMap
var actors: Node2D
var player: PlayerController
var companion: PartnerAI
var camera: GTACamera
var population: PopulationManager
var roadblocks: RoadblockManager
var missions: MissionManager
var hud: GameHUD
var debug_menu: DebugMenu
var fx_root: Node2D
var player_start: Vector2 = Vector2(64, 64)
var player_start_angle: float = 0.0
var map_source: String = ""
var map_key: String = "district"
var _switch_timer: float = 0.0
const GROUP := "game_world"
## Death / arrest show timings (real seconds; tests shorten them).
@export var penalty_slowmo_time: float = 1.5
@export var penalty_black_time: float = 0.5
## Auto pause when the window / browser tab loses focus (tests switch it off).
@export var auto_pause_on_focus_loss: bool = true
## Seconds of damage immunity after a respawn.
@export var respawn_invuln: float = 2.0
var audio: AudioManager
var time_fx: TimeFX
var pause_menu: PauseMenu
var perf_panel: PerfPanel
var touch: TouchControls
var penalty_active: bool = false
var penalty_kind: String = ""
var last_penalty: Dictionary = {}
var _save_timer: float = -1.0
var _web_poll: float = 0.0
var _penalty_serial: int = 0
var day_night: DayNightCycle
var night_lights: NightLights
var traffic_lights: TrafficLights
var side_jobs: SideJobs
var collectibles: Collectibles


func _ready() -> void:
	add_to_group(GROUP)
	GameSettings.ensure_loaded()
	if AudioManager.find(get_tree()) == null:
		audio = AudioManager.new()
		audio.name = "Audio"
		add_child(audio)
	else:
		audio = AudioManager.find(get_tree())
	time_fx = TimeFX.new()
	time_fx.name = "TimeFX"
	add_child(time_fx)
	build_world()


func load_map_data() -> Dictionary:
	if ldtk_map_path != "":
		var data := LDtkLoader.load_file(ldtk_map_path, ldtk_level)
		if not data.has("error"):
			map_key = ldtk_map_path.get_file().get_basename()
			return data
		push_warning("LDtk load failed (%s), falling back to built-in district" % data["error"])
	map_key = "district"
	return CityMap.generate_default_district()


func is_vice_city() -> bool:
	return map_key == "vice_city"


func build_world() -> void:
	wanted = WantedManager.new()
	wanted.name = "WantedManager"
	add_child(wanted)

	var data := load_map_data()
	map_source = String(data.get("source", ""))
	city = CityMap.new()
	city.name = "City"
	add_child(city)
	city.build(data)

	actors = Node2D.new()
	actors.name = "Actors"
	actors.y_sort_enabled = true
	add_child(actors)
	fx_root = Node2D.new()
	fx_root.name = "FX"
	fx_root.add_to_group("fx_root")
	add_child(fx_root)

	day_night = DayNightCycle.new()
	day_night.name = "DayNight"
	add_child(day_night)
	traffic_lights = TrafficLights.new()
	traffic_lights.name = "TrafficLights"
	add_child(traffic_lights)
	traffic_lights.setup(city)

	for e: Dictionary in city.get_entities("CarSpawn"):
		if not bool(e["fields"].get("mission_only", false)):
			spawn_vehicle(e)
	for e: Dictionary in city.get_entities("SprayShop"):
		var shop := SprayShop.new()
		shop.shop_id = String(e["fields"].get("shop_id", "SPRAY"))
		shop.size = e["size"]
		shop.position = e["position"]
		shop.cost = int(e["fields"].get("cost", e["fields"].get("price", 100)))
		add_spray_shop(shop)
	for e: Dictionary in city.get_entities("AmmuNation"):
		var gun_shop := AmmuNation.new()
		gun_shop.shop_id = String(e["fields"].get("shop_id", "AMMU"))
		gun_shop.position = e["position"]
		add_ammu_nation(gun_shop)
	for e: Dictionary in city.get_entities("Pickup"):
		var pk := Pickup.new()
		pk.kind = String(e["fields"].get("kind", "cash"))
		pk.amount = int(e["fields"].get("amount", 100))
		pk.position = e["position"]
		actors.add_child(pk)

	var starts := city.get_entities("PlayerSpawn")
	for e: Dictionary in starts:
		if bool(e["fields"].get("is_default", false)):
			starts = [e]
			break
	if not starts.is_empty():
		player_start = starts[0]["position"]
		player_start_angle = deg_to_rad(float(starts[0]["fields"].get("angle_deg", 0.0)))
	player = PlayerController.new()
	player.name = "Player"
	player.position = player_start
	player.rotation = player_start_angle
	if is_vice_city():
		player.character_id = "jason"
	actors.add_child(player)
	player.entered_vehicle.connect(_on_player_entered)
	player.exited_vehicle.connect(_on_player_exited)
	player.money = start_money

	if is_vice_city():
		companion = PartnerAI.new()
		companion.name = "Companion"
		companion.character_id = "lucia"
		companion.mode = PartnerAI.Mode.FOLLOW
		companion.position = player_start + Vector2(-18, 10)
		actors.add_child(companion)

	camera = GTACamera.new()
	camera.name = "Camera"
	add_child(camera)
	var r := city.get_world_rect()
	camera.limit_left = int(r.position.x) - 64
	camera.limit_top = int(r.position.y) - 64
	camera.limit_right = int(r.end.x) + 64
	camera.limit_bottom = int(r.end.y) + 64
	camera.set_target(player, true)

	population = PopulationManager.new()
	population.name = "Population"
	population.pedestrian_count = pedestrian_count
	add_child(population)
	population.setup(city, player, actors, wanted)
	population.busted.connect(_on_busted)
	population.police_spawned.connect(_wire_vehicle)
	population.traffic.traffic_spawned.connect(_wire_vehicle)

	roadblocks = RoadblockManager.new()
	roadblocks.name = "Roadblocks"
	add_child(roadblocks)
	roadblocks.setup(city, player, actors, wanted)

	var layer := CanvasLayer.new()
	layer.name = "HUDLayer"
	layer.layer = 10
	add_child(layer)
	hud = GameHUD.new()
	hud.name = "HUD"
	hud.use_mph = use_mph
	layer.add_child(hud)
	hud.setup(player, wanted, city)
	wanted.wanted_changed.connect(_on_wanted_changed)

	missions = MissionManager.new()
	missions.name = "Missions"
	missions.vars.persist = persist_progress
	missions.vars.before_save = _collect_save
	add_child(missions)
	missions.setup(self, map_key)
	side_jobs = SideJobs.new()
	side_jobs.name = "SideJobs"
	add_child(side_jobs)
	side_jobs.setup(self, missions)
	collectibles = Collectibles.new()
	collectibles.name = "Collectibles"
	add_child(collectibles)
	collectibles.setup(city, missions)
	_apply_save()
	night_lights = NightLights.new()
	add_child(night_lights)
	night_lights.setup(city, day_night)
	wanted.crime_reported.connect(_on_crime_radio)
	hud.setup_missions(missions, companion)
	debug_menu = DebugMenu.new()
	debug_menu.name = "DebugMenu"
	debug_menu.manager = missions
	layer.add_child(debug_menu)
	touch = TouchControls.new()
	touch.name = "TouchControls"
	touch.game = self
	layer.add_child(touch)
	perf_panel = PerfPanel.new()
	perf_panel.name = "PerfPanel"
	perf_panel.game = self
	layer.add_child(perf_panel)
	var menu_layer := CanvasLayer.new()
	menu_layer.name = "MenuLayer"
	menu_layer.layer = 20
	menu_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(menu_layer)
	pause_menu = PauseMenu.new()
	pause_menu.name = "PauseMenu"
	pause_menu.game = self
	menu_layer.add_child(pause_menu)
	player.money_changed.connect(_on_money_changed)
	missions.mission_succeeded.connect(_on_mission_result_saved.unbind(2))
	missions.mission_failed.connect(_on_mission_result_saved.unbind(2))
	missions.mission_started.connect(_on_mission_started)
	for s in get_tree().get_nodes_in_group(SprayShop.GROUP):
		if not (s as SprayShop).sprayed.is_connected(missions.on_vehicle_sprayed):
			(s as SprayShop).sprayed.connect(missions.on_vehicle_sprayed)
	var cmd := start_mission
	for arg in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if arg.begins_with("--mission="):
			cmd = arg.trim_prefix("--mission=")
	if cmd != "":
		debug_menu.debug_start.call_deferred(cmd)


func add_spray_shop(shop: SprayShop) -> void:
	add_child(shop)
	shop.refused.connect(_on_spray_refused)
	shop.sprayed.connect(_on_sprayed)
	if missions and not shop.sprayed.is_connected(missions.on_vehicle_sprayed):
		shop.sprayed.connect(missions.on_vehicle_sprayed)


func add_ammu_nation(shop: AmmuNation) -> void:
	actors.add_child(shop)
	shop.purchased.connect(_on_ammu_purchased)
	shop.refused.connect(_on_ammu_refused)


func _on_ammu_purchased(item: String, cost: int) -> void:
	var item_name := "护甲" if item == "armor" else String(WeaponInventory.def(item)["name"])
	hud.notify("%s  -$%d" % [item_name, cost], 1.5)
	AudioManager.ui(get_tree(), "cash")
	request_save()


func _on_ammu_refused(reason: String) -> void:
	hud.notify(reason, 1.5)
	AudioManager.ui(get_tree(), "ui_cancel")


func spawn_vehicle(e: Dictionary, art_variant: String = "") -> VehicleController:
	## CarSpawn entity -> vehicle. Fields: vehicle_id, angle_deg (0 = east, clockwise),
	## color_variant (-1 random), optional color (Color) override.
	var f: Dictionary = e.get("fields", {})
	var color := CityMap._parse_color(f.get("color", ""), Color(0, 0, 0, 0))
	var v := VehicleFactory.create(String(f.get("vehicle_id", "taxi")), int(f.get("color_variant", -1)), color)
	v.art_variant = art_variant
	v.position = e["position"]
	v.rotation = deg_to_rad(float(f.get("angle_deg", 0.0)))
	v.mission_tag = String(f.get("point_id", ""))
	actors.add_child(v)
	_wire_vehicle(v)
	return v


func _wire_vehicle(v: VehicleController) -> void:
	if not v.exploded.is_connected(_on_vehicle_exploded):
		v.crashed.connect(_on_vehicle_crashed.bind(v))
		v.exploded.connect(_on_vehicle_exploded.bind(v))


func _unhandled_input(event: InputEvent) -> void:
	## Esc / P open the pause menu (the open PauseMenu handles the key to close itself).
	if event.is_action_pressed("pause") and not event.is_echo() and not penalty_active and player != null:
		open_pause()
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if Input.is_action_just_pressed("perf_toggle"):
		toggle_perf()
	if Input.is_action_just_pressed("reset") and GameSettings.debug_enabled():
		request_reload()
	if player and player.health <= 0.0 and not penalty_active:
		start_penalty("wasted")
	if GameSettings.debug_enabled():
		_handle_debug_keys()
	_update_switch(delta)
	if _save_timer >= 0.0:
		_save_timer -= delta
		if _save_timer < 0.0:
			save_now()


func _process(delta: float) -> void:
	# Web: also watch document.hidden (tab switch) in case the canvas blur is not reported
	if OS.has_feature("web") and auto_pause_on_focus_loss:
		_web_poll -= delta
		if _web_poll <= 0.0:
			_web_poll = 0.5
			if bool(JavaScriptBridge.eval("document.hidden", true)):
				_on_focus_lost()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_on_focus_lost()


func _on_focus_lost() -> void:
	if not auto_pause_on_focus_loss or not is_inside_tree() or player == null:
		return
	save_now()
	if not get_tree().paused and not penalty_active:
		open_pause(true)


# ---------------------------------------------------------------- pause / perf / reload
func is_playing() -> bool:
	return is_inside_tree() and not get_tree().paused


func open_pause(from_focus_loss: bool = false) -> void:
	if pause_menu == null or get_tree().paused:
		return
	save_now()
	pause_menu.open(from_focus_loss)


func close_pause() -> void:
	if pause_menu:
		pause_menu.close()


func toggle_perf() -> void:
	GameSettings.show_perf = not GameSettings.show_perf
	GameSettings.save()


func can_reload() -> bool:
	## U9: reload only with no stars, no running mission and no penalty show.
	return wanted.level == 0 and not missions.is_running() and not penalty_active


func reload_block_reason() -> String:
	if wanted.level > 0:
		return "有通缉星时不能重新载入"
	if missions.is_running():
		return "任务中不能重新载入"
	return ""


func request_reload() -> bool:
	if not can_reload():
		hud.notify(reload_block_reason(), 1.5)
		AudioManager.ui(get_tree(), "ui_cancel")
		return false
	save_now()
	reset_game()
	return true


func unstuck() -> bool:
	## Pause menu "卡住脱困": nearest free road / sidewalk spot; money, stars and guns stay.
	var body := player.get_focus_body()
	var to := city.nearest_passable(body.global_position, player.is_driving(), 10)
	if player.is_driving():
		var v := player.current_vehicle
		v.velocity = Vector2.ZERO
		v.global_position = to
	else:
		place_player_safely(to)
	camera.snap_to_target()
	return true


func retry_mission() -> bool:
	## Pause menu "重开任务": restart the running mission from its trigger (keeps money).
	if not missions.is_running() or missions.mission_id == "":
		return false
	var id := missions.mission_id
	missions.abort_mission()
	var m := missions.get_mission(id)
	var pos: Variant = missions.resolve_pos(m.get("trigger", {}))
	if pos != null:
		if player.is_driving():
			player.current_vehicle.velocity = Vector2.ZERO
			player.force_exit()
		place_player_safely(Vector2(pos))
		camera.snap_to_target()
	wanted.clear()
	return missions.start_mission(id, true)


func abandon_mission() -> bool:
	## Pause menu "放弃任务": counts as a failed mission, no money lost.
	if not missions.is_running():
		return false
	missions.fail("放弃任务")
	return true


# ---------------------------------------------------------------- save v2
func request_save() -> void:
	## Debounced (1 s) write: purchases, pickups, rewards, penalties, spray.
	if _save_timer < 0.0:
		_save_timer = 1.0


func save_now() -> bool:
	_save_timer = -1.0
	if missions == null:
		return false
	return missions.vars.save()


func _collect_save() -> void:
	var v := missions.vars
	v.money = player.money
	v.weapons = player.weapons.to_dict()
	v.armor = player.armor
	v.character = player.character_id
	v.settings = GameSettings.to_dict()
	if day_night:
		v.clock = day_night.to_save()


func _apply_save() -> void:
	var v := missions.vars
	if v.money > 0 or v.loaded_version >= 2:
		player.money = v.money
	if not v.weapons.is_empty():
		player.weapons.from_dict(v.weapons)
	player.armor = clampf(v.armor, 0.0, player.max_armor)
	if day_night and v.clock >= 0.0:
		day_night.from_save(v.clock)
	if v.character.begins_with("lucia") and companion and player.character_id == "jason":
		player.set_character(v.character)
		companion.set_character("jason")


func _on_money_changed(_value: int, _delta: int) -> void:
	request_save()


func _on_mission_result_saved() -> void:
	request_save()


func _on_mission_started(_id: String) -> void:
	missions.ensure_weapon_if_needed()


# ---------------------------------------------------------------- character switch (C)
func can_switch_character() -> bool:
	## gta6/02 §4.3: both on foot, or both in the same car; companion must be Jason / Lucia.
	if companion == null or companion.process_mode == Node.PROCESS_MODE_DISABLED or companion.is_down():
		return false
	if missions != null and not missions.allow_switch:
		return false
	var cid := companion.character_id
	if not (cid == "jason" or cid.begins_with("lucia")):
		return false
	if player.is_driving():
		return companion.vehicle == player.current_vehicle
	return not companion.is_in_vehicle()


func request_switch() -> bool:
	if _switch_timer > 0.0 or not can_switch_character():
		return false
	_switch_timer = 0.5
	player.input_enabled = false
	return true


func _update_switch(delta: float) -> void:
	if Input.is_action_just_pressed("switch_character"):
		request_switch()
	if _switch_timer <= 0.0:
		return
	_switch_timer -= delta
	if _switch_timer > 0.0:
		return
	switch_character_now()


func switch_character_now() -> void:
	var a := player.character_id
	var b := companion.character_id
	player.input_enabled = true
	if not player.is_driving():
		var pp := player.global_position
		var pr := player.rotation
		player.global_position = companion.global_position
		player.rotation = companion.rotation
		companion.global_position = pp
		companion.rotation = pr
		camera.follow_speed = 6.0
		get_tree().create_timer(0.4).timeout.connect(_restore_camera_speed)
	player.set_character(b)
	companion.set_character(a)
	hud.notify("切换到 %s" % CharacterPerks.full_name(player.character_id), 2.4, CharacterPerks.summary(player.character_id))
	hud.show_perk_badge(player.character_id, 2.4)


func switch_notice() -> String:
	## D7: "切换到 Cole Ryder · 车损 -10% · 漂移回正 +10%" (HUD shows it on 2 lines)
	return "切换到 %s · %s" % [CharacterPerks.full_name(player.character_id), CharacterPerks.summary(player.character_id)]


func _on_crime_radio(_kind: String, level: int) -> void:
	# A6: dispatch chirp when the police saw it (or already chase the player)
	if wanted.last_crime_seen or level > 0:
		AudioManager.radio(get_tree())


func _restore_camera_speed() -> void:
	camera.follow_speed = 10.0


# ---------------------------------------------------------------- debug
func _handle_debug_keys() -> void:
	if Input.is_action_just_pressed("debug_menu"):
		debug_menu.toggle()
	if Input.is_action_just_pressed("debug_skip"):
		missions.debug_complete_step()
	if Input.is_action_just_pressed("debug_warp") and missions.nav_target != null:
		var t: Vector2 = city.nearest_passable(Vector2(missions.nav_target) + Vector2(0, 20), player.is_driving())
		player.get_focus_body().global_position = t
		camera.snap_to_target()
	if Input.is_action_just_pressed("debug_outfit"):
		toggle_lucia_outfit()
	if Input.is_action_just_pressed("debug_reset"):
		missions.vars.reset()
		missions.vars.save()
		hud.notify("进度已重置", 1.5)


func toggle_lucia_outfit() -> void:
	## lucia <-> lucia_prison (gta6/02 §4: prison jumpsuit variant), persisted in MissionVars.
	var prison := String(missions.vars.get_var("lucia_outfit", "")) != "prison"
	missions.vars.set_var("lucia_outfit", "prison" if prison else "")
	if player.character_id.begins_with("lucia"):
		player.set_character("lucia_prison" if prison else "lucia")
	if companion and companion.character_id.begins_with("lucia"):
		companion.set_character("lucia_prison" if prison else "lucia")
	hud.notify("Nina：%s" % ("囚服" if prison else "便装"), 1.2)


# ---------------------------------------------------------------- reset / respawn
func reset_game() -> void:
	## Reload the world (state comes back from the save). Inside the title scene the
	## TitleScreen rebuilds the GameWorld; tests (no title) fall back to a soft reset.
	var host := get_parent()
	if host and host.has_method("restart_world"):
		host.call_deferred("restart_world")
	elif get_tree().current_scene == self:
		get_tree().reload_current_scene()
	else:
		soft_reset()


func get_respawn_point(kind: String) -> Vector2:
	for e: Dictionary in city.get_entities("RespawnPoint"):
		if String(e["fields"].get("kind", "")) == kind:
			return city.nearest_passable(e["position"], false)
	return player_start


func place_player_safely(pos: Vector2) -> void:
	## Put the on-foot player at `pos`, or the nearest spot with no car / wall in the way.
	var space := get_world_2d().direct_space_state
	var shape := CircleShape2D.new()
	shape.radius = 5.0
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = shape
	q.collision_mask = PhysicsLayers.STATIC_ALL | PhysicsLayers.VEHICLE
	for r in [0.0, 12.0, 20.0, 28.0, 40.0]:
		for i in 8:
			var p: Vector2 = pos + Vector2(r, 0).rotated(i * TAU / 8.0)
			q.transform = Transform2D(0.0, p)
			if space.intersect_shape(q, 1).is_empty():
				player.global_position = p
				return
			if r == 0.0:
				break
	player.global_position = pos


func soft_reset() -> void:
	_cancel_penalty()
	_respawn("")


func _respawn(kind: String) -> void:
	if player.is_driving():
		player.current_vehicle.velocity = Vector2.ZERO
		player.force_exit()
	player.global_position = player_start if kind == "" else get_respawn_point(kind)
	player.health = player.max_health
	wanted.clear()
	if population and population.traffic:
		population.traffic.clear()
	camera.set_target(player, true)
	if companion and companion.process_mode != Node.PROCESS_MODE_DISABLED:
		if companion.is_in_vehicle():
			companion.leave_vehicle()
		companion.global_position = player.global_position + Vector2(-16, 10)


func _on_player_entered(v: VehicleController) -> void:
	camera.set_target(v)


func _on_player_exited(_v: VehicleController) -> void:
	camera.set_target(player)


func _on_vehicle_crashed(impact: float, _other: Object, v: VehicleController) -> void:
	if v == player.current_vehicle:
		camera.crash_shake(impact)
		player.apply_damage(maxf(0.0, impact - 120.0) * 0.05)


func _on_vehicle_exploded(v: VehicleController) -> void:
	if v == player.current_vehicle and player.invuln_timer > 0.0:
		player.invuln_timer = 0.0
	var fx := ExplosionFX.new()
	fx.position = v.global_position
	add_child(fx)
	if player.global_position.distance_to(v.global_position) < 300.0:
		camera.add_shake(6.0, 0.4)
	if v == player.current_vehicle:
		player.apply_damage(player.max_health)
	elif not player.is_driving() and player.global_position.distance_to(v.global_position) < v.explode_radius:
		player.apply_damage(60.0)


func _on_wanted_changed(level: int, previous: int) -> void:
	if level > previous:
		hud.notify("通缉等级 %d 星!" % level)
		AudioManager.ui(get_tree(), "wanted_up")
	elif level == 0 and previous > 0:
		hud.notify("已摆脱警察", 2.0)


func _on_spray_refused(reason: String, _shop: SprayShop) -> void:
	hud.notify(reason, 2.0)


func _on_sprayed(_v: VehicleController, shop: SprayShop) -> void:
	hud.notify(SprayShop.TEXT_DONE + ("" if shop.get_price() == 0 else "  -$%d" % shop.get_price()), 2.0)
	request_save()


func _on_busted() -> void:
	start_penalty("busted")


# ---------------------------------------------------------------- death / arrest (U3 / U4)
static func wasted_fee(cash: int) -> int:
	## gta6/05 Q5-1: 10 % of cash, at least $100 (or everything below that), at most $1,000.
	return int(clampf(roundf(cash * 0.10), mini(cash, 100), 1000))


static func busted_fee(cash: int) -> int:
	## gta6/05 Q5-2: 5 % of cash, at least $200 (or everything below that), at most $500.
	return int(clampf(roundf(cash * 0.05), mini(cash, 200), 500))


func start_penalty(kind: String) -> bool:
	## "wasted" (death) / "busted" (arrest): slow-mo 0.3 for penalty_slowmo_time (real s) +
	## desaturate + banner + jingle -> black -> respawn (hospital / police) -> fade in.
	if penalty_active:
		return false
	penalty_active = true
	penalty_kind = kind
	_penalty_serial += 1
	var serial := _penalty_serial
	var cash := player.money
	var fee := wasted_fee(cash) if kind == "wasted" else busted_fee(cash)
	last_penalty = {"kind": kind, "fee": fee, "cash_before": cash, "confiscated": kind == "busted"}
	player.input_enabled = false
	wanted.clear()
	if kind == "wasted":
		missions.on_player_wasted()
	else:
		missions.on_player_busted()
	time_fx.slowmo(0.3, penalty_slowmo_time)
	hud.show_penalty(kind, fee)
	AudioManager.ui(get_tree(), kind)
	get_tree().create_timer(penalty_slowmo_time, true, false, true).timeout.connect(_penalty_black.bind(serial))
	return true


func _penalty_black(serial: int) -> void:
	if serial != _penalty_serial or not penalty_active:
		return
	time_fx.end_slowmo()
	hud.fade_to_black(penalty_black_time)
	get_tree().create_timer(penalty_black_time, true, false, true).timeout.connect(_penalty_respawn.bind(serial))


func _penalty_respawn(serial: int) -> void:
	if serial != _penalty_serial or not penalty_active:
		return
	var kind := penalty_kind
	var fee := int(last_penalty.get("fee", 0))
	_respawn(("hospital" if kind == "wasted" else "police") if is_vice_city() else "")
	player.add_money(-fee)
	player.armor = 0.0
	if kind == "busted":
		player.weapons.confiscate()
	player.invuln_timer = respawn_invuln
	player.input_enabled = true
	penalty_active = false
	hud.fade_in(penalty_black_time)
	hud.notify(("医疗费 -$%d" % fee) if kind == "wasted" else ("保释金 -$%d，武器已没收" % fee), 3.0)
	save_now()


func _cancel_penalty() -> void:
	if not penalty_active:
		return
	_penalty_serial += 1
	penalty_active = false
	player.input_enabled = true
	time_fx.end_slowmo()
	hud.clear_penalty()

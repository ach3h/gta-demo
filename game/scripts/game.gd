class_name GameWorld
extends Node2D
## Main scene root: builds the city (an LDtk file, default the GTA 6 Vice City map, or the
## built-in district), spawns the player, parked cars, population/police, roadblocks,
## spray shops, pickups, the Jason/Lucia companion, the MissionManager, camera and HUD,
## and wires the signals (WASTED -> hospital, BUSTED -> police station).

## .ldtk file to load; "" = built-in test district.
@export_file("*.ldtk", "*.json") var ldtk_map_path: String = "res://levels/vice_city.ldtk"
@export var ldtk_level: String = ""
@export var pedestrian_count: int = 22
@export var use_mph: bool = false
## Save / load user://gta6_progress.json (tests switch this off).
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
var _wasted: bool = false
var _switch_timer: float = 0.0


func _ready() -> void:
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
	add_child(missions)
	missions.setup(self, map_key)
	if missions.vars.money > 0:
		player.money = missions.vars.money
	hud.setup_missions(missions, companion)
	debug_menu = DebugMenu.new()
	debug_menu.name = "DebugMenu"
	debug_menu.manager = missions
	layer.add_child(debug_menu)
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


func _on_ammu_refused(reason: String) -> void:
	hud.notify(reason, 1.5)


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


func _physics_process(delta: float) -> void:
	if Input.is_action_just_pressed("reset"):
		reset_game()
	if player and player.health <= 0.0 and not _wasted:
		_wasted = true
		hud.show_message("WASTED", 2.5)
		missions.on_player_wasted()
		get_tree().create_timer(1.5).timeout.connect(_respawn.bind("hospital" if is_vice_city() else ""))
	_handle_debug_keys()
	_update_switch(delta)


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
	hud.notify("切换到 %s" % player.get_display_name(), 1.2)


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
	hud.notify("Lucia：%s" % ("囚服" if prison else "便装"), 1.2)


# ---------------------------------------------------------------- reset / respawn
func reset_game() -> void:
	## R: reload the scene (fresh city, no stars). Falls back to a soft reset in tests.
	if get_tree().current_scene == self:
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
	_respawn("")


func _respawn(kind: String) -> void:
	if player.is_driving():
		player.current_vehicle.velocity = Vector2.ZERO
		player.force_exit()
	player.global_position = player_start if kind == "" else get_respawn_point(kind)
	player.health = player.max_health
	_wasted = false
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
	elif level == 0 and previous > 0:
		hud.notify("已摆脱警察", 2.0)


func _on_spray_refused(reason: String, _shop: SprayShop) -> void:
	hud.notify(reason, 2.0)


func _on_sprayed(_v: VehicleController, shop: SprayShop) -> void:
	hud.notify(SprayShop.TEXT_DONE + ("" if shop.get_price() == 0 else "  -$%d" % shop.get_price()), 2.0)


func _on_busted() -> void:
	hud.show_message("BUSTED", 3.0)
	hud.notify("你被逮捕了", 3.0)
	missions.on_player_busted()
	_respawn("police" if is_vice_city() else "")

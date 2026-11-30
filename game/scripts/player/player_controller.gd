class_name PlayerController
extends CharacterBody2D
## On-foot player: top-down walking, facing rotation, leg animation and
## entering / leaving vehicles (E or F). While driving the player node is hidden,
## collision-less and glued to the vehicle; the vehicle reads the Input actions.
## GTA 6: the controlled protagonist (`character_id` jason / lucia / lucia_prison, same
## stats per gta6/02 §4), body armour (absorbs damage first), wallet, pistol (J / Ctrl /
## left mouse: auto-aims the nearest hostile in a 60° cone, drive-by too) and a hold
## `interact` meter used by robbery / plant / spray steps.
## Classic GTA arsenal (WeaponInventory): 1 拳头 / 2 手枪 / 3 冲锋枪 / 4 霰弹枪 / 5 手雷,
## selected with 1-5, mouse wheel or Tab; pistol + SMG fire from a car (drive-by: the
## current weapon if it can, otherwise the best drive-by gun with ammo). Ammu-Nation: [E]
## inside its ring opens the shop, 1-5 then buy instead of switching.

signal prompt_changed(text: String)
signal entered_vehicle(vehicle: VehicleController)
signal exited_vehicle(vehicle: VehicleController)
signal health_changed(value: float)
signal money_changed(value: int, delta: int)
signal character_changed(id: String)
signal fired(target: Node)
signal weapon_changed(id: String)
signal grenade_thrown(grenade: Grenade)

const PROMPT_ENTER := "[E] 上车"
const PROMPT_EXIT := "[E] 下车"
const PROMPT_BLOCKED := "无法下车"
const PROMPT_SLOW := "先减速再下车"

## 1.0 = 8 px/m -> 72 px/s ~ 9 m/s jog (design 02: walk 60-72 px/s).
@export var walk_speed: float = 72.0
@export var turn_speed: float = 14.0
## Enter radius around a door point (design 02 §4: 24 px).
@export var interact_radius: float = 24.0
@export var max_health: float = 100.0
## Exit immediately at or below this speed, otherwise auto-brake first (design: 30 px/s).
@export var max_exit_speed: float = 30.0
## Longest auto-brake before an exit request is cancelled.
@export var exit_brake_time: float = 1.0
@export var max_armor: float = 100.0
@export var character_id: String = "player"
@export var aim_cone_deg: float = 60.0

var health: float = 100.0
var armor: float = 0.0
var money: int = 0
## Combat.WEAPONS id of the selected weapon (kept in sync with `weapons`).
var weapon: String = "player_pistol"
var weapon_enabled: bool = true
var weapons: WeaponInventory = WeaponInventory.new()
var nearby_shop: AmmuNation
## Number of pellets / tracers of the last shotgun blast and hits (tests, HUD flash).
var last_pellets: int = 0
var last_pellet_hits: int = 0
var visual: ActorVisual
var _shot_cooldown: float = 0.0
var current_vehicle: VehicleController
var nearby_vehicle: VehicleController
var prompt: String = ""
var input_enabled: bool = true
var stack: SpriteStack2D
var sprite: Sprite2D
var uses_art: bool = false
var pending_exit: bool = false

var _anim_time: float = 0.0
var _shape: CircleShape2D
var _blocked_timer: float = 0.0
var _blocked_text: String = ""
var _exit_timer: float = 0.0


func _ready() -> void:
	add_to_group("player")
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = PhysicsLayers.PLAYER
	collision_mask = PhysicsLayers.STATIC_ALL | PhysicsLayers.VEHICLE
	health = max_health
	z_index = 4
	_shape = CircleShape2D.new()
	_shape.radius = 4.0
	var cs := CollisionShape2D.new()
	cs.shape = _shape
	add_child(cs)
	visual = ActorVisual.new()
	visual.name = "Visual"
	add_child(visual)
	set_character(character_id)
	weapons.changed.connect(_on_weapon_slot_changed)
	_sync_weapon()


func set_character(id: String) -> void:
	## Switch the controlled protagonist's look (Jason / Lucia / Lucia prison outfit).
	character_id = id
	visual.setup(id)
	uses_art = visual.uses_art
	sprite = visual.sprite
	stack = visual.stack
	character_changed.emit(id)


func get_display_name() -> String:
	match character_id:
		"jason": return "Jason"
		"lucia", "lucia_prison": return "Lucia"
	return "玩家"


func is_driving() -> bool:
	return current_vehicle != null


func get_focus_body() -> Node2D:
	## The node the camera / police should follow.
	if current_vehicle:
		return current_vehicle
	return self


func get_focus_velocity() -> Vector2:
	return current_vehicle.velocity if current_vehicle else velocity


func _physics_process(delta: float) -> void:
	if current_vehicle and not is_instance_valid(current_vehicle):
		current_vehicle = null
	if current_vehicle:
		global_position = current_vehicle.global_position
	else:
		_walk(delta)
		nearby_vehicle = find_nearby_vehicle()
	_update_pending_exit(delta)
	nearby_shop = null if current_vehicle else AmmuNation.find_near(get_tree(), global_position)
	if input_enabled:
		_handle_weapon_keys()
	_shot_cooldown = maxf(0.0, _shot_cooldown - delta)
	if input_enabled and weapon_enabled and Input.is_action_pressed("fire") and _shot_cooldown <= 0.0:
		fire_weapon()
	_blocked_timer = maxf(0.0, _blocked_timer - delta)
	if input_enabled and Input.is_action_just_pressed("interact"):
		interact()
	_update_prompt()


func _walk(delta: float) -> void:
	var dir := Vector2.ZERO
	if input_enabled:
		dir = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = dir * walk_speed
	move_and_slide()
	if dir.length_squared() > 0.01:
		rotation = lerp_angle(rotation, dir.angle(), clampf(turn_speed * delta, 0.0, 1.0))
		_anim_time += delta * 8.0
	else:
		_anim_time = 0.0
	_set_walk_frame(int(_anim_time) % 4 if dir.length_squared() > 0.01 else -1)


func _set_walk_frame(frame: int) -> void:
	visual.animate(get_physics_process_delta_time(), frame >= 0)


# ---------------------------------------------------------------- weapon
func _handle_weapon_keys() -> void:
	var shop_open := nearby_shop != null and nearby_shop.menu_open
	for i in WeaponInventory.SLOTS.size():
		if Input.is_action_just_pressed("weapon_%d" % (i + 1)):
			if shop_open:
				nearby_shop.buy_slot(i, self)
			else:
				select_weapon(i)
	if Input.is_action_just_pressed("weapon_next"):
		weapons.cycle(1)
	if Input.is_action_just_pressed("weapon_prev"):
		weapons.cycle(-1)


func select_weapon(slot: int) -> bool:
	var ok := weapons.select(slot)
	if not ok:
		_show_blocked("没有这把武器" if not bool(weapons.owned.get(WeaponInventory.SLOTS[clampi(slot, 0, 4)], false)) else "没有弹药")
	return ok


func _on_weapon_slot_changed(_slot: int) -> void:
	_sync_weapon()


func _sync_weapon() -> void:
	weapon = weapons.combat_id()
	weapon_changed.emit(weapons.current_id())


func get_fire_weapon_id() -> String:
	## WeaponInventory id that the fire button uses right now ("" = cannot fire).
	var id := weapons.current_id()
	if not is_driving():
		return id if weapons.has_ammo(id) else "fist"
	if bool(WeaponInventory.def(id)["drive_by"]) and weapons.has_ammo(id):
		return id
	for alt: String in ["smg", "pistol"]:
		if weapons.has_ammo(alt):
			return alt
	return ""


func fire_weapon() -> bool:
	## Fire button: melee swing / gunshot / shotgun blast / grenade throw. Returns true on a hit
	## (grenade: true when thrown).
	var id := get_fire_weapon_id()
	if id == "":
		_shot_cooldown = 0.3
		_show_blocked("车内只能用手枪 / 冲锋枪")
		return false
	var cid := String(WeaponInventory.def(id)["combat_id"])
	var w := Combat.weapon(cid)
	_shot_cooldown = float(w["interval"])
	if id != "fist" and not weapons.consume(1, id):
		return false
	match id:
		"fist":
			return melee()
		"shotgun":
			return shoot_shotgun() > 0
		"grenade":
			return throw_grenade() != null
	return shoot(cid)


func melee() -> bool:
	## Punch: nearest hostile / pedestrian in front (cone, short reach). Pedestrians go down.
	var w := Combat.weapon("player_fist")
	var fwd := Vector2.RIGHT.rotated(global_rotation)
	var best: Node2D = null
	var best_d := INF
	for group in [HostileNPC.GROUP, PedestrianAI.GROUP]:
		for node in get_tree().get_nodes_in_group(group):
			var n := node as Node2D
			if n == null or (n.has_method("is_down") and bool(n.call("is_down"))):
				continue
			var to := n.global_position - global_position
			var d := to.length()
			if d > float(w["range"]) or (d > 4.0 and absf(fwd.angle_to(to)) > deg_to_rad(float(w["cone_deg"]) * 0.5)):
				continue
			if d < best_d:
				best_d = d
				best = n
	if best == null:
		fired.emit(null)
		return false
	var killed := bool(best.call("apply_damage", float(w["damage"]))) if best.has_method("apply_damage") else false
	if best is PedestrianAI or killed:
		if best.has_method("knock_down") and not (best is HostileNPC and not killed):
			best.call("knock_down", (best.global_position - global_position).normalized() * float(w["push"]), true)
	if best is HostileNPC and (best as HostileNPC).is_police():
		var wm := WantedManager.find(get_tree())
		if wm:
			wm.report_crime("shoot_police")
	fired.emit(best)
	return true


func shoot_shotgun() -> int:
	## Shotgun: `pellets` tracers fanned over `spread_deg`; each pellet hits the closest
	## target whose silhouette (8 px) it passes. Returns the number of pellet hits.
	var w := Combat.weapon("player_shotgun")
	var body := get_focus_body()
	var from := body.global_position
	var aim := find_aim_target("player_shotgun")
	var base := Vector2.RIGHT.rotated(body.global_rotation)
	if aim and from.distance_to(aim.global_position) <= float(w["range"]):
		base = (aim.global_position - from).normalized()
	var targets: Array[Node2D] = []
	for node in get_tree().get_nodes_in_group(HostileNPC.GROUP):
		var h := node as HostileNPC
		if h and not h.is_down():
			targets.append(h)
	for node in get_tree().get_nodes_in_group(VehicleController.GROUP):
		var v := node as VehicleController
		if v != current_vehicle and v.driver_mode == VehicleController.DriverMode.AI and v.faction != "" and not v.is_destroyed():
			targets.append(v)
	var n := int(w["pellets"])
	var spread := deg_to_rad(float(w["spread_deg"]))
	var hits := 0
	var hit_police := false
	for i in n:
		var a := -spread * 0.5 + spread * (float(i) + randf_range(0.2, 0.8)) / float(n)
		var dir := base.rotated(a)
		var end := from + dir * float(w["range"])
		var victim: Node2D = null
		var vd := INF
		for t in targets:
			var rel := t.global_position - from
			var along := rel.dot(dir)
			var r := 10.0 if t is VehicleController else 6.0
			if along <= 0.0 or along > float(w["range"]) or absf(rel.dot(dir.orthogonal())) > r:
				continue
			if along < vd and Combat.has_line_of_sight(get_world_2d(), from, t.global_position):
				vd = along
				victim = t
		if victim:
			end = from + dir * vd
			if randf() < float(w["chance"]):
				hits += 1
				if victim is VehicleController:
					(victim as VehicleController).apply_damage(float(w["damage"]) * 2.0)
				else:
					victim.call("apply_damage", float(w["damage"]))
				hit_police = hit_police or (victim is VehicleController and (victim as VehicleController).is_police) or (victim is HostileNPC and (victim as HostileNPC).is_police())
		Combat.spawn_tracer(self, from, end)
	last_pellets = n
	last_pellet_hits = hits
	var wm := WantedManager.find(get_tree())
	if wm and hit_police:
		wm.report_crime("shoot_police")
	fired.emit(aim)
	return hits


func throw_grenade(at: Variant = null) -> Grenade:
	## Lob a grenade towards `at` (default: the aimed target, else straight ahead, max range).
	var w := Combat.weapon("player_grenade")
	var from := global_position
	var to: Vector2
	if at != null:
		to = Vector2(at)
	else:
		var aim := find_aim_target("player_grenade")
		to = aim.global_position if aim else from + Vector2.RIGHT.rotated(global_rotation) * float(w["range"])
	if from.distance_to(to) > float(w["range"]):
		to = from + (to - from).normalized() * float(w["range"])
	var g := Grenade.new()
	g.name = "Grenade"
	g.fuse = float(w["fuse"])
	g.radius = float(w["radius"])
	g.damage = float(w["damage"])
	var host: Node = get_tree().get_first_node_in_group("fx_root")
	(host if host else get_parent()).add_child(g)
	g.throw_from(from, to, self)
	grenade_thrown.emit(g)
	return g


func find_aim_target(combat_id: String = "") -> Node2D:
	## Nearest hostile (gang / police on foot, chasing cars) inside the aim cone and range.
	var body := get_focus_body()
	var fwd := Vector2.RIGHT.rotated(body.global_rotation)
	var w := Combat.weapon(combat_id if combat_id != "" else weapon)
	var best: Node2D = null
	var best_d := INF
	var candidates: Array = get_tree().get_nodes_in_group(HostileNPC.GROUP)
	for node in get_tree().get_nodes_in_group(VehicleController.GROUP):
		var v := node as VehicleController
		if v != current_vehicle and v.driver_mode == VehicleController.DriverMode.AI and v.faction != "":
			candidates.append(v)
	for node: Node in candidates:
		var n := node as Node2D
		if n == null or (n is HostileNPC and (n as HostileNPC).is_down()) or (n is VehicleController and (n as VehicleController).is_destroyed()):
			continue
		var to := n.global_position - body.global_position
		var d := to.length()
		if d > float(w["range"]) or d < 1.0:
			continue
		if absf(fwd.angle_to(to)) > deg_to_rad(aim_cone_deg * 0.5) and not is_driving():
			continue
		if d < best_d and Combat.has_line_of_sight(get_world_2d(), body.global_position, n.global_position):
			best_d = d
			best = n
	return best


func shoot(combat_id: String = "") -> bool:
	## Fire once (hitscan gun). Returns true on a hit. Shooting a police unit adds wanted heat.
	var cid := combat_id if combat_id != "" else weapon
	var w := Combat.weapon(cid)
	_shot_cooldown = float(w["interval"])
	var body := get_focus_body()
	var target := find_aim_target(cid)
	var wm := WantedManager.find(get_tree())
	if target == null:
		var fwd := Vector2.RIGHT.rotated(body.global_rotation)
		Combat.spawn_tracer(self, body.global_position, body.global_position + fwd * 90.0)
		fired.emit(null)
		return false
	var hit := randf() < float(w["chance"])
	Combat.spawn_tracer(self, body.global_position, target.global_position)
	if hit:
		if target is VehicleController:
			(target as VehicleController).apply_damage(float(w["damage"]) * 2.0)
		elif target.has_method("apply_damage"):
			target.call("apply_damage", float(w["damage"]))
	var police := (target is VehicleController and (target as VehicleController).is_police) or (target is HostileNPC and (target as HostileNPC).is_police())
	if wm and police:
		wm.report_crime("shoot_police")
	fired.emit(target)
	return hit


# ---------------------------------------------------------------- wallet
func add_money(amount: int) -> void:
	money = maxi(0, money + amount)
	money_changed.emit(money, amount)


func find_nearby_vehicle() -> VehicleController:
	## Closest enterable vehicle whose driver or passenger door is within interact_radius.
	var best: VehicleController = null
	var best_d := INF
	for node in get_tree().get_nodes_in_group(VehicleController.GROUP):
		var v := node as VehicleController
		if v == null or not v.can_be_entered():
			continue
		if global_position.distance_squared_to(v.global_position) > 4096.0:
			continue
		var d := minf(global_position.distance_to(v.get_door_point(true)), global_position.distance_to(v.get_door_point(false)))
		d = minf(d, global_position.distance_to(v.global_position) - v.size.y * 0.5)
		if d < interact_radius and d < best_d:
			best_d = d
			best = v
	return best


func interact() -> bool:
	if current_vehicle:
		return exit_vehicle()
	var v := find_nearby_vehicle()
	if v:
		enter_vehicle(v)
		return true
	if nearby_shop:
		nearby_shop.toggle_menu()
		return true
	return false


func enter_vehicle(v: VehicleController) -> void:
	current_vehicle = v
	nearby_vehicle = null
	v.set_driver_mode(VehicleController.DriverMode.PLAYER)
	if v.is_police:
		var wm := WantedManager.find(get_tree())
		if wm:
			wm.report_crime("steal_police_car")
	visible = false
	collision_layer = 0
	collision_mask = 0
	velocity = Vector2.ZERO
	global_position = v.global_position
	entered_vehicle.emit(v)


func exit_vehicle() -> bool:
	## Exits at <= max_exit_speed; faster cars auto-brake (up to exit_brake_time) first.
	## Returns true when the player is out of the car this call.
	var v := current_vehicle
	if v == null:
		return false
	if v.get_speed() > max_exit_speed:
		if not pending_exit:
			pending_exit = true
			_exit_timer = exit_brake_time
			v.force_brake = true
		return false
	var spot: Variant = find_exit_position(v)
	pending_exit = false
	v.force_brake = false
	if spot == null:
		_show_blocked(PROMPT_BLOCKED)
		return false
	v.set_driver_mode(VehicleController.DriverMode.NONE)
	current_vehicle = null
	global_position = spot
	rotation = v.rotation
	velocity = Vector2.ZERO
	visible = true
	collision_layer = PhysicsLayers.PLAYER
	collision_mask = PhysicsLayers.STATIC_ALL | PhysicsLayers.VEHICLE
	exited_vehicle.emit(v)
	return true


func force_exit() -> void:
	## Leave the car unconditionally (reset / busted / wasted). Position is set by the caller.
	var v := current_vehicle
	if v == null:
		return
	pending_exit = false
	if is_instance_valid(v):
		v.force_brake = false
		v.set_driver_mode(VehicleController.DriverMode.NONE)
	current_vehicle = null
	visible = true
	collision_layer = PhysicsLayers.PLAYER
	collision_mask = PhysicsLayers.STATIC_ALL | PhysicsLayers.VEHICLE
	exited_vehicle.emit(v)


func _update_pending_exit(delta: float) -> void:
	if not pending_exit:
		return
	if current_vehicle == null:
		pending_exit = false
		return
	_exit_timer -= delta
	if current_vehicle.get_speed() <= max_exit_speed:
		exit_vehicle()
	elif _exit_timer <= 0.0:
		pending_exit = false
		current_vehicle.force_brake = false
		_show_blocked(PROMPT_SLOW)


func _show_blocked(text: String) -> void:
	_blocked_text = text
	_blocked_timer = 1.5


func get_exit_candidates(v: VehicleController) -> Array[Vector2]:
	## Design 02 §4: driver door (left of the heading) first, then the passenger door.
	return [v.get_door_point(true), v.get_door_point(false)]


func find_exit_position(v: VehicleController) -> Variant:
	var space := get_world_2d().direct_space_state
	for p in get_exit_candidates(v):
		var q := PhysicsShapeQueryParameters2D.new()
		q.shape = _shape
		q.transform = Transform2D(0.0, p)
		q.collision_mask = PhysicsLayers.STATIC_ALL | PhysicsLayers.VEHICLE
		q.exclude = [v.get_rid()]
		if space.intersect_shape(q, 1).is_empty():
			return p
	return null


func apply_damage(amount: float) -> void:
	## Armour absorbs damage first (gta6/02 §4: HP 100 + armour 100).
	if amount > 0.0 and armor > 0.0:
		var absorbed := minf(armor, amount)
		armor -= absorbed
		amount -= absorbed
	health = clampf(health - amount, 0.0, max_health)
	health_changed.emit(health)


func _update_prompt() -> void:
	var text := ""
	if _blocked_timer > 0.0:
		text = _blocked_text
	elif current_vehicle:
		text = PROMPT_EXIT
	elif nearby_vehicle:
		text = PROMPT_ENTER
	elif nearby_shop and not nearby_shop.menu_open:
		text = AmmuNation.PROMPT
	if text != prompt:
		prompt = text
		prompt_changed.emit(prompt)

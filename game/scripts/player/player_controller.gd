class_name PlayerController
extends CharacterBody2D
## On-foot player: top-down walking, facing rotation, leg animation and
## entering / leaving vehicles (E or F). While driving the player node is hidden,
## collision-less and glued to the vehicle; the vehicle reads the Input actions.
## GTA 6: the controlled protagonist (`character_id` jason / lucia / lucia_prison, same
## stats per gta6/02 §4), body armour (absorbs damage first), wallet, pistol (J / Ctrl /
## left mouse: auto-aims the nearest hostile in a 60° cone, drive-by too) and a hold
## `interact` meter used by robbery / plant / spray steps.

signal prompt_changed(text: String)
signal entered_vehicle(vehicle: VehicleController)
signal exited_vehicle(vehicle: VehicleController)
signal health_changed(value: float)
signal money_changed(value: int, delta: int)
signal character_changed(id: String)
signal fired(target: Node)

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
var weapon: String = "player_pistol"
var weapon_enabled: bool = true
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
	_shot_cooldown = maxf(0.0, _shot_cooldown - delta)
	if input_enabled and weapon_enabled and Input.is_action_pressed("fire") and _shot_cooldown <= 0.0:
		shoot()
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
func find_aim_target() -> Node2D:
	## Nearest hostile (gang / police on foot, chasing cars) inside the aim cone and range.
	var body := get_focus_body()
	var fwd := Vector2.RIGHT.rotated(body.global_rotation)
	var w := Combat.weapon(weapon)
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


func shoot() -> bool:
	## Fire once. Returns true on a hit. Shooting a police unit adds wanted heat.
	var w := Combat.weapon(weapon)
	_shot_cooldown = float(w["interval"])
	var body := get_focus_body()
	var target := find_aim_target()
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
	if text != prompt:
		prompt = text
		prompt_changed.emit(prompt)

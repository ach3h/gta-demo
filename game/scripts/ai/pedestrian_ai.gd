class_name PedestrianAI
extends CharacterBody2D
## Sidewalk-wandering pedestrian. Walks cell to cell on CityMap walkable cells,
## dodges / runs from fast approaching cars, gets knocked down when hit.
## gta6/05 D1: can be shot (HP 40), panics on gunshots (200 px) / explosions (320 px) and runs
## away from the source at 80 px/s for 6 s with a 1 frame "!"; a killed pedestrian drops
## $5-30 cash half of the time; downed pedestrians turn grey (not pink).

signal knocked_down(by_player: bool)

enum State { WALK, FLEE, DOWN }

const GROUP := "pedestrians"
const PANIC_TIME := 6.0
const GUNSHOT_RADIUS := 200.0
const EXPLOSION_RADIUS := 320.0
const DOWN_TINT := Color(0.55, 0.55, 0.62)

@export var walk_speed: float = 26.0
@export var flee_speed: float = 80.0
@export var danger_speed: float = 110.0
@export var danger_radius: float = 70.0
@export var down_time: float = 8.0
## Design 02 §3.5: pedestrian HP 40, car hit damage = 0.4 * v_rel.
@export var max_hp: float = 40.0
## Chance that a killed pedestrian drops $5-30 (design 50 %; tests set 1.0).
@export var cash_drop_chance: float = 0.5

var hp: float = 40.0
var killed: bool = false

var state: int = State.WALK
var city: CityMap
var stack: SpriteStack2D
var rng := RandomNumberGenerator.new()

var _dir: Vector2i = Vector2i.RIGHT
var _target: Vector2
var _flee_dir: Vector2 = Vector2.ZERO
var _timer: float = 0.0
var _anim: float = 0.0
var _leg_frames: Array[Texture2D] = []
var _threat_check: float = 0.0
var _alarm: float = 0.0
var dropped_cash: Pickup


func setup(map: CityMap, start_cell: Vector2i, seed_value: int) -> void:
	city = map
	rng.seed = seed_value
	position = map.cell_to_world(start_cell) + Vector2(rng.randf_range(-4, 4), rng.randf_range(-4, 4))
	_target = position
	_dir = CityMap.DIRS[rng.randi_range(0, 3)]


func _ready() -> void:
	add_to_group(GROUP)
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = PhysicsLayers.PEDESTRIAN
	collision_mask = PhysicsLayers.STATIC_ALL
	z_index = 3
	hp = max_hp
	var cs := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = 3.0
	cs.shape = c
	add_child(cs)
	var shirt := GBAPalette.SHIRT_COLORS[rng.randi_range(0, GBAPalette.SHIRT_COLORS.size() - 1)]
	var pants := GBAPalette.NAVY if rng.randf() < 0.6 else GBAPalette.BROWN
	stack = SpriteStack2D.new()
	stack.name = "Stack"
	stack.slices = ProceduralSlices.pedestrian(shirt, pants)
	stack.shadow_offset = Vector2(1, 2)
	add_child(stack)
	_leg_frames = ProceduralSlices.pedestrian_leg_frames(pants)


func _physics_process(delta: float) -> void:
	match state:
		State.WALK: _walk(delta)
		State.FLEE: _flee(delta)
		State.DOWN: _down(delta)


func _walk(delta: float) -> void:
	_threat_check -= delta
	if _threat_check <= 0.0:
		_threat_check = 0.15
		var threat := _find_threat()
		if threat:
			start_flee(threat)
			return
	if city == null:
		return
	if position.distance_to(_target) < 1.5:
		_choose_next_cell()
	var to := _target - position
	velocity = to.normalized() * walk_speed if to.length() > 0.5 else Vector2.ZERO
	move_and_slide()
	_face_and_animate(delta)


func _choose_next_cell() -> void:
	var here := city.world_to_cell(position)
	var options: Array[Vector2i] = []
	for d in CityMap.DIRS:
		if d == -_dir:
			continue
		if city.is_walkable(here + d):
			options.append(d)
	if options.is_empty():
		if city.is_walkable(here - _dir):
			options.append(-_dir)
		else:
			velocity = Vector2.ZERO
			return
	if options.has(_dir) and rng.randf() < 0.75:
		pass
	else:
		_dir = options[rng.randi_range(0, options.size() - 1)]
	_target = city.cell_to_world(here + _dir) + Vector2(rng.randf_range(-3, 3), rng.randf_range(-3, 3))


func _find_threat() -> VehicleController:
	for node in get_tree().get_nodes_in_group(VehicleController.GROUP):
		var v := node as VehicleController
		if v == null or v.get_speed() < danger_speed:
			continue
		var rel := global_position - v.global_position
		if rel.length() < danger_radius and v.velocity.dot(rel) > 0.0:
			return v
	return null


func start_flee(threat: VehicleController) -> void:
	state = State.FLEE
	_timer = 1.4
	var rel := global_position - threat.global_position
	var side := threat.velocity.orthogonal().normalized()
	if side.dot(rel) < 0.0:
		side = -side
	_flee_dir = (side * 0.8 + rel.normalized() * 0.2).normalized()


func panic(from: Vector2, seconds: float = PANIC_TIME) -> void:
	## Run straight away from a gunshot / explosion.
	if state == State.DOWN:
		return
	state = State.FLEE
	_timer = seconds
	var away := global_position - from
	_flee_dir = away.normalized() if away.length() > 0.5 else Vector2.RIGHT.rotated(rng.randf() * TAU)
	_alarm = 0.35
	queue_redraw()


static func panic_around(tree: SceneTree, from: Vector2, radius: float) -> int:
	## Every standing pedestrian within `radius` flees. Returns how many.
	var n := 0
	if tree == null:
		return 0
	for node in tree.get_nodes_in_group(GROUP):
		var ped := node as PedestrianAI
		if ped and not ped.is_down() and ped.global_position.distance_to(from) <= radius:
			ped.panic(from)
			n += 1
	return n


func _draw() -> void:
	if _alarm > 0.0:
		draw_set_transform(Vector2.ZERO, -rotation)
		draw_rect(Rect2(-1, -16, 2, 5), GBAPalette.INK)
		draw_rect(Rect2(-1, -10, 2, 2), GBAPalette.INK)
		draw_rect(Rect2(-0.5, -15.5, 1, 4), GBAPalette.YELLOW)
		draw_rect(Rect2(-0.5, -9.5, 1, 1), GBAPalette.YELLOW)


func _flee(delta: float) -> void:
	if _alarm > 0.0:
		_alarm -= delta
		if _alarm <= 0.0:
			queue_redraw()
	_timer -= delta
	velocity = _flee_dir * flee_speed
	move_and_slide()
	_face_and_animate(delta)
	if _timer <= 0.0:
		state = State.WALK
		if city:
			var c := city.world_to_cell(position)
			_target = city.cell_to_world(c) if city.is_walkable(c) else _nearest_walkable(c)


func _nearest_walkable(c: Vector2i) -> Vector2:
	for r in range(1, 6):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if city.is_walkable(c + Vector2i(dx, dy)):
					return city.cell_to_world(c + Vector2i(dx, dy))
	return position


func apply_damage(amount: float) -> bool:
	## Returns true when this hit killed the pedestrian.
	if killed:
		return false
	hp -= amount
	if hp <= 0.0:
		killed = true
		return true
	return false


func knock_down(impact_velocity: Vector2, by_player: bool) -> void:
	if state == State.DOWN:
		return
	state = State.DOWN
	_timer = down_time
	velocity = impact_velocity * 0.7
	collision_layer = 0
	stack.layer_spacing = 0.0     # flattened on the ground
	stack.stack_rotation = randf() * TAU
	stack.follow_parent_rotation = false
	modulate = DOWN_TINT
	_alarm = 0.0
	queue_redraw()
	if killed and by_player:
		_drop_cash()
	knocked_down.emit(by_player)


func _drop_cash() -> void:
	if dropped_cash != null or rng.randf() >= cash_drop_chance or get_parent() == null:
		return
	var pk := Pickup.new()
	pk.kind = "cash"
	pk.amount = rng.randi_range(5, 30)
	pk.one_shot = true
	pk.position = global_position + Vector2(rng.randf_range(-3, 3), rng.randf_range(-3, 3))
	get_parent().add_child.call_deferred(pk)
	dropped_cash = pk


func is_down() -> bool:
	return state == State.DOWN


func _down(delta: float) -> void:
	_timer -= delta
	velocity = velocity.move_toward(Vector2.ZERO, 400.0 * delta)
	move_and_slide()
	if _timer <= 0.0:
		queue_free()
	elif _timer < 1.5:
		modulate.a = _timer / 1.5


func _face_and_animate(delta: float) -> void:
	if velocity.length_squared() < 1.0:
		return
	rotation = lerp_angle(rotation, velocity.angle(), clampf(10.0 * delta, 0.0, 1.0))
	_anim += delta * (6.0 if state == State.WALK else 12.0)
	var frame := 1 + (int(_anim) % 2)
	for l in ProceduralSlices.PED_LEG_LAYERS:
		stack.set_layer_texture(l, _leg_frames[frame])

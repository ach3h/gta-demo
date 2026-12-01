class_name VehicleController
extends CharacterBody2D
## Arcade top-down car (GTA Advance feel), physics model of docs/design/02 §3:
##   longitudinal accel / brake / reverse / coast, speed dependent steering with mild
##   high-speed understeer, exponential lateral grip (handbrake -> low grip -> drift),
##   surface modifiers (GRASS), mass based collision damage + impulse, damage stages
##   (Intact -> DamagedSmoke -> Burning -> Exploded), skid marks, police light bar.
## Local axes: +X forward, +Y right. Driven by the player (Input actions), an AI brain
## (set_ai_input) or nobody (parked, holds the handbrake when stopped).

signal crashed(impact: float, other: Object)
signal hit_pedestrian(pedestrian: Node)
signal damage_stage_changed(stage: int)
signal exploded
signal driver_changed(mode: int)

enum DriverMode { NONE, PLAYER, AI }
enum DamageStage { INTACT, SCRATCHED, SMOKE_WHITE, SMOKE_BLACK, BURNING, EXPLODED }

const GROUP := "vehicles"
## px/s -> km/h (design: 1 m = 8 px, 260 px/s ~ 117 km/h).
const PX_TO_KMH := 0.45
const KMH_TO_MPH := 0.621371
const DAMAGE_K := 2.0
const DAMAGE_V0 := 60.0
const RESTITUTION := 0.3
const DRIFT_LATERAL := 40.0
const OCCUPANCY_NAMES := ["Parked", "DrivenByPlayer", "DrivenByNPC"]
const DAMAGE_NAMES := ["Intact", "Intact", "DamagedSmoke", "DamagedSmoke", "Burning", "Exploded"]

@export var vehicle_id: String = "taxi"
@export var display_name: String = "出租车 Taxi"
@export var color_variant: int = -1
@export var body_color: Color = Color(0, 0, 0, 0)
@export_group("Engine (px/s, px/s²)")
@export var mass: float = 1200.0
@export var accel: float = 240.0
@export var top_speed: float = 210.0
@export var reverse_speed: float = 75.0
@export var reverse_accel: float = 120.0
@export var brake_decel: float = 400.0
@export var coast_drag: float = 60.0
@export var auto_reverse: bool = true
@export_group("Steering & Grip")
## Yaw rate in degrees per second at full steer.
@export var turn_rate: float = 180.0
@export var handbrake_steer_mult: float = 1.25
## Lateral damping (1/s) while gripping.
@export var grip: float = 6.5
## Lateral damping while the handbrake is held (low = long slides).
@export var handbrake_grip: float = 1.6
@export var handbrake_decel: float = 180.0
## Extra grip multiplier while already sliding sideways (< 1 keeps drifts alive).
@export var slide_grip_factor: float = 0.8
@export_group("Damage")
@export var max_hp: float = 800.0
@export var burn_time: float = 5.0
@export var explode_radius: float = 48.0
@export_group("Police")
@export var is_police: bool = false
@export var siren_flash_hz: float = 4.0
@export_group("Mission")
## Runtime recolour of the art strip ("black", "corrupt"), see ArtLibrary.recolored().
@export var art_variant: String = ""
## Faction of the AI crew ("vcpd", "vcpd_corrupt", "swat", "gang_salton", ...), "" = civilian.
@export var faction: String = ""
## Mission bookkeeping (CarSpawn point_id, e.g. CAR_IMPOUND_TARGET), "" = ambient.
@export var mission_tag: String = ""
## True after a spray shop respray (M1 delivery condition).
var sprayed: bool = false
## gta6/05 D7 driver perks (set by the PlayerController while it drives; 1.0 = none):
## collision / gunfire damage taken x driver_damage_mult, grip recovery after a slide
## (handbrake released) x driver_grip_mult. Cole Ryder: 0.9 / 1.1.
var driver_damage_mult: float = 1.0
var driver_grip_mult: float = 1.0
## Driven by a TrafficAI civilian brain (ambient traffic): the player may carjack it.
var traffic_controlled: bool = false
## Seconds during which apply_damage() is ignored (secured mission delivery, see secure_after_delivery).
var damage_lock: float = 0.0
## Passengers riding along (AI partner / Raul), they leave when the car explodes.
var passengers: Array[Node] = []
var _water_check: float = 0.0

var hp: float = 800.0
var driver_mode: int = DriverMode.NONE
var damage_stage: int = DamageStage.INTACT
var throttle_input: float = 0.0
var steer_input: float = 0.0
var handbrake_input: bool = false
## Forced full brake (used by the player's "slow down then exit" rule).
var force_brake: bool = false
## Multiplier on top speed (police 3-star chase boost, etc).
var top_speed_mult: float = 1.0
var siren_on: bool = false:
	set(value):
		siren_on = value
		_update_lightbar()
var drifting: bool = false
var lateral_speed: float = 0.0
var size: Vector2 = Vector2(32, 16)
var collision_size: Vector2 = Vector2(30, 14)
var stack: SpriteStack2D
var hit_area: Area2D
var uses_art: bool = false
var smoke: CPUParticles2D

var _ai_throttle: float = 0.0
var _ai_steer: float = 0.0
var _ai_handbrake: bool = false
var _siren_timer: float = 0.0
var _siren_phase: int = 0
var _lightbar_frames: Array[Texture2D] = []
var _lightbar_layer: int = -1
var _last_wheels: Array[Vector2] = []
var _burn_timer: float = 0.0
var _spin: float = 0.0
var _recent_hits: Dictionary = {}
var _clock: float = 0.0
var _last_player_hit: float = -100.0
var _city: CityMap
## gta6/05 J4: drift smoke puff timer, glass SFX once per car, smoke puff counter (tests).
var _puff_timer: float = 0.0
var _glass_done: bool = false
var smoke_puffs: int = 0


func _ready() -> void:
	add_to_group(GROUP)
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	wall_min_slide_angle = 0.0
	collision_layer = PhysicsLayers.VEHICLE
	collision_mask = PhysicsLayers.VEHICLE_STATIC | PhysicsLayers.VEHICLE | PhysicsLayers.PLAYER
	hp = max_hp
	_build_visuals()
	_build_collision()
	_build_smoke()
	_update_lightbar()


func _build_visuals() -> void:
	stack = SpriteStack2D.new()
	stack.name = "Stack"
	var art := ArtLibrary.get_stack("vehicle", vehicle_id)
	if not art.is_empty():
		uses_art = true
		if art_variant != "":
			art = ArtLibrary.recolored(art, art_variant)
		ArtLibrary.apply_to_stack(stack, art)
		size = art["slice_size"]
		collision_size = art["collision_size"]
		if is_police:
			_lightbar_frames = ArtLibrary.lightbar_frames_from_art(art)
			_lightbar_layer = int(art["frames"]) - 1
	else:
		var col := body_color
		if col.a == 0.0 and color_variant >= 0:
			col = GBAPalette.CAR_COLORS[color_variant % GBAPalette.CAR_COLORS.size()]
		if art_variant == "black":
			col = GBAPalette.NIGHT
		stack.slices = ProceduralSlices.car(vehicle_id, col)
		size = Vector2(ProceduralSlices.vehicle_size(vehicle_id))
		collision_size = size - Vector2(2, 2)
		if is_police and vehicle_id == "cruiser":
			_lightbar_frames = ProceduralSlices.police_lightbar_frames()
			_lightbar_layer = ProceduralSlices.POLICE_LIGHTBAR_LAYER
	stack.layer_spacing = 1.0
	stack.vertical_lift = 1.0
	stack.perspective_strength = 0.0
	stack.shadow_offset = Vector2(2, 2)
	stack.shadow_alpha = 0.4
	stack.shadow_layer = 0
	add_child(stack)


func set_slices(textures: Array[Texture2D]) -> void:
	## Swap in external art slices at runtime (bottom first, art facing +X).
	stack.spritesheet = null
	stack.layer_map = PackedInt32Array()
	stack.slices = textures


func _build_collision() -> void:
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = collision_size
	shape.shape = rect
	add_child(shape)
	hit_area = Area2D.new()
	hit_area.name = "HitArea"
	hit_area.collision_layer = 0
	hit_area.collision_mask = PhysicsLayers.PEDESTRIAN
	hit_area.monitorable = false
	var area_shape := CollisionShape2D.new()
	var area_rect := RectangleShape2D.new()
	area_rect.size = collision_size + Vector2(6, 4)
	area_shape.shape = area_rect
	hit_area.add_child(area_shape)
	add_child(hit_area)
	hit_area.body_entered.connect(_on_hit_area_body_entered)


func _build_smoke() -> void:
	smoke = CPUParticles2D.new()
	smoke.name = "Smoke"
	smoke.emitting = false
	smoke.amount = 16
	smoke.lifetime = 0.9
	smoke.local_coords = false
	smoke.position = Vector2(size.x * 0.5 - 6.0, 0.0)
	smoke.direction = Vector2(0, -1)
	smoke.spread = 40.0
	smoke.gravity = Vector2(0, -12)
	smoke.initial_velocity_min = 6.0
	smoke.initial_velocity_max = 14.0
	smoke.scale_amount_min = 2.0
	smoke.scale_amount_max = 3.0
	smoke.z_index = 3
	add_child(smoke)


# ---------------------------------------------------------------- driver API
func set_driver_mode(mode: int) -> void:
	driver_mode = mode
	force_brake = false
	if mode != DriverMode.AI:
		_ai_throttle = 0.0
		_ai_steer = 0.0
		_ai_handbrake = false
	driver_changed.emit(mode)


func set_ai_input(throttle: float, steer: float, handbrake: bool = false) -> void:
	_ai_throttle = clampf(throttle, -1.0, 1.0)
	_ai_steer = clampf(steer, -1.0, 1.0)
	_ai_handbrake = handbrake


func can_be_entered() -> bool:
	## Parked (or abandoned) and not wrecked; design: target speed <= 40 px/s.
	## Ambient traffic (TrafficAI civilian driver) can be carjacked under the same speed rule.
	var free_seat := driver_mode == DriverMode.NONE or (driver_mode == DriverMode.AI and traffic_controlled)
	return free_seat and damage_stage != DamageStage.EXPLODED and absf(get_forward_speed()) <= 40.0


func is_destroyed() -> bool:
	return damage_stage == DamageStage.EXPLODED


func get_forward() -> Vector2:
	return Vector2.RIGHT.rotated(rotation)


func get_speed() -> float:
	return velocity.length()


func get_forward_speed() -> float:
	return velocity.dot(get_forward())


func get_speed_kmh() -> float:
	return get_speed() * PX_TO_KMH


func get_speed_mph() -> float:
	return get_speed_kmh() * KMH_TO_MPH


func get_health_ratio() -> float:
	return clampf(hp / max_hp, 0.0, 1.0)


func get_state_name() -> String:
	return "%s/%s" % [OCCUPANCY_NAMES[driver_mode], DAMAGE_NAMES[damage_stage]]


func get_door_point(driver_side: bool = true) -> Vector2:
	## Design: driver door (0, -(W/2 + 4)) = left side when facing east.
	var local := Vector2(0.0, -(size.y * 0.5 + 4.0) if driver_side else size.y * 0.5 + 4.0)
	return to_global(local)


func toggle_siren() -> void:
	if is_police:
		siren_on = not siren_on


func respray(new_color: Color) -> void:
	## Spray shop: new paint (procedural cars re-tint, art strips get a palette modulate).
	sprayed = true
	body_color = new_color
	if uses_art:
		stack.self_modulate = new_color.lerp(Color.WHITE, 0.55)
	else:
		stack.slices = ProceduralSlices.car(vehicle_id, new_color)
	repair()


func secure_after_delivery(lock_time: float = 4.0) -> void:
	## Mission hand-over (M4 / kept mission cars): a burning wreck must not blow up next to
	## the player once delivered. Stops the fire countdown (back to black smoke, HP floored
	## just above the burning threshold) and ignores damage for `lock_time` seconds.
	if damage_stage == DamageStage.EXPLODED:
		return
	if damage_stage == DamageStage.BURNING:
		hp = maxf(hp, ceilf(max_hp * 0.12))
		_burn_timer = 0.0
		modulate = Color.WHITE
		_set_stage(DamageStage.SMOKE_BLACK)
	damage_lock = maxf(damage_lock, lock_time)
	force_brake = false


func is_burning() -> bool:
	return damage_stage == DamageStage.BURNING


func repair() -> void:
	hp = max_hp
	_burn_timer = 0.0
	_set_stage(DamageStage.INTACT)
	modulate = Color.WHITE


# ---------------------------------------------------------------- simulation
func _physics_process(delta: float) -> void:
	_clock += delta
	damage_lock = maxf(0.0, damage_lock - delta)
	_read_input()
	_simulate(delta)
	_update_damage(delta)
	_update_siren(delta)
	_water_check -= delta
	if _water_check <= 0.0:
		_water_check = 0.2
		_unstick_from_water()


func _unstick_from_water() -> void:
	## gta6/04 §3.1 D5: an actor inside WATER is put back on the nearest drivable cell.
	if _city == null or not is_instance_valid(_city):
		_city = CityMap.find(get_tree())
	if _city and _city.is_in_water(global_position):
		global_position = _city.nearest_passable(global_position, true)
		velocity = Vector2.ZERO


func _read_input() -> void:
	match driver_mode:
		DriverMode.PLAYER:
			throttle_input = Input.get_axis("move_down", "move_up")
			steer_input = Input.get_axis("move_left", "move_right")
			handbrake_input = Input.is_action_pressed("handbrake")
			if is_police and Input.is_action_just_pressed("siren"):
				toggle_siren()
		DriverMode.AI:
			throttle_input = _ai_throttle
			steer_input = _ai_steer
			handbrake_input = _ai_handbrake
		_:
			throttle_input = 0.0
			steer_input = 0.0
			handbrake_input = get_speed() < 5.0
	if force_brake:
		throttle_input = -1.0 if get_forward_speed() > 5.0 else 0.0
		handbrake_input = get_speed() < 5.0
	if damage_stage == DamageStage.EXPLODED:
		throttle_input = 0.0
		handbrake_input = true


func _surface() -> Dictionary:
	if _city == null or not is_instance_valid(_city):
		_city = CityMap.find(get_tree())
	if _city:
		return _city.get_surface(global_position)
	return {"grip": 1.0, "top": 1.0}


func _simulate(delta: float) -> void:
	var fwd := get_forward()
	var right := fwd.rotated(PI * 0.5)
	var v_long := velocity.dot(fwd)
	var v_lat := velocity.dot(right)
	var surf := _surface()
	var dmg := 0.85 if damage_stage == DamageStage.SMOKE_BLACK else 1.0
	var top := top_speed * float(surf["top"]) * dmg * top_speed_mult
	# 1) longitudinal
	var prev_long := v_long
	if throttle_input > 0.05:
		if v_long >= -5.0:
			v_long += accel * dmg * throttle_input * delta
		else:
			v_long += brake_decel * throttle_input * delta
	elif throttle_input < -0.05:
		var brake := -throttle_input
		if v_long > 5.0:
			v_long -= brake_decel * brake * delta
		elif auto_reverse:
			v_long -= reverse_accel * brake * delta
	else:
		v_long = move_toward(v_long, 0.0, coast_drag * delta)
	if handbrake_input:
		v_long = move_toward(v_long, 0.0, handbrake_decel * delta)
	if v_long > top:   # over the (surface / damage) limit: bleed speed off, never accelerate
		v_long = maxf(top, prev_long - brake_decel * 0.5 * delta) if prev_long > top else top
	v_long = maxf(v_long, -reverse_speed)
	# 2) steering: weak at low speed, mild understeer near top speed
	var s := absf(v_long) / top_speed
	var factor := clampf(absf(v_long) / (0.25 * top_speed), 0.0, 1.0) * (1.0 - 0.35 * clampf(s, 0.0, 1.0))
	var hb_mult := handbrake_steer_mult if handbrake_input else 1.0
	rotation += deg_to_rad(turn_rate) * steer_input * factor * hb_mult * signf(v_long) * delta
	rotation += deg_to_rad(_spin) * delta
	_spin = move_toward(_spin, 0.0, 360.0 * delta)
	# 3) lateral grip (exponential decay). Velocity is re-projected on the new heading so
	#    turning creates slip that grip then removes -> natural drifts with low grip.
	var g := (handbrake_grip if handbrake_input else grip * driver_grip_mult) * float(surf["grip"])
	if not handbrake_input and absf(v_lat) > DRIFT_LATERAL:
		g *= slide_grip_factor
	v_lat *= exp(-g * delta)
	lateral_speed = v_lat
	drifting = absf(v_lat) > DRIFT_LATERAL
	velocity = fwd * v_long + right * v_lat
	var pre_velocity := velocity
	move_and_slide()
	_handle_collisions(pre_velocity)
	_emit_skid_marks(v_long)


func _handle_collisions(pre_velocity: Vector2) -> void:
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var other := col.get_collider()
		var n := col.get_normal()
		var other_vel := Vector2.ZERO
		var other_car := other as VehicleController
		if other_car:
			other_vel = other_car.velocity
		var v_rel := (other_vel - pre_velocity).dot(n)     # closing speed along the normal
		if v_rel <= 0.0:
			continue
		var key := other.get_instance_id() if other else 0
		if _clock - float(_recent_hits.get(key, -10.0)) < 0.25:
			continue
		_recent_hits[key] = _clock
		var m_other := other_car.mass if other_car else mass
		var ratio := m_other / (mass + m_other)
		if other_car:
			other_car._recent_hits[get_instance_id()] = other_car._clock
			if driver_mode == DriverMode.PLAYER:
				other_car._last_player_hit = other_car._clock
			elif other_car.driver_mode == DriverMode.PLAYER:
				_last_player_hit = _clock
			# 1D inelastic exchange along the normal (restitution 0.3)
			var a := pre_velocity.dot(n)
			var b := other_vel.dot(n)
			var m1 := mass
			var m2 := other_car.mass
			var a2 := (m1 * a + m2 * b + m2 * RESTITUTION * (b - a)) / (m1 + m2)
			var b2 := (m1 * a + m2 * b + m1 * RESTITUTION * (a - b)) / (m1 + m2)
			velocity = pre_velocity + n * (a2 - a)
			other_car.velocity = other_vel + n * (b2 - b)
			var lighter := self if m1 < m2 else other_car
			lighter._spin += v_rel * 0.5 * (1.0 if randf() < 0.5 else -1.0)
			other_car.apply_damage(floorf(DAMAGE_K * maxf(0.0, v_rel - DAMAGE_V0) * m1 / (m1 + m2)))
		else:
			velocity = pre_velocity - (1.0 + RESTITUTION) * pre_velocity.dot(n) * n
		apply_damage(floorf(DAMAGE_K * maxf(0.0, v_rel - DAMAGE_V0) * ratio))
		if v_rel >= 60.0 and (driver_mode == DriverMode.PLAYER or (other_car and other_car.driver_mode == DriverMode.PLAYER) or other_car == null):
			_crash_feedback(v_rel, col.get_position())
		crashed.emit(v_rel, other)
		if driver_mode == DriverMode.PLAYER and other_car and other_car.is_police and v_rel >= DAMAGE_V0:
			var wm := WantedManager.find(get_tree())
			if wm:
				wm.report_crime("hit_police")


func _crash_feedback(v_rel: float, at: Vector2) -> void:
	## J2/J4: light (60-160 px/s) / heavy (>= 160) crash SFX, sparks, heavy = 60 ms hit-stop.
	var heavy := v_rel >= 160.0
	AudioManager.play(get_tree(), "crash_heavy" if heavy else "crash_light", at, AudioManager.PRIO_CRASH)
	if v_rel >= 100.0:
		Juice.hit_spark(self, at)
	if heavy and driver_mode == DriverMode.PLAYER:
		TimeFX.hit(get_tree(), 60)


func apply_damage(amount: float) -> void:
	## HP no longer changes once Burning (design 02 §2.3).
	if amount <= 0.0 or damage_stage >= DamageStage.BURNING or damage_lock > 0.0:
		return
	if driver_mode == DriverMode.PLAYER:
		amount *= driver_damage_mult
	hp = maxf(0.0, hp - amount)
	var r := get_health_ratio()
	var stage := DamageStage.INTACT
	if r <= 0.10:
		stage = DamageStage.BURNING
	elif r <= 0.25:
		stage = DamageStage.SMOKE_BLACK
	elif r <= 0.50:
		stage = DamageStage.SMOKE_WHITE
	elif r <= 0.85:
		stage = DamageStage.SCRATCHED
	if stage != damage_stage:
		_set_stage(stage)


func _set_stage(stage: int) -> void:
	damage_stage = stage
	if stage == DamageStage.BURNING:
		_burn_timer = burn_time
	match stage:
		DamageStage.INTACT:
			modulate = Color.WHITE
			_glass_done = false
			smoke.emitting = false
		DamageStage.SCRATCHED:
			modulate = Color(0.85, 0.85, 0.85)
			if not _glass_done and is_inside_tree():
				_glass_done = true
				AudioManager.play(get_tree(), "glass", global_position, AudioManager.PRIO_CRASH)
		DamageStage.SMOKE_WHITE:
			smoke.color = GBAPalette.SILVER
			smoke.emitting = true
		DamageStage.SMOKE_BLACK:
			smoke.color = GBAPalette.SLATE
			smoke.emitting = true
		DamageStage.BURNING:
			smoke.color = GBAPalette.ORANGE
			smoke.emitting = true
		DamageStage.EXPLODED:
			modulate = Color(0.3, 0.28, 0.28)
			smoke.color = GBAPalette.INK
			siren_on = false
	damage_stage_changed.emit(stage)


func _update_damage(delta: float) -> void:
	if damage_stage != DamageStage.BURNING:
		return
	_burn_timer -= delta
	if _burn_timer < 1.5:
		modulate = Color.WHITE if int(_burn_timer * 8.0) % 2 == 0 else Color(1.6, 1.6, 1.6)
	if _burn_timer <= 0.0:
		explode()


func explode() -> void:
	if damage_stage == DamageStage.EXPLODED:
		return
	_set_stage(DamageStage.EXPLODED)
	velocity *= 0.2
	for node in get_tree().get_nodes_in_group(GROUP):
		var v := node as VehicleController
		if v == self:
			continue
		var d := v.global_position.distance_to(global_position)
		if d < explode_radius * 2.0:
			var t := clampf(d / (explode_radius * 2.0), 0.0, 1.0)
			v.apply_damage(lerpf(400.0, 100.0, t))
			v.velocity += (v.global_position - global_position).normalized() * 200.0
	for node in get_tree().get_nodes_in_group("pedestrians") + get_tree().get_nodes_in_group("hostiles"):
		if (node as Node2D).global_position.distance_to(global_position) < explode_radius and node.has_method("knock_down"):
			node.call("knock_down", ((node as Node2D).global_position - global_position).normalized() * 200.0, false)
	if driver_mode == DriverMode.PLAYER or _clock - _last_player_hit < 8.0:
		var wm := WantedManager.find(get_tree())
		if wm:
			wm.report_crime("destroy_police" if is_police and driver_mode != DriverMode.PLAYER else "destroy_vehicle")
	exploded.emit()


func _wheel_positions() -> Array[Vector2]:
	var hx := size.x * 0.5 - 6.0
	var hy := size.y * 0.5 - 1.5
	return [to_global(Vector2(-hx, -hy)), to_global(Vector2(-hx, hy))]


func _emit_skid_marks(v_long: float) -> void:
	var braking := (throttle_input < -0.05 and v_long > 120.0) or (handbrake_input and get_speed() > 40.0)
	var wheels := _wheel_positions()
	if drifting and get_speed() > 30.0:
		_puff_timer -= get_physics_process_delta_time()
		if _puff_timer <= 0.0:
			_puff_timer = 0.07
			if Juice.drift_smoke(self, wheels[smoke_puffs % wheels.size()], -velocity * 0.15):
				smoke_puffs += 1
	if drifting or braking:
		if _last_wheels.size() == wheels.size() and _last_wheels[0].distance_to(wheels[0]) >= 2.0:
			var marks := SkidMarks.find(get_tree())
			if marks:
				for i in wheels.size():
					marks.add_mark(_last_wheels[i], wheels[i])
			_last_wheels = wheels
		elif _last_wheels.size() != wheels.size():
			_last_wheels = wheels
	else:
		_last_wheels.clear()


func _update_siren(delta: float) -> void:
	if not is_police or not siren_on:
		return
	_siren_timer += delta
	if _siren_timer >= 1.0 / (siren_flash_hz * 2.0):
		_siren_timer = 0.0
		_siren_phase = 1 - _siren_phase
		_update_lightbar()


func _update_lightbar() -> void:
	if stack == null or _lightbar_frames.is_empty() or _lightbar_layer < 0:
		return
	var frame := _lightbar_frames[2]
	if siren_on:
		frame = _lightbar_frames[_siren_phase]
	stack.set_layer_texture(_lightbar_layer, frame)


func light_state() -> String:
	## gta6/05 V3 rear lights: "brake" (braking / handbrake while moving), "reverse", "" (normal).
	if is_destroyed() or driver_mode == DriverMode.NONE:
		return ""
	var fs := get_forward_speed()
	if throttle_input < -0.05 and fs < -2.0:
		return "reverse"
	if (throttle_input < -0.05 and fs > 5.0) or (handbrake_input and get_speed() > 5.0) or force_brake:
		return "brake"
	return ""


func get_siren_phase() -> int:
	## 0 = red, 1 = blue, -1 = off (used by the radar blinking).
	return _siren_phase if siren_on else -1


func _on_hit_area_body_entered(body: Node) -> void:
	if not body.has_method("knock_down"):
		return
	var rel := velocity.length()
	if rel < DAMAGE_V0:
		return
	var by_player := driver_mode == DriverMode.PLAYER
	var killed := false
	if body.has_method("apply_damage"):
		killed = bool(body.call("apply_damage", floorf(0.4 * rel)))
	if rel >= 80.0 or killed:
		body.call("knock_down", velocity, by_player)
		if by_player:
			Juice.shake(self, 0.5, 0.12)
			TimeFX.hit(get_tree(), 40)
	hit_pedestrian.emit(body)
	if by_player and not ("no_wanted" in body and body.get("no_wanted") == true):
		var wm := WantedManager.find(get_tree())
		if wm:
			wm.report_crime("kill_pedestrian" if killed else "hit_pedestrian")

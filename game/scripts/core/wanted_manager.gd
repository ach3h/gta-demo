class_name WantedManager
extends Node
## GTA style wanted level, 0 - 5 stars (docs/design/03 §2, extended from 3 to 5 stars).
##
## * report_crime(kind) adds "heat" (more when police currently see the player) and may
##   apply a minimum star floor (hitting a cop, stealing a cruiser ...).
## * level = number of HEAT_THRESHOLDS reached (20/60/120 per design, +200/300 for 4-5 ★).
## * Police that see the player call notify_seen() every frame.
## * Unseen for `unseen_grace` s starts the escape timer (ESCAPE_TIME per star); when it
##   runs out the level drops one star (gradual decay) and heat is lowered to match.
## Found by other nodes through the "wanted_manager" group / WantedManager.find().

signal wanted_changed(level: int, previous: int)
signal crime_reported(kind: String, level: int)

const MAX_LEVEL := 5
## 0★ witness radii (gta6/05 Q5-3) and the shots_fired throttle.
const WITNESS_FOOT := 256.0
const WITNESS_CAR := 320.0
const SHOTS_THROTTLE := 3.0
const GROUP := "wanted_manager"
const HEAT_THRESHOLDS: Array[float] = [20.0, 60.0, 120.0, 200.0, 300.0]
const HEAT_CAP := 350.0
const ESCAPE_TIME: Array[float] = [0.0, 6.0, 10.0, 15.0, 20.0, 25.0]
## kind: [heat unseen, heat seen by police, minimum stars]
const CRIMES := {
	"hit_pedestrian": [10.0, 20.0, 0],
	"kill_pedestrian": [20.0, 30.0, 0],
	"hit_police": [15.0, 15.0, 1],
	"steal_police_car": [30.0, 30.0, 1],
	"destroy_vehicle": [25.0, 35.0, 0],
	"destroy_police": [40.0, 40.0, 2],
	"hit_vehicle": [0.0, 3.0, 0],
	# gta6 additions (gta6/03 §0.2, M3/M6/M7)
	"shoot_police": [30.0, 40.0, 1],
	"partner_shoot_police": [40.0, 40.0, 1],
	"shots_fired": [4.0, 10.0, 0],
	"robbery_seen": [10.0, 10.0, 0],
	"plant_seen": [40.0, 40.0, 1],
	"kill_police": [40.0, 50.0, 2],
	# gta6/05 P2 V4: crossing a red light in police sight (hit_vehicle level)
	"run_red_light": [0.0, 3.0, 0],
}

@export var max_level: int = MAX_LEVEL
@export var unseen_grace: float = 1.0
## Multiplier on ESCAPE_TIME (tests / difficulty).
@export var escape_time_scale: float = 1.0

var level: int = 0
var heat: float = 0.0
var time_unseen: float = 0.0
var escape_timer: float = 0.0
## Star floor set by missions (set_min_wanted / robbery floors): never decays below it
## until released (min_level = 0).
var min_level: int = 0
## While > 0 the level cannot decay (M8: 3★ locked 20 s).
var lock_timer: float = 0.0
## Missions disable gaining stars from crimes against gangs etc. (unused by default).
var enabled: bool = true
var _clock: float = 0.0
var _last_shots: float = -100.0
## Was the last reported crime witnessed (tests / HUD).
var last_crime_seen: bool = false


func _ready() -> void:
	add_to_group(GROUP)


static func find(tree: SceneTree) -> WantedManager:
	if tree == null:
		return null
	return tree.get_first_node_in_group(GROUP) as WantedManager


static func threshold_for(stars: int) -> float:
	return 0.0 if stars <= 0 else HEAT_THRESHOLDS[mini(stars, MAX_LEVEL) - 1]


func is_seen() -> bool:
	return time_unseen < unseen_grace


func report_crime(kind: String) -> bool:
	## Returns false when ignored (disabled / shots_fired throttled to once per 3 s).
	if not enabled:
		return false
	if kind == "shots_fired":
		if _clock - _last_shots < SHOTS_THROTTLE:
			return false
		_last_shots = _clock
	var spec: Array = CRIMES.get(kind, [5.0, 10.0, 0])
	# gta6/05 D1 fix: at 0★ nobody "sees" the player yet, so ask nearby police directly
	var seen := is_seen() if level > 0 else police_witness()
	last_crime_seen = seen
	heat = minf(heat + float(spec[1] if seen else spec[0]), HEAT_CAP)
	var floor_stars := mini(int(spec[2]), max_level)
	if floor_stars > 0:
		heat = maxf(heat, threshold_for(floor_stars))
	escape_timer = 0.0
	_update_level()
	crime_reported.emit(kind, level)
	return true


func police_witness() -> bool:
	## 0★ sight check (MVP-03 §1): a cop on foot within 256 px or a manned police car within
	## 320 px with a clear line of sight to the player.
	var p := get_tree().get_first_node_in_group("player") as PlayerController if is_inside_tree() else null
	if p == null:
		return false
	var at := p.get_focus_body().global_position
	var world := p.get_world_2d()
	for node in get_tree().get_nodes_in_group(HostileNPC.GROUP):
		var h := node as HostileNPC
		if h and h.is_police() and not h.is_down() and h.global_position.distance_to(at) <= WITNESS_FOOT \
				and Combat.has_line_of_sight(world, h.global_position, at):
			return true
	for node in get_tree().get_nodes_in_group(VehicleController.GROUP):
		var v := node as VehicleController
		if v and v.is_police and not v.is_destroyed() and v.driver_mode == VehicleController.DriverMode.AI \
				and v.global_position.distance_to(at) <= WITNESS_CAR and Combat.has_line_of_sight(world, v.global_position, at):
			return true
	return false


func set_level(value: int) -> void:
	heat = threshold_for(clampi(value, 0, max_level))
	escape_timer = 0.0
	_update_level()


func clear() -> void:
	## Full reset (spray shop / busted / wasted / soft reset): also drops floors and locks.
	_last_shots = -100.0
	heat = 0.0
	escape_timer = 0.0
	min_level = 0
	lock_timer = 0.0
	_update_level()


func set_min_level(stars: int, raise_now: bool = true) -> void:
	## Mission `set_min_wanted`: raise to at least `stars` and keep that floor until it is
	## released with set_min_level(0) (or the player escapes after release).
	min_level = clampi(stars, 0, max_level)
	if raise_now and min_level > 0:
		heat = maxf(heat, threshold_for(min_level))
		escape_timer = 0.0
		_update_level()


func raise_to(stars: int) -> void:
	## One-off floor (robbery count, plant seen): heat >= threshold, decays normally.
	heat = maxf(heat, threshold_for(clampi(stars, 0, max_level)))
	escape_timer = 0.0
	_update_level()


func lock_level(stars: int, seconds: float) -> void:
	raise_to(stars)
	lock_timer = maxf(lock_timer, seconds)


func notify_seen() -> void:
	time_unseen = 0.0
	escape_timer = 0.0


func is_evading() -> bool:
	return level > 0 and not is_seen() and lock_timer <= 0.0 and level > min_level


func get_escape_progress() -> float:
	## 0..1 progress of losing the current star (HUD stars blink while > 0).
	if level <= 0:
		return 0.0
	return clampf(escape_timer / (ESCAPE_TIME[level] * escape_time_scale), 0.0, 1.0)


func _process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	_clock += delta
	time_unseen += delta
	lock_timer = maxf(0.0, lock_timer - delta)
	if level <= 0 or is_seen() or lock_timer > 0.0:
		return
	if min_level > 0 and level <= min_level:
		escape_timer = 0.0
		return
	escape_timer += delta
	if escape_timer >= ESCAPE_TIME[level] * escape_time_scale:
		escape_timer = 0.0
		heat = threshold_for(level - 1)
		_update_level()


func _update_level() -> void:
	var new_level := 0
	for i in HEAT_THRESHOLDS.size():
		if heat >= HEAT_THRESHOLDS[i]:
			new_level = i + 1
	new_level = mini(new_level, max_level)
	if new_level != level:
		var prev := level
		level = new_level
		wanted_changed.emit(level, prev)

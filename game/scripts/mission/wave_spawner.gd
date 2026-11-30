class_name WaveSpawner
extends Node
## Spawns hostile waves one after another (gta6/03 M10 emergency: SWAT squad from the
## swat_van; reusable for defend / shoot-out set pieces). Each wave:
##   {"delay": s, "count": n, "faction": "swat", "weapon": "smg", "hp": 80,
##    "tiles": [[x, y], ...] | "near_tag": "swat_van" | "near_player": 160}
## The next wave starts `delay` s after the previous wave is all down (or immediately when
## "overlap": true). `finished` fires after the last wave is cleared.

signal wave_started(index: int)
signal finished

var manager: MissionManager
var waves: Array = []
var current: int = -1
var alive: Array[HostileNPC] = []
var _timer: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 77
	_timer = float((waves[0] as Dictionary).get("delay", 0.0)) if waves.size() > 0 else 0.0


func is_done() -> bool:
	return current >= waves.size() - 1 and _alive_count() == 0 and current >= 0


func _alive_count() -> int:
	var n := 0
	for h in alive:
		if is_instance_valid(h) and not h.is_down():
			n += 1
	return n


func _physics_process(delta: float) -> void:
	if manager == null or waves.is_empty():
		return
	if current >= 0 and _alive_count() > 0 and not bool((waves[current] as Dictionary).get("overlap", false)):
		return
	if current >= waves.size() - 1:
		if _alive_count() == 0:
			finished.emit()
			set_physics_process(false)
		return
	_timer -= delta
	if _timer > 0.0:
		return
	current += 1
	_spawn_wave(waves[current])
	if current + 1 < waves.size():
		_timer = float((waves[current + 1] as Dictionary).get("delay", 2.0))


func _spawn_wave(w: Dictionary) -> void:
	var c := manager.city()
	var center: Vector2 = manager.player().get_focus_body().global_position
	if w.has("near_tag") and manager.tagged(String(w["near_tag"])):
		center = (manager.tagged(String(w["near_tag"])) as Node2D).global_position
	elif w.has("near_player"):
		center += Vector2(float(w["near_player"]), 0).rotated(_rng.randf() * TAU)
	var tiles: Array = w.get("tiles", [])
	for i in int(w.get("count", tiles.size())):
		var pos := center + Vector2(14, 0).rotated(i * TAU / maxf(1.0, float(w.get("count", 1))))
		if i < tiles.size():
			pos = c.tile_center(tiles[i])
		pos = c.nearest_passable(pos, false)
		var h := manager._make_hostile({"faction": String(w.get("faction", "swat")), "weapon": String(w.get("weapon", "smg")), "hp": float(w.get("hp", 80)), "start_alert": true}, pos)
		alive.append(h)
	wave_started.emit(current)

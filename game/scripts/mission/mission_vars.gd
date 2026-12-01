class_name MissionVars
extends RefCounted
## Persistent progress = save v2 (gta6/05 U7): user://gta6_save_v2.json (Web: IndexedDB via
## Godot's user:// FS). Holds completed missions, story variables (`heist_towers`,
## `heist_outcome`, Lucia's outfit ...), money, weapons {owned, ammo, current}, armour,
## current character, clock, best{} and a settings mirror. Migrates the internal
## pre-rename files (LEGACY_FILES: v2, then v1) when no current save exists; missing fields get defaults.
## Writes are debounced by the GameWorld (request_save, 1 s); `save_count` counts disk writes.

const VERSION := 2
const PATH := "user://pink_siren_save.json"
## Internal tester saves from before the rename (L3 file names), tried in order.
const LEGACY_FILES: Array[String] = ["gta6_save_v2.json", "gta6_progress.json"]

var completed: Array[String] = []
var values: Dictionary = {}
var money: int = 0
var persist: bool = true
var path: String = PATH
var legacy_paths: Array[String] = default_legacy_paths()
## v2 additions ({} / -1 = not saved yet -> keep the game defaults)
var weapons: Dictionary = {}
var armor: float = 0.0
var character: String = ""
var clock: float = -1.0
var best: Dictionary = {}
var settings: Dictionary = {}
var loaded_version: int = 0
var save_count: int = 0
## Called right before each write (GameWorld copies money / weapons / armour into the vars).
var before_save: Callable


func is_done(id: String) -> bool:
	return completed.has(id)


func mark_done(id: String) -> void:
	if not completed.has(id):
		completed.append(id)


func get_var(key: String, default: Variant = 0) -> Variant:
	return values.get(key, default)


func set_var(key: String, value: Variant) -> void:
	values[key] = value


func add_var(key: String, amount: float) -> void:
	var v: Variant = values.get(key, 0)
	if typeof(v) == TYPE_INT and is_equal_approx(amount, roundf(amount)):
		values[key] = int(v) + int(amount)
	else:
		values[key] = float(v) + amount


func reset() -> void:
	completed.clear()
	values.clear()
	money = 0
	weapons = {}
	armor = 0.0
	character = ""
	clock = -1.0
	best = {}


func to_dict() -> Dictionary:
	return {"version": VERSION, "completed": completed.duplicate(), "values": values.duplicate(), "money": money,
		"weapons": weapons.duplicate(true), "armor": armor, "character": character, "clock": clock,
		"best": best.duplicate(true), "settings": settings.duplicate()}


func from_dict(d: Dictionary) -> void:
	loaded_version = int(d.get("version", 1))
	completed.clear()
	for id: Variant in d.get("completed", []):
		completed.append(String(id))
	values = (d.get("values", {}) as Dictionary).duplicate()
	for k: String in values.keys():
		if typeof(values[k]) == TYPE_FLOAT and is_equal_approx(float(values[k]), roundf(float(values[k]))):
			values[k] = int(values[k])
	money = int(d.get("money", 0))
	var w: Variant = d.get("weapons", {})
	weapons = (w as Dictionary).duplicate(true) if typeof(w) == TYPE_DICTIONARY else {}
	armor = float(d.get("armor", 0.0))
	character = String(d.get("character", ""))
	clock = float(d.get("clock", -1.0))
	var b: Variant = d.get("best", {})
	best = (b as Dictionary).duplicate(true) if typeof(b) == TYPE_DICTIONARY else {}
	var s: Variant = d.get("settings", {})
	settings = (s as Dictionary).duplicate() if typeof(s) == TYPE_DICTIONARY else {}


func save() -> bool:
	if not persist:
		return false
	if before_save.is_valid():
		before_save.call()
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(to_dict(), "  "))
	f.close()
	save_count += 1
	return true


static func _read(file: String) -> Variant:
	if not FileAccess.file_exists(file):
		return null
	var f := FileAccess.open(file, FileAccess.READ)
	if f == null:
		return null
	var d: Variant = JSON.parse_string(f.get_as_text())
	return d if typeof(d) == TYPE_DICTIONARY else null


static func default_legacy_paths() -> Array[String]:
	var out: Array[String] = []
	for f in LEGACY_FILES:
		out.append("user://" + f)
	return out


static func any_exists(files: Array[String]) -> bool:
	for f in files:
		if FileAccess.file_exists(f):
			return true
	return false


func has_save() -> bool:
	return persist and (FileAccess.file_exists(path) or any_exists(legacy_paths))


func load_saved() -> bool:
	if not persist:
		return false
	var d: Variant = _read(path)
	for lp in legacy_paths:
		if d == null:
			d = _read(lp)
	if d == null:
		return false
	from_dict(d)
	return true


func delete_saves() -> void:
	for file in [path] + legacy_paths:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	reset()


static func save_exists() -> bool:
	return FileAccess.file_exists(PATH) or any_exists(default_legacy_paths())

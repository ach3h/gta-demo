class_name MissionVars
extends RefCounted
## Persistent story state (gta6/04 §5: user://gta6_progress.json): completed missions,
## best results, `heist_towers`, `heist_outcome`, money, Lucia's outfit.

const PATH := "user://gta6_progress.json"

var completed: Array[String] = []
var values: Dictionary = {}
var money: int = 0
var persist: bool = true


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


func to_dict() -> Dictionary:
	return {"version": 1, "completed": completed.duplicate(), "values": values.duplicate(), "money": money}


func from_dict(d: Dictionary) -> void:
	completed.clear()
	for id: Variant in d.get("completed", []):
		completed.append(String(id))
	values = (d.get("values", {}) as Dictionary).duplicate()
	for k: String in values.keys():
		if typeof(values[k]) == TYPE_FLOAT and is_equal_approx(float(values[k]), roundf(float(values[k]))):
			values[k] = int(values[k])
	money = int(d.get("money", 0))


func save() -> bool:
	if not persist:
		return false
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(to_dict(), "  "))
	return true


func load_saved() -> bool:
	if not persist or not FileAccess.file_exists(PATH):
		return false
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return false
	var d: Variant = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		return false
	from_dict(d)
	return true

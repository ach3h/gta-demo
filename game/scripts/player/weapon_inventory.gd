class_name WeaponInventory
extends RefCounted
## Classic GTA arsenal carried by the player: 5 slots (1 拳头 / 2 手枪 / 3 冲锋枪 / 4 霰弹枪 /
## 5 手雷). Each slot has an owned flag and an ammo count (fist = infinite). Selection by
## slot number, cycling (mouse wheel / Tab) skips weapons that are not owned or are empty.
## Combat numbers live in Combat.WEAPONS (combat_id), shop prices are used by AmmuNation.

signal changed(slot: int)
signal ammo_changed(id: String, ammo: int)

const SLOTS: Array[String] = ["fist", "pistol", "smg", "shotgun", "grenade"]
const INFINITE := -1
const DEFS := {
	"fist": {"name": "拳头", "combat_id": "player_fist", "max": INFINITE, "drive_by": false,
		"price": 0, "ammo_price": 0, "pack": 0, "icon": "fist"},
	"pistol": {"name": "手枪", "combat_id": "player_pistol", "max": 240, "drive_by": true,
		"price": 200, "ammo_price": 60, "pack": 34, "icon": "pistol"},
	"smg": {"name": "冲锋枪", "combat_id": "player_smg", "max": 480, "drive_by": true,
		"price": 600, "ammo_price": 120, "pack": 90, "icon": "smg"},
	"shotgun": {"name": "霰弹枪", "combat_id": "player_shotgun", "max": 60, "drive_by": false,
		"price": 900, "ammo_price": 150, "pack": 8, "icon": "shotgun"},
	"grenade": {"name": "手雷", "combat_id": "player_grenade", "max": 15, "drive_by": false,
		"price": 750, "ammo_price": 300, "pack": 3, "icon": "grenade"},
}
## Start kit: fists + pistol with plenty of rounds, a taste of SMG / shotgun / grenades.
const START_AMMO := {"pistol": 102, "smg": 90, "shotgun": 8, "grenade": 2}

var owned: Dictionary = {}
var ammo: Dictionary = {}
var current: int = 1


func _init(start_kit: bool = true) -> void:
	for id in SLOTS:
		owned[id] = id == "fist"
		ammo[id] = INFINITE if id == "fist" else 0
	if start_kit:
		for id: String in START_AMMO:
			give(id, int(START_AMMO[id]))
	current = 1 if owned["pistol"] else 0


static func def(id: String) -> Dictionary:
	return DEFS.get(id, DEFS["fist"])


func current_id() -> String:
	return SLOTS[current]


func current_def() -> Dictionary:
	return def(current_id())


func combat_id() -> String:
	return String(current_def()["combat_id"])


func is_infinite(id: String) -> bool:
	return int(def(id)["max"]) == INFINITE


func get_ammo(id: String) -> int:
	return int(ammo.get(id, 0))


func has_ammo(id: String) -> bool:
	return bool(owned.get(id, false)) and (is_infinite(id) or get_ammo(id) > 0)


func is_usable(slot: int) -> bool:
	return slot >= 0 and slot < SLOTS.size() and has_ammo(SLOTS[slot])


func give(id: String, amount: int) -> bool:
	## Unlock `id` and add ammo (capped). Returns false when nothing changed (already full).
	if not DEFS.has(id):
		return false
	var was_owned := bool(owned[id])
	owned[id] = true
	if is_infinite(id):
		return not was_owned
	var before := get_ammo(id)
	ammo[id] = mini(int(def(id)["max"]), before + maxi(0, amount))
	if get_ammo(id) != before:
		ammo_changed.emit(id, get_ammo(id))
	return get_ammo(id) != before or not was_owned


func is_full(id: String) -> bool:
	return bool(owned.get(id, false)) and (is_infinite(id) or get_ammo(id) >= int(def(id)["max"]))


func consume(n: int = 1, id: String = "") -> bool:
	## Use n rounds of `id` (default: the current weapon). Returns false when empty. An emptied
	## current weapon switches to the next usable one (ends on the fists).
	if id == "":
		id = current_id()
	if is_infinite(id):
		return true
	if get_ammo(id) < n:
		return false
	ammo[id] = get_ammo(id) - n
	ammo_changed.emit(id, get_ammo(id))
	if get_ammo(id) == 0 and id == current_id():
		cycle(1)
	return true


func select(slot: int) -> bool:
	if not is_usable(slot) or slot == current:
		return slot == current and is_usable(slot)
	current = slot
	changed.emit(current)
	return true


func select_id(id: String) -> bool:
	return select(SLOTS.find(id))


func cycle(direction: int) -> int:
	## Next / previous usable slot (wraps, always ends on at least the fists).
	var n := SLOTS.size()
	for i in range(1, n + 1):
		var s := posmod(current + direction * i, n)
		if is_usable(s):
			if s != current:
				current = s
				changed.emit(current)
			return current
	return current


func ammo_text(id: String = "") -> String:
	if id == "":
		id = current_id()
	return "无限" if is_infinite(id) else str(get_ammo(id))


func has_any_gun() -> bool:
	for id in ["pistol", "smg", "shotgun"]:
		if has_ammo(id):
			return true
	return false


func confiscate() -> void:
	## BUSTED (gta6/05 Q5-2): every gun and all ammo taken, fists only.
	for id in SLOTS:
		owned[id] = id == "fist"
		ammo[id] = INFINITE if id == "fist" else 0
		if id != "fist":
			ammo_changed.emit(id, 0)
	current = 0
	changed.emit(current)


func to_dict() -> Dictionary:
	return {"owned": owned.duplicate(), "ammo": ammo.duplicate(), "current": current_id()}


func from_dict(d: Dictionary) -> void:
	## Save v2 restore; unknown / missing ids fall back to "not owned".
	var o: Dictionary = d.get("owned", {})
	var a: Dictionary = d.get("ammo", {})
	for id in SLOTS:
		owned[id] = id == "fist" or bool(o.get(id, false))
		if is_infinite(id):
			ammo[id] = INFINITE
		else:
			ammo[id] = clampi(int(a.get(id, 0)), 0, int(def(id)["max"]))
	var cur := SLOTS.find(String(d.get("current", "")))
	current = cur if is_usable(cur) else (1 if is_usable(1) else 0)
	changed.emit(current)

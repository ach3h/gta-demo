class_name WeaponInventory
extends RefCounted
## Classic GTA arsenal carried by the player: 5 slots (1 拳头 / 2 手枪 / 3 冲锋枪 / 4 霰弹枪 /
## 5 手雷). Each slot has an owned flag and an ammo count (fist = infinite). Selection by
## slot number, cycling (mouse wheel / Tab) skips weapons that are not owned or are empty.
## Combat numbers live in Combat.WEAPONS (combat_id), shop prices are used by AmmuNation.
## gta6/05 P2 J5 magazines: pistol 12 / 1.1 s, SMG 30 / 1.6 s, shotgun 6 shells loaded one by
## one (0.4 s each, firing interrupts), fists + grenades have none. `ammo[id]` stays the total
## carried rounds (mag + reserve, so shops / pickups / caps are unchanged); `mag[id]` is the
## loaded part. No firing while a reload runs (shotgun: a loaded shell cancels it); switching
## weapons cancels; in a car reload times x1.5. An empty mag auto-reloads; R reloads by hand.

signal changed(slot: int)
signal ammo_changed(id: String, ammo: int)
signal reload_started(id: String, seconds: float)
signal reload_finished(id: String)
signal shell_loaded(id: String)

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
## id -> [magazine size, reload seconds (shotgun: per shell)]
const MAGS := {"pistol": [12, 1.1], "smg": [30, 1.6], "shotgun": [6, 0.4]}
const VEHICLE_RELOAD_MULT := 1.5
## Start kit: fists + pistol with plenty of rounds, a taste of SMG / shotgun / grenades.
const START_AMMO := {"pistol": 102, "smg": 90, "shotgun": 8, "grenade": 2}

var owned: Dictionary = {}
var ammo: Dictionary = {}
var current: int = 1
var mag: Dictionary = {}
## Reload in progress ("" = none): weapon id, seconds left / total of the current step.
var reload_id: String = ""
var reload_left: float = 0.0
var reload_total: float = 0.0
var reloads_done: int = 0


func _init(start_kit: bool = true) -> void:
	for id in SLOTS:
		owned[id] = id == "fist"
		ammo[id] = INFINITE if id == "fist" else 0
		mag[id] = 0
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
	if uses_mag(id) and get_mag(id) == 0 and reload_id != id:
		mag[id] = mini(mag_size(id), get_ammo(id))    # a fresh gun / pack comes loaded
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
	if uses_mag(id):
		if get_mag(id) < n:
			return false
		mag[id] = get_mag(id) - n
	ammo[id] = get_ammo(id) - n
	ammo_changed.emit(id, get_ammo(id))
	if get_ammo(id) == 0 and id == current_id():
		cycle(1)
	return true


func select(slot: int) -> bool:
	if not is_usable(slot) or slot == current:
		return slot == current and is_usable(slot)
	cancel_reload()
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
				cancel_reload()
				current = s
				changed.emit(current)
			return current
	return current


func ammo_text(id: String = "") -> String:
	## "无限" (fists) / "3" (grenades) / "12/90" (mag / reserve).
	if id == "":
		id = current_id()
	if is_infinite(id):
		return "无限"
	if uses_mag(id):
		return "%d/%d" % [get_mag(id), get_reserve(id)]
	return str(get_ammo(id))


# ---------------------------------------------------------------- magazines (J5)
static func uses_mag(id: String) -> bool:
	return MAGS.has(id)


static func mag_size(id: String) -> int:
	return int(MAGS[id][0]) if MAGS.has(id) else 0


static func reload_time(id: String, in_vehicle: bool = false) -> float:
	return (float(MAGS[id][1]) if MAGS.has(id) else 0.0) * (VEHICLE_RELOAD_MULT if in_vehicle else 1.0)


func get_mag(id: String) -> int:
	return int(mag.get(id, 0))


func get_reserve(id: String) -> int:
	return maxi(0, get_ammo(id) - get_mag(id))


func is_reloading(id: String = "") -> bool:
	return reload_id != "" and (id == "" or id == reload_id)


func reload_progress() -> float:
	## 0..1 of the running reload step (shotgun: of the current shell); 0 when idle.
	if reload_id == "" or reload_total <= 0.0:
		return 0.0
	return clampf(1.0 - reload_left / reload_total, 0.0, 1.0)


func can_fire(id: String) -> bool:
	## Loaded round available and no blocking reload (shotgun: loaded shells interrupt it).
	if not uses_mag(id):
		return has_ammo(id)
	if get_mag(id) <= 0:
		return false
	if reload_id == id and id != "shotgun":
		return false
	return true


func needs_reload(id: String) -> bool:
	return uses_mag(id) and get_mag(id) < mag_size(id) and get_reserve(id) > 0


func start_reload(id: String = "", in_vehicle: bool = false) -> bool:
	## R / empty mag / touch tap. False when full, no reserve or already reloading.
	if id == "":
		id = current_id()
	if not bool(owned.get(id, false)) or not needs_reload(id) or reload_id == id:
		return false
	reload_id = id
	reload_total = reload_time(id, in_vehicle)
	reload_left = reload_total
	reload_started.emit(id, reload_total)
	return true


func cancel_reload() -> void:
	reload_id = ""
	reload_left = 0.0
	reload_total = 0.0


func tick(delta: float, in_vehicle: bool = false) -> void:
	if reload_id == "":
		return
	if not needs_reload(reload_id):
		cancel_reload()
		return
	reload_left -= delta
	if reload_left > 0.0:
		return
	var id := reload_id
	if id == "shotgun":
		mag[id] = get_mag(id) + 1
		shell_loaded.emit(id)
		if needs_reload(id):
			reload_total = reload_time(id, in_vehicle)
			reload_left = reload_total
			return
	else:
		mag[id] = mini(mag_size(id), get_ammo(id))
	cancel_reload()
	reloads_done += 1
	reload_finished.emit(id)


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
		mag[id] = 0
		if id != "fist":
			ammo_changed.emit(id, 0)
	cancel_reload()
	current = 0
	changed.emit(current)


func to_dict() -> Dictionary:
	return {"owned": owned.duplicate(), "ammo": ammo.duplicate(), "mag": mag.duplicate(), "current": current_id()}


func from_dict(d: Dictionary) -> void:
	## Save v2 restore; unknown / missing ids fall back to "not owned".
	var o: Dictionary = d.get("owned", {})
	var a: Dictionary = d.get("ammo", {})
	## saves from before J5 have no "mag": load full mags from the carried rounds
	var m: Dictionary = d.get("mag", {})
	cancel_reload()
	for id in SLOTS:
		owned[id] = id == "fist" or bool(o.get(id, false))
		if is_infinite(id):
			ammo[id] = INFINITE
		else:
			ammo[id] = clampi(int(a.get(id, 0)), 0, int(def(id)["max"]))
		mag[id] = clampi(int(m.get(id, mag_size(id))), 0, mini(mag_size(id), get_ammo(id))) if uses_mag(id) else 0
	var cur := SLOTS.find(String(d.get("current", "")))
	current = cur if is_usable(cur) else (1 if is_usable(1) else 0)
	changed.emit(current)

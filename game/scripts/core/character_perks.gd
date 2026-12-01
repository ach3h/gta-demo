class_name CharacterPerks
extends RefCounted
## gta6/05 P2 D7 (Q5-5): light protagonist passives, every bonus <= 10 %, no gun damage / HP.
##   Cole Ryder (jason): car damage taken -10 %, grip recovery after a handbrake slide +10 %.
##   Nina Solís (lucia / lucia_prison): run speed +8 % (96 -> 104 px/s), fist knock-down 25 % -> 35 %.
## Applied by the PlayerController (walk / run / melee) and pushed to the car it drives.

const BASE_RUN := 96.0
const BASE_KNOCKDOWN := 0.25
const PERKS := {
	"jason": {"name": "Cole Ryder", "short": "Cole", "vehicle_damage": 0.90, "drift_recovery": 1.10,
		"run_speed": BASE_RUN, "fist_knockdown": BASE_KNOCKDOWN, "badge": "res://assets/ui/badge_passive_cole.png",
		"lines": ["车损 -10%", "漂移回正 +10%"]},
	"lucia": {"name": "Nina Solís", "short": "Nina", "vehicle_damage": 1.0, "drift_recovery": 1.0,
		"run_speed": 104.0, "fist_knockdown": 0.35, "badge": "res://assets/ui/badge_passive_nina.png",
		"lines": ["奔跑 +8%", "拳头击倒 35%"]},
}
const NONE := {"name": "玩家", "short": "玩家", "vehicle_damage": 1.0, "drift_recovery": 1.0,
	"run_speed": BASE_RUN, "fist_knockdown": BASE_KNOCKDOWN, "badge": "", "lines": []}


static func key(character_id: String) -> String:
	if character_id.begins_with("lucia"):
		return "lucia"
	return character_id


static func of(character_id: String) -> Dictionary:
	return PERKS.get(key(character_id), NONE)


static func full_name(character_id: String) -> String:
	return String(of(character_id)["name"])


static func summary(character_id: String) -> String:
	## "车损 -10% · 漂移回正 +10%" (switch notification 2nd line, pause menu).
	var p := of(character_id)
	var parts: Array[String] = []
	for l: Variant in p["lines"]:
		parts.append(String(l))
	return " · ".join(parts)


static func badge(character_id: String) -> Texture2D:
	var path := String(of(character_id)["badge"])
	if path != "" and ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null

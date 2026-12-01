class_name DayNightCycle
extends Node
## gta6/05 P1 V1: game clock + global colour grading (one CanvasModulate on the world canvas).
##  * free roam: 1 game hour = 35 s -> a full day in 14 minutes (840 s), new games start 10:00.
##  * 4 moods (manifest 1.3.0 night_lighting): day 07-17 #FFFFFF, dusk 17-20 #F2B8C6,
##    night 20-05 #5A6AA8, dawn 05-07 #C8C0E0; each change is a linear blend over 1 game hour.
##  * glow_factor(): ADD neon / street lights fade in 19:00-20:00 and out 05:00-06:00;
##    headlight_factor(): car lights already come on at dusk (18:00-19:00 fade in).
##  * GameSettings.time_mode: "auto" (flows) | "day" 12:00 | "dusk" 18:30 | "night" 22:00 (frozen).
##  * mission lock: lock_for_mission("night" | "day" | "dusk") jumps to 21:00 / 11:00 / 18:30 and
##    freezes the clock while the mission runs; unlock() lets it flow again from there.
##  * "夜景特效 关": colour grading only, the night tint is lifted to #8090C0.
## The GameWorld pauses the tree in the pause menu, which freezes this node (PAUSABLE).

signal hour_changed(hour: int)

const GROUP := "day_night"
const SECONDS_PER_GAME_HOUR := 35.0
const DAY_LENGTH := SECONDS_PER_GAME_HOUR * 24.0
const START_MINUTES := 10.0 * 60.0
const C_DAY := Color8(0xff, 0xff, 0xff)
const C_DUSK := Color8(0xf2, 0xb8, 0xc6)
const C_NIGHT := Color8(0x5a, 0x6a, 0xa8)
const C_NIGHT_FX_OFF := Color8(0x80, 0x90, 0xc0)
const C_DAWN := Color8(0xc8, 0xc0, 0xe0)
## hour -> mood key frames (blend 1 game hour after each boundary)
const KEYS := [[0.0, "night"], [5.0, "night"], [6.0, "dawn"], [7.0, "dawn"], [8.0, "day"], [17.0, "day"],
	[18.0, "dusk"], [20.0, "dusk"], [21.0, "night"], [24.0, "night"]]
const MODE_MINUTES := {"day": 12.0 * 60.0, "dusk": 18.5 * 60.0, "night": 22.0 * 60.0}
const LOCK_MINUTES := {"day": 11.0 * 60.0, "dusk": 18.5 * 60.0, "night": 21.0 * 60.0}

## Game time in minutes since midnight (0 <= minutes < 1440).
var minutes: float = START_MINUTES
var mission_lock: String = ""
var modulate_node: CanvasModulate
## Extra multiplier (tests speed the clock up).
var speed: float = 1.0
var _last_hour: int = -1


func _ready() -> void:
	add_to_group(GROUP)
	if modulate_node == null:
		modulate_node = CanvasModulate.new()
		modulate_node.name = "DayNightModulate"
		get_parent().add_child.call_deferred(modulate_node)
	_apply()


static func find(tree: SceneTree) -> DayNightCycle:
	return tree.get_first_node_in_group(GROUP) as DayNightCycle if tree else null


func _physics_process(delta: float) -> void:
	if is_flowing():
		minutes = fposmod(minutes + delta * speed * 60.0 / SECONDS_PER_GAME_HOUR, 1440.0)
	elif mission_lock == "" and MODE_MINUTES.has(GameSettings.time_mode):
		minutes = float(MODE_MINUTES[GameSettings.time_mode])
	_apply()


func is_flowing() -> bool:
	return mission_lock == "" and GameSettings.time_mode == "auto"


func hour() -> float:
	return minutes / 60.0


func set_time(h: float, m: float = 0.0) -> void:
	minutes = fposmod(h * 60.0 + m, 1440.0)
	_apply()


func clock_text() -> String:
	var total := int(minutes)
	return "%02d:%02d" % [int(total / 60.0) % 24, total % 60]


func lock_for_mission(tod: String) -> bool:
	## Mission JSON `time_of_day` ("day" / "dusk" / "night"); "" / unknown = follow the clock.
	if not LOCK_MINUTES.has(tod):
		return false
	mission_lock = tod
	minutes = float(LOCK_MINUTES[tod])
	_apply()
	return true


func unlock() -> void:
	mission_lock = ""


static func mood_color(mood_id: String) -> Color:
	match mood_id:
		"dusk": return C_DUSK
		"night": return C_NIGHT
		"dawn": return C_DAWN
	return C_DAY


static func color_at(h: float, night_fx: bool = true) -> Color:
	h = fposmod(h, 24.0)
	var col := C_DAY
	for i in KEYS.size() - 1:
		var a: Array = KEYS[i]
		var b: Array = KEYS[i + 1]
		if h >= float(a[0]) and h <= float(b[0]):
			var t := (h - float(a[0])) / maxf(0.001, float(b[0]) - float(a[0]))
			col = mood_color(String(a[1])).lerp(mood_color(String(b[1])), t)
			break
	if not night_fx:
		# effects off: never darker than #8090C0 (the glow layer that would compensate is off)
		var k := clampf((col.get_luminance() - C_NIGHT.get_luminance()) / maxf(0.001, C_DAY.get_luminance() - C_NIGHT.get_luminance()), 0.0, 1.0)
		var lifted := C_NIGHT_FX_OFF.lerp(C_DAY, k)
		col = Color(maxf(col.r, lifted.r), maxf(col.g, lifted.g), maxf(col.b, lifted.b))
	return col


static func glow_at(h: float) -> float:
	## Neon / street light strength: 0 by day, 19:00-20:00 fade in, 05:00-06:00 fade out.
	h = fposmod(h, 24.0)
	if h >= 20.0 or h < 5.0:
		return 1.0
	if h >= 19.0:
		return h - 19.0
	if h < 6.0:
		return 6.0 - h
	return 0.0


static func headlights_at(h: float) -> float:
	## Car lights: on from dusk (18:00-19:00 fade in) until 06:00.
	h = fposmod(h, 24.0)
	if h >= 19.0 or h < 5.0:
		return 1.0
	if h >= 18.0:
		return h - 18.0
	if h < 6.0:
		return 6.0 - h
	return 0.0


static func mood_at(h: float) -> String:
	h = fposmod(h, 24.0)
	if h >= 7.0 and h < 17.0:
		return "day"
	if h >= 17.0 and h < 20.0:
		return "dusk"
	if h >= 5.0 and h < 7.0:
		return "dawn"
	return "night"


func mood() -> String:
	return mood_at(hour())


func current_color() -> Color:
	return color_at(hour(), GameSettings.night_fx)


func glow_factor() -> float:
	return glow_at(hour()) if GameSettings.night_fx else 0.0


func headlight_factor() -> float:
	return headlights_at(hour()) if GameSettings.night_fx else 0.0


func _apply() -> void:
	if modulate_node and is_instance_valid(modulate_node):
		modulate_node.color = current_color()
	var hr := int(hour())
	if hr != _last_hour:
		_last_hour = hr
		hour_changed.emit(hr)


func to_save() -> float:
	return minutes


func from_save(v: float) -> void:
	if v >= 0.0:
		minutes = fposmod(v, 1440.0)
	_apply()

class_name GameSettings
extends RefCounted
## Player settings + build switches (gta6/05 U1/U2/U9/W4a/W1). Stored separately from the
## progress save in user://settings.json (and mirrored into the v2 save's "settings" key).
##  * debug keys (F1-F5, R reload) only when debug_enabled(): debug build, `--debug-menu`
##    on the command line, or `?debug=1` in the Web URL. Tests force it with debug_override.
##  * perf panel: F7 / pause menu / `?perf=1` / `--perf`.
##  * touch controls: "auto" (touch screen / mobile Web) | "on" | "off".
##  * gta6/05 P1 V1/V2: time of day "auto" (14 min cycle) | "day" | "dusk" | "night" and the
##    night glow switch (off = colour grading only, night lifted to #8090C0).

const PATH := "user://settings.json"
const TOUCH_MODES: Array[String] = ["auto", "on", "off"]
const TIME_MODES: Array[String] = ["auto", "day", "dusk", "night"]
const TIME_MODE_LABELS := {"auto": "自动循环", "day": "白天", "dusk": "黄昏", "night": "夜晚"}

static var master_volume: float = 0.8
static var music_volume: float = 0.6
static var sfx_volume: float = 0.8
static var ui_volume: float = 0.7
static var muted: bool = false
static var screen_shake: bool = true
static var touch_mode: String = "auto"
static var show_perf: bool = false
static var mobile_hint_dismissed: bool = false
static var time_mode: String = "auto"
static var night_fx: bool = true
## -1 = automatic, 0 = force release behaviour, 1 = force debug keys (tests).
static var debug_override: int = -1
## -1 = automatic, 0 / 1 = force touch detection result (tests).
static var touch_detect_override: int = -1
static var persist: bool = true
static var _loaded: bool = false
static var _url_cache: String = "?"


static func to_dict() -> Dictionary:
	return {"master": master_volume, "music": music_volume, "sfx": sfx_volume, "ui": ui_volume,
		"muted": muted, "shake": screen_shake, "touch": touch_mode, "perf": show_perf,
		"mobile_hint_dismissed": mobile_hint_dismissed, "time_mode": time_mode, "night_fx": night_fx}


static func from_dict(d: Dictionary) -> void:
	master_volume = clampf(float(d.get("master", master_volume)), 0.0, 1.0)
	music_volume = clampf(float(d.get("music", music_volume)), 0.0, 1.0)
	sfx_volume = clampf(float(d.get("sfx", sfx_volume)), 0.0, 1.0)
	ui_volume = clampf(float(d.get("ui", ui_volume)), 0.0, 1.0)
	muted = bool(d.get("muted", muted))
	screen_shake = bool(d.get("shake", screen_shake))
	var t := String(d.get("touch", touch_mode))
	touch_mode = t if TOUCH_MODES.has(t) else "auto"
	show_perf = bool(d.get("perf", show_perf))
	mobile_hint_dismissed = bool(d.get("mobile_hint_dismissed", mobile_hint_dismissed))
	var tm := String(d.get("time_mode", time_mode))
	time_mode = tm if TIME_MODES.has(tm) else "auto"
	night_fx = bool(d.get("night_fx", night_fx))


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	if persist and FileAccess.file_exists(PATH):
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f:
			var d: Variant = JSON.parse_string(f.get_as_text())
			if typeof(d) == TYPE_DICTIONARY:
				from_dict(d)
	if url_has("perf=1") or OS.get_cmdline_user_args().has("--perf") or OS.get_cmdline_args().has("--perf"):
		show_perf = true


static func save() -> bool:
	if not persist:
		return false
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(to_dict(), "  "))
	return true


static func url_query() -> String:
	## Web: window.location.search ("" elsewhere), cached.
	if _url_cache == "?":
		_url_cache = ""
		if OS.has_feature("web"):
			var v: Variant = JavaScriptBridge.eval("window.location.search", true)
			_url_cache = String(v) if v != null else ""
	return _url_cache


static func url_has(token: String) -> bool:
	return url_query().contains(token)


static func debug_enabled() -> bool:
	if debug_override >= 0:
		return debug_override == 1
	if OS.get_cmdline_user_args().has("--debug-menu") or OS.get_cmdline_args().has("--debug-menu"):
		return true
	if url_has("debug=1"):
		return true
	return OS.is_debug_build()


static func is_touch_device() -> bool:
	if touch_detect_override >= 0:
		return touch_detect_override == 1
	if OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.has_feature("mobile"):
		return true
	return DisplayServer.is_touchscreen_available()


static func touch_active() -> bool:
	match touch_mode:
		"on": return true
		"off": return false
	return is_touch_device()


static func next_touch_mode() -> String:
	touch_mode = TOUCH_MODES[(TOUCH_MODES.find(touch_mode) + 1) % TOUCH_MODES.size()]
	return touch_mode


static func touch_mode_label() -> String:
	match touch_mode:
		"on": return "开"
		"off": return "关"
	return "自动"


static func next_time_mode() -> String:
	time_mode = TIME_MODES[(TIME_MODES.find(time_mode) + 1) % TIME_MODES.size()]
	return time_mode


static func time_mode_label() -> String:
	return String(TIME_MODE_LABELS.get(time_mode, "自动循环"))

class_name AudioManager
extends Node
## Audio base (gta6/05 A1-A4): Master -> Music / SFX / UI buses, a 12 voice positional pool
## (AudioStreamPlayer2D, 320 px audible range, priority stealing: player weapon > explosion >
## siren > crash > other), 4 non-positional UI / jingle voices, and three loops driven every
## frame: engine (pitch_scale 0.80 -> 1.60 by speed x car-type factor, eased 0.15 s), tyre
## squeal while drifting, police siren (nearest pursuing cruiser). Low HP heartbeat.
## Nothing plays before unlock() on the Web (first click on the title screen = browser
## user gesture); unlock() plays ui_confirm as the audible proof.
## gta6/05 P2 A6 ambience: a low city bed loop everywhere, a surf loop that fades in (<= 1 s)
## near sand / water / causeway cells, and a police radio chirp on crimes the police saw
## (throttled). Both beds are dedicated loop players, so the 12 voice pool is untouched.
## Static helpers find the node through the "audio_manager" group, so callers never need a
## reference: AudioManager.play(tree, "pistol", pos, AudioManager.PRIO_WEAPON).

const GROUP := "audio_manager"
const SFX_DIR := "res://assets/audio/sfx/"
const MAX_VOICES := 12
const MAX_DISTANCE := 320.0
const PRIO_OTHER := 1
const PRIO_CRASH := 2
const PRIO_SIREN := 3
const PRIO_EXPLOSION := 4
const PRIO_WEAPON := 5
## 16 core SFX of gta6/05 §2 Q1 (wasted + busted = #16), the A3 loops and extras.
const CORE_SFX: Array[String] = ["pistol", "smg", "shotgun", "punch", "explosion", "crash_light", "crash_heavy",
	"glass", "siren_loop", "horn", "engine_start", "pickup", "ui_confirm", "ui_cancel", "mission_passed", "wasted", "busted"]
const LOOPS: Array[String] = ["engine_loop", "drift_loop", "siren_loop", "city_loop", "waves_loop"]
const EXTRA_SFX: Array[String] = ["swing", "cash", "wanted_up", "hurt", "heartbeat", "mission_failed",
	"reload_out", "reload_in", "shell_in", "radio_chirp", "stunt"]
const CITY_GAIN := 0.22
const WAVES_GAIN := 0.5
## linear gain per second: 0 -> full surf in 0.8 s
const WAVES_FADE := 1.25
const RADIO_THROTTLE := 5.0
const UI_SOUNDS: Array[String] = ["ui_confirm", "ui_cancel", "mission_passed", "mission_failed", "wasted", "busted", "cash", "pickup", "wanted_up", "heartbeat", "hurt"]
const ENGINE_FACTOR := {"muscle": 0.90, "van": 0.85, "bus": 0.85, "compact": 1.10, "taxi": 1.0, "cruiser": 1.0}

static var unlocked: bool = not OS.has_feature("web")

var voices: Array[AudioStreamPlayer2D] = []
var ui_voices: Array[AudioStreamPlayer] = []
var engine: AudioStreamPlayer
var drift: AudioStreamPlayer
var siren: AudioStreamPlayer
var engine_pitch: float = 0.8
## Counters for tests / the perf panel.
var played: Dictionary = {}
var dropped: int = 0
var _streams: Dictionary = {}
var _prio: Dictionary = {}
var _heart_timer: float = 0.0
var city_bed: AudioStreamPlayer
var waves: AudioStreamPlayer
var waves_gain: float = 0.0
var near_shore: bool = false
var radio_played: int = 0
var _last_radio: float = -100.0
var _shore_check: float = 0.0
## Test hook: >= 0 forces near_shore.
var shore_override: int = -1


static func find(tree: SceneTree) -> AudioManager:
	return tree.get_first_node_in_group(GROUP) as AudioManager if tree else null


static func play(tree: SceneTree, sfx: String, pos: Variant = null, priority: int = PRIO_OTHER, pitch: float = 1.0) -> void:
	var am := find(tree)
	if am:
		am.play_sfx(sfx, pos, priority, pitch)


static func ui(tree: SceneTree, sfx: String = "ui_confirm") -> void:
	var am := find(tree)
	if am:
		am.play_ui(sfx)


func _ready() -> void:
	add_to_group(GROUP)
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameSettings.ensure_loaded()
	_ensure_buses()
	apply_volumes()
	for i in MAX_VOICES:
		var v := AudioStreamPlayer2D.new()
		v.name = "Voice%d" % i
		v.bus = "SFX"
		v.max_distance = MAX_DISTANCE
		v.attenuation = 1.5
		v.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(v)
		voices.append(v)
	for i in 4:
		var u := AudioStreamPlayer.new()
		u.name = "UI%d" % i
		u.bus = "UI"
		u.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(u)
		ui_voices.append(u)
	engine = _loop_player("Engine", "engine_loop")
	drift = _loop_player("Drift", "drift_loop")
	siren = _loop_player("Siren", "siren_loop")
	city_bed = _loop_player("CityBed", "city_loop")
	waves = _loop_player("Waves", "waves_loop")


func _loop_player(n: String, sfx: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = n
	p.bus = "SFX"
	p.stream = get_stream(sfx, true)
	p.volume_db = -80.0
	p.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(p)
	return p


static func _ensure_buses() -> void:
	for b in ["Music", "SFX", "UI"]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, b)
			AudioServer.set_bus_send(idx, "Master")


static func apply_volumes() -> void:
	_ensure_buses()
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(GameSettings.master_volume, 0.0001)))
	AudioServer.set_bus_mute(0, GameSettings.muted or GameSettings.master_volume <= 0.001)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(maxf(GameSettings.music_volume, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), linear_to_db(maxf(GameSettings.sfx_volume, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("UI"), linear_to_db(maxf(GameSettings.ui_volume, 0.0001)))


func unlock() -> void:
	## First user gesture (title screen click / key): Web AudioContext may now start.
	if unlocked:
		return
	unlocked = true
	play_ui("ui_confirm")


func get_stream(sfx: String, loop: bool = false) -> AudioStream:
	if _streams.has(sfx):
		return _streams[sfx]
	var path := SFX_DIR + sfx + ".wav"
	var s: AudioStream = load(path) if ResourceLoader.exists(path) else null
	if s is AudioStreamWAV and (loop or LOOPS.has(sfx)):
		var w := (s as AudioStreamWAV).duplicate() as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.get_length() * w.mix_rate)
		s = w
	_streams[sfx] = s
	return s


func has_all_sounds() -> bool:
	for s in CORE_SFX + LOOPS + EXTRA_SFX:
		if get_stream(s) == null:
			return false
	return true


func active_voices() -> int:
	var n := 0
	for v in voices:
		if v.playing:
			n += 1
	for u in ui_voices:
		if u.playing:
			n += 1
	return n


static func radio(tree: SceneTree) -> bool:
	var am := find(tree)
	return am.radio_chirp() if am else false


func radio_chirp() -> bool:
	## A6: police radio "reporting the position" after a witnessed crime (once per 5 s).
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_radio < RADIO_THROTTLE:
		return false
	_last_radio = now
	radio_played += 1
	return play_ui("radio_chirp")


func _shore_near(at: Vector2) -> bool:
	if shore_override >= 0:
		return shore_override == 1
	var city := CityMap.find(get_tree())
	if city == null:
		return false
	for k in 9:
		var p := at + (Vector2.ZERO if k == 8 else Vector2.from_angle(TAU * k / 8.0) * 56.0)
		var cell := city.get_cell_at(p)
		if cell == CityMap.Cell.WATER or cell == CityMap.Cell.SAND or cell == CityMap.Cell.CAUSEWAY or cell == CityMap.Cell.BOARDWALK:
			return true
	return false


func _tick_ambience(delta: float, live: bool, at: Vector2) -> void:
	if live:
		if not city_bed.playing:
			city_bed.play()
		city_bed.volume_db = linear_to_db(CITY_GAIN)
		_shore_check -= delta
		if _shore_check <= 0.0:
			_shore_check = 0.15
			near_shore = _shore_near(at)
	elif city_bed.playing:
		city_bed.stop()
	var target := WAVES_GAIN if live and near_shore else 0.0
	waves_gain = move_toward(waves_gain, target, WAVES_FADE * WAVES_GAIN * delta)
	if waves_gain > 0.001:
		waves.volume_db = linear_to_db(waves_gain)
		if not waves.playing:
			waves.play()
	elif waves.playing:
		waves.stop()


func _count(sfx: String) -> void:
	played[sfx] = int(played.get(sfx, 0)) + 1


func play_sfx(sfx: String, pos: Variant = null, priority: int = PRIO_OTHER, pitch: float = 1.0) -> bool:
	if not unlocked:
		return false
	var stream := get_stream(sfx)
	if stream == null:
		return false
	if pos == null:
		return play_ui(sfx)
	var at := Vector2(pos)
	var listener := _listener_pos()
	if listener.distance_to(at) > MAX_DISTANCE:
		dropped += 1
		return false
	var voice: AudioStreamPlayer2D = null
	for v in voices:
		if not v.playing:
			voice = v
			break
	if voice == null:
		# steal the lowest priority, farthest voice (never a higher priority one)
		var worst_score := INF
		for v in voices:
			var p := int(_prio.get(v, PRIO_OTHER))
			if p > priority:
				continue
			var score := float(p) * 1000.0 - v.global_position.distance_to(listener)
			if score < worst_score:
				worst_score = score
				voice = v
	if voice == null:
		dropped += 1
		return false
	voice.stop()
	voice.stream = stream
	voice.global_position = at
	voice.pitch_scale = pitch
	_prio[voice] = priority
	voice.play()
	_count(sfx)
	return true


func play_ui(sfx: String) -> bool:
	if not unlocked:
		return false
	var stream := get_stream(sfx)
	if stream == null:
		return false
	var voice: AudioStreamPlayer = ui_voices[0]
	for u in ui_voices:
		if not u.playing:
			voice = u
			break
	voice.stream = stream
	voice.bus = "UI" if sfx.begins_with("ui_") else "SFX"
	voice.play()
	_count(sfx)
	return true


func _listener_pos() -> Vector2:
	var cam := get_viewport().get_camera_2d() if get_viewport() else null
	if cam:
		return cam.get_screen_center_position()
	var p := get_tree().get_first_node_in_group("player") as Node2D
	return p.global_position if p else Vector2.ZERO


static func engine_target_pitch(speed: float, top_speed: float, vehicle_id: String) -> float:
	var t := clampf(absf(speed) / maxf(top_speed, 1.0), 0.0, 1.0)
	return lerpf(0.80, 1.60, t) * float(ENGINE_FACTOR.get(vehicle_id, 1.0))


func _process(delta: float) -> void:
	var paused := get_tree().paused
	var p := get_tree().get_first_node_in_group("player") as PlayerController
	var v: VehicleController = p.current_vehicle if p and p.is_driving() and is_instance_valid(p.current_vehicle) else null
	var live := unlocked and not paused and p != null and p.is_inside_tree()
	# --- engine (A3)
	if live and v and not v.is_destroyed():
		var target := engine_target_pitch(v.get_speed(), v.top_speed, v.vehicle_id)
		var rate := 1.0 - exp(-delta / 0.15 * 3.0)
		engine_pitch = lerpf(engine_pitch, target, rate)
		engine.pitch_scale = clampf(engine_pitch, 0.5, 2.0)
		engine.volume_db = linear_to_db(0.35 + 0.35 * clampf(absf(v.throttle_input), 0.0, 1.0))
		if not engine.playing:
			engine.play()
	else:
		engine_pitch = 0.8
		if engine.playing:
			engine.stop()
	# --- tyre squeal while drifting
	var lat := absf(v.lateral_speed) if v and live else 0.0
	if v and live and v.drifting:
		drift.volume_db = linear_to_db(clampf(lat / 160.0, 0.05, 0.5))
		if not drift.playing:
			drift.play()
	elif drift.playing:
		drift.volume_db -= delta * 120.0
		if drift.volume_db < -40.0:
			drift.stop()
	# --- siren: nearest police car with siren on
	var best := INF
	if live:
		var focus := p.get_focus_body().global_position
		for node in get_tree().get_nodes_in_group(VehicleController.GROUP):
			var c := node as VehicleController
			if c and c.is_police and c.siren_on and not c.is_destroyed():
				best = minf(best, c.global_position.distance_to(focus))
	if best <= MAX_DISTANCE:
		siren.volume_db = linear_to_db(clampf(1.0 - best / MAX_DISTANCE, 0.05, 1.0) * 0.55)
		if not siren.playing:
			siren.play()
	elif siren.playing:
		siren.stop()
	# --- A6 ambience
	_tick_ambience(delta, live, p.get_focus_body().global_position if live else Vector2.ZERO)
	# --- heartbeat under 30 HP (J3)
	if live and p.health > 0.0 and p.health < 30.0:
		_heart_timer -= delta
		if _heart_timer <= 0.0:
			_heart_timer = 0.9
			play_ui("heartbeat")
	else:
		_heart_timer = 0.0

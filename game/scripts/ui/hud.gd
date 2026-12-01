class_name GameHUD
extends Control
## Pixel HUD in a single Control, laid out on the 480x270 canvas per docs/design/04 §6.3:
##  * top-left: HP bar (22,11) 64x6, car condition bar (22,25) (design "armor" row), key help
##  * top-right: wanted stars right-aligned at x=472, y=22, 12x12 each, blink while escaping
##  * bottom-left: radar frame (8,190) 72x72 with 64x64 Minimap at (12,194)
##  * bottom-right: speed (KM/H or MPH) + car name popup (x=472, y=226, 2 s)
##  * bottom-centre: interaction prompt "[E] 上车" / "[E] 下车"
##  * centre (240,72): notifications 1.5 s; big 24 px messages (BUSTED / WASTED)
## Font: res://fonts/ui_pixel_font.otf (Fusion Pixel 12 px subset) via the project theme.
## GTA 6 additions (gta6/04 §1.3): protagonist / partner portrait frames (8,166) / (30,166),
## armour row, 8-digit money, gang skull (x=472, y=36), mission timer (240, 24), objective
## bar + progress counter, hint line, 24x24 hold ring under the player, nav arrow + radar
## blips, briefing / story / result cards (StoryPanel) and the M10 HeistOverlay.
## Weapons: top-right box under the money (pixel icon + name + ammo / 无限 + 5 slot pips),
## Ammu-Nation menu box on the right side while the shop is open.

const C_TEXT := Color8(0xf4, 0xf4, 0xf4)
const C_SHADOW := Color8(0x0f, 0x0e, 0x17)
const C_STAR_OFF := Color8(0x2f, 0x2f, 0x45)
const HELP_LINES: Array[String] = [
	"WASD/方向键 移动·驾驶",
	"Shift 奔跑  空格 手刹",
	"E/F 上下车  C 换人  G 支线",
	"J/Ctrl 开枪  Q/H 警笛",
	"1-5/滚轮/Tab 换武器  R 换弹",
	"Esc/P 暂停  F6 收起帮助",
]
## Only in debug builds / --debug-menu / ?debug=1 (gta6/05 U3).
const HELP_DEBUG := "F1 任务  F8 重置 (调试)"
const ART_RELOAD := "res://assets/ui/icon_reload.png"
const ART_BADGE := {"jason": "res://assets/ui/badge_passive_cole.png", "lucia": "res://assets/ui/badge_passive_nina.png"}
const HELP_COLLAPSED := "F6 按键帮助"
const ART_ARROW := "res://assets/ui/objective_arrow.png"
const ART_VIGNETTE := "res://assets/ui/damage_vignette_480x270.png"
## gta6/06 rename: LIGHTS OUT (death) / CUFFED (arrest). Art v1.3 repainted banner_wasted /
## banner_busted (160x40) with the new words; shown centred at 2x (320x80). Pixel text fallback.
const ART_BANNER := {"wasted": "res://assets/ui/banner_wasted.png", "busted": "res://assets/ui/banner_busted.png"}
const PENALTY_TITLE := {"wasted": "LIGHTS OUT", "busted": "CUFFED"}
const PENALTY_SUB := {"wasted": "你倒下了", "busted": "你被铐上了"}
const PENALTY_COLOR := {"wasted": Color8(0xe0, 0x30, 0x48), "busted": Color8(0x38, 0x70, 0xe8)}
## 16 px = 1 m (gta6/05 Q6): "120m" / "1.2km"; hidden on screen below 30 m.
const PX_PER_M := 8.0
const EDGE_INSET := 12.0
const DESAT_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float amount = 0.0;
void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(mix(c, vec3(g * 1.02, g * 0.96, g * 0.98), amount), 1.0);
}
"""

@export var use_mph: bool = false
@export var font_size: int = 12
@export var title_font_size: int = 24
## Key help collapses to a one-line "F6 按键帮助" tab after help_fade_time seconds
## (F6 toggles it); it is hidden while a briefing / story / result card or the heist
## overlay is open, and collapses when a centre notice would overlap it.
@export var help_fade_time: float = 12.0
@export var help_min_alpha: float = 0.55
## null = automatic (expanded until help_fade_time), true / false = user choice (Tab).
var help_user_expanded: Variant = null
## Last drawn help rectangle (empty when hidden) - layout tests read this.
var help_rect: Rect2 = Rect2()
## Last drawn weapon box / shop menu rectangles (layout tests).
var weapon_rect: Rect2 = Rect2()
## gta6/05 P1 clock (24 h, pixel font) and P2 J5 reload bars / D5 job chip.
var clock_rect: Rect2 = Rect2()
var reload_bar_rect: Rect2 = Rect2()
var head_bar_rect: Rect2 = Rect2()
var job_rect: Rect2 = Rect2()
var job_text: String = ""
var perk_badge_id: String = ""
var _perk_badge_time: float = 0.0
var _tex_cache: Dictionary = {}
var shop_rect: Rect2 = Rect2()

var player: PlayerController
var wanted: WantedManager
var minimap: Minimap
var missions: MissionManager
var companion: PartnerAI
var story: StoryPanel
var heist: HeistOverlay
var _switch_flip: float = 0.0
var message: String = ""
var notice_text: String = ""
## Optional 2nd notice line (D7 passive summary under "切换到 …").
var notice_sub: String = ""
var car_name: String = ""
var _message_time: float = 0.0
var _notify_time: float = 0.0
var _car_name_time: float = 0.0
var _star_flash: float = 0.0
var _clock: float = 0.0
var _font: Font
## Penalty presentation state (gta6/05 Q5-3): kind "" = none.
var penalty_kind: String = ""
var penalty_fee: int = 0
var penalty_banner_rect: Rect2 = Rect2()
var fade_alpha: float = 0.0
var desat_amount: float = 0.0
var _fade_target: float = 0.0
var _fade_speed: float = 0.0
var _penalty_t: float = 0.0
## Damage feedback (gta6/05 F3): vignette alpha, direction arc (screen direction + timer).
var vignette_alpha: float = 0.0
var hit_dir: Vector2 = Vector2.ZERO
var hit_arc_time: float = 0.0
## Objective arrow (edge / on-screen marker) state for tests + screenshots.
var arrow_visible: bool = false
var arrow_on_screen: bool = false
var arrow_pos: Vector2 = Vector2.ZERO
var arrow_text: String = ""
## Mission result title + rolling reward counter.
var result_title: String = ""
var result_total: int = 0
var result_shown: float = 0.0
var _result_time: float = 0.0
var _result_success: bool = false
var _arrow_tex: Texture2D
var _banner_tex: Dictionary = {}
var _vignette: TextureRect
var _desat: ColorRect
var _overlay: Control


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_font = get_theme_default_font()
	minimap = Minimap.new()
	minimap.name = "Minimap"
	minimap.size = Vector2(64, 64)
	minimap.custom_minimum_size = minimap.size
	add_child(minimap)
	story = StoryPanel.new()
	story.name = "StoryPanel"
	add_child(story)
	_arrow_tex = load(ART_ARROW) if ResourceLoader.exists(ART_ARROW) else null
	for k: String in ART_BANNER:
		_banner_tex[k] = load(ART_BANNER[k]) if ResourceLoader.exists(ART_BANNER[k]) else null
	_vignette = TextureRect.new()
	_vignette.name = "DamageVignette"
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.texture = load(ART_VIGNETTE) if ResourceLoader.exists(ART_VIGNETTE) else null
	_vignette.modulate.a = 0.0
	add_child(_vignette)
	_desat = ColorRect.new()
	_desat.name = "Desaturate"
	_desat.set_anchors_preset(Control.PRESET_FULL_RECT)
	_desat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = DESAT_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	_desat.material = mat
	_desat.visible = false
	add_child(_desat)
	_overlay = Control.new()
	_overlay.name = "PenaltyOverlay"
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)


func setup(p: PlayerController, wm: WantedManager, city: CityMap) -> void:
	player = p
	wanted = wm
	minimap.setup(city, p)
	if wm and not wm.wanted_changed.is_connected(_on_wanted_changed):
		wm.wanted_changed.connect(_on_wanted_changed)
	if p and not p.entered_vehicle.is_connected(_on_entered_vehicle):
		p.entered_vehicle.connect(_on_entered_vehicle)
	if p and not p.damaged.is_connected(_on_player_damaged):
		p.damaged.connect(_on_player_damaged)


func setup_missions(mm: MissionManager, comp: PartnerAI) -> void:
	missions = mm
	companion = comp
	story.vars_source = mm
	minimap.missions = mm
	if player and not player.character_changed.is_connected(_on_character_changed):
		player.character_changed.connect(_on_character_changed)


func _on_character_changed(_id: String) -> void:
	_switch_flip = 0.5


func show_briefing(speaker: String, portrait: String, title: String, text: String) -> void:
	story.show_briefing(speaker, portrait, title, text)


func show_story_card(card_id: String) -> void:
	story.show_story_card(card_id)


func show_result(r: Dictionary) -> void:
	## Big "JOB DONE!" / "JOB BLOWN" title + jingle; the reward total rolls up over 1 s.
	story.show_result(r)
	_result_success = bool(r.get("success", false))
	result_title = "JOB DONE!" if _result_success else "JOB BLOWN"
	var rw: Dictionary = r.get("reward", {})
	result_total = int(rw.get("total", 0)) if _result_success else 0
	result_shown = 0.0
	_result_time = 2.5
	AudioManager.ui(get_tree(), "mission_passed" if _result_success else "mission_failed")


# ---------------------------------------------------------------- penalty presentation
func show_penalty(kind: String, fee: int) -> void:
	## Slow-mo phase: desaturate the world + LIGHTS OUT / CUFFED banner + fee line.
	penalty_kind = kind
	penalty_fee = fee
	_penalty_t = 0.0
	desat_amount = 0.0
	_desat.visible = true
	message = ""
	notice_text = ""


func fade_to_black(seconds: float) -> void:
	_fade_target = 1.0
	_fade_speed = 1.0 / maxf(seconds, 0.01)


func fade_in(seconds: float) -> void:
	## Respawned: banner + desaturation off, black fades out.
	penalty_kind = ""
	penalty_banner_rect = Rect2()
	_desat.visible = false
	desat_amount = 0.0
	fade_alpha = 1.0
	_fade_target = 0.0
	_fade_speed = 1.0 / maxf(seconds, 0.01)


func clear_penalty() -> void:
	penalty_kind = ""
	penalty_banner_rect = Rect2()
	_desat.visible = false
	desat_amount = 0.0
	fade_alpha = 0.0
	_fade_target = 0.0


func is_penalty_showing() -> bool:
	return penalty_kind != ""


static func penalty_title(kind: String) -> String:
	return String(PENALTY_TITLE.get(kind, ""))


# ---------------------------------------------------------------- damage feedback
func _on_player_damaged(amount: float, from_dir: Vector2) -> void:
	vignette_alpha = clampf(vignette_alpha + 0.5 + amount / 40.0, 0.0, 1.0)
	if from_dir != Vector2.ZERO:
		hit_dir = from_dir.normalized()
		hit_arc_time = 0.6


func low_health() -> bool:
	return player != null and player.health > 0.0 and player.health < 30.0


# ---------------------------------------------------------------- layout
func touch_layout() -> bool:
	## Touch controls own the bottom corners: radar + portraits move to the top-left under
	## the bars, key help hides, speed / car name move up above the right-hand buttons.
	return GameSettings.touch_active()


func radar_frame_rect() -> Rect2:
	var vp := get_viewport_rect().size
	if touch_layout():
		return Rect2(8, 50, 72, 72)
	return Rect2(8, vp.y - 80, 72, 72)


func portraits_origin() -> Vector2:
	## Top-left of the protagonist portrait (partner sits 22 px to the right).
	var rf := radar_frame_rect()
	if touch_layout():
		return Vector2(rf.end.x + 4, rf.position.y)
	return Vector2(8, rf.position.y - 24)


func open_heist(mm: MissionManager, towers: int) -> void:
	close_heist()
	heist = HeistOverlay.new()
	heist.name = "HeistOverlay"
	heist.manager = mm
	heist.towers = towers
	add_child(heist)
	heist.finished.connect(mm.on_heist_finished)


func close_heist() -> void:
	if heist and is_instance_valid(heist):
		heist.queue_free()
	heist = null


func heist_timeout() -> void:
	if heist and is_instance_valid(heist):
		heist.timeout()


func show_message(text: String, duration: float = 2.5) -> void:
	## Big centred title (24 px).
	message = text
	_message_time = duration


func show_perk_badge(character_id: String, duration: float = 2.4) -> void:
	perk_badge_id = CharacterPerks.key(character_id)
	_perk_badge_time = duration


func _tex(path: String) -> Texture2D:
	if not _tex_cache.has(path):
		_tex_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex_cache[path]


func clock_text() -> String:
	var dn := DayNightCycle.find(get_tree())
	return dn.clock_text() if dn else ""


func _draw_clock(vp: Vector2) -> void:
	## 24 h clock right of the radar (desktop) / under it (touch); sun / moon pip by mood.
	clock_rect = Rect2()
	var dn := DayNightCycle.find(get_tree())
	if dn == null:
		return
	var txt := dn.clock_text()
	var tw := _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var rf := radar_frame_rect()
	var origin := Vector2(rf.end.x + 4, vp.y - 16) if not touch_layout() else Vector2(rf.position.x, rf.end.y + 3)
	clock_rect = Rect2(origin, Vector2(tw + 16, 13))
	draw_rect(clock_rect, Color(GBAPalette.UI_BG, 0.6))
	var m := dn.mood()
	var pip := clock_rect.position + Vector2(6, 6.5)
	if m == "night":
		draw_circle(pip, 3.0, GBAPalette.ICE)
		draw_circle(pip + Vector2(1.5, -1.0), 2.4, GBAPalette.UI_BG)
	else:
		draw_circle(pip, 3.0, GBAPalette.YELLOW if m == "day" else (GBAPalette.ORANGE if m == "dusk" else GBAPalette.PINK_L))
	var col := C_TEXT if dn.mission_lock == "" else GBAPalette.ORANGE
	_text(clock_rect.position + Vector2(12, 10), txt, font_size, col)


func _draw_reload() -> void:
	## J5: blinking reload icon left of the weapon box, a 2 px bar under it and one over the head.
	reload_bar_rect = Rect2()
	head_bar_rect = Rect2()
	var inv := player.weapons
	if not inv.is_reloading():
		return
	var k := inv.reload_progress()
	if weapon_rect.size != Vector2.ZERO:
		reload_bar_rect = Rect2(weapon_rect.position + Vector2(0, weapon_rect.size.y + 1), Vector2(weapon_rect.size.x, 3))
		draw_rect(reload_bar_rect, Color(GBAPalette.INK, 0.8))
		draw_rect(Rect2(reload_bar_rect.position + Vector2(1, 1), Vector2((reload_bar_rect.size.x - 2) * k, 1)), GBAPalette.YELLOW)
		var icon := _tex(ART_RELOAD)
		if icon and int(_clock * 6.0) % 2 == 0:
			draw_texture(icon, weapon_rect.position + Vector2(-18, 5))
	var head := world_to_screen(player.get_focus_body().global_position) + Vector2(-9, -17)
	head_bar_rect = Rect2(head.floor(), Vector2(18, 3))
	draw_rect(head_bar_rect, Color(GBAPalette.INK, 0.85))
	draw_rect(Rect2(head_bar_rect.position + Vector2(1, 1), Vector2(16.0 * k, 1)), GBAPalette.YELLOW)


func _draw_job_chip(vp: Vector2) -> void:
	job_rect = Rect2()
	var sj := SideJobs.find(get_tree())
	job_text = sj.chip_text() if sj else ""
	if job_text == "" or is_help_hidden():
		return
	var tw := _font.get_string_size(job_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	job_rect = Rect2(vp.x - 8 - tw - 10, 92, tw + 10, 14)
	draw_rect(job_rect, Color(GBAPalette.UI_BG, 0.7))
	draw_rect(job_rect, GBAPalette.TEAL, false, 1.0)
	_text(job_rect.position + Vector2(5, 11), job_text, font_size, GBAPalette.MINT)


func notify(text: String, duration: float = 1.5, sub: String = "") -> void:
	## Small notice_text at (240, 72), optional `sub` line under it.
	notice_text = text
	notice_sub = sub
	_notify_time = duration


func _on_wanted_changed(_level: int, _previous: int) -> void:
	_star_flash = 1.5


func _on_entered_vehicle(v: VehicleController) -> void:
	car_name = v.display_name
	_car_name_time = 2.0


func get_speed_text() -> String:
	if player == null or not player.is_driving():
		return ""
	var v := player.current_vehicle
	if use_mph:
		return "%d MPH" % int(round(v.get_speed_mph()))
	return "%d KM/H" % int(round(v.get_speed_kmh()))


func is_help_expanded() -> bool:
	if help_user_expanded != null:
		return bool(help_user_expanded)
	return _clock <= help_fade_time


func toggle_help() -> void:
	help_user_expanded = not is_help_expanded()


func is_help_hidden() -> bool:
	## Cards and the heist overlay sit over the top-left area: no key help then.
	return (story != null and story.is_showing()) or (heist != null and is_instance_valid(heist))


func get_card_rect() -> Rect2:
	## Screen rect of the current StoryPanel card (empty when none).
	if story == null or not story.is_showing():
		return Rect2()
	var vp := get_viewport_rect().size
	return Rect2(floorf((vp.x - StoryPanel.W) * 0.5), 58.0, StoryPanel.W, 96.0)


func _centre_text_rect(text: String, baseline: float) -> Rect2:
	if text == "" or _font == null:
		return Rect2()
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	return Rect2(floorf(get_viewport_rect().size.x * 0.5 - w * 0.5), baseline - 12.0, w, 16.0)


func _process(delta: float) -> void:
	_clock += delta
	if Input.is_action_just_pressed("toggle_help"):
		toggle_help()
	_message_time = maxf(0.0, _message_time - delta)
	if _message_time <= 0.0:
		message = ""
	_notify_time = maxf(0.0, _notify_time - delta)
	_perk_badge_time = maxf(0.0, _perk_badge_time - delta)
	if _notify_time <= 0.0:
		notice_text = ""
		notice_sub = ""
	_car_name_time = maxf(0.0, _car_name_time - delta)
	_star_flash = maxf(0.0, _star_flash - delta)
	_switch_flip = maxf(0.0, _switch_flip - delta)
	minimap.position = radar_frame_rect().position + Vector2(4, 4)
	# the HUD Control itself may stay 0x0 under its CanvasLayer: size the full-screen layers explicitly
	var vp := get_viewport_rect().size
	for full: Control in [_vignette, _desat, _overlay]:
		full.position = -position
		full.size = vp
	# real-time UI animation (the penalty runs under time_scale 0.3)
	var rd := delta / maxf(Engine.time_scale, 0.01)
	if penalty_kind != "":
		_penalty_t += rd
		desat_amount = minf(1.0, _penalty_t / 0.6)
		(_desat.material as ShaderMaterial).set_shader_parameter("amount", desat_amount)
	if fade_alpha != _fade_target:
		fade_alpha = move_toward(fade_alpha, _fade_target, _fade_speed * rd)
	_result_time = maxf(0.0, _result_time - rd)
	if _result_time <= 0.0:
		result_title = ""
	result_shown = move_toward(result_shown, float(result_total), maxf(1.0, float(result_total)) * rd)
	vignette_alpha = maxf(0.0, vignette_alpha - rd * 1.5)
	hit_arc_time = maxf(0.0, hit_arc_time - rd)
	var floor_a := 0.0
	if low_health():
		floor_a = 0.65 + 0.2 * sin(_clock * 7.0)
	if _vignette:
		_vignette.modulate.a = maxf(vignette_alpha, floor_a)
	queue_redraw()
	_overlay.queue_redraw()


func _text(pos: Vector2, text: String, fsize: int, col: Color = C_TEXT, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1) -> void:
	draw_string(_font, pos + Vector2(1, 1), text, align, width, fsize, Color(C_SHADOW, col.a))
	draw_string(_font, pos, text, align, width, fsize, col)


func _text_right(right_x: float, baseline: float, text: String, fsize: int, col: Color = C_TEXT) -> void:
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	_text(Vector2(right_x - w, baseline), text, fsize, col)


func _text_center(cx: float, baseline: float, text: String, fsize: int, col: Color = C_TEXT) -> void:
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	_text(Vector2(floorf(cx - w * 0.5), baseline), text, fsize, col)


func _bar(pos: Vector2, ratio: float, col: Color, icon_col: Color) -> void:
	draw_rect(Rect2(pos - Vector2(14, 1), Vector2(8, 8)), icon_col)
	draw_rect(Rect2(pos - Vector2(14, 1), Vector2(8, 8)), C_SHADOW, false, 1.0)
	var r := Rect2(pos, Vector2(64, 6))
	draw_rect(r.grow(1), C_SHADOW)
	draw_rect(Rect2(r.position, Vector2(floorf(r.size.x * clampf(ratio, 0, 1)), r.size.y)), col)
	draw_rect(Rect2(r.position, Vector2(floorf(r.size.x * clampf(ratio, 0, 1)), 1)), col.lightened(0.35))


func _star(top_left: Vector2, on: bool) -> void:
	var c := top_left + Vector2(6, 6)
	var pts := PackedVector2Array()
	for i in 10:
		var rr := 6.0 if i % 2 == 0 else 2.6
		var a := -PI * 0.5 + i * PI / 5.0
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	draw_colored_polygon(pts, GBAPalette.UI_STAR if on else C_STAR_OFF)
	draw_polyline(pts + PackedVector2Array([pts[0]]), C_SHADOW, 1.0)


func world_to_screen(world: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform() * world


func _portrait(pos: Vector2, id: String, border: Color, grey: bool) -> void:
	## 20x20 frame, 16x16 thumbnail = centre 40x40 of the 48x48 portrait at 0.4x.
	draw_rect(Rect2(pos, Vector2(20, 20)), GBAPalette.INK)
	draw_rect(Rect2(pos, Vector2(20, 20)), border, false, 1.0)
	var tex := ArtLibrary.get_portrait(id)
	var inner := Rect2(pos + Vector2(2, 2), Vector2(16, 16))
	if _switch_flip > 0.0 and border == GBAPalette.STEEL_L:
		var k := absf(cos(_switch_flip / 0.5 * PI))
		inner = Rect2(inner.position + Vector2(8.0 * (1.0 - k), 0), Vector2(16.0 * k, 16))
	if tex:
		draw_texture_rect_region(tex, inner, Rect2(4, 2, 40, 40), Color(0.45, 0.45, 0.45) if grey else Color.WHITE)
	else:
		draw_rect(inner, GBAPalette.SLATE)
		_text(pos + Vector2(6, 15), id.substr(0, 1).to_upper(), font_size)


func _draw_mission_hud(vp: Vector2) -> void:
	# portraits above the radar
	var pid := player.character_id
	var po := portraits_origin()
	if pid != "player":
		_portrait(po, pid, GBAPalette.STEEL_L, false)
	if companion and is_instance_valid(companion) and companion.process_mode != Node.PROCESS_MODE_DISABLED:
		_portrait(po + Vector2(22, 0), companion.character_id, GBAPalette.STEEL, companion.is_down())
		if companion.is_down():
			_text(po + Vector2(26, -4), "%d" % int(ceilf(companion.down_timer)), font_size, GBAPalette.RED_L)
	# money (8 digits, lime) under the stars
	_text_right(vp.x - 8, 56, "$%08d" % player.money, font_size, GBAPalette.UI_MONEY)
	if missions == null:
		return
	# gang skull (x = 472, y = 36)
	var gh := missions.gang_heat()
	if gh > 0:
		var sk := Vector2(vp.x - 8 - 30, 32)
		draw_rect(Rect2(sk, Vector2(12, 9)), GBAPalette.RED_L)
		draw_rect(Rect2(sk + Vector2(3, 9), Vector2(6, 3)), GBAPalette.RED_L)
		draw_rect(Rect2(sk + Vector2(2, 3), Vector2(3, 3)), GBAPalette.INK)
		draw_rect(Rect2(sk + Vector2(7, 3), Vector2(3, 3)), GBAPalette.INK)
		_text_right(vp.x - 8, 43, "%d" % gh, font_size, GBAPalette.RED_L)
	# timer (top centre)
	if missions.timer_left >= 0.0 and missions.is_running() and heist == null:
		var t := missions.timer_left
		var col := GBAPalette.WHITE if t > 15.0 else (GBAPalette.RED_L if int(_clock * 4.0) % 2 == 0 else GBAPalette.WHITE)
		draw_rect(Rect2(vp.x * 0.5 - 24, 12, 48, 16), Color(GBAPalette.UI_BG, 0.7))
		_text_center(vp.x * 0.5, 25, "%02d:%02d" % [int(t / 60.0), int(t) % 60], font_size, col)
	# objective bar + counter
	if missions.state == MissionManager.State.ACTIVE and missions.objective_text != "":
		var txt := missions.objective_text
		var w := _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var box := Rect2(Vector2(floorf((vp.x - w) * 0.5) - 6, vp.y - 54), Vector2(w + 12, 17))
		draw_rect(box, Color(GBAPalette.UI_BG, 0.75))
		draw_rect(Rect2(box.position, Vector2(2, box.size.y)), GBAPalette.YELLOW)
		_text(Vector2(box.position.x + 6, box.position.y + 13), txt, font_size)
	if missions.hint_text != "":
		_text_center(vp.x * 0.5, 88.0, missions.hint_text, font_size, GBAPalette.ORANGE)
	# hold ring (24x24 under the player)
	if missions.hold_progress > 0.0:
		var c := world_to_screen(player.get_focus_body().global_position) + Vector2(0, 14)
		draw_arc(c, 11.0, 0.0, TAU, 24, Color(GBAPalette.INK, 0.8), 3.0)
		draw_arc(c, 11.0, -PI * 0.5, -PI * 0.5 + TAU * missions.hold_progress, 24, GBAPalette.YELLOW, 2.0)
		_text_center(c.x, c.y + 26, missions.hold_label, font_size, GBAPalette.YELLOW)
	_draw_objective_arrow(vp)


static func distance_label(px: float) -> String:
	## 16 px = 2 m: "120m" below 1 km, otherwise "1.2km".
	var m := px / PX_PER_M
	if m >= 1000.0:
		return "%.1fkm" % (m / 1000.0)
	return "%dm" % int(roundf(m))


static func edge_point(center: Vector2, target: Vector2, rect: Rect2) -> Vector2:
	## Where the ray centre -> target leaves `rect` (centre is inside the rect).
	var d := target - center
	if d.length_squared() < 0.0001:
		return center
	var t := INF
	if d.x > 0.0:
		t = minf(t, (rect.end.x - center.x) / d.x)
	elif d.x < 0.0:
		t = minf(t, (rect.position.x - center.x) / d.x)
	if d.y > 0.0:
		t = minf(t, (rect.end.y - center.y) / d.y)
	elif d.y < 0.0:
		t = minf(t, (rect.position.y - center.y) / d.y)
	return center + d * minf(t, 1.0)


func _draw_objective_arrow(vp: Vector2) -> void:
	## On screen: bobbing ▼ above the target (distance from 30 m). Off screen: the
	## objective_arrow art clamped to the screen edge (12 px inset), rotated to
	## (target - player).angle(), with the distance next to it.
	arrow_visible = false
	var target: Variant = minimap.objective_target() if minimap else null
	if target == null:
		return
	var tw := Vector2(target)
	var pw := player.get_focus_body().global_position
	var sp := world_to_screen(tw)
	var dist_px := pw.distance_to(tw)
	arrow_visible = true
	arrow_text = distance_label(dist_px)
	var inner := Rect2(Vector2(EDGE_INSET, EDGE_INSET), vp - Vector2(EDGE_INSET, EDGE_INSET) * 2.0)
	arrow_on_screen = inner.has_point(sp)
	if arrow_on_screen:
		arrow_pos = sp
		var b := floorf(sin(_clock * 6.0) * 2.0)
		var tri := PackedVector2Array([sp + Vector2(-5, -14 + b), sp + Vector2(5, -14 + b), sp + Vector2(0, -7 + b)])
		draw_colored_polygon(tri, GBAPalette.YELLOW)
		draw_polyline(tri + PackedVector2Array([tri[0]]), GBAPalette.INK, 1.0)
		if dist_px / PX_PER_M >= 30.0:
			_text_center(sp.x, sp.y - 18 + b, arrow_text, font_size, GBAPalette.YELLOW)
		else:
			arrow_text = ""
		return
	var center := world_to_screen(pw)
	var ang := (tw - pw).angle()
	var tip := edge_point(center, sp, inner)
	arrow_pos = tip
	var dir := Vector2.from_angle(ang)
	var c := tip - dir * 6.0
	if _arrow_tex:
		draw_set_transform(c.round(), ang, Vector2.ONE)
		draw_texture(_arrow_tex, -Vector2(8, 8))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		var pts := PackedVector2Array([tip, tip - dir * 10.0 + dir.orthogonal() * 5.0, tip - dir * 10.0 - dir.orthogonal() * 5.0])
		draw_colored_polygon(pts, GBAPalette.YELLOW)
	var tw_px := _font.get_string_size(arrow_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var lp := c - dir * 16.0 + Vector2(-tw_px * 0.5, 4)
	lp.x = clampf(lp.x, 2.0, vp.x - tw_px - 2.0)
	lp.y = clampf(lp.y, 12.0, vp.y - 4.0)
	_text(lp.floor(), arrow_text, font_size, GBAPalette.YELLOW)


func _draw_help(help_y: float) -> void:
	## Key help under the HP / armour / car bars (never under the centre cards).
	help_rect = Rect2()
	if is_help_hidden() or touch_layout():
		return
	var all := help_lines()
	var lines: Array[String] = all
	var full_w := 0.0
	for line in all:
		full_w = maxf(full_w, _font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	full_w += 8.0
	if is_help_expanded():
		var full := Rect2(6, help_y - 2, full_w, all.size() * 13 + 4)
		for r in [_centre_text_rect(notice_text, 72.0), _centre_text_rect(notice_sub, 85.0), _centre_text_rect(missions.hint_text if missions else "", 88.0)]:
			if r.size.x > 0.0 and full.intersects(r):
				lines = [HELP_COLLAPSED]
				break
	else:
		lines = [HELP_COLLAPSED]
	var a := 0.9 if lines.size() > 1 else help_min_alpha + 0.15
	var w := full_w if lines.size() > 1 else _font.get_string_size(HELP_COLLAPSED, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 8.0
	help_rect = Rect2(6, help_y - 2, w, lines.size() * 13 + 4)
	draw_rect(help_rect, Color(GBAPalette.UI_BG, 0.5 * a))
	for i in lines.size():
		_text(Vector2(9, help_y + 10 + i * 13), lines[i], font_size, Color(C_TEXT, a))


func help_lines() -> Array[String]:
	var out: Array[String] = HELP_LINES.duplicate()
	if GameSettings.debug_enabled():
		out.insert(out.size() - 1, HELP_DEBUG)
	return out


func get_weapon_text() -> String:
	if player == null:
		return ""
	var inv := player.weapons
	return "%s %s" % [String(inv.current_def()["name"]), inv.ammo_text()]


func _draw_weapon(vp: Vector2) -> void:
	## Top-right under the money: [icon] 名称 弹药  + slot pips (owned / selected).
	## Hidden under a centre card / the heist overlay (the card spans x 70-410).
	weapon_rect = Rect2()
	if is_help_hidden():
		return
	var inv := player.weapons
	var id := inv.current_id()
	if player.is_driving():
		var fid := player.get_fire_weapon_id()
		id = fid if fid != "" else id
	var txt := "%s %s" % [String(WeaponInventory.def(id)["name"]), inv.ammo_text(id)]
	var tw := _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var w := tw + 30.0
	weapon_rect = Rect2(vp.x - 8 - w, 61, w, 26)
	draw_rect(weapon_rect, Color(GBAPalette.UI_BG, 0.6))
	draw_rect(weapon_rect, GBAPalette.STEEL, false, 1.0)
	WeaponIcons.draw_icon(self, id, weapon_rect.position + Vector2(5, 4), GBAPalette.INK, 2.0)
	var ammo_col := GBAPalette.UI_STAR if inv.is_infinite(id) or inv.get_ammo(id) > 0 else GBAPalette.RED_L
	_text(weapon_rect.position + Vector2(24, 14), txt, font_size, ammo_col)
	for i in WeaponInventory.SLOTS.size():
		var sid: String = WeaponInventory.SLOTS[i]
		var col := C_STAR_OFF
		if bool(inv.owned.get(sid, false)):
			col = GBAPalette.STEEL_L if inv.has_ammo(sid) else GBAPalette.SLATE
		if i == inv.current:
			col = GBAPalette.YELLOW
		draw_rect(Rect2(weapon_rect.position + Vector2(24 + i * 7, 19), Vector2(5, 3)), col)


func _draw_shop(vp: Vector2) -> void:
	shop_rect = Rect2()
	var shop := player.nearby_shop
	if shop == null or not shop.menu_open or player.is_driving():
		return
	var rows: Array[String] = [AmmuNation.TITLE]
	for i in 5:
		rows.append(shop.slot_label(i, player))
	rows.append("E 离开")
	var w := 0.0
	for r in rows:
		w = maxf(w, _font.get_string_size(r, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	shop_rect = Rect2(vp.x - 8 - w - 12, 92, w + 12, rows.size() * 13 + 6)
	if touch_layout():
		shop_rect.position = Vector2(floorf((vp.x - shop_rect.size.x) * 0.5), 60)
	draw_rect(shop_rect, Color(GBAPalette.INK, 0.88))
	draw_rect(shop_rect, GBAPalette.ORANGE, false, 1.0)
	for i in rows.size():
		var col := GBAPalette.ORANGE if i == 0 else C_TEXT
		if i >= 1 and i <= 5 and player.money < shop.slot_price(i - 1, player):
			col = GBAPalette.SLATE
		_text(shop_rect.position + Vector2(6, 14 + i * 13), rows[i], font_size, col)


func _draw() -> void:
	if player == null:
		return
	var vp := get_viewport_rect().size
	# --- top-left: HP + armour + car condition + key help
	_bar(Vector2(22, 11), player.health / player.max_health, GBAPalette.UI_HP, GBAPalette.UI_HP)
	var help_y := 30.0
	var row := 25.0
	if player.armor > 0.0:
		_bar(Vector2(22, row), player.armor / player.max_armor, GBAPalette.UI_ARMOR, GBAPalette.UI_ARMOR)
		row += 14.0
		help_y += 14.0
	if player.is_driving():
		var v := player.current_vehicle
		var cond_col := GBAPalette.GREEN if v.get_health_ratio() > 0.5 else (GBAPalette.ORANGE if v.get_health_ratio() > 0.25 else GBAPalette.UI_HP)
		_bar(Vector2(22, row), v.get_health_ratio(), cond_col, GBAPalette.SILVER)
		help_y += 14.0
	_draw_help(help_y)
	# --- top-right: wanted stars (right aligned at x = vp.x - 8, top y = 22 - 6)
	var lvl := wanted.level if wanted else 0
	var max_stars := wanted.max_level if wanted else WantedManager.MAX_LEVEL
	var flash_off := _star_flash > 0.0 and int(_star_flash * 8.0) % 2 == 0
	var escaping := wanted != null and wanted.is_evading() and int(_clock * 4.0) % 2 == 0
	for i in max_stars:
		var on := i < lvl and not flash_off and not (escaping and i == lvl - 1)
		_star(Vector2(vp.x - 8 - (max_stars - i) * 14 + 2, 16), on)
	# --- bottom-left: radar frame around the minimap
	var rf := radar_frame_rect()
	draw_rect(rf, C_SHADOW)
	draw_rect(rf.grow(-1), GBAPalette.STEEL, false, 1.0)
	draw_rect(rf.grow(-2), GBAPalette.SLATE, false, 1.0)
	# --- bottom-right: speed + car name popup
	var speed := get_speed_text()
	var sy := vp.y - (94.0 if touch_layout() else 10.0)
	if speed != "":
		_text_right(vp.x - 8, sy, speed, font_size, GBAPalette.UI_STAR)
		var v2 := player.current_vehicle
		var extra := ""
		if v2.drifting:
			extra = "DRIFT!"
		if v2.is_police:
			extra = ("警笛 开" if v2.siren_on else "警笛 关") + ("  " + extra if extra != "" else "")
		if extra != "":
			_text_right(vp.x - 8, sy - 14, extra, font_size, GBAPalette.ORANGE)
	if _car_name_time > 0.0:
		_text_right(vp.x - 8, sy - 22, car_name, font_size)
	# --- bottom-centre prompt
	if player.prompt != "":
		var w := _font.get_string_size(player.prompt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var box := Rect2(Vector2(floorf((vp.x - w) * 0.5) - 6, vp.y - 34), Vector2(w + 12, 17))
		draw_rect(box, Color(GBAPalette.UI_BG, 0.8))
		draw_rect(box, C_TEXT, false, 1.0)
		_text(Vector2(box.position.x + 6, box.position.y + 13), player.prompt, font_size)
	_draw_mission_hud(vp)
	_draw_weapon(vp)
	_draw_reload()
	_draw_clock(vp)
	_draw_job_chip(vp)
	_draw_shop(vp)
	# --- notifications / titles
	if notice_text != "":
		_text_center(vp.x * 0.5, 72.0, notice_text, font_size, GBAPalette.UI_STAR)
		if notice_sub != "":
			_text_center(vp.x * 0.5, 85.0, notice_sub, font_size, GBAPalette.MINT)
		if _perk_badge_time > 0.0 and ART_BADGE.has(perk_badge_id):
			var badge := _tex(String(ART_BADGE[perk_badge_id]))
			var nw := _font.get_string_size(notice_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			if badge:
				draw_texture(badge, Vector2(floorf(vp.x * 0.5 - nw * 0.5) - 19, 60))
	if message != "":
		_text_center(vp.x * 0.5, vp.y * 0.42, message, title_font_size, GBAPalette.SIREN_RED)
	if result_title != "" and penalty_kind == "":
		var rc := UIStyle.NEON_PINK if _result_success else GBAPalette.SIREN_RED
		_text_center(vp.x * 0.5, 50.0, result_title, title_font_size, rc)
		if _result_success and result_total > 0:
			_text_center(vp.x * 0.5, 172.0, "+$%d" % int(result_shown), font_size, GBAPalette.UI_MONEY)
	_draw_damage_arc(vp)


func _draw_damage_arc(_vp: Vector2) -> void:
	## Red arc around the player pointing at the attacker (0.6 s).
	if hit_arc_time <= 0.0 or hit_dir == Vector2.ZERO:
		return
	var c := world_to_screen(player.get_focus_body().global_position)
	var a := hit_dir.angle()
	var alpha := clampf(hit_arc_time / 0.6, 0.0, 1.0)
	draw_arc(c, 22.0, a - 0.5, a + 0.5, 10, Color(GBAPalette.SIREN_RED, 0.9 * alpha), 3.0)
	draw_arc(c, 26.0, a - 0.3, a + 0.3, 8, Color(GBAPalette.SIREN_RED, 0.5 * alpha), 2.0)


func _draw_overlay() -> void:
	## Drawn on the top child: penalty banner + fee, then the black fade over everything.
	var vp := get_viewport_rect().size
	penalty_banner_rect = Rect2()
	if penalty_kind != "":
		var col: Color = PENALTY_COLOR.get(penalty_kind, GBAPalette.SIREN_RED)
		var r := Rect2(floorf(vp.x * 0.5 - 160), floorf(vp.y * 0.5 - 52), 320, 80)
		penalty_banner_rect = r
		var a := minf(1.0, _penalty_t / 0.25)
		var bt: Texture2D = _banner_tex.get(penalty_kind)
		if bt:
			_overlay.draw_texture_rect(bt, r, false, Color(1, 1, 1, a))
		else:
			_draw_text_banner(r, col, a, vp)
		var sub := String(PENALTY_SUB.get(penalty_kind, ""))
		var sw := _font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var spos := Vector2(floorf(vp.x * 0.5 - sw * 0.5), r.end.y + 14)
		_overlay.draw_string(_font, spos + Vector2(1, 1), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(GBAPalette.INK, a))
		_overlay.draw_string(_font, spos, sub, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(GBAPalette.WHITE, a))
		var fee_t := ("医疗费 -$%d" if penalty_kind == "wasted" else "保释金 -$%d · 武器没收") % penalty_fee
		var fw := _font.get_string_size(fee_t, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var fp := Vector2(floorf(vp.x * 0.5 - fw * 0.5), r.end.y + 28)
		_overlay.draw_string(_font, fp + Vector2(1, 1), fee_t, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(GBAPalette.INK, a))
		_overlay.draw_string(_font, fp, fee_t, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(GBAPalette.UI_MONEY, a))
	if fade_alpha > 0.0:
		_overlay.draw_rect(Rect2(Vector2.ZERO, vp), Color(0, 0, 0, fade_alpha))


func _draw_text_banner(r: Rect2, col: Color, a: float, vp: Vector2) -> void:
	_overlay.draw_rect(r, Color(GBAPalette.INK, 0.82 * a))
	_overlay.draw_rect(Rect2(r.position, Vector2(r.size.x, 4)), Color(col, a))
	_overlay.draw_rect(Rect2(r.position + Vector2(0, r.size.y - 4), Vector2(r.size.x, 4)), Color(col, a))
	_overlay.draw_rect(r, Color(GBAPalette.WHITE, 0.6 * a), false, 1.0)
	var t := penalty_title(penalty_kind)
	var tsz := 48
	var w := _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tsz).x
	var tp := Vector2(floorf(vp.x * 0.5 - w * 0.5), r.position.y + 50)
	_overlay.draw_string(_font, tp + Vector2(2, 2), t, HORIZONTAL_ALIGNMENT_LEFT, -1, tsz, Color(GBAPalette.INK, a))
	_overlay.draw_string(_font, tp, t, HORIZONTAL_ALIGNMENT_LEFT, -1, tsz, Color(col.lightened(0.15), a))

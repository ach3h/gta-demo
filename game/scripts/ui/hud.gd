class_name GameHUD
extends Control
## Pixel HUD in a single Control, laid out on the 480x270 canvas per docs/design/04 §6.3:
##  * top-left: HP bar (22,11) 64x6, car condition bar (22,25) (design "armor" row), key help
##  * top-right: wanted stars right-aligned at x=472, y=22, 12x12 each, blink while escaping
##  * bottom-left: radar frame (8,190) 72x72 with 64x64 Minimap at (12,194)
##  * bottom-right: speed (KM/H or MPH) + car name popup (x=472, y=226, 2 s)
##  * bottom-centre: interaction prompt "[E] 上车" / "[E] 下车"
##  * centre (240,72): notifications 1.5 s; big 24 px messages (BUSTED / WASTED)
## Font: res://fonts/gta_ui_font.otf (Fusion Pixel 12 px subset) via the project theme.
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
	"空格 手刹  E/F 上下车",
	"J/Ctrl 开枪  C 换人",
	"Q/H 警笛  R 重置  F1 任务",
	"1-5/滚轮/Tab 切换武器",
	"F6 收起帮助",
]
const HELP_COLLAPSED := "F6 按键帮助"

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
var car_name: String = ""
var _message_time: float = 0.0
var _notify_time: float = 0.0
var _car_name_time: float = 0.0
var _star_flash: float = 0.0
var _clock: float = 0.0
var _font: Font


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


func setup(p: PlayerController, wm: WantedManager, city: CityMap) -> void:
	player = p
	wanted = wm
	minimap.setup(city, p)
	if wm and not wm.wanted_changed.is_connected(_on_wanted_changed):
		wm.wanted_changed.connect(_on_wanted_changed)
	if p and not p.entered_vehicle.is_connected(_on_entered_vehicle):
		p.entered_vehicle.connect(_on_entered_vehicle)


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
	story.show_result(r)
	if bool(r.get("success", false)):
		show_message("任务完成", 2.0)
	else:
		show_message("任务失败", 2.0)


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


func notify(text: String, duration: float = 1.5) -> void:
	## Small notice_text at (240, 72).
	notice_text = text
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
	if _notify_time <= 0.0:
		notice_text = ""
	_car_name_time = maxf(0.0, _car_name_time - delta)
	_star_flash = maxf(0.0, _star_flash - delta)
	_switch_flip = maxf(0.0, _switch_flip - delta)
	var vp := get_viewport_rect().size
	minimap.position = Vector2(12, vp.y - 76)
	queue_redraw()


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
	if pid != "player":
		_portrait(Vector2(8, vp.y - 104), pid, GBAPalette.STEEL_L, false)
	if companion and is_instance_valid(companion) and companion.process_mode != Node.PROCESS_MODE_DISABLED:
		_portrait(Vector2(30, vp.y - 104), companion.character_id, GBAPalette.STEEL, companion.is_down())
		if companion.is_down():
			_text(Vector2(34, vp.y - 108), "%d" % int(ceilf(companion.down_timer)), font_size, GBAPalette.RED_L)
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
	# nav arrow: points at the objective when it is off screen
	if missions.nav_target != null and missions.state == MissionManager.State.ACTIVE:
		var sp := world_to_screen(Vector2(missions.nav_target))
		var inside := Rect2(Vector2(16, 16), vp - Vector2(32, 32)).has_point(sp)
		if inside:
			var b := floorf(sin(_clock * 6.0) * 2.0)
			var tri := PackedVector2Array([sp + Vector2(-5, -14 + b), sp + Vector2(5, -14 + b), sp + Vector2(0, -7 + b)])
			draw_colored_polygon(tri, GBAPalette.YELLOW)
			draw_polyline(tri + PackedVector2Array([tri[0]]), GBAPalette.INK, 1.0)
		else:
			var center := vp * 0.5
			var dir := (sp - center).normalized()
			var tip := center + dir * 64.0
			var pts := PackedVector2Array([tip, tip - dir * 10.0 + dir.orthogonal() * 5.0, tip - dir * 10.0 - dir.orthogonal() * 5.0])
			draw_colored_polygon(pts, GBAPalette.YELLOW)
			draw_polyline(pts + PackedVector2Array([pts[0]]), GBAPalette.INK, 1.0)


func _draw_help(help_y: float) -> void:
	## Key help under the HP / armour / car bars (never under the centre cards).
	help_rect = Rect2()
	if is_help_hidden():
		return
	var lines: Array[String] = HELP_LINES
	var full_w := 0.0
	for line in HELP_LINES:
		full_w = maxf(full_w, _font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	full_w += 8.0
	if is_help_expanded():
		var full := Rect2(6, help_y - 2, full_w, HELP_LINES.size() * 13 + 4)
		for r in [_centre_text_rect(notice_text, 72.0), _centre_text_rect(missions.hint_text if missions else "", 88.0)]:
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
	var rf := Rect2(8, vp.y - 80, 72, 72)
	draw_rect(rf, C_SHADOW)
	draw_rect(rf.grow(-1), GBAPalette.STEEL, false, 1.0)
	draw_rect(rf.grow(-2), GBAPalette.SLATE, false, 1.0)
	# --- bottom-right: speed + car name popup
	var speed := get_speed_text()
	if speed != "":
		_text_right(vp.x - 8, vp.y - 10, speed, font_size, GBAPalette.UI_STAR)
		var v2 := player.current_vehicle
		var extra := ""
		if v2.drifting:
			extra = "DRIFT!"
		if v2.is_police:
			extra = ("警笛 开" if v2.siren_on else "警笛 关") + ("  " + extra if extra != "" else "")
		if extra != "":
			_text_right(vp.x - 8, vp.y - 24, extra, font_size, GBAPalette.ORANGE)
	if _car_name_time > 0.0:
		_text_right(vp.x - 8, vp.y - 44 + 12, car_name, font_size)
	# --- bottom-centre prompt
	if player.prompt != "":
		var w := _font.get_string_size(player.prompt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var box := Rect2(Vector2(floorf((vp.x - w) * 0.5) - 6, vp.y - 34), Vector2(w + 12, 17))
		draw_rect(box, Color(GBAPalette.UI_BG, 0.8))
		draw_rect(box, C_TEXT, false, 1.0)
		_text(Vector2(box.position.x + 6, box.position.y + 13), player.prompt, font_size)
	_draw_mission_hud(vp)
	_draw_weapon(vp)
	_draw_shop(vp)
	# --- notifications / titles
	if notice_text != "":
		_text_center(vp.x * 0.5, 72.0, notice_text, font_size, GBAPalette.UI_STAR)
	if message != "":
		_text_center(vp.x * 0.5, vp.y * 0.42, message, title_font_size, GBAPalette.SIREN_RED)

class_name StoryPanel
extends Control
## Centre cards drawn above the HUD (gta6/02 §4 portraits, gta6/03 §10.4 story cards):
##   * briefing card: 48x48 portrait + speaker + mission title + text (4 s or E / Enter)
##   * story card: title + 3-5 lines (data/story_cards.json), 6 s or E / Enter
##   * result card: "任务完成" + reward breakdown / "任务失败" + reason + "Enter 重试"
## Cards queue; the result card replaces whatever is showing.

const STORY_PATH := "res://data/story_cards.json"
const W := 340.0

const NO_LINE_START := "，。！？：；、）】」』”’…·,.!?:;)"

var queue: Array[Dictionary] = []
var _drawn: bool = false
var current: Dictionary = {}
var time_left: float = 0.0
var cards: Dictionary = {}
var vars_source: MissionManager
var _font: Font


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_font = get_theme_default_font()
	var text := FileAccess.get_file_as_string(STORY_PATH)
	var d: Variant = JSON.parse_string(text) if text != "" else null
	if typeof(d) == TYPE_DICTIONARY:
		cards = d


func is_showing() -> bool:
	return not current.is_empty()


func show_briefing(speaker: String, portrait: String, title: String, text: String) -> void:
	_push({"kind": "briefing", "speaker": speaker, "portrait": portrait, "title": title, "lines": _wrap(text), "time": 4.0})


func show_story_card(card_id: String) -> void:
	var c: Dictionary = cards.get(card_id, {"title": card_id, "lines": []})
	var lines: Array[String] = []
	var towers := str(int(vars_source.vars.get_var("heist_towers", 0))) if vars_source else "0"
	for l: Variant in c.get("lines", []):
		lines.append(String(l).replace("{towers}", towers))
	_push({"kind": "story", "id": card_id, "title": String(c.get("title", card_id)), "portrait": String(c.get("portrait", "")), "speaker": "", "lines": lines, "time": 6.0})


func show_result(r: Dictionary) -> void:
	var lines: Array[String] = []
	var title := "任务完成" if bool(r.get("success", false)) else "任务失败"
	if bool(r.get("success", false)):
		var rw: Dictionary = r.get("reward", {})
		if String(r.get("text", "")) != "":
			lines.append(String(r["text"]))
		lines.append("基础  $%d" % int(rw.get("base", 0)))
		if int(rw.get("cash", 0)) > 0:
			lines.append("现金袋  $%d" % int(rw["cash"]))
		if int(rw.get("time", 0)) > 0:
			lines.append("剩余时间  $%d" % int(rw["time"]))
		if int(rw.get("hp", 0)) > 0:
			lines.append("车况  $%d" % int(rw["hp"]))
		if int(rw.get("bonus", 0)) > 0:
			lines.append("奖励  $%d" % int(rw["bonus"]))
		lines.append("合计  $%d" % int(rw.get("total", 0)))
	else:
		lines.append(String(r.get("reason", "")))
		lines.append("Enter 重试")
	current = {}
	queue.clear()
	_push({"kind": "result", "success": bool(r.get("success", false)), "title": "%s · %s" % [title, String(r.get("title", ""))], "lines": lines, "time": 4.0, "speaker": "", "portrait": ""})


func _push(card: Dictionary) -> void:
	queue.append(card)
	if current.is_empty():
		_next()


func _next() -> void:
	current = queue.pop_front() if not queue.is_empty() else {}
	time_left = float(current.get("time", 0.0))


func _wrap(text: String, per_line: int = 21) -> Array[String]:
	var out: Array[String] = []
	for para in text.split("\n"):
		var s := para
		while s.length() > per_line:
			# kinsoku: closing punctuation never starts a line (pulled up onto this one)
			var cut := per_line
			while cut < s.length() and NO_LINE_START.contains(s[cut]):
				cut += 1
			out.append(s.substr(0, cut))
			s = s.substr(cut)
		if s != "":
			out.append(s)
	return out


func dismiss() -> void:
	## Drop the current card and the queue (debug / tests / previews).
	current = {}
	queue.clear()
	queue_redraw()


func _process(delta: float) -> void:
	if current.is_empty():
		if _drawn:
			_drawn = false
			queue_redraw()
		return
	_drawn = true
	time_left -= delta
	var skip := Input.is_action_just_pressed("confirm") and String(current.get("kind", "")) != "result"
	if time_left <= 0.0 or skip:
		_next()
	queue_redraw()


func _draw() -> void:
	if current.is_empty():
		return
	var vp := get_viewport_rect().size
	var lines: Array = current.get("lines", [])
	var has_portrait := String(current.get("portrait", "")) != ""
	var h := 34.0 + lines.size() * 14.0
	if has_portrait:
		h = maxf(h, 68.0)
	var box := Rect2(floorf((vp.x - W) * 0.5), 58.0, W, h)
	draw_rect(box, Color(GBAPalette.INK, 0.88))
	var edge := GBAPalette.MAGENTA if String(current.get("kind", "")) == "story" else GBAPalette.STEEL_L
	if String(current.get("kind", "")) == "result":
		edge = GBAPalette.LIME if bool(current.get("success", false)) else GBAPalette.RED_L
	draw_rect(box, edge, false, 1.0)
	var x := box.position.x + 8.0
	if has_portrait:
		var tex := ArtLibrary.get_portrait(String(current["portrait"]))
		var pr := Rect2(box.position + Vector2(8, 10), Vector2(48, 48))
		draw_rect(pr.grow(1), GBAPalette.STEEL_L)
		if tex:
			draw_texture_rect(tex, pr, false)
		else:
			draw_rect(pr, GBAPalette.SLATE)
		x += 56.0
	var title := String(current.get("title", ""))
	draw_string(_font, Vector2(x, box.position.y + 18), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, GBAPalette.YELLOW)
	var sp := String(current.get("speaker", ""))
	if sp != "":
		draw_string(_font, Vector2(box.end.x - 8 - _font.get_string_size(sp, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x, box.position.y + 18), sp, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, GBAPalette.TEAL)
	for i in lines.size():
		draw_string(_font, Vector2(x, box.position.y + 34 + i * 14), String(lines[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, GBAPalette.WHITE)

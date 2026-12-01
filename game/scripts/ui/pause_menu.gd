class_name PauseMenu
extends Control
## Pause menu (gta6/05 U2 + U9): Esc / P / touch pause button, or automatic when the window /
## browser tab loses focus. get_tree().paused freezes mission timers, wanted decay, AI and
## audio voices. Pages: main (继续 / 重开任务 / 放弃任务 / 卡住脱困 / 设置 / 按键说明 /
## 重新载入 / 保存并返回标题), settings, controls, reload confirm.
## "重新载入" is disabled with stars or during a mission (GameWorld.can_reload).

signal closed

var game: GameWorld
var page: String = "main"
var from_focus_loss: bool = false
var _panel: PanelContainer
var _box: VBoxContainer
var _buttons: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(GBAPalette.INK, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_panel = UIStyle.panel()
	center.add_child(_panel)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 2)
	_panel.add_child(_box)


func _fit() -> void:
	## Full-screen rect under the CanvasLayer (anchors alone leave a 0x0 Control there).
	position = Vector2.ZERO
	size = get_viewport_rect().size


func _process(_delta: float) -> void:
	if visible:
		_fit()


func is_open() -> bool:
	return visible


func open(focus_loss: bool = false) -> void:
	from_focus_loss = focus_loss
	_fit()
	visible = true
	get_tree().paused = true
	show_page("main")


func close() -> void:
	if not visible:
		return
	visible = false
	get_tree().paused = false
	AudioManager.ui(get_tree(), "ui_confirm")
	closed.emit()


func _input(event: InputEvent) -> void:
	## _input (not _unhandled_input): a focused menu Button must not swallow Esc / P.
	if not visible:
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		if page == "main":
			close()
		else:
			show_page("main")
		get_viewport().set_input_as_handled()


func button_ids() -> Array:
	return _buttons.keys()


func get_button(id: String) -> Button:
	return _buttons.get(id) as Button


func press(id: String) -> bool:
	## Activate a menu entry by id (buttons + tests). Returns false when missing / disabled.
	var b := get_button(id)
	if b == null or b.disabled:
		return false
	_on_pressed(id)
	return true


func show_page(p: String) -> void:
	page = p
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	_buttons.clear()
	match p:
		"main":
			_box.add_child(UIStyle.label("暂停", UIStyle.NEON_PINK))
			if from_focus_loss:
				_box.add_child(UIStyle.label("窗口失焦，已自动暂停", GBAPalette.SKY))
			_add("resume", "继续游戏")
			if game and game.missions.is_running():
				_add("retry", "重开任务")
				_add("abandon", "放弃任务")
			_add("unstuck", "卡住脱困")
			_add("settings", "设置")
			_add("controls", "按键说明")
			_add("passives", "主角被动")
			var rb := _add("reload", "重新载入")
			if game and not game.can_reload():
				rb.disabled = true
				rb.tooltip_text = game.reload_block_reason()
			if game and game.get_parent() and game.get_parent().has_method("return_to_title"):
				_add("title", "保存并返回标题")
		"settings":
			_box.add_child(UIStyle.label("设置", UIStyle.NEON_PINK))
			for row in UIStyle.settings_rows():
				_add(String(row["id"]), String(row["text"]))
			_add("back", "返回")
		"controls":
			_box.add_child(UIStyle.label("按键说明", UIStyle.NEON_PINK))
			for line in UIStyle.CONTROL_LINES:
				var l := UIStyle.label(line)
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
				_box.add_child(l)
			_add("back", "返回")
		"passives":
			_box.add_child(UIStyle.label("主角被动", UIStyle.NEON_PINK))
			for cid in ["jason", "lucia"]:
				_box.add_child(passive_row(cid))
			if game:
				for line in progress_lines():
					var pl := UIStyle.label(line, GBAPalette.SKY)
					pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
					_box.add_child(pl)
			_add("back", "返回")
		"reload":
			_box.add_child(UIStyle.label("重新载入当前进度？", UIStyle.NEON_PINK))
			_box.add_child(UIStyle.label("金钱、武器与任务进度已保存", GBAPalette.SKY))
			_add("reload_yes", "确定")
			_add("back", "取消")
	_focus_first.call_deferred()


func passive_row(cid: String) -> HBoxContainer:
	## D7: [badge] Cole Ryder  车损 -10% · 漂移回正 +10%   (current character highlighted)
	var row := HBoxContainer.new()
	row.name = "Passive_" + cid
	row.add_theme_constant_override("separation", 6)
	var tex := CharacterPerks.badge(cid)
	if tex:
		var badge := TextureRect.new()
		badge.texture = tex
		badge.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		badge.custom_minimum_size = Vector2(16, 16)
		row.add_child(badge)
	var current := game != null and CharacterPerks.key(game.player.character_id) == cid
	var l := UIStyle.label("%s%s  %s" % [CharacterPerks.full_name(cid), " (当前)" if current else "", CharacterPerks.summary(cid)],
		GBAPalette.YELLOW if current else GBAPalette.WHITE)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.add_child(l)
	return row


func progress_lines() -> Array[String]:
	var out: Array[String] = []
	var c := game.collectibles
	if c:
		out.append("霓虹徽章 %d/%d   特技飞跃 %d/%d   火力狂欢 %d/%d" % [c.count("badges"), Collectibles.PACKAGES,
			c.count("jumps"), Collectibles.JUMPS, c.count("rampages"), Collectibles.RAMPAGES])
	var v := game.missions.vars
	out.append("支线最高  出租 %d  急救 %d  治安 %d  (各 %d 关)" % [int(v.get_var("job_taxi_best", 0)),
		int(v.get_var("job_ambulance_best", 0)), int(v.get_var("job_vigilante_best", 0)), SideJobs.MAX_LEVEL])
	return out


func _focus_first() -> void:
	if not visible or not is_inside_tree():
		return
	for c in _box.get_children():
		if c is Button and not (c as Button).disabled:
			(c as Button).grab_focus()
			return


func _add(id: String, text: String) -> Button:
	var b := UIStyle.button(text)
	b.pressed.connect(_on_pressed.bind(id))
	_box.add_child(b)
	_buttons[id] = b
	return b


func _on_pressed(id: String) -> void:
	AudioManager.ui(get_tree(), "ui_confirm")
	match id:
		"resume":
			close()
		"retry":
			close()
			game.retry_mission()
		"abandon":
			close()
			game.abandon_mission()
		"unstuck":
			close()
			game.unstuck()
		"settings":
			show_page("settings")
		"controls":
			show_page("controls")
		"passives":
			show_page("passives")
		"reload":
			show_page("reload")
		"reload_yes":
			close()
			game.request_reload()
		"title":
			visible = false
			game.save_now()
			game.get_parent().call("return_to_title")
		"back":
			show_page("main")
		"volume", "mute", "shake", "touch", "perf", "time_mode", "night_fx":
			UIStyle.apply_setting(id)
			show_page("settings")
			_focus_id.call_deferred(id)


func _focus_id(id: String) -> void:
	var b := get_button(id)
	if b and b.is_inside_tree() and b.is_visible_in_tree():
		b.grab_focus()

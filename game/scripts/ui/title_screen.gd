class_name TitleScreen
extends Node
## Main scene (gta6/05 U1 + A4 + W1a): builds the GameWorld behind a paused title screen.
##  * first screen "点击 / 按任意键开始" = the browser's first user gesture -> AudioManager.unlock()
##    (plays the UI confirm sound as audible proof).
##  * menu: 继续游戏 (only with a save) / 新游戏 (confirms before overwriting) / 按键说明 / 设置.
##  * touch devices get a dismissable hint bar (remembered in settings).
##  * restart_world() rebuilds the world from the save (pause menu "重新载入"),
##    return_to_title() comes back here from the pause menu.
## Logo: art v1.3 ui/title_logo_pink_siren_anim.png (2 x 256x84 frames, siren blink), then the
## static ui/title_logo_pink_siren.png, otherwise pixel text.

const WORLD_SCENE := "res://scenes/main.tscn"
const LOGO_ANIM := "res://assets/ui/title_logo_pink_siren_anim.png"
const LOGO := "res://assets/ui/title_logo_pink_siren.png"
const LOGO_SIZE := Vector2(256, 84)
const TITLE_EN := "PINK SIREN"
const TITLE_ZH := "《粉红警笛》"
const SUBTITLE := "米拉索湾之夜 · Mirasol Bay Nights"
const SLOGAN := "引擎盖上是霓虹，后视镜里是警笛。"
const HINT_TEXT := "已开启触屏操作 · 建议横屏，键盘手感更完整"

## Tests / previews switch these off (no user:// save, no focus pause).
var world_persist: bool = true
var world_focus_pause: bool = true
var world: GameWorld
var audio: AudioManager
var layer: CanvasLayer
var root_ui: Control
var page: String = "press"
var _box: VBoxContainer
var _buttons: Dictionary = {}
var _hint_bar: Control
var _logo_sprite: Sprite2D
var _blink: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameSettings.ensure_loaded()
	audio = AudioManager.new()
	audio.name = "Audio"
	add_child(audio)
	_spawn_world()
	_build_ui()
	show_title()


func _spawn_world() -> void:
	world = (load(WORLD_SCENE) as PackedScene).instantiate() as GameWorld
	world.name = "World"
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	world.persist_progress = world_persist
	world.auto_pause_on_focus_loss = world_focus_pause
	if not world_persist:
		world.penalty_slowmo_time = 0.05
		world.penalty_black_time = 0.02
	add_child(world)


func has_save() -> bool:
	return world != null and world.missions != null and world.missions.vars.has_save()


func _set_hud_visible(on: bool) -> void:
	if world == null:
		return
	for n: String in ["HUDLayer"]:
		var l := world.get_node_or_null(n) as CanvasLayer
		if l:
			l.visible = on


func show_title() -> void:
	get_tree().paused = true
	_set_hud_visible(false)
	layer.visible = true
	show_page("press" if not AudioManager.unlocked or page == "press" else "menu")


func start_game() -> void:
	layer.visible = false
	_set_hud_visible(true)
	get_tree().paused = false


func restart_world() -> void:
	## Rebuild the GameWorld (state comes from the save) and keep playing.
	get_tree().paused = false
	if world:
		remove_child(world)
		world.queue_free()
	Engine.time_scale = 1.0
	_spawn_world()
	start_game()


func return_to_title() -> void:
	if world:
		world.save_now()
	page = "menu"
	show_title()


func new_game() -> void:
	if world and world.missions:
		world.missions.vars.delete_saves()
	restart_world()


# ---------------------------------------------------------------- UI
func _build_ui() -> void:
	layer = CanvasLayer.new()
	layer.name = "TitleLayer"
	layer.layer = 30
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	root_ui = Control.new()
	root_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ui.mouse_filter = Control.MOUSE_FILTER_STOP
	root_ui.gui_input.connect(_on_root_input)
	layer.add_child(root_ui)
	var dim := ColorRect.new()
	dim.color = Color(GBAPalette.INK, 0.5)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ui.add_child(dim)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 2)
	root_ui.add_child(col)
	var logo_holder := Control.new()
	logo_holder.custom_minimum_size = LOGO_SIZE
	logo_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo_holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(logo_holder)
	var logo_path := LOGO_ANIM if ResourceLoader.exists(LOGO_ANIM) else (LOGO if ResourceLoader.exists(LOGO) else "")
	if logo_path != "":
		var t := load(logo_path) as Texture2D
		_logo_sprite = Sprite2D.new()
		_logo_sprite.texture = t
		_logo_sprite.centered = false
		_logo_sprite.hframes = maxi(1, int(t.get_width() / LOGO_SIZE.x))
		logo_holder.add_child(_logo_sprite)
	else:
		var en := UIStyle.label(TITLE_EN, UIStyle.NEON_PINK, 24)
		en.add_theme_constant_override("outline_size", 2)
		en.add_theme_color_override("font_outline_color", UIStyle.MIAMI_CYAN)
		en.set_anchors_preset(Control.PRESET_FULL_RECT)
		en.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		logo_holder.add_child(en)
	if _logo_sprite == null:
		col.add_child(UIStyle.label(TITLE_ZH, GBAPalette.WHITE))
	col.add_child(UIStyle.label(SUBTITLE, Color8(0x7f, 0xe0, 0xd8)))
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 6)
	col.add_child(spacer)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_box.add_theme_constant_override("separation", 2)
	col.add_child(_box)
	var slogan := UIStyle.label(SLOGAN, GBAPalette.UI_STAR)
	slogan.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	slogan.offset_top = -18
	slogan.offset_bottom = -4
	slogan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ui.add_child(slogan)
	_build_hint_bar()


func _build_hint_bar() -> void:
	_hint_bar = HBoxContainer.new()
	_hint_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_hint_bar.offset_bottom = 18
	var bg := UIStyle.panel()
	bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	bg.add_child(row)
	var l := UIStyle.label(HINT_TEXT, GBAPalette.SKY)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var x := UIStyle.button("X", 20)
	x.pressed.connect(dismiss_hint)
	row.add_child(x)
	_hint_bar.add_child(bg)
	root_ui.add_child(_hint_bar)
	_hint_bar.visible = GameSettings.is_touch_device() and not GameSettings.mobile_hint_dismissed


func dismiss_hint() -> void:
	GameSettings.mobile_hint_dismissed = true
	GameSettings.save()
	_hint_bar.visible = false


func is_hint_visible() -> bool:
	return _hint_bar != null and _hint_bar.visible


func get_button(id: String) -> Button:
	return _buttons.get(id) as Button


func press(id: String) -> bool:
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
		"press":
			_box.add_child(UIStyle.label("点击屏幕 / 按任意键开始", GBAPalette.WHITE))
		"menu":
			if has_save():
				_add("continue", "继续游戏")
			_add("new", "新游戏")
			_add("controls", "按键说明")
			_add("settings", "设置")
		"confirm_new":
			_box.add_child(UIStyle.label("覆盖现有存档，从头开始？", UIStyle.NEON_PINK))
			_add("new_yes", "确定，开始新游戏")
			_add("back", "取消")
		"controls":
			for line in UIStyle.CONTROL_LINES:
				var l := UIStyle.label(line)
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
				_box.add_child(l)
			_box.add_child(UIStyle.label("手机：左下摇杆移动/驾驶，右下按键开火·上下车·手刹·切枪·换人", GBAPalette.SKY))
			_add("back", "返回")
		"settings":
			for row in UIStyle.settings_rows():
				_add(String(row["id"]), String(row["text"]))
			_add("back", "返回")
	_focus_first.call_deferred()


func _focus_first() -> void:
	if not layer.visible or not is_inside_tree():
		return
	for c in _box.get_children():
		if c is Button:
			(c as Button).grab_focus()
			return


func _add(id: String, text: String) -> Button:
	var b := UIStyle.button(text, 160)
	b.pressed.connect(_on_pressed.bind(id))
	_box.add_child(b)
	_buttons[id] = b
	return b


func unlock_and_open_menu() -> void:
	## First click / key: Web audio unlock (audible UI confirm) and the real menu.
	if audio:
		audio.unlock()
	show_page("menu")


func _on_root_input(event: InputEvent) -> void:
	if page == "press" and ((event is InputEventMouseButton and (event as InputEventMouseButton).pressed) or (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed)):
		unlock_and_open_menu()
		root_ui.accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if not layer.visible:
		return
	if page == "press" and event is InputEventKey and (event as InputEventKey).pressed:
		unlock_and_open_menu()
		get_viewport().set_input_as_handled()
	elif page != "press" and page != "menu" and event.is_action_pressed("ui_cancel"):
		show_page("menu")
		get_viewport().set_input_as_handled()


func _on_pressed(id: String) -> void:
	AudioManager.ui(get_tree(), "ui_confirm")
	match id:
		"continue":
			start_game()
		"new":
			if has_save():
				show_page("confirm_new")
			else:
				new_game()
		"new_yes":
			new_game()
		"controls", "settings":
			show_page(id)
		"back":
			show_page("menu")
		"volume", "mute", "shake", "touch", "perf", "time_mode", "night_fx":
			UIStyle.apply_setting(id)
			show_page("settings")
			_focus_id.call_deferred(id)


func _process(delta: float) -> void:
	_blink += delta
	if root_ui and root_ui.size != root_ui.get_viewport_rect().size:
		root_ui.position = Vector2.ZERO
		root_ui.size = root_ui.get_viewport_rect().size
	if _logo_sprite and _logo_sprite.hframes > 1:
		_logo_sprite.frame = int(_blink * 2.5) % _logo_sprite.hframes


func _focus_id(id: String) -> void:
	var b := get_button(id)
	if b and b.is_inside_tree() and b.is_visible_in_tree():
		b.grab_focus()

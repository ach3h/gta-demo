class_name DebugMenu
extends Control
## F1 mission menu (gta6/03 §0.1 "调试菜单可跳过前置"): lists every mission of the
## current map with its state; number keys 1-9 start that mission (prerequisites
## skipped, player warped to the trigger). Other debug keys (handled by GameWorld):
## F2 finish objective, F3 warp to objective, F4 Lucia prison outfit, F5 reset progress.

var manager: MissionManager
var _font: Font


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = get_theme_default_font()
	visible = false


func toggle() -> void:
	visible = not visible
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or manager == null:
		return
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	var idx := -1
	if k.physical_keycode >= KEY_1 and k.physical_keycode <= KEY_9:
		idx = int(k.physical_keycode - KEY_1)
	if idx >= 0 and idx < manager.order.size():
		debug_start(manager.order[idx])
		visible = false
		get_viewport().set_input_as_handled()


func debug_start(id: String) -> bool:
	## Warp to the trigger and start (skipping prerequisites / cooldowns).
	var m := manager.get_mission(id)
	var pos: Variant = manager.resolve_pos(m.get("trigger", {}))
	var p := manager.player()
	if p.is_driving():
		p.force_exit()
	if pos != null:
		manager.game.call("place_player_safely", Vector2(pos))
	manager.wanted().clear()
	manager.cooldowns[id] = 0.0
	var ok := manager.start_mission(id, true)
	var cam := manager.game.get("camera") as GTACamera
	if cam:
		cam.set_target(p, true)
	return ok


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	if manager == null:
		return
	var rows := manager.order.size() + 3
	var box := Rect2(96, 30, 288, 18 + rows * 14)
	draw_rect(box, Color(GBAPalette.INK, 0.92))
	draw_rect(box, GBAPalette.YELLOW, false, 1.0)
	draw_string(_font, box.position + Vector2(8, 15), "调试 · 任务菜单（数字键开始）", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, GBAPalette.YELLOW)
	for i in manager.order.size():
		var id := manager.order[i]
		var m := manager.get_mission(id)
		var mark := "完" if manager.vars.is_done(id) else ("·" if manager.is_unlocked(id) else "锁")
		var col := GBAPalette.LIME if manager.vars.is_done(id) else (GBAPalette.WHITE if manager.is_unlocked(id) else GBAPalette.CONCRETE)
		draw_string(_font, box.position + Vector2(8, 31 + i * 14), "%d %s %s" % [i + 1, mark, String(m.get("title", id))], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, col)
	var y := box.position.y + 31 + manager.order.size() * 14
	draw_string(_font, Vector2(box.position.x + 8, y), "基站 %d · 结局 %s · 状态 %s" % [int(manager.vars.get_var("heist_towers", 0)), str(manager.vars.get_var("heist_outcome", "-")), manager.get_state_name()], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, GBAPalette.TEAL)
	draw_string(_font, Vector2(box.position.x + 8, y + 14), "F2 完成目标 F3 传送 F4 囚服 F5 重置进度", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, GBAPalette.SILVER)

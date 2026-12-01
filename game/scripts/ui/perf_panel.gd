class_name PerfPanel
extends Control
## W4a performance panel (F7 / pause menu / `?perf=1`): FPS, frame time, draw calls,
## live particles (drift smoke + shells + burning cars), traffic, pedestrians, AI cars and
## active audio voices. Refreshes 4x per second (cheap enough for the Web build).

var game: GameWorld
var lines: Array[String] = ["", ""]
var stats: Dictionary = {}
var _t: float = 0.0
var _font: Font


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = get_theme_default_font()


func refresh() -> void:
	var tree := get_tree()
	var fps := Engine.get_frames_per_second()
	var ms := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var dc := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var particles := tree.get_nodes_in_group(Juice.SMOKE_GROUP).size() + tree.get_nodes_in_group(Juice.SHELL_GROUP).size()
	var cars := 0
	for node in tree.get_nodes_in_group(VehicleController.GROUP):
		var v := node as VehicleController
		cars += 1
		if v.smoke and v.smoke.emitting:
			particles += v.smoke.amount
	var traffic := 0
	var traffic_max := 0
	if game and game.population and game.population.traffic:
		traffic = game.population.traffic.get_active_count()
		traffic_max = game.population.traffic.max_active
	var peds := tree.get_nodes_in_group(PedestrianAI.GROUP).size()
	var am := AudioManager.find(tree)
	var voices := am.active_voices() if am else 0
	stats = {"fps": fps, "ms": ms, "draw_calls": dc, "particles": particles, "cars": cars,
		"traffic": traffic, "peds": peds, "voices": voices}
	lines = ["FPS %d  %.1fms  DC %d" % [fps, ms, dc],
		"粒子 %d 车 %d 流 %d/%d 人 %d 声 %d" % [particles, cars, traffic, traffic_max, peds, voices]]


func _process(delta: float) -> void:
	visible = GameSettings.show_perf
	if not visible:
		return
	_t -= delta
	if _t <= 0.0:
		_t = 0.25
		refresh()
	queue_redraw()


func panel_rect() -> Rect2:
	var vp := get_viewport_rect().size
	var w := 0.0
	for l in lines:
		w = maxf(w, _font.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x)
	w += 8.0
	return Rect2(floorf(vp.x * 0.5 - w * 0.5), 30, w, 28)


func _draw() -> void:
	var r := panel_rect()
	draw_rect(r, Color(GBAPalette.INK, 0.72))
	draw_rect(r, UIStyle.MIAMI_CYAN, false, 1.0)
	for i in lines.size():
		var col := GBAPalette.GREEN if i == 0 and int(stats.get("fps", 60)) >= 55 else GBAPalette.WHITE
		if i == 0 and int(stats.get("fps", 60)) < 30:
			col = GBAPalette.RED_L
		draw_string(_font, r.position + Vector2(5, 12 + i * 13), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, col)

class_name Minimap
extends Control
## Radar (docs/design/04 §6.3-6.4): 64x64 px, north-up, centred on the player,
## 1 radar px = 8 world px (= 2x2 px per 16 px tile), IntGrid colours as base map,
## building outlines, player arrow, white dots for cars, red/blue blinking police dots
## (chasing police clamp to the radar edge).

## World px per radar px.
@export var world_per_px: float = 8.0
@export var background: Color = GBAPalette.INK

var city: CityMap
var player: PlayerController
var missions: MissionManager
var map_texture: Texture2D
var _blink: float = 0.0


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func setup(map: CityMap, p: PlayerController) -> void:
	city = map
	player = p
	map_texture = ImageTexture.create_from_image(map.build_minimap_image())


func _process(delta: float) -> void:
	_blink += delta
	queue_redraw()


func world_to_minimap(world: Vector2, focus: Vector2) -> Vector2:
	return (size * 0.5 + (world - focus) / world_per_px).floor()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), background)
	if city == null or player == null or map_texture == null:
		return
	var focus := player.get_focus_body().global_position
	var tile_px := float(city.grid_size) / world_per_px
	var origin := world_to_minimap(Vector2.ZERO, focus)
	draw_texture_rect(map_texture, Rect2(origin, map_texture.get_size() * tile_px), false)
	for node in get_tree().get_nodes_in_group(VehicleController.GROUP):
		var v := node as VehicleController
		if v == player.current_vehicle or v.is_destroyed():
			continue
		var p := world_to_minimap(v.global_position, focus)
		if v.is_police and v.siren_on:
			p = p.clamp(Vector2(2, 2), size - Vector2(3, 3))
			var col := GBAPalette.SIREN_RED if int(_blink * 8.0) % 2 == 0 else GBAPalette.SIREN_BLUE
			draw_rect(Rect2(p - Vector2(1, 1), Vector2(3, 3)), col)
		elif Rect2(Vector2.ZERO, size).has_point(p):
			draw_rect(Rect2(p, Vector2(2, 2)), GBAPalette.SIREN_BLUE if v.is_police else GBAPalette.WHITE)
	_draw_blips(focus)
	var heading := player.get_focus_body().global_rotation
	var pts := PackedVector2Array([Vector2(4, 0), Vector2(-3, -3), Vector2(-1, 0), Vector2(-3, 3)])
	var xf := Transform2D(heading, size * 0.5)
	draw_colored_polygon(xf * pts, GBAPalette.UI_STAR)
	draw_polyline(xf * PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), GBAPalette.INK, 1.0)


func _blip(world: Vector2, focus: Vector2, col: Color, clamp_edge: bool, sz: int = 3) -> void:
	var p := world_to_minimap(world, focus)
	if clamp_edge:
		p = p.clamp(Vector2(2, 2), size - Vector2(3, 3))
	elif not Rect2(Vector2.ZERO, size).has_point(p):
		return
	draw_rect(Rect2(p - Vector2(1, 1), Vector2(sz, sz)), GBAPalette.INK)
	draw_rect(Rect2(p - Vector2(1, 1) + Vector2(0.5, 0.5), Vector2(sz - 1, sz - 1)), col)


func _draw_blips(focus: Vector2) -> void:
	## Spray shops (magenta), Ammu-Nation (orange), mission givers (yellow squares), active objective (blinking
	## yellow, clamped to the edge), hostile gang units (red).
	for node in get_tree().get_nodes_in_group(SprayShop.GROUP):
		var sh := node as SprayShop
		_blip(sh.global_position, focus, GBAPalette.MAGENTA if sh.refuse_text == "" else GBAPalette.SLATE, false, 4)
	for node in get_tree().get_nodes_in_group(AmmuNation.GROUP):
		_blip((node as Node2D).global_position, focus, GBAPalette.ORANGE, false, 4)
	if missions == null:
		return
	if missions.state == MissionManager.State.IDLE:
		for g in missions.givers:
			if missions.giver_mission(g) != "":
				_blip(g["position"], focus, GBAPalette.YELLOW, true, 4)
	else:
		for n in missions.gang_nodes:
			if is_instance_valid(n) and not (n is HostileNPC and (n as HostileNPC).is_down()):
				_blip((n as Node2D).global_position, focus, GBAPalette.RED_L, false)
		var on := int(_blink * 4.0) % 2 == 0
		for t in missions.nav_targets:
			_blip(t, focus, GBAPalette.YELLOW if on else GBAPalette.ORANGE, true, 4)
		if missions.nav_target != null and missions.nav_targets.is_empty():
			_blip(Vector2(missions.nav_target), focus, GBAPalette.YELLOW if on else GBAPalette.ORANGE, true, 4)

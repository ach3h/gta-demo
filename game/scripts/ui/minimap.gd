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
## Flash Coat spray-shop radar icon (art v1.3 rebrand, 8x8), procedural blip when missing.
const SPRAY_ICON := "res://assets/props/signs/sign_flash_coat_radar.png"
var _spray_icon: Texture2D
var _blink: float = 0.0
## GPS route (gta6/05 Q7): CityMap.find_road_path (A* over the road graph) from the player to
## the objective, recomputed every gps_interval s or immediately when the player strays more
## than gps_deviation px (2 tiles) from it; drawn as a 1 px yellow line.
@export var gps_interval: float = 0.5
@export var gps_deviation: float = 32.0
var gps_path: PackedVector2Array = PackedVector2Array()
var gps_target: Variant = null
var gps_recomputes: int = 0
var _gps_t: float = 0.0


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_spray_icon = load(SPRAY_ICON) if ResourceLoader.exists(SPRAY_ICON) else null


func setup(map: CityMap, p: PlayerController) -> void:
	city = map
	player = p
	map_texture = ImageTexture.create_from_image(map.build_minimap_image())


func _process(delta: float) -> void:
	_blink += delta
	_update_gps(delta)
	queue_redraw()


func objective_target() -> Variant:
	if missions == null or missions.state != MissionManager.State.ACTIVE:
		return null
	if not missions.nav_targets.is_empty():
		var best := missions.nav_targets[0]
		if player:
			var pp := player.get_focus_body().global_position
			for t in missions.nav_targets:
				if t.distance_squared_to(pp) < best.distance_squared_to(pp):
					best = t
		return best
	if missions.nav_target != null:
		return Vector2(missions.nav_target)
	return null


static func distance_to_path(p: Vector2, path: PackedVector2Array) -> float:
	if path.is_empty():
		return INF
	if path.size() == 1:
		return p.distance_to(path[0])
	var best := INF
	for i in path.size() - 1:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, path[i], path[i + 1])))
	return best


func _update_gps(delta: float) -> void:
	var target: Variant = objective_target()
	if target == null or city == null or player == null:
		gps_path = PackedVector2Array()
		gps_target = null
		return
	_gps_t -= delta
	var pp := player.get_focus_body().global_position
	var changed: bool = gps_target == null or Vector2(gps_target).distance_to(Vector2(target)) > 8.0
	if changed or _gps_t <= 0.0 or distance_to_path(pp, gps_path) > gps_deviation:
		recompute_gps(Vector2(target))


func recompute_gps(target: Vector2) -> void:
	_gps_t = gps_interval
	gps_target = target
	gps_recomputes += 1
	var pp := player.get_focus_body().global_position
	var route := city.find_road_path(pp, target)
	var out := PackedVector2Array([pp])
	out.append_array(route)
	out.append(target)
	gps_path = out


func _draw_gps(focus: Vector2) -> void:
	if gps_path.size() < 2:
		return
	var pts := PackedVector2Array()
	for w in gps_path:
		pts.append(world_to_minimap(w, focus) + Vector2(0.5, 0.5))
	draw_polyline(pts, GBAPalette.YELLOW, 1.0)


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
	_draw_gps(focus)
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
		var sp := world_to_minimap(sh.global_position, focus)
		if _spray_icon and Rect2(Vector2.ZERO, size).has_point(sp):
			draw_texture(_spray_icon, sp - Vector2(4, 4), Color.WHITE if sh.refuse_text == "" else Color(0.5, 0.5, 0.5))
		else:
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

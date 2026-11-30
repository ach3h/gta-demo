class_name CityMap
extends Node2D
## City district: ground TileMapLayer + IntGrid collision + sprite-stacked buildings/props.
##
## Built from a *map data dictionary* — the contract shared with LDtkLoader:
## {
##   "grid_size": int,                 # px per cell (16)
##   "width": int, "height": int,      # in cells
##   "cells": PackedInt32Array,        # width*height `Collision` IntGrid values (CityMap.Cell)
##   "entities": [ { "type": String, "position": Vector2 (centre, px), "size": Vector2 (px),
##                   "fields": Dictionary, "iid": String } ],
##   "source": String
## }
## Cell values and entity/field names follow docs/design/01 §3.4-3.5 (Collision IntGrid,
## PlayerSpawn, CarSpawn, Building, Prop, PoliceSpawn, RoadWaypoint ...) plus the GTA 6
## Vice City additions (docs/design/gta6/01 §6.2-6.3: SAND / BOARDWALK / CAUSEWAY, Point,
## Zone, MissionGiver, RobberyTarget, CellTower, RoadblockPoint, Pickup). Legacy names
## (PlayerStart, Vehicle.kind, Prop.kind, angle) are normalised by normalize_entity().
## Vehicles / the player are spawned by GameWorld, not by CityMap.

## `Collision` IntGrid values (docs/design/01 §3.4 + gta6/01 §6.2: 9 SAND, 10 BOARDWALK, 11 CAUSEWAY).
enum Cell { EMPTY = 0, SOLID = 1, WATER = 2, BARRIER_LOW = 3, ROAD = 4, SIDEWALK = 5, ALLEY = 6, LOT = 7, GRASS = 8, SAND = 9, BOARDWALK = 10, CAUSEWAY = 11 }

const GROUP := "city_map"
const T := ProceduralSlices.Tile
const DIRS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
## Roads wider than this (cells) are treated as junction areas.
const ROAD_MAX_WIDTH := 12
## Surface modifiers for vehicles (design 02: GRASS grip x0.7 top x0.8; gta6/01 §6.2: SAND grip x0.6 top x0.7).
const SURFACE_GRASS := {"grip": 0.7, "top": 0.8, "dust": false}
const SURFACE_SAND := {"grip": 0.6, "top": 0.7, "dust": true}
const SURFACE_DEFAULT := {"grip": 1.0, "top": 1.0, "dust": false}
## Radar / LDtk editor colours = palette v1.1 colours (gta6/04 §1.2: ROAD asphalt, SIDEWALK
## concrete, SOLID ink, WATER blue, BARRIER_LOW tan, LOT silver, GRASS green, ALLEY asphalt_l,
## SAND sand, BOARDWALK brown, CAUSEWAY asphalt_l).
const RADAR_COLORS := {
	Cell.EMPTY: GBAPalette.INK, Cell.SOLID: GBAPalette.INK, Cell.WATER: GBAPalette.BLUE,
	Cell.BARRIER_LOW: GBAPalette.TAN, Cell.ROAD: GBAPalette.ASPHALT, Cell.SIDEWALK: GBAPalette.CONCRETE,
	Cell.ALLEY: GBAPalette.ASPHALT_L, Cell.LOT: GBAPalette.SILVER, Cell.GRASS: GBAPalette.GREEN,
	Cell.SAND: GBAPalette.SAND, Cell.BOARDWALK: GBAPalette.BROWN, Cell.CAUSEWAY: GBAPalette.ASPHALT_L,
}
## Vice beach tileset atlas coords (assets/tiles/vice_beach_tileset_index.md, 8x3).
const VICE := {
	"sand_dry": Vector2i(0, 0), "sand_shells": Vector2i(1, 0), "sand_footprints": Vector2i(2, 0), "sand_towel": Vector2i(3, 0),
	"sand_wet": Vector2i(4, 0), "sand_dry_wet_e": Vector2i(5, 0), "foam_e": Vector2i(6, 0), "foam_w": Vector2i(7, 0),
	"foam_n": Vector2i(0, 1), "foam_s": Vector2i(1, 1), "shallow": Vector2i(2, 1), "shallow_ripple": Vector2i(3, 1),
	"shallow_deep_e": Vector2i(4, 1), "deep": Vector2i(5, 1), "deep_wave": Vector2i(6, 1), "promenade": Vector2i(7, 1),
	"boardwalk_h": Vector2i(0, 2), "boardwalk_v": Vector2i(1, 2), "boardwalk_cross": Vector2i(2, 2), "promenade_palm": Vector2i(7, 2),
}
## Art road tileset atlas coords (assets/tiles/road_tileset_index.md).
const ART := {
	"asphalt": Vector2i(0, 0), "asphalt_oil": Vector2i(1, 0), "manhole": Vector2i(2, 0),
	"zebra_h": Vector2i(1, 1), "zebra_v": Vector2i(2, 1), "sidewalk": Vector2i(5, 1),
	"curb_n": Vector2i(0, 2), "curb_s": Vector2i(1, 2), "curb_w": Vector2i(2, 2), "curb_e": Vector2i(3, 2),
	"corner_ne": Vector2i(4, 2), "corner_nw": Vector2i(5, 2), "corner_se": Vector2i(0, 3), "corner_sw": Vector2i(1, 3),
	"grass": Vector2i(2, 3), "grass_flowers": Vector2i(3, 3),
}
const SRC_PROC := 0
const SRC_ART := 1
const SRC_VICE := 2

var grid_size: int = 16
var width: int = 0
var height: int = 0
var cells: PackedInt32Array = PackedInt32Array()
var entities: Array = []
var map_data: Dictionary = {}
var use_art_tiles: bool = false
## True when the map has beach cells (SAND / BOARDWALK) and the vice tileset is available.
var use_vice_tiles: bool = false
var level_identifier: String = ""
## RoadGraph (RoadWaypoint entities): iid -> {"position", "next": [iid], "fields"}.
var road_graph: Dictionary = {}

var ground: TileMapLayer
var decals: Node2D
var statics: Node2D
var skid_marks: SkidMarks

var _cells_by_value: Dictionary = {}
var _h_len: PackedInt32Array
var _h_idx: PackedInt32Array
var _v_len: PackedInt32Array
var _v_idx: PackedInt32Array
var _building_rects: Array[Rect2] = []


func _ready() -> void:
	add_to_group(GROUP)


static func find(tree: SceneTree) -> CityMap:
	if tree == null:
		return null
	return tree.get_first_node_in_group(GROUP) as CityMap


# =============================================================== building
func build(data: Dictionary) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	map_data = data
	grid_size = int(data.get("grid_size", 16))
	width = int(data.get("width", 0))
	height = int(data.get("height", 0))
	cells = data.get("cells", PackedInt32Array())
	level_identifier = String(data.get("level", ""))
	road_graph = data.get("road_graph", {})
	entities = []
	for e: Dictionary in data.get("entities", []):
		entities.append(normalize_entity(e))
	if cells.size() != width * height:
		push_error("CityMap: cells size %d != %dx%d" % [cells.size(), width, height])
		cells.resize(width * height)
	_index_cells()
	_compute_runs()
	_building_rects = get_building_rects()
	ground = TileMapLayer.new()
	ground.name = "Ground"
	ground.z_index = -20
	ground.tile_set = _make_tileset()
	add_child(ground)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for y in height:
		for x in width:
			var t := get_tile_for(Vector2i(x, y), rng)
			ground.set_cell(Vector2i(x, y), t[0], t[1])
	decals = Node2D.new()
	decals.name = "Decals"
	add_child(decals)
	skid_marks = SkidMarks.new()
	skid_marks.name = "SkidMarks"
	decals.add_child(skid_marks)
	statics = Node2D.new()
	statics.name = "Statics"
	add_child(statics)
	_build_cell_collision(Cell.SOLID, PhysicsLayers.WORLD, "SolidCollision")
	_build_cell_collision(Cell.WATER, PhysicsLayers.LOW_OBSTACLE, "WaterCollision")
	_build_cell_collision(Cell.BARRIER_LOW, PhysicsLayers.LOW_OBSTACLE, "BarrierCollision")
	_build_cell_collision(Cell.BOARDWALK, PhysicsLayers.VEHICLE_BLOCK, "BoardwalkVehicleBlock")
	_build_border()
	for e: Dictionary in entities:
		match String(e["type"]):
			"Building": _spawn_building(e)
			"Prop": _spawn_prop(e)


func _index_cells() -> void:
	_cells_by_value.clear()
	for i in cells.size():
		if not _cells_by_value.has(cells[i]):
			var list: Array[Vector2i] = []
			_cells_by_value[cells[i]] = list
		(_cells_by_value[cells[i]] as Array[Vector2i]).append(Vector2i(i % width, int(float(i) / float(width))))


func _make_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(grid_size, grid_size)
	var art := ArtLibrary.get_road_tileset()
	use_art_tiles = art != null and grid_size == 16
	var asphalt: Image = null
	if use_art_tiles:
		var art_img := art.get_image()
		if art_img.is_compressed():
			art_img.decompress()
		asphalt = art_img.get_region(Rect2i(0, 0, 16, 16))
		asphalt.convert(Image.FORMAT_RGBA8)
	var src := TileSetAtlasSource.new()
	src.texture = ProceduralSlices.tile_atlas(grid_size, asphalt)
	src.texture_region_size = Vector2i(grid_size, grid_size)
	for i in ProceduralSlices.TILE_COUNT:
		src.create_tile(Vector2i(i, 0))
	ts.add_source(src, SRC_PROC)
	if use_art_tiles:
		var art_src := TileSetAtlasSource.new()
		art_src.texture = art
		art_src.texture_region_size = Vector2i(16, 16)
		for y in int(art.get_height() / 16.0):
			for x in int(art.get_width() / 16.0):
				art_src.create_tile(Vector2i(x, y))
		ts.add_source(art_src, SRC_ART)
	var vice := ArtLibrary.get_vice_tileset()
	use_vice_tiles = vice != null and grid_size == 16 and (get_cells_of(Cell.SAND).size() + get_cells_of(Cell.BOARDWALK).size()) > 0
	if use_vice_tiles:
		var vice_src := TileSetAtlasSource.new()
		vice_src.texture = vice
		vice_src.texture_region_size = Vector2i(16, 16)
		for y in int(vice.get_height() / 16.0):
			for x in int(vice.get_width() / 16.0):
				vice_src.create_tile(Vector2i(x, y))
		ts.add_source(vice_src, SRC_VICE)
	return ts


func _spawn_building(e: Dictionary) -> void:
	var f: Dictionary = e["fields"]
	var b := Building.new()
	b.building_id = String(f.get("building_id", "generic"))
	var spec := BuildingCatalog.get_spec(b.building_id)
	b.footprint = e["size"]
	b.layers = int(f.get("layers", spec["layers"]))
	b.wall_color = _parse_color(f.get("color", ""), spec["color"])
	b.roof_style = int(f.get("roof", spec["roof"]))
	b.overhead = bool(f.get("overhead", spec.get("overhead", false)))
	b.angle_deg = float(f.get("angle_deg", 0.0))
	b.landmark_id = String(f.get("landmark_id", ""))
	# collision comes from the SOLID IntGrid; only add our own when the map has none under us
	b.needs_collision = not b.overhead and get_cell(world_to_cell(e["position"])) != Cell.SOLID
	b.position = e["position"]
	statics.add_child(b)


func _spawn_prop(e: Dictionary) -> void:
	var p := StreetProp.new()
	p.prop_id = String(e["fields"].get("prop_id", "bin"))
	p.angle_deg = float(e["fields"].get("angle_deg", 0.0))
	p.variant = String(e["fields"].get("variant", ""))
	p.prop_tag = String(e["fields"].get("prop_tag", ""))
	p.position = e["position"]
	statics.add_child(p)


static func _parse_color(v: Variant, fallback: Color) -> Color:
	if v is Color:
		return v
	if v is String and String(v) != "":
		return Color.from_string(String(v), fallback)
	if (v is int or v is float) and int(v) >= 0:
		var arr := GBAPalette.BUILDING_COLORS
		return arr[int(v) % arr.size()]
	return fallback


static func normalize_entity(e: Dictionary) -> Dictionary:
	## Maps legacy / alternative names onto the design names (docs/design/01 §3.5).
	var out := e.duplicate(true)
	var f: Dictionary = out.get("fields", {})
	var t := String(out.get("type", ""))
	match t:
		"PlayerStart": t = "PlayerSpawn"
		"Vehicle": t = "CarSpawn"
	if f.has("kind") and not f.has("vehicle_id") and t == "CarSpawn":
		f["vehicle_id"] = f["kind"]
	if f.has("kind") and not f.has("prop_id") and t == "Prop":
		f["prop_id"] = f["kind"]
	if f.has("angle") and not f.has("angle_deg"):
		f["angle_deg"] = f["angle"]
	if t == "CarSpawn":
		f["vehicle_id"] = ProceduralSlices.normalize_vehicle_id(String(f.get("vehicle_id", "compact")))
	out["type"] = t
	out["fields"] = f
	out["position"] = Vector2(out.get("position", Vector2.ZERO))
	out["size"] = Vector2(out.get("size", Vector2(16, 16)))
	return out


func _build_cell_collision(value: int, layer: int, node_name: String) -> void:
	## Merge horizontal runs of `value` cells into rectangles.
	var body := StaticBody2D.new()
	body.name = node_name
	body.collision_layer = layer
	body.collision_mask = 0
	statics.add_child(body)
	for y in height:
		var x := 0
		while x < width:
			if cells[y * width + x] == value:
				var start := x
				while x < width and cells[y * width + x] == value:
					x += 1
				var cs := CollisionShape2D.new()
				var r := RectangleShape2D.new()
				r.size = Vector2((x - start) * grid_size, grid_size)
				cs.shape = r
				cs.position = Vector2((start + x) * 0.5 * grid_size, (y + 0.5) * grid_size)
				body.add_child(cs)
			else:
				x += 1


func _build_border() -> void:
	var body := StaticBody2D.new()
	body.name = "Border"
	body.collision_layer = PhysicsLayers.WORLD
	body.collision_mask = 0
	statics.add_child(body)
	var w := float(width * grid_size)
	var h := float(height * grid_size)
	var t := 32.0
	var rects: Array[Rect2] = [Rect2(-t, -t, w + 2 * t, t), Rect2(-t, h, w + 2 * t, t), Rect2(-t, 0, t, h), Rect2(w, 0, t, h)]
	for r in rects:
		var cs := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = r.size
		cs.shape = shape
		cs.position = r.get_center()
		body.add_child(cs)


# =============================================================== queries
func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < width and c.y < height


func get_cell(c: Vector2i) -> int:
	if not in_bounds(c):
		return Cell.SOLID
	return cells[c.y * width + c.x]


func get_cell_at(world: Vector2) -> int:
	return get_cell(world_to_cell(world))


static func is_roadlike(v: int) -> bool:
	## ROAD and CAUSEWAY share the road handling / markings (gta6/01 §6.2).
	return v == Cell.ROAD or v == Cell.CAUSEWAY


func is_road(c: Vector2i) -> bool:
	return is_roadlike(get_cell(c))


func is_walkable(c: Vector2i) -> bool:
	## Pedestrian wander cells (design: SIDEWALK / LOT / GRASS + gta6 BOARDWALK / SAND).
	var v := get_cell(c)
	return v == Cell.SIDEWALK or v == Cell.LOT or v == Cell.GRASS or v == Cell.BOARDWALK or v == Cell.SAND


func is_drivable(c: Vector2i) -> bool:
	## Cars may enter ROAD..GRASS, SAND and CAUSEWAY (never BOARDWALK / WATER / walls).
	var v := get_cell(c)
	return (v >= Cell.ROAD and v <= Cell.SAND) or v == Cell.CAUSEWAY


func is_passable(c: Vector2i, vehicle: bool) -> bool:
	return is_drivable(c) if vehicle else (is_drivable(c) or get_cell(c) == Cell.BOARDWALK)


func get_surface(world: Vector2) -> Dictionary:
	## Vehicle surface modifiers (design: GRASS grip x0.7 top x0.8; SAND grip x0.6 top x0.7).
	match get_cell_at(world):
		Cell.GRASS: return SURFACE_GRASS
		Cell.SAND: return SURFACE_SAND
	return SURFACE_DEFAULT


func nearest_passable(world: Vector2, vehicle: bool, max_radius: int = 6) -> Vector2:
	## Closest passable cell centre (water anti-stuck, gta6/04 §3.1 D5). Returns `world` if none.
	var c := world_to_cell(world)
	if is_passable(c, vehicle):
		return world
	var best := world
	var best_d := INF
	for r in range(1, max_radius + 1):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if absi(dx) != r and absi(dy) != r:
					continue
				var n := c + Vector2i(dx, dy)
				if is_passable(n, vehicle):
					var d := cell_to_world(n).distance_squared_to(world)
					if d < best_d:
						best_d = d
						best = cell_to_world(n)
		if best_d < INF:
			return best
	return world


func is_in_water(world: Vector2) -> bool:
	return get_cell_at(world) == Cell.WATER


func world_to_cell(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / grid_size), floori(p.y / grid_size))


func cell_to_world(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * grid_size


func get_world_rect() -> Rect2:
	return Rect2(0, 0, width * grid_size, height * grid_size)


func get_entities(type: String) -> Array:
	var out: Array = []
	for e: Dictionary in entities:
		if e["type"] == type:
			out.append(e)
	return out


func find_entity(type: String, field: String, value: String) -> Dictionary:
	for e: Dictionary in entities:
		if e["type"] == type and String(e["fields"].get(field, "")) == value:
			return e
	return {}


func get_point(point_id: String) -> Variant:
	## Named key point (gta6/01 §4.3, Point entity) -> world position, or null.
	var e := find_entity("Point", "point_id", point_id)
	return e["position"] if not e.is_empty() else null


func get_point_angle(point_id: String) -> float:
	var e := find_entity("Point", "point_id", point_id)
	return float(e["fields"].get("angle_deg", 0.0)) if not e.is_empty() else 0.0


func get_zone_rect(zone_id: String) -> Rect2:
	## Named zone (gta6/01 §4.2, Zone entity) in world px; landmark ids give the building rect.
	var e := find_entity("Zone", "zone_id", zone_id)
	if e.is_empty():
		e = find_entity("Building", "landmark_id", zone_id)
	if e.is_empty():
		return Rect2()
	var s: Vector2 = e["size"]
	return Rect2(Vector2(e["position"]) - s * 0.5, s)


func tile_rect(r: Array) -> Rect2:
	## [x0, y0, x1, y1] closed tile rect -> world px.
	return Rect2(Vector2(float(r[0]), float(r[1])) * grid_size, Vector2(float(r[2]) - float(r[0]) + 1.0, float(r[3]) - float(r[1]) + 1.0) * grid_size)


func tile_center(t: Array) -> Vector2:
	return cell_to_world(Vector2i(int(t[0]), int(t[1])))


# =============================================================== road graph (RoadWaypoint)
func nearest_waypoint(world: Vector2) -> String:
	var best := ""
	var best_d := INF
	for iid: String in road_graph:
		var d := Vector2(road_graph[iid]["position"]).distance_squared_to(world)
		if d < best_d:
			best_d = d
			best = iid
	return best


func find_road_path(from: Vector2, to: Vector2, blocked: Array = []) -> PackedVector2Array:
	## A* over the RoadWaypoint graph (AI navigation). Returns waypoint positions, first
	## node nearest `from`, last nearest `to`. Empty when there is no graph / no route.
	var out := PackedVector2Array()
	var a := nearest_waypoint(from)
	var b := nearest_waypoint(to)
	if a == "" or b == "":
		return out
	var open: Array[String] = [a]
	var came := {}
	var g := {a: 0.0}
	var goal: Vector2 = road_graph[b]["position"]
	var guard := 0
	while not open.is_empty() and guard < 4096:
		guard += 1
		var best_i := 0
		var best_f := INF
		for i in open.size():
			var f := float(g[open[i]]) + Vector2(road_graph[open[i]]["position"]).distance_to(goal)
			if f < best_f:
				best_f = f
				best_i = i
		var cur: String = open[best_i]
		open.remove_at(best_i)
		if cur == b:
			var chain: Array[String] = [cur]
			while came.has(chain[0]):
				chain.push_front(came[chain[0]])
			for iid in chain:
				out.append(road_graph[iid]["position"])
			return out
		for nxt: Variant in road_graph[cur]["next"]:
			var n := String(nxt)
			if not road_graph.has(n) or blocked.has(n):
				continue
			var cost := float(g[cur]) + Vector2(road_graph[cur]["position"]).distance_to(road_graph[n]["position"])
			if cost < float(g.get(n, INF)):
				g[n] = cost
				came[n] = cur
				if not open.has(n):
					open.append(n)
	return out


func get_cells_of(value: int) -> Array[Vector2i]:
	## Cached list of every cell with this value (do not modify).
	if _cells_by_value.has(value):
		return _cells_by_value[value]
	var empty: Array[Vector2i] = []
	return empty


func random_cell_of(value: int, rng: RandomNumberGenerator) -> Vector2i:
	var list := get_cells_of(value)
	if list.is_empty():
		return Vector2i(-1, -1)
	return list[rng.randi_range(0, list.size() - 1)]


func get_road_direction(c: Vector2i) -> Vector2:
	## Main axis at cell c: RIGHT (horizontal road), DOWN (vertical), ZERO at junctions.
	if not is_road(c):
		return Vector2.ZERO
	var i := c.y * width + c.x
	if _v_len[i] <= ROAD_MAX_WIDTH and _h_len[i] > ROAD_MAX_WIDTH:
		return Vector2.RIGHT
	if _h_len[i] <= ROAD_MAX_WIDTH and _v_len[i] > ROAD_MAX_WIDTH:
		return Vector2.DOWN
	return Vector2.ZERO


func get_building_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for e: Dictionary in get_entities("Building"):
		var s: Vector2 = e["size"]
		out.append(Rect2(Vector2(e["position"]) - s * 0.5, s))
	return out


# =============================================================== auto tiles / road markings
func _compute_runs() -> void:
	var n := width * height
	_h_len = PackedInt32Array()
	_h_idx = PackedInt32Array()
	_v_len = PackedInt32Array()
	_v_idx = PackedInt32Array()
	_h_len.resize(n)
	_h_idx.resize(n)
	_v_len.resize(n)
	_v_idx.resize(n)
	for y in height:
		var x := 0
		while x < width:
			if is_roadlike(cells[y * width + x]):
				var s := x
				while x < width and is_roadlike(cells[y * width + x]):
					x += 1
				for k in range(s, x):
					_h_len[y * width + k] = x - s
					_h_idx[y * width + k] = k - s
			else:
				x += 1
	for x in width:
		var y := 0
		while y < height:
			if is_roadlike(cells[y * width + x]):
				var s := y
				while y < height and is_roadlike(cells[y * width + x]):
					y += 1
				for k in range(s, y):
					_v_len[k * width + x] = y - s
					_v_idx[k * width + x] = k - s
			else:
				y += 1


func _is_junction(c: Vector2i) -> bool:
	if not is_road(c):
		return false
	var i := c.y * width + c.x
	return _h_len[i] > ROAD_MAX_WIDTH and _v_len[i] > ROAD_MAX_WIDTH


func get_tile_for(c: Vector2i, rng: RandomNumberGenerator = null) -> Array:
	## Returns [source_id, atlas_coords].
	var roll := rng.randf() if rng else 1.0
	match get_cell(c):
		Cell.SIDEWALK:
			return _sidewalk_tile(c) if use_art_tiles else [SRC_PROC, Vector2i(T.SIDEWALK, 0)]
		Cell.SOLID:
			var inside := false
			var p := cell_to_world(c)
			for r in _building_rects:
				if r.has_point(p):
					inside = true
					break
			return [SRC_PROC, Vector2i(T.ROOF if inside else T.SOLID, 0)]
		Cell.WATER:
			return _water_tile(c, roll) if use_vice_tiles else [SRC_PROC, Vector2i(T.WATER, 0)]
		Cell.BARRIER_LOW: return [SRC_PROC, Vector2i(T.BARRIER, 0)]
		Cell.ALLEY: return [SRC_PROC, Vector2i(T.ALLEY, 0)]
		Cell.LOT: return [SRC_PROC, Vector2i(T.LOT, 0)]
		Cell.ROAD, Cell.CAUSEWAY: return _road_tile(c, roll)
		Cell.SAND:
			return _sand_tile(c, roll) if use_vice_tiles else [SRC_PROC, Vector2i(T.LOT, 0)]
		Cell.BOARDWALK:
			if use_vice_tiles:
				var ns := get_cell(c + Vector2i.UP) == Cell.BOARDWALK or get_cell(c + Vector2i.DOWN) == Cell.BOARDWALK
				return [SRC_VICE, VICE["boardwalk_v"] if ns else VICE["boardwalk_h"]]
			return [SRC_PROC, Vector2i(T.BARRIER, 0)]
		_:
			if use_art_tiles:
				return [SRC_ART, ART["grass_flowers"] if roll < 0.15 else ART["grass"]]
			return [SRC_PROC, Vector2i(T.GRASS, 0)]


func _sand_tile(c: Vector2i, roll: float) -> Array:
	## Beach: foam_<dir> next to the sea (dir = where the water is), wet sand 2 cells away,
	## dry sand with sparse shells (<= 12 %) / footprints (<= 8 %) otherwise.
	for d: Array in [[Vector2i.RIGHT, "foam_e"], [Vector2i.LEFT, "foam_w"], [Vector2i.UP, "foam_n"], [Vector2i.DOWN, "foam_s"]]:
		if get_cell(c + Vector2i(d[0])) == Cell.WATER:
			return [SRC_VICE, VICE[d[1]]]
	if get_cell(c + Vector2i(2, 0)) == Cell.WATER or get_cell(c + Vector2i(0, 2)) == Cell.WATER:
		return [SRC_VICE, VICE["sand_wet"]]
	if get_cell(c + Vector2i(3, 0)) == Cell.WATER:
		return [SRC_VICE, VICE["sand_dry_wet_e"]]
	if roll < 0.10:
		return [SRC_VICE, VICE["sand_shells"]]
	if roll < 0.17:
		return [SRC_VICE, VICE["sand_footprints"]]
	if roll > 0.985:
		return [SRC_VICE, VICE["sand_towel"]]
	return [SRC_VICE, VICE["sand_dry"]]


func _water_tile(c: Vector2i, roll: float) -> Array:
	## Sea next to the beach is shallow turquoise, everything else (bay, ocean) deep.
	var near_sand := false
	for d in DIRS:
		near_sand = near_sand or get_cell(c + d) == Cell.SAND
	if near_sand:
		return [SRC_VICE, VICE["shallow_ripple"] if roll < 0.3 else VICE["shallow"]]
	if get_cell(c + Vector2i(-2, 0)) == Cell.SAND or get_cell(c + Vector2i(0, -2)) == Cell.SAND:
		return [SRC_VICE, VICE["shallow_deep_e"]]
	return [SRC_VICE, VICE["deep_wave"] if roll < 0.25 else VICE["deep"]]


func _sidewalk_tile(c: Vector2i) -> Array:
	if use_vice_tiles:
		var east := get_cell(c + Vector2i.RIGHT)
		if east == Cell.BOARDWALK or east == Cell.SAND:   # Ocean Drive promenade
			return [SRC_VICE, VICE["promenade_palm"] if c.y % 6 == 0 else VICE["promenade"]]
	var n := is_road(c + Vector2i.UP)
	var s := is_road(c + Vector2i.DOWN)
	var w := is_road(c + Vector2i.LEFT)
	var e := is_road(c + Vector2i.RIGHT)
	var key := "sidewalk"
	if n and e: key = "corner_ne"
	elif n and w: key = "corner_nw"
	elif s and e: key = "corner_se"
	elif s and w: key = "corner_sw"
	elif n: key = "curb_n"
	elif s: key = "curb_s"
	elif w: key = "curb_w"
	elif e: key = "curb_e"
	return [SRC_ART, ART[key]]


func _road_tile(c: Vector2i, roll: float) -> Array:
	var i := c.y * width + c.x
	var dir := get_road_direction(c)
	var line := -1
	if dir == Vector2.RIGHT:
		if _is_junction(c + Vector2i.LEFT) or _is_junction(c + Vector2i.RIGHT):
			return [SRC_ART, ART["zebra_h"]] if use_art_tiles else [SRC_PROC, Vector2i(T.CROSS_H, 0)]
		line = _marking(_v_len[i], _v_idx[i], c.x, T.YELLOW_BOTTOM, T.YELLOW_TOP, T.DASH_H)
	elif dir == Vector2.DOWN:
		if _is_junction(c + Vector2i.UP) or _is_junction(c + Vector2i.DOWN):
			return [SRC_ART, ART["zebra_v"]] if use_art_tiles else [SRC_PROC, Vector2i(T.CROSS_V, 0)]
		line = _marking(_h_len[i], _h_idx[i], c.y, T.YELLOW_RIGHT, T.YELLOW_LEFT, T.DASH_V)
	if line >= 0:
		return [SRC_PROC, Vector2i(line, 0)]
	if use_art_tiles:
		if roll < 0.04:
			return [SRC_ART, ART["asphalt_oil"]]
		if dir == Vector2.ZERO and roll > 0.985:
			return [SRC_ART, ART["manhole"]]
		return [SRC_ART, ART["asphalt"]]
	return [SRC_PROC, Vector2i(T.ASPHALT, 0)]


func _marking(width_cells: int, k: int, along: int, before: int, after: int, dash: int) -> int:
	## Double yellow on the centre edge, white dashes between 2-cell lanes.
	if width_cells < 2:
		return -1
	var mid := width_cells >> 1
	if k == mid - 1:
		return before
	if k == mid:
		return after
	if width_cells >= 8 and (k + 1) % 2 == 0 and k < width_cells - 1 and along % 2 == 0:
		return dash
	return -1


# =============================================================== minimap
func build_minimap_image() -> Image:
	## 1 px per cell, colours = LDtk IntGrid editor colours (design 04 §6.4).
	var img := Image.create(maxi(1, width), maxi(1, height), false, Image.FORMAT_RGBA8)
	for y in height:
		for x in width:
			img.set_pixel(x, y, RADAR_COLORS.get(get_cell(Vector2i(x, y)), RADAR_COLORS[Cell.EMPTY]))
	for r in _building_rects:
		var a := world_to_cell(r.position)
		var b := world_to_cell(r.end - Vector2.ONE)
		for y in range(a.y, b.y + 1):
			for x in range(a.x, b.x + 1):
				if in_bounds(Vector2i(x, y)):
					var edge := x == a.x or x == b.x or y == a.y or y == b.y
					img.set_pixel(x, y, Color8(0x56, 0x65, 0x8a) if edge else Color8(0x2f, 0x2f, 0x45))
	return img


# =============================================================== built-in district
static func generate_default_district(seed_value: int = 7) -> Dictionary:
	## Built-in GBA style test district (no files needed): 5 x 5 blocks, 4-cell two-lane
	## roads, 1-cell sidewalks, blocks filled with building modules (shop_a / apt_a /
	## office_a / apt_b, SOLID under them), a park, a parking lot, props, parked cars,
	## one PlayerSpawn. Uses the same Cell values / entity names as LDtk maps.
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var g := 16
	var border := 2
	var period := 18
	var road := 4
	var blocks := 5
	var inner := blocks * period + road
	var w := inner + border * 2
	var h := w
	var grid := PackedInt32Array()
	grid.resize(w * h)
	grid.fill(Cell.SOLID)
	var last := period - road - 1     # last sidewalk index inside a block
	for y in inner:
		for x in inner:
			var lx := x % period - road
			var ly := y % period - road
			var v: int = Cell.ROAD
			if lx >= 0 and ly >= 0 and x < inner - road and y < inner - road:
				v = Cell.SIDEWALK if (lx == 0 or ly == 0 or lx == last or ly == last) else Cell.LOT
			grid[(y + border) * w + x + border] = v
	var ents: Array = []
	var park := Vector2i(1, 3)
	var parking := Vector2i(3, 1)
	var start_block := Vector2i(2, 2)
	for by in blocks:
		for bx in blocks:
			var origin := Vector2i(bx * period + road + border, by * period + road + border)
			var b := Vector2i(bx, by)
			# corner lamps + a hydrant on the sidewalk ring
			for corner in [Vector2i(0, 0), Vector2i(last, 0), Vector2i(0, last), Vector2i(last, last)]:
				ents.append(_ent("Prop", (Vector2(origin + corner) + Vector2(0.5, 0.5)) * g, Vector2(8, 8), {"prop_id": "lamp"}))
			ents.append(_ent("Prop", (Vector2(origin + Vector2i(rng.randi_range(3, 10), 0)) + Vector2(0.5, 0.5)) * g, Vector2(6, 6), {"prop_id": "hydrant"}))
			if b == park:
				for y in range(1, last):
					for x in range(1, last):
						grid[(origin.y + y) * w + origin.x + x] = Cell.GRASS
				for i in 9:
					var c := origin + Vector2i(rng.randi_range(2, 11), rng.randi_range(2, 11))
					ents.append(_ent("Prop", (Vector2(c) + Vector2(0.5, 0.5)) * g, Vector2(16, 16), {"prop_id": "tree" if i % 3 else "palm"}))
				ents.append(_ent("Prop", (Vector2(origin) + Vector2(7, 7)) * g, Vector2(64, 64), {"prop_id": "fountain"}))
				continue
			if b == parking:
				for i in 3:
					ents.append(_ent("CarSpawn", (Vector2(origin) + Vector2(3.5 + i * 3.5, 4.0)) * g, Vector2(32, 16),
						{"vehicle_id": ["compact", "van", "compact"][i], "angle_deg": 90, "color_variant": -1}))
				ents.append(_ent("Prop", (Vector2(origin) + Vector2(7, 10.5)) * g, Vector2(48, 16), {"prop_id": "container"}))
				ents.append(_ent("Prop", (Vector2(origin) + Vector2(3, 10.5)) * g, Vector2(12, 12), {"prop_id": "barrel_red"}))
				ents.append(_ent("Prop", (Vector2(origin) + Vector2(11, 10.5)) * g, Vector2(32, 16), {"prop_id": "barrier_concrete"}))
				continue
			var lots: Array[Rect2i] = []
			if b == start_block:
				lots = [Rect2i(1, 1, 12, 6)]
				ents.append(_ent("Prop", (Vector2(origin) + Vector2(4.5, 9.5)) * g, Vector2(16, 16), {"prop_id": "tree"}))
				ents.append(_ent("Prop", (Vector2(origin) + Vector2(9.5, 9.5)) * g, Vector2(16, 16), {"prop_id": "tree"}))
				ents.append(_ent("Prop", (Vector2(origin) + Vector2(11.5, 11.5)) * g, Vector2(28, 14), {"prop_id": "dumpster"}))
				ents.append(_ent("Prop", (Vector2(origin) + Vector2(2.5, 11.5)) * g, Vector2(12, 12), {"prop_id": "phonebooth"}))
			else:
				match rng.randi_range(0, 2):
					0: lots = [Rect2i(1, 1, 12, 12)]
					1: lots = [Rect2i(1, 1, 12, 5), Rect2i(1, 8, 12, 5)]
					_: lots = [Rect2i(1, 1, 5, 5), Rect2i(8, 1, 5, 5), Rect2i(1, 8, 5, 5), Rect2i(8, 8, 5, 5)]
			for lot in lots:
				_fill_lot_with_modules(grid, w, origin + lot.position, lot.size, g, rng, ents)
	# player spawn on the sidewalk south of the start block; hero car + police car at the kerb
	var so := Vector2i(start_block.x * period + road + border, start_block.y * period + road + border)
	var start := (Vector2(so) + Vector2(6.5, 13.5)) * g
	ents.append(_ent("PlayerSpawn", start, Vector2(16, 16), {"angle_deg": 90, "is_default": true}))
	var road_y := so.y + last + 1
	ents.append(_ent("CarSpawn", Vector2((so.x + 9) * g, (road_y + 0.5) * g), Vector2(32, 16), {"vehicle_id": "muscle", "angle_deg": 0}))
	ents.append(_ent("CarSpawn", Vector2((so.x + 2) * g, (road_y + 0.5) * g), Vector2(32, 16), {"vehicle_id": "cruiser", "angle_deg": 0}))
	# random parked traffic along kerbs (avoid intersections)
	var kinds: Array[String] = ["compact", "compact", "taxi", "compact", "van"]
	var placed := 0
	var guard := 0
	while placed < 14 and guard < 400:
		guard += 1
		var horizontal := rng.randf() < 0.5
		var line := rng.randi_range(0, blocks) * period + border
		var lane := 0 if rng.randf() < 0.5 else road - 1
		var along := rng.randi_range(0, blocks - 1) * period + road + border + rng.randi_range(2, period - road - 3)
		var pos: Vector2
		var angle := 0
		if horizontal:
			pos = Vector2(along * g, (line + lane + 0.5) * g)
			angle = 0 if lane == road - 1 else 180
		else:
			pos = Vector2((line + lane + 0.5) * g, along * g)
			angle = 90 if lane == 0 else 270
		if pos.distance_to(start) < 80.0:
			continue
		ents.append(_ent("CarSpawn", pos, Vector2(32, 16), {"vehicle_id": kinds[placed % kinds.size()], "angle_deg": angle, "color_variant": -1}))
		placed += 1
	for c in [Vector2(border + 2, border + 2), Vector2(w - border - 2, border + 2), Vector2(border + 2, h - border - 2), Vector2(w - border - 2, h - border - 2)]:
		ents.append(_ent("PoliceSpawn", c * g, Vector2(16, 16), {"kind": "Cruiser", "min_wanted": 1}))
	return {"grid_size": g, "width": w, "height": h, "cells": grid, "entities": ents, "source": "builtin"}


static func _split_span(n: int, rng: RandomNumberGenerator) -> Array[int]:
	## Split n cells into building modules of 3-5 cells (3/4 preferred, design modules).
	var out: Array[int] = []
	if n <= 5:
		out.append(n)
		return out
	var unit := 4 if n % 4 == 0 and (n % 3 != 0 or rng.randf() < 0.6) else 3
	if n % unit != 0:
		unit = 4
	var left := n
	while left >= unit + 3 or left == unit:
		out.append(unit)
		left -= unit
	if left > 0:
		if left <= 5:
			out.append(left)
		else:
			out.append(3)
			out.append(left - 3)
	return out


static func _fill_lot_with_modules(grid: PackedInt32Array, w: int, origin: Vector2i, size: Vector2i, g: int, rng: RandomNumberGenerator, ents: Array) -> void:
	for y in size.y:
		for x in size.x:
			grid[(origin.y + y) * w + origin.x + x] = Cell.SOLID
	var xs := _split_span(size.x, rng)
	var ys := _split_span(size.y, rng)
	var oy := origin.y
	for hy in ys:
		var ox := origin.x
		for wx in xs:
			var tiles := Vector2i(wx, hy)
			var id := BuildingCatalog.module_for(tiles, rng)
			var px := Rect2(Vector2(ox, oy) * g, Vector2(tiles) * g)
			var fields := {"building_id": id, "angle_deg": 0}
			if id == "generic":
				fields["layers"] = rng.randi_range(18, 36)
				fields["color"] = GBAPalette.BUILDING_COLORS[rng.randi_range(0, GBAPalette.BUILDING_COLORS.size() - 1)].to_html(false)
			ents.append(_ent("Building", px.get_center(), px.size, fields))
			ox += wx
		oy += hy


static func _ent(type: String, pos: Vector2, size: Vector2, fields: Dictionary) -> Dictionary:
	return {"type": type, "position": pos, "size": size, "fields": fields}

class_name LDtkLoader
extends RefCounted
## Runtime parser for standard LDtk 1.x project files (.ldtk JSON, external .ldtkl levels).
## Produces the CityMap map-data dictionary (see city_map.gd header), following the
## layer / IntGrid / entity conventions of docs/design/01 §3:
##  * IntGrid layer `Collision` (fallback: first IntGrid layer). Values are mapped by their
##    identifier in the layer definition (SOLID, WATER, BARRIER_LOW, ROAD, SIDEWALK, ALLEY,
##    LOT, GRASS + gta6 SAND, BOARDWALK, CAUSEWAY; case-insensitive, a few aliases),
##    otherwise used as-is (1..11 = CityMap.Cell).
##  * Every Entities layer (Entities, Props, BuildingFootprint, RoadGraph ...) is read.
##    Entity identifier -> "type", fieldInstances -> "fields" (identifier: __value),
##    position = rect centre (px - pivot * size + size / 2), Color fields -> Color,
##    EntityRef fields -> referenced entity iid(s).
##  * RoadWaypoint entities are additionally collected into data["road_graph"].
## Tile layers (Ground / RoadMarkings) are not needed at runtime: CityMap auto-tiles from Collision.

const NAME_TO_CELL := {
	"solid": CityMap.Cell.SOLID, "wall": CityMap.Cell.SOLID, "building": CityMap.Cell.SOLID,
	"water": CityMap.Cell.WATER,
	"barrier_low": CityMap.Cell.BARRIER_LOW, "barrier": CityMap.Cell.BARRIER_LOW,
	"road": CityMap.Cell.ROAD, "asphalt": CityMap.Cell.ROAD,
	"sidewalk": CityMap.Cell.SIDEWALK, "pavement": CityMap.Cell.SIDEWALK,
	"alley": CityMap.Cell.ALLEY,
	"lot": CityMap.Cell.LOT, "plaza": CityMap.Cell.LOT, "parking": CityMap.Cell.LOT,
	"grass": CityMap.Cell.GRASS, "park": CityMap.Cell.GRASS,
	"sand": CityMap.Cell.SAND, "beach": CityMap.Cell.SAND,
	"boardwalk": CityMap.Cell.BOARDWALK,
	"causeway": CityMap.Cell.CAUSEWAY, "bridge": CityMap.Cell.CAUSEWAY,
}
const PREFERRED_INTGRID := ["Collision", "Ground", "IntGrid"]


static func load_file(path: String, level_identifier: String = "") -> Dictionary:
	## Returns map data, or {"error": "..."} on failure.
	if not FileAccess.file_exists(path):
		return {"error": "file not found: " + path}
	return parse(FileAccess.get_file_as_string(path), path.get_base_dir(), level_identifier, path)


static func parse(json_text: String, base_dir: String = "res://", level_identifier: String = "", source: String = "") -> Dictionary:
	var json := JSON.new()
	if json.parse(json_text) != OK:
		return {"error": "JSON parse error line %d: %s" % [json.get_error_line(), json.get_error_message()]}
	if not (json.data is Dictionary):
		return {"error": "root is not an object"}
	var project: Dictionary = json.data
	var levels: Array = project.get("levels", [])
	if levels.is_empty():
		for world: Dictionary in project.get("worlds", []):   # multi-world layout
			levels.append_array(world.get("levels", []))
	if levels.is_empty():
		return {"error": "no levels"}
	var level: Dictionary = levels[0]
	if level_identifier != "":
		var found := false
		for l: Dictionary in levels:
			if l.get("identifier", "") == level_identifier:
				level = l
				found = true
				break
		if not found:
			return {"error": "level not found: " + level_identifier}
	if level.get("layerInstances") == null and level.get("externalRelPath") != null:
		var ext_path := base_dir.path_join(String(level["externalRelPath"]))
		if not FileAccess.file_exists(ext_path):
			return {"error": "external level not found: " + ext_path}
		var ext := JSON.new()
		if ext.parse(FileAccess.get_file_as_string(ext_path)) != OK:
			return {"error": "external level JSON error: " + ext_path}
		level = ext.data
	var data := parse_level(level, project.get("defs", {}))
	data["source"] = source
	data["ldtk_version"] = project.get("jsonVersion", "")
	return data


static func _intgrid_value_map(defs: Dictionary, layer_uid: int) -> Dictionary:
	var out := {}
	for ld: Dictionary in defs.get("layers", []):
		if int(ld.get("uid", -1)) != layer_uid:
			continue
		for iv: Dictionary in ld.get("intGridValues", []):
			var ident := String(iv.get("identifier", "")).to_lower()
			if NAME_TO_CELL.has(ident):
				out[int(iv.get("value", 0))] = NAME_TO_CELL[ident]
	return out


static func parse_level(level: Dictionary, defs: Dictionary = {}) -> Dictionary:
	var layers: Array = level.get("layerInstances", [])
	var grid := 16
	var w := 0
	var h := 0
	var cells := PackedInt32Array()
	var entities: Array = []
	var intgrid: Dictionary = {}
	for pref: String in PREFERRED_INTGRID:
		for li: Dictionary in layers:
			if li.get("__type", "") == "IntGrid" and li.get("__identifier", "") == pref:
				intgrid = li
				break
		if not intgrid.is_empty():
			break
	if intgrid.is_empty():
		for li: Dictionary in layers:
			if li.get("__type", "") == "IntGrid":
				intgrid = li
				break
	if not intgrid.is_empty():
		grid = int(intgrid.get("__gridSize", 16))
		w = int(intgrid.get("__cWid", 0))
		h = int(intgrid.get("__cHei", 0))
		cells.resize(w * h)
		var value_map := _intgrid_value_map(defs, int(intgrid.get("layerDefUid", -1)))
		var csv: Array = intgrid.get("intGridCsv", [])
		if csv.is_empty() and intgrid.has("intGrid"):   # pre-1.0 sparse format
			csv.resize(w * h)
			csv.fill(0)
			for entry: Dictionary in intgrid["intGrid"]:
				csv[int(entry["coordId"])] = int(entry["v"])
		for i in mini(csv.size(), w * h):
			var v := int(csv[i])
			cells[i] = int(value_map.get(v, v))
	else:
		w = int(level.get("pxWid", 0) / float(grid))
		h = int(level.get("pxHei", 0) / float(grid))
		cells.resize(w * h)
	var road_graph := {}
	for li: Dictionary in layers:
		if li.get("__type", "") != "Entities":
			continue
		for ei: Dictionary in li.get("entityInstances", []):
			var e := _parse_entity(ei)
			e["layer"] = li.get("__identifier", "")
			entities.append(e)
			if e["type"] == "RoadWaypoint":
				var nxt: Variant = e["fields"].get("next", [])
				road_graph[e["iid"]] = {"position": e["position"], "next": nxt if nxt is Array else [nxt], "fields": e["fields"]}
	return {"grid_size": grid, "width": w, "height": h, "cells": cells, "entities": entities,
		"road_graph": road_graph, "level": level.get("identifier", "")}


static func _field_value(f: Dictionary) -> Variant:
	var v: Variant = f.get("__value")
	var t := String(f.get("__type", ""))
	if t == "Color" and v is String:
		return Color.from_string(String(v), Color.WHITE)
	if t.begins_with("EntityRef") and v is Dictionary:
		return String((v as Dictionary).get("entityIid", ""))
	if t.begins_with("Array<EntityRef") and v is Array:
		var ids: Array = []
		for r: Variant in v:
			if r is Dictionary:
				ids.append(String((r as Dictionary).get("entityIid", "")))
		return ids
	if t.begins_with("LocalEnum") and v is String:
		return v
	return v


static func _parse_entity(ei: Dictionary) -> Dictionary:
	var px: Array = ei.get("px", [0, 0])
	var pivot: Array = ei.get("__pivot", [0.5, 0.5])
	var size := Vector2(float(ei.get("width", 16)), float(ei.get("height", 16)))
	var top_left := Vector2(float(px[0]), float(px[1])) - Vector2(float(pivot[0]), float(pivot[1])) * size
	var fields := {}
	for f: Dictionary in ei.get("fieldInstances", []):
		fields[String(f.get("__identifier", ""))] = _field_value(f)
	return {"type": String(ei.get("__identifier", "")), "position": top_left + size * 0.5, "size": size,
		"fields": fields, "iid": String(ei.get("iid", ""))}

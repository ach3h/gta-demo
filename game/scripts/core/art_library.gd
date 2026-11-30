class_name ArtLibrary
extends RefCounted
## Bridges the art team's deliverables (res://assets, see assets/manifest.json and
## docs/design/05 §A2-A5) to the game. Every getter returns {} when no art exists,
## in which case callers fall back to ProceduralSlices.
##
## Lookup order for a stack:  1. res://assets/<dir>/<prefix>_<id>_stack.png  (design naming)
##                            2. manifest.json entry mapped from the design id (MANIFEST_ALIASES)
## Optional  <same name>.json  next to a strip: {"frame_w","frame_h","layers","layer_map":[...]}

const MANIFEST_PATH := "res://assets/manifest.json"
## design id -> art manifest id (current art batch naming).
const MANIFEST_ALIASES := {
	"cruiser": "police_cruiser",
	"muscle": "sports_car",
	"taxi": "sedan",
	"shop_a": "corner_shop",
	"player": "player_topdown",
	"road_tileset": "road_tileset",
	# GTA 6 v1.1 (manifest set "gta6"): design building / prop ids -> art ids
	"sinfrontera_bank": "sinfrontera_bank",
	"jack_of_hearts": "jack_of_hearts",
	"fleeca": "fleeca_bank",
	"deco_a": "art_deco_pink",
	"deco_b": "art_deco_cream",
	"deco_c": "art_deco_mint",
	"deco_narrow": "art_deco_mint",
	"palm": "palm_tree",
	"cell_tower": "cell_tower",
	"prop_cell_tower": "cell_tower",
	"vice_beach_tileset": "vice_beach_tileset",
}
## Playable characters (gta6/02 §4): character id -> walk sheet / 48x48 portrait art ids.
const CHARACTER_SHEETS := {
	"jason": "jason_topdown", "lucia": "lucia_topdown", "lucia_prison": "lucia_prison_topdown", "player": "player_topdown",
}
const PORTRAITS := {
	"jason": "portrait_jason_48", "lucia": "portrait_lucia_48", "lucia_prison": "portrait_lucia_prison_48",
}
const DESIGN_FILES := {
	"vehicle": "res://assets/vehicles/veh_%s_stack.png",
	"building": "res://assets/buildings/bld_%s_stack.png",
	"prop": "res://assets/props/prop_%s_stack.png",
}

## Set to false (e.g. in tests or from the debug menu) to force procedural placeholders.
static var enabled: bool = true
static var _manifest: Dictionary = {}
static var _manifest_loaded: bool = false
static var _cache: Dictionary = {}


static func manifest() -> Dictionary:
	if not _manifest_loaded:
		_manifest_loaded = true
		if FileAccess.file_exists(MANIFEST_PATH):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
			if parsed is Dictionary:
				_manifest = parsed
	return _manifest


static func manifest_entry(art_id: String) -> Dictionary:
	for a: Dictionary in manifest().get("assets", []):
		if a.get("id", "") == art_id:
			return a
	return {}


static func clear_cache() -> void:
	_cache.clear()
	_manifest_loaded = false
	_manifest = {}


static func get_stack(category: String, design_id: String) -> Dictionary:
	## Returns {"texture": Texture2D, "frames": int, "layer_map": PackedInt32Array,
	##          "slice_size": Vector2, "collision_size": Vector2, "source": String} or {}.
	if not enabled:
		return {}
	var key := category + ":" + design_id
	if _cache.has(key):
		return _cache[key]
	var out := {}
	var design_path: String = String(DESIGN_FILES.get(category, "")) % design_id if DESIGN_FILES.has(category) else ""
	if design_path != "" and ResourceLoader.exists(design_path):
		out = _from_strip(design_path, {})
	elif MANIFEST_ALIASES.has(design_id):
		var entry := manifest_entry(MANIFEST_ALIASES[design_id])
		var path := String(entry.get("path", ""))
		if path != "" and ResourceLoader.exists(path):
			out = _from_strip(path, entry)
	_cache[key] = out
	return out


static func _from_strip(path: String, entry: Dictionary) -> Dictionary:
	var tex := load(path) as Texture2D
	if tex == null:
		return {}
	var frames := int(entry.get("hframes", entry.get("layers", 0)))
	var frame_size := Vector2.ZERO
	if entry.has("slice_size"):
		var ss: Array = entry["slice_size"]
		frame_size = Vector2(float(ss[0]), float(ss[1]))
	var layer_map := PackedInt32Array()
	var json_path := path.get_basename() + ".json"
	if FileAccess.file_exists(json_path):
		var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(json_path))
		if meta is Dictionary:
			frame_size = Vector2(float(meta.get("frame_w", frame_size.x)), float(meta.get("frame_h", frame_size.y)))
			for v in meta.get("layer_map", []):
				layer_map.append(int(v))
	if frame_size == Vector2.ZERO:
		frame_size = Vector2(tex.get_height(), tex.get_height())   # square-ish default
	if frames <= 0:
		frames = maxi(1, int(round(tex.get_width() / frame_size.x)))
	var col := frame_size - Vector2(2, 2)
	var c: Dictionary = entry.get("collision", {})
	if c.has("size"):
		col = Vector2(float(c["size"][0]), float(c["size"][1]))
	return {"texture": tex, "frames": frames, "layer_map": layer_map, "slice_size": frame_size,
		"collision_size": col, "source": path}


static func apply_to_stack(stack: SpriteStack2D, art: Dictionary) -> void:
	stack.slices = []
	stack.spritesheet = art["texture"]
	stack.slice_count = art["frames"]
	stack.layer_map = art["layer_map"]


static func lightbar_frames_from_art(art: Dictionary) -> Array[Texture2D]:
	## Builds [red-left, blue-left, off] frames from the top slice of a cruiser strip
	## (used until veh_cruiser_lightbar.png is delivered).
	var out: Array[Texture2D] = []
	var light_path := "res://assets/vehicles/veh_cruiser_lightbar.png"
	var w := int(art["slice_size"].x)
	var h := int(art["slice_size"].y)
	if ResourceLoader.exists(light_path):
		var lt := (load(light_path) as Texture2D).get_image()
		for i in 2:
			out.append(ImageTexture.create_from_image(lt.get_region(Rect2i(i * w, 0, w, h))))
		out.append(ImageTexture.create_from_image(_dim(lt.get_region(Rect2i(0, 0, w, h)))))
		return out
	var sheet := (art["texture"] as Texture2D).get_image()
	if sheet.is_compressed():
		sheet.decompress()
	var top := sheet.get_region(Rect2i((int(art["frames"]) - 1) * w, 0, w, h))
	var swapped := top.duplicate() as Image
	for y in h:
		for x in w:
			var c := top.get_pixel(x, y)
			if c.a > 0.5 and c.r > c.b + 0.2:
				swapped.set_pixel(x, y, GBAPalette.SIREN_BLUE)
			elif c.a > 0.5 and c.b > c.r + 0.2:
				swapped.set_pixel(x, y, GBAPalette.SIREN_RED)
	out.append(ImageTexture.create_from_image(top))
	out.append(ImageTexture.create_from_image(swapped))
	out.append(ImageTexture.create_from_image(_dim(top)))
	return out


static func _dim(img: Image) -> Image:
	var d := img.duplicate() as Image
	for y in d.get_height():
		for x in d.get_width():
			var c := d.get_pixel(x, y)
			if c.a > 0.5 and absf(c.r - c.b) > 0.2:
				d.set_pixel(x, y, GBAPalette.SIREN_RED_DIM if c.r > c.b else GBAPalette.SIREN_BLUE_DIM)
	return d


static func get_road_tileset() -> Texture2D:
	## The art team's 6x4 road tileset (see assets/tiles/road_tileset_index.md) or null.
	if not enabled:
		return null
	var entry := manifest_entry("road_tileset")
	var path := String(entry.get("path", "res://assets/tiles/road_tileset.png"))
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


static func get_player_sprite() -> Dictionary:
	## {"texture", "hframes"} for the 16x16 top-down player walk sheet, or {}.
	return get_character_sprite("player")


static func get_character_sprite(character_id: String) -> Dictionary:
	## {"texture", "hframes", "fps"} for a 16x16 x4 top-down walk sheet (jason / lucia /
	## lucia_prison / player), or {} -> procedural placeholder.
	if not enabled or not CHARACTER_SHEETS.has(character_id):
		return {}
	var entry := manifest_entry(CHARACTER_SHEETS[character_id])
	var path := String(entry.get("path", ""))
	if path != "" and ResourceLoader.exists(path):
		var fps := 8.0
		var anims: Dictionary = entry.get("animations", {})
		if anims.has("walk"):
			fps = float((anims["walk"] as Dictionary).get("fps", 8))
		return {"texture": load(path), "hframes": int(entry.get("hframes", 4)), "fps": fps}
	return {}


static func get_portrait(character_id: String) -> Texture2D:
	## 48x48 dialogue portrait (gta6/02 §4) or null.
	if not enabled or not PORTRAITS.has(character_id):
		return null
	var key := "portrait:" + character_id
	if _cache.has(key):
		return _cache[key]
	var entry := manifest_entry(PORTRAITS[character_id])
	var path := String(entry.get("path", ""))
	var tex: Texture2D = null
	if path != "" and ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_cache[key] = tex
	return tex


static func get_vice_tileset() -> Texture2D:
	## Vice Beach 8x3 tileset (assets/tiles/vice_beach_tileset_index.md) or null.
	if not enabled:
		return null
	var path := String(manifest_entry("vice_beach_tileset").get("path", "res://assets/tiles/vice_beach_tileset.png"))
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


static func recolored(art: Dictionary, variant: String) -> Dictionary:
	## Runtime colour variants of an art strip (keeps the art's shading): "black" maps the
	## red body ramp of the muscle car to ink / night / slate / asphalt (gta6/03 §3 M4 black
	## Schafter stand-in), "corrupt" darkens the white panels of a cruiser (M8 Méndez task
	## force). Pixels stay on the 32 colour base palette.
	if art.is_empty():
		return art
	var key := "recolor:%s:%s" % [art["source"], variant]
	if _cache.has(key):
		return _cache[key]
	var img := (art["texture"] as Texture2D).get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var ramp: Array[Color] = [GBAPalette.INK, GBAPalette.NIGHT, GBAPalette.SLATE, GBAPalette.ASPHALT, GBAPalette.ASPHALT_L]
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a < 0.5:
				continue
			var lum := c.r * 0.3 + c.g * 0.59 + c.b * 0.11
			var hit := false
			if variant == "black":
				hit = c.r > c.g + 0.15 and c.r > c.b + 0.1
			elif variant == "corrupt":
				hit = lum > 0.75 and absf(c.r - c.b) < 0.15
			if hit:
				img.set_pixel(x, y, ramp[clampi(int(lum * ramp.size()), 0, ramp.size() - 1)])
	var out := art.duplicate()
	out["texture"] = ImageTexture.create_from_image(img)
	_cache[key] = out
	return out

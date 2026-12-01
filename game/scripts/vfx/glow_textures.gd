class_name GlowTextures
extends RefCounted
## ADD glow textures for the P1 night pack (gta6/05 V2/V3, manifest 1.3.0 set "p1_night").
## Official art is loaded from the same-name resources first:
##   res://assets/vfx/night/<id>.png          headlight_cone, taillight_glow, siren_glow_red /
##                                            _blue / _sheet, streetlight_glow, window_warm_glow
##   res://assets/buildings/glow/<art>_glow.png  per building art id (art_deco_pink, ...)
## Missing files fall back to small procedural images in palette colours (same sizes / pivots),
## so a new art drop is picked up automatically without code changes.

const NIGHT_DIR := "res://assets/vfx/night/"
const BUILDING_DIR := "res://assets/buildings/glow/"
const IDS: Array[String] = ["headlight_cone", "taillight_glow", "siren_glow_red", "siren_glow_blue",
	"siren_glow_sheet", "streetlight_glow", "window_warm_glow"]
static var _cache: Dictionary = {}
## id -> "art" | "procedural" (tests / README)
static var sources: Dictionary = {}
static var _material: CanvasItemMaterial


static func add_material() -> CanvasItemMaterial:
	## Shared BLEND_MODE_ADD + LIGHT_MODE_UNSHADED material (never Light2D).
	if _material == null:
		_material = CanvasItemMaterial.new()
		_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _material


static func get_texture(id: String) -> Texture2D:
	if _cache.has(id):
		return _cache[id]
	var path := NIGHT_DIR + id + ".png"
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	sources[id] = "art" if tex else "procedural"
	if tex == null:
		tex = ImageTexture.create_from_image(_procedural(id))
	_cache[id] = tex
	return tex


static func building_glow(art_id: String) -> Texture2D:
	## Same-size neon overlay for a building art strip ("" art id / missing file -> null).
	if art_id == "":
		return null
	var key := "bld:" + art_id
	if _cache.has(key):
		return _cache[key]
	var path := BUILDING_DIR + art_id + "_glow.png"
	var tex: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_cache[key] = tex
	return tex


static func building_glow_layer(art_id: String) -> int:
	## Manifest `layer_index` of the overlay (stack layer it sits on), default 12.
	var e := ArtLibrary.manifest_entry(art_id + "_glow")
	return int(e.get("layer_index", 12))


static func clear() -> void:
	_cache.clear()
	sources.clear()


# ---------------------------------------------------------------- procedural fallbacks
static func _radial(size: int, inner: Color, outer: Color) -> Image:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := Vector2(size, size) * 0.5
	for y in size:
		for x in size:
			var d := (Vector2(x, y) + Vector2(0.5, 0.5)).distance_to(c) / (size * 0.5)
			if d >= 1.0:
				continue
			var k := floorf((1.0 - d) * 6.0) / 6.0     # stepped falloff (pixel look)
			var col := outer.lerp(inner, k)
			img.set_pixel(x, y, Color(col, k * 0.9))
	return img


static func _cone() -> Image:
	## 64x32, light source at (2, 16) pointing +X, ~16.5 deg half angle.
	var img := Image.create(64, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in range(2, 64):
			var dx := float(x - 2)
			var dy := absf(float(y) + 0.5 - 16.0)
			var half := 2.0 + dx * 0.29
			if dy > half:
				continue
			var along := 1.0 - dx / 62.0
			var across := 1.0 - dy / half
			var k := floorf(clampf(along * (0.55 + 0.45 * across), 0.0, 1.0) * 6.0) / 6.0
			if k <= 0.0:
				continue
			var col := GBAPalette.SAND.lerp(GBAPalette.SAND_L, k)
			img.set_pixel(x, y, Color(col, k * 0.75))
	return img


static func _procedural(id: String) -> Image:
	match id:
		"headlight_cone":
			return _cone()
		"taillight_glow":
			return _radial(16, GBAPalette.SALMON, GBAPalette.MAROON)
		"siren_glow_red":
			return _radial(32, GBAPalette.PINK_L, GBAPalette.MAGENTA_D)
		"siren_glow_blue":
			return _radial(32, GBAPalette.ICE, GBAPalette.BLUE)
		"siren_glow_sheet":
			var sheet := Image.create(64, 32, false, Image.FORMAT_RGBA8)
			sheet.blit_rect(_radial(32, GBAPalette.PINK_L, GBAPalette.MAGENTA_D), Rect2i(0, 0, 32, 32), Vector2i(0, 0))
			sheet.blit_rect(_radial(32, GBAPalette.ICE, GBAPalette.BLUE), Rect2i(0, 0, 32, 32), Vector2i(32, 0))
			return sheet
		"streetlight_glow":
			return _radial(48, GBAPalette.SAND_L, GBAPalette.OCHRE)
		"window_warm_glow":
			return _radial(16, GBAPalette.SAND_L, GBAPalette.ORANGE)
	return _radial(16, GBAPalette.WHITE, GBAPalette.SILVER)

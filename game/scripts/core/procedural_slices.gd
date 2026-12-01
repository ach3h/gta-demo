class_name ProceduralSlices
extends RefCounted
## Procedural pixel-art slice generator (GBA 32-colour palette placeholders).
##
## Every function returns an Array[Texture2D] ordered bottom -> top, art facing +X,
## sized and layered like the art spec (docs/design/02 §2.1, 05 §A2-A5), so a final
## PNG strip from GTA-美术 can replace it 1:1 (ArtLibrary does that automatically).
## Results are cached; instances share textures.

const P := preload("res://scripts/core/gba_palette.gd")

## Vehicle slice specs from docs/design/02 §2.1 (frame L x W, logical layers).
const VEHICLE_SPECS := {
	"compact": {"size": Vector2i(28, 14), "plan": ["chassis", "lower", "body", "body", "deck", "glass", "glass", "roof"]},
	"taxi": {"size": Vector2i(32, 16), "plan": ["chassis", "lower", "lower", "body", "body", "deck", "glass", "glass", "roof", "sign"]},
	"muscle": {"size": Vector2i(32, 16), "plan": ["chassis", "lower", "lower", "body", "body", "deck", "glass", "roof", "roof_top"]},
	"cruiser": {"size": Vector2i(32, 16), "plan": ["chassis", "lower", "lower", "body", "body", "body", "deck", "glass", "glass", "roof", "lightbar"]},
	"van": {"size": Vector2i(36, 18), "plan": ["chassis", "lower", "lower", "body", "body", "body", "cargo_glass", "cargo_glass", "cargo_glass", "cargo_cab", "cargo", "cargo", "cargo", "cargo_roof"]},
	# GTA 6 special vehicles (gta6/03 §8 + §9): bus 48x20 x16, swat_van 36x18 x14 (= van re-skin),
	# armored / ambulance / catering = van re-skins (G4, 04 §2.4).
	"bus": {"size": Vector2i(48, 20), "plan": ["chassis", "lower", "lower", "body", "body", "body", "bus_glass", "bus_glass", "bus_glass", "bus_glass", "body", "body", "body", "deck", "bus_roof", "bus_roof_top"]},
	"swat_van": {"size": Vector2i(36, 18), "plan": ["chassis", "lower", "lower", "body", "body", "body", "cargo_glass", "cargo_glass", "cargo_glass", "cargo_cab", "cargo", "cargo", "cargo", "cargo_roof"]},
	"armored": {"size": Vector2i(36, 18), "plan": ["chassis", "lower", "lower", "body", "body", "body", "cargo_glass", "cargo_glass", "cargo_cab", "cargo", "cargo", "cargo", "cargo", "cargo_roof"]},
	"ambulance": {"size": Vector2i(36, 18), "plan": ["chassis", "lower", "lower", "body", "body", "body", "cargo_glass", "cargo_glass", "cargo_glass", "cargo_cab", "cargo", "cargo", "cargo_cross", "cargo_roof"]},
	"catering": {"size": Vector2i(36, 18), "plan": ["chassis", "lower", "lower", "body", "body", "body", "cargo_glass", "cargo_glass", "cargo_glass", "cargo_cab", "cargo", "cargo_stripe", "cargo", "cargo_roof"]},
}
const DEFAULT_COLORS := {
	"bus": P.ORANGE, "swat_van": P.INK, "armored": P.STEEL, "ambulance": P.WHITE, "catering": P.SILVER,
	"compact": P.SILVER, "taxi": P.YELLOW, "muscle": P.RED, "cruiser": P.NAVY, "van": P.SILVER,
}
## Index of the light-bar layer of the procedural cruiser.
const POLICE_LIGHTBAR_LAYER := 10
const PED_SIZE := Vector2i(8, 8)
const PED_LEG_LAYERS: Array[int] = [0, 1]

## Prop specs (docs/design/01 §3.5.2 prop_id, sizes from 05 §A5).
const PROP_SPECS := {
	"lamp": {"size": Vector2i(8, 8), "layers": 20, "radius": 1.5},
	"barrel_red": {"size": Vector2i(12, 12), "layers": 12, "radius": 5.0},
	"gas_pump": {"size": Vector2i(12, 8), "layers": 14},
	"container": {"size": Vector2i(48, 16), "layers": 18},
	"barrier_concrete": {"size": Vector2i(32, 16), "layers": 10},
	"dumpster": {"size": Vector2i(28, 14), "layers": 12},
	"phonebooth": {"size": Vector2i(12, 12), "layers": 20},
	"fountain": {"size": Vector2i(64, 64), "layers": 12, "radius": 30.0},
	"fence_seg": {"size": Vector2i(16, 4), "layers": 14},
	"hydrant": {"size": Vector2i(6, 6), "layers": 6, "radius": 2.5},
	"bollard": {"size": Vector2i(6, 6), "layers": 8, "radius": 2.5},
	"crate": {"size": Vector2i(12, 12), "layers": 10},
	"palm": {"size": Vector2i(32, 32), "layers": 24, "radius": 2.5},
	"tree": {"size": Vector2i(16, 16), "layers": 12, "radius": 2.5},
	"bin": {"size": Vector2i(8, 8), "layers": 5},
	# GTA 6 Vice City props (gta6/01 §6.4, 03 §2)
	"cell_tower": {"size": Vector2i(32, 32), "layers": 32, "radius": 6.0},
	"container_scoop": {"size": Vector2i(48, 16), "layers": 18},
	"container_open": {"size": Vector2i(48, 16), "layers": 18},
	"beach_umbrella": {"size": Vector2i(16, 16), "layers": 12, "radius": 1.5},
	"lifeguard_tower": {"size": Vector2i(16, 16), "layers": 18},
	"traffic_cone": {"size": Vector2i(6, 6), "layers": 6, "radius": 2.0},
}

static var _cache: Dictionary = {}


# =============================================================== helpers
static func _img(size: Vector2i) -> Image:
	return Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)


static func _rect(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	var r := Rect2i(x, y, w, h).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	if r.size.x > 0 and r.size.y > 0:
		img.fill_rect(r, c)


static func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)


static func _outline_rect(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	_rect(img, x, y, w, 1, c)
	_rect(img, x, y + h - 1, w, 1, c)
	_rect(img, x, y, 1, h, c)
	_rect(img, x + w - 1, y, 1, h, c)


static func _disc(img: Image, cx: float, cy: float, r: float, c: Color) -> void:
	for y in img.get_height():
		for x in img.get_width():
			if Vector2(x + 0.5 - cx, y + 0.5 - cy).length() <= r:
				img.set_pixel(x, y, c)


static func _ring(img: Image, cx: float, cy: float, r: float, c: Color) -> void:
	for y in img.get_height():
		for x in img.get_width():
			var d := Vector2(x + 0.5 - cx, y + 0.5 - cy).length()
			if d <= r and d > r - 1.5:
				img.set_pixel(x, y, c)


static func _tex(img: Image) -> Texture2D:
	return ImageTexture.create_from_image(img)


static func _cached(key: String, builder: Callable) -> Array[Texture2D]:
	if not _cache.has(key):
		_cache[key] = builder.call()
	var out: Array[Texture2D] = []
	out.assign(_cache[key])
	return out


static func clear_cache() -> void:
	_cache.clear()


static func half(v: int) -> int:
	return v >> 1


# =============================================================== vehicles
static func normalize_vehicle_id(id: String) -> String:
	## Accepts design ids (compact/taxi/muscle/cruiser/van) and legacy aliases.
	match id:
		"sports", "sports_car": return "muscle"
		"sedan": return "compact"
		"police", "police_cruiser": return "cruiser"
	return id if VEHICLE_SPECS.has(id) else "compact"


static func vehicle_size(id: String) -> Vector2i:
	return VEHICLE_SPECS[normalize_vehicle_id(id)]["size"]


static func car(id: String, body: Color = Color(0, 0, 0, 0)) -> Array[Texture2D]:
	id = normalize_vehicle_id(id)
	if body.a == 0.0:
		body = DEFAULT_COLORS[id]
	return _cached("car:%s:%s" % [id, body.to_html()], func() -> Array: return _build_car(id, body))


static func _build_car(id: String, body: Color) -> Array:
	var spec: Dictionary = VEHICLE_SPECS[id]
	var size: Vector2i = spec["size"]
	var L := size.x
	var W := size.y
	var dark := P.shade(body, -0.35)
	var light := P.shade(body, 0.3)
	var cab_x := int(L * 0.3)
	var cab_w := int(L * 0.42)
	if id == "muscle":
		cab_x = int(L * 0.25)
		cab_w = int(L * 0.36)
	var cargo_end := int(L * 0.68)
	var out: Array = []
	for kind: String in spec["plan"]:
		var img := _img(size)
		match kind:
			"chassis":
				_rect(img, 2, 1, L - 4, W - 2, P.INK)
				for wx in [3, L - 10]:
					_rect(img, wx, 0, 7, 2, P.TIRE)
					_rect(img, wx, W - 2, 7, 2, P.TIRE)
			"lower":
				_rect(img, 1, 1, L - 2, W - 2, dark)
				for wx in [3, L - 10]:
					_rect(img, wx, 0, 7, 1, P.TIRE)
					_rect(img, wx, W - 1, 7, 1, P.TIRE)
					_rect(img, wx + 2, 1, 3, 1, P.CONCRETE)
					_rect(img, wx + 2, W - 2, 3, 1, P.CONCRETE)
			"body":
				_rect(img, 0, 1, L, W - 2, body)
				_outline_rect(img, 0, 1, L, W - 2, dark)
				if id == "cruiser":
					_rect(img, cab_x - 2, 1, cab_w + 4, W - 2, P.WHITE)
				_car_lights(img, L, W)
			"deck":
				_rect(img, 0, 1, L, W - 2, body)
				_rect(img, 1, 2, L - 2, 1, light)
				if id == "cruiser":
					_rect(img, cab_x - 2, 1, cab_w + 4, W - 2, P.WHITE)
				if id == "muscle":
					_rect(img, 0, half(W) - 2, L, 1, P.WHITE)
					_rect(img, 0, half(W) + 1, L, 1, P.WHITE)
					_rect(img, L - 9, half(W) - 1, 4, 2, P.INK)     # hood scoop
				if id == "taxi":
					_rect(img, cab_x - 1, 1, cab_w + 2, 1, P.INK)
					_rect(img, cab_x - 1, W - 2, cab_w + 2, 1, P.INK)
				_car_lights(img, L, W)
			"glass":
				_rect(img, cab_x, 2, cab_w, W - 4, P.GLASS)
				_rect(img, cab_x + cab_w - 2, 2, 2, W - 4, P.GLASS_LIGHT)
				_rect(img, cab_x + half(cab_w), 2, 1, W - 4, P.WHITE if id == "cruiser" else body)
				_rect(img, cab_x + 1, 3, cab_w - 3, W - 6, P.shade(P.GLASS, -0.3))
				if id == "muscle":   # spoiler struts
					_rect(img, 1, 3, 1, 1, P.INK)
					_rect(img, 1, W - 4, 1, 1, P.INK)
			"roof":
				var roof_col := P.WHITE if id == "cruiser" else body
				_rect(img, cab_x + 1, 3, cab_w - 3, W - 6, roof_col)
				_rect(img, cab_x + 1, 3, cab_w - 3, 1, P.shade(roof_col, 0.3))
				if id == "muscle":   # rear wing
					_rect(img, 0, 1, 3, W - 2, dark)
					_rect(img, 0, 1, 3, 1, light)
			"roof_top":
				_rect(img, cab_x + 2, 4, cab_w - 5, W - 8, light)
			"sign":
				_rect(img, cab_x + half(cab_w) - 2, 4, 4, W - 8, P.YELLOW)
				_outline_rect(img, cab_x + half(cab_w) - 2, 4, 4, W - 8, P.INK)
			"lightbar":
				img = _lightbar_image(size, true, false)
			"cargo_glass":
				_rect(img, 0, 1, cargo_end, W - 2, body)
				_outline_rect(img, 0, 1, cargo_end, W - 2, dark)
				_rect(img, cargo_end + 1, 2, L - cargo_end - 2, W - 4, P.GLASS)
				_rect(img, L - 3, 2, 2, W - 4, P.GLASS_LIGHT)
			"cargo_cab":
				_rect(img, 0, 1, cargo_end, W - 2, body)
				_outline_rect(img, 0, 1, cargo_end, W - 2, dark)
				_rect(img, cargo_end, 2, L - cargo_end - 2, W - 4, body)
			"cargo":
				_rect(img, 0, 1, cargo_end, W - 2, body)
				_outline_rect(img, 0, 1, cargo_end, W - 2, dark)
			"cargo_roof":
				_rect(img, 0, 1, cargo_end, W - 2, light)
				_outline_rect(img, 0, 1, cargo_end, W - 2, body)
				for rx in range(3, cargo_end - 2, 5):
					_rect(img, rx, 2, 1, W - 4, body)
				if id == "swat_van" or id == "armored":
					_rect(img, 2, half(W) - 1, cargo_end - 4, 2, P.SLATE)
				if id == "ambulance":
					_rect(img, cargo_end - 6, 2, 2, W - 4, P.RED_L)
			"cargo_cross":
				_rect(img, 0, 1, cargo_end, W - 2, body)
				_outline_rect(img, 0, 1, cargo_end, W - 2, dark)
				_rect(img, half(cargo_end) - 1, 3, 2, W - 6, P.RED_L)
				_rect(img, half(cargo_end) - 4, half(W) - 1, 8, 2, P.RED_L)
			"cargo_stripe":
				_rect(img, 0, 1, cargo_end, W - 2, body)
				_rect(img, 0, 1, cargo_end, 2, P.YELLOW)
				_rect(img, 0, W - 3, cargo_end, 2, P.YELLOW)
			"bus_glass":
				_rect(img, 0, 1, L, W - 2, body)
				_outline_rect(img, 0, 1, L, W - 2, dark)
				for wx in range(3, L - 6, 6):
					_rect(img, wx, 1, 4, 1, P.GLASS)
					_rect(img, wx, W - 2, 4, 1, P.GLASS)
				_rect(img, L - 4, 2, 3, W - 4, P.GLASS_LIGHT)
			"bus_roof":
				_rect(img, 1, 2, L - 2, W - 4, light)
				_outline_rect(img, 1, 2, L - 2, W - 4, body)
			"bus_roof_top":
				_rect(img, 6, 5, 8, W - 10, P.SILVER)
				_rect(img, L - 18, 5, 8, W - 10, P.SILVER)
		out.append(_tex(img))
	return out


static func _car_lights(img: Image, L: int, W: int) -> void:
	_rect(img, L - 1, 2, 1, 2, P.HEADLIGHT)
	_rect(img, L - 1, W - 4, 1, 2, P.HEADLIGHT)
	_rect(img, 0, 2, 1, 2, P.TAILLIGHT)
	_rect(img, 0, W - 4, 1, 2, P.TAILLIGHT)


static func _lightbar_image(size: Vector2i, red_on: bool, blue_on: bool) -> Image:
	var img := _img(size)
	var x := half(size.x) - 2
	var h := half(size.y - 6)
	_rect(img, x, 3, 3, size.y - 6, P.INK)
	_rect(img, x, 3, 3, h, P.SIREN_RED if red_on else P.SIREN_RED_DIM)
	_rect(img, x, size.y - 3 - h, 3, h, P.SIREN_BLUE if blue_on else P.SIREN_BLUE_DIM)
	return img


static func police_lightbar_frames() -> Array[Texture2D]:
	## [red flash, blue flash, off] for POLICE_LIGHTBAR_LAYER of the procedural cruiser.
	var s: Vector2i = VEHICLE_SPECS["cruiser"]["size"]
	return _cached("lightbar", func() -> Array:
		return [_tex(_lightbar_image(s, true, false)), _tex(_lightbar_image(s, false, true)), _tex(_lightbar_image(s, false, false))])


# =============================================================== pedestrians
static func pedestrian(shirt: Color, pants: Color = P.NAVY) -> Array[Texture2D]:
	return _cached("ped:%s:%s" % [shirt.to_html(), pants.to_html()], func() -> Array:
		var layers: Array = []
		var legs := _ped_legs(pants, 0)
		layers.append(legs)
		layers.append(legs)
		for i in 2:
			var torso := _img(PED_SIZE)
			_rect(torso, 2, 1, 4, 6, shirt if i == 1 else P.shade(shirt, -0.25))
			_rect(torso, 3, 0, 2, 1, P.SKIN)
			_rect(torso, 3, 7, 2, 1, P.SKIN)
			layers.append(_tex(torso))
		var shoulders := _img(PED_SIZE)
		_rect(shoulders, 2, 1, 4, 6, P.shade(shirt, 0.15))
		layers.append(_tex(shoulders))
		var head := _img(PED_SIZE)
		_rect(head, 2, 2, 4, 4, P.SKIN)
		_rect(head, 5, 3, 1, 2, P.TAN)
		layers.append(_tex(head))
		var hair := _img(PED_SIZE)
		_rect(hair, 2, 2, 3, 4, P.HAIR)
		layers.append(_tex(hair))
		return layers)


static func _ped_legs(pants: Color, frame: int) -> Texture2D:
	var img := _img(PED_SIZE)
	var a := 3
	var b := 3
	if frame == 1:
		a = 5
		b = 1
	elif frame == 2:
		a = 1
		b = 5
	_rect(img, a, 2, 2, 2, pants)
	_rect(img, b, 4, 2, 2, pants)
	_px(img, a + 1, 2, P.INK)
	_px(img, b + 1, 5, P.INK)
	return _tex(img)


static func pedestrian_leg_frames(pants: Color = P.NAVY) -> Array[Texture2D]:
	## [neutral, step A, step B] for PED_LEG_LAYERS.
	return _cached("pedlegs:" + pants.to_html(), func() -> Array:
		return [_ped_legs(pants, 0), _ped_legs(pants, 1), _ped_legs(pants, 2)])


static func player_character() -> Array[Texture2D]:
	return pedestrian(P.WHITE, P.BLUE)


# =============================================================== buildings
static func building(footprint: Vector2i, layers: int, wall: Color, roof_style: int = 0) -> Array[Texture2D]:
	## Block building with exactly `layers` logical layers (design cap 40, 1 px each).
	## roof_style: 0 flat + AC units, 1 helipad, 2 roof garden, 3 canopy (pillars + roof, overhead).
	layers = clampi(layers, 6, 40)
	var key := "bld:%d:%d:%d:%s:%d" % [footprint.x, footprint.y, layers, wall.to_html(), roof_style]
	return _cached(key, func() -> Array: return _build_building(footprint, layers, wall, roof_style))


static func _build_building(fp: Vector2i, layers: int, wall: Color, roof_style: int) -> Array:
	if roof_style == 3:
		return _build_canopy(fp, layers, wall)
	var wall_dark := P.shade(wall, -0.3)
	var base := _img(fp)
	base.fill(wall_dark)
	_outline_rect(base, 0, 0, fp.x, fp.y, P.INK)
	var plain := _img(fp)
	plain.fill(wall)
	_outline_rect(plain, 0, 0, fp.x, fp.y, wall_dark)
	var windows := _img(fp)
	windows.fill(wall)
	var glass := P.GLASS_LIGHT if wall.get_luminance() < 0.45 else P.GLASS
	for x in range(2, fp.x - 2, 6):
		_rect(windows, x, 0, 3, 1, glass)
		_rect(windows, x, fp.y - 1, 3, 1, glass)
	for y in range(2, fp.y - 2, 6):
		_rect(windows, 0, y, 1, 3, glass)
		_rect(windows, fp.x - 1, y, 1, 3, glass)
	var ledge := _img(fp)
	ledge.fill(P.shade(wall, 0.25))
	var t_base := _tex(base)
	var t_plain := _tex(plain)
	var t_win := _tex(windows)
	var t_ledge := _tex(ledge)
	# roof slab, parapet and roof details
	var roof := _img(fp)
	roof.fill(P.shade(wall, -0.15))
	_rect(roof, 2, 2, fp.x - 4, fp.y - 4, P.ASPHALT_L)
	_outline_rect(roof, 0, 0, fp.x, fp.y, P.shade(wall, 0.3))
	match roof_style:
		1:
			var r := mini(fp.x, fp.y) * 0.32
			_disc(roof, fp.x * 0.5, fp.y * 0.5, r, P.ASPHALT)
			_ring(roof, fp.x * 0.5, fp.y * 0.5, r, P.YELLOW)
			_rect(roof, half(fp.x) - 3, half(fp.y) - 4, 2, 8, P.YELLOW)
			_rect(roof, half(fp.x) + 1, half(fp.y) - 4, 2, 8, P.YELLOW)
			_rect(roof, half(fp.x) - 1, half(fp.y) - 1, 2, 2, P.YELLOW)
		2:
			_rect(roof, 3, 3, fp.x - 6, fp.y - 6, P.GREEN)
			_rect(roof, 5, 5, fp.x - 10, fp.y - 10, P.GRASS)
	var parapet := _img(fp)
	_outline_rect(parapet, 0, 0, fp.x, fp.y, P.shade(wall, 0.35))
	var details := _img(fp)
	var details_top := _img(fp)
	var ac := Vector2i(maxi(4, int(fp.x / 6.0)), maxi(4, int(fp.y / 6.0)))
	_rect(details, 4, 4, ac.x, ac.y, P.METAL)
	_rect(details_top, 4, 4, ac.x, ac.y, P.SILVER)
	_rect(details_top, 5, 5, ac.x - 2, ac.y - 2, P.METAL_DARK)
	if roof_style != 1:
		_rect(details, fp.x - 4 - ac.x * 2, fp.y - 4 - ac.y, ac.x * 2, ac.y, P.shade(wall, -0.2))
		_rect(details_top, fp.x - 4 - ac.x * 2, fp.y - 4 - ac.y, ac.x * 2, ac.y, P.shade(wall, 0.15))
	var t_roof := _tex(roof)
	var t_parapet := _tex(parapet)
	var t_det := _tex(details)
	var t_det_top := _tex(details_top)
	var out: Array = [t_base, t_base]
	var body_layers := layers - 2 - 4
	for i in body_layers:
		match i % 4:
			0: out.append(t_plain)
			1, 2: out.append(t_win)
			_: out.append(t_ledge)
	out.append(t_roof)
	out.append(t_parapet)
	out.append(t_det)
	out.append(t_det_top)
	return out


static func _build_canopy(fp: Vector2i, layers: int, roof_col: Color) -> Array:
	## Gas station canopy: 4 pillars for 2/3 of the height, then the roof (overhead).
	var pillars := _img(fp)
	for c in [Vector2i(3, 3), Vector2i(fp.x - 6, 3), Vector2i(3, fp.y - 6), Vector2i(fp.x - 6, fp.y - 6)]:
		_rect(pillars, c.x, c.y, 3, 3, P.SILVER)
	var roof := _img(fp)
	roof.fill(roof_col)
	_outline_rect(roof, 0, 0, fp.x, fp.y, P.WHITE)
	var top := _img(fp)
	top.fill(P.shade(roof_col, 0.2))
	_rect(top, 2, half(fp.y) - 2, fp.x - 4, 4, P.WHITE)
	var t_p := _tex(pillars)
	var out: Array = []
	var pillar_layers := int(layers * 0.66)
	for i in pillar_layers:
		out.append(t_p)
	for i in layers - pillar_layers - 1:
		out.append(_tex(roof))
	out.append(_tex(top))
	return out


# =============================================================== props
static func prop(prop_id: String) -> Array[Texture2D]:
	if not PROP_SPECS.has(prop_id):
		prop_id = "bin"
	return _cached("prop:" + prop_id, func() -> Array: return _build_prop(prop_id))


static func prop_size(prop_id: String) -> Vector2i:
	return PROP_SPECS.get(prop_id, PROP_SPECS["bin"])["size"]


static func _box_layers(size: Vector2i, layers: int, side: Color, top: Color, inset: int = 0) -> Array:
	var body := _img(size)
	_rect(body, inset, inset, size.x - inset * 2, size.y - inset * 2, side)
	_outline_rect(body, inset, inset, size.x - inset * 2, size.y - inset * 2, P.shade(side, -0.3))
	var cap := _img(size)
	_rect(cap, inset, inset, size.x - inset * 2, size.y - inset * 2, top)
	_outline_rect(cap, inset, inset, size.x - inset * 2, size.y - inset * 2, P.shade(top, 0.2))
	var tb := _tex(body)
	var out: Array = []
	for i in layers - 1:
		out.append(tb)
	out.append(_tex(cap))
	return out


static func _build_prop(id: String) -> Array:
	var spec: Dictionary = PROP_SPECS[id]
	var s: Vector2i = spec["size"]
	var n: int = spec["layers"]
	match id:
		"tree", "palm":
			var out: Array = []
			var trunk := _img(s)
			_rect(trunk, half(s.x) - 1, half(s.y) - 1, 2, 2, P.TRUNK)
			var trunk_layers := int(n * (0.6 if id == "palm" else 0.35))
			for i in trunk_layers:
				out.append(_tex(trunk))
			var rest := n - trunk_layers
			for i in rest:
				var leaf := _img(s)
				var t := float(i) / float(maxi(1, rest - 1))
				var r := half(s.x) * (0.55 + 0.45 * sin(t * PI)) - 0.5
				if id == "palm":
					for a in 6:
						var dir := Vector2.RIGHT.rotated(a * TAU / 6.0 + i * 0.2)
						for k in int(r):
							_px(leaf, int(half(s.x) + dir.x * k), int(half(s.y) + dir.y * k + (k * k) * 0.02 * i), P.LEAF if k < r * 0.6 else P.LEAF_LIGHT)
				else:
					_disc(leaf, s.x * 0.5, s.y * 0.5, r, P.LEAF if t < 0.6 else P.LEAF_LIGHT)
					if t > 0.4:
						_disc(leaf, s.x * 0.4, s.y * 0.4, r * 0.35, P.LIME)
				out.append(_tex(leaf))
			return out
		"lamp":
			var out: Array = []
			var base := _img(s)
			_rect(base, 1, 2, 4, 4, P.METAL_DARK)
			out.append(_tex(base))
			var pole := _img(s)
			_rect(pole, 2, 3, 2, 2, P.METAL_DARK)
			for i in n - 3:
				out.append(_tex(pole))
			var arm := _img(s)
			_rect(arm, 2, 3, 6, 2, P.METAL)
			out.append(_tex(arm))
			var head := _img(s)
			_rect(head, 5, 2, 3, 4, P.METAL)
			_rect(head, 6, 3, 2, 2, P.YELLOW)
			out.append(_tex(head))
			return out
		"barrel_red", "hydrant", "bollard":
			var out: Array = []
			var col := P.RED if id != "bollard" else P.OCHRE
			for i in n:
				var img := _img(s)
				_disc(img, s.x * 0.5, s.y * 0.5, s.x * 0.5 - 0.5, P.shade(col, 0.2) if i == n - 1 else col)
				if id == "barrel_red" and (i == int(n * 0.3) or i == int(n * 0.7)):
					_disc(img, s.x * 0.5, s.y * 0.5, s.x * 0.5 - 0.5, P.YELLOW)
				if i == n - 1:
					_disc(img, s.x * 0.5, s.y * 0.5, s.x * 0.2, P.MAROON)
				out.append(_tex(img))
			return out
		"fountain":
			var out: Array = []
			var c := s.x * 0.5
			for i in n:
				var img := _img(s)
				if i < 4:
					_disc(img, c, c, c - 0.5, P.CONCRETE)
					_disc(img, c, c, c - 4.0, P.WATER if i == 3 else P.SILVER)
					if i == 3:
						_disc(img, c, c, c - 10.0, P.WATER_L)
				_disc(img, c, c, 5.0 - i * 0.25, P.SILVER if i < n - 2 else P.ICE)
				if i == n - 1:
					_disc(img, c, c, 3.0, P.CYAN)
				out.append(_tex(img))
			return out
		"fence_seg":
			var out: Array = []
			var post := _img(s)
			_rect(post, 0, 1, 2, 2, P.METAL_DARK)
			_rect(post, s.x - 2, 1, 2, 2, P.METAL_DARK)
			var mesh := post.duplicate() as Image
			for x in range(0, s.x, 2):
				_px(mesh, x, 2, P.SILVER)
			for i in n:
				out.append(_tex(mesh if i % 2 == 0 else post))
			return out
		"container":
			var out := _box_layers(s, n, P.BLUE, P.SKY)
			var ribs := _img(s)
			_rect(ribs, 0, 0, s.x, s.y, P.BLUE)
			for x in range(1, s.x, 3):
				_rect(ribs, x, 0, 1, 1, P.NAVY)
				_rect(ribs, x, s.y - 1, 1, 1, P.NAVY)
			for i in range(1, n - 1, 2):
				out[i] = _tex(ribs)
			return out
		"container_scoop", "container_open":
			var scoop := _box_layers(s, n, P.ORANGE, P.TAN)
			var top := _img(s)
			_rect(top, 0, 0, s.x, s.y, P.TAN)
			_outline_rect(top, 0, 0, s.x, s.y, P.BRICK)
			# Gullwing Freight logo (gta6/06): white gull-wing "V" mark on the roof
			var gx := half(s.x)
			var gy := half(s.y)
			for k in 7:
				var dy := int(k * 0.5)
				_rect(top, gx - 7 + k, gy - 3 + dy, 1, 2, P.WHITE)
				_rect(top, gx + 6 - k, gy - 3 + dy, 1, 2, P.WHITE)
			_rect(top, gx - 1, gy + 1, 2, 2, P.WHITE)
			scoop[n - 1] = _tex(top)
			if id == "container_open":
				var open_img := _img(s)
				_rect(open_img, 0, 0, s.x, s.y, P.ORANGE)
				_rect(open_img, 2, 2, s.x - 4, s.y - 4, P.INK)
				_outline_rect(open_img, 0, 0, s.x, s.y, P.BRICK)
				for i in range(1, n):
					scoop[i] = _tex(open_img)
			return scoop
		"cell_tower":
			var out: Array = []
			var base := _img(s)
			_rect(base, 2, 2, s.x - 4, s.y - 4, P.CONCRETE)
			_outline_rect(base, 2, 2, s.x - 4, s.y - 4, P.METAL_DARK)
			_rect(base, 4, 4, 6, 4, P.SILVER)
			out.append(_tex(base))
			for i in n - 2:
				var lattice := _img(s)
				var t := float(i) / float(n)
				var r := int(lerpf(10.0, 2.0, t))
				_outline_rect(lattice, half(s.x) - r, half(s.y) - r, r * 2, r * 2, P.RED_L if int(i / 3.0) % 2 == 0 else P.WHITE)
				if i % 3 == 0:
					for k in r * 2:
						_px(lattice, half(s.x) - r + k, half(s.y) - r + k, P.METAL_DARK)
				out.append(_tex(lattice))
			var light := _img(s)
			_rect(light, half(s.x) - 1, half(s.y) - 1, 2, 2, P.RED_L)
			out.append(_tex(light))
			return out
		"beach_umbrella":
			var out: Array = []
			var pole := _img(s)
			_rect(pole, half(s.x) - 1, half(s.y) - 1, 1, 1, P.WHITE)
			for i in n - 3:
				out.append(_tex(pole))
			for i in 3:
				var canopy := _img(s)
				_disc(canopy, s.x * 0.5, s.y * 0.5, s.x * 0.5 - 0.5 - i * 1.5, P.RED_L if i % 2 == 0 else P.WHITE)
				out.append(_tex(canopy))
			return out
		"lifeguard_tower":
			var out: Array = []
			var legs := _img(s)
			for c in [Vector2i(2, 2), Vector2i(s.x - 4, 2), Vector2i(2, s.y - 4), Vector2i(s.x - 4, s.y - 4)]:
				_rect(legs, c.x, c.y, 2, 2, P.BROWN)
			for i in n - 6:
				out.append(_tex(legs))
			var hut := _box_layers(Vector2i(s), 6, P.RED_L, P.WHITE, 2)
			out.append_array(hut)
			return out
		"traffic_cone":
			var out: Array = []
			for i in n:
				var img := _img(s)
				_disc(img, s.x * 0.5, s.y * 0.5, maxf(0.8, s.x * 0.5 - 0.5 - i * 0.4), P.WHITE if i == 3 else P.ORANGE)
				out.append(_tex(img))
			return out
		"gas_pump": return _box_layers(s, n, P.GREEN, P.WHITE, 1)
		"barrier_concrete": return _box_layers(s, n, P.CONCRETE, P.SILVER, 1)
		"dumpster": return _box_layers(s, n, P.GREEN, P.FOREST, 1)
		"phonebooth": return _box_layers(s, n, P.GLASS_LIGHT, P.RED, 1)
		"crate": return _box_layers(s, n, P.BRICK, P.TAN, 1)
	return _box_layers(s, n, P.GREEN, P.GRASS, 1)


# backwards-compatible helpers
static func tree() -> Array[Texture2D]:
	return prop("tree")


static func street_lamp() -> Array[Texture2D]:
	return prop("lamp")


static func hydrant() -> Array[Texture2D]:
	return prop("hydrant")


static func trash_bin() -> Array[Texture2D]:
	return prop("bin")


# =============================================================== ground tiles
## Procedural atlas column order (16x16 tiles, single row). Line tiles are edge
## aligned so even-width roads get a centred double yellow line.
enum Tile {
	GRASS, SIDEWALK, ASPHALT, YELLOW_BOTTOM, YELLOW_TOP, YELLOW_RIGHT, YELLOW_LEFT,
	CROSS_H, CROSS_V, SOLID, LOT, DASH_H, DASH_V, WATER, BARRIER, ALLEY, ROOF,
}
const TILE_COUNT := 17


static func tile_atlas(tile_size: int = 16, asphalt_base: Image = null) -> Texture2D:
	## asphalt_base: optional art asphalt tile so line tiles match the art tileset.
	var key := "atlas:%d:%s" % [tile_size, "art" if asphalt_base else "proc"]
	if not _cache.has(key):
		_cache[key] = [_tex(_build_atlas(tile_size, asphalt_base))]
	return _cache[key][0]


static func _build_atlas(t: int, asphalt_base: Image) -> Image:
	var img := Image.create(t * TILE_COUNT, t, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	var road_tiles := [Tile.ASPHALT, Tile.YELLOW_BOTTOM, Tile.YELLOW_TOP, Tile.YELLOW_RIGHT, Tile.YELLOW_LEFT, Tile.CROSS_H, Tile.CROSS_V, Tile.DASH_H, Tile.DASH_V]
	for i in TILE_COUNT:
		var ox := i * t
		var base: Color
		var speck: Color
		match i:
			Tile.GRASS:
				base = P.GRASS
				speck = P.GRASS_DARK
			Tile.SIDEWALK:
				base = P.SIDEWALK
				speck = P.SIDEWALK_DARK
			Tile.SOLID:
				base = P.SOLID
				speck = P.SLATE
			Tile.LOT:
				base = P.LOT
				speck = P.LOT_DARK
			Tile.WATER:
				base = P.WATER
				speck = P.WATER_L
			Tile.BARRIER:
				base = P.LOT
				speck = P.LOT_DARK
			Tile.ALLEY:
				base = P.ALLEY
				speck = P.BROWN
			Tile.ROOF:
				base = P.PLUM
				speck = P.NIGHT
			_:
				base = P.ASPHALT
				speck = P.ASPHALT_DARK
		if asphalt_base and road_tiles.has(i) and asphalt_base.get_width() == t:
			img.blit_rect(asphalt_base, Rect2i(0, 0, t, t), Vector2i(ox, 0))
		else:
			_rect(img, ox, 0, t, t, base)
			for n in t * 2:
				var c := speck
				if road_tiles.has(i) and rng.randf() < 0.4:
					c = P.ASPHALT_LIGHT
				_px(img, ox + rng.randi_range(0, t - 1), rng.randi_range(0, t - 1), c)
		match i:
			Tile.SIDEWALK:
				_rect(img, ox, t - 1, t, 1, P.SIDEWALK_DARK)
				_rect(img, ox + t - 1, 0, 1, t, P.SIDEWALK_DARK)
				_rect(img, ox, half(t), t, 1, P.SIDEWALK_DARK)
				_rect(img, ox + half(t), 0, 1, t, P.SIDEWALK_DARK)
			Tile.LOT:
				_rect(img, ox, 0, 1, t, P.WHITE)
			Tile.WATER:
				for y in range(2, t, 5):
					_rect(img, ox + (y % 3) * 3, y, 5, 1, P.WATER_L)
			Tile.BARRIER:
				_rect(img, ox, half(t) - 2, t, 4, P.BARRIER)
				_rect(img, ox, half(t) - 2, t, 1, P.YELLOW)
				for x in range(0, t, 4):
					_rect(img, ox + x, half(t) - 3, 2, 6, P.METAL_DARK)
			Tile.ROOF:
				_outline_rect(img, ox, 0, t, t, P.SLATE)
			Tile.YELLOW_BOTTOM:
				_rect(img, ox, t - 3, t, 1, P.LINE_YELLOW)
				_rect(img, ox, t - 1, t, 1, P.LINE_YELLOW)
			Tile.YELLOW_TOP:
				_rect(img, ox, 0, t, 1, P.LINE_YELLOW)
				_rect(img, ox, 2, t, 1, P.LINE_YELLOW)
			Tile.YELLOW_RIGHT:
				_rect(img, ox + t - 3, 0, 1, t, P.LINE_YELLOW)
				_rect(img, ox + t - 1, 0, 1, t, P.LINE_YELLOW)
			Tile.YELLOW_LEFT:
				_rect(img, ox, 0, 1, t, P.LINE_YELLOW)
				_rect(img, ox + 2, 0, 1, t, P.LINE_YELLOW)
			Tile.CROSS_H:
				for yy in range(1, t, 4):
					_rect(img, ox + 2, yy, t - 4, 2, P.LINE_WHITE)
			Tile.CROSS_V:
				for xx in range(1, t, 4):
					_rect(img, ox + xx, 2, 2, t - 4, P.LINE_WHITE)
			Tile.DASH_H:
				_rect(img, ox + 3, t - 1, half(t), 1, P.LINE_WHITE)
			Tile.DASH_V:
				_rect(img, ox + t - 1, 3, 1, half(t), P.LINE_WHITE)
	return img

class_name BuildingCatalog
extends RefCounted
## building_id -> footprint (tiles), logical layers, colour, roof style.
## Values from docs/design/05 §A4 (layers <= 40, 1 px per layer).

const P := preload("res://scripts/core/gba_palette.gd")

const SPECS := {
	"warehouse": {"tiles": Vector2i(8, 5), "layers": 32, "color": P.BRICK, "roof": 0},
	"police": {"tiles": Vector2i(8, 6), "layers": 40, "color": P.STEEL, "roof": 1},
	"spray": {"tiles": Vector2i(4, 3), "layers": 24, "color": P.VIOLET, "roof": 0},
	"gas_shop": {"tiles": Vector2i(3, 2), "layers": 20, "color": P.SILVER, "roof": 0},
	"gas_canopy": {"tiles": Vector2i(4, 3), "layers": 24, "color": P.GREEN, "roof": 3, "overhead": true},
	"clinic": {"tiles": Vector2i(4, 3), "layers": 32, "color": P.WHITE, "roof": 2},
	"safehouse": {"tiles": Vector2i(3, 3), "layers": 24, "color": P.BROWN, "roof": 0},
	"shop_a": {"tiles": Vector2i(3, 3), "layers": 24, "color": P.TAN, "roof": 0},
	"apt_a": {"tiles": Vector2i(4, 4), "layers": 40, "color": P.BRICK, "roof": 0},
	"apt_b": {"tiles": Vector2i(3, 4), "layers": 36, "color": P.CONCRETE, "roof": 2},
	"office_a": {"tiles": Vector2i(4, 4), "layers": 40, "color": P.STEEL, "roof": 1},
	"generic": {"tiles": Vector2i(4, 4), "layers": 28, "color": P.CONCRETE, "roof": 0},
	# --- GTA 6 Vice City (gta6/01 §4.1 + §6.4 building_id, footprints = landmark rectangles;
	#     art from manifest v1.1 where delivered, procedural placeholder otherwise)
	"raul_planning": {"tiles": Vector2i(6, 4), "layers": 28, "color": P.BRICK, "roof": 0},
	"jack_of_hearts": {"tiles": Vector2i(6, 5), "layers": 24, "color": P.VIOLET, "roof": 0},
	"sinfrontera_bank": {"tiles": Vector2i(8, 6), "layers": 40, "color": P.STEEL, "roof": 1},
	"y_hotel": {"tiles": Vector2i(5, 6), "layers": 40, "color": P.ICE, "roof": 2},
	"fleeca": {"tiles": Vector2i(4, 3), "layers": 20, "color": P.GREEN, "roof": 1},
	"rooftop_bar": {"tiles": Vector2i(5, 3), "layers": 24, "color": P.SALMON, "roof": 2},
	"storage": {"tiles": Vector2i(4, 3), "layers": 20, "color": P.ORANGE, "roof": 0},
	"venture_apts": {"tiles": Vector2i(5, 5), "layers": 36, "color": P.CONCRETE, "roof": 2},
	"auto_world": {"tiles": Vector2i(4, 4), "layers": 20, "color": P.CYAN, "roof": 1},
	"impound_booth": {"tiles": Vector2i(2, 1), "layers": 14, "color": P.NAVY, "roof": 0},
	"deco_a": {"tiles": Vector2i(3, 3), "layers": 28, "color": P.PINK_L, "roof": 2},
	"deco_b": {"tiles": Vector2i(3, 2), "layers": 24, "color": P.SAND_L, "roof": 2},
	"deco_c": {"tiles": Vector2i(3, 3), "layers": 32, "color": P.MINT, "roof": 2},
	"deco_narrow": {"tiles": Vector2i(2, 3), "layers": 24, "color": P.PEACH, "roof": 2},
}
## Landmarks whose art is smaller than the footprint get a low procedural podium (fraction
## of the art height) so the whole SOLID footprint reads as building.
const PODIUM_LAYER_RATIO := 0.45


static func get_spec(building_id: String) -> Dictionary:
	return SPECS.get(building_id, SPECS["generic"])


static func module_for(size_tiles: Vector2i, rng: RandomNumberGenerator) -> String:
	## Generic block filler modules (design "B" areas).
	if size_tiles == Vector2i(3, 3):
		return "shop_a"
	if size_tiles == Vector2i(4, 4):
		return "apt_a" if rng.randf() < 0.5 else "office_a"
	if size_tiles == Vector2i(3, 4):
		return "apt_b"
	return "generic"

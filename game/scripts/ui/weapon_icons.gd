class_name WeaponIcons
extends RefCounted
## Tiny pixel weapon icons (GBA palette rects, no textures) for the HUD weapon box, pickups
## and the Ammu-Nation menu. Icons are drawn in an 8x6 cell grid scaled by `s`.

## id -> list of [x, y, w, h] rects in icon pixels (facing right)
const SHAPES := {
	"fist": [[2, 1, 4, 4], [1, 2, 1, 2], [6, 2, 1, 2], [3, 0, 3, 1]],
	"pistol": [[1, 1, 6, 2], [1, 3, 2, 3], [6, 0, 1, 1]],
	"smg": [[0, 1, 8, 2], [2, 3, 2, 3], [5, 3, 1, 2], [0, 0, 2, 1]],
	"shotgun": [[0, 1, 8, 1], [0, 2, 3, 2], [4, 2, 2, 1], [0, 4, 2, 1]],
	"grenade": [[2, 1, 4, 5], [3, 0, 2, 1], [6, 1, 1, 1]],
}
const COLORS := {"fist": GBAPalette.SKIN, "pistol": GBAPalette.SILVER, "smg": GBAPalette.STEEL_L,
	"shotgun": GBAPalette.ORANGE, "grenade": GBAPalette.LIME}


static func draw_icon(ci: CanvasItem, id: String, top_left: Vector2, outline: Color, s: float = 1.0) -> void:
	var rects: Array = SHAPES.get(id, SHAPES["fist"])
	var col: Color = COLORS.get(id, GBAPalette.WHITE)
	for r: Array in rects:
		ci.draw_rect(Rect2(top_left + Vector2(r[0] - 1, r[1] - 1) * s, Vector2(r[2] + 2, r[3] + 2) * s), outline)
	for r: Array in rects:
		ci.draw_rect(Rect2(top_left + Vector2(r[0], r[1]) * s, Vector2(r[2], r[3]) * s), col)

class_name GBAPalette
extends RefCounted
## The art team's GBA palette v1.1 (assets/palettes/gta_gba_v1_1.hex, manifest 1.1.0):
## indices 0-31 = Harbor West 32 colours (unchanged, gta_gba_32.hex), 32-39 = Vice City
## extension slots (neon / Art Deco / water, design gta6/04 §1.2). Plus semantic aliases
## used by the procedural placeholders, so placeholders and final PNGs match.
## Rule (04 §1.2): Harbor West art and characters / car bodies only use 0-31; the extension
## slots are for neon signs, Art Deco facades, water / beach tiles and GTA 6 UI icons.

const HEX: PackedStringArray = [
	"0f0e17", "1b1b2f", "2f2f45", "45455a", "5f5f73", "8b8b9c", "bdbdc8", "f2f0e6",
	"5a1820", "a82830", "e04438", "ff8c70", "5c341c", "9a4e2a", "cc8448", "f0c27a",
	"f8e04a", "c0901e", "1c3a28", "2e6a3a", "5a9e46", "a2d266", "16285a", "2854a8",
	"3c8ce6", "7ad2f8", "d0f4ff", "3a2848", "7a4c8c", "ff9a22", "56658a", "8c9cbc",
	"9e1f63", "ff5fa2", "ffb8d6", "146c6a", "2fb8a8", "9eebd2", "ffd0b0", "fbe8b8",
]
## Colour names in palette order (= manifest.json "palette"[i].name).
const NAMES: PackedStringArray = [
	"ink", "night", "slate", "asphalt", "asphalt_l", "concrete", "silver", "white",
	"maroon", "red", "red_l", "salmon", "brown", "brick", "tan", "sand",
	"yellow", "ochre", "forest", "green", "grass", "lime", "navy", "blue",
	"sky", "cyan", "ice", "plum", "violet", "orange", "steel", "steel_l",
	"magenta_d", "magenta", "pink_l", "teal_d", "teal", "mint", "peach", "sand_l",
]
const VERSION := "1.1"
## Number of Harbor West base colours (indices below this never change).
const BASE_COUNT := 32

const INK := Color8(0x0f, 0x0e, 0x17)
const NIGHT := Color8(0x1b, 0x1b, 0x2f)
const SLATE := Color8(0x2f, 0x2f, 0x45)
const ASPHALT := Color8(0x45, 0x45, 0x5a)
const ASPHALT_L := Color8(0x5f, 0x5f, 0x73)
const CONCRETE := Color8(0x8b, 0x8b, 0x9c)
const SILVER := Color8(0xbd, 0xbd, 0xc8)
const WHITE := Color8(0xf2, 0xf0, 0xe6)
const MAROON := Color8(0x5a, 0x18, 0x20)
const RED := Color8(0xa8, 0x28, 0x30)
const RED_L := Color8(0xe0, 0x44, 0x38)
const SALMON := Color8(0xff, 0x8c, 0x70)
const BROWN := Color8(0x5c, 0x34, 0x1c)
const BRICK := Color8(0x9a, 0x4e, 0x2a)
const TAN := Color8(0xcc, 0x84, 0x48)
const SAND := Color8(0xf0, 0xc2, 0x7a)
const YELLOW := Color8(0xf8, 0xe0, 0x4a)
const OCHRE := Color8(0xc0, 0x90, 0x1e)
const FOREST := Color8(0x1c, 0x3a, 0x28)
const GREEN := Color8(0x2e, 0x6a, 0x3a)
const GRASS_C := Color8(0x5a, 0x9e, 0x46)
const LIME := Color8(0xa2, 0xd2, 0x66)
const NAVY := Color8(0x16, 0x28, 0x5a)
const BLUE := Color8(0x28, 0x54, 0xa8)
const SKY := Color8(0x3c, 0x8c, 0xe6)
const CYAN := Color8(0x7a, 0xd2, 0xf8)
const ICE := Color8(0xd0, 0xf4, 0xff)
const PLUM := Color8(0x3a, 0x28, 0x48)
const VIOLET := Color8(0x7a, 0x4c, 0x8c)
const ORANGE := Color8(0xff, 0x9a, 0x22)
const STEEL := Color8(0x56, 0x65, 0x8a)
const STEEL_L := Color8(0x8c, 0x9c, 0xbc)
# --- v1.1 Vice City extension slots 32-39
const MAGENTA_D := Color8(0x9e, 0x1f, 0x63)
const MAGENTA := Color8(0xff, 0x5f, 0xa2)
const PINK_L := Color8(0xff, 0xb8, 0xd6)
const TEAL_D := Color8(0x14, 0x6c, 0x6a)
const TEAL := Color8(0x2f, 0xb8, 0xa8)
const MINT := Color8(0x9e, 0xeb, 0xd2)
const PEACH := Color8(0xff, 0xd0, 0xb0)
const SAND_L := Color8(0xfb, 0xe8, 0xb8)
# design gta6/04 §1.2 names -> delivered v1.1 slots (same hex for neon_pink / teal)
const NEON_PINK := MAGENTA
const NEON_PINK_D := MAGENTA_D
const BAY_SHALLOW := MINT
const DECO_PEACH := PEACH

# --- semantic aliases
const BLACK := INK
const SHADOW := INK
const ASPHALT_DARK := SLATE
const ASPHALT_LIGHT := ASPHALT_L
const LINE_YELLOW := YELLOW
const LINE_WHITE := WHITE
const SIDEWALK := CONCRETE
const SIDEWALK_DARK := ASPHALT_L
const CURB := SILVER
const GRASS := GRASS_C
const GRASS_DARK := GREEN
const LOT := ASPHALT_L
const LOT_DARK := ASPHALT
const ALLEY := SLATE
const SOLID := NIGHT
const WATER := BLUE
const WATER_L := SKY
const BARRIER := OCHRE
const GLASS := NAVY
const GLASS_LIGHT := CYAN
const TIRE := INK
const HEADLIGHT := ICE
const TAILLIGHT := RED_L
const SKIN := SAND
const HAIR := BROWN
const TRUNK := BROWN
const LEAF := GREEN
const LEAF_LIGHT := GRASS_C
const METAL := CONCRETE
const METAL_DARK := ASPHALT_L
const SIREN_RED := RED_L
const SIREN_RED_DIM := MAROON
const SIREN_BLUE := SKY
const SIREN_BLUE_DIM := NAVY

## Colour variants for compact cars (design: 6 variants).
const CAR_COLORS: Array[Color] = [RED, BLUE, GREEN, SILVER, VIOLET, ORANGE]
const BUILDING_COLORS: Array[Color] = [BRICK, TAN, CONCRETE, STEEL, VIOLET, SILVER, BROWN]
const SHIRT_COLORS: Array[Color] = [RED_L, SKY, YELLOW, GRASS_C, WHITE, VIOLET, ORANGE]

## HUD / radar colours. gta6/04 §1.2 + Appendix A: the historical design values are snapped
## to the nearest palette colour (#FF3040 -> red_l, #3070FF -> sky, #F2C230 -> yellow, #141018 -> ink).
const UI_HP := RED_L
const UI_ARMOR := SKY
const UI_STAR := YELLOW
const UI_BG := INK
const UI_MONEY := LIME
const UI_HEIST := TEAL
const UI_SPRAY := MAGENTA
## Deco facade colours (Ocean Beach procedural fallback modules).
const DECO_COLORS: Array[Color] = [PEACH, PINK_L, MINT, SAND_L, ICE, TEAL]

static var _colors: Array[Color] = []
static var _base: Array[Color] = []


static func colors() -> Array[Color]:
	## All 40 v1.1 colours.
	if _colors.is_empty():
		for h in HEX:
			_colors.append(Color.html(h))
	return _colors


static func base_colors() -> Array[Color]:
	## The 32 Harbor West colours (indices 0-31).
	if _base.is_empty():
		for i in BASE_COUNT:
			_base.append(colors()[i])
	return _base


static func by_name(color_name: String) -> Color:
	var i := NAMES.find(color_name)
	return colors()[i] if i >= 0 else INK


static func is_in_palette(c: Color, include_extension: bool = true) -> bool:
	var n := HEX.size() if include_extension else BASE_COUNT
	var h := c.to_html(false).to_lower()
	for i in n:
		if HEX[i] == h:
			return true
	return false


static func nearest(c: Color, include_extension: bool = false) -> Color:
	## Snap any colour to the closest palette entry (keeps procedural art on-palette).
	## By default only the 32 base colours are used (Harbor West rule, gta6/04 §1.2).
	var best := INK
	var best_d := INF
	for p in (colors() if include_extension else base_colors()):
		var d := (p.r - c.r) * (p.r - c.r) * 0.3 + (p.g - c.g) * (p.g - c.g) * 0.59 + (p.b - c.b) * (p.b - c.b) * 0.11
		if d < best_d:
			best_d = d
			best = p
	return Color(best, c.a)


static func shade(c: Color, amount: float) -> Color:
	## amount < 0 darkens, > 0 lightens, result snapped to the palette.
	var x := c.darkened(-amount) if amount < 0.0 else c.lightened(amount)
	var snap := nearest(x)
	if snap.is_equal_approx(nearest(c)) and absf(amount) >= 0.15:
		return x   # palette has no neighbour that far: keep the raw shade
	return snap

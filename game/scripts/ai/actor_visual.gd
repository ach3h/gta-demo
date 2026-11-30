class_name ActorVisual
extends Node2D
## On-foot body visual shared by the player, AI partners, gang members and foot police.
## Uses the delivered 16x16x4 top-down walk sheet when the character has one (Jason /
## Lucia / Lucia prison outfit / generic player, manifest v1.1), otherwise a procedural
## sprite-stacked pedestrian in the given shirt / pants colours (Raul, Salton gang, VCPD).

## Procedural outfits for characters without delivered art (gta6/02 §2-3 palette notes).
const OUTFITS := {
	"raul": [GBAPalette.STEEL, GBAPalette.INK],
	"cal": [GBAPalette.ORANGE, GBAPalette.NAVY],
	"felipe": [GBAPalette.SAND, GBAPalette.BROWN],
	"gang_salton": [GBAPalette.RED, GBAPalette.INK],
	"cartel": [GBAPalette.INK, GBAPalette.SLATE],
	"vcpd": [GBAPalette.NAVY, GBAPalette.INK],
	"vcpd_corrupt": [GBAPalette.NIGHT, GBAPalette.INK],
	"swat": [GBAPalette.INK, GBAPalette.SLATE],
	"jason": [GBAPalette.WHITE, GBAPalette.BLUE],
	"lucia": [GBAPalette.MAGENTA, GBAPalette.NAVY],
	"lucia_prison": [GBAPalette.ORANGE, GBAPalette.ORANGE],
}

var character_id: String = ""
var sprite: Sprite2D
var stack: SpriteStack2D
var uses_art: bool = false
var _leg_frames: Array[Texture2D] = []
var _anim: float = 0.0
var _fps: float = 8.0


func setup(id: String) -> void:
	character_id = id
	for c in get_children():
		c.queue_free()
	sprite = null
	stack = null
	var art := ArtLibrary.get_character_sprite(id)
	uses_art = not art.is_empty()
	if uses_art:
		_fps = float(art.get("fps", 8.0))
		sprite = Sprite2D.new()
		sprite.name = "Sprite"
		sprite.texture = art["texture"]
		sprite.hframes = art["hframes"]
		add_child(sprite)
		var shadow := Sprite2D.new()
		shadow.name = "Shadow"
		shadow.texture = art["texture"]
		shadow.hframes = art["hframes"]
		shadow.modulate = Color(GBAPalette.INK, 0.4)
		shadow.position = Vector2(1, 2)
		shadow.show_behind_parent = true
		sprite.add_child(shadow)
	else:
		var outfit: Array = OUTFITS.get(id, [GBAPalette.WHITE, GBAPalette.BLUE])
		stack = SpriteStack2D.new()
		stack.name = "Stack"
		stack.slices = ProceduralSlices.pedestrian(outfit[0], outfit[1])
		stack.shadow_offset = Vector2(1, 2)
		add_child(stack)
		_leg_frames = ProceduralSlices.pedestrian_leg_frames(outfit[1])


func animate(delta: float, moving: bool) -> void:
	if moving:
		_anim += delta * _fps
	else:
		_anim = 0.0
	var frame := int(_anim) % 4 if moving else -1
	if sprite:
		sprite.frame = maxi(frame, 0)
		(sprite.get_node("Shadow") as Sprite2D).frame = sprite.frame
	elif stack:
		for l in ProceduralSlices.PED_LEG_LAYERS:
			stack.set_layer_texture(l, null if frame < 0 else _leg_frames[1 + frame % 2])


func set_down(down: bool) -> void:
	## Knocked down / downed partner: flatten and tint.
	modulate = Color(1.0, 0.7, 0.7) if down else Color.WHITE
	if stack:
		stack.layer_spacing = 0.0 if down else 1.0
	scale = Vector2(1.0, 0.6) if down else Vector2.ONE

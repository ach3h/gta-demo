class_name Building
extends Node2D
## A sprite-stacked building module (docs/design/01 §3.5.3, 05 §A4).
## Position = footprint centre. Collision normally comes from the SOLID IntGrid; set
## needs_collision when the map has none. GTA Advance style radial perspective lean,
## overhead buildings (gas canopy) draw above cars, and the building fades to 50 %
## when it hides the player (design README §2.2).

const GROUP := "buildings"

@export var building_id: String = "generic"
@export var footprint: Vector2 = Vector2(64, 64)
@export var layers: int = 24
@export var wall_color: Color = Color8(0x9a, 0x4e, 0x2a)
@export var roof_style: int = 0
@export var overhead: bool = false
@export var angle_deg: float = 0.0
@export var needs_collision: bool = false
@export var perspective_strength: float = 0.004
@export var layer_spacing: float = 1.0
@export var occlusion_alpha: float = 0.5
## Vice City landmark id (gta6/01 §4.1), "" for generic modules.
@export var landmark_id: String = ""

var stack: SpriteStack2D
var podium: SpriteStack2D
var body: StaticBody2D
var uses_art: bool = false
## Integer art scale (pixel art is never scaled by a fraction).
var art_scale: float = 1.0


func _ready() -> void:
	add_to_group(GROUP)
	z_index = 6 if overhead else 5
	if needs_collision:
		body = StaticBody2D.new()
		body.collision_layer = PhysicsLayers.WORLD
		body.collision_mask = 0
		var cs := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = footprint
		cs.shape = rect
		body.add_child(cs)
		add_child(body)
	stack = SpriteStack2D.new()
	stack.name = "Stack"
	stack.follow_parent_rotation = false
	stack.stack_rotation = deg_to_rad(angle_deg)
	var art := ArtLibrary.get_stack("building", building_id)
	if not art.is_empty():
		uses_art = true
		ArtLibrary.apply_to_stack(stack, art)
		var fp := footprint if int(angle_deg) % 180 == 0 else Vector2(footprint.y, footprint.x)
		var slice: Vector2 = art["slice_size"]
		var fit := minf(fp.x / maxf(1.0, slice.x), fp.y / maxf(1.0, slice.y))
		art_scale = maxf(1.0, floorf(fit + 0.01)) if fit >= 1.0 else fit
		stack.slice_scale = art_scale
		var covered := slice * art_scale
		if covered.x * covered.y < fp.x * fp.y * 0.75:
			_add_podium(fp, int(ceil(stack.get_layer_count() * art_scale * BuildingCatalog.PODIUM_LAYER_RATIO)), art)
	else:
		var fp := Vector2i(footprint)
		if int(angle_deg) % 180 != 0:
			fp = Vector2i(fp.y, fp.x)
		stack.slices = ProceduralSlices.building(fp, layers, wall_color, roof_style)
	stack.layer_spacing = layer_spacing
	stack.vertical_lift = 0.0
	stack.perspective_strength = perspective_strength
	stack.perspective_max = 40.0
	stack.shadow_mode = SpriteStack2D.ShadowMode.EXTRUDED_RECT
	stack.footprint_size = footprint
	stack.shadow_offset = Vector2(2, 3) + Vector2(1, 1) * float(stack.get_layer_count()) * 0.25
	stack.shadow_alpha = 0.3 if not overhead else 0.2
	stack.shadow_z_index = -12
	add_child(stack)


func _add_podium(fp: Vector2, podium_layers: int, art: Dictionary) -> void:
	## Low procedural base in the art's dominant ground colour under a smaller landmark strip.
	podium = SpriteStack2D.new()
	podium.name = "Podium"
	podium.follow_parent_rotation = false
	var col := _dominant_color(art)
	podium.slices = ProceduralSlices.building(Vector2i(fp), maxi(4, podium_layers), col, 0)
	podium.layer_spacing = layer_spacing
	podium.vertical_lift = 0.0
	podium.perspective_strength = perspective_strength
	podium.perspective_max = 40.0
	podium.shadow_mode = SpriteStack2D.ShadowMode.EXTRUDED_RECT
	podium.footprint_size = footprint
	podium.shadow_alpha = 0.25
	podium.shadow_z_index = -12
	add_child(podium)


static func _dominant_color(art: Dictionary) -> Color:
	var img := (art["texture"] as Texture2D).get_image()
	if img.is_compressed():
		img.decompress()
	var slice: Vector2 = art["slice_size"]
	var counts := {}
	var frame := mini(2, int(art["frames"]) - 1)
	for y in int(slice.y):
		for x in int(slice.x):
			var c := img.get_pixel(frame * int(slice.x) + x, y)
			if c.a > 0.5 and c.get_luminance() > 0.15:
				var h := c.to_html(false)
				counts[h] = int(counts.get(h, 0)) + 1
	var best := "8b8b9c"
	var best_n := -1
	for h: String in counts:
		if int(counts[h]) > best_n:
			best_n = int(counts[h])
			best = h
	return Color.html(best)


func _process(delta: float) -> void:
	var target := 1.0
	var player := get_tree().get_first_node_in_group("player") as PlayerController
	if player and stack.is_near_view():
		var p := player.get_focus_body().global_position
		var visual := get_rect().grow(4.0)
		var top_off := stack.get_layer_offset(stack.get_total_height(), global_position - stack.get_camera_center())
		visual = visual.merge(Rect2(visual.position + top_off, visual.size))
		if visual.has_point(p) and (overhead or not get_rect().has_point(p)):
			target = occlusion_alpha
	modulate.a = move_toward(modulate.a, target, delta / 0.2)


func get_rect() -> Rect2:
	return Rect2(global_position - footprint * 0.5, footprint)

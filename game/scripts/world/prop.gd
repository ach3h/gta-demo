class_name StreetProp
extends StaticBody2D
## Sprite-stacked street prop (docs/design/01 §3.5.2 prop_id). Own collision
## (LOW_OBSTACLE layer: blocks movement, not police line of sight).

const GROUP := "props"

@export var prop_id: String = "lamp"
@export var angle_deg: float = 0.0
## Optional variant (gta6: "scoop" containers in M5) and map tag (C1..C8, CELL_W ...).
@export var variant: String = ""
@export var prop_tag: String = ""

var stack: SpriteStack2D


func _ready() -> void:
	add_to_group(GROUP)
	collision_layer = PhysicsLayers.LOW_OBSTACLE
	collision_mask = 0
	z_index = 4
	var spec: Dictionary = ProceduralSlices.PROP_SPECS.get(prop_id, ProceduralSlices.PROP_SPECS["bin"])
	var size := Vector2(spec["size"])
	var cs := CollisionShape2D.new()
	if spec.has("radius"):
		var circle := CircleShape2D.new()
		circle.radius = spec["radius"]
		cs.shape = circle
	else:
		var rect := RectangleShape2D.new()
		rect.size = (size - Vector2(2, 2)).max(Vector2(2, 2))
		cs.shape = rect
		cs.rotation = deg_to_rad(angle_deg)
	add_child(cs)
	stack = SpriteStack2D.new()
	stack.name = "Stack"
	stack.follow_parent_rotation = false
	stack.stack_rotation = deg_to_rad(angle_deg)
	var art := ArtLibrary.get_stack("prop", prop_id)
	if not art.is_empty():
		ArtLibrary.apply_to_stack(stack, art)
	else:
		stack.slices = ProceduralSlices.prop(prop_id)
	stack.layer_spacing = 1.0
	stack.vertical_lift = 0.5
	stack.perspective_strength = 0.003
	stack.perspective_max = 12.0
	stack.shadow_offset = Vector2(2, 2)
	stack.shadow_z_index = -11
	if variant == "scoop":
		stack.modulate = Color(1.0, 0.92, 0.85)
	if prop_id == "fountain":
		stack.vertical_lift = 0.0
	add_child(stack)

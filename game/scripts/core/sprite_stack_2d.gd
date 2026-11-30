class_name SpriteStack2D
extends Node2D
## Generic sprite-stacking renderer.
##
## Draws N horizontal slices (bottom -> top) in a single canvas item with `_draw()`
## (no child Sprite2D per layer). Each layer is rotated around the stack centre and
## lifted by `layer_spacing`, which produces the pseudo-3D "voxel" look.
##
## Texture sources (pick one):
##   * `spritesheet` + `slice_count`: a horizontal strip, slice 0 (bottom) on the left.
##   * `slices`: an Array[Texture2D] (bottom first) - external PNGs or ProceduralSlices.
## Optional `layer_map` maps logical layers to frames ("unique slices + *_stack.json",
## docs/design/05 §A2), e.g. a 40-layer tower drawn from 12 unique frames.
##
## GBA GTA Advance perspective: when `perspective_strength` > 0 every layer is also
## pushed away from the active Camera2D centre proportionally to its height, so tall
## buildings "lean outwards" and reveal their facades near the screen edges.

enum ShadowMode { NONE, SILHOUETTE, EXTRUDED_RECT }

@export var spritesheet: Texture2D:
	set(value):
		spritesheet = value
		_shadow_dirty = true
		queue_redraw()
@export_range(1, 512) var slice_count: int = 1:
	set(value):
		slice_count = maxi(1, value)
		_shadow_dirty = true
		queue_redraw()
@export var slices: Array[Texture2D] = []:
	set(value):
		slices = value
		_shadow_dirty = true
		queue_redraw()
## Logical layer -> frame index (empty = identity).
@export var layer_map: PackedInt32Array = PackedInt32Array():
	set(value):
		layer_map = value
		_shadow_dirty = true
		queue_redraw()

@export_group("Stacking")
## Pixel distance between two consecutive slices.
@export var layer_spacing: float = 1.0
## When layer_spacing > 1, draw intermediate copies so the stack has no gaps.
@export var fill_gaps: bool = true
## Screen-space "up" lift per unit of height (1 = classic sprite stack, 0 = pure top-down).
@export var vertical_lift: float = 1.0
## Rotation of the stacked object in radians (0 = art facing +X / right).
@export var stack_rotation: float = 0.0
## Added to stack_rotation; use -PI/2 if your art faces up, PI/2 if it faces down.
@export var texture_angle_offset: float = 0.0
## Copy the parent's global rotation into stack_rotation every frame and keep this node unrotated.
@export var follow_parent_rotation: bool = true
## Uniform scale applied to every slice.
@export var slice_scale: float = 1.0

@export_group("Perspective")
## Offset (in px) per px of height per px of distance from camera centre. 0 disables.
@export var perspective_strength: float = 0.0
## Clamp for the top layer perspective displacement (px).
@export var perspective_max: float = 80.0

@export_group("Shadow")
@export var shadow_mode: ShadowMode = ShadowMode.SILHOUETTE
@export var shadow_offset: Vector2 = Vector2(2, 2)
@export_range(0.0, 1.0) var shadow_alpha: float = 0.4
@export var shadow_color: Color = Color8(0x0f, 0x0e, 0x17)
## Absolute z index of the shadow canvas item (keeps building shadows under cars).
@export var shadow_z_index: int = -4
## Footprint (px) used by EXTRUDED_RECT shadows; defaults to the slice size.
@export var footprint_size: Vector2 = Vector2.ZERO
## SILHOUETTE source: -1 = union of all layers, otherwise one layer (design: layer 0).
@export var shadow_layer: int = 0

## Per-layer runtime overrides: index -> Texture2D (animated legs, flashing siren...).
var layer_overrides: Dictionary = {}
## Per-layer modulate: index -> Color.
var layer_modulates: Dictionary = {}

var _shadow_node: Node2D
var _shadow_texture: Texture2D
var _shadow_dirty: bool = true


func _ready() -> void:
	_shadow_node = Node2D.new()
	_shadow_node.name = "Shadow"
	_shadow_node.z_as_relative = false
	_shadow_node.z_index = shadow_z_index
	_shadow_node.show_behind_parent = true
	add_child(_shadow_node, false, Node.INTERNAL_MODE_FRONT)
	_shadow_node.draw.connect(_draw_shadow)
	_sync_rotation()


## Only redraw while near the camera view (perspective depends on the camera every frame).
@export var cull_margin: float = 96.0


func _process(_delta: float) -> void:
	_sync_rotation()
	if not is_near_view():
		return
	queue_redraw()
	if _shadow_node:
		_shadow_node.queue_redraw()


func is_near_view() -> bool:
	if not is_inside_tree():
		return false
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return true
	var half_size := get_viewport_rect().size * 0.5 / cam.zoom
	var c := cam.get_screen_center_position()
	var r := get_slice_size().length() * slice_scale * 0.5 + get_total_height() + cull_margin
	var p := global_position
	return absf(p.x - c.x) < half_size.x + r and absf(p.y - c.y) < half_size.y + r


func _sync_rotation() -> void:
	if follow_parent_rotation and get_parent() is Node2D:
		stack_rotation = (get_parent() as Node2D).global_rotation
		global_rotation = 0.0


# ---------------------------------------------------------------- layer access
func get_layer_count() -> int:
	if not layer_map.is_empty():
		return layer_map.size()
	return get_frame_count()


func get_frame_count() -> int:
	if not slices.is_empty():
		return slices.size()
	if spritesheet:
		return slice_count
	return 0


func get_slice_size() -> Vector2:
	if not slices.is_empty() and slices[0]:
		return slices[0].get_size()
	if spritesheet:
		return Vector2(float(spritesheet.get_width()) / float(slice_count), spritesheet.get_height())
	return Vector2.ZERO


func get_total_height() -> float:
	return maxf(0.0, float(get_layer_count() - 1)) * layer_spacing


func set_layer_texture(index: int, tex: Texture2D) -> void:
	## Override one layer (null restores the original slice).
	if tex == null:
		layer_overrides.erase(index)
	else:
		layer_overrides[index] = tex


func _layer_source(index: int) -> Array:
	## Returns [texture, region] for a logical layer.
	if layer_overrides.has(index):
		var o: Texture2D = layer_overrides[index]
		return [o, Rect2(Vector2.ZERO, o.get_size())]
	if not layer_map.is_empty():
		index = clampi(layer_map[index], 0, maxi(0, get_frame_count() - 1))
	if not slices.is_empty():
		var t: Texture2D = slices[index]
		if t == null:
			return [null, Rect2()]
		return [t, Rect2(Vector2.ZERO, t.get_size())]
	var w := float(spritesheet.get_width()) / float(slice_count)
	return [spritesheet, Rect2(index * w, 0.0, w, spritesheet.get_height())]


# ---------------------------------------------------------------- perspective
func get_camera_center() -> Vector2:
	if not is_inside_tree():
		return global_position
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return global_position
	return cam.get_screen_center_position()


func get_layer_offset(height: float, rel: Vector2) -> Vector2:
	## rel = global_position - camera centre.
	var off := Vector2(0.0, -height * vertical_lift)
	if perspective_strength != 0.0:
		var p := rel * perspective_strength * height
		var max_len := perspective_max * (height / maxf(get_total_height(), 1.0))
		off += p.limit_length(max_len)
	return off


# ---------------------------------------------------------------- drawing
func _draw() -> void:
	var count := get_layer_count()
	if count == 0:
		return
	var rel := global_position - get_camera_center()
	var rot := stack_rotation + texture_angle_offset
	var size := get_slice_size() * slice_scale
	var dest := Rect2(-size * 0.5, size)
	var sub := 1
	if fill_gaps and layer_spacing > 1.0:
		sub = int(ceil(layer_spacing))
	for i in count:
		var src := _layer_source(i)
		var tex: Texture2D = src[0]
		if tex == null:
			continue
		var mod: Color = layer_modulates.get(i, Color.WHITE)
		var copies := sub if i < count - 1 else 1
		for s in copies:
			var h := (float(i) + float(s) / float(sub)) * layer_spacing
			draw_set_transform(get_layer_offset(h, rel), rot, Vector2.ONE)
			draw_texture_rect_region(tex, dest, src[1], mod)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_shadow() -> void:
	if shadow_mode == ShadowMode.NONE or get_layer_count() == 0:
		return
	var col := Color(shadow_color, shadow_alpha)
	var rot := stack_rotation + texture_angle_offset
	if shadow_mode == ShadowMode.EXTRUDED_RECT:
		var fp := footprint_size if footprint_size != Vector2.ZERO else get_slice_size() * slice_scale
		var hx := fp * 0.5
		var corners: Array[Vector2] = [Vector2(-hx.x, -hx.y), Vector2(hx.x, -hx.y), Vector2(hx.x, hx.y), Vector2(-hx.x, hx.y)]
		var pts := PackedVector2Array()
		for c in corners:
			pts.append(c.rotated(rot))
			pts.append(c.rotated(rot) + shadow_offset)
		var hull := Geometry2D.convex_hull(pts)
		if hull.size() >= 3:
			_shadow_node.draw_colored_polygon(hull, col)
		return
	if _shadow_dirty:
		_build_shadow_texture()
	if _shadow_texture == null:
		return
	var size := get_slice_size() * slice_scale
	_shadow_node.draw_set_transform(shadow_offset, rot, Vector2.ONE)
	_shadow_node.draw_texture_rect(_shadow_texture, Rect2(-size * 0.5, size), false, col)
	_shadow_node.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _build_shadow_texture() -> void:
	## Union of every slice's alpha -> one white silhouette (tinted by shadow colour).
	_shadow_dirty = false
	_shadow_texture = null
	var size := Vector2i(get_slice_size())
	if size.x <= 0 or size.y <= 0:
		return
	var out := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var layers: Array[int] = []
	if shadow_layer >= 0:
		layers.append(clampi(shadow_layer, 0, get_layer_count() - 1))
	else:
		for i in get_layer_count():
			layers.append(i)
	for i in layers:
		var img := _layer_image(i)
		if img == null:
			continue
		for y in mini(size.y, img.get_height()):
			for x in mini(size.x, img.get_width()):
				if img.get_pixel(x, y).a > 0.1:
					out.set_pixel(x, y, Color.WHITE)
	_shadow_texture = ImageTexture.create_from_image(out)


func _layer_image(index: int) -> Image:
	var src := _layer_source(index)
	var tex: Texture2D = src[0]
	if tex == null:
		return null
	var img := tex.get_image()
	if img == null:
		return null
	if img.is_compressed():
		img.decompress()
	var region: Rect2 = src[1]
	if region.size != Vector2(img.get_size()):
		img = img.get_region(Rect2i(region))
	return img

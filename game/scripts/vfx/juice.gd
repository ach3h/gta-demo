class_name Juice
extends RefCounted
## Game-feel helpers (gta6/05 J1-J4): muzzle flash (art muzzle_flash_sheet, 4 frames 30 fps,
## nozzle at (2,8) -> centered=false offset (-2,-8)), hit sparks (hit_spark_sheet 24 fps),
## shell casings (shell_casing.png, max 30 alive), drift smoke (drift_smoke_sheet 16 fps,
## under the car), white hit flash (0.05 s), screen shake that respects the settings switch.
## Every helper silently falls back to procedural shapes when the art is missing.

const MUZZLE := "res://assets/vfx/muzzle_flash_sheet.png"
const SPARK := "res://assets/vfx/hit_spark_sheet.png"
const SHELL := "res://assets/vfx/shell_casing.png"
const SMOKE := "res://assets/vfx/drift_smoke_sheet.png"
const MAX_SHELLS := 30
const SHELL_GROUP := "fx_shells"
const SMOKE_GROUP := "fx_drift_smoke"
const MAX_SMOKE := 32
## Fire shake per weapon (J1): pistol 0.5 px, SMG 0.75 px, shotgun 1.5 px.
const FIRE_SHAKE := {"pistol": 0.5, "smg": 0.75, "shotgun": 1.5, "grenade": 0.0, "fist": 0.0}
## Knock-back (px) per weapon: pistol 8, shotgun 16, SMG 0.
const KNOCKBACK := {"pistol": 8.0, "shotgun": 16.0, "smg": 0.0, "fist": 0.0}

## Counters (tests / perf panel).
static var spawned: Dictionary = {}


static func tex(path: String) -> Texture2D:
	## ResourceLoader caches loaded textures itself (no static cache -> no leak at exit).
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


static func _host(context: Node) -> Node:
	var tree := context.get_tree() if context else null
	if tree == null:
		return null
	var h: Node = tree.get_first_node_in_group("fx_root")
	return h if h else tree.current_scene


static func _count(kind: String) -> void:
	spawned[kind] = int(spawned.get(kind, 0)) + 1


static func _sheet(context: Node, path: String, frames: int, fps: float, pos: Vector2, angle: float = 0.0) -> SheetFX:
	var host := _host(context)
	var t := tex(path)
	if host == null or t == null:
		return null
	var s := SheetFX.new()
	s.texture = t
	s.hframes = frames
	s.fps = fps
	s.position = pos
	s.rotation = angle
	s.z_index = 21
	host.add_child(s)
	return s


static func muzzle_flash(context: Node, pos: Vector2, angle: float) -> void:
	_count("muzzle")
	var s := _sheet(context, MUZZLE, 4, 30.0, pos, angle)
	if s:
		s.centered = false
		s.offset = Vector2(-2, -8)
		return
	var host := _host(context)
	if host == null:
		return
	var p := Polygon2D.new()
	p.polygon = PackedVector2Array([Vector2(0, -2), Vector2(6, 0), Vector2(0, 2)])
	p.color = Color8(0xff, 0xe0, 0x70)
	p.position = pos
	p.rotation = angle
	p.z_index = 21
	host.add_child(p)
	context.get_tree().create_timer(0.05).timeout.connect(p.queue_free)


static func hit_spark(context: Node, pos: Vector2) -> void:
	_count("spark")
	if _sheet(context, SPARK, 4, 24.0, pos, randf() * TAU) == null:
		var host := _host(context)
		if host == null:
			return
		var p := CPUParticles2D.new()
		p.one_shot = true
		p.amount = 6
		p.lifetime = 0.2
		p.explosiveness = 1.0
		p.spread = 180.0
		p.gravity = Vector2.ZERO
		p.initial_velocity_min = 30.0
		p.initial_velocity_max = 60.0
		p.color = GBAPalette.YELLOW
		p.position = pos
		p.z_index = 21
		p.emitting = true
		host.add_child(p)
		context.get_tree().create_timer(0.4).timeout.connect(p.queue_free)


static func shell_casing(context: Node, pos: Vector2, angle: float) -> void:
	var host := _host(context)
	if host == null:
		return
	var tree := context.get_tree()
	var alive := tree.get_nodes_in_group(SHELL_GROUP)
	if alive.size() >= MAX_SHELLS:
		(alive[0] as Node).queue_free()
	_count("shell")
	var s := Sprite2D.new()
	s.add_to_group(SHELL_GROUP)
	s.texture = tex(SHELL)
	if s.texture == null:
		var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		img.fill(GBAPalette.YELLOW)
		s.texture = ImageTexture.create_from_image(img)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.position = pos
	s.z_index = 5
	host.add_child(s)
	var side := Vector2.RIGHT.rotated(angle + PI * 0.5 + randf_range(-0.4, 0.4))
	var tw := s.create_tween()
	tw.set_parallel(true)
	tw.tween_property(s, "position", pos + side * randf_range(6.0, 10.0), 0.25).set_ease(Tween.EASE_OUT)
	tw.tween_property(s, "rotation", randf_range(-6.0, 6.0), 0.25)
	tw.chain().tween_property(s, "modulate:a", 0.0, 0.15)
	tw.chain().tween_callback(s.queue_free)


static func drift_smoke(context: Node, pos: Vector2, drift_vel: Vector2 = Vector2.ZERO) -> bool:
	## One puff (<= MAX_SMOKE alive overall, J4 particle budget). Returns false when skipped.
	var tree := context.get_tree() if context else null
	if tree == null or tree.get_nodes_in_group(SMOKE_GROUP).size() >= MAX_SMOKE:
		return false
	var s := _sheet(context, SMOKE, 6, 16.0, pos, randf() * TAU)
	if s == null:
		return false
	s.add_to_group(SMOKE_GROUP)
	s.z_index = 2
	s.drift_velocity = drift_vel
	_count("smoke")
	return true


static func flash_white(node: CanvasItem) -> void:
	## J1: target flashes white for 0.05 s.
	if node == null or not is_instance_valid(node) or not node.is_inside_tree():
		return
	_count("flash")
	var base := node.self_modulate
	node.self_modulate = Color(6, 6, 6, base.a)
	var tw := node.create_tween()
	tw.tween_interval(0.05)
	tw.tween_callback(func() -> void:
		if is_instance_valid(node):
			node.self_modulate = base)


static func flash_target(n: Node) -> void:
	## Flash the drawable part of an actor / car (SpriteStack2D `stack`, ActorVisual `visual`).
	if n == null or not is_instance_valid(n):
		return
	for key in ["stack", "visual"]:
		if key in n:
			var c := n.get(key) as CanvasItem
			if c:
				flash_white(c)
				return
	if n is CanvasItem:
		flash_white(n as CanvasItem)


static func shake(context: Node, amplitude: float, duration: float) -> void:
	if not GameSettings.screen_shake or amplitude <= 0.0 or context == null or not context.is_inside_tree():
		return
	var cam := context.get_viewport().get_camera_2d()
	if cam and cam.has_method("add_shake"):
		cam.call("add_shake", amplitude, duration)

class_name Grenade
extends Node2D
## Thrown hand grenade (WeaponInventory slot 5): flies on a parabola (ground track lerps
## start -> target, the sprite is lifted by a sine arc for the height), lands, then explodes
## `fuse` seconds after the throw. The blast reuses ExplosionFX and damages, inside `radius`:
## hostiles / police on foot / pedestrians (damage + knock down), vehicles (apply_damage,
## falloff + shove) and the player on foot (self damage). Hurting police adds wanted heat.

signal exploded(at: Vector2)

const GROUP := "grenades"

@export var fuse: float = 1.6
@export var flight_time: float = 0.7
@export var radius: float = 56.0
@export var damage: float = 140.0
@export var arc_height: float = 22.0

var start: Vector2
var target: Vector2
var thrower: Node = null
var height: float = 0.0
var has_exploded: bool = false
var _t: float = 0.0


func _ready() -> void:
	add_to_group(GROUP)
	z_index = 9


func throw_from(from: Vector2, to: Vector2, by: Node = null) -> void:
	start = from
	target = to
	thrower = by
	global_position = from


func _physics_process(delta: float) -> void:
	if has_exploded:
		return
	_t += delta
	var k := clampf(_t / flight_time, 0.0, 1.0)
	global_position = start.lerp(target, k)
	height = sin(k * PI) * arc_height
	queue_redraw()
	if _t >= fuse:
		explode()


func explode() -> void:
	if has_exploded:
		return
	has_exploded = true
	var at := global_position
	var tree := get_tree()
	var fx := ExplosionFX.new()
	fx.position = at
	var host: Node = tree.get_first_node_in_group("fx_root")
	(host if host else get_parent()).add_child(fx)
	var wm := WantedManager.find(tree)
	var hurt_police := false
	for group in [HostileNPC.GROUP, PedestrianAI.GROUP]:
		for node in tree.get_nodes_in_group(group):
			var n := node as Node2D
			var d := n.global_position.distance_to(at)
			if d > radius:
				continue
			var falloff := lerpf(1.0, 0.4, d / radius)
			if n.has_method("apply_damage"):
				n.call("apply_damage", damage * falloff)
			if n.has_method("knock_down"):
				n.call("knock_down", (n.global_position - at).normalized() * 160.0, true)
			if n is HostileNPC and (n as HostileNPC).is_police():
				hurt_police = true
	for node in tree.get_nodes_in_group(VehicleController.GROUP):
		var v := node as VehicleController
		var dv := v.global_position.distance_to(at)
		if dv > radius * 1.4:
			continue
		v.apply_damage(lerpf(damage * 3.0, damage, clampf(dv / (radius * 1.4), 0.0, 1.0)))
		v.velocity += (v.global_position - at).normalized() * 140.0
		if v.is_police:
			hurt_police = true
	var p := tree.get_first_node_in_group("player") as PlayerController
	if p and not p.is_driving() and p.global_position.distance_to(at) < radius * 0.6:
		p.apply_damage(40.0)
	if wm and hurt_police:
		wm.report_crime("shoot_police")
	var cam := get_viewport().get_camera_2d()
	if cam and cam.has_method("add_shake"):
		cam.call("add_shake", 5.0, 0.35)
	exploded.emit(at)
	queue_free()


func _draw() -> void:
	draw_circle(Vector2(1, 1), 2.0, Color(GBAPalette.INK, 0.4))
	var o := Vector2(0, -height)
	draw_rect(Rect2(o - Vector2(2, 2), Vector2(4, 4)), GBAPalette.INK)
	draw_rect(Rect2(o - Vector2(1, 1), Vector2(2, 2)), GBAPalette.GREEN)
	if int(_t * 8.0) % 2 == 0:
		draw_rect(Rect2(o + Vector2(-1, -3), Vector2(1, 1)), GBAPalette.RED_L)

class_name Combat
extends RefCounted
## Hitscan gunfire shared by the player, AI partners, gang members, chase-car shooters and
## SWAT (gta6/02 §5 weapons, gta6/03 §3 M4/M7/M8 numbers). Line of sight is blocked by
## WORLD (buildings / SOLID). A shot rolls `hit_chance`; a hit calls apply_damage() on the
## target (on-foot actors, or the car the target is driving). Every shot draws a short
## 2 px bright yellow tracer for 0.08 s (gta6/05 J1; misses scatter a few px).

const TRACER_COLOR := Color8(0xff, 0xe0, 0x70)
const TRACER_TIME := 0.08

## weapon id: damage, interval (s), burst rounds, range (px), hit chance
const WEAPONS := {
	"pistol": {"damage": 7.0, "interval": 0.8, "burst": 1, "range": 176.0, "chance": 0.55},
	"smg": {"damage": 5.0, "interval": 0.6, "burst": 3, "range": 176.0, "chance": 0.40},
	"cop_pistol": {"damage": 4.0, "interval": 0.6, "burst": 1, "range": 200.0, "chance": 0.70},
	"player_pistol": {"damage": 34.0, "interval": 0.35, "burst": 1, "range": 200.0, "chance": 0.85},
	"player_smg": {"damage": 16.0, "interval": 0.12, "burst": 1, "range": 190.0, "chance": 0.6},
	# classic GTA arsenal (WeaponInventory): melee swing, shotgun fan, thrown grenade
	"player_fist": {"damage": 22.0, "interval": 0.4, "burst": 1, "range": 22.0, "chance": 1.0, "cone_deg": 100.0, "push": 90.0},
	"player_shotgun": {"damage": 14.0, "interval": 0.9, "burst": 1, "range": 130.0, "chance": 0.9, "pellets": 6, "spread_deg": 34.0},
	"player_grenade": {"damage": 140.0, "interval": 0.8, "burst": 1, "range": 120.0, "chance": 1.0, "fuse": 1.6, "radius": 56.0},
}


static func weapon(id: String) -> Dictionary:
	return WEAPONS.get(id, WEAPONS["pistol"])


static func has_line_of_sight(world: World2D, from: Vector2, to: Vector2) -> bool:
	var q := PhysicsRayQueryParameters2D.create(from, to, PhysicsLayers.WORLD)
	return world.direct_space_state.intersect_ray(q).is_empty()


static func damage_target(target: Node, amount: float) -> void:
	## Actor on foot -> apply_damage; player in a car -> the car takes 1.5x, the driver a little.
	if target == null or not is_instance_valid(target):
		return
	if target is PlayerController:
		var p := target as PlayerController
		if p.is_driving():
			p.current_vehicle.apply_damage(amount * 1.5)
			p.apply_damage(amount * 0.15)
			return
	if target.has_method("apply_damage"):
		target.call("apply_damage", amount)


static func fire(shooter: Node2D, target: Node, weapon_id: String, rng: RandomNumberGenerator = null) -> bool:
	## One shot from `shooter` at `target` (a Node2D or the player). Returns true on a hit.
	var w := weapon(weapon_id)
	var tnode := target as Node2D
	if shooter == null or tnode == null or not is_instance_valid(tnode):
		return false
	var aim := tnode.global_position
	if target is PlayerController:
		aim = (target as PlayerController).get_focus_body().global_position
	var from := shooter.global_position
	if from.distance_to(aim) > float(w["range"]):
		return false
	if not has_line_of_sight(shooter.get_world_2d(), from, aim):
		return false
	var roll := rng.randf() if rng else randf()
	var hit := roll < float(w["chance"])
	var end := aim if hit else aim + Vector2(randf_range(-10, 10), randf_range(-10, 10))
	spawn_tracer(shooter, from, end)
	AudioManager.play(shooter.get_tree(), "smg" if weapon_id.contains("smg") else "pistol", from, AudioManager.PRIO_OTHER, 0.9)
	if hit:
		if target is PlayerController:
			(target as PlayerController).hit_from = from
		damage_target(target, float(w["damage"]))
	return hit


static func spawn_tracer(context: Node, from: Vector2, to: Vector2) -> void:
	var tree := context.get_tree()
	if tree == null or tree.current_scene == null:
		return
	var line := Line2D.new()
	line.width = 2.0
	line.default_color = TRACER_COLOR
	line.points = PackedVector2Array([from, to])
	line.z_index = 20
	line.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var host: Node = tree.get_first_node_in_group("fx_root")
	if host == null:
		host = tree.current_scene
	host.add_child(line)
	tree.create_timer(TRACER_TIME).timeout.connect(line.queue_free)

class_name Pickup
extends Node2D
## Collectable (LDtk `Pickup`, gta6/01 §6.3): pistol / smg / shotgun / grenade (weapon +
## ammo into the WeaponInventory, `amount` = rounds), armor, medkit, cash.
## Collected on foot or by car within 12 px; respawns after `respawn_sec`.

signal collected(kind: String, amount: int)

const GROUP := "pickups"
const COLORS := {"pistol": GBAPalette.SILVER, "smg": GBAPalette.STEEL, "shotgun": GBAPalette.ORANGE, "grenade": GBAPalette.GREEN,
	"armor": GBAPalette.SKY, "medkit": GBAPalette.RED_L, "cash": GBAPalette.LIME}

@export var kind: String = "cash"
@export var amount: int = 100
@export var respawn_sec: float = 60.0
## Dropped cash (pedestrians, gta6/05 D1): frees itself once collected, never respawns.
@export var one_shot: bool = false

var available: bool = true
var _timer: float = 0.0
var _clock: float = 0.0


func _ready() -> void:
	add_to_group(GROUP)
	z_index = 2


func _physics_process(delta: float) -> void:
	_clock += delta
	if not available:
		_timer -= delta
		if _timer <= 0.0:
			available = true
			visible = true
		return
	var p := get_tree().get_first_node_in_group("player") as PlayerController
	if p and p.get_focus_body().global_position.distance_to(global_position) < 12.0:
		apply_to(p)
	queue_redraw()


func apply_to(p: PlayerController) -> bool:
	match kind:
		"armor":
			if p.armor >= p.max_armor:
				return false
			p.armor = minf(p.max_armor, p.armor + amount)
		"medkit":
			if p.health >= p.max_health:
				return false
			p.health = minf(p.max_health, p.health + amount)
		"cash":
			p.add_money(amount)
		"pistol", "smg", "shotgun", "grenade":
			var was_owned := bool(p.weapons.owned.get(kind, false))
			if not p.weapons.give(kind, amount if amount > 0 else int(WeaponInventory.def(kind)["pack"])):
				return false
			if not was_owned:
				p.select_weapon(WeaponInventory.SLOTS.find(kind))
		_:
			return false
	available = false
	visible = false
	_timer = respawn_sec
	AudioManager.play(get_tree(), "cash" if kind == "cash" else "pickup", global_position)
	collected.emit(kind, amount)
	var gw := get_tree().get_first_node_in_group(GameWorld.GROUP)
	if gw:
		gw.call("request_save")
	if one_shot:
		queue_free()
	return true


func _draw() -> void:
	var bob := floorf(sin(_clock * 4.0) * 1.5)
	var col: Color = COLORS.get(kind, GBAPalette.WHITE)
	draw_rect(Rect2(-4, -4 + bob, 8, 8), GBAPalette.INK)
	draw_rect(Rect2(-3, -3 + bob, 6, 6), col)
	if kind == "cash":
		draw_rect(Rect2(-1, -2 + bob, 2, 4), GBAPalette.GREEN)
	elif WeaponInventory.DEFS.has(kind):
		WeaponIcons.draw_icon(self, kind, Vector2(-4, -9 + bob), GBAPalette.INK)

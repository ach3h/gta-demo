class_name AmmuNation
extends Node2D
## Ammu-Nation counter (LDtk `AmmuNation`): pulsing orange ring + gun sign on the map and an
## orange radar blip. On foot inside `radius`, [E] opens the shop menu (HUD draws it);
## keys 1-5 buy: 1 护甲 (armour refill), 2-5 = pistol / SMG / shotgun / grenades - a new
## weapon costs `price` (comes with one ammo pack), an owned one sells an ammo pack for
## `ammo_price`. Money comes from the player's wallet. Leaving the ring closes the menu.

signal purchased(item: String, cost: int)
signal refused(reason: String)

const GROUP := "ammu_nation"
const ARMOR_PRICE := 150
const TEXT_NO_MONEY := "钱不够"
const TEXT_FULL := "弹药已满"
const TEXT_ARMOR_FULL := "护甲已满"
const TITLE := "Ammu-Nation 武器店"
const PROMPT := "[E] Ammu-Nation 武器店"

@export var shop_id: String = "AMMU"
@export var radius: float = 20.0

var menu_open: bool = false
var _clock: float = 0.0


func _ready() -> void:
	add_to_group(GROUP)
	z_index = 1


static func find_near(tree: SceneTree, pos: Vector2) -> AmmuNation:
	for node in tree.get_nodes_in_group(GROUP):
		var s := node as AmmuNation
		if s and s.global_position.distance_to(pos) <= s.radius:
			return s
	return null


func _process(delta: float) -> void:
	_clock += delta
	if menu_open:
		var p := get_tree().get_first_node_in_group("player") as PlayerController
		if p == null or p.is_driving() or p.global_position.distance_to(global_position) > radius + 6.0:
			menu_open = false
	queue_redraw()


func open_menu() -> void:
	menu_open = true


func close_menu() -> void:
	menu_open = false


func toggle_menu() -> void:
	menu_open = not menu_open


func slot_item(slot: int) -> String:
	## 0 = armour, 1-4 = WeaponInventory.SLOTS[1..4].
	return "armor" if slot == 0 else WeaponInventory.SLOTS[clampi(slot, 1, 4)]


func slot_price(slot: int, p: PlayerController) -> int:
	if slot == 0:
		return ARMOR_PRICE
	var id := slot_item(slot)
	var d := WeaponInventory.def(id)
	return int(d["ammo_price"]) if bool(p.weapons.owned.get(id, false)) else int(d["price"])


func slot_label(slot: int, p: PlayerController) -> String:
	if slot == 0:
		return "1 护甲  $%d" % ARMOR_PRICE
	var id := slot_item(slot)
	var d := WeaponInventory.def(id)
	var owned := bool(p.weapons.owned.get(id, false))
	var what := ("弹药 +%d" % int(d["pack"])) if owned else "购买"
	return "%d %s %s  $%d" % [slot + 1, String(d["name"]), what, slot_price(slot, p)]


func buy_slot(slot: int, p: PlayerController) -> bool:
	if slot < 0 or slot > 4 or p == null:
		return false
	var price := slot_price(slot, p)
	if slot == 0:
		if p.armor >= p.max_armor:
			refused.emit(TEXT_ARMOR_FULL)
			return false
	elif p.weapons.is_full(slot_item(slot)):
		refused.emit(TEXT_FULL)
		return false
	if p.money < price:
		refused.emit(TEXT_NO_MONEY)
		return false
	p.add_money(-price)
	var item := slot_item(slot)
	if slot == 0:
		p.armor = p.max_armor
	else:
		var was_owned := bool(p.weapons.owned.get(item, false))
		p.weapons.give(item, int(WeaponInventory.def(item)["pack"]))
		if not was_owned:
			p.select_weapon(slot)
	purchased.emit(item, price)
	return true


func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(_clock * 4.0)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, Color(GBAPalette.ORANGE, 0.35 + 0.4 * pulse), 2.0)
	draw_circle(Vector2.ZERO, radius - 2.0, Color(GBAPalette.ORANGE, 0.12))
	# sign plate with a pixel pistol
	var o := Vector2(-7, -radius - 12)
	draw_rect(Rect2(o, Vector2(14, 9)), GBAPalette.INK)
	draw_rect(Rect2(o + Vector2(1, 1), Vector2(12, 7)), GBAPalette.ORANGE)
	draw_rect(Rect2(o + Vector2(3, 3), Vector2(8, 2)), GBAPalette.INK)
	draw_rect(Rect2(o + Vector2(3, 5), Vector2(2, 2)), GBAPalette.INK)

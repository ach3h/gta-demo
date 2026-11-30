class_name SprayShop
extends Node2D
## Pay 'n' Spray style respray pad (gta6/01 §4.1 LM_SPRAY_W / LM_SPRAY_E, gta6/03 M1/M8).
## Drive the car onto the pad and stop (< 20 px/s): if no police unit currently sees the
## player the car is resprayed in `spray_time` seconds -> new colour, full repair, wanted
## level cleared, `cost` deducted (missions may set cost_override = 0). Refusals:
## "警察看着呢！", not enough money, or a mission refuse text (M8 Méndez).

signal sprayed(vehicle: VehicleController, shop: SprayShop)
signal refused(reason: String, shop: SprayShop)

const GROUP := "spray_shops"
const TEXT_SEEN := "警察看着呢！先甩开视线"
const TEXT_MONEY := "钱不够喷漆（$%d）"
const TEXT_SPRAYING := "喷漆中……"
const TEXT_DONE := "车换了个颜色，条子认不出了"

@export var shop_id: String = "LM_SPRAY"
@export var size: Vector2 = Vector2(64, 48)
@export var cost: int = 100
@export var spray_time: float = 2.0
## -1 = normal price; missions set 0 (M1) via cost_override.
var cost_override: int = -1
## Mission refuse text ("" = open).
var refuse_text: String = ""
var progress: float = 0.0
var busy_vehicle: VehicleController
var _cooldown: float = 0.0
var _refuse_timer: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group(GROUP)
	z_index = -1
	_rng.seed = hash(shop_id)


func get_rect() -> Rect2:
	return Rect2(global_position - size * 0.5, size)


func get_price() -> int:
	return cost if cost_override < 0 else cost_override


func _physics_process(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	_refuse_timer = maxf(0.0, _refuse_timer - delta)
	var player := get_tree().get_first_node_in_group("player") as PlayerController
	if player == null or not player.is_driving():
		progress = 0.0
		busy_vehicle = null
		return
	var v := player.current_vehicle
	if not get_rect().has_point(v.global_position) or _cooldown > 0.0:
		progress = 0.0
		busy_vehicle = null
		return
	if v.get_speed() > 20.0:
		progress = 0.0
		return
	var reason := check_refusal(player)
	if reason != "":
		progress = 0.0
		if _refuse_timer <= 0.0:
			_refuse_timer = 2.0
			refused.emit(reason, self)
		return
	busy_vehicle = v
	progress += delta
	if progress >= spray_time:
		finish(player)


func check_refusal(player: PlayerController) -> String:
	if refuse_text != "":
		return refuse_text
	var wm := WantedManager.find(get_tree())
	if wm and wm.level > 0 and wm.is_seen():
		return TEXT_SEEN
	if player.money < get_price():
		return TEXT_MONEY % get_price()
	return ""


func finish(player: PlayerController) -> void:
	var v := player.current_vehicle
	progress = 0.0
	busy_vehicle = null
	_cooldown = 4.0
	player.add_money(-get_price())
	var colors := GBAPalette.CAR_COLORS
	var col: Color = colors[_rng.randi_range(0, colors.size() - 1)]
	if col.is_equal_approx(v.body_color):
		col = colors[(colors.find(col) + 1) % colors.size()]
	v.respray(col)
	var wm := WantedManager.find(get_tree())
	if wm:
		wm.clear()
	sprayed.emit(v, self)


func _draw() -> void:
	## Pad marking: magenta dashed outline (palette v1.1 magenta = spray shop colour).
	var r := Rect2(-size * 0.5, size)
	for i in int(r.size.x / 8.0):
		draw_rect(Rect2(r.position + Vector2(i * 8, 0), Vector2(4, 1)), GBAPalette.MAGENTA)
		draw_rect(Rect2(r.position + Vector2(i * 8, r.size.y - 1), Vector2(4, 1)), GBAPalette.MAGENTA)
	for i in int(r.size.y / 8.0):
		draw_rect(Rect2(r.position + Vector2(0, i * 8), Vector2(1, 4)), GBAPalette.MAGENTA)
		draw_rect(Rect2(r.position + Vector2(r.size.x - 1, i * 8), Vector2(1, 4)), GBAPalette.MAGENTA)

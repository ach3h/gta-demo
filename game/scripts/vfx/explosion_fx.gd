class_name ExplosionFX
extends Node2D
## One-shot explosion: the art team's 6 frame smoke_explosion_sheet (12 fps) when present,
## otherwise a procedural palette particle burst. Frees itself when done.

const SHEET_ID := "smoke_explosion"

var _sprite: Sprite2D
var _time: float = 0.0
var _frames: int = 6
var _fps: float = 12.0


func _ready() -> void:
	z_index = 8
	# gta6/05 A2 / D1 / J2: boom, pedestrians within 320 px flee, 80 ms hit-stop
	AudioManager.play(get_tree(), "explosion", global_position, AudioManager.PRIO_EXPLOSION)
	PedestrianAI.panic_around(get_tree(), global_position, PedestrianAI.EXPLOSION_RADIUS)
	TimeFX.hit(get_tree(), 80)
	var entry := ArtLibrary.manifest_entry(SHEET_ID) if ArtLibrary.enabled else {}
	var path := String(entry.get("path", ""))
	if path != "" and ResourceLoader.exists(path):
		_sprite = Sprite2D.new()
		_sprite.texture = load(path)
		_frames = int(entry.get("hframes", 6))
		_sprite.hframes = _frames
		_sprite.scale = Vector2(2, 2)
		add_child(_sprite)
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.amount = 24
	p.lifetime = 0.6
	p.explosiveness = 1.0
	p.spread = 180.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 30.0
	p.initial_velocity_max = 90.0
	p.scale_amount_min = 2.0
	p.scale_amount_max = 4.0
	p.color = GBAPalette.ORANGE
	p.emitting = true
	add_child(p)


func _process(delta: float) -> void:
	_time += delta
	if _sprite:
		_sprite.frame = mini(int(_time * _fps), _frames - 1)
	if _time > maxf(float(_frames) / _fps, 0.7):
		queue_free()

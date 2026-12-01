class_name SheetFX
extends Sprite2D
## One-shot sprite-sheet animation (art v1.2 VFX: muzzle flash, hit spark, drift smoke).
## Plays `hframes` frames at `fps` then frees itself. Optional drift velocity / fade.

var fps: float = 12.0
var drift_velocity: Vector2 = Vector2.ZERO
var _t: float = 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _process(delta: float) -> void:
	_t += delta
	position += drift_velocity * delta
	var f := int(_t * fps)
	if f >= hframes:
		queue_free()
		return
	frame = f

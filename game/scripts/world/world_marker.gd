class_name WorldMarker
extends Node2D
## Pulsing ground ring (mission givers / triggers / objectives, gta6/04 §6: yellow ring,
## mission giver letter). Purely visual.

@export var radius: float = 24.0
@export var color: Color = GBAPalette.YELLOW
@export var label: String = ""
var _clock: float = 0.0


func _ready() -> void:
	z_index = 1


func _process(delta: float) -> void:
	_clock += delta
	queue_redraw()


func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(_clock * 4.0)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, Color(color, 0.55 + 0.35 * pulse), 2.0)
	draw_arc(Vector2.ZERO, radius * (0.55 + 0.15 * pulse), 0.0, TAU, 24, Color(color, 0.35), 1.0)
	if label != "":
		var font := get_tree().root.get_theme_default_font()
		draw_string(font, Vector2(-4, -radius - 3), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, color)

class_name UIStyle
extends RefCounted
## Pixel menu look shared by the title screen and the pause menu (palette colours, 1 px
## borders, Fusion Pixel 12 px). Buttons work with keyboard focus, mouse and touch.

const FONT_SIZE := 12
const NEON_PINK := Color8(0xff, 0x5f, 0xa2)
const MIAMI_CYAN := Color8(0x2c, 0xe8, 0xf5)


static func box(bg: Color, border: Color, width: int = 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 1
	sb.content_margin_bottom = 2
	sb.anti_aliasing = false
	return sb


static func button(text: String, min_width: float = 148.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_width, 17)
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_size_override("font_size", FONT_SIZE)
	b.add_theme_stylebox_override("normal", box(Color(GBAPalette.INK, 0.88), GBAPalette.STEEL))
	b.add_theme_stylebox_override("hover", box(Color(GBAPalette.UI_BG, 0.95), NEON_PINK))
	b.add_theme_stylebox_override("focus", box(Color(GBAPalette.UI_BG, 0.0), NEON_PINK))
	b.add_theme_stylebox_override("pressed", box(Color(NEON_PINK, 0.85), GBAPalette.WHITE))
	b.add_theme_stylebox_override("disabled", box(Color(GBAPalette.INK, 0.7), GBAPalette.SLATE))
	b.add_theme_color_override("font_color", GBAPalette.WHITE)
	b.add_theme_color_override("font_hover_color", GBAPalette.UI_STAR)
	b.add_theme_color_override("font_focus_color", GBAPalette.UI_STAR)
	b.add_theme_color_override("font_pressed_color", GBAPalette.INK)
	b.add_theme_color_override("font_disabled_color", GBAPalette.SLATE)
	return b


static func label(text: String, col: Color = GBAPalette.WHITE, size: int = FONT_SIZE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", GBAPalette.INK)
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


static func panel() -> PanelContainer:
	var p := PanelContainer.new()
	var sb := box(Color(GBAPalette.INK, 0.92), NEON_PINK)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", sb)
	return p


static func settings_rows() -> Array[Dictionary]:
	## [{id, text}] for the settings page (shared by the title screen and pause menu).
	var rows: Array[Dictionary] = []
	rows.append({"id": "volume", "text": "主音量  %d%%" % int(roundf(GameSettings.master_volume * 100.0))})
	rows.append({"id": "mute", "text": "静音  %s" % ("开" if GameSettings.muted else "关")})
	rows.append({"id": "shake", "text": "震屏  %s" % ("开" if GameSettings.screen_shake else "关")})
	rows.append({"id": "touch", "text": "触屏操作  %s" % GameSettings.touch_mode_label()})
	rows.append({"id": "perf", "text": "性能面板  %s" % ("开" if GameSettings.show_perf else "关")})
	rows.append({"id": "time_mode", "text": "时段  %s" % GameSettings.time_mode_label()})
	rows.append({"id": "night_fx", "text": "夜景特效  %s" % ("开" if GameSettings.night_fx else "关")})
	return rows


static func apply_setting(id: String) -> void:
	match id:
		"volume":
			var v := roundf(GameSettings.master_volume * 5.0) + 1.0
			GameSettings.master_volume = 0.0 if v > 5.0 else v / 5.0
		"mute":
			GameSettings.muted = not GameSettings.muted
		"shake":
			GameSettings.screen_shake = not GameSettings.screen_shake
		"touch":
			GameSettings.next_touch_mode()
		"perf":
			GameSettings.show_perf = not GameSettings.show_perf
		"time_mode":
			GameSettings.next_time_mode()
		"night_fx":
			GameSettings.night_fx = not GameSettings.night_fx
	AudioManager.apply_volumes()
	GameSettings.save()


const SETTING_IDS: Array[String] = ["volume", "mute", "shake", "touch", "perf", "time_mode", "night_fx"]


const CONTROL_LINES: Array[String] = [
	"WASD/方向键  移动 · 驾驶",
	"Shift  奔跑      空格  手刹",
	"E/F  上下车 · 互动   C  换人",
	"J/Ctrl/鼠标左键  开火",
	"1-5/滚轮/Tab  切换武器   R  换弹",
	"G  载具支线（出租 / 急救 / 治安）",
	"Q/H  警笛 · 喇叭   F6  帮助",
	"Esc/P  暂停   F7  性能面板",
]

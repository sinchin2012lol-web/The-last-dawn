extends RefCounted
class_name UITheme
## Общий стиль интерфейса: тёмное стекло, ржавая латунь, приглушённый текст.

const BG := Color(0.055, 0.06, 0.065, 0.9)
const BG_SOFT := Color(0.08, 0.085, 0.09, 0.82)
const BORDER := Color(0.62, 0.55, 0.42, 0.75)
const ACCENT := Color(0.95, 0.72, 0.4)
const TEXT := Color(0.88, 0.86, 0.82)
const DIM := Color(0.6, 0.58, 0.54)
const BAD := Color(0.86, 0.36, 0.32)
const GOOD := Color(0.58, 0.82, 0.55)
const WARN := Color(0.93, 0.72, 0.35)
const PICKUP := Color(0.68, 0.85, 0.96)

const STAT_COLORS := {
	"health": Color(0.82, 0.3, 0.28),
	"food": Color(0.85, 0.62, 0.3),
	"water": Color(0.36, 0.66, 0.86),
	"energy": Color(0.82, 0.8, 0.36),
	"warmth": Color(0.88, 0.52, 0.28),
	"morale": Color(0.62, 0.5, 0.82),
	"dog_health": Color(0.82, 0.3, 0.28),
	"dog_food": Color(0.85, 0.62, 0.3),
	"dog_trust": Color(0.55, 0.78, 0.62),
}

const STAT_NAMES := {
	"health": "Здоровье",
	"food": "Сытость",
	"water": "Жажда",
	"energy": "Энергия",
	"warmth": "Тепло",
	"morale": "Мораль",
	"dog_health": "Здоровье",
	"dog_food": "Сытость",
	"dog_trust": "Доверие",
}


static func panel_style(bg: Color = BG, border: Color = BORDER, border_width: int = 2) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(2)
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	style.content_margin_top = 14.0
	style.content_margin_bottom = 14.0
	return style


static func label(text: String, size: int = 16, color: Color = TEXT) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	return lbl


static func wrap_label(text: String, size: int = 16, color: Color = TEXT) -> Label:
	var lbl := label(text, size, color)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.custom_minimum_size = Vector2(560, 0)
	return lbl


static func make_button(text: String, size: int = 19, width: float = 320.0) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(width, 44.0)
	button.add_theme_font_size_override("font_size", size)
	button.add_theme_color_override("font_color", TEXT)
	button.add_theme_color_override("font_hover_color", ACCENT)
	button.add_theme_color_override("font_pressed_color", ACCENT)
	button.add_theme_color_override("font_disabled_color", Color(0.45, 0.44, 0.42))
	button.add_theme_stylebox_override("normal", _btn_style(Color(0.11, 0.115, 0.12, 0.9), Color(0.32, 0.3, 0.27)))
	button.add_theme_stylebox_override("hover", _btn_style(Color(0.16, 0.15, 0.13, 0.95), BORDER))
	button.add_theme_stylebox_override("pressed", _btn_style(Color(0.2, 0.18, 0.14, 1.0), ACCENT))
	button.add_theme_stylebox_override("disabled", _btn_style(Color(0.08, 0.08, 0.08, 0.7), Color(0.2, 0.2, 0.2)))
	button.add_theme_stylebox_override("focus", _btn_style(Color(0, 0, 0, 0), ACCENT))
	return button


static func _btn_style(bg: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(2)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	return style


static func color_for_kind(kind: String) -> Color:
	match kind:
		"bad":
			return BAD
		"good":
			return GOOD
		"warn":
			return WARN
		"pickup":
			return PICKUP
		"story":
			return ACCENT
		_:
			return TEXT


static func clear(node: Node) -> void:
	for child in node.get_children():
		child.queue_free()


static func spacer(height: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, height)
	return c


static func separator() -> ColorRect:
	var rect := ColorRect.new()
	rect.color = Color(0.4, 0.37, 0.31, 0.5)
	rect.custom_minimum_size = Vector2(0, 1)
	return rect

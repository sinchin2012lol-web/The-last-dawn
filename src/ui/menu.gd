extends Control
class_name MainMenu
## Главное меню: рассвет над городом, крупный логотип, понятные кнопки
## и настройки по разделам (звук, управление, графика).

signal new_game_requested(difficulty: String)
signal continue_requested()
signal quit_requested()
signal settings_changed()

const PANEL_W := 430.0

var _backdrop: MenuBackdrop
var _continue_button: Button
var _play_button: Button
var _status_line: Label
var _title_a: Label
var _title_b: Label
var _rule: ColorRect
var _menu_time := 0.0
var _difficulty_chip: Label
var _sub_layer: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()


func _process(delta: float) -> void:
	_menu_time += delta
	# дыхание логотипа и пульс линии под ним
	if _title_a != null:
		var glow := 0.9 + 0.1 * sin(_menu_time * 1.1)
		_title_a.modulate = Color(1.0, glow, glow * 0.94, 1.0)
	if _title_b != null:
		_title_b.modulate = Color(1.0, 1.0, 1.0, 0.88 + 0.12 * sin(_menu_time * 1.1 + 0.6))
	if _rule != null:
		_rule.color = Color(1.0, 0.7, 0.38, 0.35 + 0.25 * sin(_menu_time * 1.6))


# =====================================================================
#  Каркас
# =====================================================================

func _build() -> void:
	_backdrop = MenuBackdrop.new()
	_backdrop.name = "Backdrop"
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_backdrop)

	_vignette()

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 96)
	margin.add_theme_constant_override("margin_right", 72)
	margin.add_theme_constant_override("margin_top", 64)
	margin.add_theme_constant_override("margin_bottom", 56)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 48)
	columns.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(columns)

	columns.add_child(_left_column())
	columns.add_child(_right_column())

	_sub_layer = Control.new()
	_sub_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sub_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sub_layer.visible = false
	add_child(_sub_layer)


func _vignette() -> void:
	# тёмные края, чтобы текст читался на любом фоне
	var left := ColorRect.new()
	left.color = Color(0.02, 0.025, 0.03, 0.72)
	left.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	left.offset_right = 760
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(left)

	var top := ColorRect.new()
	top.color = Color(0.02, 0.025, 0.03, 0.45)
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = 120
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)

	var bottom := ColorRect.new()
	bottom.color = Color(0.015, 0.018, 0.022, 0.6)
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -110
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bottom)


func _left_column() -> Control:
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(PANEL_W, 0)
	column.add_theme_constant_override("separation", 6)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var place := UITheme.label("БУТУРЛИНОВКА · ВОРОНЕЖСКАЯ ОБЛАСТЬ", 12, Color(0.72, 0.62, 0.48))
	place.add_theme_constant_override("outline_size", 4)
	place.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	column.add_child(place)

	column.add_child(UITheme.spacer(10))

	_title_a = UITheme.label("ПОСЛЕДНИЙ", 66, Color(1.0, 0.8, 0.46))
	_title_a.add_theme_constant_override("outline_size", 10)
	_title_a.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	column.add_child(_title_a)

	_title_b = UITheme.label("РАССВЕТ", 66, Color(0.95, 0.92, 0.88))
	_title_b.add_theme_constant_override("outline_size", 10)
	_title_b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	column.add_child(_title_b)

	_rule = ColorRect.new()
	_rule.color = Color(1.0, 0.7, 0.38, 0.55)
	_rule.custom_minimum_size = Vector2(300, 2)
	_rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_rule)

	column.add_child(UITheme.spacer(4))

	var tagline := UITheme.label("ГОРОД, КОТОРЫЙ ЕЩЁ ДЫШИТ", 12, Color(0.9, 0.58, 0.3))
	tagline.add_theme_constant_override("outline_size", 4)
	tagline.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	column.add_child(tagline)

	column.add_child(UITheme.spacer(6))

	var slogan := UITheme.label("«Иногда надежда — единственное, что остаётся...»", 15, Color(0.78, 0.72, 0.64))
	slogan.add_theme_constant_override("outline_size", 4)
	slogan.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	column.add_child(slogan)

	column.add_child(UITheme.spacer(22))

	_play_button = _menu_button("ИГРАТЬ", "новая история", true)
	_play_button.pressed.connect(_on_new_game)
	column.add_child(_play_button)

	_continue_button = _menu_button("ПРОДОЛЖИТЬ", "загрузить сохранение", false)
	_continue_button.disabled = not GameState.has_save()
	_continue_button.pressed.connect(func() -> void: continue_requested.emit())
	column.add_child(_continue_button)

	var diff := _menu_button("СЛОЖНОСТЬ", "", false)
	diff.pressed.connect(_open_difficulty)
	column.add_child(diff)

	var settings := _menu_button("НАСТРОЙКИ", "звук · мышь · графика", false)
	settings.pressed.connect(_open_settings)
	column.add_child(settings)

	var about := _menu_button("ОБ ИГРЕ", "", false)
	about.pressed.connect(_open_about)
	column.add_child(about)

	var quit := _menu_button("ВЫХОД", "", false)
	quit.pressed.connect(func() -> void: quit_requested.emit())
	column.add_child(quit)

	column.add_child(UITheme.spacer(18))

	_difficulty_chip = UITheme.label("", 13, Color(0.66, 0.6, 0.52))
	_difficulty_chip.add_theme_constant_override("outline_size", 4)
	_difficulty_chip.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	column.add_child(_difficulty_chip)

	_status_line = UITheme.label("", 13, Color(0.62, 0.58, 0.52))
	_status_line.add_theme_constant_override("outline_size", 4)
	_status_line.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	column.add_child(_status_line)

	var version := UITheme.label("версия 0.5.1 · Godot 4.4 · офлайн", 12, Color(0.5, 0.48, 0.44))
	version.add_theme_constant_override("outline_size", 4)
	version.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	column.add_child(version)

	return column


func _right_column() -> Control:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_END
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.panel_style(Color(0.05, 0.055, 0.065, 0.82), Color(0.55, 0.47, 0.34, 0.65), 1))
	card.custom_minimum_size = Vector2(320, 0)
	card.size_flags_horizontal = Control.SIZE_SHRINK_END
	column.add_child(card)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	card.add_child(box)

	var header := UITheme.label("СВОДКА", 12, Color(0.7, 0.6, 0.45))
	box.add_child(header)
	box.add_child(UITheme.separator())

	var lines := [
		"Дом: ул. Дорожная, 20",
		"Квартира на первом этаже",
		"Собака: немецкая овчарка во дворе",
		"Мост эвакуации: север города",
	]
	for line in lines:
		box.add_child(UITheme.label(line, 13, Color(0.78, 0.76, 0.72)))

	box.add_child(UITheme.spacer(6))
	box.add_child(UITheme.label("Совет: ночью на улицу лучше не выходить.", 12, Color(0.62, 0.58, 0.5)))
	return column


# =====================================================================
#  Кнопки и заголовки
# =====================================================================

func _menu_button(text: String, hint: String, accent: bool) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(PANEL_W, 46)
	button.add_theme_font_size_override("font_size", 20)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.text = ("▸  " + text) if accent else ("   " + text)
	button.add_theme_color_override("font_color", Color(1.0, 0.9, 0.72) if accent else UITheme.TEXT)
	button.add_theme_color_override("font_hover_color", UITheme.ACCENT)
	button.add_theme_color_override("font_pressed_color", UITheme.ACCENT)
	button.add_theme_color_override("font_disabled_color", Color(0.42, 0.41, 0.39))
	button.add_theme_stylebox_override("normal", _row_style(Color(0.07, 0.075, 0.085, 0.72), Color(0.3, 0.27, 0.22, 0.55) if accent else Color(0.22, 0.21, 0.19, 0.35)))
	button.add_theme_stylebox_override("hover", _row_style(Color(0.14, 0.125, 0.1, 0.92), UITheme.ACCENT))
	button.add_theme_stylebox_override("pressed", _row_style(Color(0.2, 0.17, 0.12, 0.95), UITheme.ACCENT))
	button.add_theme_stylebox_override("disabled", _row_style(Color(0.06, 0.06, 0.065, 0.6), Color(0.18, 0.18, 0.18, 0.4)))
	button.add_theme_stylebox_override("focus", _row_style(Color(0, 0, 0, 0), UITheme.ACCENT))
	if hint != "":
		button.tooltip_text = hint
	return button


func _row_style(bg: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.border_width_left = 3
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.border_width_right = 1
	style.set_corner_radius_all(2)
	style.content_margin_left = 18.0
	style.content_margin_right = 12.0
	style.content_margin_top = 9.0
	style.content_margin_bottom = 9.0
	return style


func _card(title: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.panel_style(Color(0.055, 0.06, 0.07, 0.96), Color(0.5, 0.43, 0.32, 0.7), 1))
	panel.custom_minimum_size = Vector2(430, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)

	if title != "":
		var header := UITheme.label(title, 12, Color(0.72, 0.62, 0.46))
		box.add_child(header)
		box.add_child(UITheme.separator())
	return box


# =====================================================================
#  Состояние
# =====================================================================

func refresh() -> void:
	if _continue_button != null:
		_continue_button.disabled = not GameState.has_save()
	if _play_button != null and _play_button.is_inside_tree():
		_play_button.grab_focus()
	_refresh_labels()
	if _sub_layer != null:
		_sub_layer.visible = false
		UITheme.clear(_sub_layer)


func _refresh_labels() -> void:
	if _difficulty_chip == null:
		return
	var cfg: Dictionary = GameState.difficulty_cfg()
	_difficulty_chip.text = "Сложность: %s" % String(cfg.get("name", ""))
	var meta := _save_meta()
	if meta.is_empty():
		_status_line.text = "Сохранения нет — начни новую историю."
	else:
		_status_line.text = "Сохранение: день %d, %s · %s" % [
			int(meta.get("day", 1)), _format_time(float(meta.get("time", 8.0))),
			_difficulty_name(String(meta.get("difficulty", "normal"))),
		]


func _format_time(value: float) -> String:
	var hours := int(floor(value))
	var minutes := int((value - float(hours)) * 60.0)
	return "%02d:%02d" % [hours, minutes]


func _difficulty_name(id: String) -> String:
	var cfg: Dictionary = GameState.DIFFICULTIES.get(id, {})
	return String(cfg.get("name", id))


func _save_meta() -> Dictionary:
	if not FileAccess.file_exists(GameState.SAVE_PATH):
		return {}
	var f := FileAccess.open(GameState.SAVE_PATH, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	var data: Dictionary = parsed
	return data


func _on_new_game() -> void:
	new_game_requested.emit(GameState.difficulty)


# =====================================================================
#  Подпанели
# =====================================================================

func _open_sub_panel(title: String, width: float = 620.0) -> VBoxContainer:
	UITheme.clear(_sub_layer)
	_sub_layer.visible = true

	var dim := ColorRect.new()
	dim.color = Color(0.015, 0.02, 0.025, 0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_sub_layer.add_child(dim)

	var center_box := CenterContainer.new()
	center_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sub_layer.add_child(center_box)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.panel_style(Color(0.06, 0.065, 0.075, 0.97), Color(0.6, 0.5, 0.35, 0.8), 1))
	panel.custom_minimum_size = Vector2(width, 0)
	center_box.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)

	var header_row := HBoxContainer.new()
	box.add_child(header_row)
	var header := UITheme.label(title.to_upper(), 22, UITheme.ACCENT)
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(header)
	var close := Button.new()
	close.text = "✕"
	close.custom_minimum_size = Vector2(38, 34)
	close.add_theme_font_size_override("font_size", 18)
	close.pressed.connect(_close_sub_panel)
	header_row.add_child(close)

	box.add_child(UITheme.separator())
	return box


func _close_sub_panel() -> void:
	_sub_layer.visible = false
	UITheme.clear(_sub_layer)


func _back_button(box: VBoxContainer) -> void:
	box.add_child(UITheme.spacer(6))
	var back := UITheme.make_button("← Назад", 17, 200)
	back.pressed.connect(_close_sub_panel)
	box.add_child(back)


# =====================================================================
#  Сложность
# =====================================================================

func _open_difficulty() -> void:
	var box := _open_sub_panel("Сложность", 700.0)
	var hint := UITheme.label("Выбери, насколько суровым будет город.", 14, UITheme.DIM)
	box.add_child(hint)
	box.add_child(UITheme.spacer(4))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)

	for key in GameState.DIFFICULTIES.keys():
		var id := String(key)
		var cfg: Dictionary = GameState.DIFFICULTIES[id]
		var card := Button.new()
		card.custom_minimum_size = Vector2(206, 150)
		card.text = "%s\n\n%s" % [String(cfg.get("name", id)).to_upper(), String(cfg.get("desc", ""))]
		card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.add_theme_font_size_override("font_size", 14)
		card.alignment = HORIZONTAL_ALIGNMENT_CENTER
		var selected := id == GameState.difficulty
		card.add_theme_color_override("font_color", UITheme.ACCENT if selected else UITheme.TEXT)
		card.add_theme_stylebox_override("normal", _row_style(
			Color(0.12, 0.11, 0.09, 0.95) if selected else Color(0.07, 0.075, 0.08, 0.9),
			UITheme.ACCENT if selected else Color(0.24, 0.23, 0.2, 0.8)))
		card.add_theme_stylebox_override("hover", _row_style(Color(0.16, 0.14, 0.11, 0.98), UITheme.ACCENT))
		card.add_theme_stylebox_override("pressed", _row_style(Color(0.2, 0.17, 0.12, 1.0), UITheme.ACCENT))
		card.pressed.connect(func() -> void:
			GameState.difficulty = id
			GameState.save_settings()
			_refresh_labels()
			_close_sub_panel())
		row.add_child(card)

	_back_button(box)


# =====================================================================
#  Настройки
# =====================================================================

func _open_settings() -> void:
	var box := _open_sub_panel("Настройки", 660.0)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(600, 430)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(column)

	# --- звук ---
	column.add_child(_section("ЗВУК"))
	column.add_child(_slider("Общая громкость", GameState.master_volume, 0.0, 1.0, 0.05, "%",
		func(value: float) -> void:
			GameState.master_volume = value
			SFX.apply_volume(value)
			GameState.save_settings()
			settings_changed.emit()))

	# --- управление ---
	column.add_child(UITheme.spacer(6))
	column.add_child(_section("УПРАВЛЕНИЕ"))
	column.add_child(_slider("Чувствительность мыши", GameState.mouse_sensitivity, 0.05, 0.8, 0.01, "x",
		func(value: float) -> void:
			GameState.mouse_sensitivity = value
			GameState.save_settings()))
	column.add_child(_toggle("Инвертировать мышь по вертикали", GameState.invert_y,
		func(pressed: bool) -> void:
			GameState.invert_y = pressed
			GameState.save_settings()))
	column.add_child(_toggle("Подсказки по управлению", GameState.show_hints,
		func(pressed: bool) -> void:
			GameState.show_hints = pressed
			GameState.save_settings()))

	# --- графика ---
	column.add_child(UITheme.spacer(6))
	column.add_child(_section("ГРАФИКА"))
	var quality_names := ["НИЗКОЕ", "СРЕДНЕЕ", "ВЫСОКОЕ"]
	var quality_row := HBoxContainer.new()
	quality_row.add_theme_constant_override("separation", 8)
	column.add_child(quality_row)
	for i in range(3):
		var level := i
		var btn := UITheme.make_button(quality_names[i], 15, 190)
		btn.toggle_mode = true
		btn.button_pressed = GameState.graphics_quality == level
		btn.pressed.connect(func() -> void:
			GameState.graphics_quality = level
			GameState.save_settings()
			var index := 0
			for child in quality_row.get_children():
				if child is Button:
					(child as Button).button_pressed = index == level
				index += 1
			settings_changed.emit())
		quality_row.add_child(btn)
	column.add_child(UITheme.label("Высокое — объёмный туман, отражения и мягкие тени. Среднее — без отражений. Низкое — для слабых ПК.", 12, UITheme.DIM))

	column.add_child(_slider("Яркость", GameState.brightness, 0.7, 1.4, 0.02, "x",
		func(value: float) -> void:
			GameState.brightness = value
			GameState.save_settings()
			settings_changed.emit()))

	column.add_child(_slider("Угол обзора", GameState.fov, 65.0, 100.0, 1.0, "°",
		func(value: float) -> void:
			GameState.fov = value
			GameState.save_settings()
			settings_changed.emit()))

	var fullscreen := _toggle("Полный экран", DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN,
		func(pressed: bool) -> void:
			DisplayServer.window_set_mode(
				DisplayServer.WINDOW_MODE_FULLSCREEN if pressed else DisplayServer.WINDOW_MODE_WINDOWED))
	column.add_child(fullscreen)

	var vsync := _toggle("Вертикальная синхронизация", DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED,
		func(pressed: bool) -> void:
			DisplayServer.window_set_vsync_mode(
				DisplayServer.VSYNC_ENABLED if pressed else DisplayServer.VSYNC_DISABLED))
	column.add_child(vsync)

	_back_button(box)


func _section(title: String) -> Control:
	var wrapper := VBoxContainer.new()
	wrapper.add_theme_constant_override("separation", 4)
	wrapper.add_child(UITheme.label(title, 12, Color(0.72, 0.62, 0.46)))
	wrapper.add_child(UITheme.separator())
	return wrapper


func _slider(title: String, value: float, min_value: float, max_value: float, step: float,
		suffix: String, on_change: Callable) -> Control:
	var wrapper := VBoxContainer.new()
	wrapper.add_theme_constant_override("separation", 2)
	var label := UITheme.label("", 14, UITheme.TEXT)
	var suffix_text := "%" if suffix == "%" else (" " + suffix)
	var update := func(v: float) -> void:
		label.text = "%s    %s%s" % [title, str(snappedf(v, step)), suffix_text]
	update.call(value)
	wrapper.add_child(label)

	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.value = value
	slider.custom_minimum_size = Vector2(560, 22)
	slider.value_changed.connect(func(v: float) -> void:
		update.call(v)
		on_change.call(v))
	wrapper.add_child(slider)
	return wrapper


func _toggle(title: String, pressed: bool, on_change: Callable) -> CheckButton:
	var toggle := CheckButton.new()
	toggle.text = title
	toggle.button_pressed = pressed
	toggle.add_theme_font_size_override("font_size", 14)
	toggle.add_theme_color_override("font_color", UITheme.TEXT)
	toggle.toggled.connect(func(value: bool) -> void: on_change.call(value))
	return toggle


# =====================================================================
#  Об игре
# =====================================================================

func _open_about() -> void:
	var box := _open_sub_panel("Об игре", 660.0)
	var text := UITheme.wrap_label(
		"«Последний рассвет» — история десятилетнего Мирона. Он остался один в Бутурлиновке, "
		+ "где больше нет света, воды и взрослых: только пустые квартиры, выбитые окна "
		+ "и собака во дворе на Дорожной.\n\n"
		+ "В квартире есть подвал: там темно, лампы мигают и щёлкают, зато на полках — банки. "
		+ "Фонарик найдётся в кармане.\n\n"
		+ "Ищи припасы, обустраивай убежище, прячься от грабителей и обстрелов. "
		+ "Покорми овчарку — и она пойдёт за тобой до моста на севере города.\n\n"
		+ "Город — стилизованная Бутурлиновка: площадь Воли со Спасо-Преображенским собором "
		+ "и РДК «Октябрь», улицы Ленина, Красная, Дорожная, переулок 9 Января с «Арбатом», "
		+ "райбольница, рынок, ЛВЗ, элеватор, парк «Графский» и река Осередь.\n\n"
		+ "Версия 0.5.1. Движок Godot 4.4. Игра работает офлайн.",
		15, UITheme.TEXT)
	text.custom_minimum_size = Vector2(600, 0)
	box.add_child(text)
	box.add_child(UITheme.spacer(8))
	box.add_child(_section("УПРАВЛЕНИЕ"))
	box.add_child(UITheme.wrap_label(
		"WASD — идти · Shift — бежать · Ctrl — красться · Space — прыжок\n"
		+ "E — взаимодействие · ЛКМ — удар/выстрел · F — фонарик · Q — быстрый предмет\n"
		+ "X — позвать собаку · Tab — рюкзак и крафт · M — карта · B — убежище · Esc — пауза",
		14, Color(0.8, 0.78, 0.74)))
	_back_button(box)

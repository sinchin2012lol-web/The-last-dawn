extends Control
class_name MainMenu
## Главное меню, выбор сложности, настройки, об игре.

signal new_game_requested(difficulty: String)
signal continue_requested()
signal quit_requested()

var _center: VBoxContainer
var _sub_layer: Control
var _difficulty_label: Label
var _continue_button: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.035, 0.04, 0.05, 1.0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var dawn := ColorRect.new()
	dawn.color = Color(0.55, 0.28, 0.12, 0.18)
	dawn.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	dawn.offset_top = -220
	dawn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dawn)

	var center_box := CenterContainer.new()
	center_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center_box)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.panel_style(Color(0.06, 0.065, 0.075, 0.92), UITheme.BORDER, 2))
	panel.custom_minimum_size = Vector2(560, 0)
	center_box.add_child(panel)

	_center = VBoxContainer.new()
	_center.add_theme_constant_override("separation", 10)
	panel.add_child(_center)

	var title := UITheme.label("ПОСЛЕДНИЙ РАССВЕТ", 44, UITheme.ACCENT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center.add_child(title)

	var subtitle := UITheme.label("иногда надежда — единственное, что остаётся...", 15, UITheme.DIM)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center.add_child(subtitle)

	_center.add_child(UITheme.spacer(18))

	var new_btn := UITheme.make_button("Новая игра", 21, 420)
	new_btn.pressed.connect(_on_new_game)
	_center.add_child(new_btn)

	_continue_button = UITheme.make_button("Продолжить", 21, 420)
	_continue_button.disabled = not GameState.has_save()
	_continue_button.pressed.connect(func() -> void: continue_requested.emit())
	_center.add_child(_continue_button)

	var diff_btn := UITheme.make_button("Выбор сложности", 21, 420)
	diff_btn.pressed.connect(_open_difficulty)
	_center.add_child(diff_btn)

	var settings_btn := UITheme.make_button("Настройки", 21, 420)
	settings_btn.pressed.connect(_open_settings)
	_center.add_child(settings_btn)

	var about_btn := UITheme.make_button("Об игре", 21, 420)
	about_btn.pressed.connect(_open_about)
	_center.add_child(about_btn)

	var quit_btn := UITheme.make_button("Выход", 21, 420)
	quit_btn.pressed.connect(func() -> void: quit_requested.emit())
	_center.add_child(quit_btn)

	_center.add_child(UITheme.spacer(10))
	_difficulty_label = UITheme.label("", 14, UITheme.DIM)
	_difficulty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center.add_child(_difficulty_label)
	_refresh_difficulty_label()

	_sub_layer = Control.new()
	_sub_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sub_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sub_layer.visible = false
	add_child(_sub_layer)


func _refresh_difficulty_label() -> void:
	var cfg: Dictionary = GameState.difficulty_cfg()
	_difficulty_label.text = "Сложность: %s" % String(cfg.get("name", ""))


func refresh() -> void:
	if _continue_button != null:
		_continue_button.disabled = not GameState.has_save()
	_refresh_difficulty_label()
	if _sub_layer != null:
		_sub_layer.visible = false


func _on_new_game() -> void:
	new_game_requested.emit(GameState.difficulty)


# =====================================================================
#  Подпанели
# =====================================================================

func _open_sub_panel(title: String) -> VBoxContainer:
	UITheme.clear(_sub_layer)
	_sub_layer.visible = true

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.03, 0.75)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_sub_layer.add_child(dim)

	var center_box := CenterContainer.new()
	center_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sub_layer.add_child(center_box)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.panel_style(Color(0.07, 0.075, 0.085, 0.97), UITheme.BORDER, 2))
	panel.custom_minimum_size = Vector2(620, 0)
	center_box.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)

	var header := UITheme.label(title, 28, UITheme.ACCENT)
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(header)
	box.add_child(UITheme.separator())

	var back := UITheme.make_button("Назад", 18, 200)
	back.pressed.connect(func() -> void:
		_sub_layer.visible = false
		UITheme.clear(_sub_layer))
	box.add_child(back)
	return box


func _open_difficulty() -> void:
	var box := _open_sub_panel("Выбор сложности")
	for key in GameState.DIFFICULTIES.keys():
		var id := String(key)
		var cfg: Dictionary = GameState.DIFFICULTIES[id]
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 2)
		var btn := UITheme.make_button("%s — %s" % [String(cfg.get("name", id)), String(cfg.get("desc", ""))], 17, 560)
		btn.pressed.connect(func() -> void:
			GameState.difficulty = id
			GameState.save_settings()
			_refresh_difficulty_label()
			_sub_layer.visible = false
			UITheme.clear(_sub_layer))
		row.add_child(btn)
		box.add_child(row)


func _open_settings() -> void:
	var box := _open_sub_panel("Настройки")

	var volume_label := UITheme.label("Громкость: %d%%" % int(GameState.master_volume * 100.0), 17)
	box.add_child(volume_label)
	var volume := HSlider.new()
	volume.min_value = 0.0
	volume.max_value = 1.0
	volume.step = 0.05
	volume.value = GameState.master_volume
	volume.custom_minimum_size = Vector2(560, 24)
	volume.value_changed.connect(func(value: float) -> void:
		GameState.master_volume = value
		volume_label.text = "Громкость: %d%%" % int(value * 100.0)
		SFX.apply_volume(value)
		GameState.save_settings())
	box.add_child(volume)

	var sens_label := UITheme.label("Чувствительность мыши: %.2f" % GameState.mouse_sensitivity, 17)
	box.add_child(sens_label)
	var sens := HSlider.new()
	sens.min_value = 0.05
	sens.max_value = 0.6
	sens.step = 0.01
	sens.value = GameState.mouse_sensitivity
	sens.custom_minimum_size = Vector2(560, 24)
	sens.value_changed.connect(func(value: float) -> void:
		GameState.mouse_sensitivity = value
		sens_label.text = "Чувствительность мыши: %.2f" % value
		GameState.save_settings())
	box.add_child(sens)

	var invert := CheckButton.new()
	invert.text = "Инвертировать мышь по вертикали"
	invert.button_pressed = GameState.invert_y
	invert.add_theme_font_size_override("font_size", 17)
	invert.toggled.connect(func(pressed: bool) -> void:
		GameState.invert_y = pressed
		GameState.save_settings())
	box.add_child(invert)

	var hints := CheckButton.new()
	hints.text = "Показывать подсказки по управлению"
	hints.button_pressed = GameState.show_hints
	hints.add_theme_font_size_override("font_size", 17)
	hints.toggled.connect(func(pressed: bool) -> void:
		GameState.show_hints = pressed
		GameState.save_settings())
	box.add_child(hints)


func _open_about() -> void:
	var box := _open_sub_panel("Об игре")
	var text := UITheme.wrap_label(
		"«Последний рассвет» — история десятилетнего Мирона, который остался один в городе, "
		+ "где больше нет света, воды и взрослых.\n\n"
		+ "Ищите припасы, обустраивайте убежище, прячьтесь от грабителей и обстрелов. "
		+ "А ещё — покормите собаку во дворе. Она запомнит это навсегда.\n\n"
		+ "Версия 0.1 (первая играбельная). Движок Godot 4.4.\n\n"
		+ "Управление: WASD — движение, Shift — бег, Ctrl — красться, E — действие, "
		+ "Tab — рюкзак, M — карта, F — фонарик, ЛКМ — удар/выстрел, Q — быстрый предмет, "
		+ "X — позвать собаку, B — убежище рядом, Esc — пауза.",
		16, UITheme.TEXT)
	text.custom_minimum_size = Vector2(560, 0)
	box.add_child(text)

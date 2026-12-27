extends Control
class_name ShelterUI
## Меню убежища: устроить, улучшить, выспаться.

signal closed()
signal sleep_requested()

var _box: VBoxContainer
var _site: ShelterSite


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.025, 0.65)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var center_box := CenterContainer.new()
	center_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center_box)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.panel_style(Color(0.07, 0.072, 0.078, 0.97), UITheme.BORDER, 2))
	panel.custom_minimum_size = Vector2(660, 0)
	center_box.add_child(panel)

	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 10)
	panel.add_child(_box)


func open(site: ShelterSite) -> void:
	_site = site
	visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	refresh()


func close() -> void:
	visible = false
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	closed.emit()


func refresh() -> void:
	if _box == null:
		return
	UITheme.clear(_box)
	var title := UITheme.label("УБЕЖИЩЕ", 26, UITheme.ACCENT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(title)
	_box.add_child(UITheme.separator())

	var found: bool = bool(GameState.shelter["found"])
	var here := false
	if found and _site != null:
		var sp: Vector3 = GameState.shelter["position"]
		here = Vector2(sp.x - _site.global_position.x, sp.z - _site.global_position.z).length() < 8.0

	if not found:
		_box.add_child(UITheme.wrap_label(
			"Здесь можно заночевать. Окна выбиты, но стены ещё держат. "
			+ "Если заделать проёмы и принести сюда вещи, это место станет твоим домом.",
			16, UITheme.TEXT))
		var make_btn := UITheme.make_button("Устроить здесь убежище", 18, 560)
		make_btn.pressed.connect(_establish)
		_box.add_child(make_btn)
	elif not here:
		_box.add_child(UITheme.wrap_label(
			"У тебя уже есть убежище в другом месте (%s). Второе не нужно." % GameState.shelter_level_name(),
			16, UITheme.TEXT))
	else:
		var current := UITheme.label("Сейчас: %s" % GameState.shelter_level_name(), 18, UITheme.TEXT)
		current.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_box.add_child(current)

		var next_level := GameState.next_shelter_level()
		if next_level <= ItemsDB.SHELTER_LEVELS.size():
			var cfg: Dictionary = ItemsDB.SHELTER_LEVELS[next_level - 1]
			var desc := UITheme.wrap_label("Следующий шаг: %s\n%s" % [String(cfg.get("name", "")), String(cfg.get("desc", ""))], 16, UITheme.TEXT)
			_box.add_child(desc)
			var cost: Dictionary = cfg.get("cost", {})
			var parts := ""
			var can := true
			for id in cost.keys():
				var have := GameState.item_count(String(id))
				var want := int(cost[id])
				if have < want:
					can = false
				if parts != "":
					parts += ",  "
				parts += "%s %d/%d" % [ItemsDB.item_name(String(id)), have, want]
			var cost_label := UITheme.label(parts, 15, UITheme.WARN if can else UITheme.DIM)
			cost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_box.add_child(cost_label)
			var upgrade_btn := UITheme.make_button("Улучшить убежище", 18, 560)
			upgrade_btn.disabled = not can
			upgrade_btn.pressed.connect(func() -> void:
				GameState.upgrade_shelter()
				refresh())
			_box.add_child(upgrade_btn)
		else:
			_box.add_child(UITheme.label("Убежище доведено до предела. Здесь можно пережить зиму.", 16, UITheme.GOOD))

		if int(GameState.shelter["level"]) >= 1:
			var sleep_btn := UITheme.make_button("Лечь спать до утра", 18, 560)
			sleep_btn.pressed.connect(func() -> void:
				sleep_requested.emit()
				close())
			_box.add_child(sleep_btn)
		else:
			_box.add_child(UITheme.label("Чтобы нормально спать, нужно хотя бы заделать окна.", 15, UITheme.DIM))

	var close_btn := UITheme.make_button("Выйти", 17, 560)
	close_btn.pressed.connect(close)
	_box.add_child(close_btn)


func establish_here() -> void:
	_establish()


func _establish() -> void:
	if _site == null:
		return
	GameState.shelter["found"] = true
	GameState.shelter["level"] = 0
	GameState.shelter["position"] = _site.global_position
	GameState.shelter_changed.emit()
	GameState.add_stat("morale", 10.0)
	GameState.msg("Ты устраиваешься здесь. Теперь у тебя есть место, куда можно вернуться.", "story")
	GameState.set_objective("Улучшить убежище: доски, гвозди, ткань")
	refresh()

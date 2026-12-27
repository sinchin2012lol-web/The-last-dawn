extends Control
class_name InventoryUI
## Рюкзак и крафт.

signal closed()

var _tab := 0
var _content: VBoxContainer
var _info_box: VBoxContainer
var _tabs: HBoxContainer
var _scroll: ScrollContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.025, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var center_box := CenterContainer.new()
	center_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center_box)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.panel_style(Color(0.065, 0.07, 0.078, 0.97), UITheme.BORDER, 2))
	panel.custom_minimum_size = Vector2(1020, 640)
	center_box.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	column.add_child(header)
	var title := UITheme.label("РЮКЗАК", 26, UITheme.ACCENT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_btn := UITheme.make_button("Закрыть (Tab)", 16, 170)
	close_btn.pressed.connect(close)
	header.add_child(close_btn)

	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 8)
	column.add_child(_tabs)
	var items_btn := UITheme.make_button("Вещи", 17, 180)
	items_btn.pressed.connect(func() -> void: _set_tab(0))
	_tabs.add_child(items_btn)
	var craft_btn := UITheme.make_button("Создание", 17, 180)
	craft_btn.pressed.connect(func() -> void: _set_tab(1))
	_tabs.add_child(craft_btn)

	column.add_child(UITheme.separator())

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(_scroll)

	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 4)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_content)

	_info_box = VBoxContainer.new()
	_info_box.add_theme_constant_override("separation", 4)
	_info_box.custom_minimum_size = Vector2(320, 0)
	body.add_child(_info_box)

	GameState.inventory_changed.connect(func() -> void:
		if visible:
			refresh())


func open() -> void:
	visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	refresh()


func close() -> void:
	visible = false
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	closed.emit()


func _set_tab(tab: int) -> void:
	_tab = tab
	refresh()


func refresh() -> void:
	if _content == null:
		return
	UITheme.clear(_content)
	UITheme.clear(_info_box)
	if _tab == 0:
		_build_items()
	else:
		_build_craft()
	_build_info()


func _build_items() -> void:
	_content.add_child(UITheme.label("%.1f / %.1f кг" % [GameState.total_weight(), GameState.weight_capacity()], 16, UITheme.WARN))
	_content.add_child(UITheme.spacer(4))
	if GameState.inventory.is_empty():
		_content.add_child(UITheme.label("Рюкзак пуст. Совсем.", 16, UITheme.DIM))
		return
	for entry in GameState.inventory:
		var item_id := String(entry.get("id", ""))
		var count := int(entry.get("count", 1))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_content.add_child(row)

		var color := ItemsDB.color_of(item_id)
		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(10, 10)
		dot.color = color
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(dot)

		var name_label := UITheme.label("%s ×%d" % [ItemsDB.item_name(item_id), count], 16)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.tooltip_text = ItemsDB.describe(item_id)
		row.add_child(name_label)

		var weight := UITheme.label("%.1f кг" % (ItemsDB.weight_of(item_id) * count), 14, UITheme.DIM)
		weight.custom_minimum_size = Vector2(70, 0)
		row.add_child(weight)

		var kind := ItemsDB.kind_of(item_id)
		if kind == "weapon" or kind == "melee" or kind == "tool" or kind == "food" or kind == "water" or kind == "med" or kind == "misc" or kind == "dogfood":
			var use_btn := UITheme.make_button("Исп.", 14, 70)
			use_btn.pressed.connect(func() -> void:
				GameState.use_item(item_id)
				refresh())
			row.add_child(use_btn)

		if kind == "weapon" or kind == "melee":
			var equip_btn := UITheme.make_button("В руки", 14, 90)
			equip_btn.pressed.connect(func() -> void:
				GameState.equipped = item_id
				GameState.inventory_changed.emit()
				refresh())
			row.add_child(equip_btn)

		var drop_btn := UITheme.make_button("Выкинуть", 14, 100)
		drop_btn.pressed.connect(func() -> void:
			GameState.remove_item(item_id, 1)
			refresh())
		row.add_child(drop_btn)

		row.add_child(UITheme.spacer(2))


func _build_craft() -> void:
	_content.add_child(UITheme.label("Что можно сделать из того, что есть", 16, UITheme.WARN))
	_content.add_child(UITheme.spacer(4))
	for i in range(ItemsDB.RECIPES.size()):
		var recipe: Dictionary = ItemsDB.RECIPES[i]
		var need: Dictionary = recipe.get("in", {})
		var parts := ""
		var can := true
		for id in need.keys():
			var have := GameState.item_count(String(id))
			var want := int(need[id])
			if have < want:
				can = false
			if parts != "":
				parts += ", "
			parts += "%s %d/%d" % [ItemsDB.item_name(String(id)), have, want]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_content.add_child(row)
		var text := "%s  →  %s" % [String(recipe.get("name", "")), ItemsDB.item_name(String(recipe.get("out", "")))]
		var name_label := UITheme.label(text, 16, UITheme.TEXT if can else UITheme.DIM)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		var need_label := UITheme.label(parts, 13, UITheme.DIM)
		need_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(need_label)
		var index := i
		var btn := UITheme.make_button("Создать", 14, 100)
		btn.disabled = not can
		btn.pressed.connect(func() -> void:
			GameState.craft(index)
			refresh())
		row.add_child(btn)


func _build_info() -> void:
	_info_box.add_child(UITheme.label("СОСТОЯНИЕ", 15, UITheme.ACCENT))
	var weapon := GameState.equipped
	if weapon == "":
		_info_box.add_child(UITheme.label("Оружие: нет", 15, UITheme.DIM))
	else:
		var ammo_id := String(ItemsDB.item(weapon).get("ammo", ""))
		var ammo_text := ""
		if ammo_id != "":
			ammo_text = " · патроны: %d" % GameState.item_count(ammo_id)
		_info_box.add_child(UITheme.label("Оружие: %s%s" % [ItemsDB.item_name(weapon), ammo_text], 15, UITheme.TEXT))
	_info_box.add_child(UITheme.label("Вес: %.1f / %.1f кг" % [GameState.total_weight(), GameState.weight_capacity()], 15))
	_info_box.add_child(UITheme.label("Убежище: %s" % GameState.shelter_level_name(), 15))
	_info_box.add_child(UITheme.label("Погода: %s" % GameState.weather_name(), 15))
	if GameState.sick:
		_info_box.add_child(UITheme.label("Ты простужен. Нужны антибиотики или тепло.", 15, UITheme.BAD))
	_info_box.add_child(UITheme.spacer(6))
	_info_box.add_child(UITheme.separator())
	if bool(GameState.dog["met"]):
		_info_box.add_child(UITheme.label("СОБАКА · %s" % GameState.dog_name(), 15, UITheme.ACCENT))
		if bool(GameState.dog["alive"]):
			_info_box.add_child(UITheme.label("Здоровье %d · Сытость %d" % [int(GameState.dog["health"]), int(GameState.dog["food"])], 14))
			_info_box.add_child(UITheme.label("Доверие %d" % int(GameState.dog["trust"]), 14))
			var dog_food := GameState.item_count("dog_food")
			_info_box.add_child(UITheme.label("Корм в рюкзаке: %d" % dog_food, 14, UITheme.DIM))
		else:
			_info_box.add_child(UITheme.label("Она погибла.", 14, UITheme.BAD))
	_info_box.add_child(UITheme.spacer(6))
	_info_box.add_child(UITheme.label("ЛКМ — удар/выстрел, R — проверить оружие,\nQ — быстрый предмет, X — позвать собаку", 13, UITheme.DIM))

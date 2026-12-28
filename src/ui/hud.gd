extends Control
class_name HUD
## Экран выживания: показатели, часы, задача, сообщения, подсказки.

var player: Player
var world: WorldBuilder

var bars: Dictionary = {}
var dog_bars: Dictionary = {}

var stats_panel: PanelContainer
var dog_panel: PanelContainer
var info_panel: PanelContainer
var dog_title: Label
var day_label: Label
var time_label: Label
var weather_label: Label
var location_label: Label
var gear_label: Label
var objective_label: Label
var mission_panel: PanelContainer
var mission_title: Label
var _mission_tween: Tween
var message_box: VBoxContainer
var prompt_label: Label
var search_bar: ProgressBar
var search_box: VBoxContainer
var damage_rect: ColorRect
var day_banner: Label
var alert_label: Label
var hint_label: Label
var crosshair: ColorRect

var _damage_flash := 0.0
var _banner_timer := 0.0
var _hint_timer := 22.0
var _heart_timer := 0.0
var _alert_timer := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	GameState.message_posted.connect(_on_message)
	GameState.objective_changed.connect(_on_objective)
	GameState.day_changed.connect(_on_day_changed)
	GameState.damage_taken.connect(_on_damage)
	if GameState.objective != "":
		objective_label.text = GameState.objective
	if mission_panel != null:
		mission_panel.visible = GameState.objective != ""
	_update_gear()


func setup(player_ref: Player, world_ref: WorldBuilder) -> void:
	player = player_ref
	world = world_ref


# =====================================================================
#  Построение интерфейса
# =====================================================================

func _build() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 16)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(column)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(top)

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(left)

	stats_panel = _panel(left, Vector2(340, 0))
	var stats_box := VBoxContainer.new()
	stats_box.add_theme_constant_override("separation", 6)
	stats_panel.add_child(stats_box)
	stats_box.add_child(UITheme.label("ТЫ", 15, UITheme.ACCENT))
	for key in ["health", "food", "water", "energy", "warmth", "morale"]:
		bars[key] = _make_bar(stats_box, key, String(UITheme.STAT_NAMES[key]))

	dog_panel = _panel(left, Vector2(340, 0))
	var dog_box := VBoxContainer.new()
	dog_box.add_theme_constant_override("separation", 6)
	dog_panel.add_child(dog_box)
	dog_title = UITheme.label("СОБАКА", 15, UITheme.ACCENT)
	dog_box.add_child(dog_title)
	for key in ["dog_health", "dog_food", "dog_trust"]:
		dog_bars[key] = _make_bar(dog_box, key, String(UITheme.STAT_NAMES[key]))
	dog_panel.visible = false

	var mid := Control.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(mid)

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 4)
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(right)

	info_panel = _panel(right, Vector2(320, 0))
	var info_box := VBoxContainer.new()
	info_box.add_theme_constant_override("separation", 3)
	info_panel.add_child(info_box)
	day_label = UITheme.label("День 1", 20, UITheme.TEXT)
	day_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	info_box.add_child(day_label)
	time_label = UITheme.label("08:00", 26, UITheme.ACCENT)
	time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	info_box.add_child(time_label)
	weather_label = UITheme.label("Ясно", 15, UITheme.DIM)
	weather_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	info_box.add_child(weather_label)
	location_label = UITheme.label("Многоэтажки", 15, UITheme.TEXT)
	location_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	info_box.add_child(location_label)
	gear_label = UITheme.label("", 15, UITheme.ACCENT)
	gear_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	info_box.add_child(gear_label)
	# панель задания в углу: заголовок + текст миссии
	mission_panel = _panel(right, Vector2(320, 0))
	var mission_box := VBoxContainer.new()
	mission_box.add_theme_constant_override("separation", 2)
	mission_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mission_panel.add_child(mission_box)
	mission_title = UITheme.label("ЗАДАНИЕ", 12, UITheme.ACCENT)
	mission_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mission_box.add_child(mission_title)
	objective_label = UITheme.wrap_label("", 15, UITheme.WARN)
	objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	objective_label.custom_minimum_size = Vector2(300, 0)
	mission_box.add_child(objective_label)
	mission_panel.visible = false

	var flex := Control.new()
	flex.size_flags_vertical = Control.SIZE_EXPAND_FILL
	flex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(flex)

	var bottom := HBoxContainer.new()
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(bottom)

	var messages := VBoxContainer.new()
	messages.add_theme_constant_override("separation", 2)
	messages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	messages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(messages)
	message_box = messages

	hint_label = UITheme.label("", 13, UITheme.DIM)
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint_label.text = "WASD — идти · Shift — бежать · Ctrl — красться · E — действие · F — фонарик · Tab — рюкзак · M — карта · Esc — пауза"
	bottom.add_child(hint_label)

	# центр: прицел, подсказка, поиск
	crosshair = ColorRect.new()
	crosshair.color = Color(0.95, 0.93, 0.88, 0.55)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	crosshair.offset_left = -2
	crosshair.offset_top = -2
	crosshair.offset_right = 2
	crosshair.offset_bottom = 2
	add_child(crosshair)

	prompt_label = UITheme.label("", 17, UITheme.TEXT)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	prompt_label.offset_left = -320
	prompt_label.offset_top = 34
	prompt_label.offset_right = 320
	prompt_label.offset_bottom = 80
	add_child(prompt_label)

	search_box = VBoxContainer.new()
	search_box.visible = false
	search_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	search_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	search_box.offset_left = -110
	search_box.offset_top = 84
	search_box.offset_right = 110
	search_box.offset_bottom = 100
	add_child(search_box)
	search_bar = ProgressBar.new()
	search_bar.custom_minimum_size = Vector2(220, 8)
	search_bar.show_percentage = false
	search_bar.max_value = 1.0
	search_bar.value = 0.0
	search_box.add_child(search_bar)

	alert_label = UITheme.label("", 17, UITheme.BAD)
	alert_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	alert_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	alert_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	alert_label.offset_left = -320
	alert_label.offset_right = 320
	alert_label.offset_top = 96
	alert_label.offset_bottom = 130
	add_child(alert_label)

	day_banner = UITheme.label("", 34, UITheme.ACCENT)
	day_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	day_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	day_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	day_banner.offset_left = -320
	day_banner.offset_right = 320
	day_banner.offset_top = 168
	day_banner.offset_bottom = 220
	day_banner.modulate = Color(1, 1, 1, 0)
	add_child(day_banner)

	damage_rect = ColorRect.new()
	damage_rect.color = Color(0.5, 0.02, 0.02, 0.0)
	damage_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	damage_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(damage_rect)


func _update_gear() -> void:
	if player == null:
		return
	if not GameState.has_item("flashlight"):
		gear_label.text = "ФОНАРИКА НЕТ"
		gear_label.add_theme_color_override("font_color", UITheme.DIM)
		return
	var text := "ФОНАРИК: ВКЛ  %d%%" % int(player.battery)
	if not player.flash_on:
		text = "ФОНАРИК: ВЫКЛ  %d%%" % int(player.battery)
	elif player.battery < 20.0:
		text = "ФОНАРИК: ВКЛ  %d%% — САДИТСЯ" % int(player.battery)
	var spare := GameState.item_count("batteries")
	if spare > 0:
		text += "  ·  батареек: %d" % spare
	gear_label.text = text
	if player.flash_on and player.battery < 20.0:
		gear_label.add_theme_color_override("font_color", UITheme.BAD)
	elif player.flash_on:
		gear_label.add_theme_color_override("font_color", UITheme.ACCENT)
	else:
		gear_label.add_theme_color_override("font_color", UITheme.DIM)


func _panel(parent: Node, min_size: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.panel_style())
	panel.custom_minimum_size = min_size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(panel)
	return panel


func _make_bar(parent: Node, key: String, title: String) -> Dictionary:
	var wrap := VBoxContainer.new()
	wrap.add_theme_constant_override("separation", 1)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(wrap)

	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(head)
	var name_label := UITheme.label(title, 13, UITheme.DIM)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_label)
	var value_label := UITheme.label("100%", 13, UITheme.TEXT)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head.add_child(value_label)

	var seg_box := HBoxContainer.new()
	seg_box.add_theme_constant_override("separation", 2)
	seg_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(seg_box)
	var segs: Array = []
	for i in range(10):
		var seg := ColorRect.new()
		seg.custom_minimum_size = Vector2(28, 7)
		seg.color = Color(0.2, 0.2, 0.2, 0.6)
		seg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		seg_box.add_child(seg)
		segs.append(seg)
	return {"segs": segs, "value": value_label}


# =====================================================================
#  Обновление
# =====================================================================

func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return

	for key in bars.keys():
		_update_bar(bars[key], String(key), float(GameState.stats.get(String(key), 0.0)))

	var dog_met: bool = bool(GameState.dog["met"]) or not bool(GameState.dog["alive"])
	dog_panel.visible = dog_met
	if dog_met:
		dog_title.text = "СОБАКА · %s" % GameState.dog_name()
		if not bool(GameState.dog["alive"]):
			dog_title.text = "СОБАКА · %s (погибла)" % GameState.dog_name()
			dog_title.add_theme_color_override("font_color", UITheme.BAD)
		_update_bar(dog_bars["dog_health"], "dog_health", float(GameState.dog["health"]))
		_update_bar(dog_bars["dog_food"], "dog_food", float(GameState.dog["food"]))
		_update_bar(dog_bars["dog_trust"], "dog_trust", float(GameState.dog["trust"]))

	day_label.text = "День %d" % GameState.day
	time_label.text = GameState.time_string()
	weather_label.text = GameState.weather_name() + ("  ·  ночь" if GameState.is_night() else "")
	if world != null:
		location_label.text = world.district_name_at(player.global_position)
	objective_label.text = GameState.objective
	if mission_panel != null:
		mission_panel.visible = GameState.objective != ""
	_update_gear()

	# подсказка взаимодействия
	if player.search_targeting():
		prompt_label.text = ""
	elif player.prompt_text != "":
		prompt_label.text = "[%s]  %s" % [Controls.key_name("interact"), player.prompt_text]
	else:
		prompt_label.text = ""

	# поиск
	if player.search_targeting():
		search_box.visible = true
		search_bar.max_value = maxf(player.search_total, 0.01)
		search_bar.value = maxf(player.search_total - player.search_left, 0.0)
	else:
		search_box.visible = false

	# урон
	_damage_flash = maxf(0.0, _damage_flash - delta * 1.6)
	damage_rect.color.a = _damage_flash * 0.45

	# низкое здоровье — сердцебиение
	var health := float(GameState.stats["health"])
	if health < 30.0:
		_heart_timer -= delta
		if _heart_timer <= 0.0:
			_heart_timer = 1.4 if health > 15.0 else 0.9
			SFX.play("heartbeat", -10.0)
			_damage_flash = maxf(_damage_flash, 0.25)

	# предупреждение о людях
	_alert_timer -= delta
	if _alert_timer <= 0.0:
		_alert_timer = 0.6
		var danger := _danger_nearby()
		alert_label.text = danger

	# подсказка по управлению
	_hint_timer -= delta
	hint_label.modulate.a = clampf(_hint_timer / 4.0, 0.0, 1.0)

	# баннер дня
	if _banner_timer > 0.0:
		_banner_timer -= delta
		day_banner.modulate.a = clampf(_banner_timer / 1.5, 0.0, 1.0)


func _danger_nearby() -> String:
	if player == null:
		return ""
	var closest := 999.0
	for raider in get_tree().get_nodes_in_group("raiders"):
		if not is_instance_valid(raider):
			continue
		if raider.has_method("is_alive") and not raider.call("is_alive"):
			continue
		closest = minf(closest, raider.global_position.distance_to(player.global_position))
	if closest < 30.0:
		return "РЯДОМ ЛЮДИ"
	if float(GameState.stats["warmth"]) < 20.0:
		return "ТЫ ЗАМЕРЗАЕШЬ"
	if GameState.sick:
		return "ТЕБЕ ПЛОХО"
	return ""


func _update_bar(bar: Dictionary, key: String, value: float) -> void:
	var segs: Array = bar["segs"]
	var filled := int(clampf(value / 10.0, 0.0, 10.0))
	var color: Color = UITheme.STAT_COLORS.get(key, UITheme.TEXT)
	var empty := Color(0.18, 0.18, 0.18, 0.55)
	for i in range(segs.size()):
		var seg: ColorRect = segs[i]
		seg.color = color if i < filled else empty
	var value_label: Label = bar["value"]
	value_label.text = "%d%%" % int(round(value))
	if value < 25.0:
		value_label.add_theme_color_override("font_color", UITheme.BAD)
	else:
		value_label.add_theme_color_override("font_color", UITheme.TEXT)


# =====================================================================
#  Сигналы
# =====================================================================

func _on_message(text: String, kind: String) -> void:
	var lbl := UITheme.label(text, 16, UITheme.color_for_kind(kind))
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.custom_minimum_size = Vector2(560, 0)
	message_box.add_child(lbl)
	while message_box.get_child_count() > 7:
		var first := message_box.get_child(0)
		message_box.remove_child(first)
		first.queue_free()
	var tween := create_tween()
	tween.tween_interval(8.0)
	tween.tween_property(lbl, "modulate:a", 0.0, 1.6)
	tween.tween_callback(lbl.queue_free)


func _on_objective(text: String) -> void:
	objective_label.text = text
	_show_day_banner(text)
	if mission_panel != null:
		mission_panel.visible = text != ""
	if text != "":
		_pulse_mission()


## Новое задание подсвечивается и мягко проявляется в углу.
func _pulse_mission() -> void:
	if mission_panel == null:
		return
	if _mission_tween != null and _mission_tween.is_valid():
		_mission_tween.kill()
	mission_panel.modulate = Color(1.5, 1.4, 1.1, 0.0)
	SFX.play("pickup", -17.0, 1.3)
	_mission_tween = create_tween()
	_mission_tween.set_parallel(true)
	_mission_tween.set_trans(Tween.TRANS_SINE)
	_mission_tween.set_ease(Tween.EASE_OUT)
	_mission_tween.tween_property(mission_panel, "modulate", Color(1, 1, 1, 1), 0.7)


func _show_day_banner(text: String) -> void:
	day_banner.text = text
	_banner_timer = 4.0
	day_banner.modulate.a = 1.0


func _on_day_changed(day: int) -> void:
	day_banner.text = "День %d" % day
	_banner_timer = 3.5
	day_banner.modulate.a = 1.0


func _on_damage(_amount: float) -> void:
	_damage_flash = 1.0

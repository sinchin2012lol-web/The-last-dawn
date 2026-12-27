extends Control
class_name MapUI
## Карта города: районы, важные места, ты, собака, убежище.

signal closed()

const MAP_SIZE := 720.0
const WORLD_SPAN := 2000.0

var player: Player
var world: WorldBuilder
var _canvas: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.025, 0.7)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var center_box := CenterContainer.new()
	center_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center_box)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.panel_style(Color(0.06, 0.065, 0.07, 0.98), UITheme.BORDER, 2))
	center_box.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	column.add_child(header)
	var title := UITheme.label("КАРТА ГОРОДА", 24, UITheme.ACCENT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_btn := UITheme.make_button("Закрыть (M)", 16, 170)
	close_btn.pressed.connect(close)
	header.add_child(close_btn)

	_canvas = Control.new()
	_canvas.custom_minimum_size = Vector2(MAP_SIZE, MAP_SIZE)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_map)
	column.add_child(_canvas)

	var legend := UITheme.label(
		"○ ты   ·   ★ собака   ·   ■ убежище   ·   ✚ больница   ·   ⛟ мост эвакуации   ·   серые линии — улицы Бутурлиновки",
		14, UITheme.DIM)
	legend.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(legend)


func setup(player_ref: Player, world_ref: WorldBuilder) -> void:
	player = player_ref
	world = world_ref


func open() -> void:
	visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if _canvas != null:
		_canvas.queue_redraw()


func close() -> void:
	visible = false
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	closed.emit()


func _process(_delta: float) -> void:
	if visible and _canvas != null:
		_canvas.queue_redraw()


func _world_to_map(pos: Vector3) -> Vector2:
	var x := (pos.x + WORLD_SPAN * 0.5) / WORLD_SPAN * MAP_SIZE
	var y := (pos.z + WORLD_SPAN * 0.5) / WORLD_SPAN * MAP_SIZE
	return Vector2(clampf(x, 0.0, MAP_SIZE), clampf(y, 0.0, MAP_SIZE))


func _w2m(x: float, z: float) -> Vector2:
	return _world_to_map(Vector3(x, 0.0, z))


func _rect_world(x0: float, z0: float, x1: float, z1: float) -> Rect2:
	var a := _w2m(x0, z0)
	var b := _w2m(x1, z1)
	return Rect2(a, b - a)


func _draw_map() -> void:
	var font := ThemeDB.fallback_font
	_canvas.draw_rect(Rect2(0, 0, MAP_SIZE, MAP_SIZE), Color(0.07, 0.073, 0.078))

	# кварталы города
	_canvas.draw_rect(_rect_world(-715, -715, 715, 715), Color(0.125, 0.125, 0.13))
	_canvas.draw_rect(_rect_world(-715, 260, -255, 715), Color(0.155, 0.135, 0.105))  # частный сектор
	_canvas.draw_rect(_rect_world(-715, -715, -255, -255), Color(0.14, 0.125, 0.1))
	_canvas.draw_rect(_rect_world(-255, 495, 715, 715), Color(0.15, 0.13, 0.105))
	_canvas.draw_rect(_rect_world(425, -715, 715, 715), Color(0.135, 0.13, 0.12))  # промзона
	_canvas.draw_rect(_rect_world(-255, -255, 255, 255), Color(0.165, 0.15, 0.135))  # центр
	_canvas.draw_rect(_rect_world(-715, 300, -455, 500), Color(0.115, 0.175, 0.125))  # парк
	_canvas.draw_rect(_rect_world(640, -740, 900, -500), Color(0.105, 0.16, 0.115))  # Лес Победы

	# река Осередь и мост
	_canvas.draw_rect(_rect_world(-1000, -915, 1000, -805), Color(0.13, 0.2, 0.26))
	_canvas.draw_rect(_rect_world(-310, -915, -290, -805), Color(0.62, 0.55, 0.42))

	# железная дорога и станция
	_canvas.draw_rect(_rect_world(-1000, 770, 1000, 790), Color(0.28, 0.26, 0.24))
	_canvas.draw_rect(_rect_world(330, 740, 540, 800), Color(0.22, 0.21, 0.2))

	# улицы
	var street_color := Color(0.3, 0.29, 0.28)
	for street in WorldBuilder.STREETS_X:
		var x := float(street["x"])
		var a := _w2m(x, -715.0)
		var b := _w2m(x, 715.0)
		_canvas.draw_line(a, b, street_color, 4.0)
		_canvas.draw_set_transform(a + Vector2(4.0, 8.0), PI * 0.5, Vector2.ONE)
		_canvas.draw_string(font, Vector2.ZERO, String(street["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.72, 0.7, 0.66, 0.75))
		_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for street in WorldBuilder.STREETS_Z:
		var z := float(street["z"])
		var a := _w2m(-715.0, z)
		var b := _w2m(715.0, z)
		_canvas.draw_line(a, b, street_color, 4.0)
		_canvas.draw_string(font, a + Vector2(4.0, -5.0), String(street["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.72, 0.7, 0.66, 0.75))

	# ориентиры
	if world != null:
		for lm in world.landmarks:
			if bool(lm.get("hidden", false)):
				continue
			var kind := String(lm.get("kind", ""))
			if kind == "home":
				continue
			var pos := _world_to_map(lm.get("pos", Vector3.ZERO))
			var color := Color(0.9, 0.85, 0.7)
			match kind:
				"hospital":
					color = Color(0.9, 0.45, 0.45)
				"evac":
					color = Color(0.4, 0.85, 0.95)
				"shelter":
					color = Color(0.6, 0.9, 0.6)
				"dog":
					color = Color(0.9, 0.72, 0.42)
				"church":
					color = Color(0.85, 0.8, 0.62)
				"factory":
					color = Color(0.7, 0.6, 0.45)
				"market":
					color = Color(0.85, 0.7, 0.35)
				"station":
					color = Color(0.75, 0.75, 0.7)
				"park":
					color = Color(0.55, 0.8, 0.55)
				"memorial":
					color = Color(0.95, 0.65, 0.45)
				"home":
					color = Color(0.95, 0.9, 0.6)
			_canvas.draw_circle(pos, 4.0, color)
			_canvas.draw_circle(pos, 6.5, Color(color.r, color.g, color.b, 0.25))
			_canvas.draw_string(font, pos + Vector2(8, 4), String(lm.get("name", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, color)

	# дом игрока
	if world != null:
		var home := _world_to_map(world.home_point)
		_canvas.draw_rect(Rect2(home - Vector2(5, 5), Vector2(10, 10)), Color(0.95, 0.9, 0.6, 0.85), false, 2.0)

	if bool(GameState.shelter["found"]):
		var sp := _world_to_map(GameState.shelter["position"])
		_canvas.draw_rect(Rect2(sp - Vector2(5, 5), Vector2(10, 10)), Color(0.55, 0.9, 0.55))

	var dog := get_tree().get_first_node_in_group("dog")
	if dog != null and is_instance_valid(dog) and bool(GameState.dog["met"]):
		var dp := _world_to_map(dog.global_position)
		_canvas.draw_circle(dp, 4.0, Color(0.9, 0.72, 0.42))

	if player != null and is_instance_valid(player):
		var pp := _world_to_map(player.global_position)
		_canvas.draw_circle(pp, 5.5, Color(0.98, 0.9, 0.55))
		var forward := -player.global_transform.basis.z
		var dir := Vector2(forward.x, forward.z).normalized()
		_canvas.draw_line(pp, pp + dir * 16.0, Color(0.98, 0.9, 0.55), 2.0)

	# рамка и север
	_canvas.draw_rect(Rect2(0, 0, MAP_SIZE, MAP_SIZE), Color(0.62, 0.55, 0.42, 0.8), false, 2.0)
	_canvas.draw_string(font, Vector2(MAP_SIZE * 0.5 - 6.0, 20.0), "С", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.85, 0.8, 0.7))

extends Control
class_name MapUI
## Карта города: районы, важные места, ты, собака, убежище.

signal closed()

const MAP_SIZE := 720.0
const WORLD_SPAN := 2000.0

const DISTRICTS := [
	{"name": "Парк", "bx": 0, "bx2": 3, "bz": 0, "bz2": 3, "color": Color(0.18, 0.3, 0.2)},
	{"name": "Больница", "bx": 6, "bx2": 8, "bz": 0, "bz2": 3, "color": Color(0.5, 0.3, 0.3)},
	{"name": "Завод", "bx": 10, "bx2": 15, "bz": 0, "bz2": 3, "color": Color(0.35, 0.3, 0.26)},
	{"name": "Школа", "bx": 0, "bx2": 4, "bz": 4, "bz2": 9, "color": Color(0.32, 0.34, 0.42)},
	{"name": "Многоэтажки", "bx": 5, "bx2": 9, "bz": 4, "bz2": 8, "color": Color(0.28, 0.28, 0.3)},
	{"name": "Супермаркет", "bx": 10, "bx2": 15, "bz": 4, "bz2": 8, "color": Color(0.42, 0.36, 0.2)},
	{"name": "Метро", "bx": 7, "bx2": 9, "bz": 9, "bz2": 10, "color": Color(0.24, 0.34, 0.4)},
	{"name": "Полиция", "bx": 10, "bx2": 15, "bz": 9, "bz2": 15, "color": Color(0.3, 0.3, 0.42)},
	{"name": "Частный сектор", "bx": 0, "bx2": 6, "bz": 10, "bz2": 15, "color": Color(0.3, 0.26, 0.22)},
]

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
		"○ ты   ·   ■ убежище   ·   ★ собака   ·   ✚ больница   ·   ⛟ эвакуация   ·   серые линии — улицы",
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


func _block_rect(bx: int, bz: int, bx2: int, bz2: int) -> Rect2:
	var step := MAP_SIZE / 16.0
	return Rect2(Vector2(bx * step, bz * step), Vector2((bx2 - bx + 1) * step, (bz2 - bz + 1) * step))


func _draw_map() -> void:
	var font := ThemeDB.fallback_font
	_canvas.draw_rect(Rect2(0, 0, MAP_SIZE, MAP_SIZE), Color(0.09, 0.09, 0.095))
	var step := MAP_SIZE / 16.0
	for i in range(17):
		var p := i * step
		_canvas.draw_line(Vector2(p, 0), Vector2(p, MAP_SIZE), Color(0.16, 0.16, 0.17), 1.5)
		_canvas.draw_line(Vector2(0, p), Vector2(MAP_SIZE, p), Color(0.16, 0.16, 0.17), 1.5)

	for district in DISTRICTS:
		var rect := _block_rect(int(district["bx"]), int(district["bz"]), int(district["bx2"]), int(district["bz2"]))
		var color: Color = district["color"]
		_canvas.draw_rect(rect, Color(color.r, color.g, color.b, 0.55))
		_canvas.draw_rect(rect, Color(color.r + 0.15, color.g + 0.15, color.b + 0.15, 0.5), false, 1.0)
		_canvas.draw_string(font, rect.position + Vector2(8, 20), String(district["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.85, 0.83, 0.78, 0.85))

	if world != null:
		for lm in world.landmarks:
			if bool(lm.get("hidden", false)):
				continue
			var pos := _world_to_map(lm.get("pos", Vector3.ZERO))
			var kind := String(lm.get("kind", ""))
			var color := Color(0.9, 0.85, 0.7)
			match kind:
				"hospital":
					color = Color(0.9, 0.45, 0.45)
				"evac":
					color = Color(0.4, 0.85, 0.95)
				"metro":
					color = Color(0.5, 0.75, 0.95)
				"shelter":
					color = Color(0.6, 0.9, 0.6)
				"dog":
					color = Color(0.85, 0.7, 0.45)
			_canvas.draw_circle(pos, 4.0, color)
			_canvas.draw_string(font, pos + Vector2(7, 4), String(lm.get("name", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, color)

	if bool(GameState.shelter["found"]):
		var sp := _world_to_map(GameState.shelter["position"])
		_canvas.draw_rect(Rect2(sp - Vector2(5, 5), Vector2(10, 10)), Color(0.55, 0.9, 0.55))

	var dog := get_tree().get_first_node_in_group("dog")
	if dog != null and is_instance_valid(dog) and bool(GameState.dog["met"]):
		var dp := _world_to_map(dog.global_position)
		_canvas.draw_circle(dp, 4.0, Color(0.85, 0.7, 0.45))

	if player != null and is_instance_valid(player):
		var pp := _world_to_map(player.global_position)
		_canvas.draw_circle(pp, 5.0, Color(0.98, 0.9, 0.55))
		var forward := -player.global_transform.basis.z
		var dir := Vector2(forward.x, forward.z).normalized()
		_canvas.draw_line(pp, pp + dir * 14.0, Color(0.98, 0.9, 0.55), 2.0)

	_canvas.draw_rect(Rect2(0, 0, MAP_SIZE, MAP_SIZE), Color(0.62, 0.55, 0.42, 0.8), false, 2.0)

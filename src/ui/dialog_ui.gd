extends Control
class_name DialogUI
## Универсальное модальное окно: сюжетные сцены, записки, концовки, пауза.

signal closed()

var panel: PanelContainer
var title_label: Label
var body_label: Label
var options_box: VBoxContainer

var is_open := false
var _options: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.025, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var center_box := CenterContainer.new()
	center_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center_box)

	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.panel_style(Color(0.07, 0.072, 0.08, 0.97), UITheme.BORDER, 2))
	panel.custom_minimum_size = Vector2(760, 0)
	center_box.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)

	title_label = UITheme.label("", 26, UITheme.ACCENT)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_label.custom_minimum_size = Vector2(700, 0)
	box.add_child(title_label)
	box.add_child(UITheme.separator())

	body_label = UITheme.wrap_label("", 17, UITheme.TEXT)
	body_label.custom_minimum_size = Vector2(700, 0)
	box.add_child(body_label)

	options_box = VBoxContainer.new()
	options_box.add_theme_constant_override("separation", 8)
	box.add_child(options_box)


func show_dialog(title: String, text: String, options: Array) -> void:
	title_label.text = title
	body_label.text = text
	_options = options
	UITheme.clear(options_box)
	for entry in options:
		var option: Dictionary = entry
		var btn := UITheme.make_button(String(option.get("text", "...")), 18, 700)
		var action = option.get("action", null)
		btn.pressed.connect(func() -> void: _choose(action))
		options_box.add_child(btn)
	if options.is_empty():
		var close_btn := UITheme.make_button("Закрыть", 18, 700)
		close_btn.pressed.connect(func() -> void: _choose(null))
		options_box.add_child(close_btn)
	visible = true
	is_open = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _choose(action) -> void:
	visible = false
	is_open = false
	_options = []
	if action != null and action is Callable:
		var cb: Callable = action
		cb.call()
	closed.emit()


## Программный выбор варианта (используется автотестом сборки).
func pick(index: int) -> void:
	if index < 0 or index >= _options.size():
		_choose(null)
		return
	var entry: Dictionary = _options[index]
	_choose(entry.get("action", null))


func close() -> void:
	visible = false
	is_open = false
	_options = []
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	closed.emit()

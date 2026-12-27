extends Node
## Автозагрузка: раскладка клавиш.
##
## Мы не держим карту ввода в project.godot, чтобы её было легко
## переписать в одном месте и не ломать файл проекта.

const BINDINGS := {
	"move_forward": [KEY_W, KEY_UP],
	"move_back": [KEY_S, KEY_DOWN],
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"jump": [KEY_SPACE],
	"sprint": [KEY_SHIFT],
	"crouch": [KEY_CTRL, KEY_C],
	"interact": [KEY_E],
	"inventory": [KEY_TAB, KEY_I],
	"map": [KEY_M],
	"flashlight": [KEY_F],
	"reload": [KEY_R],
	"craft": [KEY_J],
	"build": [KEY_B],
	"call_dog": [KEY_X],
	"quick_use": [KEY_Q],
	"pause": [KEY_ESCAPE],
}

const MOUSE_BINDINGS := {
	"shoot": [MOUSE_BUTTON_LEFT],
	"aim": [MOUSE_BUTTON_RIGHT],
}


func _enter_tree() -> void:
	for action_name in BINDINGS.keys():
		_ensure_action(action_name)
		for code in BINDINGS[action_name]:
			var ev := InputEventKey.new()
			ev.physical_keycode = code
			InputMap.action_add_event(action_name, ev)
	for action_name in MOUSE_BINDINGS.keys():
		_ensure_action(action_name)
		for button in MOUSE_BINDINGS[action_name]:
			var ev := InputEventMouseButton.new()
			ev.button_index = button
			InputMap.action_add_event(action_name, ev)


func _ensure_action(action_name: String) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name, 0.2)


## Текст подсказки для действия — используется в интерфейсе.
func key_name(action_name: String) -> String:
	var events := InputMap.action_get_events(action_name)
	for ev in events:
		if ev is InputEventKey:
			return OS.get_keycode_string(ev.physical_keycode)
		if ev is InputEventMouseButton:
			match ev.button_index:
				MOUSE_BUTTON_LEFT:
					return "ЛКМ"
				MOUSE_BUTTON_RIGHT:
					return "ПКМ"
			return "МКМ"
	return "?"

extends StaticBody3D
class_name HomeProp
## Интерактивные вещи в дальней комнате игрока: круглая люстра, шторы на окнах,
## ноутбук с сообщениями мамы и памятный корабль «Панда».
##
## Мир создаёт их как детей дома. Батчер узлы со скриптом не трогает, поэтому
## створки штор остаются подвижными, а плафон можно включать и выключать.
## Состояние хранится в флагах GameState — после загрузки всё восстанавливается.

const LAPTOP_TITLE := "Ноутбук"
const LAPTOP_TEXT := ("Экран загорается с третьего раза.\n\n"
	+ "МАМА, 21:14 — «Сынок, я на смене. Не открывай никому, даже дяде Вите.»\n"
	+ "МАМА, 22:40 — «Свет в городе вырубило. Сиди дома, я скоро.»\n"
	+ "МАМА, 03:02 — «Возьми в подвале доски и заколоти окна. Я вернусь, слышишь?»\n\n"
	+ "Четвёртое сообщение не отправлено. Ты помнишь, что писал его сам.")

@export var kind := "lamp"                    # lamp | curtains | laptop | keepsake
@export var payload: Dictionary = {}

var light: OmniLight3D = null
var shade: MeshInstance3D = null
var screen: MeshInstance3D = null
var panels: Array = []                        # [{"node", "open", "closed"}]
var visual: Node3D = null


func _ready() -> void:
	add_to_group("home_props")
	collision_layer = 1
	collision_mask = 0
	visual = get_node_or_null("Visual")
	_ensure_collision()
	_apply_state()


func _ensure_collision() -> void:
	if get_node_or_null("Collision") != null:
		return
	var shape := CollisionShape3D.new()
	shape.name = "Collision"
	var box := BoxShape3D.new()
	var size: Vector3 = payload.get("size", Vector3(0.4, 0.4, 0.3))
	box.size = size
	shape.shape = box
	add_child(shape)


func _flag_name() -> String:
	return String(payload.get("flag", ""))


## Состояние «включено/задёрнуто/прочитано/забран» из сохранения.
func is_on() -> bool:
	var key := _flag_name()
	if key == "":
		return false
	return bool(GameState.flag(key))


func _set_on(value: bool) -> void:
	var key := _flag_name()
	if key != "":
		GameState.set_flag(key, value)


func _apply_state() -> void:
	var on := is_on()
	match kind:
		"lamp":
			_apply_lamp(on)
		"curtains":
			for entry in panels:
				var node: Node3D = entry["node"]
				node.position = entry["closed"] if on else entry["open"]
		"laptop":
			if screen != null:
				screen.visible = on
		"keepsake":
			if on:
				if visual != null:
					visual.visible = false
				collision_layer = 0


func interact_prompt() -> String:
	match kind:
		"lamp":
			return "Выключить люстру (ЛКМ)" if is_on() else "Включить люстру (ЛКМ)"
		"curtains":
			return "Открыть шторы (ЛКМ)" if is_on() else "Закрыть шторы (ЛКМ)"
		"laptop":
			if is_on():
				return "Перечитать сообщения мамы (ЛКМ)"
			return "Открыть ноутбук (ЛКМ)"
		"keepsake":
			if is_on():
				return ""
			return "Забрать корабль «Панда» (ЛКМ)"
	return ""


func interact(player: Node) -> void:
	on_click(player)


## ЛКМ по вещи. Возвращает true, если действие случилось (тогда игрок не стреляет).
func on_click(_player: Node = null) -> bool:
	match kind:
		"lamp":
			_toggle_lamp()
			return true
		"curtains":
			_toggle_curtains()
			return true
		"laptop":
			return _use_laptop()
		"keepsake":
			return _take_keepsake()
	return false


func _apply_lamp(on: bool) -> void:
	if light != null:
		light.visible = on
	if shade != null and shade.material_override is StandardMaterial3D:
		var mat := shade.material_override as StandardMaterial3D
		mat.emission_energy_multiplier = 1.2 if on else 0.06


func _toggle_lamp() -> void:
	var on := not is_on()
	_set_on(on)
	_apply_lamp(on)
	SFX.play("lamp_click", -10.0, 1.0 if on else 0.92)
	GameState.msg("Люстра загорелась — в комнате стало теплее." if on else "Ты выключил люстру.", "info")


func _toggle_curtains() -> void:
	var closed := not is_on()
	_set_on(closed)
	for entry in panels:
		var node: Node3D = entry["node"]
		var target: Vector3 = entry["closed"] if closed else entry["open"]
		var tw := create_tween()
		tw.set_trans(Tween.TRANS_SINE)
		tw.set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(node, "position", target, 0.6)
	SFX.play("click", -18.0, 0.8)
	GameState.msg("Шторы задёрнуты — в комнате темнее." if closed else "Шторы открыты.", "info")


func _use_laptop() -> bool:
	if is_on():
		GameState.msg("Экран давно погас. Ты уже перечитал эти сообщения.", "info")
		return true
	_set_on(true)
	if screen != null:
		screen.visible = true
	SFX.play("click", -14.0, 1.2)
	var options: Array = []
	options.append({"text": "Закрыть крышку", "action": null})
	GameState.ask(LAPTOP_TITLE, LAPTOP_TEXT, options)
	return true


func _take_keepsake() -> bool:
	if is_on():
		return false
	_set_on(true)
	if visual != null:
		visual.visible = false
	collision_layer = 0
	var item_id := String(payload.get("item", "ship_model"))
	GameState.add_item(item_id, 1, true)
	SFX.play("pickup", -12.0, 1.05)
	GameState.msg("Корабль «Панда» — единственное, что ты собрал своими руками. Теперь он с тобой.", "info")
	return true

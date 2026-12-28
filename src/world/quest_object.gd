extends StaticBody3D
class_name QuestObject
## Интерактивный предмет сюжета: записка на холодильнике, доски в подвале,
## окно, которое надо заколотить.
##
## Мир создаёт такие объекты как детей дома (скрипт на узле заставляет батчер
## их пропускать — их немного). Состояние хранится в флагах GameState, поэтому
## после загрузки сохранения всё восстанавливается само.

signal used(kind: String, payload: Dictionary, node: QuestObject)

@export var kind := "note"                  # note | supply | window
@export var payload: Dictionary = {}

var done := false
var visual: Node3D = null
var boards: Node3D = null
var _prompt_forced := ""


func _ready() -> void:
	add_to_group("quest_objects")
	collision_layer = 1
	collision_mask = 0
	visual = get_node_or_null("Visual")
	boards = get_node_or_null("Boards")
	if boards != null:
		boards.visible = false
	_ensure_collision()
	restore_state()


func _ensure_collision() -> void:
	if get_node_or_null("Collision") != null:
		return
	var shape := CollisionShape3D.new()
	shape.name = "Collision"
	var box := BoxShape3D.new()
	var size: Vector3 = payload.get("size", Vector3(0.4, 0.5, 0.1))
	box.size = size
	shape.shape = box
	add_child(shape)


## Состояние из сохранения: прочитана записка / взят инструмент / заколочено окно.
func restore_state() -> void:
	var flag := String(payload.get("flag", ""))
	if flag != "" and bool(GameState.flag(flag)):
		done = true
	if not done:
		return
	match kind:
		"window":
			if boards != null:
				boards.visible = true
			if visual != null:
				visual.visible = false
			collision_layer = 0
		"supply":
			visible = false
			collision_layer = 0


func _needs() -> Dictionary:
	return {
		"boards": GameState.has_item("boards"),
		"hammer": GameState.has_item("hammer"),
		"nails": GameState.item_count("nails") >= 2,
	}


func interact_prompt() -> String:
	if _prompt_forced != "":
		return _prompt_forced
	match kind:
		"note":
			if done:
				return "Перечитать записку мамы (ЛКМ)"
			return "Прочитать записку мамы (ЛКМ)"
		"supply":
			if done:
				return ""
			return "Взять: %s" % String(ItemsDB.item(String(payload.get("item", ""))).get("name", "вещь"))
		"window":
			if done:
				return ""
			var need := _needs()
			if bool(need["boards"]) and bool(need["hammer"]) and bool(need["nails"]):
				return "Заколотить окно (ЛКМ)"
			return "Окно разбито. Нужны доски, молоток и гвозди"
	return ""


## Свободный текст подсказки (используется при обучении).
func set_prompt(text: String) -> void:
	_prompt_forced = text


func interact(_player: Node) -> void:
	activate()


## ЛКМ по предмету: то же, что и действие (E).
func on_click(_player: Node = null) -> bool:
	return activate()


func activate() -> bool:
	if done and kind == "window":
		return false
	if done and kind == "supply":
		return false
	var missions := get_tree().get_first_node_in_group("missions")
	var handled := false
	if missions != null and missions.has_method("handle_quest"):
		handled = bool(missions.handle_quest(self))
	if handled:
		used.emit(kind, payload, self)
	return handled


## Заколоченное окно: включить доски.
func show_boards() -> void:
	done = true
	if boards != null:
		boards.visible = true
	if visual != null:
		visual.visible = false
	collision_layer = 0


## Взятый из подвала инструмент: убрать с глаз.
func take_away() -> void:
	done = true
	visible = false
	collision_layer = 0

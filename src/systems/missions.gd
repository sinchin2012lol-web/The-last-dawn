extends Node
class_name MissionSystem
## Первые задания игры: проснуться, найти записку мамы на холодильнике,
## спуститься за инструментом в подвал, заколотить окна и выйти во двор.
## Дальше — сюжетная линия (вода и еда, собака, радио, эвакуация).

enum Stage { NONE, WAKE, NOTE, SUPPLIES, WINDOWS, OUTSIDE, FREE }

const NOTE_TEXT := "«Мирон, я за водой. Не выходи из дома и не открывай никому.\n\n" \
	+ "В подвале, на полке справа от лестницы, лежат консервы. Ещё там доски, молоток и гвозди — " \
	+ "если станет совсем плохо, заколоти окна. Все, по одному. Только не выходи на улицу, " \
	+ "пока не станет тихо.\n\n" \
	+ "Я вернусь. Обязательно.\n\n" \
	+ "Мама»"

var main: Node
var player: Player
var world: WorldBuilder

var stage: int = Stage.NONE
var windows_total := 0
var windows_done := 0


func setup(main_ref: Node, player_ref: Player, world_ref: WorldBuilder) -> void:
	main = main_ref
	player = player_ref
	world = world_ref
	if world != null:
		windows_total = world.home_windows.size()


# =====================================================================
#  Старт и восстановление
# =====================================================================

## Новый старт: обнуляем прогресс домашних заданий.
func reset() -> void:
	for flag in ["home_started", "home_note", "home_boards", "home_hammer", "home_nails", "home_windows", "home_exit"]:
		GameState.set_flag(flag, false)
	stage = Stage.NONE
	windows_done = 0
	if world != null:
		windows_total = world.home_windows.size()


## Игрок только что проснулся: ждём, пока он встанет с кровати.
func start() -> void:
	GameState.set_flag("home_started", true)
	stage = Stage.WAKE


## Первая миссия появляется, когда игрок уже стоит на ногах.
func begin_first() -> void:
	if stage != Stage.WAKE and stage != Stage.NONE:
		return
	stage = Stage.NOTE
	GameState.set_objective("Пройти на кухню и найти записку мамы — она на холодильнике")
	GameState.msg("Ты садишься на край кровати. В квартире холодно и очень тихо.", "story")
	GameState.msg("Кухня — за комнатой. Найди, что мама успела оставить.", "info")


## Продолжение игры из сохранения: восстанавливаем стадию по флагам.
func restore() -> void:
	if world != null:
		windows_total = world.home_windows.size()
	windows_done = 0
	for node in get_tree().get_nodes_in_group("quest_objects"):
		var obj := node as QuestObject
		if obj != null and obj.kind == "window" and obj.done:
			windows_done += 1

	if not bool(GameState.flag("home_started")):
		stage = Stage.NONE
		return
	if bool(GameState.flag("home_exit")):
		stage = Stage.FREE
	elif bool(GameState.flag("home_windows")):
		stage = Stage.OUTSIDE
	elif bool(GameState.flag("home_note")):
		stage = Stage.WINDOWS if _supplies_ready() else Stage.SUPPLIES
	else:
		stage = Stage.NOTE


func _supplies_ready() -> bool:
	return GameState.has_item("boards") and GameState.has_item("hammer") and GameState.item_count("nails") >= 2


func _inside_apartment() -> bool:
	if player == null or not is_instance_valid(player) or world == null:
		return false
	var p := player.global_position
	var home := world.home_point
	return absf(p.x - home.x) < 17.5 and absf(p.z - home.z) < 6.9 and p.y > -1.0 and p.y < 3.6


func _outside_home() -> bool:
	if player == null or not is_instance_valid(player) or world == null:
		return false
	var p := player.global_position
	var home := world.home_point
	return Vector2(p.x - home.x, p.z - home.z).length() > 27.0 or p.y < -1.5


# =====================================================================
#  Обработка интерактивных предметов
# =====================================================================

func handle_quest(obj: QuestObject) -> bool:
	match obj.kind:
		"note":
			return _take_note(obj)
		"supply":
			return _take_supply(obj)
		"window":
			return _board_window(obj)
	return false


func _take_note(obj: QuestObject) -> bool:
	var first := not bool(GameState.flag("home_note"))
	GameState.set_flag("home_note", true)
	obj.done = true
	if first:
		SFX.play("pickup", -12.0, 1.15)
	if first and stage <= Stage.NOTE:
		stage = Stage.SUPPLIES
		GameState.set_objective("Спуститься в подвал и забрать доски, молоток и гвозди")
		var options: Array = []
		options.append({"text": "Сложить записку в карман и спуститься в подвал", "action": _hint_basement})
		GameState.ask("Записка мамы", NOTE_TEXT, options)
	else:
		GameState.ask("Записка мамы", NOTE_TEXT, [{"text": "Убрать записку", "action": null}])
	return true


func _hint_basement() -> void:
	GameState.msg("В подвал ведёт лестница в прихожей. Мамин почерк ещё стоит перед глазами.", "info")


func _take_supply(obj: QuestObject) -> bool:
	var item := String(obj.payload.get("item", ""))
	var count := int(obj.payload.get("count", 1))
	var item_name := String(ItemsDB.item(item).get("name", "вещь"))
	var left := GameState.add_item(item, count, true)
	if left >= count:
		GameState.msg("В рюкзаке нет места для «%s»." % item_name, "warn")
		return false
	obj.take_away()
	GameState.set_flag(String(obj.payload.get("flag", "")), true)
	SFX.play("pickup", -6.0, 1.0)
	GameState.msg("Взято: %s" % item_name, "good")
	_refresh_supply_stage()
	return true


func _refresh_supply_stage() -> void:
	if stage == Stage.NOTE:
		stage = Stage.SUPPLIES
	if _supplies_ready():
		if stage == Stage.SUPPLIES:
			GameState.set_objective("Отнести доски, молоток и гвозди в квартиру")
			GameState.msg("Всё нужное в рюкзаке. Поднимайся в квартиру и закрывай окна.", "info")
		return
	var need: Array = []
	if not GameState.has_item("boards"):
		need.append("доски")
	if not GameState.has_item("hammer"):
		need.append("молоток")
	if GameState.item_count("nails") < 2:
		need.append("гвозди")
	if stage == Stage.SUPPLIES and not need.is_empty():
		GameState.set_objective("Забрать в подвале: %s" % ", ".join(need))


func _board_window(obj: QuestObject) -> bool:
	if obj.done:
		return false
	if not _supplies_ready():
		GameState.msg("Нужны доски, молоток и гвозди — они в подвале.", "warn")
		return false
	GameState.remove_item("nails", 2)
	obj.show_boards()
	windows_done += 1
	SFX.play("lamp_click", -5.0, 0.8)
	SFX.play("step_wood_1", -7.0, 0.85)
	if player != null and is_instance_valid(player):
		player.shake(0.25)
	if windows_done >= windows_total:
		GameState.set_flag("home_windows", true)
		stage = Stage.OUTSIDE
		GameState.set_objective("Все окна заколочены. Выйти на улицу и осмотреть двор")
		GameState.msg("Последняя доска встала на место. В квартире стало темно и тихо.", "story")
		GameState.msg("Теперь можно выйти. Только осторожно.", "info")
	else:
		GameState.set_objective("Заколотить окна в квартире (%d/%d)" % [windows_done, windows_total])
	return true


# =====================================================================
#  Проверки по ходу игры
# =====================================================================

func _process(_delta: float) -> void:
	if stage == Stage.NONE or stage == Stage.FREE:
		return
	if player == null or not is_instance_valid(player):
		return

	if stage == Stage.SUPPLIES and _supplies_ready() and _inside_apartment():
		stage = Stage.WINDOWS
		windows_done = 0
		for node in get_tree().get_nodes_in_group("quest_objects"):
			var obj := node as QuestObject
			if obj != null and obj.kind == "window" and obj.done:
				windows_done += 1
		GameState.set_objective("Заколотить окна в квартире (%d/%d)" % [windows_done, windows_total])
		GameState.msg("Здесь холодно тянет из окон. Доски, молоток и гвозди на месте.", "info")
		GameState.msg("Подойди к окну и ударь молотком — ЛКМ или E.", "info")

	if stage == Stage.OUTSIDE and _outside_home():
		stage = Stage.FREE
		GameState.set_flag("home_exit", true)
		GameState.msg("Ты выходишь из подъезда. Город выглядит так, будто его смяли в кулаке.", "story")
		if main != null and main.has_method("on_home_missions_done"):
			main.call("on_home_missions_done")


## Текущее задание — для сохранения и интерфейса.
func current_hint() -> String:
	return GameState.objective

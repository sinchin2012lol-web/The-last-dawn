extends Node
class_name StorySystem
## Сюжет: записка мамы, собака, радио, мост эвакуации и концовки.

var main: Node
var player: Player
var world: WorldBuilder

var _stage := 0
var _started := false
var _timer := 0.0
var _bridge_hint_told := false
var _radio_used := false
var _evac_choice_open := false
var _dog_note_shown := false
var _waiting_radio_tip := false
var _evac_locked_until := 0.0
var _night_hint_shown := false


func setup(main_ref: Node, player_ref: Player, world_ref: WorldBuilder) -> void:
	main = main_ref
	player = player_ref
	world = world_ref


func start() -> void:
	if _started:
		return
	_started = true
	GameState.add_item("photo", 1, true)
	var options: Array = []
	options.append({
		"text": "Выйти на улицу",
		"action": func() -> void: _after_intro(),
	})
	GameState.ask(
		"День 1. Квартира на Дорожной",
		"Сначала ты подумал, что это гроза. Потом стекло в кухне лопнуло, и стало очень тихо.\n\n"
		+ "Выбитое окно в комнате заколочено фанерой. В прихожей всё ещё висит мамина куртка, "
		+ "а на кухне так и стоит кружка с недопитым чаем.\n\n"
		+ "На столе лежит записка, написанная быстрым почерком: «Мирон, я за водой. Не выходи из дома. "
		+ "В подвале консервы. Я вернусь. Обязательно».\n\n"
		+ "Прошло два дня. Света нет. Воды нет. Мамы нет.\n\n"
		+ "Ты стоишь посреди комнаты и держишь в кармане фотографию, на которой вам ещё всем хорошо.",
		options
	)
	GameState.set_objective("Обыскать квартиру и выйти на Дорожную")
	GameState.set_flag("intro_seen", true)


## Тихий старт основной линии: без вступительного диалога — его заменили
## домашние задания (записка мамы, подвал, окна).
func begin_quiet() -> void:
	if _started:
		return
	_started = true
	_stage = 0
	GameState.add_item("photo", 1, true)
	GameState.set_flag("intro_seen", true)
	GameState.msg("В кармане — фотография: мама, папа и ты. Всё ещё здесь.", "story")


func _after_intro() -> void:
	GameState.msg("Ты закрываешь за собой дверь квартиры. Во дворе тихо, только ветер гоняет пыль по Дорожной.", "story")
	GameState.msg("Город выглядит так, будто его кто-то смял в кулаке.", "story")
	if main != null and main.has_method("focus_gameplay"):
		main.call("focus_gameplay")


func _process(delta: float) -> void:
	if not _started:
		return
	if GameState.ending_id != "" and not GameState.free_play:
		return
	_timer += delta

	if not _night_hint_shown and not bool(GameState.shelter["found"]) and GameState.time_of_day > 19.5:
		_night_hint_shown = true
		GameState.msg("Темнеет. Нужно найти дом, где можно закрыть дверь и переночевать.", "warn")
		GameState.msg("На карте (M) отмечен разрушенный дом на юге — там можно устроить убежище.", "info")

	match _stage:
		0:
			if _has_food_and_water():
				_stage = 1
				_dog_hint()
			elif _timer > 300.0:
				_stage = 1
				_dog_hint()
		1:
			if bool(GameState.dog["met"]) or not bool(GameState.dog["alive"]) or bool(GameState.flag("intro_seen")) and GameState.day >= 3 and _timer > 600.0:
				if bool(GameState.dog["met"]):
					_after_dog()
				else:
					_stage = 2
					_radio_hint()
		2:
			if _has_radio_ready() and not _radio_used:
				_radio_scene()
		3:
			if _near_evac():
				_evac_scene()
		4:
			pass


func _has_food_and_water() -> bool:
	var water := GameState.has_item("water_bottle") or GameState.has_item("dirty_water")
	var food := GameState.has_item("canned_food") or GameState.has_item("bread") or GameState.has_item("berries") or GameState.has_item("chocolate")
	return water and food


func _has_radio_ready() -> bool:
	return GameState.has_item("radio") and GameState.has_item("batteries")


func _near_evac() -> bool:
	if world == null:
		return false
	return player.global_position.distance_to(world.evac_point) < 16.0


# =====================================================================
#  Собака
# =====================================================================

func _dog_hint() -> void:
	GameState.set_objective("Проверить двор: откуда-то доносится скулёж")
	GameState.msg("Откуда-то из дворов доносится тихий, прерывистый скулёж. Кто-то живой.", "story")
	GameState.set_flag("dog_hint", true)
	_dog_note_shown = true


func _after_dog() -> void:
	_stage = 2
	if bool(GameState.dog["alive"]) and float(GameState.dog["trust"]) >= 18.0:
		GameState.set_objective("Найти радио и батарейки — услышать, что происходит в мире")
		GameState.msg("Теперь вы вдвоём. Одному в этом городе слишком тихо.", "story")
	else:
		GameState.set_objective("Найти радио и батарейки — услышать, что происходит в мире")
	_radio_hint()


func _radio_hint() -> void:
	if _waiting_radio_tip:
		return
	_waiting_radio_tip = true
	GameState.msg("В полиции и школе часто бывают батарейки. И где-то в городе должен быть приёмник.", "info")


# =====================================================================
#  Радио
# =====================================================================

func _radio_scene() -> void:
	_radio_used = true
	_stage = 3
	SFX.play("radio", -4.0)
	GameState.msg("Ты вставляешь батарейки и крутишь колёсико. Сквозь треск пробивается голос.", "story")
	var options: Array = []
	options.append({"text": "Слушать дальше", "action": null})
	_radio_result()
	GameState.ask(
		"Радио",
		"«...повторяю для всех, кто слышит: пункт эвакуации — мост через реку на северной окраине. "
		+ "Автобусы уходят каждое утро до полудня. Приходите с документами, если они у вас остались. "
		+ "Не выходите ночью. Не открывайте незнакомым. Держитесь...»",
		options
	)


func _radio_result() -> void:
	GameState.set_flag("evac_known", true)
	for lm in world.landmarks:
		if String(lm.get("kind", "")) == "evac":
			lm["hidden"] = false
	GameState.set_objective("Дойти до моста эвакуации на севере города")
	GameState.msg("Мост на севере. Если идти по главной улице — к рассвету можно успеть.", "story")
	GameState.add_stat("morale", 15.0)
	GameState.msg("Впервые за много дней ты чувствуешь что-то похожее на надежду.", "good")


# =====================================================================
#  Мост и концовки
# =====================================================================

func _evac_scene() -> void:
	if _evac_choice_open or _timer < _evac_locked_until:
		return
	if not bool(GameState.flag("evac_known")):
		if not _bridge_hint_told:
			_bridge_hint_told = true
			GameState.msg("Мост пуст. Ни автобусов, ни людей. Ты не знаешь, когда будет следующий.", "warn")
		return
	_evac_choice_open = true
	GameState.msg("Мост. За ним — другая жизнь. Или просто другая сторона города.", "story")
	var options: Array = []
	var dog_ok := bool(GameState.dog["alive"]) and float(GameState.dog["trust"]) >= 40.0
	if dog_ok:
		options.append({
			"text": "Перейти мост вместе с %s" % GameState.dog_name(),
			"action": func() -> void: _ending_together(),
		})
	options.append({
		"text": "Перейти мост одному",
		"action": func() -> void: _ending_alone(),
	})
	options.append({
		"text": "Остаться в городе",
		"action": func() -> void: _ending_stay(),
	})
	var text := "Ты стоишь у бетонного ограждения. Внизу — серая вода, впереди — пустая дорога на другой берег.\n\n"
	if dog_ok:
		text += "%s сидит рядом и смотрит туда же, куда и ты. Она пойдёт за тобой куда угодно." % GameState.dog_name()
	elif bool(GameState.dog["alive"]):
		text += "Собака держится в стороне: она ещё не настолько тебе верит."
	elif bool(GameState.dog["met"]):
		text += "Ты вспоминаешь, как она скулила во дворе. Ты не успел."
	else:
		text += "Ты так и не дошёл до того двора. Может быть, там всё ещё кто-то ждёт."
	text += "\n\nЧто ты выберешь?"
	GameState.ask("Мост эвакуации", text, options)


func _ending_together() -> void:
	var dname := GameState.dog_name()
	var text := "Вы перешли мост, когда небо из серого стало розовым, а потом просто светлым.\n\n"
	text += "%s шла рядом, не отставая ни на шаг, и её лапы оставляли следы на мокром асфальте.\n\n" % dname
	text += "На той стороне был автобус, чужие руки, тёплый плед и горячий чай в железной кружке. "
	text += "Тебя спросили, как тебя зовут. Ты ответил: «Мирон». И добавил: «А это %s. Она со мной».\n\n" % dname
	text += "Город остался позади — тихий, пустой, как дом, из которого унесли всё, кроме памяти. "
	text += "Ты не знал, вернётся ли мама. Но теперь ты точно знал, что тебя кто-то будет ждать."
	GameState.end_game("dawn_together", "Рассвет вдвоём", text)


func _ending_alone() -> void:
	var extra := ""
	if bool(GameState.dog["met"]) and not bool(GameState.dog["alive"]):
		extra = "\n\nТы обернулся один раз. Позади был только город и то место у стены, куда ты не вернулся."
	GameState.end_game(
		"dawn_alone",
		"Один переход",
		"Ты перешёл мост один. Никто не ткнулся носом в ладонь, никто не сбивал тебя с шага.\n\n"
		+ "В автобусе тебе дали плед и чай. Ты сказал, что тебя зовут Мирон и что у тебя был друг. "
		+ "Тебе поверили." + extra
	)


func _ending_stay() -> void:
	GameState.set_objective("Выжить столько, сколько получится")
	GameState.end_game(
		"keeper",
		"Хранитель города",
		"Ты смотрел вслед автобусу, пока он не стал точкой на сером асфальте. А потом развернулся и пошёл обратно.\n\n"
		+ "В этом городе остался твой дом. И, может быть, мама ещё вернётся — и должна найти тебя здесь, а не где-то на другом берегу.\n\n"
		+ "Ты знаешь каждый двор и каждую дыру в стене. Ты научился выживать. Значит, научишься и ждать."
	)


## Восстановить этап сюжета после загрузки сохранения.
func restore_stage() -> void:
	_started = true
	_timer = 0.0
	if bool(GameState.flag("evac_known")):
		_stage = 3
	elif bool(GameState.dog["met"]) or not bool(GameState.dog["alive"]):
		_stage = 2
		_waiting_radio_tip = true
	elif bool(GameState.flag("dog_hint")):
		_stage = 1
	else:
		_stage = 0
	_radio_used = bool(GameState.flag("evac_known"))


## Вызывается после концовки, если игрок выбрал свободную игру.
func on_dialog_closed() -> void:
	_evac_choice_open = false
	_evac_locked_until = _timer + 20.0


func continue_free_play() -> void:
	_stage = 5
	GameState.free_play = true
	_evac_choice_open = false
	GameState.set_objective("Свободная игра: выжить в городе")

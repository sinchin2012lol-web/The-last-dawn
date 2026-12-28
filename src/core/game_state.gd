extends Node
## Автозагрузка GameState — сердце игры.
##
## Здесь живёт всё, что нужно сохранить: сложность, время, показатели
## выживания, инвентарь, овчарка, убежище, сюжетные флаги и концовки.

signal message_posted(text: String, kind: String)
signal stats_changed()
signal inventory_changed()
signal objective_changed(text: String)
signal dialog_requested(title: String, text: String, options: Array)
signal ending_requested(id: String, title: String, text: String)
signal dog_changed()
signal day_changed(day: int)
signal flag_changed(key: String, value: Variant)
signal damage_taken(amount: float)
signal shelter_changed()
signal shelter_panel_requested()

const SAVE_PATH := "user://last_dawn_save.json"
const SETTINGS_PATH := "user://last_dawn_settings.json"
const DAY_LENGTH_SECONDS := 1440.0  # одни игровые сутки = 24 реальные минуты
const BASE_CAPACITY := 14.0

const DIFFICULTIES := {
	"easy": {
		"name": "Лёгкая",
		"desc": "Голод и холод мягче, грабителей меньше. Для истории.",
		"drain": 0.7, "raiders": 0.6, "loot": 1.3, "damage": 0.65,
	},
	"normal": {
		"name": "Обычная",
		"desc": "Так задумано: каждый день — выбор.",
		"drain": 1.0, "raiders": 1.0, "loot": 1.0, "damage": 1.0,
	},
	"hard": {
		"name": "Сложная",
		"desc": "Мало еды, много людей и очень холодные ночи.",
		"drain": 1.3, "raiders": 1.45, "loot": 0.75, "damage": 1.35,
	},
}

# --- настройки (сохраняются отдельно от партии) ---
var difficulty: String = "normal"
var mouse_sensitivity: float = 0.22
var master_volume: float = 0.9
var invert_y: bool = false
var fov: float = 78.0
var show_hints: bool = true
var graphics_quality: int = 2  # 0 — низкое, 1 — среднее, 2 — высокое
var brightness: float = 1.0    # 0.7…1.4 — общая яркость картинки

# --- состояние партии ---
var seed_value: int = 0
var day: int = 1
var time_of_day: float = 8.0
var stats := {
	"health": 100.0,
	"food": 82.0,
	"water": 80.0,
	"energy": 88.0,
	"warmth": 66.0,
	"morale": 52.0,
}
var dog := {
	"met": false,
	"alive": true,
	"name": "",
	"health": 62.0,
	"food": 28.0,
	"trust": 0.0,
	"unfed": 0.0,
	"with_player": false,
	"dead_notified": false,
}
var shelter := {
	"found": false,
	"level": 0,
	"position": Vector3.ZERO,
}
var inventory: Array = []
var looted: Array = []
var flags: Dictionary = {}
var objective: String = ""
var ending_id: String = ""
var free_play: bool = false
var play_time: float = 0.0
var weather: String = "clear"
var equipped: String = ""
var sick: bool = false
var saved_player_pos := Vector3.ZERO
var dead_reason: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	SFX.apply_volume(master_volume)
	if not flags.has("intro_seen"):
		flags["intro_seen"] = false


# =====================================================================
#  Настройки
# =====================================================================

func load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var data: Dictionary = parsed
	difficulty = String(data.get("difficulty", difficulty))
	mouse_sensitivity = float(data.get("mouse_sensitivity", mouse_sensitivity))
	master_volume = float(data.get("master_volume", master_volume))
	invert_y = bool(data.get("invert_y", invert_y))
	fov = float(data.get("fov", fov))
	show_hints = bool(data.get("show_hints", show_hints))
	graphics_quality = clampi(int(data.get("graphics_quality", graphics_quality)), 0, 2)
	brightness = clampf(float(data.get("brightness", brightness)), 0.7, 1.4)


func save_settings() -> void:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({
		"difficulty": difficulty,
		"mouse_sensitivity": mouse_sensitivity,
		"master_volume": master_volume,
		"invert_y": invert_y,
		"fov": fov,
		"show_hints": show_hints,
		"graphics_quality": graphics_quality,
		"brightness": brightness,
	}, "\t"))
	f.close()


func difficulty_cfg() -> Dictionary:
	return DIFFICULTIES.get(difficulty, DIFFICULTIES["normal"])


# =====================================================================
#  Новая игра и сохранения
# =====================================================================

func new_game(difficulty_id: String = "") -> void:
	if difficulty_id != "":
		difficulty = difficulty_id
	seed_value = int(Time.get_unix_time_from_system()) % 100000 + randi() % 1000
	day = 1
	time_of_day = 7.5
	stats = {"health": 100.0, "food": 82.0, "water": 74.0, "energy": 88.0, "warmth": 66.0, "morale": 52.0}
	dog = {
		"met": false, "alive": true, "name": "", "health": 62.0, "food": 28.0,
		"trust": 0.0, "unfed": 0.0, "with_player": false, "dead_notified": false,
	}
	shelter = {"found": false, "level": 0, "position": Vector3.ZERO}
	inventory = []
	looted = []
	# в кармане с самого начала — фонарик и запас батареек
	add_item("flashlight", 1, true)
	add_item("batteries", 3, true)
	flags = {"intro_seen": false}
	objective = ""
	ending_id = ""
	free_play = false
	play_time = 0.0
	weather = "clear"
	equipped = ""
	sick = false
	dead_reason = ""
	save_settings()


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_game(player_pos: Vector3, announce: bool = true) -> void:
	saved_player_pos = player_pos
	var data := {
		"version": 1,
		"seed": seed_value,
		"difficulty": difficulty,
		"day": day,
		"time": time_of_day,
		"stats": stats.duplicate(true),
		"dog": dog.duplicate(true),
		"shelter": {
			"found": shelter["found"],
			"level": shelter["level"],
			"position": _v3_to_array(shelter["position"]),
		},
		"inventory": inventory.duplicate(true),
		"looted": looted.duplicate(),
		"flags": flags.duplicate(true),
		"objective": objective,
		"ending": ending_id,
		"free_play": free_play,
		"play_time": play_time,
		"weather": weather,
		"equipped": equipped,
		"sick": sick,
		"player_pos": _v3_to_array(player_pos),
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		msg("Не удалось сохранить игру.", "bad")
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	if announce:
		msg("Игра сохранена.", "good")


func load_game() -> bool:
	if not has_save():
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var data: Dictionary = parsed
	seed_value = int(data.get("seed", 1))
	difficulty = String(data.get("difficulty", "normal"))
	day = int(data.get("day", 1))
	time_of_day = float(data.get("time", 8.0))
	var st: Dictionary = data.get("stats", {})
	for key in stats.keys():
		stats[key] = float(st.get(key, stats[key]))
	var dg: Dictionary = data.get("dog", {})
	for key in dog.keys():
		if dg.has(key):
			dog[key] = dg[key]
	dog["alive"] = bool(dog["alive"])
	dog["met"] = bool(dog["met"])
	dog["with_player"] = bool(dog["with_player"])
	var sh: Dictionary = data.get("shelter", {})
	shelter["found"] = bool(sh.get("found", false))
	shelter["level"] = int(sh.get("level", 0))
	shelter["position"] = _array_to_v3(sh.get("position", [0, 0, 0]))
	inventory = data.get("inventory", [])
	looted = data.get("looted", [])
	flags = data.get("flags", {})
	objective = String(data.get("objective", ""))
	ending_id = String(data.get("ending", ""))
	free_play = bool(data.get("free_play", false))
	play_time = float(data.get("play_time", 0.0))
	weather = String(data.get("weather", "clear"))
	equipped = String(data.get("equipped", ""))
	sick = bool(data.get("sick", false))
	saved_player_pos = _array_to_v3(data.get("player_pos", [0, 0, 0]))
	# старое сохранение без фонарика: выдаём, иначе игрок остаётся без света
	if not has_item("flashlight"):
		add_item("flashlight", 1, true)
	if item_count("batteries") < 1:
		add_item("batteries", 2, true)
	return true


func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


func _v3_to_array(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


func _array_to_v3(a: Variant) -> Vector3:
	if typeof(a) != TYPE_ARRAY:
		return Vector3.ZERO
	var arr: Array = a
	if arr.size() < 3:
		return Vector3.ZERO
	return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))


# =====================================================================
#  Сообщения, задачи, диалоги
# =====================================================================

func msg(text: String, kind: String = "info") -> void:
	message_posted.emit(text, kind)
	print("[%s] %s" % [kind, text])


func set_objective(text: String) -> void:
	objective = text
	objective_changed.emit(text)


func ask(title: String, text: String, options: Array) -> void:
	dialog_requested.emit(title, text, options)


func flag(key: String) -> Variant:
	return flags.get(key, false)


func set_flag(key: String, value: Variant = true) -> void:
	flags[key] = value
	flag_changed.emit(key, value)


# =====================================================================
#  Время
# =====================================================================

func advance_time(hours: float) -> void:
	time_of_day += hours
	while time_of_day >= 24.0:
		time_of_day -= 24.0
		_new_day()


func tick_clock(delta: float) -> void:
	time_of_day += delta * (24.0 / DAY_LENGTH_SECONDS)
	if time_of_day >= 24.0:
		time_of_day -= 24.0
		_new_day()


func _new_day() -> void:
	day += 1
	day_changed.emit(day)


func is_night() -> bool:
	return time_of_day >= 21.0 or time_of_day < 6.0


func is_dark() -> bool:
	return time_of_day >= 20.0 or time_of_day < 6.5


func time_string() -> String:
	var h := int(floor(time_of_day))
	var m := int((time_of_day - h) * 60.0)
	return "%02d:%02d" % [h, m]


func weather_name() -> String:
	match weather:
		"clear":
			return "Ясно"
		"rain":
			return "Дождь"
		"snow":
			return "Снег"
		"fog":
			return "Туман"
		"storm":
			return "Гроза"
		"ash":
			return "Пепел в воздухе"
		_:
			return "Пасмурно"


# =====================================================================
#  Показатели выживания
# =====================================================================

func add_stat(key: String, value: float) -> void:
	if not stats.has(key):
		return
	stats[key] = clampf(float(stats[key]) + value, 0.0, 100.0)


func damage(amount: float, reason: String = "") -> void:
	if amount <= 0.0:
		return
	stats["health"] = clampf(float(stats["health"]) - amount, 0.0, 100.0)
	if float(stats["health"]) <= 0.0 and ending_id == "":
		dead_reason = reason
		_die(reason)


func heal(amount: float) -> void:
	add_stat("health", amount)


func make_sick(text: String = "Тебя знобит. Кажется, ты простудился.") -> void:
	if sick:
		return
	sick = true
	add_stat("morale", -12.0)
	msg(text, "bad")


func cure() -> void:
	if sick:
		sick = false
		msg("Стало легче. Жар отступил.", "good")


func _die(reason: String) -> void:
	var text := "Ты больше не встал. Город остался ждать другого утра."
	match reason:
		"голод":
			text = "Голод оказался сильнее. Ты уснул на холодном полу и больше не проснулся."
		"жажда":
			text = "Вода закончилась раньше надежды. Город стал слишком сухим."
		"холод":
			text = "Холод забрал последние силы. Ты свернулся у стены и перестал чувствовать пальцы."
		"грабитель":
			text = "Они пришли за твоим рюкзаком. Уйти не получилось."
		"обстрел":
			text = "Стена рухнула быстрее, чем ты успел понять, что происходит."
		"болезнь":
			text = "Жар не отпускал. Ты слушал, как дождь стучит по крыше, и он стал тише."
	end_game("death", "Тишина", text)


func end_game(id: String, title: String, text: String) -> void:
	if ending_id != "":
		return
	ending_id = id
	ending_requested.emit(id, title, text)


func start_free_play() -> void:
	free_play = true
	msg("Ты остался в городе. История продолжится, пока ты жив.", "story")


# Обновление показателей. ctx заполняет игрок (где он, что делает).
func tick(delta: float, ctx: Dictionary) -> void:
	if ending_id != "" and not free_play:
		return
	play_time += delta
	var mult := float(difficulty_cfg().get("drain", 1.0))
	var sleeping := bool(ctx.get("sleeping", false))
	var indoors := bool(ctx.get("indoors", false))
	var near_fire := bool(ctx.get("near_fire", false))
	var moving := bool(ctx.get("moving", false))
	var sprinting := bool(ctx.get("sprinting", false))
	var clothing := float(ctx.get("clothing_warmth", 0.0))
	var wet := bool(ctx.get("wet", false))
	var shelter_level := int(shelter["level"])
	var night := is_night()

	if sleeping:
		stats["energy"] = min(100.0, float(stats["energy"]) + 2.4 * delta)
		stats["warmth"] = min(100.0, float(stats["warmth"]) + 0.6 * delta)
		stats["health"] = min(100.0, float(stats["health"]) + 0.08 * delta)
		stats["food"] -= 0.02 * delta * mult
		stats["water"] -= 0.03 * delta * mult
		stats["morale"] += 0.01 * delta
	else:
		stats["food"] -= 0.0380 * delta * mult * (1.25 if sprinting else 1.0)
		stats["water"] -= 0.0500 * delta * mult * (1.2 if sprinting else 1.0)
		var energy_rate := 0.053
		if sprinting:
			energy_rate += 0.2
		elif not moving:
			energy_rate *= 0.45
		stats["energy"] -= energy_rate * delta * mult

		var target := 78.0 + clothing
		if indoors:
			target += 6.0
		if near_fire:
			target += 26.0
		if night:
			target -= 20.0
		if wet:
			target -= 18.0
		match weather:
			"rain":
				target -= 10.0
			"snow":
				target -= 24.0
			"storm":
				target -= 14.0
			"fog":
				target -= 6.0
			"ash":
				target -= 4.0
		target += shelter_level * 5.0
		stats["warmth"] = move_toward(float(stats["warmth"]), clampf(target, 0.0, 100.0), 3.0 * delta)

		var morale_rate := -0.0035
		if night:
			morale_rate -= 0.004
		if bool(dog["alive"]) and bool(dog["with_player"]):
			morale_rate += 0.005
		elif bool(dog["met"]) and not bool(dog["alive"]):
			morale_rate -= 0.005
		if bool(shelter["found"]):
			morale_rate += 0.002
		if sick:
			morale_rate -= 0.006
		stats["morale"] += morale_rate * delta

	stats["food"] = clampf(float(stats["food"]), 0.0, 100.0)
	stats["water"] = clampf(float(stats["water"]), 0.0, 100.0)
	stats["energy"] = clampf(float(stats["energy"]), 0.0, 100.0)
	stats["warmth"] = clampf(float(stats["warmth"]), 0.0, 100.0)
	stats["morale"] = clampf(float(stats["morale"]), 0.0, 100.0)

	if float(stats["food"]) <= 0.0:
		damage(0.3 * delta * mult, "голод")
	if float(stats["water"]) <= 0.0:
		damage(0.45 * delta * mult, "жажда")
	if float(stats["warmth"]) < 22.0:
		damage((22.0 - float(stats["warmth"])) / 22.0 * 0.24 * delta * mult, "холод")
		if float(stats["warmth"]) < 14.0 and randf() < delta * 0.004:
			make_sick("Ты замёрз и начал кашлять. Нужно тепло.")
	if sick:
		damage(0.045 * delta * mult, "болезнь")
	if float(stats["energy"]) <= 0.0:
		damage(0.05 * delta, "")
	# Медленное восстановление, если всё более-менее в порядке.
	if float(stats["food"]) > 45.0 and float(stats["water"]) > 45.0 and float(stats["morale"]) > 35.0 and not sick:
		heal(0.012 * delta * difficulty_cfg().get("damage", 1.0))


func cold_slowdown() -> float:
	if float(stats["warmth"]) < 25.0:
		return 0.72
	if float(stats["energy"]) < 12.0:
		return 0.8
	return 1.0


# =====================================================================
#  Инвентарь и вес
# =====================================================================

func weight_capacity() -> float:
	var cap := BASE_CAPACITY
	for entry in inventory:
		var data: Dictionary = ItemsDB.item(String(entry.get("id", "")))
		cap += float(data.get("capacity", 0.0))
	return cap


func total_weight() -> float:
	var total := 0.0
	for entry in inventory:
		total += ItemsDB.weight_of(String(entry.get("id", ""))) * int(entry.get("count", 0))
	return total


func item_count(id: String) -> int:
	for entry in inventory:
		if String(entry.get("id", "")) == id:
			return int(entry.get("count", 0))
	return 0


func has_item(id: String, count: int = 1) -> bool:
	return item_count(id) >= count


## Возвращает сколько НЕ влезло.
func add_item(id: String, count: int = 1, silent: bool = false) -> int:
	if count <= 0:
		return 0
	var weight := ItemsDB.weight_of(id)
	var space := weight_capacity() - total_weight()
	var can_take := count
	if weight > 0.0:
		can_take = int(floor((space + 0.0001) / weight))
		can_take = clampi(can_take, 0, count)
	if can_take <= 0:
		if not silent:
			msg("Рюкзак переполнен: %s не влезает." % ItemsDB.item_name(id), "bad")
		return count
	var found := false
	for entry in inventory:
		if String(entry.get("id", "")) == id:
			entry["count"] = int(entry.get("count", 0)) + can_take
			found = true
			break
	if not found:
		inventory.append({"id": id, "count": can_take})
	if not silent:
		msg("+ %s ×%d (%s)" % [ItemsDB.item_name(id), can_take, weight_string(id, can_take)], "pickup")
		SFX.play("pickup", -6.0)
	inventory_changed.emit()
	if ItemsDB.kind_of(id) in ["weapon", "melee"]:
		auto_equip()
	return count - can_take


func remove_item(id: String, count: int = 1) -> bool:
	if count <= 0:
		return true
	if item_count(id) < count:
		return false
	var left := count
	var idx := 0
	while idx < inventory.size():
		var entry: Dictionary = inventory[idx]
		if String(entry.get("id", "")) == id:
			var have := int(entry.get("count", 0))
			var take := mini(have, left)
			entry["count"] = have - take
			left -= take
			if int(entry["count"]) <= 0:
				inventory.remove_at(idx)
				continue
		idx += 1
	if equipped == id and item_count(id) == 0:
		equipped = ""
	inventory_changed.emit()
	return left == 0


func weight_string(id: String, count: int) -> String:
	return "%.1f кг" % (ItemsDB.weight_of(id) * count)


func load_state_string() -> String:
	return "%.1f / %.1f кг" % [total_weight(), weight_capacity()]


func ammo_count() -> int:
	var data: Dictionary = ItemsDB.item(equipped)
	var ammo_id := String(data.get("ammo", ""))
	if ammo_id == "":
		return 0
	return item_count(ammo_id)


func has_weapon() -> bool:
	return equipped != "" and ItemsDB.kind_of(equipped) in ["weapon", "melee"]


## Экипировать лучшее оружие, если ничего не выбрано.
func auto_equip() -> void:
	if has_weapon():
		return
	for candidate in ["pistol", "knife", "shiv"]:
		if has_item(candidate):
			equipped = candidate
			inventory_changed.emit()
			return


func use_item(id: String) -> void:
	var data: Dictionary = ItemsDB.item(id)
	if data.is_empty() or item_count(id) <= 0:
		return
	var kind := String(data.get("kind", "misc"))
	if kind == "weapon" or kind == "ammo":
		return
	if kind == "melee":
		equipped = id
		inventory_changed.emit()
		msg("В руке — %s." % ItemsDB.item_name(id))
		return
	if kind == "clothes":
		msg("%s работает, пока лежит в рюкзаке." % ItemsDB.item_name(id))
		return
	if kind == "tool":
		msg(ItemsDB.describe(id))
		return
	if kind == "story":
		msg(ItemsDB.describe(id), "story")
		add_stat("morale", 6.0)
		return
	if data.has("health"):
		add_stat("health", float(data["health"]))
	if data.has("food"):
		add_stat("food", float(data["food"]))
	if data.has("water"):
		add_stat("water", float(data["water"]))
	if data.has("morale"):
		add_stat("morale", float(data["morale"]))
	if data.has("warmth_passive"):
		add_stat("warmth", 8.0)
	if bool(data.get("cures", false)):
		cure()
	remove_item(id, 1)
	match kind:
		"food", "dogfood":
			SFX.play("eat", -4.0)
			msg("Ты съел: %s." % ItemsDB.item_name(id))
		"water":
			SFX.play("drink", -4.0)
			msg("Ты выпил: %s." % ItemsDB.item_name(id))
		"med":
			msg("Ты использовал: %s." % ItemsDB.item_name(id), "good")
		_:
			msg("Ты использовал: %s." % ItemsDB.item_name(id))
	stats_changed.emit()


func quick_use() -> void:
	for candidate in ["water_bottle", "canned_food", "bread", "bandage"]:
		if has_item(candidate):
			use_item(candidate)
			return
	msg("Нечего использовать.", "bad")


func craft(recipe_index: int) -> void:
	if recipe_index < 0 or recipe_index >= ItemsDB.RECIPES.size():
		return
	var recipe: Dictionary = ItemsDB.RECIPES[recipe_index]
	var need: Dictionary = recipe.get("in", {})
	for id in need.keys():
		if not has_item(String(id), int(need[id])):
			msg("Не хватает: %s." % ItemsDB.item_name(String(id)), "bad")
			return
	var out_id := String(recipe.get("out", ""))
	var out_count := int(recipe.get("count", 1))
	var out_weight := ItemsDB.weight_of(out_id) * out_count
	var in_weight := 0.0
	for id in need.keys():
		in_weight += ItemsDB.weight_of(String(id)) * int(need[id])
	if total_weight() - in_weight + out_weight > weight_capacity() + 0.01:
		msg("Не хватит места в рюкзаке.", "bad")
		return
	for id in need.keys():
		remove_item(String(id), int(need[id]))
	add_item(out_id, out_count)
	msg("Готово: %s." % ItemsDB.item_name(out_id), "good")


# =====================================================================
#  Овчарка
# =====================================================================

func dog_name() -> String:
	var n := String(dog["name"])
	return n if n != "" else "овчарка"


func meet_dog() -> void:
	dog["met"] = true
	dog_changed.emit()


func feed_dog() -> bool:
	if not bool(dog["alive"]):
		return false
	var used := ""
	if has_item("dog_food"):
		used = "dog_food"
	elif has_item("canned_food"):
		used = "canned_food"
	elif has_item("bread"):
		used = "bread"
	if used == "":
		msg("Нужно чем-то накормить собаку: корм, консервы или сухари.", "bad")
		return false
	remove_item(used, 1)
	var trust_gain := 22.0 if used == "dog_food" else 13.0
	dog["food"] = min(100.0, float(dog["food"]) + (40.0 if used == "dog_food" else 22.0))
	dog["trust"] = min(100.0, float(dog["trust"]) + trust_gain)
	dog["unfed"] = 0.0
	dog["health"] = min(100.0, float(dog["health"]) + 6.0)
	if float(dog["trust"]) >= 20.0:
		dog["with_player"] = true
	dog_changed.emit()
	msg("%s ест из твоих рук." % dog_name().capitalize(), "good")
	SFX.play("eat", -8.0)
	return true


func dog_tick(delta: float, nearby: bool) -> void:
	if not bool(dog["met"]) or not bool(dog["alive"]):
		return
	var prev_food := float(dog["food"])
	dog["food"] = clampf(float(dog["food"]) - 0.032 * delta, 0.0, 100.0)
	if bool(dog["with_player"]):
		dog["unfed"] = float(dog["unfed"]) + delta / DAY_LENGTH_SECONDS
	if float(dog["food"]) <= 0.0:
		dog["health"] = clampf(float(dog["health"]) - 0.05 * delta, 0.0, 100.0)
	elif float(dog["health"]) < 100.0:
		dog["health"] = clampf(float(dog["health"]) + 0.008 * delta, 0.0, 100.0)
	if nearby and float(dog["trust"]) < 60.0:
		dog["trust"] = min(100.0, float(dog["trust"]) + 0.01 * delta)
	if prev_food > 65.0 and float(dog["food"]) <= 65.0 and bool(dog["with_player"]):
		msg("%s голодно смотрит на тебя." % dog_name().capitalize(), "warn")
	if float(dog["health"]) <= 0.0:
		kill_dog()
	elif float(dog["unfed"]) > 2.2:
		kill_dog()
	dog_changed.emit()


func kill_dog() -> void:
	if not bool(dog["alive"]):
		return
	dog["alive"] = false
	dog["with_player"] = false
	dog["health"] = 0.0
	dog_changed.emit()
	add_stat("morale", -25.0)
	msg("Ты нашёл %s у стены. Она больше не дышит." % dog_name(), "bad")


func damage_dog(amount: float) -> void:
	if not bool(dog["alive"]):
		return
	dog["health"] = clampf(float(dog["health"]) - amount, 0.0, 100.0)
	dog["trust"] = clampf(float(dog["trust"]) - 3.0, 0.0, 100.0)
	dog_changed.emit()
	if float(dog["health"]) <= 0.0:
		kill_dog()


func pet_dog() -> void:
	if not bool(dog["alive"]):
		return
	dog["trust"] = min(100.0, float(dog["trust"]) + 3.0)
	dog["with_player"] = true
	add_stat("morale", 4.0)
	dog_changed.emit()
	msg("%s тычет носом тебе в ладонь." % dog_name().capitalize(), "good")


# =====================================================================
#  Убежище
# =====================================================================

func request_shelter_panel() -> void:
	shelter_panel_requested.emit()


func next_shelter_level() -> int:
	return int(shelter["level"]) + 1


func shelter_upgrade_cost() -> Dictionary:
	var lvl := next_shelter_level()
	if lvl < 1 or lvl > ItemsDB.SHELTER_LEVELS.size():
		return {}
	var cfg: Dictionary = ItemsDB.SHELTER_LEVELS[lvl - 1]
	return cfg.get("cost", {})


func can_upgrade_shelter() -> bool:
	var cost := shelter_upgrade_cost()
	if cost.is_empty():
		return false
	for id in cost.keys():
		if not has_item(String(id), int(cost[id])):
			return false
	return true


func upgrade_shelter() -> bool:
	var cost := shelter_upgrade_cost()
	if cost.is_empty():
		msg("Убежище уже доведено до предела.", "bad")
		return false
	if not can_upgrade_shelter():
		msg("Не хватает материалов.", "bad")
		return false
	for id in cost.keys():
		remove_item(String(id), int(cost[id]))
	shelter["level"] = next_shelter_level()
	shelter_changed.emit()
	var cfg: Dictionary = ItemsDB.SHELTER_LEVELS[int(shelter["level"]) - 1]
	msg("Убежище улучшено: %s." % String(cfg.get("name", "")), "good")
	add_stat("morale", 6.0)
	return true


func shelter_level_name() -> String:
	var lvl := int(shelter["level"])
	if lvl <= 0:
		return "Нет убежища"
	var cfg: Dictionary = ItemsDB.SHELTER_LEVELS[clampi(lvl - 1, 0, ItemsDB.SHELTER_LEVELS.size() - 1)]
	return String(cfg.get("name", ""))


# =====================================================================
#  Служебное
# =====================================================================

func mark_looted(id: String) -> void:
	if not looted.has(id):
		looted.append(id)


func is_looted(id: String) -> bool:
	return looted.has(id)

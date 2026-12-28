extends Node
## Автозагрузка ItemsDB: все предметы, таблицы добычи и рецепты.

const ITEMS := {
	# --- еда и вода -------------------------------------------------
	"canned_food": {
		"name": "Консервы", "weight": 0.4, "kind": "food", "food": 35.0,
		"desc": "Банка тушёнки. Пахнет домом.", "color": Color(0.78, 0.62, 0.33),
	},
	"bread": {
		"name": "Сухари", "weight": 0.2, "kind": "food", "food": 18.0,
		"desc": "Чёрствые, но свои.", "color": Color(0.72, 0.58, 0.38),
	},
	"chocolate": {
		"name": "Шоколад", "weight": 0.15, "kind": "food", "food": 10.0, "morale": 14.0,
		"desc": "Плитка, которую ты берёг с прошлого дня рождения.", "color": Color(0.42, 0.26, 0.16),
	},
	"berries": {
		"name": "Ягоды", "weight": 0.1, "kind": "food", "food": 9.0, "water": 4.0,
		"desc": "Горсть рябины из парка.", "color": Color(0.62, 0.15, 0.18),
	},
	"dog_food": {
		"name": "Корм для собак", "weight": 0.5, "kind": "dogfood", "food": 8.0, "dog_food": 40.0,
		"desc": "Сухой корм. Для человека — так себе, для собаки — праздник.", "color": Color(0.55, 0.38, 0.22),
	},
	"water_bottle": {
		"name": "Бутылка воды", "weight": 0.6, "kind": "water", "water": 45.0,
		"desc": "Чистая вода. Самое дорогое в городе.", "color": Color(0.35, 0.6, 0.8),
	},
	"dirty_water": {
		"name": "Грязная вода", "weight": 0.6, "kind": "water", "water": 30.0, "health": -7.0,
		"desc": "Из лужи или из крана. Лучше прокипятить.", "color": Color(0.4, 0.45, 0.32),
	},

	# --- медицина ---------------------------------------------------
	"bandage": {
		"name": "Бинт", "weight": 0.1, "kind": "med", "health": 15.0,
		"desc": "Останавливает кровь и панику.", "color": Color(0.9, 0.9, 0.85),
	},
	"medkit": {
		"name": "Аптечка", "weight": 0.9, "kind": "med", "health": 55.0,
		"desc": "Красный пластиковый ящик. Почти надежда.", "color": Color(0.85, 0.2, 0.2),
	},
	"painkillers": {
		"name": "Обезболивающее", "weight": 0.05, "kind": "med", "health": 8.0, "morale": 10.0,
		"desc": "Помогает идти, когда уже не можешь.", "color": Color(0.85, 0.85, 0.95),
	},
	"antibiotics": {
		"name": "Антибиотики", "weight": 0.05, "kind": "med", "health": 22.0, "cures": true,
		"desc": "Если простудился или напился из лужи.", "color": Color(0.75, 0.9, 0.8),
	},

	# --- оружие и боеприпасы ---------------------------------------
	"knife": {
		"name": "Нож", "weight": 0.4, "kind": "melee", "damage": 24.0, "noise": 6.0,
		"desc": "Кухонный нож из твоей квартиры.", "color": Color(0.75, 0.76, 0.8),
	},
	"shiv": {
		"name": "Заточка", "weight": 0.3, "kind": "melee", "damage": 15.0, "noise": 5.0,
		"desc": "Заточка из арматуры и тряпки. Лучше, чем ничего.", "color": Color(0.6, 0.6, 0.62),
	},
	"pistol": {
		"name": "Пистолет", "weight": 1.1, "kind": "weapon", "damage": 34.0, "ammo": "ammo_9mm",
		"noise": 90.0, "desc": "Тяжёлый, холодный. Стреляет громко — на весь квартал.", "color": Color(0.22, 0.22, 0.25),
	},
	"ammo_9mm": {
		"name": "Патроны 9×18", "weight": 0.012, "kind": "ammo",
		"desc": "Каждый патрон — это шанс. Их всегда мало.", "color": Color(0.8, 0.7, 0.4),
	},

	# --- инструменты и мелочи --------------------------------------
	"flashlight": {
		"name": "Фонарик", "weight": 0.3, "kind": "tool",
		"desc": "Пятно света в темноте. Нужны батарейки.", "color": Color(0.85, 0.85, 0.7),
	},
	"batteries": {
		"name": "Батарейки", "weight": 0.05, "kind": "tool",
		"desc": "Комплект для фонарика: примерно полчаса света.", "color": Color(0.3, 0.3, 0.35),
	},
	"matches": {
		"name": "Спички", "weight": 0.02, "kind": "tool",
		"desc": "Тепло, свет и кипячёная вода.", "color": Color(0.6, 0.3, 0.2),
	},
	"radio": {
		"name": "Радиоприёмник", "weight": 0.8, "kind": "story",
		"desc": "Старенький приёмник. Если найдут батарейки — услышишь мир.", "color": Color(0.3, 0.32, 0.3),
	},
	"teddy_bear": {
		"name": "Плюшевый мишка", "weight": 0.3, "kind": "misc", "morale": 9.0,
		"desc": "Твой мишка. С ним спать не так страшно.", "color": Color(0.7, 0.5, 0.3),
	},
	"photo": {
		"name": "Фотография", "weight": 0.01, "kind": "story", "morale": 16.0,
		"desc": "Мама, папа и ты на набережной. Всё ещё здесь.", "color": Color(0.8, 0.78, 0.7),
	},

	# --- материалы --------------------------------------------------
	"wood": {
		"name": "Древесина", "weight": 1.2, "kind": "material",
		"desc": "Обломок доски или ветка. Топливо и стройка.", "color": Color(0.45, 0.33, 0.2),
	},
	"planks": {
		"name": "Доски", "weight": 1.8, "kind": "material",
		"desc": "Из них получаются стены, нары и дверь.", "color": Color(0.55, 0.42, 0.26),
	},
	"scrap": {
		"name": "Металлолом", "weight": 1.5, "kind": "material",
		"desc": "Кусок арматуры, кровельное железо, что угодно.", "color": Color(0.42, 0.41, 0.4),
	},
	"nails": {
		"name": "Гвозди", "weight": 0.2, "kind": "material",
		"desc": "Без них доски — просто доски.", "color": Color(0.5, 0.5, 0.52),
	},
	"boards": {
		"name": "Доски для окон", "weight": 3.2, "kind": "material",
		"desc": "Связка досок из подвала. Хватит заколотить все окна в квартире.", "color": Color(0.55, 0.42, 0.26),
	},
	"hammer": {
		"name": "Молоток", "weight": 0.9, "kind": "tool",
		"desc": "Тяжёлый, с деревянной ручкой. Мамин, из подвала.", "color": Color(0.4, 0.3, 0.22),
	},
	"ship_model": {
		"name": "Корабль «Панда»", "weight": 1.4, "kind": "keepsake",
		"desc": "Деревянный парусник, который ты собрал сам. С ним не так страшно.", "color": Color(0.72, 0.56, 0.34),
	},
	"cloth": {
		"name": "Ткань", "weight": 0.2, "kind": "material",
		"desc": "Обрывок шторы или простыни.", "color": Color(0.7, 0.66, 0.6),
	},
	"rope": {
		"name": "Верёвка", "weight": 0.5, "kind": "material",
		"desc": "Держит всё: от поводка до крыши.", "color": Color(0.6, 0.52, 0.38),
	},

	# --- одежда -----------------------------------------------------
	"warm_jacket": {
		"name": "Тёплая куртка", "weight": 1.2, "kind": "clothes", "warmth_passive": 12.0,
		"desc": "Великовата, но греет.", "color": Color(0.25, 0.3, 0.4),
	},
	"blanket": {
		"name": "Одеяло", "weight": 1.5, "kind": "clothes", "warmth_passive": 8.0,
		"desc": "Пахнет чужим домом.", "color": Color(0.55, 0.4, 0.42),
	},
	"torch": {
		"name": "Факел", "weight": 0.4, "kind": "tool", "warmth_passive": 4.0,
		"desc": "Горит недолго, но с ним не так темно.", "color": Color(0.85, 0.5, 0.2),
	},
	"backpack": {
		"name": "Рюкзак", "weight": 1.0, "kind": "clothes", "capacity": 16.0,
		"desc": "Больше влезет — дальше уйдёшь.", "color": Color(0.3, 0.35, 0.3),
	},
}

## Таблицы добычи по типам локаций.
## chance — вероятность появления, min/max — количество.
const LOOT_TABLES := {
	"hospital": [
		{"id": "bandage", "chance": 0.9, "min": 1, "max": 3},
		{"id": "medkit", "chance": 0.45, "min": 1, "max": 1},
		{"id": "painkillers", "chance": 0.55, "min": 1, "max": 2},
		{"id": "antibiotics", "chance": 0.35, "min": 1, "max": 1},
		{"id": "cloth", "chance": 0.5, "min": 1, "max": 2},
		{"id": "water_bottle", "chance": 0.3, "min": 1, "max": 1},
	],
	"supermarket": [
		{"id": "canned_food", "chance": 0.8, "min": 1, "max": 3},
		{"id": "water_bottle", "chance": 0.7, "min": 1, "max": 2},
		{"id": "dog_food", "chance": 0.6, "min": 1, "max": 2},
		{"id": "bread", "chance": 0.55, "min": 1, "max": 2},
		{"id": "chocolate", "chance": 0.25, "min": 1, "max": 1},
		{"id": "matches", "chance": 0.4, "min": 1, "max": 1},
	],
	"school": [
		{"id": "backpack", "chance": 0.5, "min": 1, "max": 1},
		{"id": "batteries", "chance": 0.6, "min": 1, "max": 2},
		{"id": "flashlight", "chance": 0.35, "min": 1, "max": 1},
		{"id": "cloth", "chance": 0.5, "min": 1, "max": 2},
		{"id": "bread", "chance": 0.3, "min": 1, "max": 1},
		{"id": "teddy_bear", "chance": 0.2, "min": 1, "max": 1},
	],
	"apartments": [
		{"id": "canned_food", "chance": 0.5, "min": 1, "max": 2},
		{"id": "water_bottle", "chance": 0.45, "min": 1, "max": 1},
		{"id": "cloth", "chance": 0.6, "min": 1, "max": 2},
		{"id": "wood", "chance": 0.4, "min": 1, "max": 2},
		{"id": "scrap", "chance": 0.35, "min": 1, "max": 2},
		{"id": "warm_jacket", "chance": 0.2, "min": 1, "max": 1},
		{"id": "blanket", "chance": 0.25, "min": 1, "max": 1},
		{"id": "photo", "chance": 0.12, "min": 1, "max": 1},
		{"id": "knife", "chance": 0.2, "min": 1, "max": 1},
	],
	"police": [
		{"id": "pistol", "chance": 0.5, "min": 1, "max": 1},
		{"id": "ammo_9mm", "chance": 0.8, "min": 3, "max": 9},
		{"id": "medkit", "chance": 0.4, "min": 1, "max": 1},
		{"id": "bandage", "chance": 0.5, "min": 1, "max": 2},
		{"id": "flashlight", "chance": 0.5, "min": 1, "max": 1},
		{"id": "radio", "chance": 0.3, "min": 1, "max": 1},
	],
	"metro": [
		{"id": "bandage", "chance": 0.5, "min": 1, "max": 2},
		{"id": "water_bottle", "chance": 0.5, "min": 1, "max": 1},
		{"id": "canned_food", "chance": 0.4, "min": 1, "max": 1},
		{"id": "cloth", "chance": 0.6, "min": 1, "max": 2},
		{"id": "matches", "chance": 0.4, "min": 1, "max": 1},
		{"id": "blanket", "chance": 0.3, "min": 1, "max": 1},
	],
	"factory": [
		{"id": "wood", "chance": 0.7, "min": 1, "max": 3},
		{"id": "planks", "chance": 0.6, "min": 1, "max": 3},
		{"id": "scrap", "chance": 0.8, "min": 1, "max": 3},
		{"id": "nails", "chance": 0.7, "min": 2, "max": 6},
		{"id": "rope", "chance": 0.4, "min": 1, "max": 1},
		{"id": "batteries", "chance": 0.3, "min": 1, "max": 2},
	],
	"park": [
		{"id": "wood", "chance": 0.8, "min": 1, "max": 3},
		{"id": "berries", "chance": 0.6, "min": 1, "max": 3},
		{"id": "rope", "chance": 0.2, "min": 1, "max": 1},
		{"id": "cloth", "chance": 0.3, "min": 1, "max": 1},
	],
	"private": [
		{"id": "canned_food", "chance": 0.6, "min": 1, "max": 2},
		{"id": "water_bottle", "chance": 0.5, "min": 1, "max": 1},
		{"id": "wood", "chance": 0.6, "min": 1, "max": 2},
		{"id": "planks", "chance": 0.5, "min": 1, "max": 2},
		{"id": "scrap", "chance": 0.4, "min": 1, "max": 2},
		{"id": "matches", "chance": 0.45, "min": 1, "max": 1},
		{"id": "dog_food", "chance": 0.35, "min": 1, "max": 1},
		{"id": "blanket", "chance": 0.2, "min": 1, "max": 1},
	],
	"ruins": [
		{"id": "wood", "chance": 0.6, "min": 1, "max": 2},
		{"id": "scrap", "chance": 0.5, "min": 1, "max": 2},
		{"id": "cloth", "chance": 0.4, "min": 1, "max": 1},
		{"id": "nails", "chance": 0.3, "min": 1, "max": 3},
		{"id": "dirty_water", "chance": 0.3, "min": 1, "max": 1},
	],
	"raider": [
		{"id": "ammo_9mm", "chance": 0.8, "min": 1, "max": 6},
		{"id": "canned_food", "chance": 0.5, "min": 1, "max": 1},
		{"id": "water_bottle", "chance": 0.4, "min": 1, "max": 1},
		{"id": "bandage", "chance": 0.5, "min": 1, "max": 2},
		{"id": "scrap", "chance": 0.4, "min": 1, "max": 1},
		{"id": "knife", "chance": 0.2, "min": 1, "max": 1},
	],
}

## Рецепты крафта: из чего и что получится.
const RECIPES := [
	{"out": "bandage", "count": 1, "in": {"cloth": 2}, "name": "Скрутить бинт из ткани"},
	{"out": "water_bottle", "count": 1, "in": {"dirty_water": 1, "matches": 1}, "name": "Прокипятить воду"},
	{"out": "shiv", "count": 1, "in": {"scrap": 1, "cloth": 1}, "name": "Сделать заточку"},
	{"out": "medkit", "count": 1, "in": {"bandage": 2, "painkillers": 1, "cloth": 1}, "name": "Собрать аптечку"},
	{"out": "blanket", "count": 1, "in": {"cloth": 3, "rope": 1}, "name": "Сшить одеяло"},
	{"out": "dog_food", "count": 1, "in": {"canned_food": 1, "bread": 1}, "name": "Сделать еду для собаки"},
	{"out": "torch", "count": 1, "in": {"wood": 1, "cloth": 1, "matches": 1}, "name": "Сделать факел"},
]

## Улучшения убежища: сколько материалов нужно на каждый уровень.
const SHELTER_LEVELS := [
	{
		"name": "Укрытие",
		"desc": "Заделать окна и дверь досками. Здесь можно переждать ночь.",
		"cost": {"planks": 3, "nails": 2, "cloth": 1},
	},
	{
		"name": "Печь и нары",
		"desc": "Тепло, вода и место, где можно выспаться.",
		"cost": {"planks": 4, "scrap": 3, "nails": 3, "wood": 4},
	},
	{
		"name": "Баррикада",
		"desc": "Грабители больше не войдут. Собака сможет спать спокойно.",
		"cost": {"planks": 5, "scrap": 5, "nails": 4, "rope": 2},
	},
]


func item(id: String) -> Dictionary:
	return ITEMS.get(id, {})


func item_name(id: String) -> String:
	var data: Dictionary = ITEMS.get(id, {})
	return String(data.get("name", id))


func weight_of(id: String) -> float:
	var data: Dictionary = ITEMS.get(id, {})
	return float(data.get("weight", 0.1))


func color_of(id: String) -> Color:
	var data: Dictionary = ITEMS.get(id, {})
	return data.get("color", Color(0.7, 0.7, 0.7))


func kind_of(id: String) -> String:
	var data: Dictionary = ITEMS.get(id, {})
	return String(data.get("kind", "misc"))


func describe(id: String) -> String:
	var data: Dictionary = ITEMS.get(id, {})
	return String(data.get("desc", ""))


## Бросок по таблице добычи. Возвращает массив словарей {"id": ..., "count": ...}
func roll(table_name: String, rng: RandomNumberGenerator, boost: float = 1.0) -> Array:
	var result: Array = []
	var table: Array = LOOT_TABLES.get(table_name, [])
	for entry in table:
		var chance := float(entry.get("chance", 0.5)) * boost
		if rng.randf() <= chance:
			var lo := int(entry.get("min", 1))
			var hi := int(entry.get("max", 1))
			var count := rng.randi_range(lo, maxi(lo, hi))
			if count > 0:
				result.append({"id": String(entry.get("id", "")), "count": count})
	return result

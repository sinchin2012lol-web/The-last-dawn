extends StaticBody3D
class_name Trader
## Выживший на рынке. Меняется с тобой припасами и рассказывает, что слышал.

const OFFER_POOL := [
	{"give": {"scrap": 2}, "get": {"ammo_9mm": 3}, "text": "2 металлолома → 3 патрона"},
	{"give": {"cloth": 3}, "get": {"bandage": 2}, "text": "3 ткани → 2 бинта"},
	{"give": {"planks": 2}, "get": {"canned_food": 1}, "text": "2 доски → банка консервов"},
	{"give": {"canned_food": 1}, "get": {"water_bottle": 1}, "text": "консервы → бутылка воды"},
	{"give": {"batteries": 1}, "get": {"medkit": 1}, "text": "батарейка → аптечка"},
	{"give": {"wood": 3}, "get": {"matches": 1}, "text": "3 древесины → спички"},
	{"give": {"rope": 1}, "get": {"dog_food": 2}, "text": "верёвка → 2 порции корма"},
	{"give": {"nails": 4}, "get": {"painkillers": 1}, "text": "4 гвоздя → обезболивающее"},
	{"give": {"berries": 3}, "get": {"bread": 1}, "text": "3 горсти ягод → сухари"},
]

var _offers: Array = []
var _offers_day := -1
var _greeted := false
var _lamp: OmniLight3D


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	add_to_group("trader")
	_build_body()


func _build_body() -> void:
	var coat := StandardMaterial3D.new()
	coat.albedo_color = Color(0.24, 0.22, 0.2)
	coat.roughness = 1.0
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.58, 0.45, 0.36)
	skin.roughness = 0.9

	_part(Vector3(0.6, 0.8, 0.34), Vector3(0, 1.05, 0), coat)
	_part(Vector3(0.28, 0.32, 0.28), Vector3(0, 1.62, 0), skin)
	_part(Vector3(0.3, 0.16, 0.12), Vector3(0, 1.72, 0.12), coat)
	_part(Vector3(0.18, 0.6, 0.2), Vector3(-0.38, 1.1, 0.02), coat)
	_part(Vector3(0.18, 0.6, 0.2), Vector3(0.38, 1.1, 0.02), coat)
	_part(Vector3(0.22, 0.68, 0.24), Vector3(-0.16, 0.34, 0), coat)
	_part(Vector3(0.22, 0.68, 0.24), Vector3(0.16, 0.34, 0), coat)

	# фонарь на земле
	var lantern := MeshInstance3D.new()
	var lmesh := BoxMesh.new()
	lmesh.size = Vector3(0.22, 0.3, 0.22)
	lantern.mesh = lmesh
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = Color(1.0, 0.8, 0.4)
	lmat.emission_enabled = true
	lmat.emission = Color(1.0, 0.7, 0.3)
	lmat.emission_energy_multiplier = 2.5
	lantern.material_override = lmat
	lantern.position = Vector3(0.8, 0.15, 0.4)
	add_child(lantern)

	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(1.0, 0.75, 0.4)
	_lamp.light_energy = 1.6
	_lamp.omni_range = 9.0
	_lamp.position = Vector3(0.8, 0.4, 0.4)
	add_child(_lamp)

	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	shape.shape = capsule
	shape.position = Vector3(0, 0.9, 0)
	add_child(shape)


func _part(size: Vector3, pos: Vector3, mat: Material) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = mat
	mesh.position = pos
	add_child(mesh)


func _process(delta: float) -> void:
	if _lamp != null:
		_lamp.light_energy = 1.5 + sin(Time.get_ticks_msec() * 0.003) * 0.15


func interact_prompt() -> String:
	return "Поговорить с выжившим"


func can_interact() -> bool:
	return true


func interact(_player: Node) -> void:
	_refresh_offers()
	SFX.play("trade", -10.0)
	var text := "Мужчина в промасленной куртке греет руки над фонарём. «Живой ещё? Хорошо. Тут меняться можно, но не на пустом месте»."
	if not _greeted:
		_greeted = true
		text += "\n\n«Город пустой, малой. На севере мост — говорят, оттуда вывозят. Только мост этот утром работает, днём уже поздно»."
		GameState.set_flag("trader_met", true)
		GameState.msg("Выживший рассказал про мост на севере.", "story")
	if not bool(GameState.flag("knows_evac")) and GameState.day >= 2:
		GameState.set_flag("knows_evac", true)

	var options: Array = []
	for offer in _offers:
		var give: Dictionary = offer["give"]
		var receive: Dictionary = offer["get"]
		var can := true
		var give_text := ""
		for id in give.keys():
			if not GameState.has_item(String(id), int(give[id])):
				can = false
			if give_text != "":
				give_text += ", "
			give_text += "%s ×%d" % [ItemsDB.item_name(String(id)), int(give[id])]
		var get_text := ""
		for id in receive.keys():
			if get_text != "":
				get_text += ", "
			get_text += "%s ×%d" % [ItemsDB.item_name(String(id)), int(receive[id])]
		var label := "%s → %s" % [give_text, get_text]
		if not can:
			label += "  (не хватает)"
		var captured_offer: Dictionary = offer
		options.append({
			"text": label,
			"action": func() -> void: _do_trade(captured_offer),
		})
	options.append({
		"text": "Спросить, что слышно в городе",
		"action": func() -> void: _small_talk(),
	})
	GameState.ask("Выживший", text, options)


func _refresh_offers() -> void:
	if _offers_day == GameState.day and not _offers.is_empty():
		return
	_offers_day = GameState.day
	var pool: Array = OFFER_POOL.duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = GameState.seed_value + GameState.day * 977 + 13
	_offers.clear()
	for i in range(3):
		if pool.is_empty():
			break
		var idx := rng.randi() % pool.size()
		_offers.append(pool[idx])
		pool.remove_at(idx)


func _do_trade(offer: Dictionary) -> void:
	var give: Dictionary = offer["give"]
	var receive: Dictionary = offer["get"]
	for id in give.keys():
		if not GameState.has_item(String(id), int(give[id])):
			GameState.msg("Не хватает: %s." % ItemsDB.item_name(String(id)), "bad")
			return
	for id in give.keys():
		GameState.remove_item(String(id), int(give[id]))
	for id in receive.keys():
		var left := GameState.add_item(String(id), int(receive[id]))
		if left > 0:
			GameState.msg("Часть добычи не влезла в рюкзак.", "warn")
	SFX.play("trade", -8.0)
	GameState.msg("Обмен состоялся.", "good")
	GameState.add_stat("morale", 3.0)


func _small_talk() -> void:
	var lines := [
		"«В больнице на севере ещё есть аптечки. Только там потолки не держатся — смотри наверх».",
		"«В полиции оружие, но туда уже ходят нехорошие люди. Не один туда иди».",
		"«Парк «Графский» — самое тихое место. Если совсем плохо, сиди там до утра».",
		"«За элеватором зерно ещё есть. Только мыши и люди делят его быстрее тебя».",
		"«Собак в городе много осталось. Если накормишь — она тебя не бросит. Не то что люди».",
		"«Дождь — это хорошо. Плохо, когда он кончается и начинается холод».",
	]
	var idx := (GameState.day + int(GameState.play_time)) % lines.size()
	GameState.msg(lines[idx], "story")

extends Node3D
class_name WorldBuilder
## Бутурлиновка (Воронежская область) после катастрофы.
##
## Карта — стилизованная, но узнаваемая: площадь Воли со Спасо-Преображенским
## собором и РДК «Октябрь», улицы Ленина, Красная, Дорожная и переулок 9 Января,
## райбольница, школа, рынок, ЛВЗ, элеватор, станция, парк «Графский»,
## река Осередь с мостом и частный сектор с садами.
##
## Дома строятся с настоящими оконными проёмами: рама, переплёт, стекло,
## выбитые и забитые досками окна.

const HALF := 900.0
const ROAD_W := 14.0
const SIDEWALK := 3.5
const WALL_H := 3.1
const OUTER_BLOCK := 200.0
## Проём в земле под домом на Дорожной (x, z, ширина, глубина) — там подвал.
const HOME_HOLE := Rect2(133.0, 133.5, 34.0, 13.0)

## Вертикальные улицы (север — юг).
const STREETS_X := [
	{"x": -700.0, "name": "ул. Карла Маркса"},
	{"x": -500.0, "name": "ул. Комсомольская"},
	{"x": -300.0, "name": "ул. Ленина"},
	{"x": -100.0, "name": "ул. Красная"},
	{"x": 100.0, "name": "пер. 9 Января"},
	{"x": 300.0, "name": "ул. Блинова"},
	{"x": 500.0, "name": "ул. Октябрьская"},
	{"x": 700.0, "name": "ул. Заводская"},
]

## Горизонтальные улицы (запад — восток).
const STREETS_Z := [
	{"z": -700.0, "name": "ул. Мира"},
	{"z": -500.0, "name": "ул. Советская"},
	{"z": -300.0, "name": "ул. Первомайская"},
	{"z": -100.0, "name": "ул. Воли"},
	{"z": 100.0, "name": "ул. Дорожная"},
	{"z": 300.0, "name": "ул. Победы"},
	{"z": 500.0, "name": "ул. Гагарина"},
	{"z": 700.0, "name": "ул. Железнодорожная"},
]

var world_seed: int = 0
var rng := RandomNumberGenerator.new()

var containers: Array = []
var fires: Array = []
var landmarks: Array = []
var shelter_sites: Array = []
var safe_zones: Array = []

var spawn_point := Vector3(100, 1.4, 160)
var dog_point := Vector3(-500, 1.2, 400)
var trader_point := Vector3(-180, 1.2, 215)
var evac_point := Vector3(-300, 1.2, -828)
var home_point := Vector3(100, 0, 160)

var _index := 0
var _detail := "normal"
var _win_detail := "full"   # full | plain — детальность заполнения окон
var _no_collide := false   # верхние этажи недоступны: коллизии не нужны
var _floor_rects: Array = []
var home_windows: Array = []   # окна квартиры игрока: {"pos": Vector3, "normal": Vector3}
var _surface_rects: Array = []


# =====================================================================
#  Построение
# =====================================================================

func build(value: int) -> void:
	world_seed = value
	rng.seed = value
	_clear()
	containers.clear()
	fires.clear()
	landmarks.clear()
	shelter_sites.clear()
	safe_zones.clear()
	_index = 0
	_floor_rects.clear()
	_surface_rects.clear()
	home_windows.clear()

	_build_ground()
	_build_river()
	_build_streets()
	_build_outskirts()
	_build_borders()
	_build_landmarks()
	_build_town()
	_build_river_bridge()
	_build_spawn_house()
	_build_dog_yard()
	_build_shelter_house()
	_build_railway()


func _clear() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()


# =====================================================================
#  Земля, река, улицы
# =====================================================================

func _build_ground() -> void:
	# Земля сделана кольцом: под домом на Дорожной оставлен проём под подвал.
	var ground := StaticBody3D.new()
	ground.collision_layer = 1
	ground.collision_mask = 0
	add_child(ground)
	var half := HALF * 1.2
	var hole := HOME_HOLE
	var plates: Array = [
		Rect2(-half, -half, hole.position.x + half, half * 2.0),
		Rect2(hole.position.x + hole.size.x, -half, half - (hole.position.x + hole.size.x), half * 2.0),
		Rect2(hole.position.x, -half, hole.size.x, hole.position.y + half),
		Rect2(hole.position.x, hole.position.y + hole.size.y, hole.size.x, half - (hole.position.y + hole.size.y)),
	]
	for i in range(plates.size()):
		var rect: Rect2 = plates[i]
		var center := Vector3(rect.position.x + rect.size.x * 0.5, 0.0, rect.position.y + rect.size.y * 0.5)
		var plane := PlaneMesh.new()
		plane.size = Vector2(rect.size.x, rect.size.y)
		var mesh := MeshInstance3D.new()
		mesh.mesh = plane
		mesh.material_override = TextureLib.ground()
		mesh.position = center
		ground.add_child(mesh)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(rect.size.x, 2.0, rect.size.y)
		shape.shape = box
		shape.position = center + Vector3(0.0, -1.0, 0.0)
		ground.add_child(shape)


func _build_river() -> void:
	# Осередь: полоса воды вдоль северной окраины.
	var water := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(HALF * 2.2, 100.0)
	water.mesh = plane
	water.material_override = TextureLib.water()
	water.position = Vector3(0, -0.02, -860.0)
	add_child(water)

	var embankment := TextureLib.concrete(3)
	for side in [-1.0, 1.0]:
		_deco_box(Vector3(HALF * 2.2, 0.7, 3.0), Vector3(0, 0.35, -860.0 + side * 50.0), embankment)
		_deco_box(Vector3(HALF * 2.2, 0.1, 8.0), Vector3(0, 0.05, -860.0 + side * 45.0), TextureLib.grass())
	for i in range(6):
		_deco_box(Vector3(3.0, 1.4, 3.0), Vector3(-700.0 + i * 260.0, -0.6, -860.0), embankment)
	_landmark("Река Осередь", Vector3(-300, 1.0, -860), "river")
	_surface_rects.append({"rect": Rect2(-HALF * 1.1, -915.0, HALF * 2.2, 110.0), "kind": "water"})


func _build_streets() -> void:
	var asphalt := TextureLib.asphalt()
	var walk := TextureLib.sidewalk()
	for street in STREETS_X:
		var x := float(street["x"])
		_deco_box(Vector3(ROAD_W, 0.14, HALF * 2.0), Vector3(x, 0.03, 0), asphalt)
		for side in [-1.0, 1.0]:
			_deco_box(Vector3(SIDEWALK, 0.3, HALF * 2.0), Vector3(x + side * (ROAD_W * 0.5 + SIDEWALK * 0.5), 0.12, 0), walk)
	for street in STREETS_Z:
		var z := float(street["z"])
		_deco_box(Vector3(HALF * 2.0, 0.14, ROAD_W), Vector3(0, 0.03, z), asphalt)
		for side in [-1.0, 1.0]:
			_deco_box(Vector3(HALF * 2.0, 0.3, SIDEWALK), Vector3(0, 0.12, z + side * (ROAD_W * 0.5 + SIDEWALK * 0.5)), walk)

	for street in STREETS_X:
		var sx := float(street["x"])
		_surface_rects.append({"rect": Rect2(sx - ROAD_W * 0.5 - SIDEWALK, -HALF, ROAD_W + SIDEWALK * 2.0, HALF * 2.0), "kind": "stone"})
		_deco_box(Vector3(0.24, 0.4, HALF * 2.0), Vector3(sx - (ROAD_W * 0.5 + 0.12), 0.2, 0.0), TextureLib.concrete(1))
		_deco_box(Vector3(0.24, 0.4, HALF * 2.0), Vector3(sx + (ROAD_W * 0.5 + 0.12), 0.2, 0.0), TextureLib.concrete(1))
	for street in STREETS_Z:
		var sz := float(street["z"])
		_surface_rects.append({"rect": Rect2(-HALF, sz - ROAD_W * 0.5 - SIDEWALK, HALF * 2.0, ROAD_W + SIDEWALK * 2.0), "kind": "stone"})
		_deco_box(Vector3(HALF * 2.0, 0.4, 0.24), Vector3(0.0, 0.2, sz - (ROAD_W * 0.5 + 0.12)), TextureLib.concrete(1))
		_deco_box(Vector3(HALF * 2.0, 0.4, 0.24), Vector3(0.0, 0.2, sz + (ROAD_W * 0.5 + 0.12)), TextureLib.concrete(1))

	# всё уличное наполнение — в один контейнер, в конце склеиваем
	var road := Node3D.new()
	road.name = "road_detail"
	add_child(road)

	# разметка: прерывистая осевая на всех улицах
	var paint := TextureLib.emissive(Color(0.74, 0.72, 0.64), 0.12)
	var worn := TextureLib.emissive(Color(0.58, 0.56, 0.5), 0.08)
	for street in STREETS_X:
		var mx := float(street["x"])
		var mz := -HALF + 8.0
		while mz < HALF - 8.0:
			CityDetail.box(road, Vector3(0.26, 0.02, 2.6), Vector3(mx, 0.11, mz), paint if rng.randf() < 0.8 else worn)
			mz += 12.0
	for street in STREETS_Z:
		var mzz := float(street["z"])
		var mx2 := -HALF + 8.0
		while mx2 < HALF - 8.0:
			CityDetail.box(road, Vector3(2.6, 0.02, 0.26), Vector3(mx2, 0.11, mzz), paint if rng.randf() < 0.8 else worn)
			mx2 += 12.0

	# пешеходные переходы и стоп-линии у перекрёстков
	for street in STREETS_X:
		var cx := float(street["x"])
		if absf(cx) > 460.0:
			continue
		for cross in STREETS_Z:
			var cz := float(cross["z"])
			if absf(cz) > 460.0:
				continue
			for arm in [-1.0, 1.0]:
				var edge: float = cz + float(arm) * (ROAD_W * 0.5 + 4.2)
				for k in range(4):
					CityDetail.box(road, Vector3(ROAD_W, 0.02, 0.42), Vector3(cx, 0.112, edge + arm * float(k) * 0.92), paint)
				CityDetail.box(road, Vector3(ROAD_W * 0.5 - 0.4, 0.02, 0.3),
					Vector3(cx + (ROAD_W * 0.25 if arm > 0.0 else -ROAD_W * 0.25), 0.112, edge - arm * 2.4), paint)

	# решётки ливнёвки, трещины, ямы, люки, лужи
	for street in STREETS_X:
		var sx := float(street["x"])
		var dz := -420.0
		while dz < 420.0:
			CityDetail.storm_drain(road, Vector3(sx + ROAD_W * 0.5 - 0.95, 0.12, dz), 0.0)
			CityDetail.storm_drain(road, Vector3(sx - ROAD_W * 0.5 + 0.95, 0.12, dz + 22.0), 0.0)
			dz += 46.0
		for i in range(7):
			CityDetail.road_crack(road, Vector3(sx + rng.randf_range(-5.0, 5.0), 0.0, rng.randf_range(-430.0, 430.0)), rng)
		for i in range(4):
			CityDetail.pothole(road, Vector3(sx + rng.randf_range(-5.0, 5.0), 0.0, rng.randf_range(-430.0, 430.0)), rng)
		for i in range(2):
			CityDetail.manhole(road, Vector3(sx + rng.randf_range(-4.0, 4.0), 0.0, rng.randf_range(-380.0, 380.0)))
		if rng.randf() < 0.8:
			CityDetail.puddle(road, Vector3(sx + rng.randf_range(-4.5, 4.5), 0.02, rng.randf_range(-380.0, 380.0)), rng)
	for street in STREETS_Z:
		var sz := float(street["z"])
		var dx := -420.0
		while dx < 420.0:
			CityDetail.storm_drain(road, Vector3(dx, 0.12, sz + ROAD_W * 0.5 - 0.95), PI * 0.5)
			CityDetail.storm_drain(road, Vector3(dx + 22.0, 0.12, sz - ROAD_W * 0.5 + 0.95), PI * 0.5)
			dx += 46.0
		for i in range(7):
			CityDetail.road_crack(road, Vector3(rng.randf_range(-430.0, 430.0), 0.0, sz + rng.randf_range(-5.0, 5.0)), rng)
		for i in range(4):
			CityDetail.pothole(road, Vector3(rng.randf_range(-430.0, 430.0), 0.0, sz + rng.randf_range(-5.0, 5.0)), rng)
		for i in range(2):
			CityDetail.manhole(road, Vector3(rng.randf_range(-380.0, 380.0), 0.0, sz + rng.randf_range(-4.0, 4.0)))
		if rng.randf() < 0.8:
			CityDetail.puddle(road, Vector3(rng.randf_range(-380.0, 380.0), 0.02, sz + rng.randf_range(-4.5, 4.5)), rng)

	# опоры связи с провисающими проводами вдоль двух улиц
	for line in [[-300.0, true], [100.0, false]]:
		var lx := float(line[0])
		var vertical := bool(line[1])
		var prev := Vector3.ZERO
		var has_prev := false
		var t := -460.0
		while t < 460.0:
			var p := Vector3(lx + ROAD_W * 0.5 + 2.4, 0.12, t) if vertical else Vector3(t, 0.12, lx + ROAD_W * 0.5 + 2.4)
			CityDetail.utility_pole(road, p, 0.0 if vertical else PI * 0.5, rng.randf() < 0.3)
			if has_prev:
				for k in [-0.8, 0.0, 0.8]:
					var off := Vector3(k, 0.0, 0.0) if vertical else Vector3(0.0, 0.0, k)
					CityDetail.wires(road, prev + off + Vector3(0, 8.1, 0), p + off + Vector3(0, 8.1, 0), 0.85, 1)
			prev = p
			has_prev = true
			t += 48.0

	# светофоры у центральных перекрёстков
	for spot in [Vector2(-100.0, 100.0), Vector2(100.0, -100.0), Vector2(100.0, 100.0), Vector2(-300.0, 300.0)]:
		var corner := Vector3(spot.x + ROAD_W * 0.5 + 1.6, 0.12, spot.y + ROAD_W * 0.5 + 1.6)
		CityDetail.traffic_light(road, corner, PI, rng.randf() < 0.65)
		CityDetail.traffic_light(road, Vector3(corner.x - (ROAD_W + 3.2), 0.12, corner.z - 3.2), 0.0, rng.randf() < 0.5)

	# остановки общественного транспорта
	for spot in [Vector2(100.0, 210.0), Vector2(-300.0, -150.0), Vector2(-190.0, 100.0)]:
		CityDetail.bus_stop(road, Vector3(spot.x + ROAD_W * 0.5 + 3.2, 0.3, spot.y), PI * 0.5 if spot.x > 0.0 else -PI * 0.5)
		CityDetail.sign_post(road, Vector3(spot.x + ROAD_W * 0.5 + 1.2, 0.3, spot.y + 6.0), 0.0)

	# рекламные щиты и знаки вдоль дорог
	for spot in [Vector2(-100.0, 260.0), Vector2(300.0, -80.0), Vector2(-420.0, 300.0), Vector2(60.0, -300.0)]:
		var side := 1.0 if spot.x > 0.0 else -1.0
		CityDetail.billboard(road, Vector3(spot.x + side * (ROAD_W * 0.5 + 7.0), 0.3, spot.y), -PI * 0.5 * side, rng)
	for i in range(14):
		var street: Dictionary = STREETS_X[rng.randi() % STREETS_X.size()]
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		CityDetail.sign_post(road, Vector3(float(street["x"]) + side * (ROAD_W * 0.5 + 2.0), 0.3, rng.randf_range(-420.0, 420.0)),
			PI * 0.5 if side > 0.0 else -PI * 0.5)

	# мелкий мусор на тротуарах: бумага, бутылки, обёртки
	for i in range(90):
		var st4: Dictionary = STREETS_X[rng.randi() % STREETS_X.size()]
		var sd4 := 1.0 if rng.randf() < 0.5 else -1.0
		var lp := Vector3(float(st4["x"]) + sd4 * (ROAD_W * 0.5 + rng.randf_range(0.4, 3.2)), 0.3,
			rng.randf_range(-440.0, 440.0))
		if rng.randf() < 0.5:
			CityDetail.box(road, Vector3(rng.randf_range(0.1, 0.3), 0.02, rng.randf_range(0.1, 0.25)), lp,
				TextureLib.fabric(Color(0.72, 0.7, 0.64)), Vector3(0, rng.randf_range(0, TAU), 0))
		else:
			var bottle := CityDetail.cyl(road, lp + Vector3(0, 0.12, 0), 0.05, 0.24, TextureLib.glass(true))
			bottle.rotation = Vector3(PI * 0.5, rng.randf_range(0, TAU), 0)

	# бурьян и листва у поребриков
	for i in range(70):
		var street2: Dictionary = STREETS_X[rng.randi() % STREETS_X.size()]
		var side2 := 1.0 if rng.randf() < 0.5 else -1.0
		var wp := Vector3(float(street2["x"]) + side2 * (ROAD_W * 0.5 + rng.randf_range(0.6, 3.2)), 0.2, rng.randf_range(-440.0, 440.0))
		CityDetail.weeds(road, wp, rng)
	for i in range(30):
		var street3: Dictionary = STREETS_Z[rng.randi() % STREETS_Z.size()]
		var side3 := 1.0 if rng.randf() < 0.5 else -1.0
		CityDetail.leaf_pile(road, Vector3(rng.randf_range(-440.0, 440.0), 0.18, float(street3["z"]) + side3 * (ROAD_W * 0.5 + rng.randf_range(1.0, 3.2))), rng)

	# фонари вдоль улиц: работают не все
	var lamp_index := 0
	for street in STREETS_X:
		if absf(float(street["x"])) > 460.0:
			continue
		var lx := float(street["x"])
		var lz := -300.0
		while lz < 380.0:
			var side := 1.0 if lamp_index % 2 == 0 else -1.0
			var mode := FlickerLamp.Mode.STEADY
			if rng.randf() < 0.24:
				mode = FlickerLamp.Mode.DEAD
			CityDetail.street_lamp(road, Vector3(lx + side * (ROAD_W * 0.5 + 2.0), 0.12, lz), 0.0 if side < 0.0 else PI, mode)
			lamp_index += 1
			lz += rng.randf_range(85.0, 135.0)
	for street in STREETS_Z:
		if absf(float(street["z"])) > 460.0:
			continue
		var wz := float(street["z"])
		var wx := -340.0
		while wx < 400.0:
			var side := 1.0 if lamp_index % 2 == 0 else -1.0
			var mode := FlickerLamp.Mode.STEADY
			if rng.randf() < 0.24:
				mode = FlickerLamp.Mode.DEAD
			CityDetail.street_lamp(road, Vector3(wx, 0.12, wz + side * (ROAD_W * 0.5 + 2.0)), -PI * 0.5 if side < 0.0 else PI * 0.5, mode)
			lamp_index += 1
			wx += rng.randf_range(95.0, 145.0)

	MeshBatcher.merge_static(road, 5)



func _build_outskirts() -> void:
	# поля и лес по краям карты
	var field := TextureLib.grass()
	for spot in [
		Vector3(-800, 0, 800), Vector3(-700, 0, 850), Vector3(820, 0, 800),
		Vector3(800, 0, -400), Vector3(-820, 0, -400), Vector3(0, 0, 840),
	]:
		_deco_box(Vector3(160, 0.1, 160), Vector3(spot.x, 0.02, spot.z), field)
		for i in range(7):
			_make_tree(spot + Vector3(rng.randf_range(-72, 72), 0, rng.randf_range(-72, 72)))
		for i in range(5):
			_make_bush(spot + Vector3(rng.randf_range(-70, 70), 0, rng.randf_range(-70, 70)))


func _build_borders() -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	for def in [
		[Vector3(0, 12, -HALF - 8), Vector3(HALF * 2.6, 34, 8)],
		[Vector3(0, 12, HALF + 8), Vector3(HALF * 2.6, 34, 8)],
		[Vector3(-HALF - 8, 12, 0), Vector3(8, 34, HALF * 2.6)],
		[Vector3(HALF + 8, 12, 0), Vector3(8, 34, HALF * 2.6)],
	]:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = def[1]
		shape.shape = box
		shape.position = def[0]
		body.add_child(shape)
	add_child(body)


# =====================================================================
#  Кварталы
# =====================================================================

func _build_town() -> void:
	var centers: Array = []
	for i in range(STREETS_X.size() - 1):
		for j in range(STREETS_Z.size() - 1):
			var cx := (float(STREETS_X[i]["x"]) + float(STREETS_X[i + 1]["x"])) * 0.5
			var cz := (float(STREETS_Z[j]["z"]) + float(STREETS_Z[j + 1]["z"])) * 0.5
			centers.append(Vector3(cx, 0, cz))

	for center in centers:
		var pos: Vector3 = center
		if _landmark_zone(pos):
			continue
		_fill_block(pos)


func _landmark_zone(pos: Vector3) -> bool:
	# Близко к особому объекту — квартал не застраиваем стандартно.
	for lm in landmarks:
		if lm.get("zone", false):
			var lp: Vector3 = lm["pos"]
			if absf(lp.x - pos.x) < 110.0 and absf(lp.z - pos.z) < 110.0:
				return true
	return false


func _zone_at(pos: Vector3) -> String:
	if pos.x > 420.0:
		return "industrial"
	if pos.x < -250.0 and pos.z > 250.0:
		return "private"
	if pos.x < -250.0 and pos.z < -250.0:
		return "private"
	if pos.z > 480.0:
		return "private"
	if absf(pos.x) < 260.0 and absf(pos.z) < 260.0:
		return "center"
	return "residential"


func _fill_block(center: Vector3) -> void:
	var zone := _zone_at(center)
	match zone:
		"private":
			_fill_private(center)
		"industrial":
			_fill_industrial(center)
		"center":
			_fill_center(center)
		_:
			_fill_residential(center)

	# зелень квартала
	for i in range(rng.randi_range(3, 6)):
		_make_tree(center + Vector3(rng.randf_range(-62, 62), 0, rng.randf_range(-62, 62)))
	for i in range(rng.randi_range(3, 6)):
		_make_bush(center + Vector3(rng.randf_range(-60, 60), 0, rng.randf_range(-60, 60)))

	# двор: всё в одном контейнере, в конце склеиваем в пару мешей
	var props := Node3D.new()
	props.name = "yard"
	add_child(props)
	var rich := _detail_at(center) != "low"

	if rich:
		for i in range(rng.randi_range(1, 3)):
			CityDetail.bench(props, center + Vector3(rng.randf_range(-52, 52), 0, rng.randf_range(-52, 52)), rng.randf_range(0.0, TAU))
		if rng.randf() < 0.55:
			CityDetail.dumpster_area(props, center + Vector3(rng.randf_range(-40, 40), 0, rng.randf_range(-40, 40)), rng.randf_range(0.0, TAU), rng)
		if rng.randf() < 0.4:
			CityDetail.hydrant(props, center + Vector3(rng.randf_range(-46, 46), 0, rng.randf_range(-46, 46)))
		if rng.randf() < 0.5:
			CityDetail.sign_post(props, center + Vector3(rng.randf_range(-48, 48), 0, rng.randf_range(-48, 48)), rng.randf_range(0.0, TAU))
		if rng.randf() < 0.35:
			CityDetail.rubble_pile(props, center + Vector3(rng.randf_range(-44, 44), 0, rng.randf_range(-44, 44)), rng)
		# бурьян у стен и бордюров, листва, провода между домами
		for i in range(rng.randi_range(7, 14)):
			CityDetail.weeds(props, center + Vector3(rng.randf_range(-58, 58), 0, rng.randf_range(-58, 58)), rng)
		for i in range(rng.randi_range(2, 5)):
			CityDetail.leaf_pile(props, center + Vector3(rng.randf_range(-52, 52), 0, rng.randf_range(-52, 52)), rng)

	if zone == "residential" or zone == "center":
		if rng.randf() < 0.6:
			CityDetail.playground(props, center + Vector3(rng.randf_range(-26, 26), 0, rng.randf_range(-26, 26)), rng.randf_range(0.0, TAU), rng)
		if rng.randf() < 0.55:
			CityDetail.laundry(props, center + Vector3(rng.randf_range(-30, 30), 0, rng.randf_range(-30, 30)), rng.randf_range(0.0, TAU), rng)
		if rng.randf() < 0.65:
			CityDetail.trash_bin(props, center + Vector3(rng.randf_range(-40, 40), 0, rng.randf_range(-40, 40)), rng)
		if rng.randf() < 0.4:
			CityDetail.shed(props, center + Vector3(rng.randf_range(-34, 34), 0, rng.randf_range(-34, 34)), rng.randf_range(0.0, TAU), rng)
		if rng.randf() < 0.45:
			CityDetail.puddle(props, center + Vector3(rng.randf_range(-30, 30), 0.02, rng.randf_range(-30, 30)), rng)
		if rng.randf() < 0.45:
			CityDetail.kiosk(props, center + Vector3(rng.randf_range(-30, 30), 0, rng.randf_range(-30, 30)), rng.randf_range(0.0, TAU))
		if rng.randf() < 0.3:
			CityDetail.garage_row(props, center + Vector3(rng.randf_range(-40, 40), 0, rng.randf_range(-40, 40)), rng.randf_range(0.0, TAU), rng, 3)

	if zone == "industrial":
		if rng.randf() < 0.7:
			CityDetail.garage_row(props, center + Vector3(rng.randf_range(-40, 40), 0, rng.randf_range(-40, 40)), rng.randf_range(0.0, TAU), rng, 4)
		CityDetail.dumpster_area(props, center + Vector3(rng.randf_range(-36, 36), 0, rng.randf_range(-36, 36)), rng.randf_range(0.0, TAU), rng)

	if zone == "private":
		for i in range(rng.randi_range(1, 3)):
			CityDetail.woodpile(props, center + Vector3(rng.randf_range(-60, 60), 0, rng.randf_range(-60, 60)), rng.randf_range(0.0, TAU), rng)
		if rng.randf() < 0.6:
			CityDetail.garden_bed(props, center + Vector3(rng.randf_range(-50, 50), 0, rng.randf_range(-50, 50)), rng.randf_range(0.0, TAU), rng)
		if rng.randf() < 0.35:
			CityDetail.well(props, center + Vector3(rng.randf_range(-46, 46), 0, rng.randf_range(-46, 46)))
		if rng.randf() < 0.4:
			CityDetail.garage_row(props, center + Vector3(rng.randf_range(-50, 50), 0, rng.randf_range(-50, 50)), rng.randf_range(0.0, TAU), rng, 2)

	MeshBatcher.merge_static(props, 5)


func _fill_center(center: Vector3) -> void:
	var table := "apartments"
	if rng.randf() < 0.25:
		table = "supermarket"
	var count := rng.randi_range(2, 3)
	for i in range(count):
		var offset := Vector3(-55.0 + i * 55.0, 0, rng.randf_range(-20, 20))
		var w := rng.randf_range(38, 54)
		var d := rng.randf_range(13, 18)
		var floors: int = [3, 4, 5, 5, 6, 2][rng.randi() % 6]
		if rng.randf() < 0.3:
			floors = rng.randi_range(7, 9)
		var facade := "panel"
		match rng.randi() % 3:
			0:
				facade = "brick"
			1:
				facade = "plaster"
		_make_house(center + offset, w, d, floors, table, {"facade": facade})
	_make_cars(center)


func _fill_residential(center: Vector3) -> void:
	var facades := ["brick", "panel", "plaster"]
	var count := rng.randi_range(2, 3)
	for i in range(count):
		var offset := Vector3(rng.randf_range(-55, 55), 0, -45.0 + i * 45.0)
		var facade: String = facades[rng.randi() % facades.size()]
		var floors := rng.randi_range(2, 4)
		if facade == "panel":
			floors = rng.randi_range(4, 5)
		_make_house(center + offset, rng.randf_range(26, 38), rng.randf_range(12, 15),
			floors, "apartments", {"facade": facade})
	_make_cars(center)


func _fill_industrial(center: Vector3) -> void:
	_make_house(center, rng.randf_range(50, 64), rng.randf_range(26, 34), 1, "factory",
		{"facade": "concrete", "label": "ЦЕХ"})

	var props := Node3D.new()
	props.name = "plant"
	add_child(props)
	var metal := TextureLib.metal(true)
	var rusty := TextureLib.metal(false)

	# трубы и дымовые свечи
	for i in range(rng.randi_range(2, 4)):
		_deco_cylinder(center + Vector3(rng.randf_range(-50, 50), 0, rng.randf_range(-50, 50)),
			rng.randf_range(2.0, 3.4), rng.randf_range(7, 14), metal)

	# элеваторные силосы с конусными крышками и трубным мостиком
	var silo_x := center.x + rng.randf_range(-46, -26)
	var silo_z := center.z + rng.randf_range(-34, 34)
	var silo_count := rng.randi_range(3, 4)
	for i in range(silo_count):
		var sp := Vector3(silo_x + float(i) * 5.2, 0.0, silo_z)
		var hgt := rng.randf_range(11.0, 15.0)
		CityDetail.cyl(props, sp + Vector3(0, hgt * 0.5, 0), 2.4, hgt, rusty)
		CityDetail.cyl(props, sp + Vector3(0, hgt + 0.9, 0), 2.42, 1.8, rusty, 0.5)
		# опоясывающие рёбра
		for k in range(3):
			CityDetail.cyl(props, sp + Vector3(0, hgt * (0.25 + float(k) * 0.25), 0), 2.46, 0.14, rusty)
		# наклонная труба от силоса к цеху
		if i == 0:
			CityDetail.beam(props, sp + Vector3(0, hgt * 0.8, 0), center + Vector3(0, 5.0, 0), 0.5, metal)
	# трубный мостик над силосами
	CityDetail.beam(props, Vector3(silo_x - 1.0, 13.4, silo_z), Vector3(silo_x + float(silo_count) * 5.2, 13.4, silo_z), 0.35, metal)
	for i in range(silo_count):
		var px := silo_x + float(i) * 5.2
		CityDetail.beam(props, Vector3(px, 13.4, silo_z), Vector3(px, 0.2, silo_z), 0.18, metal)

	# контейнеры, бочки, поддоны
	for i in range(rng.randi_range(3, 6)):
		var colors: Array = [Color(0.28, 0.38, 0.34), Color(0.42, 0.24, 0.2), Color(0.3, 0.32, 0.36)]
		var cp := center + Vector3(rng.randf_range(-30, 44), 0, rng.randf_range(-40, 40))
		CityDetail.box(props, Vector3(6.0, 2.6, 2.4), cp + Vector3(0, 1.3, 0),
			TextureLib.fabric(colors[rng.randi() % colors.size()]), Vector3(0, rng.randf_range(0, TAU), 0))
	for i in range(rng.randi_range(4, 9)):
		var bp := center + Vector3(rng.randf_range(-34, 40), 0.55, rng.randf_range(-40, 40))
		CityDetail.cyl(props, bp, 0.32, 1.1, rusty)
	for i in range(rng.randi_range(2, 4)):
		CityDetail.box(props, Vector3(1.2, 0.16, 1.0), center + Vector3(rng.randf_range(-30, 38), 0.08, rng.randf_range(-38, 38)),
			TextureLib.wood(true), Vector3(0, rng.randf_range(0, TAU), 0))

	# забор из профлиста по периметру площадки
	var fence_mat := TextureLib.metal(false)
	for i in range(10):
		var t := float(i) / 10.0 * TAU
		CityDetail.box(props, Vector3(9.0, 2.1, 0.12),
			center + Vector3(cos(t) * 52.0, 1.15, sin(t) * 42.0), fence_mat, Vector3(0, -t + PI * 0.5, 0))

	MeshBatcher.merge_static(props, 5)
	_rubble(center + Vector3(rng.randf_range(-40, 40), 0, rng.randf_range(-40, 40)), 18.0, 6)


func _fill_private(center: Vector3) -> void:
	for i in range(rng.randi_range(3, 4)):
		var offset := Vector3(rng.randf_range(-65, 65), 0, rng.randf_range(-65, 65))
		var pos := center + offset
		pos.x = clampf(pos.x, -HALF + 60.0, HALF - 60.0)
		pos.z = clampf(pos.z, -HALF + 60.0, HALF - 60.0)
		_make_private_house(pos, rng.randf_range(10, 13), rng.randf_range(8, 11))
	_make_tree(center + Vector3(rng.randf_range(-60, 60), 0, rng.randf_range(-60, 60)))


func _make_cars(center: Vector3) -> void:
	if rng.randf() < 0.55:
		_make_wreck(center + Vector3(rng.randf_range(-70, 70), 0, rng.randf_range(-70, 70)))


# =====================================================================
#  Строительные примитивы
# =====================================================================

func _deco_box(size: Vector3, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = mat
	mesh.position = pos
	mesh.rotation = rot
	add_child(mesh)
	return mesh


func _deco_box_at(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = mat
	mesh.position = pos
	mesh.rotation = rot
	# мелкий декор не отбрасывает тени: это самый дорогой проход рендера
	if size.x * size.y * size.z < 0.25:
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)
	return mesh


func _deco_cylinder_at(parent: Node3D, base: Vector3, radius: float, height: float, mat: Material) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius * 1.08
	cyl.height = height
	cyl.radial_segments = 8
	mesh.mesh = cyl
	mesh.material_override = mat
	mesh.position = base + Vector3(0, height * 0.5, 0)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)
	return mesh


func _deco_cylinder(pos: Vector3, radius: float, height: float, mat: Material) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius * 1.1
	cyl.height = height
	mesh.mesh = cyl
	mesh.material_override = mat
	mesh.position = pos + Vector3(0, height * 0.5, 0)
	add_child(mesh)
	return mesh


func _solid(body: Node3D, center: Vector3, size: Vector3, mat: Material) -> void:
	if _no_collide:
		_deco_box_at(body, size, center, mat)
		return
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = mat
	mesh.position = center
	body.add_child(mesh)

	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	shape.shape = box_shape
	shape.position = center
	body.add_child(shape)


func _solid_rot(body: Node3D, center: Vector3, size: Vector3, mat: Material, rot: Vector3) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = mat
	mesh.position = center
	mesh.rotation = rot
	body.add_child(mesh)

	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	shape.shape = box_shape
	shape.position = center
	shape.rotation = rot
	body.add_child(shape)


func _segment(body: Node3D, wall_center: Vector3, dir: Vector3, from: float, to: float, y0: float, y1: float, thickness: float, mat: Material) -> void:
	if to - from < 0.02 or y1 - y0 < 0.02:
		return
	var mid := (from + to) * 0.5
	var length := absf(to - from)
	var size := Vector3(thickness, y1 - y0, length)
	if absf(dir.x) > 0.5:
		size = Vector3(length, y1 - y0, thickness)
	var pos := wall_center + dir * mid
	pos.y = (y0 + y1) * 0.5
	_solid(body, pos, size, mat)


## Стена с настоящими проёмами: окна, двери, выбитые и забитые стёкла.
func _wall_with_windows(body: Node3D, wall_center: Vector3, dir: Vector3, length: float, height: float,
		thickness: float, mat: Material, openings: Array, frame_mat: Material, base_y: float = 0.0) -> void:
	var sorted := openings.duplicate()
	sorted.sort_custom(func(a, b): return float(a.get("pos", 0.0)) < float(b.get("pos", 0.0)))
	var cursor := -length * 0.5
	var half := length * 0.5
	for op in sorted:
		var op_pos := clampf(float(op.get("pos", 0.0)), -half, half)
		var op_w := float(op.get("width", 1.5))
		var start := maxf(op_pos - op_w * 0.5, cursor)
		var end := minf(op_pos + op_w * 0.5, half)
		if start > cursor + 0.01:
			_segment(body, wall_center, dir, cursor, start, base_y, base_y + height, thickness, mat)
		var sill := float(op.get("sill", 0.9))
		var top := float(op.get("top", 2.2))
		if sill > 0.01:
			_segment(body, wall_center, dir, start, end, base_y, base_y + sill, thickness, mat)
		if height - top > 0.01:
			_segment(body, wall_center, dir, start, end, base_y + top, base_y + height, thickness, mat)
		_window_fill(body, wall_center, dir, op_pos, op_w, base_y + sill, base_y + top, thickness, frame_mat,
			String(op.get("glass", "clear")), bool(op.get("door", false)))
		cursor = maxf(cursor, end)
	if cursor < half - 0.01:
		_segment(body, wall_center, dir, cursor, half, base_y, base_y + height, thickness, mat)


func _window_fill(body: Node3D, wall_center: Vector3, dir: Vector3, pos: float, width: float,
		sill: float, top: float, thickness: float, frame_mat: Material, glass_kind: String, is_door: bool) -> void:
	var bar := 0.09
	var depth := thickness * 0.6
	var h := top - sill
	var cy := (sill + top) * 0.5
	var mid := wall_center + dir * pos
	mid.y = cy

	# рама по периметру
	var frame_size_vert := Vector3(depth, h, bar)
	var frame_size_horz := Vector3(depth, bar, width)
	if absf(dir.x) > 0.5:
		frame_size_vert = Vector3(bar, h, depth)
		frame_size_horz = Vector3(width, bar, depth)
	var left := wall_center + dir * (pos - width * 0.5 + bar * 0.5)
	var right := wall_center + dir * (pos + width * 0.5 - bar * 0.5)
	left.y = cy
	right.y = cy
	_deco_box_at(body, frame_size_vert, left, frame_mat)
	_deco_box_at(body, frame_size_vert, right, frame_mat)
	var bottom := mid + Vector3(0, -h * 0.5 + bar * 0.5, 0)
	var top_bar := mid + Vector3(0, h * 0.5 - bar * 0.5, 0)
	_deco_box_at(body, frame_size_horz, bottom, frame_mat)
	_deco_box_at(body, frame_size_horz, top_bar, frame_mat)

	if is_door:
		# дверной проём оставляем открытым: рама есть, двери нет
		return

	if _detail == "low" or _win_detail == "plain":
		var plain := Vector3(0.05, h - bar * 2.0, width - bar * 2.0)
		if absf(dir.x) > 0.5:
			plain = Vector3(width - bar * 2.0, h - bar * 2.0, 0.05)
		var kind_mat: Material = TextureLib.glass(false, true)
		if glass_kind == "boarded":
			kind_mat = TextureLib.wood(true)
		elif glass_kind == "dark":
			kind_mat = CityDetail.dark_mat()
		if rng.randf() < 0.06:
			kind_mat = TextureLib.emissive(Color(0.85, 0.68, 0.42), 0.55)
		var plain_mesh := _deco_box_at(body, plain, mid, kind_mat)
		plain_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# подоконник снаружи
		var plain_sill := Vector3(thickness * 1.9, 0.08, width + 0.24)
		if absf(dir.x) > 0.5:
			plain_sill = Vector3(width + 0.24, 0.08, thickness * 1.9)
		_deco_box_at(body, plain_sill, wall_center + dir * pos + Vector3(0, sill + 0.04, 0), TextureLib.concrete(2))
		return

	# переплёт
	var mullion_vert := Vector3(depth * 0.8, h - bar * 2.0, 0.06)
	if absf(dir.x) > 0.5:
		mullion_vert = Vector3(0.06, h - bar * 2.0, depth * 0.8)
	_deco_box_at(body, mullion_vert, mid, frame_mat)
	var transom := Vector3(depth * 0.8, 0.06, width - bar * 2.0)
	if absf(dir.x) > 0.5:
		transom = Vector3(width - bar * 2.0, 0.06, depth * 0.8)
	_deco_box_at(body, transom, mid + Vector3(0, h * 0.12, 0), frame_mat)

	# стекло
	var pane_size := Vector3(0.05, h - bar * 2.0, width - bar * 2.0)
	if absf(dir.x) > 0.5:
		pane_size = Vector3(width - bar * 2.0, h - bar * 2.0, 0.05)
	match glass_kind:
		"boarded":
			var plank_mat := TextureLib.wood(true)
			for i in range(3):
				var plank := Vector3(0.07, 0.28, width * 1.05)
				if absf(dir.x) > 0.5:
					plank = Vector3(width * 1.05, 0.28, 0.07)
				_deco_box_at(body, plank, mid + Vector3(0, -h * 0.28 + i * h * 0.28, 0), plank_mat,
					Vector3(0, 0, deg_to_rad(rng.randf_range(-12, 12))))
		"broken":
			_deco_box_at(body, pane_size, mid, TextureLib.glass(true))
			# осколки на подоконнике
			for i in range(3):
				var shard := _deco_box_at(body, Vector3(0.12, 0.06, 0.12), mid + Vector3(rng.randf_range(-0.3, 0.3), -h * 0.5 + 0.05, rng.randf_range(-0.3, 0.3)), TextureLib.glass(true),
					Vector3(rng.randf_range(0, 1), rng.randf_range(0, 3), 0))
				shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		"dark":
			_deco_box_at(body, pane_size, mid, TextureLib.glass(false, true))
		_:
			_deco_box_at(body, pane_size, mid, TextureLib.glass(false, false))

	# подоконник снаружи
	var sill_size := Vector3(thickness * 1.9, 0.08, width + 0.24)
	if absf(dir.x) > 0.5:
		sill_size = Vector3(width + 0.24, 0.08, thickness * 1.9)
	var sill_pos := wall_center + dir * pos + Vector3(0, sill + 0.04, 0)
	_deco_box_at(body, sill_size, sill_pos, TextureLib.concrete(2))


func _opening(pos: float, width: float = 1.5, sill: float = 0.9, top: float = 2.35, glass: String = "", door: bool = false) -> Dictionary:
	var kind := glass
	if kind == "":
		var roll := rng.randf()
		if roll < 0.42:
			kind = "clear"
		elif roll < 0.64:
			kind = "broken"
		elif roll < 0.84:
			kind = "boarded"
		else:
			kind = "dark"
	return {"pos": pos, "width": width, "sill": sill, "top": top, "glass": kind, "door": door}


func _wall_openings(length: float, with_door: bool = false, door_offset: float = 0.0, spacing: float = 4.4) -> Array:
	var out: Array = []
	var half := length * 0.5
	var count := maxi(1, int(floor((length - 1.6) / spacing)))
	var step := length / float(count + 1)
	for i in range(count):
		var p := -half + step * float(i + 1)
		if with_door and absf(p - door_offset) < 1.4:
			continue
		out.append(_opening(p, rng.randf_range(1.3, 1.8)))
	return out


# =====================================================================
#  Дома
# =====================================================================

## Чем ближе к дому игрока и центру, тем подробнее окна и фасады.
func _detail_at(pos: Vector3) -> String:
	var d_home := Vector2(pos.x - 150.0, pos.z - 140.0).length()
	var d_center := Vector2(pos.x, pos.z).length()
	if d_home < 240.0 or d_center < 230.0:
		return "high"
	if absf(pos.x) > 340.0 or absf(pos.z) > 420.0:
		return "low"
	return "normal"


func _make_house(center: Vector3, w: float, d: float, floors: int, table: String, opts: Dictionary = {}) -> Node3D:
	var root := Node3D.new()
	root.position = center
	root.rotation.y = float(opts.get("rot", 0.0))
	add_child(root)

	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)

	_detail = _detail_at(center)
	_win_detail = "full" if _detail == "high" else "plain"
	var spacing := 6.4
	if _detail == "high":
		spacing = 5.0
	elif _detail == "low":
		spacing = 9.0
	var facade := String(opts.get("facade", "panel"))
	var wall_mat: Material = TextureLib.concrete(rng.randi() % 4)
	var frame_mat: Material = TextureLib.window_frame(true)
	match facade:
		"panel":
			wall_mat = TextureLib.panel_wall(rng.randi() % 4)
		"brick":
			wall_mat = TextureLib.brick()
			frame_mat = TextureLib.window_frame(false)
		"plaster":
			wall_mat = TextureLib.plaster(rng.randi() % 4)
		"concrete":
			wall_mat = TextureLib.concrete(3)
		_:
			wall_mat = TextureLib.plaster(rng.randi() % 4)

	var h := WALL_H + (0.3 if facade == "panel" else 0.0)
	var t := 0.42

	# пол и потолок
	_deco_box_at(body, Vector3(w, 0.12, d), Vector3(0, 0.06, 0), TextureLib.concrete(1))
	_solid(body, Vector3(0, h + 0.12, 0), Vector3(w + 0.4, 0.24, d + 0.4), wall_mat)

	# проёмы: дверь на южную сторону, окна по всем стенам
	var door_offset := float(opts.get("door_offset", rng.randf_range(-w * 0.28, w * 0.28)))
	var front := _wall_openings(w, true, door_offset, spacing)
	front.append(_opening(door_offset, 1.5, 0.0, 2.25, "", true))
	var back := _wall_openings(w, false, 0.0, spacing)
	var left: Array = []
	var right: Array = []
	if _detail != "low":
		left = _wall_openings(d, false, 0.0, spacing)
		right = _wall_openings(d, false, 0.0, spacing)

	_wall_with_windows(body, Vector3(0, 0, d * 0.5), Vector3(1, 0, 0), w, h, t, wall_mat, front, frame_mat)
	_wall_with_windows(body, Vector3(0, 0, -d * 0.5), Vector3(1, 0, 0), w, h, t, wall_mat, back, frame_mat)
	_wall_with_windows(body, Vector3(-w * 0.5, 0, 0), Vector3(0, 0, 1), d, h, t, wall_mat, left, frame_mat)
	_wall_with_windows(body, Vector3(w * 0.5, 0, 0), Vector3(0, 0, 1), d, h, t, wall_mat, right, frame_mat)

	# верхние этажи
	if floors > 1:
		if _detail == "low":
			# дальние дома: объём + дешёвые окна-накладки (тёмный проём и подоконник),
			# чтобы силуэт не был слепой коробкой
			var cols := maxi(2, int((w - 3.0) / 8.0))
			for f in range(1, floors):
				var ly := h + (f - 1) * 3.0 + 1.55
				_deco_box_at(root, Vector3(w, 3.0, d), Vector3(0, h + (f - 1) * 3.0 + 1.5, 0), wall_mat)
				for i in range(cols):
					var lx := -w * 0.5 + 2.8 + float(i) * (w - 5.6) / float(maxi(cols - 1, 1))
					for zs in [-1.0, 1.0]:
						_deco_box_at(root, Vector3(1.4, 1.4, 0.06), Vector3(lx, ly, zs * (d * 0.5 + 0.03)), CityDetail.dark_mat())
						_deco_box_at(root, Vector3(1.6, 0.08, 0.14), Vector3(lx, ly - 0.76, zs * (d * 0.5 + 0.06)), TextureLib.concrete(2))
		else:
			# настоящие проёмы по всем этажам: окно — это дыра в стене, а не наклейка
			_no_collide = true
			var up_spacing := spacing * 1.3
			for f in range(1, floors):
				var fy := h + (f - 1) * 3.0
				# плита перекрытия
				_deco_box_at(root, Vector3(w + 0.28, 0.26, d + 0.28), Vector3(0, fy + 2.88, 0), TextureLib.concrete(1))
				# тёмная сердцевина: за окнами читается комната, а не сквозной просвет
				var core := _deco_box_at(root, Vector3(w - 1.2, 2.7, d - 1.2), Vector3(0, fy + 1.4, 0), CityDetail.dark_mat())
				core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var op_front := _wall_openings(w, false, 0.0, up_spacing)
				var op_back := _wall_openings(w, false, 0.0, up_spacing)
				var op_left: Array = []
				var op_right: Array = []
				if _detail == "high":
					op_left = _wall_openings(d, false, 0.0, up_spacing)
					op_right = _wall_openings(d, false, 0.0, up_spacing)
				_wall_with_windows(root, Vector3(0, 0, d * 0.5), Vector3(1, 0, 0), w, 3.0, t, wall_mat, op_front, frame_mat, fy)
				_wall_with_windows(root, Vector3(0, 0, -d * 0.5), Vector3(1, 0, 0), w, 3.0, t, wall_mat, op_back, frame_mat, fy)
				_wall_with_windows(root, Vector3(-w * 0.5, 0, 0), Vector3(0, 0, 1), d, 3.0, t, wall_mat, op_left, frame_mat, fy)
				_wall_with_windows(root, Vector3(w * 0.5, 0, 0), Vector3(0, 0, 1), d, 3.0, t, wall_mat, op_right, frame_mat, fy)
				# балкон/лоджия с этого этажа
				if _detail == "high" and rng.randf() < 0.55:
					var bx := -w * 0.22 if rng.randf() < 0.5 else w * 0.22
					CityDetail.balcony(root, Vector3(bx, fy + 0.06, d * 0.5 + 0.05), 3.4, true)
			_no_collide = false
		_deco_box_at(root, Vector3(w + 0.6, 0.5, d + 0.6), Vector3(0, h + (floors - 1) * 3.0 + 0.25, 0), TextureLib.roof())
		# чердачный люк
		if _detail != "low":
			_deco_box_at(root, Vector3(1.1, 0.5, 1.1), Vector3(w * 0.28, h + (floors - 1) * 3.0 + 0.6, -d * 0.22), TextureLib.metal(true))

	# панельные швы
	if facade == "panel":
		var seam := TextureLib.concrete(3)
		for i in range(1, int(w / 3.0)):
			_deco_box_at(root, Vector3(0.05, h, 0.05), Vector3(-w * 0.5 + i * 3.0, h * 0.5, d * 0.5 + 0.03), seam)

	# мебель и тайники внутри
	var loot_count := int(opts.get("loot", rng.randi_range(2, 4)))
	for i in range(loot_count):
		var side := i % 4
		var p := Vector3.ZERO
		match side:
			0:
				p = Vector3(-w * 0.5 + 1.3, 0, rng.randf_range(-d * 0.5 + 1.5, d * 0.5 - 1.5))
			1:
				p = Vector3(w * 0.5 - 1.3, 0, rng.randf_range(-d * 0.5 + 1.5, d * 0.5 - 1.5))
			2:
				p = Vector3(rng.randf_range(-w * 0.5 + 2.0, w * 0.5 - 2.0), 0, -d * 0.5 + 1.2)
			_:
				p = Vector3(rng.randf_range(-w * 0.3, w * 0.3), 0, d * 0.5 - 6.0)
		_spawn_container(root.position + p, table)

	for i in range(rng.randi_range(1, 3)):
		var fw := rng.randf_range(0.6, 1.8)
		var fh := rng.randf_range(0.4, 0.8)
		var fd := rng.randf_range(0.5, 1.2)
		_deco_box_at(root, Vector3(fw, fh, fd),
			Vector3(rng.randf_range(-w * 0.28, w * 0.28), fh * 0.5, rng.randf_range(-d * 0.28, d * 0.28)),
			TextureLib.wood(true))

	if bool(opts.get("light", false)):
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(0.85, 0.86, 0.8)
		lamp.light_energy = 0.8
		lamp.omni_range = maxf(w, d) * 0.75
		lamp.position = Vector3(0, h - 0.6, 0)
		root.add_child(lamp)

	if opts.has("label"):
		_make_label(String(opts["label"]), root.position + Vector3(0, h + 1.2 + (floors - 1) * 3.0 + 1.2, d * 0.5 + 0.7))

	# цоколь, карниз, парапет, водостоки
	var top_y := h + float(maxi(floors - 1, 0)) * 3.0
	var trim_mat := TextureLib.concrete(3)
	var plinth_y := 0.45
	_deco_box_at(root, Vector3(w + 0.26, 0.9, 0.18), Vector3(0, plinth_y, d * 0.5 + 0.07), trim_mat)
	_deco_box_at(root, Vector3(w + 0.26, 0.9, 0.18), Vector3(0, plinth_y, -d * 0.5 - 0.07), trim_mat)
	_deco_box_at(root, Vector3(0.18, 0.9, d + 0.26), Vector3(-w * 0.5 - 0.07, plinth_y, 0), trim_mat)
	_deco_box_at(root, Vector3(0.18, 0.9, d + 0.26), Vector3(w * 0.5 + 0.07, plinth_y, 0), trim_mat)
	# карниз на каждом этаже
	for f in range(1, floors + 1):
		var cy := h + float(f - 1) * 3.0 - 0.04
		_deco_box_at(root, Vector3(w + 0.5, 0.16, 0.24), Vector3(0, cy, d * 0.5 + 0.1), trim_mat)
		_deco_box_at(root, Vector3(w + 0.5, 0.16, 0.24), Vector3(0, cy, -d * 0.5 - 0.1), trim_mat)
	# парапет на крыше
	var parapet_mat: Material = wall_mat
	_deco_box_at(root, Vector3(w + 0.6, 0.7, 0.22), Vector3(0, top_y + 0.45, d * 0.5 + 0.2), parapet_mat)
	_deco_box_at(root, Vector3(w + 0.6, 0.7, 0.22), Vector3(0, top_y + 0.45, -d * 0.5 - 0.2), parapet_mat)
	_deco_box_at(root, Vector3(0.22, 0.7, d + 0.6), Vector3(-w * 0.5 - 0.2, top_y + 0.45, 0), parapet_mat)
	_deco_box_at(root, Vector3(0.22, 0.7, d + 0.6), Vector3(w * 0.5 + 0.2, top_y + 0.45, 0), parapet_mat)
	# водосточные трубы по углам
	var pipe_mat := TextureLib.metal(true)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_deco_cylinder_at(root, Vector3(sx * (w * 0.5 + 0.16), 0.1, sz * (d * 0.5 + 0.16)), 0.075, top_y - 0.1, pipe_mat)
	# проводка по фасаду
	var cable := CityDetail.dark_mat()
	_deco_box_at(root, Vector3(0.05, 0.05, d * 0.9), Vector3(w * 0.5 + 0.24, h + 0.4, 0), cable)

	# вывеска магазина
	if table == "supermarket":
		var sign_mat: Material = TextureLib.emissive(Color(0.6, 0.72, 0.55), 0.6)
		_deco_box_at(root, Vector3(4.4, 0.9, 0.16), Vector3(door_offset, 2.55, d * 0.5 + 0.5), sign_mat)

	# кондиционеры и тарелки на фасаде
	if _detail != "low":
		for f in range(1, floors):
			if rng.randf() < 0.55:
				CityDetail.ac_unit(root, Vector3(w * 0.42, h + float(f - 1) * 3.0 + 1.4, d * 0.5 + 0.1), true)
			if rng.randf() < 0.12:
				var dish := _deco_cylinder_at(root, Vector3(-w * 0.38, h + float(f - 1) * 3.0 + 2.1, d * 0.5 + 0.25),
					0.42, 0.1, TextureLib.metal(false))
				dish.rotation = Vector3(1.2, 0.0, 0.0)

	# крыша: вентиляция, антенны, тарелки, бак с водой, труба
	if _detail != "low":
		var roof_y := h + float(maxi(floors - 1, 0)) * 3.0 + 0.5
		CityDetail.roof_clutter(root, w, d, roof_y, rng)
		if rng.randf() < 0.45:
			CityDetail.water_tower(root, Vector3(rng.randf_range(-w * 0.3, w * 0.3), roof_y, rng.randf_range(-d * 0.25, d * 0.25)))
		if facade == "brick" and rng.randf() < 0.6:
			CityDetail.chimney(root, Vector3(w * 0.35, roof_y, d * 0.3), rng.randf_range(1.6, 3.4), 0.8)

	# подъезд с козырьком и лампочкой
	CityDetail.entrance_porch(root, Vector3(door_offset, 0.0, d * 0.5), 2.6, rng.randf() < 0.42)

	# подвальные окошки у самой земли с решётками
	if _detail != "low":
		for i in range(rng.randi_range(2, 3)):
			var bxp := rng.randf_range(-w * 0.42, w * 0.42)
			var basement := _deco_box_at(root, Vector3(0.9, 0.46, 0.12), Vector3(bxp, 0.42, d * 0.5 + 0.16), CityDetail.dark_mat())
			basement.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for k in range(3):
				_deco_box_at(root, Vector3(0.86, 0.04, 0.06), Vector3(bxp, 0.27 + float(k) * 0.15, d * 0.5 + 0.23), TextureLib.metal(true))

	# вывески: у магазина — всегда, у жилых — иногда
	if _detail != "low":
		if table == "supermarket":
			_wall_sign(root, "ПРОДУКТЫ", Vector3(door_offset, 3.05, d * 0.5 + 0.62), 0.0, 0.013,
				Color(1.0, 0.86, 0.5))
		elif rng.randf() < 0.3:
			var names: Array = ["АПТЕКА", "ХЛЕБ", "РЕМОНТ", "ПАРИКМАХЕРСКАЯ"]
			_wall_sign(root, String(names[rng.randi() % names.size()]), Vector3(door_offset, 3.0, d * 0.5 + 0.55), 0.0, 0.011,
				Color(0.85, 0.9, 0.82))
		_wall_sign(root, "%d" % (1 + rng.randi() % 60), Vector3(door_offset - 2.1, 1.75, d * 0.5 + 0.24), 0.0, 0.008,
			Color(0.92, 0.9, 0.84))

	# граффити у первого этажа
	if _detail == "high" and rng.randf() < 0.4:
		var spray: Array = [Color(0.7, 0.25, 0.28), Color(0.3, 0.55, 0.65), Color(0.75, 0.7, 0.3), Color(0.4, 0.4, 0.45)]
		for i in range(rng.randi_range(2, 4)):
			_deco_box_at(root, Vector3(rng.randf_range(0.8, 2.0), rng.randf_range(0.5, 1.1), 0.04),
				Vector3(rng.randf_range(-w * 0.4, w * 0.4), rng.randf_range(0.6, 2.2), d * 0.5 + 0.03),
				TextureLib.fabric(spray[rng.randi() % spray.size()]),
				Vector3(0, 0, rng.randf_range(-0.3, 0.3)))

	# витрины магазина, маркиза, реклама
	if table == "supermarket":
		var vw := 3.2
		for i in range(2):
			var vx := door_offset + (1.0 if i == 0 else -1.0) * (vw * 0.72)
			_deco_box_at(root, Vector3(vw, 1.9, 0.1), Vector3(vx, 1.55, d * 0.5 + 0.05), CityDetail.dark_mat())
			var shop_pane := _deco_box_at(root, Vector3(vw - 0.3, 1.6, 0.06), Vector3(vx, 1.55, d * 0.5 + 0.12),
				TextureLib.emissive(Color(0.55, 0.6, 0.5), 0.3))
			shop_pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_deco_box_at(root, Vector3(vw, 0.12, 0.16), Vector3(vx, 2.55, d * 0.5 + 0.1), TextureLib.metal(true))
			_deco_box_at(root, Vector3(vw, 0.12, 0.16), Vector3(vx, 0.55, d * 0.5 + 0.1), TextureLib.metal(true))
		CityDetail.awning(root, Vector3(door_offset, 0.0, d * 0.5), 5.2, 0.0)

	# почтовые ящики и домофон
	if _detail != "low" and floors >= 2:
		_deco_box_at(root, Vector3(0.95, 0.6, 0.16), Vector3(door_offset + 1.6, 1.32, d * 0.5 + 0.22), TextureLib.metal(false))
		for k in range(4):
			_deco_box_at(root, Vector3(0.18, 0.16, 0.03),
				Vector3(door_offset + 1.32 + float(k % 2) * 0.26, 1.46 - float(k >> 1) * 0.24, d * 0.5 + 0.31),
				TextureLib.metal(true))
		_deco_box_at(root, Vector3(0.14, 0.26, 0.06), Vector3(door_offset + 2.2, 1.4, d * 0.5 + 0.2),
			TextureLib.emissive(Color(0.62, 0.64, 0.5), 0.25))

	# плющ по стене, выцветшие объявления, надписи
	if _detail != "low":
		if rng.randf() < 0.32:
			var vine: Material = TextureLib.foliage(Color(0.22, 0.3, 0.16))
			for i in range(rng.randi_range(5, 10)):
				_deco_box_at(root, Vector3(rng.randf_range(0.5, 1.3), rng.randf_range(0.5, 1.1), 0.06),
					Vector3(rng.randf_range(-w * 0.45, w * 0.45), rng.randf_range(0.5, 2.9), d * 0.5 + 0.04),
					vine, Vector3(0, 0, rng.randf_range(-0.25, 0.25)))
		var poster_colors: Array = [Color(0.6, 0.56, 0.44), Color(0.45, 0.36, 0.32), Color(0.4, 0.44, 0.42)]
		for i in range(rng.randi_range(1, 3)):
			_deco_box_at(root, Vector3(rng.randf_range(0.4, 0.7), rng.randf_range(0.5, 0.9), 0.03),
				Vector3(rng.randf_range(-w * 0.42, w * 0.42), rng.randf_range(1.0, 2.2), d * 0.5 + 0.035),
				TextureLib.fabric(poster_colors[rng.randi() % poster_colors.size()]),
				Vector3(0, 0, rng.randf_range(-0.12, 0.12)))

	# пол здания: другой звук шагов
	_floor_rects.append(Rect2(center.x - w * 0.5, center.z - d * 0.5, w, d))

	# обстановка квартиры на первом этаже рядом с домом игрока
	if floors >= 2 and _detail != "low" and Vector2(center.x, center.z).distance_to(Vector2(home_point.x, home_point.z)) < 320.0:
		InteriorFactory.furnish_apartment(root, body, rng, w, d, door_offset)

	if bool(opts.get("balcony", false)):
		_deco_box_at(root, Vector3(w * 0.35, 0.12, 1.4), Vector3(0, h - 0.5, d * 0.5 + 0.7), TextureLib.concrete(2))

	# склейка статики: сотни коробок → несколько мешей на материал
	MeshBatcher.merge_static(root)
	return root


func _facade_windows(root: Node3D, w: float, d: float, y: float, frame_mat: Material, facade: String) -> void:
	var step := 3.6 if _detail == "high" else 5.2
	var win_w := 1.5
	var win_h := 1.5
	var glass_mat: Material = TextureLib.glass(false, true)
	if facade == "brick":
		glass_mat = TextureLib.glass(false, false)
	var cols := int((w - 3.0) / step)
	for i in range(cols):
		var x := -w * 0.5 + 2.0 + i * step
		_facade_window(root, Vector3(x, y, d * 0.5 + 0.03), Vector3(win_w, win_h, 0.08), frame_mat, glass_mat, false)
		_facade_window(root, Vector3(x, y, -d * 0.5 - 0.03), Vector3(win_w, win_h, 0.08), frame_mat, glass_mat, false)
	var rows := int((d - 3.0) / step)
	for i in range(rows):
		var z := -d * 0.5 + 2.0 + i * step
		_facade_window(root, Vector3(w * 0.5 + 0.03, y, z), Vector3(0.08, win_h, win_w), frame_mat, glass_mat, true)
		_facade_window(root, Vector3(-w * 0.5 - 0.03, y, z), Vector3(0.08, win_h, win_w), frame_mat, glass_mat, true)


func _facade_window(root: Node3D, pos: Vector3, size: Vector3, frame_mat: Material, glass_mat: Material, side: bool) -> void:
	var outward := Vector3(0, 0, 1 if pos.z > 0.0 else -1)
	if side:
		outward = Vector3(1 if pos.x > 0.0 else -1, 0, 0)
	var dark := CityDetail.dark_mat()
	# тёмный проём — окно кажется глубоким
	var hole := size * Vector3(0.96, 0.96, 0.5)
	if side:
		hole = size * Vector3(0.5, 0.96, 0.96)
	_deco_box_at(root, hole, pos, dark)
	# рама
	_deco_box_at(root, size * Vector3(1.16, 1.14, 1.0), pos + outward * 0.02, frame_mat)
	# стекло: целое, забитое досками или с уцелевшим светом
	var pane := size * Vector3(0.88, 0.82, 1.0)
	if side:
		pane = size * Vector3(1.0, 0.82, 0.88)
	var pane_pos := pos + outward * 0.04
	var roll := rng.randf()
	if roll < 0.1:
		_deco_box_at(root, pane, pane_pos, TextureLib.wood(true))
	elif roll < 0.145:
		_deco_box_at(root, pane, pane_pos, TextureLib.emissive(Color(0.92, 0.7, 0.42), 0.5))
	else:
		var pane_mesh := _deco_box_at(root, pane, pane_pos, glass_mat)
		pane_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# переплёт крестом
	var bar := 0.05
	if side:
		_deco_box_at(root, Vector3(0.05, size.y * 0.83, bar), pos + outward * 0.06, frame_mat)
		_deco_box_at(root, Vector3(0.05, bar, size.z * 0.88), pos + outward * 0.06, frame_mat)
	else:
		_deco_box_at(root, Vector3(bar, size.y * 0.83, 0.05), pos + outward * 0.06, frame_mat)
		_deco_box_at(root, Vector3(size.x * 0.88, bar, 0.05), pos + outward * 0.06, frame_mat)
	# подоконник с металлическим отливом
	var sill := size * Vector3(1.26, 0.055, 1.3)
	if side:
		sill = size * Vector3(1.3, 0.055, 1.26)
	_deco_box_at(root, sill, pos + outward * 0.05 + Vector3(0, -size.y * 0.55, 0), TextureLib.concrete(2))
	var drip := size * Vector3(1.2, 0.03, 1.24)
	if side:
		drip = size * Vector3(1.24, 0.03, 1.2)
	_deco_box_at(root, drip, pos + outward * 0.07 + Vector3(0, -size.y * 0.58, 0), TextureLib.metal(true))


# =====================================================================
#  Частный дом, развалины, мелочи
# =====================================================================

func _make_private_house(center: Vector3, w: float, d: float) -> void:
	_detail = _detail_at(center)
	var rot := 0.0 if rng.randf() < 0.5 else PI
	var root := Node3D.new()
	root.position = center
	root.rotation.y = rot
	add_child(root)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)

	var wall_mat: Material = TextureLib.plaster(rng.randi() % 4) if rng.randf() < 0.6 else TextureLib.wood(false)
	var frame_mat: Material = TextureLib.window_frame(false)
	var h := 2.7
	var t := 0.32

	_deco_box_at(body, Vector3(w, 0.1, d), Vector3(0, 0.05, 0), TextureLib.concrete(2))
	var door_offset := 0.0
	var front := _wall_openings(w, true, door_offset, 3.6)
	front.append(_opening(door_offset, 1.2, 0.0, 2.1, "", true))
	_wall_with_windows(body, Vector3(0, 0, d * 0.5), Vector3(1, 0, 0), w, h, t, wall_mat, front, frame_mat)
	_wall_with_windows(body, Vector3(0, 0, -d * 0.5), Vector3(1, 0, 0), w, h, t, wall_mat, _wall_openings(w, false, 0.0, 3.6), frame_mat)
	_wall_with_windows(body, Vector3(-w * 0.5, 0, 0), Vector3(0, 0, 1), d, h, t, wall_mat, _wall_openings(d, false, 0.0, 3.6), frame_mat)
	_wall_with_windows(body, Vector3(w * 0.5, 0, 0), Vector3(0, 0, 1), d, h, t, wall_mat, _wall_openings(d, false, 0.0, 3.6), frame_mat)

	# двускатная крыша из двух плит
	var roof_mat := TextureLib.roof()
	var slope := 0.55
	var slab_len := sqrt(pow(d * 0.5, 2) + pow(h * 0.42, 2)) + 0.3
	for side in [-1.0, 1.0]:
		var slab := _deco_box_at(root, Vector3(w + 0.8, 0.16, slab_len),
			Vector3(0, h + h * 0.21, side * d * 0.25), roof_mat, Vector3(side * slope, 0, 0))
		slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_deco_box_at(root, Vector3(0.3, 0.16, 0.3), Vector3(0, h + 0.5, 0), roof_mat)

	_spawn_container(center + Vector3(rng.randf_range(-2, 2), 0, rng.randf_range(-2, 2)), "private")
	if rng.randf() < 0.25:
		_spawn_container(center + Vector3(rng.randf_range(-2, 2), 0, rng.randf_range(-2, 2)), "private")

	# забор и сад
	_make_fence(center + Vector3(0, 0, 0), w + 10.0, d + 10.0, rot)
	if rng.randf() < 0.8:
		_make_tree(center + Vector3(rng.randf_range(-8, 8), 0, rng.randf_range(-8, 8)))
	if rng.randf() < 0.5:
		for i in range(3):
			_deco_box_at(root, Vector3(3.0, 0.25, 1.2), Vector3(rng.randf_range(-4, 4), 0.12, rng.randf_range(-4, 4)), TextureLib.grass())

	MeshBatcher.merge_static(root)


func _make_fence(center: Vector3, w: float, d: float, rot: float = 0.0) -> void:
	var root := Node3D.new()
	root.position = center
	root.rotation.y = rot
	add_child(root)
	var mat := TextureLib.wood(true)
	var post := Vector3(0.1, 1.4, 0.1)
	var half_w := w * 0.5
	var half_d := d * 0.5
	var step := 2.4
	var count_x := int(w / step)
	for i in range(count_x + 1):
		var x := -half_w + i * step
		if rng.randf() < 0.75:
			_deco_box_at(root, post, Vector3(x, 0.7, -half_d), mat)
			_deco_box_at(root, post, Vector3(x, 0.7, half_d), mat)
	for j in range(2):
		var z := -half_d + j * d
		_deco_box_at(root, Vector3(w, 0.08, 0.06), Vector3(0, 0.95, z), mat)
		_deco_box_at(root, Vector3(w, 0.08, 0.06), Vector3(0, 0.55, z), mat)
	_deco_box_at(root, Vector3(0.08, 1.4, d), Vector3(-half_w, 0.7, 0), mat)
	_deco_box_at(root, Vector3(0.08, 1.4, d), Vector3(half_w, 0.7, 0), mat)


func _make_tree(pos: Vector3) -> void:
	TreeFactory.make(self, rng, Vector3(pos.x, 0.0, pos.z), rng.randf_range(0.85, 1.25), 0.42, _detail != "low")
	return


func _make_bush(pos: Vector3) -> void:
	TreeFactory.make_bush(self, rng, Vector3(pos.x, 0.0, pos.z), rng.randf_range(0.8, 1.5))


func _make_bench(pos: Vector3) -> void:
	CityDetail.bench(self, Vector3(pos.x, 0.0, pos.z), rng.randf_range(0.0, TAU))


func _make_wreck(pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rng.randf_range(0, TAU)
	add_child(root)
	var burnt := rng.randf() < 0.3
	var paint: Material = TextureLib.fabric(Color(0.12, 0.11, 0.1)) if burnt else \
		TextureLib.fabric(Color(0.35, 0.12, 0.1).lerp(Color(0.2, 0.22, 0.25), rng.randf()))
	var glass_mat: Material = TextureLib.glass(true) if not burnt else CityDetail.dark_mat()
	# кузов, капот, багажник
	_deco_box_at(root, Vector3(4.3, 0.62, 1.82), Vector3(0, 0.62, 0), paint)
	_deco_box_at(root, Vector3(1.3, 0.22, 1.72), Vector3(-1.55, 0.98, 0), paint, Vector3(0, 0, -0.06))
	_deco_box_at(root, Vector3(1.1, 0.2, 1.72), Vector3(1.6, 0.97, 0), paint, Vector3(0, 0, 0.04))
	# кабина со стёклами
	_deco_box_at(root, Vector3(2.3, 0.68, 1.74), Vector3(-0.15, 1.28, 0), paint)
	_deco_box_at(root, Vector3(1.9, 0.55, 1.6), Vector3(-0.15, 1.3, 0), glass_mat)
	_deco_box_at(root, Vector3(2.4, 0.06, 1.78), Vector3(-0.15, 1.66, 0), paint)
	# двери: иногда распахнуты
	for side in [-1.0, 1.0]:
		if rng.randf() < 0.4:
			_deco_box_at(root, Vector3(1.0, 0.62, 0.06), Vector3(-0.3, 1.0, side * 0.96), paint, Vector3(0, side * rng.randf_range(0.5, 1.2), 0))
		else:
			_deco_box_at(root, Vector3(1.0, 0.6, 0.05), Vector3(-0.3, 1.0, side * 0.92), paint)
	# фары, номер, бамперы
	for side in [-1.0, 1.0]:
		_deco_box_at(root, Vector3(0.06, 0.16, 0.34), Vector3(-2.16, 0.78, side * 0.62),
			TextureLib.emissive(Color(0.7, 0.68, 0.6), 0.2) if not burnt else CityDetail.dark_mat())
	_deco_box_at(root, Vector3(4.4, 0.12, 0.16), Vector3(0, 0.42, -0.94), TextureLib.metal(true))
	_deco_box_at(root, Vector3(4.4, 0.12, 0.16), Vector3(0, 0.42, 0.94), TextureLib.metal(true))
	# колёса: часть снята
	for wx in [-1.4, 1.4]:
		for wz in [-0.85, 0.85]:
			if rng.randf() < 0.22:
				continue
			var wheel := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.34
			cyl.bottom_radius = 0.34
			cyl.height = 0.24
			cyl.radial_segments = 10
			wheel.mesh = cyl
			wheel.material_override = TextureLib.metal(true)
			wheel.position = Vector3(wx, 0.34, wz)
			wheel.rotation.z = PI * 0.5
			root.add_child(wheel)
	# осыпь стекла и обломков рядом
	for i in range(rng.randi_range(3, 8)):
		var shard := _deco_box_at(root, Vector3(rng.randf_range(0.06, 0.2), 0.02, rng.randf_range(0.06, 0.18)),
			Vector3(rng.randf_range(-3.0, 3.0), 0.03, rng.randf_range(-2.2, 2.2)),
			TextureLib.glass(true), Vector3(0, rng.randf_range(0, TAU), 0))
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	MeshBatcher.merge_static(root, 4)


func _rubble(center: Vector3, radius: float, count: int) -> void:
	var mat := TextureLib.concrete(rng.randi() % 4)
	for i in range(count):
		var size := Vector3(rng.randf_range(0.5, 2.2), rng.randf_range(0.2, 1.0), rng.randf_range(0.5, 2.2))
		var mesh := _deco_box(size, center + Vector3(rng.randf_range(-radius, radius), size.y * 0.5, rng.randf_range(-radius, radius)), mat,
			Vector3(rng.randf_range(-0.15, 0.15), rng.randf_range(0, TAU), rng.randf_range(-0.15, 0.15)))
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _make_ruin(center: Vector3, w: float, d: float, table: String) -> void:
	var root := Node3D.new()
	root.position = center
	root.rotation.y = rng.randf_range(0, TAU)
	add_child(root)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)
	var mat := TextureLib.concrete(rng.randi() % 4)
	var h := rng.randf_range(1.4, 2.8)
	_solid(body, Vector3(0, h * 0.5, -d * 0.5), Vector3(w, h, 0.4), mat)
	if rng.randf() < 0.8:
		_solid(body, Vector3(-w * 0.5, h * 0.4, 0), Vector3(0.4, h * 0.8, d), mat)
	if rng.randf() < 0.6:
		_solid(body, Vector3(w * 0.5, h * 0.35, 0), Vector3(0.4, h * 0.7, d), mat)
	for i in range(rng.randi_range(5, 11)):
		var size := Vector3(rng.randf_range(0.4, 1.6), rng.randf_range(0.2, 0.9), rng.randf_range(0.4, 1.6))
		_deco_box_at(root, size, Vector3(rng.randf_range(-w * 0.5, w * 0.5), size.y * 0.5, rng.randf_range(-d * 0.5, d * 0.5)), mat,
			Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(0, TAU), rng.randf_range(-0.2, 0.2)))
	_spawn_container(center + Vector3(rng.randf_range(-5, 5), 0, rng.randf_range(-5, 5)), table)


func _cover(center: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = center
	add_child(body)
	_solid(body, Vector3(0, 0.6, 0), Vector3(rng.randf_range(1.6, 2.6), 1.2, rng.randf_range(0.5, 1.0)), TextureLib.fabric(Color(0.42, 0.39, 0.3)))


# =====================================================================
#  Особые места Бутурлиновки
# =====================================================================

func _build_landmarks() -> void:
	_detail = "high"
	_build_victory_square()
	_build_hospital()
	_build_school()
	_build_pedcollege()
	_build_museum()
	_build_police()
	_build_market()
	_build_supermarket()
	_build_sports()
	_build_distillery()
	_build_elevator()
	_build_bus_station()
	_build_stadium()
	_build_graph_park()
	_build_white_church()
	_build_arbat()
	_build_su25()
	_build_victory_forest()
	_build_station()


func _build_victory_square() -> void:
	var base := Vector3(-200, 0, -200)
	_landmark("Площадь Воли", base, "square", false, true)

	# Спасо-Преображенский собор
	var cathedral := Vector3(-218, 0, -238)
	var root := Node3D.new()
	root.position = cathedral
	add_child(root)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)
	var brick: Material = TextureLib.brick()
	var frame: Material = TextureLib.window_frame(false)
	var h := 9.0
	var w := 22.0
	var t := 0.5

	_deco_box_at(body, Vector3(w + 3.0, 0.4, w + 3.0), Vector3(0, 0.2, 0), TextureLib.concrete(2))
	var openings := _wall_openings(w, false, 0.0, 5.5)
	openings.append(_opening(0.0, 2.4, 0.2, 3.6, "clear", true))
	_wall_with_windows(body, Vector3(0, 0, w * 0.5), Vector3(1, 0, 0), w, h, t, brick, openings, frame)
	_wall_with_windows(body, Vector3(0, 0, -w * 0.5), Vector3(1, 0, 0), w, h, t, brick, _wall_openings(w, false, 0.0, 5.5), frame)
	_wall_with_windows(body, Vector3(-w * 0.5, 0, 0), Vector3(0, 0, 1), w, h, t, brick, _wall_openings(w, false, 0.0, 5.5), frame)
	_wall_with_windows(body, Vector3(w * 0.5, 0, 0), Vector3(0, 0, 1), w, h, t, brick, _wall_openings(w, false, 0.0, 5.5), frame)
	_deco_box_at(body, Vector3(w + 0.8, 0.5, w + 0.8), Vector3(0, h + 0.25, 0), TextureLib.roof())

	# барабан и купол
	var drum := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 6.2
	cyl.bottom_radius = 6.6
	cyl.height = 4.5
	drum.mesh = cyl
	drum.material_override = TextureLib.plaster(1)
	drum.position = Vector3(0, h + 2.6, 0)
	root.add_child(drum)
	for i in range(8):
		var a := TAU * float(i) / 8.0
		_deco_box_at(root, Vector3(0.4, 3.0, 0.9), Vector3(cos(a) * 6.3, h + 2.6, sin(a) * 6.3), TextureLib.glass(false, true), Vector3(0, -a, 0))

	var dome := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 6.4
	sphere.height = 8.4
	dome.mesh = sphere
	dome.material_override = TextureLib.metal(false)
	dome.position = Vector3(0, h + 8.0, 0)
	root.add_child(dome)

	var cross := TextureLib.emissive(Color(0.95, 0.88, 0.6), 0.4)
	_deco_box_at(root, Vector3(0.18, 3.4, 0.18), Vector3(0, h + 13.4, 0), cross)
	_deco_box_at(root, Vector3(1.5, 0.18, 0.18), Vector3(0, h + 13.0, 0), cross)

	# колокольня
	_deco_box_at(body, Vector3(6.0, 17.0, 6.0), Vector3(9.0, 8.5, 9.0), brick)
	_deco_box_at(body, Vector3(6.6, 0.6, 6.6), Vector3(9.0, 17.2, 9.0), TextureLib.roof())
	var small := MeshInstance3D.new()
	var sph2 := SphereMesh.new()
	sph2.radius = 2.4
	sph2.height = 3.6
	small.mesh = sph2
	small.material_override = TextureLib.metal(false)
	small.position = Vector3(9.0, 18.6, 9.0)
	root.add_child(small)

	_rubble(cathedral + Vector3(14, 0, 8), 6.0, 4)
	_landmark("Спасо-Преображенский собор", cathedral, "church")

	# РДК «Октябрь»
	var rdk := Vector3(-256, 0, -152)
	_make_house(rdk, 44.0, 18.0, 2, "school", {"facade": "plaster", "label": "РДК «ОКТЯБРЬ»", "light": true, "loot": 4})
	var col_mat := TextureLib.plaster(0)
	for i in range(5):
		_deco_cylinder(rdk + Vector3(-12.0 + i * 6.0, 0, 9.6), 0.7, 7.5, col_mat)
	_deco_box_at(self, Vector3(34.0, 0.5, 5.0), rdk + Vector3(0, 0.25, 11.0), TextureLib.concrete(2))
	_landmark("РДК «Октябрь»", rdk, "culture")

	# Сквер Победы
	var square := Vector3(-152, 0, -266)
	var stone := TextureLib.concrete(1)
	_deco_box_at(self, Vector3(6.0, 0.6, 6.0), square + Vector3(0, 0.3, 0), stone)
	_deco_box_at(self, Vector3(1.6, 9.0, 1.6), square + Vector3(0, 5.0, 0), stone)
	var star := MeshInstance3D.new()
	var star_mesh := SphereMesh.new()
	star_mesh.radius = 1.0
	star_mesh.height = 1.2
	star.mesh = star_mesh
	star.material_override = TextureLib.emissive(Color(1.0, 0.55, 0.2), 2.4)
	star.position = square + Vector3(0, 1.2, 0)
	add_child(star)
	var flame_light := OmniLight3D.new()
	flame_light.light_color = Color(1.0, 0.55, 0.25)
	flame_light.light_energy = 1.6
	flame_light.omni_range = 12.0
	flame_light.position = square + Vector3(0, 1.6, 0)
	add_child(flame_light)
	for i in range(4):
		_make_tree(square + Vector3(-14.0 + i * 9.0, 0, 10.0))
	_make_bench(square + Vector3(6.0, 0, -6.0))
	_landmark("Сквер Победы", square, "memorial")


func _build_hospital() -> void:
	var pos := Vector3(-400, 0, -400)
	_make_house(pos, 78.0, 22.0, 4, "hospital",
		{"facade": "plaster", "label": "РАЙОННАЯ БОЛЬНИЦА", "light": true, "loot": 7})
	# красный крест на фасаде
	var red := TextureLib.fabric(Color(0.62, 0.08, 0.08))
	_deco_box_at(self, Vector3(3.6, 1.1, 0.2), pos + Vector3(0, 12.4, 11.2), red)
	_deco_box_at(self, Vector3(1.1, 3.6, 0.2), pos + Vector3(0, 12.4, 11.2), red)
	_make_wreck(pos + Vector3(-38, 0, 16))
	_make_fence(pos + Vector3(0, 0, 26), 70.0, 30.0)
	_make_tree(pos + Vector3(30, 0, 18))
	_landmark("Больница", pos, "hospital")


func _build_school() -> void:
	var pos := Vector3(0, 0, 0)
	_make_house(pos, 62.0, 20.0, 3, "school",
		{"facade": "brick", "label": "ШКОЛА № 1", "light": true, "loot": 5})
	_deco_box_at(self, Vector3(28.0, 0.1, 18.0), pos + Vector3(0, 0.06, 26.0), TextureLib.asphalt())
	# баскетбольное кольцо и флагшток
	_deco_cylinder(pos + Vector3(-10.0, 0, 30.0), 0.12, 3.4, TextureLib.metal(true))
	_deco_box_at(self, Vector3(0.1, 0.7, 1.8), pos + Vector3(-10.0, 3.2, 30.9), TextureLib.wood(true))
	_deco_cylinder(pos + Vector3(-26.0, 0, 14.0), 0.1, 8.0, TextureLib.metal(true))
	_make_fence(pos + Vector3(0, 0, 22), 60.0, 34.0)
	_landmark("Школа № 1", pos, "school")


func _build_pedcollege() -> void:
	var pos := Vector3(-400, 0, 20)
	_make_house(pos, 54.0, 20.0, 3, "school",
		{"facade": "brick", "label": "ПЕДКОЛЛЕДЖ", "loot": 4})
	_landmark("Педколледж", pos, "school")


func _build_museum() -> void:
	var pos := Vector3(-198, 0, 12)
	_make_house(pos, 26.0, 14.0, 2, "school",
		{"facade": "brick", "label": "КРАЕВЕДЧЕСКИЙ МУЗЕЙ", "loot": 3})
	_landmark("Краеведческий музей", pos, "museum")


func _build_police() -> void:
	var pos := Vector3(-200, 0, -400)
	_make_house(pos, 40.0, 16.0, 2, "police",
		{"facade": "concrete", "label": "ПОЛИЦИЯ", "light": true, "loot": 4})
	_make_wreck(pos + Vector3(24, 0, 6))
	_landmark("Отдел полиции", pos, "police")


func _build_market() -> void:
	var pos := Vector3(-400, 0, 200)
	var roof := TextureLib.roof()
	var frame := TextureLib.metal(true)
	for i in range(4):
		var stall := pos + Vector3(-36.0 + i * 24.0, 0, 0)
		_deco_box_at(self, Vector3(14.0, 0.12, 9.0), stall + Vector3(0, 2.6, 0), roof)
		for dx in [-6.4, 6.4]:
			for dz in [-3.8, 3.8]:
				_deco_cylinder(stall + Vector3(dx, 0, dz), 0.1, 2.6, frame)
		_deco_box_at(self, Vector3(11.0, 0.9, 2.2), stall + Vector3(0, 0.45, 0), TextureLib.wood(true))
		_spawn_container(stall + Vector3(0, 0, 3.4), "supermarket")
		_spawn_container(stall + Vector3(3.2, 0, -3.2), "private")
	_make_wreck(pos + Vector3(10, 0, 22))
	trader_point = Vector3(-398, 1.2, 214)
	_landmark("Рынок", pos, "market")
	safe_zones.append({"pos": pos, "radius": 48.0})


func _build_supermarket() -> void:
	var pos := Vector3(200, 0, 0)
	_make_house(pos, 44.0, 24.0, 1, "supermarket",
		{"facade": "concrete", "label": "МАГАЗИН", "light": true, "loot": 6})
	var sign_mat := TextureLib.emissive(Color(0.35, 0.75, 0.55), 1.2)
	_deco_box_at(self, Vector3(12.0, 1.6, 0.3), pos + Vector3(0, 3.4, 12.2), sign_mat)
	for i in range(3):
		var cart := pos + Vector3(-8.0 + i * 5.0, 0, 16.0)
		_deco_box_at(self, Vector3(0.9, 0.5, 0.6), cart + Vector3(0, 0.5, 0), TextureLib.metal(true))
		_deco_box_at(self, Vector3(1.1, 0.06, 0.7), cart + Vector3(0, 1.05, 0), TextureLib.metal(true))
	_landmark("Магазин", pos, "shop")


func _build_sports() -> void:
	var pos := Vector3(0, 0, 200)
	_make_house(pos, 50.0, 30.0, 2, "school",
		{"facade": "concrete", "label": "ФОК «ЗВЁЗДНЫЙ»", "light": true, "loot": 4})
	_deco_box_at(self, Vector3(26.0, 0.08, 16.0), pos + Vector3(36, 0.05, 0), TextureLib.fabric(Color(0.18, 0.32, 0.42)))
	_deco_box_at(self, Vector3(0.12, 2.0, 16.0), pos + Vector3(23.0, 1.0, 0), TextureLib.metal(true))
	_landmark("ФОК «Звёздный»", pos, "sport")


func _build_distillery() -> void:
	var pos := Vector3(600, 0, -400)
	_landmark("Ликёроводочный завод", pos, "factory", false, true)
	_make_house(pos + Vector3(0, 0, -18), 56.0, 26.0, 2, "factory",
		{"facade": "concrete", "label": "ЛИКЁРОВОДОЧНЫЙ ЗАВОД", "loot": 5})
	_make_house(pos + Vector3(-10, 0, 30), 34.0, 18.0, 1, "factory", {"facade": "concrete", "label": "СКЛАД"})
	for i in range(4):
		_deco_cylinder(pos + Vector3(26.0 + (i % 2) * 12.0, 0, 24.0 + (i / 2) * 12.0), 4.2, 11.0, TextureLib.metal(true))
	_deco_cylinder(pos + Vector3(-30.0, 0, 36.0), 1.8, 30.0, TextureLib.brick())
	_deco_box_at(self, Vector3(2.0, 1.0, 2.0), pos + Vector3(-30.0, 30.4, 36.0), TextureLib.concrete(3))
	_rubble(pos + Vector3(20, 0, -30), 14.0, 7)
	_make_fence(pos + Vector3(0, 0, 8), 90.0, 90.0)


func _build_elevator() -> void:
	var pos := Vector3(600, 0, 400)
	_landmark("Элеватор", pos, "factory", false, true)
	var silo_mat := TextureLib.metal(false)
	var tall := 26.0
	for i in range(3):
		for j in range(2):
			_deco_cylinder(pos + Vector3(-16.0 + i * 14.0, 0, -8.0 + j * 14.0), 5.6, tall, silo_mat)
	# башня и транспортёр
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	_solid(body, pos + Vector3(22.0, 16.0, 0.0), Vector3(12.0, 32.0, 12.0), TextureLib.concrete(3))
	_deco_box_at(self, Vector3(30.0, 2.0, 3.0), pos + Vector3(6.0, 30.0, 0.0), TextureLib.metal(true), Vector3(0, 0, deg_to_rad(12.0)))
	_deco_box_at(self, Vector3(34.0, 0.6, 0.6), pos + Vector3(6.0, 24.0, 1.8), TextureLib.metal(true), Vector3(0, 0, deg_to_rad(12.0)))
	_deco_box_at(self, Vector3(26.0, 0.2, 18.0), pos + Vector3(24.0, 0.1, 22.0), TextureLib.asphalt())
	_make_wreck(pos + Vector3(-34, 0, 26))
	_fire_at(pos + Vector3(-40, 0, -34), 2.4)


func _build_bus_station() -> void:
	var pos := Vector3(-600, 0, 200)
	_landmark("Автовокзал", pos, "bus", false, true)
	_make_house(pos, 34.0, 16.0, 1, "school",
		{"facade": "plaster", "label": "АВТОВОКЗАЛ", "loot": 3})
	_deco_box_at(self, Vector3(20.0, 0.12, 8.0), pos + Vector3(0, 3.2, 14.0), TextureLib.roof())
	for dx in [-8.0, 8.0]:
		_deco_cylinder(pos + Vector3(dx, 0, 14.0), 0.14, 3.2, TextureLib.metal(true))
	_make_wreck(pos + Vector3(-14, 0, 26))
	_deco_box_at(self, Vector3(0.2, 0.9, 3.4), pos + Vector3(6.0, 3.6, 8.4), TextureLib.emissive(Color(0.2, 0.45, 0.85), 0.9))


func _build_stadium() -> void:
	var pos := Vector3(400, 0, 200)
	_landmark("Стадион", pos, "stadium", false, true)
	_deco_box_at(self, Vector3(120.0, 0.1, 76.0), pos + Vector3(0, 0.06, 0), TextureLib.grass())
	_deco_box_at(self, Vector3(74.0, 0.02, 40.0), pos + Vector3(0, 0.13, 0), TextureLib.grass())
	var paint := TextureLib.window_frame(true)
	for dx in [-37.0, 37.0]:
		_deco_box_at(self, Vector3(0.2, 0.02, 40.0), pos + Vector3(dx, 0.15, 0), paint)
	_deco_box_at(self, Vector3(74.0, 0.02, 0.2), pos + Vector3(0, 0.15, -20.0), paint)
	_deco_box_at(self, Vector3(74.0, 0.02, 0.2), pos + Vector3(0, 0.15, 20.0), paint)
	# ворота
	for dz in [-20.0, 20.0]:
		for dx in [-37.5, 37.5]:
			_deco_cylinder(pos + Vector3(dx, 0, dz), 0.12, 2.4, paint)
		_deco_box_at(self, Vector3(0.12, 0.12, 7.3), pos + Vector3(-37.5, 2.3, dz), paint)
	# трибуна
	_deco_box_at(self, Vector3(9.0, 1.0, 60.0), pos + Vector3(-46.0, 0.5, 0), TextureLib.concrete(2))
	_deco_box_at(self, Vector3(9.0, 1.0, 60.0), pos + Vector3(-46.0, 1.4, 0), TextureLib.concrete(2))
	_deco_box_at(self, Vector3(9.0, 1.0, 60.0), pos + Vector3(-46.0, 2.3, 0), TextureLib.concrete(2))


func _build_graph_park() -> void:
	var pos := Vector3(-600, 0, 400)
	_landmark("Парк «Графский»", pos, "park", false, true)
	# пруд
	var pond := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(74.0, 46.0)
	pond.mesh = plane
	pond.material_override = TextureLib.water()
	pond.position = pos + Vector3(-14.0, -0.28, 14.0)
	add_child(pond)
	_deco_box_at(self, Vector3(80.0, 0.5, 52.0), pos + Vector3(-14.0, -0.5, 14.0), TextureLib.ground())
	# ротонда
	var rotunda := pos + Vector3(26.0, 0, -18.0)
	_deco_box_at(self, Vector3(13.0, 0.4, 13.0), rotunda + Vector3(0, 0.2, 0), TextureLib.concrete(1))
	var col_mat := TextureLib.plaster(0)
	for i in range(8):
		var a := TAU * float(i) / 8.0
		_deco_cylinder(rotunda + Vector3(cos(a) * 5.2, 0.4, sin(a) * 5.2), 0.36, 4.6, col_mat)
	_deco_box_at(self, Vector3(13.0, 0.5, 13.0), rotunda + Vector3(0, 5.0, 0), TextureLib.plaster(1))
	var cap := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 7.0
	sph.height = 3.4
	cap.mesh = sph
	cap.material_override = TextureLib.metal(false)
	cap.position = rotunda + Vector3(0, 5.4, 0)
	add_child(cap)
	for i in range(16):
		_make_tree(pos + Vector3(rng.randf_range(-72, 72), 0, rng.randf_range(-72, 72)))
	for i in range(14):
		_make_bush(pos + Vector3(rng.randf_range(-70, 70), 0, rng.randf_range(-70, 70)))
	for i in range(3):
		_make_bench(pos + Vector3(-30.0 + i * 24.0, 0, -30.0))
	for i in range(4):
		CityDetail.street_lamp(self, pos + Vector3(-40.0 + i * 27.0, 0, -14.0), 0.0, FlickerLamp.Mode.STEADY)
	_deco_box_at(self, Vector3(90.0, 0.08, 5.0), pos + Vector3(0, 0.04, -6.0), TextureLib.sidewalk())
	_deco_box_at(self, Vector3(5.0, 0.08, 70.0), pos + Vector3(6.0, 0.04, 10.0), TextureLib.sidewalk())


func _build_white_church() -> void:
	var pos := Vector3(252, 0, 604)
	_landmark("Церковь Покрова (Белая)", pos, "church", false, true)
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)
	var white := TextureLib.plaster(0)
	var h := 7.0
	var w := 14.0
	var openings := _wall_openings(w, false, 0.0, 5.0)
	openings.append(_opening(0.0, 2.0, 0.3, 3.2, "clear", true))
	_wall_with_windows(body, Vector3(0, 0, w * 0.5), Vector3(1, 0, 0), w, h, 0.45, white, openings, TextureLib.window_frame(false))
	_wall_with_windows(body, Vector3(0, 0, -w * 0.5), Vector3(1, 0, 0), w, h, 0.45, white, _wall_openings(w, false, 0.0, 5.0), TextureLib.window_frame(false))
	_wall_with_windows(body, Vector3(-w * 0.5, 0, 0), Vector3(0, 0, 1), w, h, 0.45, white, _wall_openings(w, false, 0.0, 5.0), TextureLib.window_frame(false))
	_wall_with_windows(body, Vector3(w * 0.5, 0, 0), Vector3(0, 0, 1), w, h, 0.45, white, _wall_openings(w, false, 0.0, 5.0), TextureLib.window_frame(false))
	_deco_box_at(body, Vector3(w + 0.6, 0.4, w + 0.6), Vector3(0, h + 0.2, 0), TextureLib.roof())
	var drum := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 3.4
	cyl.bottom_radius = 3.6
	cyl.height = 3.0
	drum.mesh = cyl
	drum.material_override = white
	drum.position = Vector3(0, h + 1.9, 0)
	root.add_child(drum)
	var dome := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 3.8
	sph.height = 5.0
	dome.mesh = sph
	dome.material_override = TextureLib.metal(false)
	dome.position = Vector3(0, h + 5.6, 0)
	root.add_child(dome)
	var cross := TextureLib.emissive(Color(0.9, 0.85, 0.6), 0.3)
	_deco_box_at(root, Vector3(0.14, 2.4, 0.14), Vector3(0, h + 8.6, 0), cross)
	_deco_box_at(root, Vector3(1.1, 0.14, 0.14), Vector3(0, h + 8.3, 0), cross)
	_make_fence(pos + Vector3(0, 0, 14), 26.0, 24.0)
	_make_tree(pos + Vector3(-12, 0, 10))


func _build_arbat() -> void:
	# пешеходный «Арбат» — переулок 9 Января
	var lamp_mat := TextureLib.metal(true)
	var glow := TextureLib.emissive(Color(0.95, 0.82, 0.5), 1.4)
	for i in range(15):
		var z := -280.0 + i * 40.0
		for side in [-1.0, 1.0]:
			var p := Vector3(100.0 + side * 11.0, 0, z + side * 6.0)
			_deco_cylinder(p, 0.09, 4.2, lamp_mat)
			_deco_box_at(self, Vector3(0.6, 0.24, 0.6), p + Vector3(0, 4.3, 0), glow)
			var lamp := OmniLight3D.new()
			lamp.light_color = Color(1.0, 0.85, 0.6)
			lamp.light_energy = 0.55
			lamp.omni_range = 9.0
			lamp.position = p + Vector3(0, 4.1, 0)
			add_child(lamp)
		if i % 2 == 0:
			_make_bench(Vector3(100.0, 0, z))
	# «одуванчики» — светящиеся шары
	for i in range(6):
		var p := Vector3(100.0 + rng.randf_range(-7, 7), 0, -260.0 + i * 90.0)
		_deco_cylinder(p, 0.06, 1.5, lamp_mat)
		var ball := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 0.42
		sph.height = 0.84
		ball.mesh = sph
		ball.material_override = TextureLib.emissive(Color(0.95, 0.9, 0.55), 1.8)
		ball.position = p + Vector3(0, 1.7, 0)
		add_child(ball)
	_landmark("«Арбат», пер. 9 Января", Vector3(100, 0, 0), "street")


func _build_su25() -> void:
	var pos := Vector3(-782, 0, 120)
	_landmark("Памятник Су-25", pos, "memorial")
	var base := TextureLib.concrete(2)
	_deco_box_at(self, Vector3(16.0, 0.5, 12.0), pos + Vector3(0, 0.25, 0), base)
	_deco_box_at(self, Vector3(10.0, 3.0, 3.0), pos + Vector3(0, 2.0, 0), base)
	# фюзеляж
	var fus := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.2
	cyl.height = 15.0
	fus.mesh = cyl
	fus.material_override = TextureLib.metal(true)
	fus.position = pos + Vector3(0, 6.0, 0)
	fus.rotation.z = PI * 0.5
	add_child(fus)
	# крылья
	_deco_box_at(self, Vector3(4.0, 0.3, 12.0), pos + Vector3(0.6, 6.0, 0), TextureLib.metal(true), Vector3(0, 0, deg_to_rad(-4)))
	_deco_box_at(self, Vector3(3.0, 0.25, 5.0), pos + Vector3(-6.6, 6.6, 0), TextureLib.metal(true))
	_deco_box_at(self, Vector3(0.3, 3.0, 4.0), pos + Vector3(-7.0, 7.6, 0), TextureLib.metal(true))
	_deco_box_at(self, Vector3(2.4, 0.5, 5.0), pos + Vector3(7.2, 6.0, 0), TextureLib.metal(true), Vector3(0, 0, deg_to_rad(-8)))


func _build_victory_forest() -> void:
	# «Лес Победы» с лыжероллерной трассой
	var base := Vector3(760, 0, -620)
	_landmark("Лес Победы", base, "park")
	for i in range(44):
		_make_tree(base + Vector3(rng.randf_range(-125, 125), 0, rng.randf_range(-125, 125)))
	for i in range(26):
		_make_bush(base + Vector3(rng.randf_range(-120, 120), 0, rng.randf_range(-120, 120)))
	for i in range(24):
		var a := TAU * float(i) / 24.0
		_deco_box_at(self, Vector3(6.0, 0.06, 3.0), base + Vector3(cos(a) * 70.0, 0.03, sin(a) * 70.0), TextureLib.asphalt(), Vector3(0, -a, 0))


func _build_station() -> void:
	var pos := Vector3(420, 0, 800)
	_landmark("Ж/д станция", pos, "station")
	# платформа
	_deco_box_at(self, Vector3(220.0, 1.1, 9.0), Vector3(430.0, 0.55, 762.0), TextureLib.concrete(2))
	# рельсы
	for z in [772.0, 783.0]:
		_deco_box_at(self, Vector3(HALF * 1.9, 0.18, 0.14), Vector3(0, 0.2, z), TextureLib.metal(true))
		for i in range(40):
			_deco_box_at(self, Vector3(1.4, 0.12, 2.8), Vector3(-760.0 + i * 40.0, 0.1, z + 5.5), TextureLib.wood(true))
	# здание вокзала
	_make_house(pos, 40.0, 16.0, 1, "school",
		{"facade": "plaster", "label": "СТАНЦИЯ БУТУРЛИНОВКА", "loot": 3})
	# водонапорная башня
	_deco_cylinder(Vector3(330, 0, 800), 1.2, 14.0, TextureLib.brick())
	_deco_cylinder(Vector3(330, 13.5, 800), 3.4, 4.0, TextureLib.wood(true))
	var cone := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.2
	cyl.bottom_radius = 3.8
	cyl.height = 2.0
	cone.mesh = cyl
	cone.material_override = TextureLib.roof()
	cone.position = Vector3(330, 18.6, 800)
	add_child(cone)
	# брошенный вагон
	var wagon := StaticBody3D.new()
	wagon.collision_layer = 1
	wagon.collision_mask = 0
	wagon.position = Vector3(560, 0, 778)
	add_child(wagon)
	_solid(wagon, Vector3(0, 1.9, 0), Vector3(20.0, 3.2, 3.2), TextureLib.metal(true))
	_solid(wagon, Vector3(0, 3.6, 0), Vector3(20.4, 0.3, 3.6), TextureLib.roof())
	for i in range(4):
		_deco_box_at(wagon, Vector3(1.2, 1.0, 0.08), Vector3(-7.0 + i * 4.6, 2.4, 1.62), TextureLib.glass(true))
	_spawn_container(wagon.position + Vector3(2.0, 0, 0.0), "ruins", "trash")


# =====================================================================
#  Дом на Дорожной: квартира, в которой начинается игра
# =====================================================================

func _build_spawn_house() -> void:
	_detail = "high"
	var center := Vector3(150, 0, 140)
	home_point = center
	_landmark("Дом на Дорожной", Vector3(150, 0, 120), "home")
	safe_zones.append({"pos": center, "radius": 26.0})

	var root := Node3D.new()
	root.position = center
	add_child(root)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)

	var w := 34.0
	var d := 13.0
	var h := WALL_H
	var t := 0.42
	var wall_mat: Material = TextureLib.plaster(2)
	var frame_mat: Material = TextureLib.window_frame(true)
	var glass_pane: Material = TextureLib.glass(false, false)

	# ---- пол квартиры с проёмом под лестницу в подвал ----
	var floor_mat: Material = TextureLib.concrete(2)
	var hole_x0 := 11.6
	var hole_x1 := 14.4
	var hole_z0 := -2.0
	var hole_z1 := 2.6
	_solid(body, Vector3((-w * 0.5 + hole_x0) * 0.5, 0.06, 0.0), Vector3(hole_x0 + w * 0.5, 0.12, d), floor_mat)
	_solid(body, Vector3((hole_x1 + w * 0.5) * 0.5, 0.06, 0.0), Vector3(w * 0.5 - hole_x1, 0.12, d), floor_mat)
	_solid(body, Vector3((hole_x0 + hole_x1) * 0.5, 0.06, (hole_z0 - d * 0.5) * 0.5), Vector3(hole_x1 - hole_x0, 0.12, hole_z0 + d * 0.5), floor_mat)
	_solid(body, Vector3((hole_x0 + hole_x1) * 0.5, 0.06, (hole_z1 + d * 0.5) * 0.5), Vector3(hole_x1 - hole_x0, 0.12, d * 0.5 - hole_z1), floor_mat)
	_solid(body, Vector3(0, h + 0.12, 0), Vector3(w + 0.4, 0.24, d + 0.4), wall_mat)

	# ---- подвал ----
	var basement := -2.7
	var basement_mat: Material = TextureLib.concrete(3)
	_solid(body, Vector3(0, basement - 0.1, 0), Vector3(w, 0.2, d), TextureLib.concrete(1))
	_solid(body, Vector3(0, basement * 0.5, -d * 0.5 + 0.2), Vector3(w, -basement, 0.4), basement_mat)
	_solid(body, Vector3(0, basement * 0.5, d * 0.5 - 0.2), Vector3(w, -basement, 0.4), basement_mat)
	_solid(body, Vector3(-w * 0.5 + 0.2, basement * 0.5, 0), Vector3(0.4, -basement, d), basement_mat)
	_solid(body, Vector3(w * 0.5 - 0.2, basement * 0.5, 0), Vector3(0.4, -basement, d), basement_mat)
	# лестница вниз: вход со стороны прихожей (юг), спуск на север
	var steps := 9
	var run := (hole_z1 - hole_z0) / float(steps)
	var step_mat: Material = TextureLib.concrete(2)
	var slope := (0.12 - basement) / (hole_z1 - hole_z0)
	for i in range(steps):
		var step_z := hole_z0 + run * (float(i) + 0.5)
		var top := 0.12 - (hole_z1 - step_z) * slope
		_deco_box_at(body, Vector3(hole_x1 - hole_x0, 0.34, run + 0.02),
			Vector3((hole_x0 + hole_x1) * 0.5, top - 0.17, step_z), step_mat)
	# наклонный коллайдер под ступенями: по нему реально ходишь вверх и вниз
	var ramp_mid := Vector3((hole_x0 + hole_x1) * 0.5, (basement + 0.12) * 0.5 - 0.15, (hole_z0 + hole_z1) * 0.5)
	var ramp_len := sqrt(pow(hole_z1 - hole_z0, 2.0) + pow(0.12 - basement, 2.0)) + 0.3
	var ramp_angle := atan2(0.12 - basement, hole_z1 - hole_z0)
	_solid_rot(body, ramp_mid, Vector3(hole_x1 - hole_x0, 0.3, ramp_len), step_mat, Vector3(-ramp_angle, 0.0, 0.0))
	# перила у лестницы
	var rail_mat: Material = TextureLib.metal(true)
	for rail_x in [hole_x0 - 0.07, hole_x1 + 0.07]:
		_solid(body, Vector3(rail_x, 0.55, (hole_z0 + hole_z1) * 0.5), Vector3(0.07, 1.1, hole_z1 - hole_z0), rail_mat)

	# ---- лампы: рабочая, умирающая, мёртвая ----
	_add_lamp(root, Vector3(-10.0, 0.0, -3.4), FlickerLamp.Mode.STEADY, Color(1.0, 0.82, 0.58), 1.15, 10.0)
	_add_lamp(root, Vector3(2.0, 0.0, 3.2), FlickerLamp.Mode.DYING, Color(1.0, 0.78, 0.5), 1.3, 9.0)
	_add_lamp(root, Vector3(13.0, 0.0, -4.4), FlickerLamp.Mode.DEAD, Color(0.86, 0.8, 0.68), 1.0, 8.0)
	_add_lamp(root, Vector3(10.5, 3.1, 0.0), FlickerLamp.Mode.DYING, Color(1.0, 0.86, 0.62), 0.9, 7.5)

	# ---- хлам в подвале ----
	var cellar_wood: Material = TextureLib.wood(true)
	_deco_box_at(root, Vector3(0.08, 1.9, 4.2), Vector3(-15.9, basement + 0.95, -2.4), cellar_wood)
	for i in range(3):
		_deco_box_at(root, Vector3(1.0, 0.07, 4.2), Vector3(-15.35, basement + 0.5 + i * 0.62, -2.4), TextureLib.wood(false))
	for i in range(6):
		var jar := MeshInstance3D.new()
		var jcyl := CylinderMesh.new()
		jcyl.top_radius = 0.09
		jcyl.bottom_radius = 0.09
		jcyl.height = 0.24
		jar.mesh = jcyl
		jar.material_override = TextureLib.glass(false, true)
		jar.position = Vector3(-15.3 + rng.randf_range(-0.15, 0.15),
			basement + 0.67 + float(i % 3) * 0.62, -3.9 + float(i / 3) * 1.4)
		root.add_child(jar)
	_deco_cylinder(center + Vector3(-11.0, basement, -4.6), 0.5, 1.7, TextureLib.metal(true))
	_deco_cylinder(center + Vector3(-8.0, basement, -4.6), 0.3, 2.6, TextureLib.metal(true))
	for i in range(4):
		_deco_box_at(root, Vector3(0.16, 0.16, 12.0), Vector3(-14.0 + i * 2.0, basement + 2.45, 0.0), TextureLib.metal(true))
	_deco_box_at(root, Vector3(0.9, 0.7, 0.7), Vector3(6.0, basement + 0.35, -4.6), cellar_wood)
	_deco_box_at(root, Vector3(0.6, 0.5, 0.5), Vector3(6.95, basement + 0.25, -4.15), cellar_wood)
	_deco_cylinder(center + Vector3(8.2, basement, 4.6), 0.18, 0.34, TextureLib.metal(false))
	_solid(body, Vector3(-4.0, basement + 0.12, 4.4), Vector3(1.9, 0.24, 0.9), TextureLib.fabric(Color(0.4, 0.38, 0.34)))
	_deco_box_at(root, Vector3(1.2, 0.02, 2.0), Vector3(0.0, basement + 0.01, 0.6), TextureLib.fabric(Color(0.18, 0.2, 0.22)))
	_spawn_container(center + Vector3(-15.0, basement, 1.6), "apartments", "shelf")
	_spawn_container(center + Vector3(-13.4, basement, 3.2), "supermarket", "crate")
	_spawn_container(center + Vector3(5.0, basement, -4.2), "private", "crate")

	# ---- окна квартиры: шесть штук, именно их надо заколотить ----
	# южный фасад (улица): подъездная дверь + окна комнаты
	var south: Array = []
	for sx2 in [-14.0, -7.0, 0.0]:
		south.append(_opening(sx2, 1.54, 0.92, 2.32, "clear"))
	south.append(_opening(12.0, 1.5, 0.0, 2.25, "", true))
	_wall_with_windows(body, Vector3(0, 0, d * 0.5), Vector3(1, 0, 0), w, h, t, wall_mat, south, frame_mat)
	for sx2 in [-14.0, -7.0, 0.0]:
		home_windows.append({"pos": center + Vector3(sx2, 1.62, d * 0.5), "normal": Vector3(0, 0, 1), "size": Vector3(1.54, 1.4, 0.5)})

	# северный фасад (двор)
	var north: Array = []
	for nx2 in [-13.0, -5.0]:
		north.append(_opening(nx2, 1.6, 0.95, 2.3, "broken"))
	_wall_with_windows(body, Vector3(0, 0, -d * 0.5), Vector3(1, 0, 0), w, h, t, wall_mat, north, frame_mat)
	for nx2 in [-13.0, -5.0]:
		home_windows.append({"pos": center + Vector3(nx2, 1.62, -d * 0.5), "normal": Vector3(0, 0, -1), "size": Vector3(1.6, 1.4, 0.5)})

	# западная стена — одно окно
	_wall_with_windows(body, Vector3(-w * 0.5, 0, 0), Vector3(0, 0, 1), d, h, t, wall_mat,
		[_opening(-2.4, 1.4, 0.95, 2.3)], frame_mat)
	home_windows.append({"pos": center + Vector3(-w * 0.5, 1.62, -2.4), "normal": Vector3(-1, 0, 0), "size": Vector3(0.5, 1.4, 1.4)})
	# восточная стена — уже заколоченное окно (поэтому в прихожей темно)
	_wall_with_windows(body, Vector3(w * 0.5, 0, 0), Vector3(0, 0, 1), d, h, t, wall_mat,
		[_opening(-3.0, 1.4, 0.95, 2.3, "boarded")], frame_mat)

	# ---- внутренние перегородки ----
	var partition: Material = TextureLib.plaster(3)
	# стена между прихожей и комнатой (x = 6), проём в комнату на z = -2.5
	_solid(body, Vector3(6.0, 1.45, -4.9), Vector3(0.2, 2.9, 3.2), partition)
	_solid(body, Vector3(6.0, 1.45, 2.5), Vector3(0.2, 2.9, 8.0), partition)
	_solid(body, Vector3(6.0, 2.6, -2.5), Vector3(0.2, 0.6, 1.7), partition)
	# стена между комнатой и кухней (z = 1.5), проём на x = -6.5
	_solid(body, Vector3(-12.3, 1.45, 1.5), Vector3(9.4, 2.9, 0.2), partition)
	_solid(body, Vector3(0.3, 1.45, 1.5), Vector3(11.4, 2.9, 0.2), partition)
	_solid(body, Vector3(-6.5, 2.6, 1.5), Vector3(1.7, 0.6, 0.2), partition)

	# ---- обои и полки ----
	var wallpaper := TextureLib.fabric(Color(0.55, 0.5, 0.42))
	_deco_box_at(root, Vector3(10.0, 2.2, 0.05), Vector3(-11.0, 1.3, -6.28), wallpaper)
	_deco_box_at(root, Vector3(0.05, 2.2, 5.0), Vector3(6.12, 1.3, -4.0), wallpaper)
	var kitchen_tile := TextureLib.fabric(Color(0.62, 0.66, 0.6))
	_deco_box_at(root, Vector3(9.0, 1.6, 0.05), Vector3(-12.0, 1.9, 6.3), kitchen_tile)

	# ---- прихожая ----
	var wood_dark: Material = TextureLib.wood(true)
	var wood_light: Material = TextureLib.wood(false)
	var fabric_grey: Material = TextureLib.fabric(Color(0.35, 0.34, 0.3))
	_solid(body, Vector3(15.6, 1.0, -5.4), Vector3(1.2, 2.0, 2.2), wood_dark)  # шкаф
	_deco_box_at(root, Vector3(1.0, 0.9, 0.06), Vector3(14.9, 1.55, -5.4), TextureLib.glass(false, true))
	_solid(body, Vector3(8.0, 0.35, 6.0), Vector3(1.6, 0.7, 0.5), wood_light)  # тумба
	_deco_box_at(root, Vector3(0.6, 0.9, 0.04), Vector3(11.4, 1.6, 6.3), TextureLib.glass(false, true))  # зеркало
	_deco_box_at(root, Vector3(0.5, 0.5, 0.5), Vector3(13.0, 1.55, 5.9), TextureLib.fabric(Color(0.5, 0.15, 0.14)))  # куртка на крючке
	_deco_box_at(root, Vector3(2.0, 0.02, 3.0), Vector3(8.4, 0.14, 0.0), TextureLib.fabric(Color(0.32, 0.3, 0.28)))  # коврик
	_spawn_container(Vector3(150 + 13.0, 0, 140 - 6.0), "apartments", "locker")

	# ---- дальняя комната: та самая, где просыпается игрок ----
	_build_home_bedroom(root, body)

	# ---- холл: стол, лежанка собаки, шкаф, полка, телевизор ----
	_solid(body, Vector3(-5.0, 0.38, -3.0), Vector3(2.6, 0.76, 1.4), wood_light)  # стол
	for p in [Vector3(-6.6, 0, -4.4), Vector3(-3.4, 0, -4.4), Vector3(-6.6, 0, -1.7), Vector3(-3.4, 0, -1.7)]:
		_solid(body, p + Vector3(0, 0.22, 0), Vector3(0.5, 0.44, 0.5), wood_dark)
	_deco_box_at(root, Vector3(9.0, 0.02, 6.0), Vector3(-6.0, 0.13, -3.2), TextureLib.fabric(Color(0.4, 0.24, 0.22)))  # ковёр
	_solid(body, Vector3(1.0, 0.25, -5.3), Vector3(2.0, 0.5, 0.9), wood_light)  # лежанка
	_deco_box_at(root, Vector3(1.6, 0.28, 0.6), Vector3(1.0, 0.63, -5.3), TextureLib.fabric(Color(0.55, 0.5, 0.45)))
	_solid(body, Vector3(3.4, 1.0, -5.6), Vector3(0.9, 2.0, 1.6), wood_dark)  # шкаф
	# шторы на окне холла
	for side in [-1.0, 1.0]:
		_deco_box_at(root, Vector3(0.5, 1.8, 0.08), Vector3(-5.0 + side * 1.3, 1.5, -6.16), TextureLib.fabric(Color(0.62, 0.58, 0.5)))
	_deco_box_at(root, Vector3(3.0, 0.06, 0.1), Vector3(-5.0, 2.5, -6.16), TextureLib.metal(true))
	# у двери комнаты: красный чемодан и пластиковая этажерка с вещами
	_deco_box_at(root, Vector3(0.42, 0.62, 0.24), Vector3(-9.5, 0.43, -1.5),
		TextureLib.fabric(Color(0.72, 0.14, 0.12)), Vector3(0, 0.2, 0.06))
	_deco_box_at(root, Vector3(0.16, 0.05, 0.04), Vector3(-9.5, 0.78, -1.5), CityDetail.dark_mat())
	for i in range(4):
		_deco_box_at(root, Vector3(0.52, 0.24, 0.4), Vector3(-9.2, 0.2 + float(i) * 0.26, -0.95),
			TextureLib.fabric(Color(0.92, 0.92, 0.9)))
	_deco_box_at(root, Vector3(0.44, 0.16, 0.32), Vector3(-9.2, 1.2, -0.95), TextureLib.fabric(Color(0.24, 0.23, 0.25)))
	# полка в холле и свет
	_spawn_container(Vector3(150 - 8.6, 0, 140 - 3.0), "apartments", "shelf")
	var note_light := OmniLight3D.new()
	note_light.light_color = Color(1.0, 0.86, 0.62)
	note_light.light_energy = 0.9
	note_light.omni_range = 9.0
	note_light.shadow_enabled = true
	note_light.position = Vector3(148.0, 2.5, 136.0)
	root.add_child(note_light)

	# ---- кухня ----
	_solid(body, Vector3(-15.4, 0.45, 4.6), Vector3(2.2, 0.9, 0.7), TextureLib.concrete(2))  # плита
	_deco_box_at(root, Vector3(2.0, 0.06, 0.5), Vector3(-15.4, 0.93, 4.6), TextureLib.metal(true))
	_solid(body, Vector3(-12.4, 0.9, 5.7), Vector3(1.0, 1.8, 0.9), TextureLib.metal(false))  # холодильник
	_solid(body, Vector3(-9.0, 0.4, 4.4), Vector3(2.0, 0.8, 1.1), wood_light)  # стол
	for p in [Vector3(-10.4, 0, 3.4), Vector3(-7.6, 0, 3.4)]:
		_solid(body, p + Vector3(0, 0.22, 0), Vector3(0.45, 0.44, 0.45), wood_dark)
	_solid(body, Vector3(-4.0, 0.45, 5.8), Vector3(2.4, 0.9, 0.8), TextureLib.concrete(1))  # мойка
	_deco_box_at(root, Vector3(2.2, 0.14, 0.6), Vector3(-4.0, 0.92, 5.8), TextureLib.metal(false))
	_solid(body, Vector3(-0.6, 1.0, 5.9), Vector3(1.4, 2.0, 0.6), wood_light)  # шкаф
	for i in range(3):
		_deco_box_at(root, Vector3(1.2, 0.05, 0.5), Vector3(-0.6, 0.6 + i * 0.55, 5.9), wood_dark)
	_spawn_container(Vector3(150 - 7.0, 0, 140 + 5.9), "apartments", "shelf")
	var kitchen_light := OmniLight3D.new()
	kitchen_light.light_color = Color(1.0, 0.9, 0.7)
	kitchen_light.light_energy = 0.7
	kitchen_light.omni_range = 7.5
	kitchen_light.shadow_enabled = true
	kitchen_light.position = Vector3(150.0 - 9.0, 2.6, 140.0 + 4.0)
	root.add_child(kitchen_light)

	# ---- верхние этажи ----
	for f in range(1, 5):
		var y := h + (f - 1) * 3.0
		_deco_box_at(root, Vector3(w, 3.0, d), Vector3(0, y + 1.5, 0), wall_mat)
		_facade_windows(root, w, d, y + 1.6, frame_mat, "panel")
		for i in range(2):
			_deco_box_at(root, Vector3(4.0, 0.12, 1.3), Vector3(-10.0 + i * 12.0, y + 0.5, d * 0.5 + 0.8), TextureLib.concrete(2))
			_deco_box_at(root, Vector3(4.0, 0.8, 0.08), Vector3(-10.0 + i * 12.0, y + 0.9, d * 0.5 + 1.4), TextureLib.metal(true))
	_deco_box_at(root, Vector3(w + 0.7, 0.5, d + 0.7), Vector3(0, h + 12.3, 0), TextureLib.roof())

	# козырёк над подъездом, скамейка, мусорный бак, дорожка
	_deco_box_at(root, Vector3(5.0, 0.18, 2.4), Vector3(12.0, 2.7, d * 0.5 + 1.2), TextureLib.concrete(2))
	_make_bench(center + Vector3(4.0, 0, 9.5))
	_spawn_container(center + Vector3(19.0, 0, 10.0), "ruins", "trash")
	_deco_box_at(self, Vector3(3.0, 0.06, 22.0), center + Vector3(12.0, 0.03, 16.0), TextureLib.sidewalk())
	_make_tree(center + Vector3(-12, 0, 12))
	_make_tree(center + Vector3(24, 0, -6))

	# ---- сюжет: записка на холодильнике, инструмент в подвале, окна ----
	_quest_note(root, Vector3(-12.4, 1.46, 5.19))
	_quest_supply(root, Vector3(-14.4, basement + 0.45, 2.4), "boards", 1, "home_boards", "boards")
	_quest_supply(root, Vector3(6.0, basement + 0.8, -4.5), "hammer", 1, "home_hammer", "hammer")
	_quest_supply(root, Vector3(6.8, basement + 0.62, -4.15), "nails", 12, "home_nails", "nails")
	for win_def in home_windows:
		var wn: Vector3 = win_def["normal"]
		var ws: Vector3 = win_def["size"]
		var wpos: Vector3 = win_def["pos"]
		_quest_window(root, wpos - center, wn, ws)

	# адрес на доме и в квартире
	_wall_sign(root, "ДОРОЖНАЯ, 35  ·  КВ. 2", Vector3(12.0, 2.98, d * 0.5 + 0.62), 0.0, 0.011,
		Color(0.92, 0.9, 0.82))
	_wall_sign(root, "КВ. 2", Vector3(10.4, 1.95, d * 0.5 - 0.24), PI, 0.008, Color(0.85, 0.83, 0.76))

	# ---- свет и детали квартиры ----
	_floor_rects.append(Rect2(center.x - w * 0.5, center.z - d * 0.5, w, d))
	InteriorFactory.ceiling_lamp(root, Vector3(-9.0, 2.9, 4.3), 0.8, Color(1.0, 0.92, 0.74))
	InteriorFactory.ceiling_lamp(root, Vector3(9.5, 2.9, 0.0), 0.6, Color(1.0, 0.84, 0.6))
	InteriorFactory.ceiling_lamp(root, Vector3(-2.0, 2.9, -2.6), 0.85)
	InteriorFactory.radiator(root, Vector3(-8.4, 0.12, -6.0), true)
	InteriorFactory.radiator(root, Vector3(-2.0, 0.12, -6.0), true)
	InteriorFactory.radiator(root, Vector3(-13.0, 0.12, 6.05), true)
	InteriorFactory.picture(root, Vector3(-12.0, 1.8, -6.12), true, rng)
	InteriorFactory.picture(root, Vector3(-4.2, 1.72, -6.12), true, rng)
	InteriorFactory.plant(root, Vector3(4.3, 0.12, -5.5), rng)
	InteriorFactory.plant(root, Vector3(-16.4, 0.12, 6.0), rng)
	# телевизор на тумбе у перегородки
	InteriorFactory.solid(root, body, Vector3(5.55, 0.36, -3.2), Vector3(0.5, 0.5, 1.5), TextureLib.wood(false))
	_deco_box_at(root, Vector3(0.14, 0.82, 1.15), Vector3(5.5, 1.03, -3.2), CityDetail.dark_mat())
	_deco_box_at(root, Vector3(0.03, 0.68, 0.98), Vector3(5.4, 1.03, -3.2), TextureLib.glass(true, true))

	MeshBatcher.merge_static(root)
	# игрок просыпается на диване в дальней комнате квартиры
	spawn_point = center + Vector3(-11.16, 0.9, -4.35)
	home_point = center
	_landmark("Дорожная, 35 — квартира 2", center, "home")


# =====================================================================
#  Дальняя комната игрока (Дорожная, 35 · кв. 2) — по фотографиям:
#  стол с надстройкой у западной стены, диван-кровать у восточной,
#  белый комод с ноутбуком, шторы, коврик, сушилка, круглая люстра.
# =====================================================================

func _build_home_bedroom(root: Node3D, body: StaticBody3D) -> void:
	var by := 0.125                       # уровень ламината
	var partition: Material = TextureLib.plaster(3)
	var wood_warm: Material = TextureLib.wood(false)
	var wood_dark: Material = TextureLib.wood(true)
	var laminate: Material = TextureLib.wood_floor()
	var plastic: Material = TextureLib.fabric(Color(0.93, 0.93, 0.91))
	var sofa_orange: Material = TextureLib.fabric(Color(0.74, 0.34, 0.1))
	var sofa_yellow: Material = TextureLib.fabric(Color(0.87, 0.63, 0.13))
	var plaid: Material = TextureLib.fabric(Color(0.44, 0.18, 0.38))
	var linen: Material = TextureLib.fabric(Color(0.9, 0.87, 0.8))
	var curtain_mat: Material = TextureLib.fabric(Color(0.79, 0.71, 0.58))
	var curtain_fold: Material = TextureLib.fabric(Color(0.72, 0.64, 0.51))
	var grey_mat: Material = TextureLib.fabric(Color(0.55, 0.55, 0.53))
	var pink_mat: Material = TextureLib.fabric(Color(0.93, 0.65, 0.68))
	var dark_mat: Material = CityDetail.dark_mat()
	var blue_mat: Material = TextureLib.fabric(Color(0.2, 0.33, 0.62))

	# ---- ламинат поверх бетонного пола ----
	_deco_box_at(root, Vector3(6.15, 0.02, 5.6), Vector3(-13.72, 0.115, -3.48), laminate)

	# ---- перегородки: восточная с дверным проёмом, южная с нишей ----
	_solid(body, Vector3(-10.6, 1.55, -4.445), Vector3(0.16, 3.1, 3.69), partition)
	_solid(body, Vector3(-10.6, 1.55, -1.06), Vector3(0.16, 3.1, 0.76), partition)
	_solid(body, Vector3(-10.6, 2.7, -2.02), Vector3(0.16, 0.8, 1.16), partition)
	_solid(body, Vector3(-16.645, 1.55, -0.6), Vector3(0.29, 3.1, 0.16), partition)
	_solid(body, Vector3(-12.99, 1.55, -0.6), Vector3(4.62, 3.1, 0.16), partition)
	_solid(body, Vector3(-15.9, 2.6, -0.6), Vector3(1.2, 1.0, 0.16), partition)
	# ниша второй двери: задняя стенка и полотенце вместо двери
	_solid(body, Vector3(-15.9, 1.1, -0.3), Vector3(1.3, 2.2, 0.12), partition)
	_deco_box_at(root, Vector3(1.05, 1.9, 0.05), Vector3(-15.9, 1.15, -0.42), pink_mat)

	# ---- проём в холл: карниз и серая штора сдвинута в сторону ----
	_deco_box_at(root, Vector3(0.06, 0.05, 1.35), Vector3(-10.6, 2.36, -2.02), TextureLib.metal(true))
	_deco_box_at(root, Vector3(0.09, 2.0, 0.5), Vector3(-10.6, 1.15, -2.42), grey_mat)
	for i in range(3):
		_deco_box_at(root, Vector3(0.11, 2.0, 0.05), Vector3(-10.6, 1.15, -2.62 + float(i) * 0.18),
			TextureLib.fabric(Color(0.48, 0.48, 0.46)))

	# ---- диван-кровать у восточной стены: здесь игрок просыпается ----
	var sofa_x := -11.16
	var sofa_z := -4.25
	_solid(body, Vector3(sofa_x, by + 0.21, sofa_z), Vector3(0.82, 0.42, 2.3), sofa_orange)
	_deco_box_at(root, Vector3(0.18, 0.62, 2.3), Vector3(-10.82, by + 0.72, sofa_z), sofa_yellow)
	_deco_box_at(root, Vector3(0.82, 0.34, 0.2), Vector3(sofa_x, by + 0.62, sofa_z - 1.15), sofa_orange)
	_deco_box_at(root, Vector3(0.82, 0.34, 0.2), Vector3(sofa_x, by + 0.62, sofa_z + 1.15), sofa_orange)
	_deco_box_at(root, Vector3(0.74, 0.17, 1.02), Vector3(sofa_x, by + 0.5, sofa_z - 0.55), plaid)
	_deco_box_at(root, Vector3(0.74, 0.17, 1.02), Vector3(sofa_x, by + 0.5, sofa_z + 0.55), plaid)
	# подушка в изголовье и сложенное одеяло
	_deco_box_at(root, Vector3(0.4, 0.34, 0.26), Vector3(sofa_x - 0.06, by + 0.72, sofa_z - 0.98), linen,
		Vector3(0.12, 0.18, 0.06))
	_deco_box_at(root, Vector3(0.62, 0.16, 0.52), Vector3(sofa_x - 0.02, by + 0.6, sofa_z + 0.94), linen,
		Vector3(0.0, 0.06, 0.0))
	_deco_box_at(root, Vector3(0.5, 0.05, 0.4), Vector3(sofa_x + 0.04, by + 0.62, sofa_z - 0.1), plaid,
		Vector3(0.0, 0.3, 0.0))

	# ---- белый комод с ноутбуком у южной стены ----
	_spawn_container(Vector3(150.0 - 12.45, 0.0, 140.0 - 0.98), "apartments", "cabinet")
	for i in range(5):
		_deco_box_at(root, Vector3(1.04, 0.2, 0.03), Vector3(-12.45, 0.22 + float(i) * 0.26, -0.76), plastic)
		_deco_box_at(root, Vector3(0.34, 0.025, 0.035), Vector3(-12.45, 0.22 + float(i) * 0.26, -0.745),
			TextureLib.metal(false))
	# розетка и провода к ноутбуку
	_deco_box_at(root, Vector3(0.26, 0.09, 0.05), Vector3(-11.55, 1.32, -0.705), plastic)
	for i in range(3):
		_deco_box_at(root, Vector3(0.018, 0.85 - float(i) * 0.16, 0.018),
			Vector3(-11.62 + float(i) * 0.09, 0.9 - float(i) * 0.12, -0.7), dark_mat, Vector3(0.1, 0, 0.05))

	# ---- ноутбук на комоде: клик — последние сообщения мамы ----
	var laptop := _home_prop(root, "laptop", Vector3(-12.45, 1.53, -0.98),
		{"flag": "home_laptop", "size": Vector3(0.5, 0.3, 0.36)})
	var lap_visual := Node3D.new()
	lap_visual.name = "Visual"
	laptop.add_child(lap_visual)
	_deco_box_at(lap_visual, Vector3(0.36, 0.022, 0.26), Vector3(0.0, 0.011, 0.0), dark_mat)
	_deco_box_at(lap_visual, Vector3(0.3, 0.008, 0.19), Vector3(0.0, 0.026, 0.01), TextureLib.fabric(Color(0.16, 0.17, 0.2)))
	var lid := Node3D.new()
	lid.name = "Lid"
	lid.position = Vector3(0.0, 0.02, -0.125)
	lid.rotation.x = -0.42
	lap_visual.add_child(lid)
	_deco_box_at(lid, Vector3(0.36, 0.24, 0.018), Vector3(0.0, 0.12, 0.0), dark_mat)
	var screen := _deco_box_at(lid, Vector3(0.3, 0.19, 0.008), Vector3(0.0, 0.12, 0.013),
		TextureLib.emissive(Color(0.45, 0.62, 0.9), 0.6))
	laptop.screen = screen
	# мышь рядом
	_deco_box_at(root, Vector3(0.06, 0.03, 0.1), Vector3(-11.95, 1.55, -1.12), dark_mat)
	_deco_box_at(root, Vector3(0.02, 0.02, 0.02), Vector3(-11.95, 1.575, -1.12), TextureLib.fabric(Color(0.75, 0.2, 0.2)))

	# ---- стол с надстройкой у западной стены ----
	_solid(body, Vector3(-16.43, by + 0.62, -4.78), Vector3(0.72, 0.05, 2.55), wood_warm)
	_deco_box_at(root, Vector3(0.66, 0.62, 0.05), Vector3(-16.43, by + 0.31, -6.02), wood_dark)
	_deco_box_at(root, Vector3(0.66, 0.62, 0.05), Vector3(-16.43, by + 0.31, -3.54), wood_dark)
	_deco_box_at(root, Vector3(0.5, 0.6, 0.05), Vector3(-16.5, by + 0.31, -4.78), wood_dark)
	# надстройка-полка и правая полочка под машинки
	_deco_box_at(root, Vector3(0.52, 0.045, 2.5), Vector3(-16.5, by + 1.4, -4.78), wood_warm)
	_deco_box_at(root, Vector3(0.04, 0.34, 0.04), Vector3(-16.28, by + 1.21, -5.95), wood_dark)
	_deco_box_at(root, Vector3(0.04, 0.34, 0.04), Vector3(-16.28, by + 1.21, -3.6), wood_dark)
	_deco_box_at(root, Vector3(0.44, 0.04, 0.9), Vector3(-16.52, by + 1.06, -3.2), wood_warm)
	_deco_box_at(root, Vector3(0.04, 0.3, 0.04), Vector3(-16.32, by + 0.9, -3.6), wood_dark)

	# ---- табурет перед столом ----
	_solid(body, Vector3(-15.62, by + 0.22, -4.62), Vector3(0.36, 0.06, 0.34), wood_warm)
	for sxy in [Vector3(-15.78, 0, -4.76), Vector3(-15.46, 0, -4.76), Vector3(-15.78, 0, -4.48), Vector3(-15.46, 0, -4.48)]:
		_deco_box_at(root, Vector3(0.05, 0.42, 0.05), sxy + Vector3(0, by + 0.21, 0), wood_dark)

	# ---- на столе: принтер, ноутбук, клавиатура, мышь, наушники, книги ----
	_deco_box_at(root, Vector3(0.44, 0.26, 0.34), Vector3(-16.42, by + 0.78, -3.88), dark_mat)
	_deco_box_at(root, Vector3(0.3, 0.02, 0.22), Vector3(-16.42, by + 0.92, -3.9), plastic)
	_deco_box_at(root, Vector3(0.26, 0.01, 0.2), Vector3(-16.42, by + 0.935, -3.9), TextureLib.fabric(Color(0.95, 0.95, 0.94)))
	for i in range(2):
		_deco_box_at(root, Vector3(0.05, 0.05, 0.05), Vector3(-16.3 + float(i) * 0.1, by + 0.75, -3.75),
			TextureLib.fabric(Color(0.8, 0.3, 0.35)))
	_deco_box_at(root, Vector3(0.34, 0.03, 0.24), Vector3(-16.36, by + 0.66, -5.28), dark_mat)
	_deco_box_at(root, Vector3(0.3, 0.02, 0.2), Vector3(-16.36, by + 0.68, -5.28), TextureLib.fabric(Color(0.2, 0.21, 0.24)))
	for i in range(3):
		_deco_box_at(root, Vector3(0.05, 0.02, 0.05), Vector3(-16.3 + float(i % 2) * 0.09, by + 0.695, -5.34 + float(i / 2) * 0.09),
			TextureLib.fabric(Color(0.85, 0.4, 0.55)))
	_deco_box_at(root, Vector3(0.14, 0.025, 0.4), Vector3(-16.16, by + 0.675, -4.3), dark_mat)
	for i in range(6):
		_deco_box_at(root, Vector3(0.1, 0.012, 0.03), Vector3(-16.16, by + 0.69, -4.44 + float(i) * 0.056),
			TextureLib.fabric(Color(0.3, 0.3, 0.33)))
	_deco_box_at(root, Vector3(0.22, 0.006, 0.26), Vector3(-16.24, by + 0.652, -3.86),
		TextureLib.fabric(Color(0.55, 0.16, 0.1)))
	_deco_box_at(root, Vector3(0.07, 0.03, 0.1), Vector3(-16.24, by + 0.66, -3.9), dark_mat)
	# наушники
	_deco_box_at(root, Vector3(0.16, 0.03, 0.03), Vector3(-16.2, by + 0.68, -3.5), dark_mat)
	for side in [-1.0, 1.0]:
		var cup := MeshInstance3D.new()
		var cup_mesh := CylinderMesh.new()
		cup_mesh.top_radius = 0.05
		cup_mesh.bottom_radius = 0.05
		cup_mesh.height = 0.05
		cup_mesh.radial_segments = 8
		cup.mesh = cup_mesh
		cup.material_override = dark_mat
		cup.position = Vector3(-16.2 + side * 0.09, by + 0.665, -3.5)
		cup.rotation.z = PI * 0.5
		root.add_child(cup)
	# книги и зелёный блокнот
	var book_colors: Array = [Color(0.35, 0.42, 0.55), Color(0.6, 0.3, 0.28), Color(0.45, 0.45, 0.42), Color(0.66, 0.58, 0.42)]
	for i in range(4):
		var col: Color = book_colors[i]
		_deco_box_at(root, Vector3(0.24, 0.05, 0.32), Vector3(-16.5, by + 0.67 + float(i) * 0.048, -5.72),
			TextureLib.fabric(col), Vector3(0.0, 0.04 * float(i), 0.0))
	_deco_box_at(root, Vector3(0.22, 0.03, 0.3), Vector3(-16.5, by + 0.88, -5.72),
		TextureLib.fabric(Color(0.42, 0.66, 0.36)), Vector3(0.0, 0.12, 0.0))
	# тюбик крема и фигурки на полке
	_deco_cylinder_at(root, Vector3(-16.55, by + 1.42, -3.95), 0.032, 0.16, plastic)
	for i in range(2):
		_deco_box_at(root, Vector3(0.07, 0.11, 0.07), Vector3(-16.5 + float(i) * 0.11, by + 1.48, -3.62), plastic)
		_deco_box_at(root, Vector3(0.05, 0.05, 0.02), Vector3(-16.5 + float(i) * 0.11, by + 1.52, -3.66), dark_mat)
	# плашка с синей подсветкой
	_deco_box_at(root, Vector3(0.16, 0.05, 0.2), Vector3(-16.42, by + 1.44, -4.2),
		TextureLib.emissive(Color(0.35, 0.55, 1.0), 0.5))
	var plaque_light := OmniLight3D.new()
	plaque_light.light_color = Color(0.45, 0.62, 1.0)
	plaque_light.light_energy = 0.5
	plaque_light.omni_range = 1.8
	plaque_light.position = Vector3(-16.3, by + 1.44, -4.2)
	root.add_child(plaque_light)
	# геймпад
	_deco_box_at(root, Vector3(0.06, 0.04, 0.16), Vector3(-16.38, by + 1.43, -4.55), dark_mat)
	# машинки на правой полочке
	var car_colors: Array = [Color(0.7, 0.15, 0.12), Color(0.25, 0.4, 0.6), Color(0.85, 0.85, 0.82), Color(0.3, 0.36, 0.24)]
	for i in range(4):
		var car_col: Color = car_colors[i]
		_deco_box_at(root, Vector3(0.1, 0.05, 0.05), Vector3(-16.5, by + 1.11, -3.5 + float(i) * 0.16),
			TextureLib.fabric(car_col))
	# голова жирафа и корабль-панда на полке
	_deco_box_at(root, Vector3(0.19, 0.22, 0.17), Vector3(-16.46, by + 1.55, -4.72),
		TextureLib.fabric(Color(0.79, 0.6, 0.42)))
	_deco_box_at(root, Vector3(0.14, 0.1, 0.12), Vector3(-16.32, by + 1.48, -4.72),
		TextureLib.fabric(Color(0.93, 0.88, 0.74)))
	for side2 in [-1.0, 1.0]:
		_deco_box_at(root, Vector3(0.03, 0.06, 0.05), Vector3(-16.46, by + 1.68, -4.72 + side2 * 0.1),
			TextureLib.fabric(Color(0.72, 0.52, 0.36)))

	# ---- корабль «Панда» на полке: памятный предмет ----
	var ship := _home_prop(root, "keepsake", Vector3(-16.45, by + 1.47, -5.42),
		{"flag": "home_ship", "item": "ship_model", "size": Vector3(0.55, 0.75, 0.6)})
	var ship_visual := Node3D.new()
	ship_visual.name = "Visual"
	ship.add_child(ship_visual)
	_deco_box_at(ship_visual, Vector3(0.16, 0.11, 0.56), Vector3(0.0, 0.05, 0.0), wood_warm)
	_deco_box_at(ship_visual, Vector3(0.1, 0.06, 0.44), Vector3(0.0, 0.12, 0.0), wood_dark)
	for i in range(3):
		_deco_cylinder_at(ship_visual, Vector3(0.0, 0.14, -0.18 + float(i) * 0.18), 0.008, 0.34, wood_dark)
		_deco_box_at(ship_visual, Vector3(0.015, 0.2, 0.19), Vector3(0.0, 0.29, -0.18 + float(i) * 0.18),
			TextureLib.fabric(Color(0.93, 0.91, 0.85)))

	# ---- коврик в центре ----
	_deco_box_at(root, Vector3(2.0, 0.012, 1.45), Vector3(-13.95, by + 0.006, -3.15),
		TextureLib.fabric(Color(0.52, 0.48, 0.42)))
	for i in range(4):
		_deco_box_at(root, Vector3(2.0, 0.014, 0.12), Vector3(-13.95, by + 0.008, -3.72 + float(i) * 0.38),
			TextureLib.fabric(Color(0.6, 0.56, 0.5)))

	# ---- шторы на обоих окнах: клик — открыть/закрыть ----
	_home_curtains(root, Vector3(-13.0, by + 1.05, -6.16), 0.0, curtain_mat, curtain_fold)
	_home_curtains(root, Vector3(-16.6, by + 1.05, -2.4), PI * 0.5, curtain_mat, curtain_fold)
	InteriorFactory.radiator(root, Vector3(-13.0, by, -6.2), true)
	InteriorFactory.radiator(root, Vector3(-16.66, by, -2.4), false)

	# ---- круглая люстра: клик — включить/выключить ----
	var lamp := _home_prop(root, "lamp", Vector3(-13.6, 2.92, -3.4),
		{"flag": "home_lamp_off", "size": Vector3(0.8, 0.3, 0.8)})
	var lamp_visual := Node3D.new()
	lamp_visual.name = "Visual"
	lamp.add_child(lamp_visual)
	var disc := MeshInstance3D.new()
	var disc_mesh := CylinderMesh.new()
	disc_mesh.top_radius = 0.34
	disc_mesh.bottom_radius = 0.34
	disc_mesh.height = 0.1
	disc_mesh.radial_segments = 16
	disc.mesh = disc_mesh
	var disc_mat := StandardMaterial3D.new()
	disc_mat.albedo_color = Color(0.97, 0.96, 0.93)
	disc_mat.emission_enabled = true
	disc_mat.emission = Color(1.0, 0.95, 0.85)
	disc_mat.emission_energy_multiplier = 1.1
	disc.material_override = disc_mat
	lamp_visual.add_child(disc)
	lamp.shade = disc
	var lamp_light := OmniLight3D.new()
	lamp_light.light_color = Color(1.0, 0.93, 0.82)
	lamp_light.light_energy = 1.15
	lamp_light.omni_range = 7.5
	lamp_light.omni_attenuation = 1.2
	lamp_light.shadow_enabled = true
	lamp_light.position = Vector3(-13.6, 2.6, -3.4)
	root.add_child(lamp_light)
	lamp.light = lamp_light

	# ---- настольная лампа у стола ----
	var desk_light := OmniLight3D.new()
	desk_light.light_color = Color(1.0, 0.86, 0.66)
	desk_light.light_energy = 0.45
	desk_light.omni_range = 2.6
	desk_light.position = Vector3(-16.3, by + 1.05, -6.0)
	root.add_child(desk_light)
	_deco_cylinder_at(root, Vector3(-16.62, by + 0.65, -6.02), 0.06, 0.03, dark_mat)
	_deco_box_at(root, Vector3(0.03, 0.34, 0.03), Vector3(-16.62, by + 0.8, -6.0), dark_mat, Vector3(0.2, 0, 0))
	_deco_box_at(root, Vector3(0.14, 0.1, 0.14), Vector3(-16.5, by + 0.96, -5.86), dark_mat, Vector3(0.0, 0.8, 0.3))

	# ---- чёрно-белый постер на стене у двери ----
	_deco_box_at(root, Vector3(0.58, 0.74, 0.03), Vector3(-14.35, 1.86, -0.68), dark_mat)
	_deco_box_at(root, Vector3(0.46, 0.62, 0.015), Vector3(-14.35, 1.86, -0.665),
		TextureLib.fabric(Color(0.16, 0.16, 0.17)))
	_deco_box_at(root, Vector3(0.16, 0.34, 0.008), Vector3(-14.4, 1.84, -0.657),
		TextureLib.fabric(Color(0.72, 0.71, 0.68)))
	_deco_box_at(root, Vector3(0.09, 0.09, 0.008), Vector3(-14.4, 2.06, -0.655),
		TextureLib.fabric(Color(0.78, 0.77, 0.74)))

	# ---- сушилка с бельём, таз с одеялом, зеркало, колонка, коробка ----
	_deco_box_at(root, Vector3(1.1, 0.02, 0.06), Vector3(-15.95, by + 0.95, -1.72), plastic, Vector3(0, 0.22, 0))
	_deco_box_at(root, Vector3(1.1, 0.02, 0.06), Vector3(-15.95, by + 0.82, -1.72), plastic, Vector3(0, 0.22, 0))
	for side3 in [-1.0, 1.0]:
		_deco_box_at(root, Vector3(0.04, 0.92, 0.04), Vector3(-15.95 + side3 * 0.5, by + 0.46, -1.95), plastic,
			Vector3(0.22, 0, 0))
		_deco_box_at(root, Vector3(0.04, 0.92, 0.04), Vector3(-15.95 + side3 * 0.5, by + 0.46, -1.5), plastic,
			Vector3(-0.22, 0, 0))
	var laundry_colors: Array = [Color(0.85, 0.72, 0.18), Color(0.2, 0.42, 0.3), Color(0.78, 0.28, 0.4), Color(0.85, 0.83, 0.78)]
	for i in range(4):
		var lcol: Color = laundry_colors[i]
		_deco_box_at(root, Vector3(0.26, 0.42, 0.02), Vector3(-16.3 + float(i) * 0.26, by + 0.72, -1.73),
			TextureLib.fabric(lcol), Vector3(0, 0.22, 0))
	# таз с пуховым одеялом
	_deco_cylinder_at(root, Vector3(-14.95, by, -1.18), 0.3, 0.24, pink_mat)
	_deco_box_at(root, Vector3(0.46, 0.16, 0.46), Vector3(-14.95, by + 0.26, -1.18), linen, Vector3(0, 0.4, 0))
	# зеркало у окна
	_deco_box_at(root, Vector3(0.04, 1.7, 0.52), Vector3(-16.72, 1.15, -0.98), TextureLib.glass(false, true))
	_deco_box_at(root, Vector3(0.03, 1.82, 0.62), Vector3(-16.75, 1.15, -0.98), TextureLib.metal(true))
	# чёрная колонка и коробка от корабля на полу
	_deco_box_at(root, Vector3(0.34, 0.4, 0.26), Vector3(-16.35, by + 0.2, -3.3), dark_mat)
	_deco_box_at(root, Vector3(0.5, 0.05, 0.36), Vector3(-16.0, by + 0.03, -2.55), blue_mat, Vector3(0, 0.3, 0))
	_deco_box_at(root, Vector3(0.3, 0.004, 0.22), Vector3(-15.55, by + 0.01, -2.35), linen, Vector3(0, 0.15, 0))
	# рюкзак у комода
	_spawn_container(Vector3(150.0 - 13.35, 0.02, 140.0 - 1.3), "apartments", "bag")
	_deco_box_at(root, Vector3(0.16, 0.06, 0.34), Vector3(-13.35, 0.3, -1.3),
		TextureLib.fabric(Color(0.65, 0.14, 0.16)), Vector3(0, 0, 0.2))
	# картонная коробка
	_deco_box_at(root, Vector3(0.44, 0.4, 0.36), Vector3(-11.7, by + 0.2, -1.28),
		TextureLib.fabric(Color(0.62, 0.5, 0.36)), Vector3(0, 0.4, 0))


## Шторы на окно: две створки, карниз, клик — раздвинуть/задёрнуть.
func _home_curtains(root: Node3D, pos: Vector3, rot_y: float, mat: Material, fold: Material) -> void:
	var prop := _home_prop(root, "curtains", pos, {"flag": "home_curtains_closed", "size": Vector3(2.3, 1.7, 0.35)})
	prop.rotation.y = rot_y
	var visual := Node3D.new()
	visual.name = "Visual"
	prop.add_child(visual)
	_deco_box_at(visual, Vector3(2.7, 0.05, 0.06), Vector3(0.0, 1.2, -0.03), TextureLib.metal(true))
	var panels: Array = []
	for side in [-1.0, 1.0]:
		var panel := Node3D.new()
		panel.name = "Panel"
		prop.add_child(panel)
		_deco_box_at(panel, Vector3(0.8, 2.05, 0.06), Vector3.ZERO, mat)
		for i in range(3):
			_deco_box_at(panel, Vector3(0.07, 2.05, 0.07), Vector3(-0.26 + float(i) * 0.26, 0.0, 0.01), fold)
		panels.append({
			"node": panel,
			"open": Vector3(side * 1.12, 0.0, 0.0),
			"closed": Vector3(side * 0.34, 0.0, 0.0),
		})
	prop.panels = panels


## Интерактивная вещь в комнате (люстра, шторы, ноутбук, корабль).
func _home_prop(parent: Node3D, kind: String, pos: Vector3, payload: Dictionary) -> HomeProp:
	var prop := HomeProp.new()
	prop.name = "Prop_%s" % kind
	prop.kind = kind
	prop.payload = payload
	prop.position = pos
	parent.add_child(prop)
	return prop


# =====================================================================
#  Двор с собакой и убежище
# =====================================================================

func _build_dog_yard() -> void:
	var center := Vector3(-420, 0, 420)
	_landmark("Двор с собакой", center, "dog", false, true)
	_make_private_house(center, 12.0, 10.0)
	_make_fence(center + Vector3(0, 0, 6), 26.0, 22.0)
	# будка
	var kennel := center + Vector3(8.0, 0, 10.0)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	_solid(body, kennel + Vector3(0, 0.6, 0), Vector3(1.8, 1.2, 1.4), TextureLib.wood(true))
	_deco_box_at(self, Vector3(2.2, 0.2, 1.8), kennel + Vector3(0, 1.3, 0), TextureLib.roof())
	_deco_box_at(self, Vector3(0.8, 0.8, 0.05), kennel + Vector3(0, 0.5, 0.72), TextureLib.wood(false))
	# миска
	_deco_cylinder(kennel + Vector3(-1.6, 0, 0.8), 0.22, 0.12, TextureLib.metal(false))
	dog_point = center + Vector3(6.0, 0.2, 8.0)
	_spawn_container(center + Vector3(-5.0, 0, -4.0), "private")
	_make_tree(center + Vector3(-9, 0, -6))


func _build_shelter_house() -> void:
	var center := Vector3(-620, 0, 620)
	_landmark("Разрушенный дом", center, "shelter", false, true)
	_make_ruin(center, 12.0, 10.0, "ruins")
	_make_shelter_site(center + Vector3(0, 0, 3), "Подвал частного дома")
	_fire_at(center + Vector3(9.0, 0, -6.0), 1.7)


## Лампа в подвале или прихожей: свет, мигание и щелчки по расстоянию.
func _add_lamp(parent: Node3D, pos: Vector3, lamp_mode: int, color: Color, energy: float, lamp_range: float) -> FlickerLamp:
	var lamp := FlickerLamp.new()
	lamp.position = pos
	parent.add_child(lamp)
	lamp.setup(lamp_mode, color, energy, lamp_range)
	return lamp


func _make_shelter_site(pos: Vector3, title: String) -> void:
	var site := ShelterSite.new()
	site.position = pos
	add_child(site)
	site.setup(shelter_sites.size(), title)
	shelter_sites.append(site)


# =====================================================================
#  Мост через Осередь и железная дорога
# =====================================================================

func _build_river_bridge() -> void:
	var x := -300.0
	var deck := StaticBody3D.new()
	deck.collision_layer = 1
	deck.collision_mask = 0
	add_child(deck)
	_solid(deck, Vector3(x, 0.35, -860.0), Vector3(14.0, 0.7, 132.0), TextureLib.asphalt())
	for side in [-1.0, 1.0]:
		var rail := StaticBody3D.new()
		rail.collision_layer = 1
		rail.collision_mask = 0
		add_child(rail)
		_solid(rail, Vector3(x + side * 6.6, 1.3, -860.0), Vector3(0.4, 1.0, 132.0), TextureLib.concrete(2))
		for i in range(9):
			_deco_cylinder(Vector3(x + side * 6.6, 0.7, -924.0 + i * 16.5), 0.28, 1.0, TextureLib.concrete(2))
	for i in range(4):
		_deco_box_at(self, Vector3(3.4, 4.6, 1.4), Vector3(x - 6.0 + i * 4.0, -2.3, -880.0), TextureLib.concrete(3))
	evac_point = Vector3(x, 1.2, -884.0)
	_landmark("Мост эвакуации", evac_point, "evac", true)
	safe_zones.append({"pos": evac_point, "radius": 18.0})


func _build_railway() -> void:
	for z in [772.0, 783.0]:
		_deco_box_at(self, Vector3(HALF * 2.2, 0.5, 3.4), Vector3(0, 0.05, z + 5.5), TextureLib.ground())
		for i in range(46):
			var x := -860.0 + i * 38.0
			_deco_box_at(self, Vector3(1.5, 0.14, 2.8), Vector3(x, 0.16, z + 5.5), TextureLib.wood(true))


# =====================================================================
#  Огонь, контейнеры, поиск места
# =====================================================================

func _fire_at(pos: Vector3, size: float) -> void:
	var fire := FireSource.new()
	fire.position = Vector3(pos.x, 0.05, pos.z)
	add_child(fire)
	fire.setup(size)
	fires.append(fire)


func _landmark(title: String, pos: Vector3, kind: String, hidden: bool = false, zone: bool = false) -> void:
	landmarks.append({"name": title, "pos": pos, "kind": kind, "hidden": hidden, "zone": zone})


# =====================================================================
#  Сюжетные предметы (записка, инструмент, окна)
# =====================================================================

func _quest_body(parent: Node3D, kind: String, payload: Dictionary, pos: Vector3) -> QuestObject:
	var q := QuestObject.new()
	q.name = "Quest_%s" % kind
	q.kind = kind
	q.payload = payload
	q.position = pos
	parent.add_child(q)
	return q


## Записка мамы на холодильнике: бумага, строчки, магнитик.
func _quest_note(parent: Node3D, pos: Vector3) -> QuestObject:
	var q := _quest_body(parent, "note", {"flag": "home_note", "size": Vector3(0.44, 0.54, 0.12)}, pos)
	var visual := Node3D.new()
	visual.name = "Visual"
	q.add_child(visual)
	_deco_box_at(visual, Vector3(0.3, 0.42, 0.012), Vector3.ZERO, TextureLib.fabric(Color(0.93, 0.91, 0.84)))
	for i in range(4):
		_deco_box_at(visual, Vector3(0.2, 0.012, 0.004), Vector3(-0.02, 0.11 - float(i) * 0.06, 0.008), CityDetail.dark_mat())
	_deco_box_at(visual, Vector3(0.05, 0.05, 0.022), Vector3(0.1, 0.18, 0.014), TextureLib.fabric(Color(0.62, 0.2, 0.18)))
	return q


## Инструмент/материал в подвале.
func _quest_supply(parent: Node3D, pos: Vector3, item_id: String, count: int, flag: String, look: String) -> QuestObject:
	var q := _quest_body(parent, "supply",
		{"item": item_id, "count": count, "flag": flag, "size": Vector3(0.95, 0.75, 0.75)}, pos)
	var visual := Node3D.new()
	visual.name = "Visual"
	q.add_child(visual)
	match look:
		"boards":
			for i in range(5):
				_deco_box_at(visual, Vector3(1.7, 0.06, 0.24), Vector3(0.0, -0.3 + float(i) * 0.13, 0.0),
					TextureLib.wood(false), Vector3(0, 0, 0.05 * float(i - 2)))
		"hammer":
			_deco_box_at(visual, Vector3(0.36, 0.05, 0.05), Vector3.ZERO, TextureLib.wood(true))
			_deco_box_at(visual, Vector3(0.12, 0.1, 0.1), Vector3(0.18, 0.0, 0.0), TextureLib.metal(true))
		"nails":
			_deco_box_at(visual, Vector3(0.3, 0.16, 0.22), Vector3.ZERO, TextureLib.wood(true))
			for i in range(5):
				_deco_box_at(visual, Vector3(0.012, 0.14, 0.012), Vector3(-0.1 + float(i) * 0.05, 0.14, 0.0), TextureLib.metal(false))
	return q


## Окно, которое нужно заколотить: доски спрятаны до поры.
func _quest_window(parent: Node3D, pos: Vector3, normal: Vector3, size: Vector3) -> QuestObject:
	var q := _quest_body(parent, "window", {"size": size}, pos)
	var boards := Node3D.new()
	boards.name = "Boards"
	q.add_child(boards)
	var plank := TextureLib.wood(false)
	var sideways := absf(normal.x) > 0.5
	for i in range(3):
		var off := -0.44 + float(i) * 0.44
		var tilt := 0.12 * float(i - 1)
		if sideways:
			_deco_box_at(boards, Vector3(0.09, 0.32, 2.05), Vector3(-normal.x * 0.1, off, 0.0), plank,
				Vector3(tilt, 0, 0))
		else:
			_deco_box_at(boards, Vector3(2.05, 0.32, 0.09), Vector3(0.0, off, -normal.z * 0.1), plank,
				Vector3(0, 0, tilt))
	return q


## Плоская надпись на стене (вывеска, номер дома, объявление).
func _wall_sign(parent: Node3D, text: String, pos: Vector3, rot_y: float, px: float = 0.01,
		color: Color = Color(0.95, 0.92, 0.85)) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 96
	label.pixel_size = px
	label.position = pos
	label.rotation.y = rot_y
	label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	label.modulate = color
	label.outline_size = 10
	label.outline_modulate = Color(0.06, 0.05, 0.05)
	label.double_sided = false
	label.no_depth_test = false
	parent.add_child(label)


func _make_label(text: String, pos: Vector3, kind: String = "concrete") -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 96
	label.pixel_size = 0.012
	label.position = pos
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = false
	label.modulate = Color(0.95, 0.93, 0.88)
	label.outline_size = 12
	label.outline_modulate = Color(0.05, 0.05, 0.06)
	if kind == "neon":
		label.modulate = Color(0.7, 0.95, 0.8)
	add_child(label)


func _container_kind(table: String) -> String:
	match table:
		"hospital":
			return "cabinet"
		"supermarket":
			return "shelf"
		"school", "police":
			return "locker"
		"park":
			return "bag"
		"ruins":
			return "trash"
		"private":
			return "crate"
		_:
			return "crate"


func _spawn_container(pos: Vector3, table: String, kind: String = "") -> LootNode:
	var node := LootNode.new()
	node.position = Vector3(pos.x, pos.y, pos.z)
	add_child(node)
	var id := "loot_%03d" % _index
	_index += 1
	var k := kind if kind != "" else _container_kind(table)
	var boost := float(GameState.difficulty_cfg().get("loot", 1.0))
	node.setup(k, table, id, rng, boost)
	containers.append(node)
	return node


func spawn_loot_bag(pos: Vector3, table: String = "raider") -> LootNode:
	var node := LootNode.new()
	node.position = Vector3(pos.x, 0.0, pos.z)
	add_child(node)
	var id := "drop_%03d" % _index
	_index += 1
	node.setup("bag", table, id, rng, 1.0)
	containers.append(node)
	return node


func nearest_container(pos: Vector3, max_dist: float = 25.0) -> LootNode:
	var best: LootNode = null
	var best_dist := max_dist
	for node in containers:
		if not is_instance_valid(node) or node.searched:
			continue
		var d: float = node.global_position.distance_to(pos)
		if d < best_dist:
			best_dist = d
			best = node
	return best


func nearest_fire_distance(pos: Vector3) -> float:
	var best := 9999.0
	for fire in fires:
		if not is_instance_valid(fire):
			continue
		var d: float = fire.global_position.distance_to(pos)
		if d < best:
			best = d
	return best


func shelter_near(pos: Vector3, max_dist: float = 6.0) -> ShelterSite:
	for site in shelter_sites:
		if is_instance_valid(site) and site.global_position.distance_to(pos) < max_dist:
			return site
	return null


func in_safe_zone(pos: Vector3) -> bool:
	for zone in safe_zones:
		var p: Vector3 = zone.get("pos", Vector3.ZERO)
		if Vector2(p.x - pos.x, p.z - pos.z).length() < float(zone.get("radius", 0.0)):
			return true
	return false


## Спавн рейдера вне поля зрения игрока, но недалеко.
func random_spawn_point(around: Vector3, min_dist: float = 35.0, max_dist: float = 70.0) -> Vector3:
	for i in range(12):
		var angle := rng.randf_range(0.0, TAU)
		var dist := rng.randf_range(min_dist, max_dist)
		var pos := around + Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)
		pos.x = clampf(pos.x, -HALF + 30.0, HALF - 30.0)
		pos.z = clampf(pos.z, -HALF + 30.0, HALF - 30.0)
		if not in_safe_zone(pos):
			return Vector3(pos.x, 1.2, pos.z)
	return around + Vector3(0, 1.2, 40)


# =====================================================================
#  Названия мест
# =====================================================================

## Поверхность под ногами: для звука шагов.
func surface_at(pos: Vector3) -> String:
	var point := Vector2(pos.x, pos.z)
	for entry in _surface_rects:
		var area: Rect2 = entry["rect"]
		if area.has_point(point):
			return String(entry["kind"])
	for rect in _floor_rects:
		if (rect as Rect2).has_point(point):
			return "wood"
	return "grass"


func street_name_at(pos: Vector3) -> String:
	var best := ""
	var best_dist := 16.0
	for street in STREETS_X:
		var d := absf(float(street["x"]) - pos.x)
		if d < best_dist:
			best_dist = d
			best = String(street["name"])
	for street in STREETS_Z:
		var d := absf(float(street["z"]) - pos.z)
		if d < best_dist:
			best_dist = d
			best = String(street["name"])
	return best


func district_name_at(pos: Vector3) -> String:
	var best_name := ""
	var best_dist := 95.0
	for lm in landmarks:
		if String(lm.get("kind", "")) == "home":
			continue
		var lp: Vector3 = lm.get("pos", Vector3.ZERO)
		var d := Vector2(lp.x - pos.x, lp.z - pos.z).length()
		if d < best_dist:
			best_dist = d
			best_name = String(lm.get("name", ""))
	if best_name != "":
		return best_name
	if pos.z > 700.0:
		return "Станция"
	if pos.x < -450.0 and pos.z > 300.0:
		return "Частный сектор"
	if pos.x > 420.0:
		return "Промзона"
	var street := street_name_at(pos)
	if street != "":
		return street
	if absf(pos.x) < 260.0 and absf(pos.z) < 260.0:
		return "Центр"
	if Vector2(pos.x, pos.z).length() > 820.0:
		return "Окраина"
	return "Бутурлиновка"

extends Node3D
class_name WorldBuilder
## Процедурный город: ~4 км², девять районов, разрушенные дома,
## подъезды, в которые можно войти, развалины и тайники.

const WORLD_HALF := 1000.0
const BLOCKS := 16
const BLOCK_SIZE := 125.0
const ROAD_WIDTH := 13.0
const WALL_H := 3.4

## Куда что стоит. bx/bz — индексы кварталов (0..15).
const LANDMARKS := [
	{"id": "park", "name": "Парк", "bx": 2, "bz": 2, "table": "park"},
	{"id": "hospital", "name": "Больница", "bx": 7, "bz": 2, "table": "hospital"},
	{"id": "factory", "name": "Завод", "bx": 12, "bz": 2, "table": "factory"},
	{"id": "school", "name": "Школа", "bx": 2, "bz": 7, "table": "school"},
	{"id": "home", "name": "Твой дом", "bx": 6, "bz": 6, "table": "apartments"},
	{"id": "supermarket", "name": "Супермаркет", "bx": 11, "bz": 6, "table": "supermarket"},
	{"id": "metro", "name": "Метро", "bx": 8, "bz": 9, "table": "metro"},
	{"id": "police", "name": "Полицейский участок", "bx": 12, "bz": 10, "table": "police"},
	{"id": "dog_yard", "name": "Двор", "bx": 5, "bz": 10, "table": "private"},
	{"id": "shelter", "name": "Разрушенный дом", "bx": 4, "bz": 12, "table": "private"},
]

var world_seed: int = 0
var rng := RandomNumberGenerator.new()
var containers: Array = []
var fires: Array = []
var landmarks: Array = []
var shelter_sites: Array = []
var safe_zones: Array = []
var spawn_point := Vector3(0, 1.4, 40)
var dog_point := Vector3(-312, 1.2, 312)
var trader_point := Vector3(62, 1.2, 187)
var evac_point := Vector3(0, 1.2, -958)
var home_point := Vector3.ZERO

var _index := 0
var _mats: Dictionary = {}
var _concrete: Array = []


# =====================================================================
#  Построение мира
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
	_mats.clear()
	_make_materials()

	_build_ground()
	_build_roads()
	_build_borders()

	var landmark_blocks: Dictionary = {}
	for lm in LANDMARKS:
		landmark_blocks["%d_%d" % [int(lm["bx"]), int(lm["bz"])]] = lm

	for bz in range(BLOCKS):
		for bx in range(BLOCKS):
			var key := "%d_%d" % [bx, bz]
			if landmark_blocks.has(key):
				_build_landmark(landmark_blocks[key])
			else:
				_build_block(bx, bz)

	_build_evac()
	_build_dog_yard()
	_build_shelter_house()


func _clear() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()


func _make_materials() -> void:
	_concrete.clear()
	var shades := [
		Color(0.36, 0.36, 0.36), Color(0.31, 0.31, 0.32),
		Color(0.4, 0.38, 0.35), Color(0.28, 0.29, 0.31),
	]
	for i in range(shades.size()):
		var m := StandardMaterial3D.new()
		m.albedo_color = shades[i]
		m.roughness = 0.95
		_concrete.append(m)


func _mat(key: String, color: Color, roughness: float = 0.95, metallic: float = 0.0) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	_mats[key] = m
	return m


func _concrete_mat() -> StandardMaterial3D:
	return _concrete[rng.randi() % _concrete.size()]


# =====================================================================
#  Земля, дороги, границы
# =====================================================================

func _build_ground() -> void:
	var ground := StaticBody3D.new()
	ground.collision_layer = 1
	ground.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(WORLD_HALF * 2.2, 2.0, WORLD_HALF * 2.2)
	shape.shape = box
	shape.position = Vector3(0, -1.0, 0)
	ground.add_child(shape)
	var mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(WORLD_HALF * 2.2, WORLD_HALF * 2.2)
	mesh.mesh = plane
	mesh.material_override = _mat("ground", Color(0.17, 0.17, 0.16), 1.0)
	ground.add_child(mesh)
	add_child(ground)


func _build_roads() -> void:
	var road_mat := _mat("road", Color(0.12, 0.12, 0.13), 1.0)
	for i in range(BLOCKS + 1):
		var offset := -WORLD_HALF + i * BLOCK_SIZE
		var road_x := MeshInstance3D.new()
		var box_x := BoxMesh.new()
		box_x.size = Vector3(ROAD_WIDTH, 0.12, WORLD_HALF * 2.0)
		road_x.mesh = box_x
		road_x.material_override = road_mat
		road_x.position = Vector3(offset, 0.02, 0)
		road_x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(road_x)

		var road_z := MeshInstance3D.new()
		var box_z := BoxMesh.new()
		box_z.size = Vector3(WORLD_HALF * 2.0, 0.12, ROAD_WIDTH)
		road_z.mesh = box_z
		road_z.material_override = road_mat
		road_z.position = Vector3(0, 0.02, offset)
		road_z.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(road_z)


func _build_borders() -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var defs := [
		[Vector3(0, 10, -WORLD_HALF - 6), Vector3(WORLD_HALF * 2.4, 30, 6)],
		[Vector3(0, 10, WORLD_HALF + 6), Vector3(WORLD_HALF * 2.4, 30, 6)],
		[Vector3(-WORLD_HALF - 6, 10, 0), Vector3(6, 30, WORLD_HALF * 2.4)],
		[Vector3(WORLD_HALF + 6, 10, 0), Vector3(6, 30, WORLD_HALF * 2.4)],
	]
	for def in defs:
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

func _block_center(bx: int, bz: int) -> Vector3:
	return Vector3(-WORLD_HALF + (bx + 0.5) * BLOCK_SIZE, 0.0, -WORLD_HALF + (bz + 0.5) * BLOCK_SIZE)


func _block_of(pos: Vector3) -> Vector2i:
	var bx := int(floor((pos.x + WORLD_HALF) / BLOCK_SIZE))
	var bz := int(floor((pos.z + WORLD_HALF) / BLOCK_SIZE))
	return Vector2i(clampi(bx, 0, BLOCKS - 1), clampi(bz, 0, BLOCKS - 1))


func _table_for_block(bx: int, bz: int) -> String:
	if bx <= 3 and bz <= 3:
		return "park"
	if bx >= 11 and bz <= 3:
		return "factory"
	if bx >= 6 and bx <= 8 and bz <= 3:
		return "hospital"
	if bx <= 4 and bz >= 5 and bz <= 9:
		return "school"
	if bx >= 5 and bx <= 10 and bz >= 4 and bz <= 8:
		return "apartments"
	if bx >= 10 and bz >= 5 and bz <= 8:
		return "supermarket"
	if bx >= 7 and bx <= 9 and bz >= 8 and bz <= 10:
		return "metro"
	if bx >= 10 and bz >= 9:
		return "police"
	if bx <= 6 and bz >= 10:
		return "private"
	return "ruins"


func district_name_at(pos: Vector3) -> String:
	var b := _block_of(pos)
	var bx := b.x
	var bz := b.y
	if bx <= 3 and bz <= 3:
		return "Парк"
	if bx >= 6 and bx <= 8 and bz <= 3:
		return "Больница"
	if bx >= 11 and bz <= 3:
		return "Завод"
	if bx <= 4 and bz >= 5 and bz <= 9:
		return "Школа"
	if bx >= 10 and bz >= 5 and bz <= 8:
		return "Супермаркет"
	if bx >= 7 and bx <= 9 and bz >= 8 and bz <= 10:
		return "Метро"
	if bx >= 10 and bz >= 9:
		return "Полицейский участок"
	if bx <= 6 and bz >= 10:
		return "Частный сектор"
	if bx >= 5 and bx <= 10 and bz >= 4 and bz <= 8:
		return "Многоэтажки"
	return "Разрушенный квартал"


func _build_block(bx: int, bz: int) -> void:
	var center := _block_center(bx, bz)
	var table := _table_for_block(bx, bz)
	var roll := rng.randf()

	if roll < 0.13:
		_make_ruin(center + Vector3(rng.randf_range(-18, 18), 0, rng.randf_range(-18, 18)), Vector3(rng.randf_range(16, 26), 4.0, rng.randf_range(14, 22)), table, false)
		_rubble(center, 20.0, 10)
		_spawn_container(center + Vector3(rng.randf_range(-14, 14), 0.3, rng.randf_range(-14, 14)), table, "trash")
	elif roll < 0.38:
		_make_ruin(center + Vector3(rng.randf_range(-10, 10), 0, rng.randf_range(-10, 10)), Vector3(rng.randf_range(20, 32), 5.0, rng.randf_range(18, 26)), table, true)
		_rubble(center, 24.0, 7)
		if rng.randf() < 0.5:
			_spawn_container(center + Vector3(rng.randf_range(-16, 16), 0.3, rng.randf_range(-16, 16)), table)
	elif roll < 0.74:
		var offset := Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-6, 6))
		var w := rng.randf_range(24, 34)
		var d := rng.randf_range(20, 28)
		var floors := rng.randi_range(1, 4)
		_make_building(center + offset, w, d, floors, table, {})
		_rubble(center + Vector3(rng.randf_range(-40, 40), 0, rng.randf_range(-40, 40)), 12.0, 5)
	else:
		var w2 := rng.randf_range(18, 24)
		var d2 := rng.randf_range(16, 22)
		_make_building(center + Vector3(-26, 0, rng.randf_range(-8, 8)), w2, d2, rng.randi_range(1, 3), table, {})
		_make_building(center + Vector3(26, 0, rng.randf_range(-8, 8)), w2 * 0.9, d2 * 0.9, rng.randi_range(1, 4), table, {})
		_rubble(center + Vector3(0, 0, 34), 14.0, 6)

	if rng.randf() < 0.18:
		_cover(center + Vector3(rng.randf_range(-30, 30), 0, rng.randf_range(-30, 30)))
	if rng.randf() < 0.05:
		_fire_at(center + Vector3(rng.randf_range(-20, 20), 0, rng.randf_range(-20, 20)), 1.2)


# =====================================================================
#  Здания
# =====================================================================

func _make_building(center: Vector3, w: float, d: float, floors: int, table: String, opts: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.position = center
	root.rotation.y = float(opts.get("rot", 0.0))
	add_child(root)

	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)

	var wall_mat: StandardMaterial3D = _concrete_mat()
	var h := WALL_H
	var t := 0.35
	var door_w := 1.8

	# пол
	var floor_mesh := MeshInstance3D.new()
	var floor_box := BoxMesh.new()
	floor_box.size = Vector3(w, 0.1, d)
	floor_mesh.mesh = floor_box
	floor_mesh.material_override = _mat("floor", Color(0.22, 0.21, 0.2), 1.0)
	floor_mesh.position = Vector3(0, 0.05, 0)
	root.add_child(floor_mesh)

	# стены
	_wall(body, Vector3(0, h * 0.5, -d * 0.5), Vector3(w, h, t), wall_mat)
	_wall(body, Vector3(-w * 0.5, h * 0.5, 0), Vector3(t, h, d), wall_mat)
	_wall(body, Vector3(w * 0.5, h * 0.5, 0), Vector3(t, h, d), wall_mat)
	var seg := (w - door_w) * 0.5
	_wall(body, Vector3(-(w + door_w) * 0.25, h * 0.5, d * 0.5), Vector3(seg, h, t), wall_mat)
	_wall(body, Vector3((w + door_w) * 0.25, h * 0.5, d * 0.5), Vector3(seg, h, t), wall_mat)
	_wall(body, Vector3(0, (h + 2.1) * 0.5, d * 0.5), Vector3(door_w, h - 2.1, t), wall_mat)

	# крыша
	_wall(body, Vector3(0, h + 0.1, 0), Vector3(w + 0.3, 0.2, d + 0.3), wall_mat)

	# этажи сверху — только вид
	if floors > 1:
		var upper := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(w, (floors - 1) * 3.2, d)
		upper.mesh = box
		upper.material_override = _concrete_mat()
		upper.position = Vector3(0, h + (floors - 1) * 3.2 * 0.5, 0)
		root.add_child(upper)
		var win_mat := _mat("window", Color(0.07, 0.09, 0.11), 0.25, 0.3)
		for f in range(1, floors):
			var y := h + (f - 1) * 3.2 + 1.7
			for i in range(int(w / 4.0)):
				_face_window(root, Vector3(-w * 0.5 + 2.0 + i * 4.0, y, d * 0.5 + 0.06), win_mat)
				_face_window(root, Vector3(-w * 0.5 + 2.0 + i * 4.0, y, -d * 0.5 - 0.06), win_mat)
			for i in range(int(d / 4.0)):
				_face_window(root, Vector3(w * 0.5 + 0.06, y, -d * 0.5 + 2.0 + i * 4.0), win_mat, true)
				_face_window(root, Vector3(-w * 0.5 - 0.06, y, -d * 0.5 + 2.0 + i * 4.0), win_mat, true)

	# окна первого этажа (просто тёмные проёмы)
	var win_mat2 := _mat("window", Color(0.07, 0.09, 0.11), 0.25, 0.3)
	for i in range(int(w / 5.0)):
		_face_window(root, Vector3(-w * 0.5 + 2.0 + i * 5.0, 1.9, -d * 0.5 + 0.06), win_mat2)
		_face_window(root, Vector3(-w * 0.5 + 2.0 + i * 5.0, 1.9, -d * 0.5 - 0.06), win_mat2)
	for i in range(int(d / 5.0)):
		_face_window(root, Vector3(w * 0.5 + 0.06, 1.9, -d * 0.5 + 2.0 + i * 5.0), win_mat2, true)
		_face_window(root, Vector3(-w * 0.5 - 0.06, 1.9, -d * 0.5 + 2.0 + i * 5.0), win_mat2, true)

	# свет внутри (для важных зданий)
	if bool(opts.get("light", false)):
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(0.75, 0.8, 0.9)
		lamp.light_energy = 0.7
		lamp.omni_range = maxf(w, d) * 0.8
		lamp.position = Vector3(0, h - 0.5, 0)
		root.add_child(lamp)

	# мебель и тайники
	var count := int(opts.get("loot", rng.randi_range(2, 4)))
	for i in range(count):
		var side := (i % 4)
		var pos := Vector3.ZERO
		match side:
			0:
				pos = Vector3(-w * 0.5 + 1.4, 0, rng.randf_range(-d * 0.5 + 1.5, d * 0.5 - 1.5))
			1:
				pos = Vector3(w * 0.5 - 1.4, 0, rng.randf_range(-d * 0.5 + 1.5, d * 0.5 - 1.5))
			2:
				pos = Vector3(rng.randf_range(-w * 0.5 + 2.0, w * 0.5 - 2.0), 0, -d * 0.5 + 1.2)
			_:
				pos = Vector3(rng.randf_range(-w * 0.5 + 2.0, w * 0.5 - 2.0), 0, d * 0.5 - 6.0)
		var world_pos := root.position + root.transform.basis * Vector3(pos.x, pos.y, pos.z)
		_spawn_container(world_pos, String(opts.get("table", table)))

	# стол/кровать внутри
	for i in range(rng.randi_range(1, 3)):
		var furn := MeshInstance3D.new()
		var fb := BoxMesh.new()
		fb.size = Vector3(rng.randf_range(0.6, 1.8), rng.randf_range(0.4, 0.8), rng.randf_range(0.5, 1.2))
		furn.mesh = fb
		furn.material_override = _mat("furn", Color(0.3, 0.26, 0.22), 1.0)
		furn.position = Vector3(rng.randf_range(-w * 0.3, w * 0.3), fb.size.y * 0.5, rng.randf_range(-d * 0.3, d * 0.3))
		root.add_child(furn)

	if opts.has("label"):
		_make_label(String(opts["label"]), root.position + Vector3(0, h + 2.3, d * 0.5 + 0.6), String(opts.get("label_kind", "concrete")))

	return root


func _wall(body: StaticBody3D, center: Vector3, size: Vector3, mat: StandardMaterial3D) -> void:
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


func _face_window(parent: Node3D, pos: Vector3, mat: StandardMaterial3D, side: bool = false) -> void:
	var win := MeshInstance3D.new()
	var box := BoxMesh.new()
	if side:
		box.size = Vector3(0.08, 1.2, 1.4)
	else:
		box.size = Vector3(1.4, 1.2, 0.08)
	win.mesh = box
	win.material_override = mat
	win.position = pos
	win.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(win)


func _make_ruin(center: Vector3, size: Vector3, table: String, with_loot: bool) -> void:
	var root := Node3D.new()
	root.position = center
	root.rotation.y = rng.randf_range(0.0, TAU)
	add_child(root)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)
	var h := rng.randf_range(1.0, 3.0)
	var mat := _concrete_mat()

	# две полуразрушенные стены
	_wall(body, Vector3(0, h * 0.5, -size.z * 0.5), Vector3(size.x, h, 0.35), mat)
	if rng.randf() < 0.7:
		_wall(body, Vector3(-size.x * 0.5, h * 0.4, 0), Vector3(0.35, h * 0.8, size.z), mat)
	if rng.randf() < 0.5:
		_wall(body, Vector3(size.x * 0.5, h * 0.35, 0), Vector3(0.35, h * 0.7, size.z), mat)

	# разбросанные обломки
	for i in range(rng.randi_range(4, 10)):
		var chunk := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(rng.randf_range(0.4, 1.6), rng.randf_range(0.2, 0.9), rng.randf_range(0.4, 1.6))
		chunk.mesh = box
		chunk.material_override = mat
		chunk.position = Vector3(rng.randf_range(-size.x * 0.5, size.x * 0.5), box.size.y * 0.5, rng.randf_range(-size.z * 0.5, size.z * 0.5))
		chunk.rotation = Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(0.0, TAU), rng.randf_range(-0.2, 0.2))
		root.add_child(chunk)

	if with_loot:
		_spawn_container(center + Vector3(rng.randf_range(-6, 6), 0.3, rng.randf_range(-6, 6)), table)


func _rubble(center: Vector3, radius: float, count: int) -> void:
	var mat := _concrete_mat()
	for i in range(count):
		var chunk := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(rng.randf_range(0.5, 2.2), rng.randf_range(0.2, 1.0), rng.randf_range(0.5, 2.2))
		chunk.mesh = box
		chunk.material_override = mat
		chunk.position = center + Vector3(rng.randf_range(-radius, radius), box.size.y * 0.5, rng.randf_range(-radius, radius))
		chunk.rotation = Vector3(rng.randf_range(-0.15, 0.15), rng.randf_range(0.0, TAU), rng.randf_range(-0.15, 0.15))
		add_child(chunk)


func _cover(center: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = center
	add_child(body)
	_wall(body, Vector3(0, 0.6, 0), Vector3(rng.randf_range(1.6, 2.6), 1.2, rng.randf_range(0.5, 1.0)), _mat("sandbag", Color(0.34, 0.31, 0.24), 1.0))


func add_fire(pos: Vector3, size: float = 1.0) -> void:
	_fire_at(pos, size)


func _fire_at(pos: Vector3, size: float) -> void:
	var fire := FireSource.new()
	fire.position = Vector3(pos.x, 0.05, pos.z)
	add_child(fire)
	fire.setup(size)
	fires.append(fire)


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


# =====================================================================
#  Особые места
# =====================================================================

func _build_landmark(lm: Dictionary) -> void:
	var center := _block_center(int(lm["bx"]), int(lm["bz"]))
	var id := String(lm["id"])
	var table := String(lm["table"])
	match id:
		"park":
			_build_park(center)
		"home":
			_build_home(center)
		"hospital":
			_make_building(center, 46.0, 34.0, 4, table, {"label": "БОЛЬНИЦА", "light": true, "loot": 7})
			_rubble(center + Vector3(30, 0, 20), 12.0, 6)
			_landmark("Больница", center, "hospital")
		"supermarket":
			_make_building(center, 40.0, 30.0, 1, table, {"label": "СУПЕРМАРКЕТ", "light": true, "loot": 8})
			_landmark("Супермаркет", center, "shop")
		"school":
			_make_building(center, 38.0, 28.0, 3, table, {"label": "ШКОЛА №7", "light": true, "loot": 6})
			_landmark("Школа", center, "school")
		"police":
			_make_building(center, 32.0, 26.0, 2, table, {"label": "ПОЛИЦИЯ", "light": false, "loot": 5})
			_landmark("Полиция", center, "police")
		"factory":
			_build_factory(center, table)
		"metro":
			_build_metro(center, table)
		"dog_yard", "shelter":
			pass  # строятся отдельными функциями ниже
		_:
			_make_building(center, 30.0, 24.0, 2, table, {})


func _landmark(title: String, pos: Vector3, kind: String, hidden: bool = false) -> void:
	landmarks.append({"name": title, "pos": pos, "kind": kind, "hidden": hidden})


func _build_park(center: Vector3) -> void:
	var grass := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(BLOCK_SIZE - 4.0, 0.1, BLOCK_SIZE - 4.0)
	grass.mesh = box
	grass.material_override = _mat("grass", Color(0.15, 0.2, 0.13), 1.0)
	grass.position = Vector3(center.x, 0.06, center.z)
	add_child(grass)

	for i in range(26):
		_make_tree(center + Vector3(rng.randf_range(-52, 52), 0, rng.randf_range(-52, 52)))
	for i in range(4):
		_cover(center + Vector3(rng.randf_range(-45, 45), 0, rng.randf_range(-45, 45)))
	_spawn_container(center + Vector3(12, 0.3, -8), "park", "bag")
	_spawn_container(center + Vector3(-20, 0.3, 16), "park", "bag")
	_spawn_container(center + Vector3(-4, 0.3, 30), "park", "trash")
	_landmark("Парк", center, "park")


func _make_tree(pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = Vector3(pos.x, 0, pos.z)
	add_child(root)
	var trunk := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.2
	cyl.bottom_radius = 0.3
	cyl.height = rng.randf_range(3.0, 5.0)
	trunk.mesh = cyl
	trunk.material_override = _mat("bark", Color(0.2, 0.16, 0.12), 1.0)
	trunk.position = Vector3(0, cyl.height * 0.5, 0)
	root.add_child(trunk)
	var crown := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = rng.randf_range(1.6, 2.6)
	sphere.height = sphere.radius * 1.7
	crown.mesh = sphere
	crown.material_override = _mat("leaves", Color(0.16, 0.22, 0.14), 1.0)
	crown.position = Vector3(0, cyl.height + sphere.radius * 0.4, 0)
	root.add_child(crown)


func _build_home(center: Vector3) -> void:
	home_point = center
	_make_building(center, 30.0, 24.0, 6, "apartments", {"label": "ТВОЙ ДОМ", "light": true, "loot": 4})
	spawn_point = center + Vector3(0, 1.4, 21.0)
	_landmark("Твой дом", center, "home")
	# соседние дома квартала
	_make_building(center + Vector3(40, 0, 0), 24.0, 22.0, 5, "apartments", {})
	_make_building(center + Vector3(-40, 0, 0), 22.0, 20.0, 3, "apartments", {})
	_rubble(center + Vector3(0, 0, 34), 14.0, 8)
	_cover(center + Vector3(10, 0, 30))


func _build_factory(center: Vector3, table: String) -> void:
	_make_building(center, 52.0, 40.0, 1, table, {"label": "ЗАВОД", "loot": 9})
	for i in range(2):
		var chimney := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 1.4
		cyl.bottom_radius = 2.2
		cyl.height = 26.0
		chimney.mesh = cyl
		chimney.material_override = _mat("brick", Color(0.32, 0.2, 0.17), 1.0)
		chimney.position = center + Vector3(-14 + i * 28, 13.0, -28)
		add_child(chimney)
	_landmark("Завод", center, "factory")
	_fire_at(center + Vector3(-20, 0, 24), 1.5)


func _build_metro(center: Vector3, table: String) -> void:
	_make_building(center, 30.0, 22.0, 1, table, {"label": "МЕТРО", "light": true, "loot": 5})
	trader_point = center + Vector3(9.0, 0.2, -6.0)
	safe_zones.append({"pos": center, "radius": 16.0})
	# лавки у входа
	for i in range(3):
		var bench := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(2.4, 0.45, 0.6)
		bench.mesh = box
		bench.material_override = _mat("bench", Color(0.28, 0.24, 0.2), 1.0)
		bench.position = center + Vector3(-8 + i * 8, 0.25, 14)
		add_child(bench)
	_landmark("Метро", center, "metro")


func _build_evac() -> void:
	evac_point = Vector3(0, 1.2, -955)
	var mat := _mat("sandbag", Color(0.34, 0.31, 0.24), 1.0)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	for i in range(6):
		var bag := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(2.2, 0.5, 0.8)
		bag.mesh = box
		bag.material_override = mat
		bag.position = Vector3(-14 + i * 5.4, 0.25 + (i % 2) * 0.5, -962)
		body.add_child(bag)
	_cover(evac_point + Vector3(-6, 0, 2))
	_cover(evac_point + Vector3(6, 0, 2))
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.85, 0.6)
	light.light_energy = 3.0
	light.omni_range = 30.0
	light.position = Vector3(0, 6, -958)
	add_child(light)
	_make_label("МОСТ  ·  ЭВАКУАЦИЯ", Vector3(0, 5.0, -952), "neon")
	_landmark("Мост эвакуации", Vector3(0, 1.2, -958), "evac", true)


func _build_dog_yard() -> void:
	var center := _block_center(5, 10)
	dog_point = center + Vector3(4.0, 0.2, 6.0)
	_make_ruin(center + Vector3(-10, 0, -8), Vector3(22.0, 4.0, 16.0), "private", true)
	# будка
	var hut := Node3D.new()
	hut.position = center + Vector3(10, 0, 10)
	add_child(hut)
	var hut_body := StaticBody3D.new()
	hut_body.collision_layer = 1
	hut.add_child(hut_body)
	_wall(hut_body, Vector3(0, 0.55, 0), Vector3(1.6, 1.1, 1.4), _mat("doghouse", Color(0.3, 0.22, 0.15), 1.0))
	_wall(hut_body, Vector3(0, 1.2, 0), Vector3(1.9, 0.2, 1.7), _mat("doghouse", Color(0.26, 0.19, 0.13), 1.0))
	_spawn_container(center + Vector3(-16, 0.3, 4), "private", "crate")
	_spawn_container(center + Vector3(14, 0.3, -12), "private", "trash")
	_fire_at(center + Vector3(-24, 0, 18), 0.8)
	_landmark("Двор с собакой", center, "dog")


func _build_shelter_house() -> void:
	var center := _block_center(4, 12)
	_make_building(center, 16.0, 14.0, 1, "private", {"loot": 2})
	var site := ShelterSite.new()
	site.position = center + Vector3(0, 0.05, -2.0)
	add_child(site)
	site.setup(shelter_sites.size(), "Разрушенный дом")
	shelter_sites.append(site)
	_landmark("Разрушенный дом", center, "shelter")
	var fire := FireSource.new()
	fire.position = center + Vector3(10, 0.05, 10)
	add_child(fire)
	fire.setup(0.7)
	fires.append(fire)


# =====================================================================
#  Тайники и поиск
# =====================================================================

func _container_kind(table: String) -> String:
	match table:
		"hospital":
			return "cabinet"
		"supermarket":
			return "shelf"
		"school":
			return "locker"
		"police":
			return "locker"
		"metro":
			return "shelf"
		"park":
			return "bag"
		"ruins":
			return "trash"
		_:
			return "crate"


func _spawn_container(pos: Vector3, table: String, kind: String = "") -> LootNode:
	var node := LootNode.new()
	node.position = Vector3(pos.x, 0.0, pos.z)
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
		pos.x = clampf(pos.x, -WORLD_HALF + 30.0, WORLD_HALF - 30.0)
		pos.z = clampf(pos.z, -WORLD_HALF + 30.0, WORLD_HALF - 30.0)
		if not in_safe_zone(pos):
			return Vector3(pos.x, 1.2, pos.z)
	return around + Vector3(0, 1.2, 40)

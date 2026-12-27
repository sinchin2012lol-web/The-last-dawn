extends StaticBody3D
class_name LootNode
## Ящик, шкаф, полка или сумка, которую можно обыскать.

var loot_table: String = "ruins"
var search_id: String = ""
var display_name: String = "Ящик"
var searched: bool = false
var contents: Array = []
var search_time: float = 1.6

var _mesh: MeshInstance3D
var _base_color := Color(0.45, 0.35, 0.22)


func setup(kind: String, table: String, id: String, rng: RandomNumberGenerator, boost: float = 1.0) -> void:
	loot_table = table
	search_id = id
	contents = ItemsDB.roll(table, rng, boost)
	searched = GameState.is_looted(id)
	collision_layer = 1
	collision_mask = 0
	add_to_group("loot")
	_build(kind)


func _build(kind: String) -> void:
	var size := Vector3(0.7, 0.55, 0.5)
	var height_off := 0.0
	match kind:
		"locker":
			display_name = "Шкаф"
			size = Vector3(0.6, 1.9, 0.45)
			height_off = 0.95
			_base_color = Color(0.3, 0.36, 0.34)
		"cabinet":
			display_name = "Аптечный шкаф"
			size = Vector3(0.55, 1.5, 0.4)
			height_off = 0.75
			_base_color = Color(0.82, 0.84, 0.82)
		"shelf":
			display_name = "Полка"
			size = Vector3(1.4, 1.8, 0.35)
			height_off = 0.9
			_base_color = Color(0.4, 0.3, 0.2)
		"bag":
			display_name = "Брошенная сумка"
			size = Vector3(0.5, 0.4, 0.35)
			height_off = 0.2
			_base_color = Color(0.25, 0.24, 0.22)
		"trash":
			display_name = "Мусорный бак"
			size = Vector3(0.6, 0.9, 0.6)
			height_off = 0.45
			_base_color = Color(0.2, 0.28, 0.22)
		_:
			display_name = "Ящик"
			size = Vector3(0.7, 0.55, 0.5)
			height_off = 0.28
			_base_color = Color(0.45, 0.35, 0.22)

	if searched:
		_base_color = _base_color.darkened(0.45)

	_mesh = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	_mesh.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = _base_color
	mat.roughness = 0.95
	mat.metallic = 0.05
	_mesh.material_override = mat
	_mesh.position = Vector3(0, height_off, 0)
	add_child(_mesh)

	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	shape.shape = box_shape
	shape.position = _mesh.position
	add_child(shape)


func interact_prompt() -> String:
	if searched:
		return "%s — уже пусто" % display_name
	if contents.is_empty():
		return "%s — пусто" % display_name
	return "Обыскать: %s" % display_name


func can_interact() -> bool:
	return not searched and not contents.is_empty()


## Забрать содержимое. Возвращает список того, что осталось из-за веса.
func take_contents() -> Array:
	if searched:
		return []
	var remaining: Array = []
	for entry in contents:
		var id := String(entry.get("id", ""))
		var count := int(entry.get("count", 1))
		var left := GameState.add_item(id, count)
		if left > 0:
			remaining.append({"id": id, "count": left})
	contents = remaining
	if remaining.is_empty():
		mark_searched()
	return remaining


func mark_searched() -> void:
	searched = true
	GameState.mark_looted(search_id)
	if _mesh != null:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = _base_color.darkened(0.4)
		mat.roughness = 1.0
		_mesh.material_override = mat
	if _mesh != null:
		_mesh.rotation.z = 0.06

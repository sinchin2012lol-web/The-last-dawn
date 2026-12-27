extends StaticBody3D
class_name ShelterSite
## Место, которое ребёнок может превратить в убежище:
## нары, печка, забитая досками дверь.

var site_index: int = 0
var display := "Заброшенный дом"
var _extras: Node3D
var _light: OmniLight3D


func setup(index: int, title: String) -> void:
	site_index = index
	display = title
	collision_layer = 1
	collision_mask = 0
	add_to_group("shelter")

	var bed := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(1.9, 0.42, 0.85)
	bed.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.36, 0.3, 0.24)
	mat.roughness = 1.0
	bed.material_override = mat
	bed.position = Vector3(0, 0.21, 0)
	add_child(bed)

	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.9, 0.42, 0.85)
	shape.shape = box
	shape.position = bed.position
	add_child(shape)

	_extras = Node3D.new()
	add_child(_extras)
	refresh()
	GameState.shelter_changed.connect(refresh)


func interact_prompt() -> String:
	var found: bool = bool(GameState.shelter["found"])
	if not found:
		return "Устроить здесь убежище"
	return "Убежище: %s" % GameState.shelter_level_name()


func can_interact() -> bool:
	return true


func interact(_player: Node) -> void:
	GameState.request_shelter_panel()


## Перестроить визуал убежища под текущий уровень.
func refresh() -> void:
	if _extras == null:
		return
	for child in _extras.get_children():
		child.queue_free()
	var found: bool = bool(GameState.shelter["found"])
	var here: bool = found and Vector2(GameState.shelter["position"].x - global_position.x, GameState.shelter["position"].z - global_position.z).length() < 8.0
	if not here:
		return
	var level: int = int(GameState.shelter["level"])
	var planks_mat := StandardMaterial3D.new()
	planks_mat.albedo_color = Color(0.42, 0.32, 0.2)
	planks_mat.roughness = 1.0
	var metal_mat := StandardMaterial3D.new()
	metal_mat.albedo_color = Color(0.3, 0.3, 0.33)
	metal_mat.metallic = 0.6
	metal_mat.roughness = 0.6

	if level >= 1:
		for i in range(4):
			var plank := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(1.6, 0.22, 0.08)
			plank.mesh = bm
			plank.material_override = planks_mat
			plank.position = Vector3(0, 0.55 + i * 0.26, -0.9)
			plank.rotation.z = randf_range(-0.05, 0.05)
			_extras.add_child(plank)
	if level >= 2:
		var stove := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.7, 0.8, 0.5)
		stove.mesh = sm
		stove.material_override = metal_mat
		stove.position = Vector3(-1.8, 0.4, 0.2)
		_extras.add_child(stove)
		_light = OmniLight3D.new()
		_light.light_color = Color(1.0, 0.6, 0.3)
		_light.light_energy = 1.6
		_light.omni_range = 6.0
		_light.position = Vector3(-1.8, 0.7, 0.2)
		_extras.add_child(_light)
	if level >= 3:
		for i in range(5):
			var board := MeshInstance3D.new()
			var bm2 := BoxMesh.new()
			bm2.size = Vector3(0.22, 2.0, 0.1)
			board.mesh = bm2
			board.material_override = planks_mat
			board.position = Vector3(2.6 + i * 0.24, 1.0, 0.0)
			board.rotation.x = randf_range(-0.08, 0.08)
			_extras.add_child(board)


func is_active_shelter() -> bool:
	if not bool(GameState.shelter["found"]):
		return false
	var sp: Vector3 = GameState.shelter["position"]
	return Vector2(sp.x - global_position.x, sp.z - global_position.z).length() < 8.0

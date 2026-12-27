extends CharacterBody3D
class_name Dog
## Немецкая овчарка. Сначала — голодный щенок в разбитом дворе,
## потом — единственный друг в городе.

const GRAVITY := 20.0

var world: WorldBuilder
var player: Player
var main: Node

var body_root: Node3D
var name_label: Label3D

var _mode := "wait"          # wait / follow / attack / dead
var _bark_cooldown := 0.0
var _bite_cooldown := 0.0
var _whine_timer := 3.0
var _think_timer := 0.0
var _search_timer := 12.0
var _target = null
var _met_dialog_shown := false
var _dead_visual := false
var _tell_timer := 0.0


func _ready() -> void:
	add_to_group("dog")
	collision_layer = 4
	collision_mask = 1
	_build_body()

	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = 0.85
	shape.shape = capsule
	shape.position = Vector3(0, 0.45, 0)
	add_child(shape)

	GameState.dog_changed.connect(_on_dog_changed)


func _build_body() -> void:
	body_root = Node3D.new()
	add_child(body_root)

	var fur := StandardMaterial3D.new()
	fur.albedo_color = Color(0.34, 0.24, 0.16)
	fur.roughness = 1.0
	var dark_fur := StandardMaterial3D.new()
	dark_fur.albedo_color = Color(0.16, 0.13, 0.11)
	dark_fur.roughness = 1.0

	_part(Vector3(0.34, 0.34, 0.86), Vector3(0, 0.62, 0.0), fur)
	_part(Vector3(0.26, 0.26, 0.3), Vector3(0, 0.7, 0.52), dark_fur)
	_part(Vector3(0.22, 0.2, 0.3), Vector3(0, 0.83, 0.66), fur)
	# уши
	var ear_l := _part(Vector3(0.07, 0.16, 0.05), Vector3(-0.1, 0.96, 0.6), dark_fur)
	ear_l.rotation.z = 0.18
	var ear_r := _part(Vector3(0.07, 0.16, 0.05), Vector3(0.1, 0.96, 0.6), dark_fur)
	ear_r.rotation.z = -0.18
	# хвост
	var tail := _part(Vector3(0.08, 0.08, 0.5), Vector3(0, 0.72, -0.5), dark_fur)
	tail.rotation.x = -0.35
	# лапы
	for x in [-0.13, 0.13]:
		for z in [-0.28, 0.3]:
			_part(Vector3(0.09, 0.42, 0.1), Vector3(x, 0.21, z), dark_fur)

	name_label = Label3D.new()
	name_label.text = ""
	name_label.font_size = 64
	name_label.pixel_size = 0.006
	name_label.position = Vector3(0, 1.25, 0)
	name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_label.modulate = Color(0.95, 0.9, 0.8)
	name_label.outline_size = 10
	name_label.outline_modulate = Color(0, 0, 0, 0.7)
	add_child(name_label)


func _part(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = mat
	mesh.position = pos
	body_root.add_child(mesh)
	return mesh


func setup(world_ref: WorldBuilder, player_ref: Player, main_ref: Node) -> void:
	world = world_ref
	player = player_ref
	main = main_ref
	_on_dog_changed()


# =====================================================================
#  Взаимодействие
# =====================================================================

func interact_prompt() -> String:
	if not bool(GameState.dog["alive"]):
		return "%s — неподвижно лежит" % GameState.dog_name()
	if float(GameState.dog["trust"]) < 18.0:
		if GameState.has_item("dog_food") or GameState.has_item("canned_food") or GameState.has_item("bread"):
			return "Покормить собаку"
		return "Голодная собака — нужна еда"
	return "Погладить: %s" % GameState.dog_name()


func can_interact() -> bool:
	return bool(GameState.dog["alive"])


func interact(_p: Node) -> void:
	if not bool(GameState.dog["alive"]):
		GameState.msg("Она больше не дышит. Ты не смог её спасти.", "bad")
		return
	if float(GameState.dog["trust"]) < 18.0:
		var fed := GameState.feed_dog()
		if fed:
			SFX.play_at("bark", self, global_position, -6.0, 1.25)
			GameState.meet_dog()
			if String(GameState.dog["name"]) == "":
				_ask_name()
			_mode = "follow"
		else:
			_play_whine()
	else:
		GameState.pet_dog()
		_whine(-10.0, 1.4)


func _ask_name() -> void:
	var options: Array = []
	var names := ["Рекс", "Белка", "Дым", "Верный"]
	for candidate in names:
		var picked: String = candidate
		options.append({
			"text": "Назвать %s" % picked,
			"action": func() -> void: _set_name(picked),
		})
	options.append({
		"text": "Оставить без имени",
		"action": func() -> void: GameState.msg("Ты просто потрепал её по голове.", "info"),
	})
	GameState.ask(
		"Имя для собаки",
		"Она смотрит на тебя и ждёт. Кажется, ей всё равно, какое имя ты выберешь — главное, что теперь оно у неё есть.",
		options
	)


func _set_name(value: String) -> void:
	GameState.dog["name"] = value
	GameState.add_stat("morale", 12.0)
	GameState.dog_changed.emit()
	GameState.msg("Теперь её зовут %s." % value, "story")


## Заменить кличку (используется из паузы).
func rename(new_name: String) -> void:
	if not bool(GameState.dog["alive"]) or String(GameState.dog["name"]) == "":
		return
	GameState.dog["name"] = new_name
	GameState.dog_changed.emit()


func call_by_player() -> void:
	if not bool(GameState.dog["alive"]):
		return
	if float(GameState.dog["trust"]) >= 18.0:
		SFX.play_at("bark", self, global_position, -8.0, 1.1)
		GameState.msg("%s бежит к тебе." % GameState.dog_name().capitalize(), "good")
	else:
		GameState.msg("Собака не доверяет тебе настолько.", "warn")


func on_noise(pos: Vector3, radius: float) -> void:
	if not bool(GameState.dog["alive"]):
		return
	if global_position.distance_to(pos) < radius:
		if float(GameState.dog["trust"]) > 25.0:
			_bark()
			_tell_timer = 2.0


func _on_dog_changed() -> void:
	if name_label != null:
		name_label.text = String(GameState.dog["name"])
	if not bool(GameState.dog["alive"]) and not _dead_visual:
		_dead_visual = true
		_mode = "dead"
		if body_root != null:
			body_root.rotation.z = 1.35
			body_root.position.y = -0.15
		if name_label != null:
			name_label.text = String(GameState.dog["name"])
		remove_from_group("dog")


# =====================================================================
#  Поведение
# =====================================================================

func _physics_process(delta: float) -> void:
	if GameState.ending_id != "" and not GameState.free_play:
		return
	if not bool(GameState.dog["alive"]):
		return

	if _mode == "wait" and float(GameState.dog["trust"]) >= 18.0:
		_mode = "follow"

	_bark_cooldown = maxf(0.0, _bark_cooldown - delta)
	_bite_cooldown = maxf(0.0, _bite_cooldown - delta)
	_think_timer -= delta
	_tell_timer = maxf(0.0, _tell_timer - delta)
	_search_timer -= delta

	var target_pos := global_position

	match _mode:
		"wait":
			_whine_timer -= delta
			if _whine_timer <= 0.0:
				var hunger := 1.0 - clampf(float(GameState.dog["food"]) / 100.0, 0.0, 1.0)
				_whine_timer = lerpf(9.0, 3.5, hunger) + randf_range(0.0, 2.0)
				_play_whine()
			if player != null and global_position.distance_to(player.global_position) < 6.0 and not _met_dialog_shown:
				_met_dialog_shown = true
				GameState.msg("Собака скулит и прижимается к земле. Она очень голодная.", "story")
				GameState.meet_dog()
		"follow":
			_follow_behavior(delta)
			target_pos = global_position
		"attack":
			_attack_behavior(delta)
			target_pos = global_position

	# гравитация и движение
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0.0
	move_and_slide()

	if global_position.y < -5.0:
		global_position = Vector3(global_position.x, 1.2, global_position.z)

	# голод/здоровье
	GameState.dog_tick(delta, player != null and global_position.distance_to(player.global_position) < 12.0)

	# подобрать добычу
	if _search_timer <= 0.0 and _mode == "follow" and world != null and player != null:
		_search_timer = 26.0
		_sniff_loot()


func _follow_behavior(delta: float) -> void:
	if player == null:
		return
	var to_player := player.global_position - global_position
	var dist := Vector2(to_player.x, to_player.z).length()

	# догоняем, если отстали сильно
	if dist > 55.0:
		var behind := player.global_position + Vector3(0, 0, 4)
		global_position = behind
		velocity = Vector3.ZERO
		return

	# ночью держимся ближе
	var stop_dist := 2.2 if GameState.is_night() else 3.2

	# ищем врага
	var raider := _nearest_raider(9.0)
	if raider != null and float(GameState.dog["trust"]) > 35.0:
		_target = raider
		_mode = "attack"
		return

	if _target != null and (not is_instance_valid(_target) or (_target.has_method("is_alive") and not bool(_target.call("is_alive")))):
		_target = null
		_mode = "follow"

	if dist > stop_dist:
		var dir := Vector3(to_player.x, 0.0, to_player.z).normalized()
		var speed := 5.4 if dist > 8.0 else 3.4
		var avoid := _avoid_direction(dir)
		velocity.x = move_toward(velocity.x, avoid.x * speed, 22.0 * delta)
		velocity.z = move_toward(velocity.z, avoid.z * speed, 22.0 * delta)
		if dir.length() > 0.01:
			var yaw := atan2(dir.x, dir.z)
			rotation.y = lerp_angle(rotation.y, yaw, delta * 6.0)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 18.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 18.0 * delta)

	# предупреждение о грабителях
	if _bark_cooldown <= 0.0:
		var nearby := _nearest_raider(26.0)
		if nearby != null:
			_bark_cooldown = 4.0
			_bark()
			if _tell_timer <= 0.0:
				_tell_timer = 8.0
				var dir_text := _direction_text(nearby.global_position - global_position)
				GameState.msg("%s глухо рычит и смотрит %s. Там люди." % [GameState.dog_name().capitalize(), dir_text], "warn")


func _attack_behavior(delta: float) -> void:
	if _target == null or not is_instance_valid(_target):
		_mode = "follow"
		return
	if _target.has_method("is_alive") and not bool(_target.call("is_alive")):
		_target = null
		_mode = "follow"
		return
	var to_target: Vector3 = _target.global_position - global_position
	var dist := Vector2(to_target.x, to_target.z).length()
	if dist > 22.0:
		_target = null
		_mode = "follow"
		return
	if dist > 1.5:
		var dir := Vector3(to_target.x, 0.0, to_target.z).normalized()
		velocity.x = move_toward(velocity.x, dir.x * 6.2, 26.0 * delta)
		velocity.z = move_toward(velocity.z, dir.z * 6.2, 26.0 * delta)
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), delta * 8.0)
		if _bark_cooldown <= 0.0:
			_bark()
			_bark_cooldown = 2.5
	else:
		velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
		if _bite_cooldown <= 0.0:
			_bite_cooldown = 1.1
			_target.call("take_damage", 11.0, global_position, Vector3.ZERO, false)
			SFX.play_at("bark", self, global_position, -4.0, 0.9)
			GameState.msg("%s вцепилась в него!" % GameState.dog_name().capitalize(), "good")


func _nearest_raider(max_dist: float) -> Node3D:
	var best: Node3D = null
	var best_dist := max_dist
	for raider in get_tree().get_nodes_in_group("raiders"):
		if not is_instance_valid(raider):
			continue
		if raider.has_method("is_alive") and not raider.is_alive():
			continue
		var d := global_position.distance_to(raider.global_position)
		if d < best_dist:
			best_dist = d
			best = raider
	return best


func _avoid_direction(dir: Vector3) -> Vector3:
	var from := global_position + Vector3(0, 0.5, 0)
	var query := PhysicsRayQueryParameters3D.create(from, from + dir * 2.0)
	query.exclude = [get_rid()]
	query.collision_mask = 1
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return dir
	return (dir + Vector3(dir.z, 0.0, -dir.x) * 0.9).normalized()


func _sniff_loot() -> void:
	if world == null or player == null:
		return
	var node: LootNode = world.nearest_container(player.global_position, 30.0)
	if node == null:
		return
	var dir_text := _direction_text(node.global_position - player.global_position)
	GameState.msg("%s тянет тебя %s — там что-то есть." % [GameState.dog_name().capitalize(), dir_text], "good")


func _direction_text(offset: Vector3) -> String:
	var dir := Vector2(offset.x, offset.z).normalized()
	if absf(dir.x) > absf(dir.y):
		return "на восток" if dir.x > 0.0 else "на запад"
	return "на юг" if dir.y > 0.0 else "на север"


func _bark() -> void:
	SFX.play_at("bark", self, global_position, -6.0, randf_range(0.95, 1.1))


## Скулёж слышно тем тише, чем дальше собака от игрока.
func _whine(near_db: float, pitch: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	var dist := global_position.distance_to(player.global_position)
	if dist > 60.0:
		return
	var t := clampf(dist / 60.0, 0.0, 1.0)
	var volume := lerpf(near_db, near_db - 32.0, t)
	var chained := SFX.play_at("whine", self, global_position, volume, pitch)
	if chained != null:
		chained.unit_size = 8.0
		chained.max_distance = 60.0


func _play_whine() -> void:
	_whine(-3.0, randf_range(0.95, 1.05))


# =====================================================================
#  Урон
# =====================================================================

func take_damage(amount: float, _from: Vector3 = Vector3.ZERO, _dir: Vector3 = Vector3.ZERO, _is_gun: bool = false) -> void:
	if not bool(GameState.dog["alive"]):
		return
	GameState.damage_dog(amount)
	_whine(-3.0, 1.15)
	_tell_timer = 2.0


func is_alive() -> bool:
	return bool(GameState.dog["alive"])

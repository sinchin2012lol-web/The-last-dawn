extends CharacterBody3D
class_name Raider
## Грабитель. Не всегда нужно стрелять: можно спрятаться или уйти.

const GRAVITY := 20.0

var player: Player
var world: WorldBuilder
var health := 55.0

var state := "patrol"   # patrol / chase / dead
var home := Vector3.ZERO
var aggression := 1.0

var _body: Node3D
var _shoot_cd := 2.0
var _think := 0.0
var _wander := Vector3.ZERO
var _wander_timer := 0.0
var _lost_timer := 0.0
var _loot_dropped := false
var _hurt_flash := 0.0
var _materials: Array = []


func _ready() -> void:
	add_to_group("raiders")
	collision_layer = 4
	collision_mask = 1

	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.34
	capsule.height = 1.7
	shape.shape = capsule
	shape.position = Vector3(0, 0.85, 0)
	add_child(shape)
	_build_body()


func setup(player_ref: Player, world_ref: WorldBuilder, center: Vector3, aggr: float = 1.0) -> void:
	player = player_ref
	world = world_ref
	home = center
	_wander = center
	aggression = aggr
	global_position = center


func _build_body() -> void:
	_body = Node3D.new()
	add_child(_body)
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(0.18, 0.17, 0.16)
	cloth.roughness = 1.0
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.55, 0.42, 0.33)
	skin.roughness = 0.9
	var mask := StandardMaterial3D.new()
	mask.albedo_color = Color(0.32, 0.1, 0.1)
	mask.roughness = 1.0
	_materials = [cloth, skin, mask]

	_part(Vector3(0.52, 0.72, 0.3), Vector3(0, 1.15, 0), cloth)
	_part(Vector3(0.26, 0.3, 0.26), Vector3(0, 1.66, 0), skin)
	_part(Vector3(0.28, 0.12, 0.08), Vector3(0, 1.6, 0.14), mask)
	_part(Vector3(0.16, 0.62, 0.18), Vector3(-0.34, 1.18, 0), cloth)
	_part(Vector3(0.16, 0.62, 0.18), Vector3(0.34, 1.18, 0), cloth)
	_part(Vector3(0.2, 0.8, 0.22), Vector3(-0.14, 0.42, 0), cloth)
	_part(Vector3(0.2, 0.8, 0.22), Vector3(0.14, 0.42, 0), cloth)
	_part(Vector3(0.5, 0.42, 0.26), Vector3(0, 1.0, -0.02), cloth)


func _part(size: Vector3, pos: Vector3, mat: Material) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = mat
	mesh.position = pos
	_body.add_child(mesh)


func is_alive() -> bool:
	return state != "dead"


func hear_noise(pos: Vector3) -> void:
	if state == "dead":
		return
	if state != "chase":
		state = "chase"
		_wander = pos
		lost_timer_reset()


func lost_timer_reset() -> void:
	_lost_timer = 0.0


func _physics_process(delta: float) -> void:
	if state == "dead":
		return
	if GameState.ending_id != "" and not GameState.free_play:
		return

	_shoot_cd = maxf(0.0, _shoot_cd - delta)
	_think -= delta
	_hurt_flash = maxf(0.0, _hurt_flash - delta)
	if _hurt_flash <= 0.0 and _materials.size() > 0:
		_materials[0].albedo_color = Color(0.18, 0.17, 0.16)

	if player == null or not is_instance_valid(player):
		return

	var to_player := player.global_position - global_position
	var dist := Vector2(to_player.x, to_player.z).length()
	var sees := _can_see_player(dist)

	if state != "chase":
		if sees and (dist < 7.0 or (dist < 26.0 and player.get_noise_level() > 0.35) or (dist < 38.0 and player.flash_on)):
			state = "chase"
			_lost_timer = 0.0
			GameState.msg("Тебя заметили. Не стой на месте.", "bad")
			SFX.play_at("bark", self, global_position, -14.0, 0.6)
	else:
		if sees:
			_lost_timer = 0.0
		else:
			_lost_timer += delta
			if _lost_timer > 9.0:
				state = "patrol"
				GameState.msg("Кажется, они потеряли тебя.", "good")

	var move_dir := Vector3.ZERO
	if state == "chase":
		if dist > 2.0:
			move_dir = Vector3(to_player.x, 0, to_player.z).normalized()
		if dist < 14.0 and sees and _shoot_cd <= 0.0:
			_shoot_at_player(dist)
		elif dist < 2.2 and _shoot_cd <= 0.0:
			_shoot_cd = 1.5
			player.take_damage(13.0, global_position)
			SFX.play_at("hurt", self, global_position, -10.0, 0.8)
	else:
		_wander_timer -= delta
		if _wander_timer <= 0.0:
			_wander_timer = randf_range(4.0, 9.0)
			var angle := randf_range(0.0, TAU)
			var radius := randf_range(3.0, 18.0)
			_wander = home + Vector3(cos(angle) * radius, 0, sin(angle) * radius)
		var to_wander := _wander - global_position
		if Vector2(to_wander.x, to_wander.z).length() > 1.5:
			move_dir = Vector3(to_wander.x, 0, to_wander.z).normalized()

	if move_dir.length() > 0.01:
		var avoid := _avoid(move_dir)
		var speed := 4.6 if state == "chase" else 1.7
		velocity.x = move_toward(velocity.x, avoid.x * speed, 14.0 * delta)
		velocity.z = move_toward(velocity.z, avoid.z * speed, 14.0 * delta)
		rotation.y = lerp_angle(rotation.y, atan2(avoid.x, avoid.z), delta * 7.0)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	move_and_slide()

	if global_position.y < -5.0:
		global_position = home + Vector3(0, 1.0, 0)


func _can_see_player(dist: float) -> bool:
	if dist > 45.0:
		return false
	var from := global_position + Vector3(0, 1.5, 0)
	var to := player.global_position + Vector3(0, 1.2, 0)
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [get_rid()]
	query.collision_mask = 1
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty()


func _shoot_at_player(dist: float) -> void:
	_shoot_cd = randf_range(1.2, 2.0) / maxf(aggression, 0.5)
	SFX.play_at("shot", self, global_position, -6.0, randf_range(1.0, 1.1))
	var hit_chance := clampf(0.62 - dist * 0.025, 0.12, 0.6)
	if randf() < hit_chance:
		var dmg := randf_range(6.0, 12.0) * float(GameState.difficulty_cfg().get("raiders", 1.0))
		player.take_damage(dmg, global_position)
		GameState.msg("Пуля чиркнула рядом. Больно.", "bad")
	else:
		GameState.msg("Он стреляет и промахивается.", "warn")


func _avoid(dir: Vector3) -> Vector3:
	var from := global_position + Vector3(0, 0.9, 0)
	var query := PhysicsRayQueryParameters3D.create(from, from + dir * 2.2)
	query.exclude = [get_rid()]
	query.collision_mask = 1
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return dir
	return (dir + Vector3(dir.z, 0, -dir.x) * 1.1).normalized()


func take_damage(amount: float, from: Vector3 = Vector3.ZERO, _dir: Vector3 = Vector3.ZERO, _is_gun: bool = false) -> void:
	if state == "dead":
		return
	health -= amount
	state = "chase"
	_lost_timer = 0.0
	_hurt_flash = 0.15
	if _materials.size() > 0:
		_materials[0].albedo_color = Color(0.45, 0.1, 0.1)
	if health <= 0.0:
		_die(from)


func _die(_from: Vector3) -> void:
	state = "dead"
	remove_from_group("raiders")
	if _body != null:
		_body.rotation.z = 1.45
		_body.position.y = -0.55
	velocity = Vector3.ZERO
	collision_layer = 0
	collision_mask = 0
	GameState.msg("Он упал. Ты стоишь и слушаешь, как стучит собственное сердце.", "story")
	if world != null and not _loot_dropped:
		_loot_dropped = true
		world.spawn_loot_bag(global_position + Vector3(0.4, 0, 0.2), "raider")

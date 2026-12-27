extends CharacterBody3D
class_name Player
## Десятилетний мальчик: ходит, крадётся, ищет припасы, стреляет.

const WALK_SPEED := 3.6
const SPRINT_SPEED := 6.2
const CROUCH_SPEED := 1.8
const JUMP_VELOCITY := 5.2
const GRAVITY := 20.0
const HEAD_Y := 1.45
const INTERACT_DIST := 3.2

var main: Node
var world: WorldBuilder

var camera: Camera3D
var flashlight: SpotLight3D
var interact_ray: RayCast3D
var muzzle: OmniLight3D

var control_enabled := true
var pitch := 0.0

var prompt_text := ""
var prompt_target: Object = null

var searching: LootNode = null
var search_left := 0.0
var search_total := 1.0

var battery := 100.0
var flash_on := false

var indoors := false
var near_fire := false
var wet := false
var clothing_warmth := 0.0

var _step_timer := 0.0
var _shake := 0.0
var _bob := 0.0
var _slow_timer := 0.0
var _clothing_timer := 0.0
var _weapon_cooldown := 0.0
var _hurt_cooldown := 0.0
var _is_moving := false
var _is_sprinting := false


func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 0.4

	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.34
	capsule.height = 1.55
	shape.shape = capsule
	shape.position = Vector3(0, 0.82, 0)
	add_child(shape)

	camera = Camera3D.new()
	camera.position = Vector3(0, HEAD_Y, 0)
	camera.fov = GameState.fov
	camera.far = 1600.0
	add_child(camera)

	flashlight = SpotLight3D.new()
	flashlight.light_color = Color(1.0, 0.95, 0.82)
	flashlight.light_energy = 0.0
	flashlight.spot_range = 28.0
	flashlight.spot_angle = 26.0
	flashlight.spot_attenuation = 1.2
	flashlight.rotation_degrees = Vector3(-4.0, 0.0, 0.0)
	flashlight.position = Vector3(0.12, -0.12, -0.2)
	camera.add_child(flashlight)

	muzzle = OmniLight3D.new()
	muzzle.light_color = Color(1.0, 0.8, 0.45)
	muzzle.light_energy = 0.0
	muzzle.omni_range = 9.0
	muzzle.position = Vector3(0.1, -0.05, -0.6)
	camera.add_child(muzzle)

	interact_ray = RayCast3D.new()
	interact_ray.target_position = Vector3(0, 0, -INTERACT_DIST)
	interact_ray.collision_mask = 1
	interact_ray.collide_with_areas = false
	interact_ray.enabled = true
	camera.add_child(interact_ray)


func set_control(value: bool) -> void:
	control_enabled = value
	velocity = Vector3.ZERO
	prompt_text = ""
	prompt_target = null
	searching = null


func teleport(pos: Vector3) -> void:
	global_position = pos + Vector3(0, 0.2, 0)
	velocity = Vector3.ZERO


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


# =====================================================================
#  Ввод
# =====================================================================

func _unhandled_input(event: InputEvent) -> void:
	if not control_enabled:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		var sens := GameState.mouse_sensitivity * 3.0
		rotate_y(-deg_to_rad(motion.relative.x * sens))
		var dy := motion.relative.y * sens
		if GameState.invert_y:
			dy = -dy
		pitch = clampf(pitch - dy, -85.0, 85.0)
		camera.rotation_degrees.x = pitch
	elif event.is_action_pressed("flashlight"):
		_toggle_flashlight()
	elif event.is_action_pressed("interact"):
		_do_interact()
	elif event.is_action_pressed("quick_use"):
		GameState.quick_use()
	elif event.is_action_pressed("reload"):
		_check_weapon()
	elif event.is_action_pressed("call_dog"):
		_call_dog()


func _toggle_flashlight() -> void:
	if not GameState.has_item("flashlight"):
		GameState.msg("У тебя нет фонарика.", "bad")
		return
	if battery <= 0.0:
		if GameState.has_item("batteries"):
			GameState.remove_item("batteries", 1)
			battery = 100.0
			GameState.msg("Ты вставил новые батарейки.", "good")
		else:
			GameState.msg("Батарейка села. Нужны новые.", "bad")
			return
	flash_on = not flash_on
	flashlight.light_energy = 4.5 if flash_on else 0.0
	SFX.play("click", -12.0)


func _check_weapon() -> void:
	if not GameState.has_weapon():
		GameState.msg("Оружия нет. Найди нож или пистолет.", "warn")
		return
	var data := ItemsDB.item(GameState.equipped)
	var ammo_id := String(data.get("ammo", ""))
	if ammo_id == "":
		GameState.msg("В руке: %s (ближний бой)." % ItemsDB.item_name(GameState.equipped))
	else:
		GameState.msg("В руке: %s. Патронов: %d." % [ItemsDB.item_name(GameState.equipped), GameState.item_count(ammo_id)])


func _call_dog() -> void:
	var dog := get_tree().get_first_node_in_group("dog")
	if dog == null:
		return
	if dog.has_method("call_by_player"):
		dog.call_by_player()


# =====================================================================
#  Передвижение
# =====================================================================

func _physics_process(delta: float) -> void:
	_update_slow_state(delta)

	var input_vec := Vector2.ZERO
	if control_enabled and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		input_vec = Input.get_vector("move_left", "move_right", "move_forward", "move_back")

	var direction := (transform.basis * Vector3(input_vec.x, 0.0, input_vec.y))
	if direction.length() > 1.0:
		direction = direction.normalized()

	var crouching := control_enabled and Input.is_action_pressed("crouch")
	var want_sprint := control_enabled and Input.is_action_pressed("sprint") and not crouching and input_vec.length() > 0.1
	var can_sprint := float(GameState.stats["energy"]) > 4.0 and not GameState.sick
	_is_sprinting = want_sprint and can_sprint

	var speed := WALK_SPEED
	if crouching:
		speed = CROUCH_SPEED
	elif _is_sprinting:
		speed = SPRINT_SPEED
	speed *= GameState.cold_slowdown()
	if GameState.sick:
		speed *= 0.92

	var target := direction * speed
	var accel := 12.0 if is_on_floor() else 3.0
	velocity.x = move_toward(velocity.x, target.x, accel * delta * 4.0)
	velocity.z = move_toward(velocity.z, target.z, accel * delta * 4.0)
	if direction.length() < 0.05 and is_on_floor():
		velocity.x = move_toward(velocity.x, 0.0, accel * delta * 4.0)
		velocity.z = move_toward(velocity.z, 0.0, accel * delta * 4.0)

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif control_enabled and Input.is_action_pressed("jump") and not crouching:
		velocity.y = JUMP_VELOCITY

	move_and_slide()

	_is_moving = Vector2(velocity.x, velocity.z).length() > 0.6
	_update_footsteps(delta, crouching)

	if global_position.y < -8.0:
		global_position = Vector3(global_position.x, 2.0, global_position.z)
		velocity = Vector3.ZERO

	# показатели выживания
	if control_enabled:
		var ctx := {
			"indoors": indoors,
			"near_fire": near_fire,
			"moving": _is_moving,
			"sprinting": _is_sprinting,
			"clothing_warmth": clothing_warmth,
			"wet": wet,
			"sleeping": false,
			"shelter_level": GameState.shelter["level"],
		}
		GameState.tick(delta, ctx)

	if flash_on:
		battery = maxf(0.0, battery - delta * 0.28)
		if battery <= 0.0:
			flash_on = false
			flashlight.light_energy = 0.0
			GameState.msg("Фонарик погас.", "warn")

	_weapon_cooldown = maxf(0.0, _weapon_cooldown - delta)
	_hurt_cooldown = maxf(0.0, _hurt_cooldown - delta)

	_update_camera_effects(delta)
	_update_prompt()
	_update_search(delta)

	if control_enabled and Input.is_action_pressed("shoot"):
		try_shoot()


func _update_footsteps(delta: float, crouching: bool) -> void:
	if _is_moving and is_on_floor():
		_step_timer -= delta * (1.9 if _is_sprinting else 1.0)
		if _step_timer <= 0.0:
			_step_timer = 0.55
			var vol := -18.0 if crouching else -12.0
			SFX.play("step", vol, randf_range(0.9, 1.1))
	else:
		_step_timer = minf(_step_timer, 0.12)


func _update_camera_effects(delta: float) -> void:
	_shake = maxf(0.0, _shake - delta * 1.9)
	if _is_moving and is_on_floor():
		_bob += delta * (10.0 if _is_sprinting else 7.0)
	else:
		_bob = lerpf(_bob, 0.0, delta * 4.0)
	var bob_y := sin(_bob) * 0.028
	var shake_x := randf_range(-1.0, 1.0) * _shake * 0.12
	var shake_y := randf_range(-1.0, 1.0) * _shake * 0.12
	camera.position = Vector3(shake_x, HEAD_Y + bob_y + shake_y, 0.0)
	camera.rotation_degrees.z = sin(_bob * 0.5) * 0.6 + randf_range(-1.0, 1.0) * _shake * 1.2


func _update_slow_state(delta: float) -> void:
	_slow_timer -= delta
	if _slow_timer > 0.0 and _clothing_timer > 0.0:
		return
	_slow_timer = 0.25

	var from := camera.global_position
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, 4.0, 0))
	query.exclude = [get_rid()]
	query.collision_mask = 1
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	indoors = not hit.is_empty()

	near_fire = false
	if world != null:
		near_fire = world.nearest_fire_distance(global_position) < 5.5

	wet = (GameState.weather == "rain" or GameState.weather == "storm") and not indoors

	_clothing_timer -= delta
	if _clothing_timer <= 0.0:
		_clothing_timer = 1.0
		var warmth := 0.0
		for entry in GameState.inventory:
			var data: Dictionary = ItemsDB.item(String(entry.get("id", "")))
			warmth += float(data.get("warmth_passive", 0.0)) * minf(float(entry.get("count", 1)), 1.0)
		clothing_warmth = warmth


# =====================================================================
#  Взаимодействие
# =====================================================================

func _update_prompt() -> void:
	prompt_text = ""
	prompt_target = null
	if not control_enabled:
		return
	interact_ray.force_raycast_update()
	if not interact_ray.is_colliding():
		return
	var collider = interact_ray.get_collider()
	if collider == null:
		return
	if collider.has_method("interact_prompt"):
		prompt_text = String(collider.interact_prompt())
		prompt_target = collider


func _do_interact() -> void:
	if search_targeting():
		return
	_update_prompt()
	if prompt_target == null:
		return
	var target = prompt_target
	if target is LootNode:
		var loot := target as LootNode
		if loot.can_interact():
			_begin_search(loot)
		else:
			GameState.msg(loot.interact_prompt(), "warn")
	elif target.has_method("interact"):
		target.interact(self)


func search_targeting() -> bool:
	return searching != null


func _begin_search(node: LootNode) -> void:
	searching = node
	search_total = node.search_time
	search_left = search_total
	GameState.msg("Ты обыскиваешь %s..." % node.display_name, "info")
	SFX.play("click", -16.0)


func _update_search(delta: float) -> void:
	if searching == null:
		return
	if not is_instance_valid(searching) or searching.global_position.distance_to(global_position) > INTERACT_DIST + 1.0:
		searching = null
		return
	if _is_moving:
		searching = null
		GameState.msg("Ты отвлёкся.", "warn")
		return
	search_left -= delta
	if search_left <= 0.0:
		var node := searching
		searching = null
		var left := node.take_contents()
		if not left.is_empty():
			GameState.msg("Что-то не влезло в рюкзак. Осталось в %s." % node.display_name, "warn")
		else:
			GameState.msg("%s обыскан." % node.display_name, "good")


# =====================================================================
#  Бой
# =====================================================================

func try_shoot() -> void:
	if _weapon_cooldown > 0.0 or GameState.ending_id != "":
		return
	var weapon := GameState.equipped
	var data := ItemsDB.item(weapon)
	if data.is_empty() or not GameState.has_weapon():
		GameState.msg("Тебе нужно оружие.", "warn")
		_weapon_cooldown = 0.6
		return

	var kind := String(data.get("kind", ""))
	if kind == "weapon":
		var ammo_id := String(data.get("ammo", ""))
		if ammo_id == "" or not GameState.has_item(ammo_id):
			GameState.msg("Патронов нет.", "bad")
			_weapon_cooldown = 0.8
			return
		GameState.remove_item(ammo_id, 1)
		_weapon_cooldown = 0.65
		_fire_ray(float(data.get("damage", 30.0)), 90.0, true)
		muzzle.light_energy = 7.0
		SFX.play("shot", -3.0, randf_range(0.95, 1.05))
		shake(0.7)
		emit_noise(65.0)
		var t := get_tree().create_timer(0.06)
		t.timeout.connect(func() -> void:
			if is_instance_valid(muzzle):
				muzzle.light_energy = 0.0)
	elif kind == "melee":
		_weapon_cooldown = 0.5
		_fire_ray(float(data.get("damage", 15.0)), 2.4, false)
		SFX.play("step", -6.0, 0.7)
		emit_noise(10.0)


func _fire_ray(damage: float, distance: float, is_gun: bool) -> void:
	var from := camera.global_position
	var to := from + (-camera.global_transform.basis.z) * distance
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [get_rid()]
	query.collision_mask = 1 | 4
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var collider = hit.get("collider", null)
	if collider == null:
		return
	if collider.has_method("take_damage"):
		var dir := (-camera.global_transform.basis.z).normalized()
		collider.take_damage(damage, from, dir, is_gun)
		if not is_gun and collider.has_method("is_alive") and not collider.is_alive():
			GameState.msg("Он больше не встанет. Ты стараешься не смотреть.", "bad")


func emit_noise(radius: float) -> void:
	for raider in get_tree().get_nodes_in_group("raiders"):
		if is_instance_valid(raider) and raider.global_position.distance_to(global_position) < radius:
			if raider.has_method("hear_noise"):
				raider.hear_noise(global_position)
	var dog := get_tree().get_first_node_in_group("dog")
	if dog != null and is_instance_valid(dog) and dog.has_method("on_noise"):
		dog.on_noise(global_position, radius)


func take_damage(amount: float, _from: Vector3 = Vector3.ZERO, _dir: Vector3 = Vector3.ZERO, _is_gun: bool = false) -> void:
	if _hurt_cooldown > 0.0:
		return
	_hurt_cooldown = 0.35
	var mitigated := amount * float(GameState.difficulty_cfg().get("damage", 1.0))
	GameState.damage(mitigated, "грабитель")
	GameState.damage_taken.emit(mitigated)
	SFX.play("hurt", -4.0)
	shake(1.1)
	GameState.add_stat("morale", -3.0)


func get_noise_level() -> float:
	if not _is_moving:
		return 0.0
	if _is_sprinting:
		return 1.0
	if Input.is_action_pressed("crouch"):
		return 0.15
	return 0.5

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
var flash_spill: OmniLight3D
var flash_model: Node3D
var _lens_mat: StandardMaterial3D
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
var flash_on := true

var sleep_pose := 0.0   # 0 — стоит, 1 — лежит (пробуждение)
var indoors := false
var near_fire := false
var wet := false
var clothing_warmth := 0.0

const STEP_VARIANTS := {"stone": 3, "grass": 2, "wood": 2, "water": 1, "rubble": 2}

var _step_timer := 0.0
var _breath_timer := 2.5
var _pant_timer := 0.0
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
	var attributes := CameraAttributesPractical.new()
	attributes.auto_exposure_enabled = true
	attributes.auto_exposure_min_sensitivity = 55.0
	attributes.auto_exposure_max_sensitivity = 1100.0
	attributes.auto_exposure_speed = 1.8
	attributes.auto_exposure_scale = 0.9
	camera.attributes = attributes
	add_child(camera)

	flashlight = SpotLight3D.new()
	flashlight.light_color = Color(1.0, 0.95, 0.84)
	flashlight.light_energy = 0.0
	flashlight.spot_range = 46.0
	flashlight.spot_angle = 33.0
	flashlight.spot_angle_attenuation = 0.85
	flashlight.spot_attenuation = 0.7
	flashlight.light_specular = 0.5
	flashlight.shadow_enabled = true
	flashlight.shadow_bias = 0.03
	flashlight.shadow_blur = 1.5
	flashlight.rotation_degrees = Vector3(-4.0, 0.0, 0.0)
	flashlight.position = Vector3(0.14, -0.1, -0.1)
	camera.add_child(flashlight)

	# ближний подсвет: чтобы фонарь читался и вплотную к стенам
	flash_spill = OmniLight3D.new()
	flash_spill.light_color = Color(1.0, 0.92, 0.78)
	flash_spill.light_energy = 0.0
	flash_spill.omni_range = 4.5
	flash_spill.omni_attenuation = 1.6
	flash_spill.position = Vector3(0.0, -0.05, -0.3)
	camera.add_child(flash_spill)

	_build_flash_model()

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

	if GameState.has_item("flashlight"):
		flash_on = true
		flashlight.light_energy = 6.5
		flash_spill.light_energy = 0.55
	_set_flash_visuals()


## Фонарь в руке: корпус, отражатель, светящаяся линза.
func _build_flash_model() -> void:
	flash_model = Node3D.new()
	flash_model.position = Vector3(0.3, -0.24, -0.48)
	flash_model.rotation = Vector3(-0.1, 0.16, 0.06)
	camera.add_child(flash_model)

	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.16, 0.17, 0.18)
	metal.metallic = 0.75
	metal.roughness = 0.42

	var body := MeshInstance3D.new()
	var bcyl := CylinderMesh.new()
	bcyl.top_radius = 0.032
	bcyl.bottom_radius = 0.036
	bcyl.height = 0.2
	bcyl.radial_segments = 12
	body.mesh = bcyl
	body.material_override = metal
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.rotation = Vector3(PI * 0.5, 0, 0)
	body.position = Vector3(0, 0, 0.02)
	flash_model.add_child(body)

	var head := MeshInstance3D.new()
	var hcyl := CylinderMesh.new()
	hcyl.top_radius = 0.052
	hcyl.bottom_radius = 0.036
	hcyl.height = 0.07
	hcyl.radial_segments = 14
	head.mesh = hcyl
	head.material_override = metal
	head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.rotation = Vector3(-PI * 0.5, 0, 0)
	head.position = Vector3(0, 0, -0.1)
	flash_model.add_child(head)

	var grip := MeshInstance3D.new()
	var gbox := BoxMesh.new()
	gbox.size = Vector3(0.045, 0.09, 0.05)
	grip.mesh = gbox
	grip.material_override = TextureLib.metal(true)
	grip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grip.position = Vector3(0, -0.06, 0.05)
	flash_model.add_child(grip)

	_lens_mat = StandardMaterial3D.new()
	_lens_mat.albedo_color = Color(1.0, 0.96, 0.86)
	_lens_mat.emission_enabled = true
	_lens_mat.emission = Color(1.0, 0.95, 0.82)
	_lens_mat.emission_energy_multiplier = 2.4
	_lens_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var lens := MeshInstance3D.new()
	var lcyl := CylinderMesh.new()
	lcyl.top_radius = 0.048
	lcyl.bottom_radius = 0.048
	lcyl.height = 0.012
	lcyl.radial_segments = 14
	lens.mesh = lcyl
	lens.material_override = _lens_mat
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lens.rotation = Vector3(PI * 0.5, 0, 0)
	lens.position = Vector3(0, 0, -0.135)
	flash_model.add_child(lens)
	flash_model.visible = flash_on


func _set_flash_visuals() -> void:
	if flash_model != null:
		flash_model.visible = flash_on
	if _lens_mat != null:
		_lens_mat.emission_energy_multiplier = 2.4 if flash_on else 0.0


func set_control(value: bool) -> void:
	control_enabled = value
	velocity = Vector3.ZERO
	prompt_text = ""
	prompt_target = null
	searching = null


## Поворот камеры по вертикали из кода (сценарии, пробуждение).
func set_pitch(value: float) -> void:
	pitch = clampf(value, -85.0, 85.0)
	if camera != null:
		camera.rotation_degrees.x = pitch


## Поза «лежит»: камера у самой кровати, голова завалена набок.
func set_sleep_pose(value: float) -> void:
	sleep_pose = clampf(value, 0.0, 1.0)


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
	flashlight.light_energy = 6.5 if flash_on else 0.0
	flash_spill.light_energy = 0.55 if flash_on else 0.0
	_set_flash_visuals()
	SFX.play("click", -12.0)
	GameState.msg("Фонарик %s. Заряд: %d%%." % ["включён" if flash_on else "выключен", int(battery)], "info")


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
	_update_breathing(delta)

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
		battery = maxf(0.0, battery - delta * 0.055)
		if battery <= 0.0:
			if GameState.has_item("batteries"):
				GameState.remove_item("batteries", 1)
				battery = 100.0
				GameState.msg("Фонарик погас — ты на ходу вставил новую батарейку.", "good")
			else:
				flash_on = false
				flashlight.light_energy = 0.0
				flash_spill.light_energy = 0.0
				_set_flash_visuals()
				GameState.msg("Фонарик погас. Нужны батарейки.", "warn")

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
			_step_timer = 0.42 if _is_sprinting else 0.55
			var surface := _surface_under()
			var variants := int(STEP_VARIANTS.get(surface, 2))
			SFX.play("step_%s_%d" % [surface, randi_range(1, variants)],
				-17.0 if crouching else -9.0, randf_range(0.92, 1.08))
			if _is_sprinting:
				_pant_timer = maxf(_pant_timer, 2.5)
	else:
		_step_timer = minf(_step_timer, 0.12)


## Что под ногами: бетон, трава, дерево, вода или щебень.
func _surface_under() -> String:
	if global_position.y < -0.9:
		return "stone"
	if world != null:
		return world.surface_at(global_position)
	return "stone"


## Дыхание: спокойное, загнанное, от боли или от холода.
func _update_breathing(delta: float) -> void:
	_pant_timer = maxf(0.0, _pant_timer - delta)
	if not control_enabled:
		return
	_breath_timer -= delta
	if _breath_timer > 0.0:
		return
	var health := float(GameState.stats["health"])
	var energy := float(GameState.stats["energy"])
	var warmth := float(GameState.stats["warmth"])
	var kind := "calm"
	var vol := -21.0
	var wait := randf_range(3.8, 5.4)
	if health < 40.0:
		kind = "hurt"
		vol = -12.0
		wait = randf_range(2.3, 3.2)
	elif _pant_timer > 0.0 or energy < 30.0:
		kind = "tired"
		vol = -14.0
		wait = randf_range(1.9, 2.8)
	elif warmth < 25.0:
		kind = "cold"
		vol = -16.0
		wait = randf_range(2.6, 3.6)
	SFX.play("breath_" + kind, vol, randf_range(0.96, 1.04))
	_breath_timer = wait


func _update_camera_effects(delta: float) -> void:
	_shake = maxf(0.0, _shake - delta * 1.9)
	if _is_moving and is_on_floor():
		_bob += delta * (10.0 if _is_sprinting else 7.0)
	else:
		_bob = lerpf(_bob, 0.0, delta * 4.0)
	var bob_y := sin(_bob) * 0.028
	var shake_x := randf_range(-1.0, 1.0) * _shake * 0.12
	var shake_y := randf_range(-1.0, 1.0) * _shake * 0.12
	camera.position = Vector3(shake_x, HEAD_Y + bob_y + shake_y - sleep_pose * 1.02, 0.0)
	camera.rotation_degrees.z = sin(_bob * 0.5) * 0.6 + randf_range(-1.0, 1.0) * _shake * 1.2 - sleep_pose * 24.0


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

## Клик ЛКМ по предмету с методом on_click (записка, окно, инструмент).
func _try_click_interact() -> bool:
	if not control_enabled or camera == null:
		return false
	interact_ray.force_raycast_update()
	if not interact_ray.is_colliding():
		return false
	var collider = interact_ray.get_collider()
	if collider != null and collider.has_method("on_click"):
		var handled: bool = bool(collider.on_click(self))
		if handled:
			_weapon_cooldown = maxf(_weapon_cooldown, 0.45)
		return handled
	return false


func try_shoot() -> void:
	if _weapon_cooldown > 0.0 or GameState.ending_id != "":
		return
	if _try_click_interact():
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
	SFX.play("breath_hurt", -6.0, randf_range(0.95, 1.05))
	_breath_timer = 1.6
	_pant_timer = maxf(_pant_timer, 3.5)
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

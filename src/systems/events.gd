extends Node
class_name EventSystem
## Случайные события: обстрелы, ночные налёты, встречи, находки.

var main: Node
var player: Player
var world: WorldBuilder

var _rng := RandomNumberGenerator.new()
var _shell_timer := 220.0
var _raid_timer := 420.0
var _small_timer := 200.0
var _shelling := false
var _quiet_until := 0.0


func setup(main_ref: Node, player_ref: Player, world_ref: WorldBuilder) -> void:
	main = main_ref
	player = player_ref
	world = world_ref
	_rng.randomize()


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	if GameState.ending_id != "" and not GameState.free_play:
		return
	if GameState.play_time < _quiet_until:
		return

	_shell_timer -= delta
	if _shell_timer <= 0.0 and not _shelling:
		var diff := float(GameState.difficulty_cfg().get("raiders", 1.0))
		_shell_timer = _rng.randf_range(230.0, 420.0) / maxf(diff, 0.5)
		_start_shelling()

	_raid_timer -= delta
	if _raid_timer <= 0.0:
		_raid_timer = _rng.randf_range(240.0, 460.0)
		_try_raid()

	_small_timer -= delta
	if _small_timer <= 0.0:
		_small_timer = _rng.randf_range(120.0, 260.0)
		_small_event()


# =====================================================================
#  Обстрел
# =====================================================================

func _start_shelling() -> void:
	if _shelling:
		return
	_shelling = true
	GameState.msg("Где-то на севере бьют орудия. Воздух становится тяжёлым.", "bad")
	SFX.play("explosion", -18.0, 0.65)
	_quiet_until = GameState.play_time + 45.0
	_run_shelling(_rng.randi_range(3, 6))


func _run_shelling(count: int) -> void:
	for i in range(count):
		await get_tree().create_timer(_rng.randf_range(1.2, 2.6)).timeout
		if not is_instance_valid(player) or GameState.ending_id != "":
			break
		_explode_near_player()
	_shelling = false


func _explode_near_player() -> void:
	if world == null:
		return
	var pos := world.random_spawn_point(player.global_position, 14.0, 62.0)
	SFX.play_at("explosion", world, pos, 2.0, _rng.randf_range(0.9, 1.1))
	var dist := pos.distance_to(player.global_position)
	player.shake(clampf(1.6 - dist / 45.0, 0.35, 1.6))
	GameState.add_stat("morale", -2.0)
	if dist < 11.0 and not player.indoors:
		var dmg := _rng.randf_range(8.0, 24.0)
		player.take_damage(dmg, pos)
		GameState.msg("Взрыв совсем рядом. В ушах звенит.", "bad")
	elif dist < 26.0:
		GameState.msg("Снаряд разорвался неподалёку. С крыши сыпется стекло.", "warn")
	else:
		GameState.msg("Далеко в городе снова грохот.", "info")
	if _rng.randf() < 0.35:
		world.add_fire(pos, 1.3)

	var dog := get_tree().get_first_node_in_group("dog")
	if dog != null and is_instance_valid(dog) and pos.distance_to(dog.global_position) < 9.0:
		if dog.has_method("take_damage"):
			dog.take_damage(_rng.randf_range(8.0, 20.0), pos)


# =====================================================================
#  Налёты
# =====================================================================

func _try_raid() -> void:
	if not GameState.is_dark():
		return
	if world.in_safe_zone(player.global_position):
		return
	var shelter_level := int(GameState.shelter["level"])
	var shelter_pos: Vector3 = GameState.shelter["position"]
	var inside_shelter := bool(GameState.shelter["found"]) and player.global_position.distance_to(shelter_pos) < 6.0
	if inside_shelter and shelter_level >= 3:
		GameState.msg("Кто-то ходит вокруг убежища, но доски держат.", "warn")
		return
	var diff := float(GameState.difficulty_cfg().get("raiders", 1.0))
	var count := clampi(int(round(_rng.randf_range(1.0, 2.2) * diff)), 1, 4)
	GameState.msg("Ты слышишь шаги. Их несколько. Не стой на свету.", "bad")
	SFX.play("heartbeat", -6.0)
	for i in range(count):
		var pos := world.random_spawn_point(player.global_position, 22.0, 46.0)
		if main != null and main.has_method("spawn_raider"):
			main.call("spawn_raider", pos)


# =====================================================================
#  Мелкие события
# =====================================================================

func _small_event() -> void:
	var roll := _rng.randi_range(0, 5)
	match roll:
		0:
			GameState.msg("Где-то в глубине квартала играет радио. Оно поёт что-то старое и весёлое.", "story")
			GameState.add_stat("morale", 2.0)
		1:
			GameState.msg("Стая ворон сорвалась с крыши и ушла на запад.", "info")
		2:
			var pos := world.random_spawn_point(player.global_position, 15.0, 30.0)
			world.spawn_loot_bag(pos, "ruins")
			GameState.msg("Кажется, кто-то бросил сумку и убежал. Она где-то рядом.", "good")
		3:
			if bool(GameState.dog["alive"]) and bool(GameState.dog["with_player"]) and float(GameState.dog["trust"]) > 45.0:
				var gifts := ["canned_food", "bandage", "berries", "cloth", "batteries"]
				var gift := String(gifts[_rng.randi() % gifts.size()])
				GameState.add_item(gift, 1)
				GameState.msg("%s притащила тебе %s. Откуда только?" % [GameState.dog_name().capitalize(), ItemsDB.item_name(gift)], "good")
			else:
				GameState.msg("Ветер принёс запах дыма. Он тянет с востока.", "info")
		4:
			GameState.msg("Ты слышишь, как в соседнем доме что-то падает. Потом тишина.", "warn")
		5:
			if float(GameState.stats["morale"]) < 40.0:
				GameState.msg("Ты садишься на бордюр и просто смотришь на небо. Пять минут ничего не нужно.", "story")
				GameState.add_stat("morale", 5.0)
			else:
				GameState.msg("Мимо пробежала собака. Не твоя. Она не обернулась.", "info")

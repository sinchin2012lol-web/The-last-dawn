extends Node3D
## Точка входа: собирает мир, игрока, системы и интерфейс.

enum Screen { MENU, GAME, ENDING }

const AUTOSAVE_INTERVAL := 75.0

var world: WorldBuilder
var player: Player
var dog: Dog
var trader: Trader
var game_root: Node3D

var ui_layer: CanvasLayer
var hud: HUD
var menu: MainMenu
var dialog: DialogUI
var inventory_ui: InventoryUI
var shelter_ui: ShelterUI
var map_ui: MapUI

var missions: MissionSystem
var screen_fx: ScreenFX
var day_night: DayNight
var weather: WeatherSystem
var events: EventSystem
var story: StorySystem

var env: Environment
var sky_material: ProceduralSkyMaterial
var sun: DirectionalLight3D
var moon: DirectionalLight3D

var screen: Screen = Screen.MENU
var modal := ""   # "", "dialog", "inventory", "map", "shelter", "pause", "ending"

var _autosave_timer := AUTOSAVE_INTERVAL
var smoke_mode := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_environment()
	_setup_systems()
	_setup_ui()
	_connect_signals()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_write_startup_log()
	print("«Последний рассвет» 0.5.1 — главное меню готово")
	if _smoke_requested():
		smoke_mode = true
		call_deferred("_run_smoke_test")


# =====================================================================
#  Окружение
# =====================================================================

## Пишем рядом с exe (и в user://) сведения о системе: если у кого-то игра не
## запускается, этот файл показывает, что за ОС, видеокарта и драйвер.
func _write_startup_log() -> void:
	var lines := PackedStringArray()
	lines.append("Последний рассвет %s" % String(ProjectSettings.get_setting("config/version", "?")))
	lines.append("ОС: %s %s (%s)" % [OS.get_name(), OS.get_version(), OS.get_processor_name()])
	lines.append("Ядер CPU: %d" % OS.get_processor_count())
	lines.append("Godot: %s" % String(Engine.get_version_info().get("string", "?")))
	lines.append("Метод рендера: %s" % RenderingServer.get_current_rendering_method())
	lines.append("Драйвер рендера: %s" % RenderingServer.get_current_rendering_driver_name())
	lines.append("Видеокарта: %s (%s)" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_vendor()])
	lines.append("Экран: %d x %d" % [DisplayServer.screen_get_size().x, DisplayServer.screen_get_size().y])
	var text := "\n".join(lines) + "\n"
	var paths := ["user://last_dawn_log.txt"]
	var exe_dir := OS.get_executable_path().get_base_dir()
	if exe_dir != "":
		paths.append(exe_dir.path_join("last_dawn_log.txt"))
	for path in paths:
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file != null:
			file.store_string(text)
			file.close()
	print("Последний рассвет: %s, %s, %s" % [
		RenderingServer.get_current_rendering_method(),
		RenderingServer.get_video_adapter_name(),
		OS.get_name()])


func _setup_environment() -> void:
	sky_material = ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.15, 0.21, 0.33)
	sky_material.sky_horizon_color = Color(0.63, 0.55, 0.49)
	sky_material.sky_curve = 0.16
	sky_material.sky_energy_multiplier = 1.05
	sky_material.ground_bottom_color = Color(0.035, 0.035, 0.04)
	sky_material.ground_horizon_color = Color(0.34, 0.31, 0.29)
	sky_material.ground_curve = 0.05
	sky_material.sun_angle_max = 26.0
	sky_material.sun_curve = 0.09
	sky_material.use_debanding = true

	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_256

	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.6
	env.ambient_light_energy = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.92
	env.tonemap_white = 5.4

	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_strength = 1.0
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.05
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN

	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 3.0
	env.ssao_power = 1.7
	env.ssao_detail = 0.85
	env.ssao_horizon = 0.06
	env.ssao_sharpness = 0.98
	env.ssao_light_affect = 0.22
	env.ssao_ao_channel_affect = 0.35

	env.ssil_enabled = true
	env.ssil_radius = 6.0
	env.ssil_intensity = 1.1
	env.ssil_sharpness = 0.96
	env.ssil_normal_rejection = 1.0

	env.ssr_enabled = true
	env.ssr_max_steps = 40
	env.ssr_fade_in = 0.12
	env.ssr_fade_out = 2.4
	env.ssr_depth_tolerance = 0.35

	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.0042
	env.fog_light_color = Color(0.52, 0.53, 0.56)
	env.fog_light_energy = 0.7
	env.fog_sun_scatter = 0.35
	env.fog_aerial_perspective = 0.35
	env.fog_sky_affect = 0.55
	env.fog_height = 1.0
	env.fog_height_density = 0.02

	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.019
	env.volumetric_fog_albedo = Color(0.82, 0.84, 0.88)
	env.volumetric_fog_emission = Color(0.02, 0.025, 0.03)
	env.volumetric_fog_gi_inject = 0.4
	env.volumetric_fog_anisotropy = 0.45
	env.volumetric_fog_length = 110.0
	env.volumetric_fog_ambient_inject = 0.35

	env.adjustment_enabled = true
	env.adjustment_brightness = 0.94
	env.adjustment_contrast = 1.17
	env.adjustment_saturation = 0.92

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 220.0
	sun.directional_shadow_split_1 = 0.06
	sun.directional_shadow_split_2 = 0.18
	sun.directional_shadow_split_3 = 0.44
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_fade_start = 0.85
	sun.shadow_bias = 0.024
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 1.1
	sun.light_energy = 1.0
	sun.light_angular_distance = 0.7
	sun.light_specular = 0.6
	sun.light_volumetric_fog_energy = 1.5
	add_child(sun)

	moon = DirectionalLight3D.new()
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 140.0
	moon.shadow_bias = 0.05
	moon.shadow_blur = 1.6
	moon.light_energy = 0.0
	moon.light_color = Color(0.55, 0.65, 0.9)
	moon.light_volumetric_fog_energy = 0.8
	add_child(moon)

	apply_graphics_quality()


## Качество графики из настроек: сглаживание, тени, постобработка.
func apply_graphics_quality() -> void:
	var quality := GameState.graphics_quality
	var vp := get_viewport()
	if vp != null:
		vp.use_debanding = true
		match quality:
			0:
				vp.msaa_3d = Viewport.MSAA_DISABLED
				vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
				vp.use_taa = false
			1:
				vp.msaa_3d = Viewport.MSAA_2X
				vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
				vp.use_taa = false
			_:
				vp.msaa_3d = Viewport.MSAA_4X
				vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
				vp.use_taa = true
	if env == null:
		return
	env.ssao_enabled = quality > 0
	env.ssil_enabled = quality > 1
	env.ssr_enabled = quality > 1
	env.glow_enabled = quality > 0
	env.volumetric_fog_enabled = quality > 1
	env.volumetric_fog_density = 0.016 if quality > 1 else 0.0
	env.adjustment_enabled = true
	env.ssao_radius = 1.35 if quality < 2 else 1.2
	env.fog_density = 0.0036 if quality < 2 else 0.0042
	env.volumetric_fog_length = 70.0 if quality < 2 else 110.0
	if screen_fx != null:
		screen_fx.apply_quality(quality)
	if sun != null:
		sun.shadow_enabled = quality > 0
		sun.directional_shadow_max_distance = 220.0 if quality > 1 else 110.0
		sun.shadow_blur = 1.2 if quality > 1 else 0.5


func _setup_systems() -> void:
	day_night = DayNight.new()
	day_night.name = "DayNight"
	add_child(day_night)
	day_night.setup(sun, moon, env, sky_material)

	weather = WeatherSystem.new()
	weather.name = "Weather"
	add_child(weather)

	events = EventSystem.new()
	events.name = "Events"
	add_child(events)

	story = StorySystem.new()
	story.name = "Story"
	add_child(story)

	missions = MissionSystem.new()
	missions.name = "Missions"
	missions.add_to_group("missions")
	add_child(missions)


func _setup_ui() -> void:
	screen_fx = ScreenFX.new()
	screen_fx.name = "ScreenFX"
	add_child(screen_fx)

	ui_layer = CanvasLayer.new()
	ui_layer.name = "UI"
	ui_layer.layer = 10
	ui_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(ui_layer)

	menu = MainMenu.new()
	menu.name = "Menu"
	ui_layer.add_child(menu)

	hud = HUD.new()
	hud.name = "HUD"
	hud.visible = false
	ui_layer.add_child(hud)

	inventory_ui = InventoryUI.new()
	inventory_ui.name = "Inventory"
	ui_layer.add_child(inventory_ui)

	shelter_ui = ShelterUI.new()
	shelter_ui.name = "Shelter"
	ui_layer.add_child(shelter_ui)

	map_ui = MapUI.new()
	map_ui.name = "Map"
	ui_layer.add_child(map_ui)

	dialog = DialogUI.new()
	dialog.name = "Dialog"
	ui_layer.add_child(dialog)


func _connect_signals() -> void:
	GameState.dialog_requested.connect(_on_dialog_requested)
	GameState.ending_requested.connect(_on_ending_requested)
	GameState.shelter_panel_requested.connect(_open_shelter_panel)
	GameState.day_changed.connect(_on_day_changed)

	menu.new_game_requested.connect(_start_new_game)
	menu.continue_requested.connect(_continue_game)
	menu.quit_requested.connect(_quit_game)
	menu.settings_changed.connect(_on_settings_changed)

	inventory_ui.closed.connect(func() -> void: _close_modal())
	map_ui.closed.connect(func() -> void: _close_modal())
	shelter_ui.closed.connect(func() -> void: _close_modal())
	shelter_ui.sleep_requested.connect(_sleep_until_morning)
	dialog.closed.connect(_on_dialog_closed)


# =====================================================================
#  Старт игры
# =====================================================================

func _start_new_game(difficulty: String) -> void:
	GameState.new_game(difficulty)
	GameState.save_settings()
	_build_world()
	_enter_game()
	GameState.msg("Дорожная, 35. Первый этаж, квартира 2. Ты дома. Пока ещё дома.", "story")


func _continue_game() -> void:
	if not GameState.load_game():
		GameState.msg("Сохранение не найдено.", "bad")
		return
	_build_world()
	player.teleport(GameState.saved_player_pos)
	_enter_game()
	story.restore_stage()
	missions.restore()
	GameState.msg("Ты возвращаешься туда, где остановился.", "story")


func _build_world() -> void:
	_teardown_world()

	game_root = Node3D.new()
	game_root.name = "GameRoot"
	add_child(game_root)

	world = WorldBuilder.new()
	world.name = "World"
	game_root.add_child(world)
	world.build(GameState.seed_value)

	player = Player.new()
	player.name = "Player"
	game_root.add_child(player)
	player.main = self
	player.world = world
	player.global_position = world.spawn_point

	dog = Dog.new()
	dog.name = "Dog"
	game_root.add_child(dog)
	dog.global_position = world.dog_point
	dog.setup(world, player, self)
	if bool(GameState.dog["met"]):
		dog.global_position = world.spawn_point + Vector3(2.0, 0.2, 1.0)

	trader = Trader.new()
	trader.name = "Trader"
	game_root.add_child(trader)
	trader.global_position = world.trader_point
	trader.rotation.y = PI

	weather.setup(player)
	events.setup(self, player, world)
	story.setup(self, player, world)
	missions.setup(self, player, world)

	hud.setup(player, world)
	map_ui.setup(player, world)
	hud.visible = true
	_autosave_timer = AUTOSAVE_INTERVAL

	if GameState.shelter["found"]:
		for site in world.shelter_sites:
			if is_instance_valid(site):
				site.refresh()


func _teardown_world() -> void:
	if game_root != null and is_instance_valid(game_root):
		remove_child(game_root)
		game_root.queue_free()
	game_root = null
	world = null
	player = null
	dog = null
	trader = null


## Настройки поменяли в меню: применяем графику и угол обзора без перезапуска.
func _on_settings_changed() -> void:
	apply_graphics_quality()
	if player != null and is_instance_valid(player) and player.camera != null:
		player.camera.fov = GameState.fov


## Первые секунды игры мерим FPS: если компьютер не тянет — сами снижаем качество.
func _probe_performance() -> void:
	if smoke_mode:
		return
	await get_tree().create_timer(4.0).timeout
	await get_tree().create_timer(3.0).timeout
	if player == null or not is_instance_valid(player):
		return
	var fps := Engine.get_frames_per_second()
	print("PERF: %.0f fps, качество=%d" % [fps, GameState.graphics_quality])
	var target := GameState.graphics_quality
	if fps < 28.0:
		target = 0
	elif fps < 46.0:
		target = mini(target, 1)
	if target < GameState.graphics_quality:
		GameState.graphics_quality = target
		apply_graphics_quality()
		GameState.save_settings()
		var names := ["низкое", "среднее", "высокое"]
		GameState.msg("Для плавности включена графика «%s». Вернуть можно в настройках." % String(names[target]), "info")


## Первые секунды игры: темнота, свет возвращается, мальчик встаёт с кровати
## и только потом в углу появляется первое задание.
func _begin_wakeup() -> void:
	if player == null or not is_instance_valid(player):
		return
	player.set_control(false)
	player.set_pitch(26.0)
	player.set_sleep_pose(1.0)
	if screen_fx != null:
		screen_fx.visible = true
		screen_fx.set_fade(1.0)
		screen_fx.set_blur(1.0)
	await get_tree().create_timer(0.6).timeout
	if screen_fx != null:
		screen_fx.fade_to(0.0, 2.0)
		screen_fx.blur_to(0.0, 1.8)
	SFX.play("breath_hurt", -13.0, 0.85)
	await get_tree().create_timer(2.05).timeout
	# встаёт с кровати
	var stand := create_tween()
	stand.set_parallel(true)
	stand.set_trans(Tween.TRANS_SINE)
	stand.set_ease(Tween.EASE_OUT)
	stand.tween_method(_set_player_sleep_pose, 1.0, 0.0, 1.0)
	stand.tween_method(_set_player_pitch, 26.0, -4.0, 1.0)
	await get_tree().create_timer(0.55).timeout
	SFX.play("step_wood_1", -9.0, 0.9)
	await get_tree().create_timer(0.6).timeout
	# встал с дивана: шаг на пол перед ним, лицом в комнату
	if player != null and is_instance_valid(player):
		player.teleport(world.spawn_point + Vector3(-1.55, 0.02, 0.06))
		player.rotation.y = deg_to_rad(24.0)
		player.set_pitch(-2.0)
	await get_tree().create_timer(0.25).timeout
	missions.begin_first()
	await get_tree().create_timer(0.7).timeout
	if player != null and is_instance_valid(player):
		player.set_control(true)
		GameState.save_game(player.global_position)


func _set_player_sleep_pose(value: float) -> void:
	if player != null and is_instance_valid(player):
		player.set_sleep_pose(value)


func _set_player_pitch(value: float) -> void:
	if player != null and is_instance_valid(player):
		player.set_pitch(value)


## Домашние дела сделаны: включается основная линия (вода, еда, собака, радио).
func on_home_missions_done() -> void:
	story.begin_quiet()
	GameState.set_objective("Найти воду и еду — без них из дома далеко не уйти")


func _enter_game() -> void:
	apply_graphics_quality()
	if player != null and is_instance_valid(player) and player.camera != null:
		player.camera.fov = GameState.fov
	screen = Screen.GAME
	modal = ""
	get_tree().paused = false
	menu.visible = false
	hud.visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	if player != null:
		player.set_control(true)
	day_night.update()
	if screen_fx != null:
		screen_fx.visible = true
		screen_fx.apply_quality(GameState.graphics_quality)
		screen_fx.set_fade(0.0)
		screen_fx.set_blur(0.0)
	if not bool(GameState.flag("home_started")):
		missions.reset()
		missions.start()
		if not smoke_mode:
			_begin_wakeup()
	_probe_performance()


# =====================================================================
#  Модальные окна
# =====================================================================

func _set_modal(active: bool) -> void:
	get_tree().paused = active
	if player != null and is_instance_valid(player):
		player.set_control(not active)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if active else Input.MOUSE_MODE_CAPTURED)


func _close_modal() -> void:
	modal = ""
	if screen == Screen.GAME:
		_set_modal(false)


func _open_inventory() -> void:
	if modal != "" or screen != Screen.GAME:
		return
	modal = "inventory"
	_set_modal(true)
	inventory_ui.open()


func _open_map() -> void:
	if modal != "" or screen != Screen.GAME:
		return
	modal = "map"
	_set_modal(true)
	map_ui.open()


func _open_shelter_panel() -> void:
	if screen != Screen.GAME or player == null:
		return
	var site: ShelterSite = null
	if world != null:
		site = world.shelter_near(player.global_position, 7.0)
	if bool(GameState.shelter["found"]) and site == null:
		var pos: Vector3 = GameState.shelter["position"]
		if player.global_position.distance_to(pos) < 7.0 and world != null:
			for candidate in world.shelter_sites:
				if is_instance_valid(candidate) and candidate.is_active_shelter():
					site = candidate
					break
	if site == null:
		GameState.msg("Нужно быть внутри разрушенного дома, чтобы устроить убежище.", "warn")
		return
	modal = "shelter"
	_set_modal(true)
	shelter_ui.open(site)


func _on_dialog_requested(title: String, text: String, options: Array) -> void:
	if screen == Screen.ENDING:
		return
	modal = "dialog"
	_set_modal(true)
	dialog.show_dialog(title, text, options)


func _on_dialog_closed() -> void:
	story.on_dialog_closed()
	if modal == "dialog":
		modal = ""
		if screen == Screen.GAME:
			_set_modal(false)


func _open_pause_menu() -> void:
	if screen != Screen.GAME or modal != "":
		return
	modal = "pause"
	_set_modal(true)
	var options: Array = []
	options.append({"text": "Продолжить", "action": func() -> void: _resume_from_pause()})
	options.append({"text": "Сохранить игру", "action": func() -> void: _save_now(true)})
	options.append({"text": "Управление", "action": func() -> void: _show_controls()})
	options.append({"text": "Главное меню", "action": func() -> void: _to_main_menu()})
	options.append({"text": "Выход из игры", "action": func() -> void: _quit_game()})
	var text := "День %d, %s. %s\n\nВес: %.1f / %.1f кг · Убежище: %s%s" % [
		GameState.day, GameState.time_string(), GameState.weather_name(),
		GameState.total_weight(), GameState.weight_capacity(), GameState.shelter_level_name(),
		("\n\nСобака: " + GameState.dog_name()) if bool(GameState.dog["met"]) else "",
	]
	dialog.show_dialog("Пауза", text, options)


func _resume_from_pause() -> void:
	modal = ""
	_set_modal(false)


func _back_to_pause() -> void:
	modal = ""
	_open_pause_menu()


func _show_controls() -> void:
	modal = "pause"
	var options: Array = []
	options.append({"text": "Назад", "action": func() -> void: _back_to_pause()})
	dialog.show_dialog(
		"Управление",
		"WASD — идти\nShift — бежать\nCtrl — красться (тише и незаметнее)\nSpace — прыжок\n"
		+ "E — взаимодействие (обыскать, поговорить, погладить)\nЛКМ — удар или выстрел\n"
		+ "F — фонарик\nQ — быстрый предмет\nX — позвать собаку\n"
		+ "Tab — рюкзак и создание\nM — карта\nB — убежище рядом\nEsc — пауза\n\n"
		+ "Совет: грабителей можно не убивать. Красться, прятаться и уходить — тоже способ выжить.",
		options
	)


func _sleep_until_morning() -> void:
	if screen != Screen.GAME:
		return
	var hours_until := 7.0 - GameState.time_of_day
	if hours_until <= 0.0:
		hours_until += 24.0
	GameState.advance_time(hours_until)
	GameState.add_stat("energy", 55.0)
	GameState.add_stat("health", 10.0)
	GameState.add_stat("morale", 6.0)
	GameState.add_stat("warmth", 18.0)
	GameState.add_stat("food", -8.0)
	GameState.add_stat("water", -10.0)
	GameState.msg("Ты спишь урывками, прислушиваясь. Но всё-таки спишь.", "story")
	if bool(GameState.dog["alive"]) and bool(GameState.dog["with_player"]):
		GameState.msg("%s свернулась рядом и греет тебе бок." % GameState.dog_name().capitalize(), "good")
	_set_modal(false)
	modal = ""
	GameState.save_game(player.global_position)


func _save_now(announce: bool) -> void:
	if player == null:
		return
	GameState.save_game(player.global_position)
	if announce:
		GameState.msg("Игра сохранена.", "good")
	menu.refresh()


# =====================================================================
#  Концовки и переходы
# =====================================================================

func _on_ending_requested(id: String, title: String, text: String) -> void:
	screen = Screen.ENDING
	modal = "ending"
	_set_modal(true)
	if player != null:
		player.set_control(false)
	var options: Array = []
	if id != "death":
		options.append({"text": "Остаться в городе (свободная игра)", "action": func() -> void: _start_free_play()})
	elif GameState.has_save():
		options.append({"text": "Загрузить последнее сохранение", "action": func() -> void: _reload_saved_game()})
	options.append({"text": "В главное меню", "action": func() -> void: _to_main_menu()})
	dialog.show_dialog(title, text, options)


func _start_free_play() -> void:
	GameState.free_play = true
	GameState.ending_id = ""
	GameState.set_objective("Свободная игра: выжить в городе столько, сколько получится")
	story.continue_free_play()
	screen = Screen.GAME
	modal = ""
	_set_modal(false)
	if player != null:
		player.set_control(true)
	GameState.msg("Город не закончился. Он просто стал твоим.", "story")


func _reload_saved_game() -> void:
	modal = ""
	screen = Screen.MENU
	get_tree().paused = false
	_continue_game()


func _to_main_menu() -> void:
	modal = ""
	screen = Screen.MENU
	if screen_fx != null:
		screen_fx.visible = false
	get_tree().paused = false
	dialog.close()
	inventory_ui.visible = false
	map_ui.visible = false
	shelter_ui.visible = false
	hud.visible = false
	_teardown_world()
	menu.visible = true
	menu.refresh()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _quit_game() -> void:
	if player != null and screen == Screen.GAME:
		GameState.save_game(player.global_position)
	get_tree().quit()


func _on_day_changed(day: int) -> void:
	GameState.msg("День %d. %s" % [day, GameState.weather_name()], "info")
	if player != null:
		GameState.save_game(player.global_position)


# =====================================================================
#  Рейдеры (зов из системы событий)
# =====================================================================

func spawn_raider(pos: Vector3) -> void:
	if game_root == null:
		return
	var raider := Raider.new()
	game_root.add_child(raider)
	var aggression := float(GameState.difficulty_cfg().get("raiders", 1.0))
	raider.setup(player, world, Vector3(pos.x, 1.1, pos.z), aggression)


func focus_gameplay() -> void:
	modal = ""
	_set_modal(false)


# =====================================================================
#  Ввод и кадр
# =====================================================================

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	if event.is_action_pressed("pause"):
		_handle_escape()
		get_viewport().set_input_as_handled()
		return
	if screen != Screen.GAME or get_tree().paused:
		return
	if event.is_action_pressed("inventory"):
		_open_inventory()
	elif event.is_action_pressed("map"):
		_open_map()
	elif event.is_action_pressed("build"):
		_open_shelter_panel()


func _handle_escape() -> void:
	match modal:
		"dialog":
			dialog.close()
		"inventory":
			inventory_ui.close()
		"map":
			map_ui.close()
		"shelter":
			shelter_ui.close()
		"pause":
			_resume_from_pause()
		"ending":
			pass
		_:
			if screen == Screen.GAME:
				_open_pause_menu()


func _smoke_requested() -> bool:
	if OS.get_environment("LAST_DAWN_SMOKE") == "1":
		return true
	var args := OS.get_cmdline_args()
	if args.has("--smoke") or args.has("smoke"):
		return true
	return OS.get_cmdline_user_args().has("--smoke")


## Автоматическая проверка сборки: строит мир, проходит сюжетный диалог,
## обыскивает тайник, стреляет, кормит собаку, обустраивает убежище,
## сохраняет и загружает игру. Запускается флагом --smoke (LAST_DAWN_SMOKE=1).
func _run_smoke_test() -> void:
	print("SMOKE: старт")
	var watchdog := get_tree().create_timer(150.0)
	watchdog.timeout.connect(func() -> void:
		printerr("SMOKE: таймаут автотеста")
		get_tree().quit(2))

	_start_new_game("normal")
	print("SMOKE: новая игра создана")
	await get_tree().create_timer(1.0).timeout
	print("SMOKE: мир построен, контейнеров=%d, огней=%d, ориентиров=%d" % [
		world.containers.size(), world.fires.size(), world.landmarks.size()])

	# 0. механики: фонарик, подвал, лампы, скулёж
	if not player.flash_on:
		player.call("_toggle_flashlight")
	print("SMOKE: фонарик=%s, заряд=%.0f%%, ламп в мире=%d" % [
		str(player.flash_on), player.battery, get_tree().get_nodes_in_group("lamps").size()])
	player.teleport(Vector3(150.0, -1.5, 136.0))
	await get_tree().create_timer(0.9).timeout
	print("SMOKE: подвал, высота игрока=%.2f" % player.global_position.y)
	# 0.3: город, деревья, текстуры, звуки поверхностей
	var texture_names := ["asphalt", "sidewalk", "concrete", "plaster", "brick", "panel", "wood", "roof", "grass", "ground", "tile", "wallpaper", "metal"]
	var textures_found := 0
	for tex_name in texture_names:
		if ResourceLoader.exists("res://assets/textures/%s.png" % tex_name):
			textures_found += 1
	print("SMOKE: город: деревьев=%d, уличных фонарей=%d, текстур=%d/%d" % [
		get_tree().get_nodes_in_group("trees").size(),
		get_tree().get_nodes_in_group("street_lamps").size(),
		textures_found, texture_names.size()])
	var road_x := float(WorldBuilder.STREETS_X[3]["x"])
	print("SMOKE: поверхности: квартира=%s, улица=%s, двор=%s" % [
		world.surface_at(Vector3(150.0, 0.0, 140.0)),
		world.surface_at(Vector3(road_x, 0.0, 0.0)),
		world.surface_at(Vector3(700.0, 0.0, 700.0))])
	# дождь не должен идти сквозь крышу
	GameState.weather = "rain"
	weather._set_weather("rain", false)
	player.teleport(world.spawn_point + Vector3(0.0, 0.0, 22.0))
	await get_tree().create_timer(0.7).timeout
	var rain_outside: bool = weather.rain.emitting
	player.teleport(world.spawn_point)
	await get_tree().create_timer(0.7).timeout
	var rain_inside: bool = weather.rain.emitting
	print("SMOKE: дождь на улице=%s, под крышей=%s" % [str(rain_outside), str(rain_inside)])
	print("SMOKE: узлов в мире=%d, мешей=%d, лог запуска=%s" % [
		world.find_children("*", "", true, false).size(),
		world.find_children("*", "MeshInstance3D", true, false).size(),
		str(FileAccess.file_exists("user://last_dawn_log.txt"))])
	print("SMOKE: звуки: шаги=%s дыхание=%s, фонарь в руке=%s" % [
		str(SFX.SOUNDS.has("step_wood_1") and SFX.SOUNDS.has("step_water_1")),
		str(SFX.SOUNDS.has("breath_calm") and SFX.SOUNDS.has("breath_cold")),
		str(player.flash_model != null and player.flash_model.visible)])
	dog.call("_play_whine")
	player.teleport(world.spawn_point)
	await get_tree().create_timer(0.3).timeout

	# 1. сюжетный диалог (как в настоящей игре)
	smoke_mode = false
	story.start()
	await get_tree().create_timer(0.4).timeout
	print("SMOKE: сюжетный диалог открыт=%s" % str(dialog.is_open))
	if dialog.is_open:
		dialog.pick(0)
	await get_tree().create_timer(0.3).timeout
	print("SMOKE: после диалога modal='%s' пауза=%s" % [modal, str(get_tree().paused)])

	# 1.1 домашние задания: записка мамы, инструмент в подвале, окна
	missions.reset()
	missions.start()
	missions.begin_first()
	print("SMOKE: графика: качество=%d, экспозиция=%.2f, яркость=%.2f" % [
		GameState.graphics_quality, env.tonemap_exposure, env.adjustment_brightness])
	print("SMOKE: миссия 1: '%s', спавн=%s" % [GameState.objective, str(world.spawn_point.snapped(Vector3(0.1, 0.1, 0.1)))])
	var note_obj: QuestObject = null
	var supplies: Array = []
	var windows: Array = []
	for node in get_tree().get_nodes_in_group("quest_objects"):
		var q := node as QuestObject
		if q == null:
			continue
		match q.kind:
			"note":
				note_obj = q
			"supply":
				supplies.append(q)
			"window":
				windows.append(q)
	print("SMOKE: предметы сюжета: записка=%s, инструмент=%d, окна=%d" % [
		str(note_obj != null), supplies.size(), windows.size()])

	# 1.1б комната игрока: диван, люстра, шторы, ноутбук, корабль «Панда»
	var lamp_prop: HomeProp = null
	var curtain_prop: HomeProp = null
	var laptop_prop: HomeProp = null
	var ship_prop: HomeProp = null
	var prop_kinds: Dictionary = {}
	for node in get_tree().get_nodes_in_group("home_props"):
		var hp := node as HomeProp
		if hp == null:
			continue
		match hp.kind:
			"lamp":
				lamp_prop = hp
			"curtains":
				curtain_prop = hp
			"laptop":
				laptop_prop = hp
			"keepsake":
				ship_prop = hp
		prop_kinds[hp.kind] = int(prop_kinds.get(hp.kind, 0)) + 1
	print("SMOKE: комната: люстр=%d, штор=%d, ноутбуков=%d, кораблей=%d" % [
		int(prop_kinds.get("lamp", 0)), int(prop_kinds.get("curtains", 0)),
		int(prop_kinds.get("laptop", 0)), int(prop_kinds.get("keepsake", 0))])
	if lamp_prop != null:
		lamp_prop.on_click(player)
		print("SMOKE: люстра горит=%s, свет=%s" % [
			str(lamp_prop.is_on()), str(lamp_prop.light != null and lamp_prop.light.visible)])
	if curtain_prop != null:
		curtain_prop.on_click(player)
		await get_tree().create_timer(0.7).timeout
		print("SMOKE: шторы задёрнуты=%s" % str(curtain_prop.is_on()))
	if laptop_prop != null:
		laptop_prop.on_click(player)
		await get_tree().create_timer(0.35).timeout
		print("SMOKE: ноутбук включён=%s, диалог=%s" % [str(laptop_prop.is_on()), str(dialog.is_open)])
		if dialog.is_open:
			dialog.pick(0)
		await get_tree().create_timer(0.3).timeout
	if ship_prop != null:
		ship_prop.on_click(player)
		print("SMOKE: корабль взят=%s, в рюкзаке=%s" % [
			str(ship_prop.is_on()), str(GameState.has_item("ship_model"))])

	if note_obj != null:
		note_obj.on_click(player)
		await get_tree().create_timer(0.35).timeout
		print("SMOKE: записка открыта=%s" % str(dialog.is_open))
		if dialog.is_open:
			dialog.pick(0)
		await get_tree().create_timer(0.3).timeout
	print("SMOKE: миссия 2: '%s'" % GameState.objective)

	for q in supplies:
		q.on_click(player)
	await get_tree().create_timer(0.2).timeout
	print("SMOKE: инструмент: доски=%s молоток=%s гвозди=%d" % [
		str(GameState.has_item("boards")), str(GameState.has_item("hammer")), GameState.item_count("nails")])

	player.teleport(Vector3(150.0, 0.9, 140.0))
	await get_tree().create_timer(0.35).timeout
	var boarded := 0
	for q in windows:
		if q.on_click(player):
			boarded += 1
	await get_tree().create_timer(0.35).timeout
	print("SMOKE: миссия 3: заколочено окон=%d из %d, стадия=%d, задание='%s'" % [
		boarded, windows.size(), missions.stage, GameState.objective])

	player.teleport(Vector3(150.0, 0.9, 172.0))
	await get_tree().create_timer(0.45).timeout
	print("SMOKE: выход во двор: стадия=%d, задание='%s'" % [missions.stage, GameState.objective])

	# 2. обыскать тайник
	var container: LootNode = world.nearest_container(player.global_position, 900.0)
	if container != null:
		container.take_contents()
		print("SMOKE: обыскан %s, вес %.1f кг" % [container.search_id, GameState.total_weight()])

	# 3. оружие и выстрел
	GameState.add_item("pistol", 1, true)
	GameState.add_item("ammo_9mm", 8, true)
	GameState.add_item("dog_food", 2, true)
	GameState.auto_equip()
	player.try_shoot()
	await get_tree().create_timer(0.6).timeout
	print("SMOKE: выстрел, оружие=%s" % GameState.equipped)

	# 4. грабитель
	spawn_raider(player.global_position + Vector3(7, 0, 3))
	await get_tree().create_timer(1.5).timeout
	print("SMOKE: рейдеров в мире=%d" % get_tree().get_nodes_in_group("raiders").size())

	# 5. собака и диалог имени
	dog.interact(player)
	await get_tree().create_timer(0.4).timeout
	print("SMOKE: диалог имени открыт=%s" % str(dialog.is_open))
	if dialog.is_open:
		dialog.pick(0)
	await get_tree().create_timer(0.3).timeout
	print("SMOKE: собака '%s', доверие=%d" % [GameState.dog_name(), int(GameState.dog["trust"])])

	# 6. инвентарь и карта
	_open_inventory()
	await get_tree().create_timer(0.3).timeout
	print("SMOKE: инвентарь modal='%s'" % modal)
	_close_modal()
	_open_map()
	await get_tree().create_timer(0.3).timeout
	print("SMOKE: карта modal='%s'" % modal)
	_close_modal()

	# 7. пауза
	_open_pause_menu()
	await get_tree().create_timer(0.3).timeout
	print("SMOKE: пауза modal='%s'" % modal)
	if dialog.is_open:
		dialog.pick(0)
	await get_tree().create_timer(0.2).timeout

	# 8. убежище: материалы, обустройство, улучшение, сон
	# материалы кладём напрямую: проверяем убежище, а не лимит веса
	GameState.inventory.clear()
	for material in [["planks", 14], ["nails", 14], ["cloth", 8], ["scrap", 8], ["wood", 8], ["rope", 4]]:
		GameState.inventory.append({"id": String(material[0]), "count": int(material[1])})
	GameState.inventory_changed.emit()
	if not world.shelter_sites.is_empty():
		var site: ShelterSite = world.shelter_sites[0]
		player.global_position = site.global_position + Vector3(0, 0.3, 1.6)
		await get_tree().create_timer(0.2).timeout
		_open_shelter_panel()
		await get_tree().create_timer(0.3).timeout
		print("SMOKE: убежище modal='%s'" % modal)
		if modal == "shelter":
			shelter_ui.establish_here()
			GameState.upgrade_shelter()
			shelter_ui.refresh()
			print("SMOKE: уровень убежища=%d" % int(GameState.shelter["level"]))
			shelter_ui.close()
			await get_tree().create_timer(0.2).timeout
	_sleep_until_morning()
	await get_tree().create_timer(0.3).timeout
	print("SMOKE: после сна время=%s энергия=%d" % [GameState.time_string(), int(GameState.stats["energy"])])

	# 9. погода, события, концовка-заглушка
	GameState.weather = "rain"
	GameState.tick(1.0, {"indoors": true, "near_fire": true, "shelter_level": 1})
	GameState.advance_time(3.0)
	GameState.add_stat("food", -30.0)
	day_night.update()
	weather._pick_weather()

	# 10. сохранение и загрузка
	GameState.save_game(player.global_position, false)
	print("SMOKE: сохранение=%s" % str(GameState.has_save()))
	var loaded := GameState.load_game()
	print("SMOKE: загрузка=%s день=%d" % [str(loaded), GameState.day])

	await get_tree().create_timer(0.5).timeout
	print("SMOKE: OK")
	get_tree().quit(0)


func _process(delta: float) -> void:
	if screen != Screen.GAME or get_tree().paused:
		return
	if player == null or not is_instance_valid(player):
		return
	_autosave_timer -= delta
	if _autosave_timer <= 0.0:
		_autosave_timer = AUTOSAVE_INTERVAL
		GameState.save_game(player.global_position, false)

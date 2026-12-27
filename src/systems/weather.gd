extends Node
class_name WeatherSystem
## Погода: дождь, снег, туман, гроза. Влияет на тепло и видимость.

var player: Player
var rain: GPUParticles3D
var snow: GPUParticles3D

var _timer := 150.0
var _hidden_indoors := false
var _rng := RandomNumberGenerator.new()
var _thunder := 12.0


func setup(player_ref: Player) -> void:
	player = player_ref
	_rng.randomize()
	if rain != null and is_instance_valid(rain):
		rain.queue_free()
	if snow != null and is_instance_valid(snow):
		snow.queue_free()
	_build_particles()
	_set_weather(GameState.weather, false)


func _build_particles() -> void:
	rain = _make_emitter(Vector3(0.025, 0.5, 0.025), Color(0.66, 0.76, 0.9, 0.55), 500, 1.1, 20.0, 27.0)
	snow = _make_emitter(Vector3(0.07, 0.07, 0.07), Color(0.92, 0.94, 0.98, 0.8), 380, 6.0, 1.5, 3.2)
	rain.emitting = false
	snow.emitting = false


func _make_emitter(mesh_size: Vector3, color: Color, amount: int, lifetime: float, vmin: float, vmax: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = lifetime
	p.preprocess = 1.0
	p.fixed_fps = 30
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-35, -20, -35), Vector3(70, 40, 70))
	p.emitting = false

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(26, 8, 26)
	pm.direction = Vector3(0, -1, 0)
	pm.spread = 4.0
	pm.initial_velocity_min = vmin
	pm.initial_velocity_max = vmax
	pm.gravity = Vector3(0, -4.0, 0)
	pm.scale_min = 0.7
	pm.scale_max = 1.2
	p.process_material = pm

	var mesh := BoxMesh.new()
	mesh.size = mesh_size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.material = mat
	p.draw_pass_1 = mesh
	add_child(p)
	return p


func _process(delta: float) -> void:
	if player != null and is_instance_valid(player):
		if rain != null:
			rain.global_position = player.global_position + Vector3(0, 16, 0)
		if snow != null:
			snow.global_position = player.global_position + Vector3(0, 12, 0)
		_update_shelter()

	_timer -= delta
	if _timer <= 0.0:
		_timer = _rng.randf_range(150.0, 300.0)
		_pick_weather()

	if GameState.weather == "storm":
		_thunder -= delta
		if _thunder <= 0.0:
			_thunder = _rng.randf_range(7.0, 18.0)
			SFX.play("explosion", -22.0, _rng.randf_range(0.6, 0.85))
			GameState.add_stat("morale", -0.5)


## Под крышей и в подвале осадков быть не должно: капли не проходят сквозь бетон.
func _update_shelter() -> void:
	var sheltered := player.indoors or player.global_position.y < -0.4
	if sheltered == _hidden_indoors:
		return
	_hidden_indoors = sheltered
	_apply_emitting()


func _apply_emitting() -> void:
	var sky_rain := GameState.weather == "rain" or GameState.weather == "storm"
	if rain != null:
		rain.emitting = sky_rain and not _hidden_indoors
	if snow != null:
		snow.emitting = GameState.weather == "snow" and not _hidden_indoors


func _pick_weather() -> void:
	var options := ["clear", "clear", "rain", "fog", "storm", "snow", "ash"]
	var chosen := String(options[_rng.randi() % options.size()])
	if chosen == GameState.weather:
		chosen = "clear"
	_set_weather(chosen, true)


func _set_weather(new_weather: String, announce: bool) -> void:
	GameState.weather = new_weather
	_apply_emitting()
	if not announce:
		return
	match new_weather:
		"clear":
			GameState.msg("Тучи разошлись. Стало видно небо.", "info")
		"rain":
			GameState.msg("Пошёл дождь. Одежда быстро намокнет.", "warn")
		"fog":
			GameState.msg("Город затянуло туманом. Дальше двадцати шагов ничего не видно.", "warn")
		"storm":
			GameState.msg("Началась гроза. Где-то далеко гремит.", "warn")
		"snow":
			GameState.msg("Пошёл снег. Становится холоднее.", "warn")
		"ash":
			GameState.msg("В воздухе пепел. Он оседает на плечах и в волосах.", "warn")

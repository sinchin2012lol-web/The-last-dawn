extends Node3D
class_name FireSource
## Костёр или горящий обломок: свет, тепло, звук.

var radius: float = 6.0
var warm_bonus: float = 26.0
var _light: OmniLight3D
var _time := 0.0
var _sound_timer := 0.0
var loud_sound := true


func setup(size: float = 1.0, with_sound: bool = true) -> void:
	radius = 6.0 * size
	loud_sound = with_sound

	var flame_mat := StandardMaterial3D.new()
	flame_mat.albedo_color = Color(1.0, 0.55, 0.18)
	flame_mat.emission_enabled = true
	flame_mat.emission = Color(1.0, 0.45, 0.1)
	flame_mat.emission_energy_multiplier = 2.6
	flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in range(3):
		var box := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.35 * size, 0.6 * size, 0.35 * size)
		box.mesh = mesh
		box.material_override = flame_mat
		box.position = Vector3(rng.randf_range(-0.2, 0.2), 0.25 * size + i * 0.15, rng.randf_range(-0.2, 0.2))
		box.rotation.y = rng.randf_range(0.0, TAU)
		box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(box)

	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.62, 0.3)
	_light.light_energy = 2.4
	_light.omni_range = radius * 1.8
	_light.omni_attenuation = 1.4
	_light.position = Vector3(0, 0.6, 0)
	add_child(_light)

	add_to_group("fires")
	if loud_sound:
		_play_sound()


func _play_sound() -> void:
	var player := AudioStreamPlayer3D.new()
	player.stream = SFX.stream_of("fire")
	if player.stream == null:
		return
	player.unit_size = 6.0
	player.max_distance = 40.0
	player.volume_db = -8.0
	add_child(player)
	player.play()
	var t := get_tree().create_timer(2.6)
	t.timeout.connect(func() -> void:
		if is_instance_valid(player):
			player.queue_free())


func _process(delta: float) -> void:
	_time += delta
	if _light != null:
		_light.light_energy = 2.2 + sin(_time * 9.0) * 0.35 + sin(_time * 23.0) * 0.18
	if loud_sound:
		_sound_timer -= delta
		if _sound_timer <= 0.0:
			_sound_timer = randf_range(2.2, 3.4)
			_play_sound()

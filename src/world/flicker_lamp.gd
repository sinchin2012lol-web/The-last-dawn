extends Node3D
class_name FlickerLamp
## Лампочка в подвале: рабочая, умирающая (жуёт свет и щёлкает) или мёртвая,
## которая изредка вспыхивает в темноте. Звук — трёхмерный, громкость зависит
## от расстояния до игрока.

enum Mode { STEADY, DEAD, DYING }

var mode: int = Mode.STEADY
var light_energy := 1.0
var glow_color := Color(1.0, 0.84, 0.6)
var light_range := 9.0
var cast_shadows := true

var _light: OmniLight3D
var _bulb: MeshInstance3D
var _mat: StandardMaterial3D
var _timer := 0.0
var _burst := 0.0


func _ready() -> void:
	add_to_group("lamps")


func setup(p_mode: int, p_color: Color, p_energy: float, p_range: float = 9.0) -> void:
	mode = p_mode
	glow_color = p_color
	light_energy = p_energy
	light_range = p_range
	_build()
	match mode:
		Mode.STEADY:
			_set_level(1.0)
			set_process(false)
		Mode.DYING:
			_set_level(0.12)
			_timer = randf_range(0.4, 1.6)
			set_process(true)
		_:
			_set_level(0.0)
			_timer = randf_range(12.0, 30.0)
			set_process(true)


func _build() -> void:
	var metal := TextureLib.metal(true)
	# провод от потолка
	var wire := MeshInstance3D.new()
	var wcyl := CylinderMesh.new()
	wcyl.top_radius = 0.018
	wcyl.bottom_radius = 0.018
	wcyl.height = 0.6
	wire.mesh = wcyl
	wire.material_override = metal
	wire.position = Vector3(0, 0.3, 0)
	add_child(wire)

	# патрон
	var socket := MeshInstance3D.new()
	var scyl := CylinderMesh.new()
	scyl.top_radius = 0.05
	scyl.bottom_radius = 0.075
	scyl.height = 0.11
	socket.mesh = scyl
	socket.material_override = TextureLib.metal(false)
	socket.position = Vector3(0, -0.02, 0)
	add_child(socket)

	# колба
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = glow_color.darkened(0.5)
	_mat.emission_enabled = true
	_mat.emission = glow_color
	_mat.emission_energy_multiplier = 1.0
	_mat.roughness = 0.35
	_bulb = MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.085
	sph.height = 0.24
	_bulb.mesh = sph
	_bulb.material_override = _mat
	_bulb.position = Vector3(0, -0.17, 0)
	add_child(_bulb)

	# свет
	_light = OmniLight3D.new()
	_light.light_color = glow_color
	_light.omni_range = light_range
	_light.light_energy = 0.0
	_light.light_specular = 0.35
	_light.shadow_enabled = cast_shadows and mode == Mode.STEADY
	_light.shadow_bias = 0.06
	_light.position = Vector3(0, -0.2, 0)
	add_child(_light)


func _set_level(level: float) -> void:
	var f := clampf(level, 0.0, 1.0)
	_light.light_energy = light_energy * f
	_mat.emission_energy_multiplier = 0.12 + 2.4 * f
	_mat.albedo_color = glow_color.darkened(0.62 - 0.45 * f)


func _process(delta: float) -> void:
	if _burst > 0.0:
		_burst -= delta
		var speed := 16.0 if mode == Mode.DYING else 28.0
		_set_level(1.0 if fmod(_burst * speed, 1.0) > 0.42 else 0.04)
		if _burst <= 0.0:
			_set_level(0.0 if mode == Mode.DEAD else 0.12)
			_timer = randf_range(16.0, 40.0) if mode == Mode.DEAD else randf_range(0.6, 2.6)
		return

	_timer -= delta
	if _timer > 0.0:
		return

	if mode == Mode.DYING:
		if randf() < 0.6:
			_burst = randf_range(0.3, 0.95)
			_click(0.85)
			if randf() < 0.55:
				_buzz()
		else:
			_click(0.4)
			_timer = randf_range(0.4, 1.6)
	elif mode == Mode.DEAD:
		_burst = 0.26
		_click(1.0)


func _click(gain: float) -> void:
	var player := SFX.play_at("lamp_click", self, global_position, -9.0 + gain * 4.0, randf_range(0.85, 1.15))
	if player != null:
		player.unit_size = 6.0
		player.max_distance = 28.0


func _buzz() -> void:
	var player := SFX.play_at("lamp_buzz", self, global_position, -13.0, randf_range(0.9, 1.12))
	if player != null:
		player.unit_size = 5.0
		player.max_distance = 20.0

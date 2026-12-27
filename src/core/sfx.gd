extends Node
## Автозагрузка SFX: процедурные звуки игры (сгенерированы tools/gen_audio.py).

const SOUNDS := {
	"step": "res://assets/audio/step.wav",
	"pickup": "res://assets/audio/pickup.wav",
	"click": "res://assets/audio/click.wav",
	"eat": "res://assets/audio/eat.wav",
	"drink": "res://assets/audio/drink.wav",
	"hurt": "res://assets/audio/hurt.wav",
	"shot": "res://assets/audio/shot.wav",
	"explosion": "res://assets/audio/explosion.wav",
	"bark": "res://assets/audio/bark.wav",
	"whine": "res://assets/audio/whine.wav",
	"heartbeat": "res://assets/audio/heartbeat.wav",
	"wind": "res://assets/audio/wind.wav",
	"fire": "res://assets/audio/fire.wav",
	"radio": "res://assets/audio/radio.wav",
	"trade": "res://assets/audio/trade.wav",
	"dog_found": "res://assets/audio/dog_found.wav",
	"lamp_click": "res://assets/audio/lamp_click.wav",
	"step_stone_1": "res://assets/audio/step_stone_1.wav",
	"step_stone_2": "res://assets/audio/step_stone_2.wav",
	"step_stone_3": "res://assets/audio/step_stone_3.wav",
	"step_grass_1": "res://assets/audio/step_grass_1.wav",
	"step_grass_2": "res://assets/audio/step_grass_2.wav",
	"step_wood_1": "res://assets/audio/step_wood_1.wav",
	"step_wood_2": "res://assets/audio/step_wood_2.wav",
	"step_water_1": "res://assets/audio/step_water_1.wav",
	"step_rubble_1": "res://assets/audio/step_rubble_1.wav",
	"step_rubble_2": "res://assets/audio/step_rubble_2.wav",
	"breath_calm": "res://assets/audio/breath_calm.wav",
	"breath_tired": "res://assets/audio/breath_tired.wav",
	"breath_hurt": "res://assets/audio/breath_hurt.wav",
	"breath_cold": "res://assets/audio/breath_cold.wav",
	"lamp_buzz": "res://assets/audio/lamp_buzz.wav",
}

var _cache: Dictionary = {}
var _players: Array = []


func _ready() -> void:
	for key in SOUNDS.keys():
		var path: String = SOUNDS[key]
		if ResourceLoader.exists(path):
			_cache[key] = load(path)


func apply_volume(value: float) -> void:
	var db := linear_to_db(clampf(value, 0.0, 1.0))
	AudioServer.set_bus_volume_db(0, db)


func stream_of(sound: String) -> AudioStream:
	return _cache.get(sound, null)


## Двухмерный звук интерфейса/игрока.
func play(sound: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var stream: AudioStream = _cache.get(sound, null)
	if stream == null:
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch
	add_child(player)
	player.finished.connect(func() -> void: player.queue_free())
	player.play()


## Трёхмерный звук в мире. Возвращает плеер, чтобы можно было остановить.
func play_at(sound: String, parent: Node, position: Vector3, volume_db: float = 0.0, pitch: float = 1.0) -> AudioStreamPlayer3D:
	var stream: AudioStream = _cache.get(sound, null)
	if stream == null or parent == null or not is_instance_valid(parent):
		return null
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.unit_size = 14.0
	player.max_distance = 90.0
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	parent.add_child(player)
	player.global_position = position
	player.finished.connect(func() -> void: player.queue_free())
	player.play()
	return player

extends Node
class_name DayNight
## Смена дня и ночи: солнце, луна, туман, цвет неба.

var sun: DirectionalLight3D
var moon: DirectionalLight3D
var env: Environment
var sky: ProceduralSkyMaterial

var daylight := 1.0


func setup(sun_ref: DirectionalLight3D, moon_ref: DirectionalLight3D, env_ref: Environment, sky_ref: ProceduralSkyMaterial) -> void:
	sun = sun_ref
	moon = moon_ref
	env = env_ref
	sky = sky_ref
	update()


func _process(_delta: float) -> void:
	update()


func update() -> void:
	if sun == null or env == null:
		return
	var t := GameState.time_of_day
	var day_phase := (t - 6.0) / 14.0
	var is_day := day_phase > 0.0 and day_phase < 1.0
	var elevation := 0.0
	if is_day:
		elevation = sin(day_phase * PI)
	daylight = clampf(elevation * 1.6, 0.0, 1.0)

	sun.visible = is_day
	if is_day:
		sun.light_energy = 0.16 + elevation * 1.38
		sun.rotation_degrees = Vector3(-(8.0 + elevation * 72.0), -40.0 + day_phase * 110.0, 0.0)
		var warm := clampf(1.0 - elevation * 2.2, 0.0, 1.0)
		sun.light_color = Color(1.0, 0.95 - warm * 0.34, 0.84 - warm * 0.52)
	else:
		sun.light_energy = 0.0

	moon.visible = not is_day
	if moon != null:
		moon.light_energy = 0.42 if not is_day else 0.0
		moon.light_color = Color(0.55, 0.65, 0.9)
		moon.rotation_degrees = Vector3(-55.0, 35.0, 0.0)

	var ambient := 0.05 + daylight * 0.25
	env.ambient_light_energy = ambient
	env.background_energy_multiplier = 0.12 + daylight * 0.82
	# ночью сильнее bloom, ниже насыщенность и чуть выше контраст — город читается силуэтами
	env.glow_intensity = lerpf(1.3, 0.5, daylight)
	env.glow_bloom = lerpf(0.2, 0.05, daylight)
	env.adjustment_contrast = lerpf(1.24, 1.16, daylight)
	env.adjustment_saturation = lerpf(0.7, 0.92, daylight)
	env.adjustment_brightness = lerpf(0.97, 0.9, daylight) * GameState.brightness
	match GameState.graphics_quality:
		0:
			env.volumetric_fog_density = 0.0
		1:
			env.volumetric_fog_density = lerpf(0.012, 0.005, daylight)
		_:
			env.volumetric_fog_density = lerpf(0.02, 0.008, daylight)

	if sky != null:
		var night_top := Color(0.015, 0.02, 0.045)
		var day_top := Color(0.26, 0.38, 0.55)
		var night_horizon := Color(0.04, 0.05, 0.07)
		var day_horizon := Color(0.62, 0.66, 0.7)
		var dawn := Color(0.7, 0.36, 0.22)
		var near_horizon := clampf(1.0 - absf(day_phase - 0.5) * 2.0, 0.0, 1.0)
		var dawn_mix := clampf(1.0 - near_horizon * 1.8, 0.0, 1.0) if is_day else 0.0
		var top: Color = night_top.lerp(day_top, daylight)
		var horizon: Color = night_horizon.lerp(day_horizon, daylight)
		horizon = horizon.lerp(dawn, dawn_mix * 0.85)
		top = top.lerp(dawn * 0.5, dawn_mix * 0.35)
		sky.sky_top_color = top
		sky.sky_horizon_color = horizon
		sky.ground_horizon_color = horizon.darkened(0.25)
		sky.ground_bottom_color = Color(0.03, 0.03, 0.035)

	# туман
	var fog := 0.0035
	match GameState.weather:
		"fog":
			fog = 0.022
		"rain":
			fog = 0.008
		"storm":
			fog = 0.011
		"snow":
			fog = 0.014
		"ash":
			fog = 0.01
		_:
			fog = 0.0035
	if not is_day:
		fog *= 1.7
	env.fog_enabled = true
	env.fog_density = fog
	env.fog_light_color = Color(0.5, 0.53, 0.58).lerp(Color(0.14, 0.16, 0.22), 1.0 - daylight)
	env.fog_sky_affect = 0.6


func is_night() -> bool:
	return GameState.is_night()

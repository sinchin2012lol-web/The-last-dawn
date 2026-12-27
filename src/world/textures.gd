extends RefCounted
class_name TextureLib
## Процедурные материалы города: бетон, кирпич, асфальт, стекло, дерево.
## Текстуры генерируются шумом (FastNoiseLite → NoiseTexture2D), без внешних файлов.

static var _materials: Dictionary = {}
static var _textures: Dictionary = {}


static func _noise(seed_value: int, freq: float, normal: bool = false, octaves: int = 4) -> NoiseTexture2D:
	var key := "%d_%.4f_%s_%d" % [seed_value, freq, str(normal), octaves]
	if _textures.has(key):
		return _textures[key]
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = freq
	noise.fractal_octaves = octaves
	noise.fractal_gain = 0.55
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	var tex := NoiseTexture2D.new()
	tex.noise = noise
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.generate_mipmaps = true
	if normal:
		tex.as_normal_map = true
		tex.bump_strength = 8.0
	_textures[key] = tex
	return tex


static func _surface(
	key: String,
	color: Color,
	roughness: float,
	metallic: float,
	uv_scale: float,
	freq: float,
	normal_scale: float,
	seed_value: int,
	albedo_mix: Color = Color.WHITE
) -> StandardMaterial3D:
	if _materials.has(key):
		return _materials[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.albedo_texture = _noise(seed_value, freq, false)
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	mat.roughness = roughness
	mat.metallic = metallic
	mat.normal_enabled = true
	mat.normal_texture = _noise(seed_value + 17, freq, true)
	mat.normal_scale = normal_scale
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if albedo_mix != Color.WHITE:
		mat.albedo_color = color.lerp(albedo_mix, 0.25)
	_materials[key] = mat
	return mat


# =====================================================================
#  Основные поверхности
# =====================================================================

static func concrete(shade: int = 0) -> StandardMaterial3D:
	var colors := [
		Color(0.52, 0.52, 0.5), Color(0.46, 0.46, 0.45),
		Color(0.58, 0.56, 0.52), Color(0.42, 0.43, 0.43),
	]
	return _surface("concrete_%d" % shade, colors[shade % colors.size()], 0.92, 0.0, 0.6, 0.05, 0.5, 3 + shade)


static func plaster(shade: int = 0) -> StandardMaterial3D:
	var colors := [
		Color(0.72, 0.7, 0.64), Color(0.66, 0.6, 0.52),
		Color(0.58, 0.6, 0.58), Color(0.74, 0.66, 0.58),
	]
	return _surface("plaster_%d" % shade, colors[shade % colors.size()], 0.95, 0.0, 0.5, 0.03, 0.35, 11 + shade)


static func brick() -> StandardMaterial3D:
	return _surface("brick", Color(0.56, 0.29, 0.23), 0.95, 0.0, 1.2, 0.11, 0.9, 23)


static func asphalt() -> StandardMaterial3D:
	return _surface("asphalt", Color(0.2, 0.2, 0.21), 0.97, 0.0, 0.35, 0.045, 0.45, 31)


static func sidewalk() -> StandardMaterial3D:
	return _surface("sidewalk", Color(0.5, 0.49, 0.46), 0.93, 0.0, 0.9, 0.07, 0.5, 37)


static func ground() -> StandardMaterial3D:
	return _surface("ground", Color(0.32, 0.3, 0.25), 1.0, 0.0, 0.2, 0.02, 0.4, 41)


static func grass() -> StandardMaterial3D:
	return _surface("grass", Color(0.26, 0.34, 0.19), 1.0, 0.0, 0.3, 0.05, 0.35, 43)


static func wood(dark: bool = false) -> StandardMaterial3D:
	if dark:
		return _surface("wood_dark", Color(0.32, 0.22, 0.14), 0.9, 0.0, 1.6, 0.14, 0.7, 47)
	return _surface("wood", Color(0.5, 0.36, 0.22), 0.85, 0.0, 1.6, 0.14, 0.7, 49)


static func metal(rusty: bool = false) -> StandardMaterial3D:
	if rusty:
		return _surface("metal_rust", Color(0.42, 0.29, 0.21), 0.85, 0.4, 1.1, 0.09, 0.6, 53)
	return _surface("metal", Color(0.45, 0.46, 0.48), 0.55, 0.75, 1.1, 0.09, 0.35, 59)


static func roof() -> StandardMaterial3D:
	return _surface("roof", Color(0.3, 0.28, 0.27), 0.8, 0.3, 1.0, 0.07, 0.7, 61)


static func fabric(color: Color) -> StandardMaterial3D:
	var key := "fabric_%s" % color.to_html(false)
	return _surface(key, color, 0.95, 0.0, 2.0, 0.18, 0.25, 67)


# =====================================================================
#  Стекло и окна
# =====================================================================

static func glass(broken: bool = false, dim: bool = false) -> StandardMaterial3D:
	var key := "glass_%s_%s" % [str(broken), str(dim)]
	if _materials.has(key):
		return _materials[key]
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if dim:
		mat.albedo_color = Color(0.32, 0.36, 0.4, 0.55)
		mat.metallic = 0.55
		mat.roughness = 0.22
	else:
		mat.albedo_color = Color(0.62, 0.72, 0.8, 0.28)
		mat.metallic = 0.4
		mat.roughness = 0.06
	mat.emission_enabled = false
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness_texture = null
	if broken:
		mat.albedo_color.a = 0.16
		mat.roughness = 0.5
	_materials[key] = mat
	return mat


static func window_frame(white: bool = true) -> StandardMaterial3D:
	if white:
		return _surface("frame_white", Color(0.88, 0.87, 0.82), 0.65, 0.05, 1.5, 0.2, 0.15, 71)
	return _surface("frame_wood", Color(0.55, 0.42, 0.28), 0.8, 0.0, 1.5, 0.2, 0.2, 73)


static func emissive(color: Color, energy: float = 2.0) -> StandardMaterial3D:
	var key := "emissive_%s_%.1f" % [color.to_html(false), energy]
	if _materials.has(key):
		return _materials[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_materials[key] = mat
	return mat


static func water() -> StandardMaterial3D:
	var key := "water"
	if _materials.has(key):
		return _materials[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.22, 0.24, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.08
	mat.metallic = 0.6
	mat.normal_enabled = true
	mat.normal_texture = _noise(83, 0.02, true)
	mat.normal_scale = 0.6
	mat.uv1_scale = Vector3(6, 6, 6)
	_materials[key] = mat
	return mat


static func reset() -> void:
	_materials.clear()
	_textures.clear()

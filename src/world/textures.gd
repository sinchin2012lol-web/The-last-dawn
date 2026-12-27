extends RefCounted
class_name TextureLib
## Материалы города на процедурных текстурах из assets/textures/.
## Альбедо и карты нормалей готовит tools/gen_textures.py. Если файла нет —
## материал деградирует до шума, игра не падает.

const DIR := "res://assets/textures/"

static var _materials: Dictionary = {}
static var _textures: Dictionary = {}


static func _tex(name: String) -> Texture2D:
	if _textures.has(name):
		return _textures[name]
	var texture: Texture2D = null
	var path := DIR + name + ".png"
	if ResourceLoader.exists(path):
		texture = load(path)
	_textures[name] = texture
	return texture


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


## Материал на текстуре из assets/textures: albedo + normal + трипланарная развёртка.
static func _surface(
	key: String,
	tex_name: String,
	tint: Color,
	roughness: float,
	metallic: float,
	uv: float,
	normal_scale: float,
	metallic_texture := ""
) -> StandardMaterial3D:
	if _materials.has(key):
		return _materials[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	var albedo := _tex(tex_name)
	if albedo != null:
		mat.albedo_texture = albedo
	else:
		mat.albedo_texture = _noise(abs(hash(tex_name)) % 4096, 0.05, false)
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(uv, uv, uv)
	mat.uv1_triplanar_sharpness = 4.0
	mat.roughness = roughness
	mat.metallic = metallic
	if normal_scale > 0.0:
		var normal_map := _tex(tex_name + "_n")
		if normal_map != null:
			mat.normal_enabled = true
			mat.normal_texture = normal_map
			mat.normal_scale = normal_scale
	if metallic_texture != "":
		var mt := _tex(metallic_texture)
		if mt != null:
			mat.metallic_texture = mt
			mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_materials[key] = mat
	return mat


# =====================================================================
#  Основные поверхности (1 единица uv = 1 метр / uv-масштаб)
# =====================================================================

static func concrete(shade: int = 0) -> StandardMaterial3D:
	var tints := [
		Color(1.0, 1.0, 1.0), Color(0.92, 0.93, 0.94),
		Color(1.06, 1.05, 1.0), Color(0.84, 0.86, 0.88),
	]
	return _surface("concrete_%d" % shade, "concrete", tints[shade % tints.size()], 0.94, 0.0, 0.34, 0.9)


static func plaster(shade: int = 0) -> StandardMaterial3D:
	var tints := [
		Color(1.0, 0.97, 0.9), Color(0.95, 0.9, 0.82),
		Color(0.88, 0.94, 0.92), Color(1.02, 0.93, 0.82),
	]
	return _surface("plaster_%d" % shade, "plaster", tints[shade % tints.size()], 0.95, 0.0, 0.30, 0.8)


static func panel_wall(shade: int = 0) -> StandardMaterial3D:
	var tints := [
		Color(1.0, 1.0, 1.0), Color(0.94, 0.96, 1.0),
		Color(1.04, 1.0, 0.94), Color(0.9, 0.92, 0.94),
	]
	return _surface("panel_%d" % shade, "panel", tints[shade % tints.size()], 0.9, 0.0, 0.17, 1.0)


static func brick() -> StandardMaterial3D:
	return _surface("brick", "brick", Color(1.0, 1.0, 1.0), 0.95, 0.0, 0.5, 1.4)


static func asphalt() -> StandardMaterial3D:
	return _surface("asphalt", "asphalt", Color(1.0, 1.0, 1.0), 0.96, 0.0, 0.16, 0.7)


static func sidewalk() -> StandardMaterial3D:
	return _surface("sidewalk", "sidewalk", Color(1.0, 1.0, 1.0), 0.93, 0.0, 0.5, 1.1)


static func ground() -> StandardMaterial3D:
	return _surface("ground", "ground", Color(1.0, 1.0, 1.0), 1.0, 0.0, 0.22, 0.9)


static func grass() -> StandardMaterial3D:
	return _surface("grass", "grass", Color(1.0, 1.0, 0.94), 1.0, 0.0, 0.26, 0.5)


static func wood(dark: bool = false) -> StandardMaterial3D:
	if dark:
		return _surface("wood_dark", "wood", Color(0.72, 0.6, 0.5), 0.9, 0.0, 0.62, 0.8)
	return _surface("wood", "wood", Color(1.0, 1.0, 1.0), 0.85, 0.0, 0.62, 0.8)


static func wood_floor() -> StandardMaterial3D:
	return _surface("wood_floor", "wood", Color(0.95, 0.88, 0.8), 0.7, 0.0, 0.42, 0.5)


static func metal(rusty: bool = false) -> StandardMaterial3D:
	if rusty:
		return _surface("metal_rust", "metal", Color(1.0, 1.0, 1.0), 0.8, 0.45, 0.45, 0.9)
	return _surface("metal", "metal", Color(1.0, 1.0, 1.0), 0.45, 0.8, 0.45, 0.5)


static func roof() -> StandardMaterial3D:
	return _surface("roof", "roof", Color(1.0, 1.0, 1.0), 0.75, 0.35, 0.45, 1.2)


static func tile_wall() -> StandardMaterial3D:
	return _surface("tile_wall", "tile", Color(1.0, 1.0, 1.0), 0.25, 0.0, 0.85, 0.6)


static func wallpaper() -> StandardMaterial3D:
	return _surface("wallpaper", "wallpaper", Color(1.0, 1.0, 1.0), 0.95, 0.0, 0.45, 0.3)


static func fabric(color: Color) -> StandardMaterial3D:
	var key := "fabric_%s" % color.to_html(false)
	if _materials.has(key):
		return _materials[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.albedo_texture = _noise(abs(hash(key)) % 2048, 0.35, false, 3)
	mat.uv1_scale = Vector3(2.5, 2.5, 2.5)
	mat.uv1_triplanar = true
	mat.roughness = 0.95
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_materials[key] = mat
	return mat


## Кора: тёмная, с продольными бороздами.
static func bark() -> StandardMaterial3D:
	var key := "bark"
	if _materials.has(key):
		return _materials[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.3, 0.25, 0.2)
	mat.albedo_texture = _tex("wood")
	if mat.albedo_texture == null:
		mat.albedo_texture = _noise(77, 0.2, false)
	mat.uv1_scale = Vector3(3.0, 0.7, 3.0)
	mat.uv1_triplanar = true
	mat.roughness = 1.0
	var normal_map := _tex("wood_n")
	if normal_map != null:
		mat.normal_enabled = true
		mat.normal_texture = normal_map
		mat.normal_scale = 1.2
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_materials[key] = mat
	return mat


## Листва: матовая, с подсветкой на просвет (backlight) — красиво в контровом свете.
static func foliage(color: Color) -> StandardMaterial3D:
	var key := "foliage_%s" % color.to_html(false)
	if _materials.has(key):
		return _materials[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.albedo_texture = _tex("grass")
	if mat.albedo_texture == null:
		mat.albedo_texture = _noise(abs(hash(key)) % 4096, 0.4, false, 3)
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(2.2, 2.2, 2.2)
	mat.roughness = 0.95
	mat.metallic = 0.0
	mat.backlight_enabled = true
	mat.backlight = color.lightened(0.35)
	mat.backlight_energy = 0.6
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_materials[key] = mat
	return mat


# =====================================================================
#  Стекло, окна, вода
# =====================================================================

static func glass(broken: bool = false, dim: bool = false) -> StandardMaterial3D:
	var key := "glass_%s_%s" % [str(broken), str(dim)]
	if _materials.has(key):
		return _materials[key]
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if dim:
		mat.albedo_color = Color(0.22, 0.26, 0.3, 0.72)
		mat.metallic = 0.6
		mat.roughness = 0.18
	else:
		mat.albedo_color = Color(0.55, 0.66, 0.76, 0.34)
		mat.metallic = 0.35
		mat.roughness = 0.05
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.metallic_specular = 0.85
	if broken:
		mat.albedo_color.a = 0.14
		mat.roughness = 0.55
	_materials[key] = mat
	return mat


## Тёплый светящийся прямоугольник: окна, где ещё горит свет.
static func lit_window(color: Color) -> StandardMaterial3D:
	var key := "lit_%s" % color.to_html(false)
	if _materials.has(key):
		return _materials[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 1.6
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_materials[key] = mat
	return mat


static func window_frame(white: bool = true) -> StandardMaterial3D:
	if white:
		return _surface("frame_white", "plaster", Color(1.06, 1.05, 1.0), 0.6, 0.05, 0.9, 0.2)
	return _surface("frame_wood", "wood", Color(0.85, 0.75, 0.62), 0.8, 0.0, 0.9, 0.3)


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
	mat.albedo_color = Color(0.13, 0.2, 0.22, 0.9)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.06
	mat.metallic = 0.75
	mat.normal_enabled = true
	mat.normal_texture = _noise(83, 0.02, true)
	mat.normal_scale = 0.55
	mat.uv1_scale = Vector3(6, 6, 6)
	_materials[key] = mat
	return mat


static func reset() -> void:
	_materials.clear()
	_textures.clear()

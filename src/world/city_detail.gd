extends RefCounted
class_name CityDetail
## Уличная мебель и наполнение дворов: фонари, люки, трещины, остановки,
## детские площадки, балконы, хлам на крышах.

static var _dark: StandardMaterial3D
static var _sand: StandardMaterial3D


static func dark_mat() -> StandardMaterial3D:
	if _dark == null:
		_dark = StandardMaterial3D.new()
		_dark.albedo_color = Color(0.07, 0.07, 0.075)
		_dark.roughness = 0.95
	return _dark


static func sand_mat() -> StandardMaterial3D:
	if _sand == null:
		_sand = StandardMaterial3D.new()
		_sand.albedo_color = Color(0.52, 0.46, 0.34)
		_sand.roughness = 1.0
		_sand.albedo_texture = TextureLib.ground().albedo_texture
		_sand.uv1_triplanar = true
		_sand.uv1_scale = Vector3(2, 2, 2)
	return _sand


# =====================================================================
#  Примитивы
# =====================================================================

static func box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mesh.mesh = b
	mesh.material_override = mat
	mesh.position = pos
	mesh.rotation = rot
	if size.x * size.y * size.z < 0.2:
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)
	return mesh


static func cyl(parent: Node3D, pos: Vector3, radius: float, height: float, mat: Material, top_radius: float = -1.0) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.bottom_radius = radius
	c.top_radius = radius if top_radius < 0.0 else top_radius
	c.height = height
	c.radial_segments = 10
	mesh.mesh = c
	mesh.material_override = mat
	mesh.position = pos
	if radius * radius * height * 3.0 < 0.2:
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)
	return mesh


static func solid(parent: Node3D, center: Vector3, size: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	shape.shape = b
	shape.position = center
	shape.rotation = rot
	body.add_child(shape)
	parent.add_child(body)
	box(parent, size, center, mat, rot)


# =====================================================================
#  Улица: фонари, люки, трещины, лужи
# =====================================================================

static func street_lamp(parent: Node3D, pos: Vector3, rot_y: float, mode: int, with_light: bool = true) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	root.add_to_group("street_lamps")
	parent.add_child(root)
	var metal := TextureLib.metal(true)
	cyl(root, Vector3(0, 0.3, 0), 0.21, 0.6, TextureLib.concrete(2))
	cyl(root, Vector3(0, 3.6, 0), 0.085, 7.2, metal, 0.06)
	box(root, Vector3(1.5, 0.1, 0.1), Vector3(0.72, 7.15, 0), metal)
	cyl(root, Vector3(1.42, 6.95, 0), 0.42, 0.26, metal, 0.14)
	if with_light:
		var lamp := FlickerLamp.new()
		lamp.cast_shadows = false
		lamp.position = Vector3(1.42, 6.86, 0)
		root.add_child(lamp)
		lamp.setup(mode, Color(1.0, 0.82, 0.56), 3.4, 17.0)
	return root


static func manhole(parent: Node3D, pos: Vector3) -> void:
	var mat := TextureLib.metal(true)
	cyl(parent, Vector3(pos.x, 0.11, pos.z), 0.62, 0.05, mat)
	cyl(parent, Vector3(pos.x, 0.13, pos.z), 0.5, 0.03, TextureLib.metal(false))


static func pothole(parent: Node3D, pos: Vector3, rng: RandomNumberGenerator) -> void:
	var r := rng.randf_range(0.6, 1.6)
	var mesh := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.bottom_radius = r
	c.top_radius = r * 0.92
	c.height = 0.06
	c.radial_segments = 9
	mesh.mesh = c
	mesh.material_override = dark_mat()
	mesh.position = Vector3(pos.x, 0.09, pos.z)
	mesh.scale = Vector3(1.0, 1.0, rng.randf_range(0.6, 1.4))
	parent.add_child(mesh)


static func road_crack(parent: Node3D, pos: Vector3, rng: RandomNumberGenerator) -> void:
	var length := rng.randf_range(2.0, 7.0)
	box(parent, Vector3(rng.randf_range(0.08, 0.2), 0.012, length),
		Vector3(pos.x, 0.105, pos.z), dark_mat(), Vector3(0, rng.randf_range(0, TAU), 0))


static func puddle(parent: Node3D, pos: Vector3, rng: RandomNumberGenerator) -> void:
	var mesh := MeshInstance3D.new()
	var c := CylinderMesh.new()
	var r := rng.randf_range(0.8, 2.2)
	c.bottom_radius = r
	c.top_radius = r
	c.height = 0.02
	c.radial_segments = 12
	mesh.mesh = c
	mesh.material_override = TextureLib.water()
	mesh.position = Vector3(pos.x, 0.075, pos.z)
	mesh.scale = Vector3(1.0, 1.0, rng.randf_range(0.5, 1.5))
	parent.add_child(mesh)


static func curb(parent: Node3D, center: Vector3, size: Vector3) -> void:
	box(parent, size, center, TextureLib.concrete(1))


# =====================================================================
#  Двор: лавки, баки, качели, бельё, сараи
# =====================================================================

static func bench(parent: Node3D, pos: Vector3, rot_y: float = 0.0) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)
	var wood := TextureLib.wood(true)
	for i in range(3):
		box(root, Vector3(1.9, 0.05, 0.13), Vector3(0, 0.45, -0.16 + i * 0.16), wood)
	for i in range(2):
		box(root, Vector3(1.9, 0.13, 0.05), Vector3(0, 0.66 + i * 0.16, -0.24), wood)
	for x in [-0.78, 0.78]:
		box(root, Vector3(0.08, 0.45, 0.5), Vector3(x, 0.22, 0), TextureLib.metal(true))
		box(root, Vector3(0.08, 0.45, 0.06), Vector3(x, 0.66, -0.24), TextureLib.metal(true))
	return root


static func trash_bin(parent: Node3D, pos: Vector3, rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	var metal := TextureLib.metal(true)
	cyl(root, Vector3(0, 0.42, 0), 0.34, 0.84, metal, 0.38)
	cyl(root, Vector3(0, 0.87, 0), 0.4, 0.08, metal)
	root.rotation.y = rng.randf_range(0, TAU)
	if rng.randf() < 0.6:
		# мусор рядом
		for i in range(rng.randi_range(2, 5)):
			box(root, Vector3(rng.randf_range(0.2, 0.5), rng.randf_range(0.1, 0.3), rng.randf_range(0.2, 0.4)),
				Vector3(rng.randf_range(-1.4, 1.4), 0.12, rng.randf_range(-1.4, 1.4)),
				TextureLib.fabric(Color(0.3, 0.28, 0.24)), Vector3(0, rng.randf_range(0, 3.0), 0))
	return root


static func playground(parent: Node3D, pos: Vector3, rot_y: float, rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)
	var metal := TextureLib.metal(true)
	# качели
	var swing := Node3D.new()
	root.add_child(swing)
	for x in [-1.5, 1.5]:
		for z in [-0.7, 0.7]:
			box(swing, Vector3(0.09, 2.1, 0.09), Vector3(x, 1.05, z), metal, Vector3(0.32 * signf(z), 0, 0))
	box(swing, Vector3(3.2, 0.1, 0.1), Vector3(0, 2.05, 0), metal)
	for x in [-0.6, 0.6]:
		box(swing, Vector3(0.03, 1.25, 0.03), Vector3(x, 1.42, 0), metal)
	box(swing, Vector3(1.2, 0.08, 0.36), Vector3(0, 0.78, 0), TextureLib.wood(true))
	# песочница
	var sandbox := Node3D.new()
	sandbox.position = Vector3(3.6, 0, 0.4)
	root.add_child(sandbox)
	box(sandbox, Vector3(3.0, 0.2, 3.0), Vector3(0, 0.1, 0), TextureLib.wood(true))
	box(sandbox, Vector3(2.7, 0.06, 2.7), Vector3(0, 0.21, 0), sand_mat())
	# горка
	var slide := Node3D.new()
	slide.position = Vector3(-4.2, 0, 0)
	root.add_child(slide)
	for i in range(3):
		box(slide, Vector3(0.1, 1.4, 0.1), Vector3(-0.5 + i * 0.5, 0.7, 0.5), metal)
	box(slide, Vector3(1.2, 0.08, 1.2), Vector3(0, 1.42, 0), TextureLib.wood(true))
	box(slide, Vector3(0.7, 0.06, 2.6), Vector3(0.7, 0.75, -0.6), metal, Vector3(-0.42, 0, 0))
	# карусель
	cyl(root, Vector3(0, 0.16, -3.4), 1.3, 0.12, metal)
	cyl(root, Vector3(0, 0.35, -3.4), 0.12, 0.5, metal)
	# урна
	trash_bin(root, Vector3(5.6, 0, -0.6), rng)
	return root


static func laundry(parent: Node3D, pos: Vector3, rot_y: float, rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)
	var metal := TextureLib.metal(true)
	for x in [-3.2, 3.2]:
		cyl(root, Vector3(x, 1.1, 0), 0.05, 2.2, metal)
	for z in [-0.9, 0.9]:
		box(root, Vector3(6.6, 0.02, 0.02), Vector3(0, 2.0, z * 0.3), metal)
		var count := rng.randi_range(2, 4)
		for i in range(count):
			var x := rng.randf_range(-2.8, 2.8)
			var w := rng.randf_range(0.5, 1.0)
			var h := rng.randf_range(0.5, 0.9)
			var colors := [Color(0.75, 0.74, 0.7), Color(0.4, 0.45, 0.5), Color(0.6, 0.5, 0.44), Color(0.5, 0.28, 0.28)]
			box(root, Vector3(w, h, 0.03), Vector3(x, 2.0 - h * 0.5, z * 0.3),
				TextureLib.fabric(colors[rng.randi() % colors.size()]))
	return root


static func woodpile(parent: Node3D, pos: Vector3, rot_y: float, rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)
	var bark := TextureLib.wood(true)
	for row in range(3):
		for i in range(6 - row):
			var log_mesh := cyl(root, Vector3(0, 0.18 + row * 0.34, -1.0 + i * 0.38 + row * 0.19), 0.18, 1.2, bark)
			log_mesh.rotation = Vector3(0, 0, PI * 0.5)
	return root


static func shed(parent: Node3D, pos: Vector3, rot_y: float, rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)
	var wood := TextureLib.wood(true)
	var w := rng.randf_range(2.4, 3.4)
	var d := rng.randf_range(1.8, 2.6)
	box(root, Vector3(w, 2.3, d), Vector3(0, 1.15, 0), wood)
	box(root, Vector3(w + 0.5, 0.12, d + 0.5), Vector3(0, 2.36, 0), TextureLib.roof())
	box(root, Vector3(0.9, 1.8, 0.06), Vector3(0, 0.9, d * 0.5 + 0.02), TextureLib.wood(false))
	return root



# =====================================================================
#  Дом: балконы, козырьки, крыша
# =====================================================================

static func balcony(parent: Node3D, pos: Vector3, width: float, on_front: bool) -> void:
	var concrete := TextureLib.concrete(2)
	var metal := TextureLib.metal(true)
	var depth := 1.3
	var outward := 1.0 if on_front else -1.0
	# плита и ограждение
	box(parent, Vector3(width, 0.14, depth), pos + Vector3(0, 0, depth * 0.5 * outward), concrete)
	box(parent, Vector3(width, 0.06, 0.06), pos + Vector3(0, 1.02, depth * outward), metal)
	box(parent, Vector3(width, 0.05, 0.05), pos + Vector3(0, 0.52, depth * outward), metal)
	var bars := maxi(4, int(width / 0.3))
	for i in range(bars):
		var bx := -width * 0.5 + 0.14 + float(i) * (width - 0.28) / float(maxi(bars - 1, 1))
		box(parent, Vector3(0.035, 1.0, 0.035), pos + Vector3(bx, 0.5, depth * outward), metal)
	for side in [-1.0, 1.0]:
		box(parent, Vector3(0.05, 1.0, depth), pos + Vector3(side * width * 0.5, 0.5, depth * 0.5 * outward), metal)
	# «жизнь» на балконе: бельё, ящики с рассадой, хлам
	var roll := fmod(absf(sin(pos.x * 12.9898 + pos.y * 78.233 + pos.z * 37.719) * 43758.5453), 1.0)
	if roll < 0.35:
		var colors: Array = [Color(0.7, 0.68, 0.62), Color(0.36, 0.42, 0.48), Color(0.5, 0.3, 0.28)]
		for i in range(2):
			box(parent, Vector3(0.6, 0.7, 0.03),
				pos + Vector3(-width * 0.22 + float(i) * 0.9, 0.75, depth * outward * 1.02),
				TextureLib.fabric(colors[int(roll * 300.0 + float(i)) % colors.size()]))
	elif roll < 0.7:
		var green: Material = TextureLib.foliage(Color(0.26, 0.34, 0.18))
		for i in range(2):
			box(parent, Vector3(0.34, 0.24, 0.34), pos + Vector3(-width * 0.25 + float(i) * 0.7, 0.08, depth * outward * 0.9),
				TextureLib.wood(true))
			box(parent, Vector3(0.3, 0.22, 0.3), pos + Vector3(-width * 0.25 + float(i) * 0.7, 0.28, depth * outward * 0.9), green)
	else:
		box(parent, Vector3(0.7, 0.5, 0.6), pos + Vector3(width * 0.28, 0.25, depth * outward * 0.8), metal, Vector3(0, 0.4, 0))


static func ac_unit(parent: Node3D, pos: Vector3, on_front: bool) -> void:
	var metal := TextureLib.metal(false)
	var size := Vector3(0.74, 0.52, 0.34)
	var off := Vector3(0, 0, 0.18 if on_front else -0.18)
	box(parent, size, pos + off, metal)
	box(parent, Vector3(0.52, 0.36, 0.02), pos + off + Vector3(0, 0, 0.2 if on_front else -0.2), TextureLib.metal(true))


static func roof_clutter(parent: Node3D, w: float, d: float, y: float, rng: RandomNumberGenerator) -> void:
	var metal := TextureLib.metal(true)
	var concrete := TextureLib.concrete(3)
	# вентиляция
	for i in range(rng.randi_range(1, 3)):
		var p := Vector3(rng.randf_range(-w * 0.36, w * 0.36), y, rng.randf_range(-d * 0.3, d * 0.3))
		cyl(parent, p + Vector3(0, 0.35, 0), 0.22, 0.7, metal, 0.26)
	if rng.randf() < 0.7:
		# антенна
		var base := Vector3(rng.randf_range(-w * 0.3, w * 0.3), y, rng.randf_range(-d * 0.3, d * 0.3))
		cyl(parent, base + Vector3(0, 1.6, 0), 0.045, 3.2, metal)
		for i in range(rng.randi_range(2, 4)):
			box(parent, Vector3(1.1 - i * 0.2, 0.04, 0.04), base + Vector3(0, 2.4 + i * 0.35, 0), metal)
	if rng.randf() < 0.5:
		# тарелка
		var dish_pos := Vector3(rng.randf_range(-w * 0.35, w * 0.35), y + 0.9, rng.randf_range(-d * 0.3, d * 0.3))
		var dish := cyl(parent, dish_pos, 0.55, 0.06, TextureLib.metal(false), 0.2)
		dish.rotation = Vector3(1.1, rng.randf_range(0, TAU), 0)
	if rng.randf() < 0.6:
		box(parent, Vector3(rng.randf_range(1.2, 2.6), 0.9, rng.randf_range(1.0, 1.8)),
			Vector3(rng.randf_range(-w * 0.3, w * 0.3), y + 0.45, rng.randf_range(-d * 0.25, d * 0.25)), concrete)


## Подъезд: козырёк, ступени, дверная коробка, лампочка над входом.
static func entrance_porch(parent: Node3D, pos: Vector3, width: float, with_light: bool = true) -> void:
	var concrete := TextureLib.concrete(2)
	var metal := TextureLib.metal(true)
	box(parent, Vector3(width, 0.16, 1.8), pos + Vector3(0, 2.75, 0.9), concrete)
	for side in [-1.0, 1.0]:
		cyl(parent, pos + Vector3(side * width * 0.42, 1.4, 1.6), 0.06, 2.7, metal)
	box(parent, Vector3(width + 0.2, 0.12, 0.9), pos + Vector3(0, 0.06, 0.3), concrete)
	box(parent, Vector3(width - 0.2, 0.09, 1.1), pos + Vector3(0, 0.24, 0.6), concrete)
	if with_light:
		var lamp := FlickerLamp.new()
		lamp.cast_shadows = false
		lamp.position = pos + Vector3(0, 2.55, 1.0)
		parent.add_child(lamp)
		var roll := randf()
		var lamp_mode := FlickerLamp.Mode.STEADY
		if roll < 0.22:
			lamp_mode = FlickerLamp.Mode.DYING
		elif roll < 0.38:
			lamp_mode = FlickerLamp.Mode.DEAD
		lamp.setup(lamp_mode, Color(1.0, 0.8, 0.55), 2.0, 8.0)
	else:
		box(parent, Vector3(0.18, 0.12, 0.18), pos + Vector3(0, 2.6, 0.9), TextureLib.metal(false))


# =====================================================================
#  Мелочи: знаки, гидранты, киоски, остановка, заборы
# =====================================================================

static func sign_post(parent: Node3D, pos: Vector3, rot_y: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)
	var metal := TextureLib.metal(true)
	cyl(root, Vector3(0, 1.3, 0), 0.05, 2.6, metal)
	box(root, Vector3(0.6, 0.6, 0.04), Vector3(0, 2.45, 0), TextureLib.emissive(Color(0.72, 0.16, 0.14), 0.15))
	box(root, Vector3(0.42, 0.42, 0.05), Vector3(0, 2.45, 0.01), TextureLib.emissive(Color(0.86, 0.85, 0.8), 0.1))


static func hydrant(parent: Node3D, pos: Vector3) -> void:
	var red := TextureLib.fabric(Color(0.5, 0.12, 0.1))
	cyl(parent, pos + Vector3(0, 0.4, 0), 0.16, 0.8, red)
	cyl(parent, pos + Vector3(0, 0.84, 0), 0.2, 0.12, red)
	for side in [-1.0, 1.0]:
		cyl(parent, pos + Vector3(side * 0.24, 0.55, 0), 0.07, 0.2, red).rotation = Vector3(0, 0, PI * 0.5)


static func kiosk(parent: Node3D, pos: Vector3, rot_y: float) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)
	var metal := TextureLib.metal(true)
	box(root, Vector3(2.6, 2.4, 2.0), Vector3(0, 1.2, 0), metal)
	box(root, Vector3(2.9, 0.16, 2.3), Vector3(0, 2.5, 0), TextureLib.roof())
	box(root, Vector3(1.5, 1.0, 0.06), Vector3(0, 1.55, 1.02), TextureLib.glass(true, true))
	box(root, Vector3(0.8, 1.9, 0.06), Vector3(-0.8, 0.98, 1.03), TextureLib.wood(true))
	box(root, Vector3(2.2, 0.06, 0.3), Vector3(0, 2.05, 1.25), TextureLib.metal(false))
	return root


static func bus_stop(parent: Node3D, pos: Vector3, rot_y: float) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)
	var metal := TextureLib.metal(true)
	for x in [-2.0, 2.0]:
		for z in [-0.8, 0.8]:
			cyl(root, Vector3(x, 1.25, z), 0.07, 2.5, metal)
	box(root, Vector3(4.4, 0.12, 2.0), Vector3(0, 2.5, 0), TextureLib.roof())
	box(root, Vector3(4.2, 1.8, 0.08), Vector3(0, 1.45, -0.85), TextureLib.glass(true, true))
	bench(root, Vector3(0, 0, 0.35))
	box(root, Vector3(0.9, 0.6, 0.06), Vector3(1.9, 1.9, 0.85), TextureLib.emissive(Color(0.75, 0.74, 0.68), 0.1))
	return root


static func rubble_pile(parent: Node3D, pos: Vector3, rng: RandomNumberGenerator) -> void:
	var brick := TextureLib.brick()
	var concrete := TextureLib.concrete(3)
	for i in range(rng.randi_range(6, 14)):
		var mat: Material = brick if rng.randf() < 0.5 else concrete
		box(parent, Vector3(rng.randf_range(0.2, 0.6), rng.randf_range(0.1, 0.3), rng.randf_range(0.2, 0.5)),
			pos + Vector3(rng.randf_range(-1.6, 1.6), rng.randf_range(0.05, 0.35), rng.randf_range(-1.6, 1.6)),
			mat, Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(0, TAU), rng.randf_range(-0.4, 0.4)))


static func fence_line(parent: Node3D, from: Vector3, to: Vector3, height: float, mat: Material) -> void:
	var mid := (from + to) * 0.5
	var length := from.distance_to(to)
	var angle := atan2(to.z - from.z, to.x - from.x)
	box(parent, Vector3(length, height, 0.06), Vector3(mid.x, mid.y + height * 0.5, mid.z), mat, Vector3(0, -angle, 0))


# =====================================================================
#  Городская инфраструктура: провода, опоры, светофоры, площадки
# =====================================================================

## Отрезок трубы/провода/балки между двумя точками — база для всего линейного.
static func beam(parent: Node3D, a: Vector3, b: Vector3, thickness: float, mat: Material) -> void:
	var d := b - a
	var length := d.length()
	if length < 0.02:
		return
	var dir := d / length
	var up := Vector3.UP
	if absf(dir.dot(up)) > 0.98:
		up = Vector3.RIGHT
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(thickness, thickness, length)
	mesh.mesh = bm
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.transform = Transform3D(Basis.looking_at(dir, up), (a + b) * 0.5)
	parent.add_child(mesh)


## Провисающие провода между двумя точками (провисают параболой).
static func wires(parent: Node3D, a: Vector3, b: Vector3, sag: float, count: int = 3) -> void:
	var mat := TextureLib.metal(false)
	for k in range(count):
		var off := Vector3(0.0, 0.0, (float(k) - float(count - 1) * 0.5) * 0.28)
		var prev := a + off
		var segs := 4
		for i in range(1, segs + 1):
			var t := float(i) / float(segs)
			var p := a.lerp(b, t) + off
			var dip := 4.0 * sag * t * (1.0 - t)
			p.y -= dip
			beam(parent, prev, p, 0.035, mat)
			prev = p


## Бетонная опора ЛЭП/связи с траверсами и изоляторами.
static func utility_pole(parent: Node3D, pos: Vector3, rot_y: float, with_transformer: bool = false) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)
	var concrete := TextureLib.concrete(3)
	var metal := TextureLib.metal(true)
	cyl(root, Vector3(0, 4.4, 0), 0.15, 8.8, concrete, 0.1)
	box(root, Vector3(1.9, 0.09, 0.09), Vector3(0, 8.1, 0), metal)
	box(root, Vector3(1.5, 0.09, 0.09), Vector3(0, 7.4, 0), metal)
	for x in [-0.8, 0.0, 0.8]:
		cyl(root, Vector3(x, 8.25, 0), 0.06, 0.22, TextureLib.fabric(Color(0.7, 0.68, 0.62)))
	if with_transformer:
		cyl(root, Vector3(0.42, 6.2, 0), 0.34, 0.95, metal)
		box(root, Vector3(0.12, 1.0, 0.12), Vector3(0.42, 5.7, 0), metal)
	# табличка с номером
	box(root, Vector3(0.2, 0.26, 0.03), Vector3(0, 2.6, 0.17), TextureLib.emissive(Color(0.8, 0.78, 0.7), 0.05))
	return root


## Светофор на консоли: три секции, часть не работает.
static func traffic_light(parent: Node3D, pos: Vector3, rot_y: float, working: bool = true) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)
	var metal := TextureLib.metal(true)
	cyl(root, Vector3(0, 1.9, 0), 0.09, 3.8, metal, 0.075)
	box(root, Vector3(3.0, 0.1, 0.1), Vector3(1.55, 3.75, 0), metal)
	box(root, Vector3(0.34, 1.02, 0.26), Vector3(3.0, 3.3, 0), dark_mat())
	var colors: Array = [Color(0.85, 0.16, 0.12), Color(0.85, 0.66, 0.14), Color(0.2, 0.7, 0.32)]
	for i in range(3):
		var on := working and i == 0
		var mat: Material = TextureLib.emissive(colors[i], 1.6) if on else TextureLib.fabric(colors[i].darkened(0.72))
		var lens := cyl(root, Vector3(3.0, 3.62 - float(i) * 0.32, 0.15), 0.11, 0.06, mat)
		lens.rotation = Vector3(PI * 0.5, 0, 0)
	return root


## Рекламный щит на двух опорах, местами ободранный.
static func billboard(parent: Node3D, pos: Vector3, rot_y: float, rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)
	var metal := TextureLib.metal(true)
	for x in [-2.6, 2.6]:
		cyl(root, Vector3(x, 2.9, 0), 0.13, 5.8, metal)
		box(root, Vector3(0.1, 3.2, 0.1), Vector3(x * 0.62, 3.4, -1.3), metal, Vector3(0.55, 0, 0))
	box(root, Vector3(7.6, 4.0, 0.14), Vector3(0, 6.4, 0.12), TextureLib.metal(false))
	var poster_colors: Array = [Color(0.55, 0.2, 0.18), Color(0.2, 0.32, 0.42), Color(0.6, 0.5, 0.24)]
	var poster: Material = TextureLib.fabric(poster_colors[rng.randi() % poster_colors.size()])
	box(root, Vector3(7.2, 3.6, 0.05), Vector3(0, 6.5, 0.22), poster)
	# ободранные полосы
	for i in range(rng.randi_range(3, 6)):
		var sw := rng.randf_range(0.2, 0.7)
		var sh := rng.randf_range(0.3, 1.4)
		box(root, Vector3(sw, sh, 0.02), Vector3(rng.randf_range(-3.2, 3.2), 6.5 + rng.randf_range(-1.4, 1.4), 0.26),
			TextureLib.fabric(Color(0.72, 0.7, 0.65)), Vector3(0, 0, rng.randf_range(-0.4, 0.4)))
	# рамка
	box(root, Vector3(7.7, 0.12, 0.2), Vector3(0, 4.36, 0.2), metal)
	box(root, Vector3(7.7, 0.12, 0.2), Vector3(0, 8.44, 0.2), metal)
	return root


## Мусорная площадка: бетон, профлист, контейнеры, мусор вокруг.
static func dumpster_area(parent: Node3D, pos: Vector3, rot_y: float, rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)
	var metal := TextureLib.metal(true)
	var thin := TextureLib.metal(false)
	box(root, Vector3(7.2, 0.14, 4.6), Vector3(0, 0.07, 0), TextureLib.concrete(1))
	# профлист за площадкой
	box(root, Vector3(7.6, 2.0, 0.09), Vector3(0, 1.05, -2.25), thin)
	for i in range(4):
		box(root, Vector3(0.1, 1.8, 0.1), Vector3(-3.6 + float(i) * 2.4, 1.0, -2.2), TextureLib.concrete(3))
	var count := rng.randi_range(2, 3)
	for i in range(count):
		var cx := -1.9 + float(i) * 1.9
		box(root, Vector3(1.5, 1.2, 1.1), Vector3(cx, 0.74, 0.15), metal, Vector3(0, rng.randf_range(-0.05, 0.05), 0))
		box(root, Vector3(1.55, 0.08, 1.15), Vector3(cx + 0.08, 1.36, 0.15), thin, Vector3(0.22, 0, 0))
		for k in range(4):
			box(root, Vector3(0.05, 1.05, 1.12), Vector3(cx - 0.56 + float(k) * 0.37, 0.74, 0.15), thin)
	for i in range(rng.randi_range(4, 9)):
		var colors: Array = [Color(0.28, 0.27, 0.24), Color(0.18, 0.2, 0.22), Color(0.4, 0.36, 0.3)]
		box(root, Vector3(rng.randf_range(0.3, 0.8), rng.randf_range(0.18, 0.42), rng.randf_range(0.3, 0.7)),
			Vector3(rng.randf_range(-3.3, 3.3), 0.2, rng.randf_range(-1.7, 2.0)),
			TextureLib.fabric(colors[rng.randi() % colors.size()]), Vector3(0, rng.randf_range(0, TAU), 0))
	return root


## Ряд гаражей-ракушек: часть заперта, часть вскрыта.
static func garage_row(parent: Node3D, pos: Vector3, rot_y: float, rng: RandomNumberGenerator, count: int = 4) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)
	var brick_mat := TextureLib.brick()
	var roof_mat := TextureLib.roof()
	var door_mat := TextureLib.metal(true)
	var dark := dark_mat()
	for i in range(count):
		var cx := (float(i) - float(count - 1) * 0.5) * 3.7
		var box_w := 3.5
		var box_h := rng.randf_range(2.4, 2.7)
		var box_d := 6.0
		box(root, Vector3(box_w, box_h, box_d), Vector3(cx, box_h * 0.5, 0), brick_mat)
		box(root, Vector3(box_w + 0.24, 0.16, box_d + 0.24), Vector3(cx, box_h + 0.06, 0), roof_mat)
		if rng.randf() < 0.3:
			# вскрыт: тёмный проём и задранная створка
			box(root, Vector3(box_w - 0.5, box_h - 0.45, 0.1), Vector3(cx, (box_h - 0.45) * 0.5, box_d * 0.5 - 0.05), dark)
			box(root, Vector3(box_w - 0.45, box_h * 0.55, 0.06), Vector3(cx, box_h - 0.55, box_d * 0.5 + 0.45), door_mat,
				Vector3(-1.1, 0, 0))
		else:
			box(root, Vector3(box_w - 0.45, box_h - 0.35, 0.1), Vector3(cx, (box_h - 0.35) * 0.5, box_d * 0.5 + 0.06), door_mat)
			for k in range(3):
				box(root, Vector3(box_w - 0.5, 0.05, 0.12), Vector3(cx, 0.45 + float(k) * 0.62, box_d * 0.5 + 0.1), TextureLib.metal(false))
			box(root, Vector3(0.22, 0.16, 0.06), Vector3(cx + 0.9, 1.15, box_d * 0.5 + 0.12), TextureLib.metal(false))
	return root


## Решётка ливнёвки у поребрика.
static func storm_drain(parent: Node3D, pos: Vector3, rot_y: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)
	box(root, Vector3(0.9, 0.06, 0.6), Vector3(0, 0.06, 0), dark_mat())
	for i in range(4):
		box(root, Vector3(0.78, 0.03, 0.07), Vector3(0, 0.1, -0.24 + float(i) * 0.16), TextureLib.metal(true))


## Бурьян: пучок тонких стеблей. Цветов немного — материалы кэшируются.
static func weeds(parent: Node3D, pos: Vector3, rng: RandomNumberGenerator) -> void:
	var colors: Array = [Color(0.3, 0.34, 0.18), Color(0.42, 0.4, 0.22), Color(0.24, 0.3, 0.16)]
	var mat: Material = TextureLib.foliage(colors[rng.randi() % colors.size()])
	var count := rng.randi_range(3, 7)
	for i in range(count):
		var h := rng.randf_range(0.3, 0.95)
		var px := pos.x + rng.randf_range(-0.7, 0.7)
		var pz := pos.z + rng.randf_range(-0.7, 0.7)
		box(parent, Vector3(0.05, h, 0.05), Vector3(px, pos.y + h * 0.5, pz), mat,
			Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3)))


## Куча опавших листьев и мусора у стены.
static func leaf_pile(parent: Node3D, pos: Vector3, rng: RandomNumberGenerator) -> void:
	var colors: Array = [Color(0.34, 0.24, 0.12), Color(0.28, 0.2, 0.1), Color(0.38, 0.3, 0.16)]
	var r := rng.randf_range(0.8, 2.0)
	for i in range(rng.randi_range(5, 11)):
		box(parent, Vector3(rng.randf_range(0.1, 0.26), 0.02, rng.randf_range(0.1, 0.24)),
			Vector3(pos.x + rng.randf_range(-r, r), pos.y + 0.03, pos.z + rng.randf_range(-r, r)),
			TextureLib.fabric(colors[rng.randi() % colors.size()]), Vector3(0, rng.randf_range(0, TAU), 0))


## Водонапорная башня на крыше: ноги, бак, лестница.
static func water_tower(parent: Node3D, pos: Vector3) -> void:
	var metal := TextureLib.metal(true)
	var height := 2.4
	for sx in [-0.6, 0.6]:
		for sz in [-0.6, 0.6]:
			beam(parent, pos + Vector3(sx, 0, sz), pos + Vector3(sx * 0.55, height, sz * 0.55), 0.08, metal)
	beam(parent, pos + Vector3(-0.6, height * 0.55, -0.6), pos + Vector3(0.6, height, 0.6), 0.05, metal)
	beam(parent, pos + Vector3(0.6, height * 0.55, -0.6), pos + Vector3(-0.6, height, 0.6), 0.05, metal)
	cyl(parent, pos + Vector3(0, height + 0.9, 0), 0.95, 1.8, TextureLib.metal(false))
	cyl(parent, pos + Vector3(0, height + 1.85, 0), 1.0, 0.16, metal, 0.55)
	for i in range(5):
		box(parent, Vector3(0.5, 0.05, 0.05), pos + Vector3(0, height + 0.2 + float(i) * 0.34, 0.98), metal)


## Кирпичная труба (котельные, частный сектор).
static func chimney(parent: Node3D, pos: Vector3, height: float, width: float = 0.9) -> void:
	var brick_mat := TextureLib.brick()
	box(parent, Vector3(width, height, width), pos + Vector3(0, height * 0.5, 0), brick_mat)
	box(parent, Vector3(width + 0.24, 0.18, width + 0.24), pos + Vector3(0, height + 0.05, 0), TextureLib.concrete(3))
	box(parent, Vector3(width * 0.5, 0.5, width * 0.5), pos + Vector3(0, height + 0.32, 0), dark_mat())


## Грядки в частном секторе: земля, рядки, колышки.
static func garden_bed(parent: Node3D, pos: Vector3, rot_y: float, rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)
	var w := rng.randf_range(2.4, 4.0)
	var d := rng.randf_range(2.0, 3.4)
	box(root, Vector3(w, 0.12, d), Vector3(0, 0.06, 0), TextureLib.ground())
	var green: Material = TextureLib.foliage(Color(0.28, 0.36, 0.18))
	var rows := maxi(2, int(w / 0.7))
	for i in range(rows):
		var rx := -w * 0.5 + 0.4 + float(i) * (w - 0.8) / float(maxi(rows - 1, 1))
		for k in range(rng.randi_range(2, 4)):
			box(root, Vector3(0.16, rng.randf_range(0.2, 0.45), 0.16),
				Vector3(rx, 0.2, rng.randf_range(-d * 0.4, d * 0.4)), green)
	# палки-подпорки
	for i in range(3):
		cyl(root, Vector3(rng.randf_range(-w * 0.5, w * 0.5), 0.45, d * 0.5 - 0.2), 0.03, 0.9, TextureLib.wood(true))
	return root


## Колодец во дворе частного дома.
static func well(parent: Node3D, pos: Vector3) -> void:
	var concrete := TextureLib.concrete(3)
	var wood := TextureLib.wood(true)
	cyl(parent, pos + Vector3(0, 0.45, 0), 0.85, 0.9, concrete)
	cyl(parent, pos + Vector3(0, 0.92, 0), 0.92, 0.1, concrete)
	for sx in [-0.75, 0.75]:
		box(parent, Vector3(0.1, 1.4, 0.1), pos + Vector3(sx, 1.6, 0), wood)
	box(parent, Vector3(1.9, 0.12, 1.1), pos + Vector3(0, 2.35, 0), TextureLib.roof(), Vector3(0, 0, 0.12))
	cyl(parent, pos + Vector3(0, 2.1, 0), 0.07, 1.5, TextureLib.metal(true)).rotation = Vector3(0, 0, PI * 0.5)


## Маркиза/навес над входом или витриной.
static func awning(parent: Node3D, pos: Vector3, width: float, rot_y: float = 0.0) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)
	var colors: Array = [Color(0.5, 0.2, 0.18), Color(0.22, 0.32, 0.3), Color(0.45, 0.38, 0.2)]
	var cloth: Material = TextureLib.fabric(colors[abs(hash(str(snappedf(width, 0.5)))) % colors.size()])
	box(root, Vector3(width, 0.06, 1.5), Vector3(0, 2.9, 0.72), cloth, Vector3(0.24, 0, 0))
	box(root, Vector3(width, 0.34, 0.05), Vector3(0, 2.52, 1.4), cloth)
	for x in [-width * 0.45, width * 0.45]:
		box(root, Vector3(0.05, 0.05, 1.5), Vector3(x, 2.6, 0.75), TextureLib.metal(true), Vector3(0.24, 0, 0))

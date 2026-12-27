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
	box(parent, Vector3(width, 0.12, depth), pos + Vector3(0, 0, depth * 0.5 * outward), concrete)
	box(parent, Vector3(width, 0.9, 0.08), pos + Vector3(0, 0.5, depth * outward), metal)
	for side in [-1.0, 1.0]:
		box(parent, Vector3(0.07, 0.9, depth), pos + Vector3(side * width * 0.5, 0.5, depth * 0.5 * outward), metal)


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

extends RefCounted
class_name InteriorFactory
## Мебель и обстановка: комнаты в квартирах, свет, детали интерьера.

static func box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mesh.mesh = b
	mesh.material_override = mat
	mesh.position = pos
	mesh.rotation = rot
	if size.x * size.y * size.z < 0.12:
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)
	return mesh


static func solid(parent: Node3D, body: Node3D, center: Vector3, size: Vector3, mat: Material) -> void:
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	shape.shape = b
	shape.position = center
	body.add_child(shape)
	box(parent, size, center, mat)


## Потолочный светильник: плафон + тёплый свет.
static func ceiling_lamp(parent: Node3D, pos: Vector3, energy: float = 1.1, color: Color = Color(1.0, 0.86, 0.62), shadows: bool = true) -> OmniLight3D:
	var shade := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.06
	mesh.bottom_radius = 0.26
	mesh.height = 0.16
	mesh.radial_segments = 10
	shade.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 1.4
	mat.roughness = 0.5
	shade.material_override = mat
	shade.position = pos
	parent.add_child(shade)
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = 8.0
	light.omni_attenuation = 1.4
	light.shadow_enabled = shadows
	light.shadow_bias = 0.05
	light.position = pos + Vector3(0, -0.25, 0)
	parent.add_child(light)
	return light


static func radiator(parent: Node3D, pos: Vector3, along_x: bool = true) -> void:
	var mat := TextureLib.metal(true)
	var size := Vector3(1.4, 0.7, 0.14) if along_x else Vector3(0.14, 0.7, 1.4)
	box(parent, size, pos + Vector3(0, 0.5, 0), mat)
	for i in range(6):
		var off := -0.55 + i * 0.22
		var fin_size := Vector3(0.05, 0.62, 0.2) if along_x else Vector3(0.2, 0.62, 0.05)
		var fin_pos := pos + Vector3(off, 0.5, 0) if along_x else pos + Vector3(0, 0.5, off)
		box(parent, fin_size, fin_pos, mat)


static func picture(parent: Node3D, pos: Vector3, along_x: bool, rng: RandomNumberGenerator) -> void:
	var frames := [Color(0.28, 0.2, 0.12), Color(0.5, 0.4, 0.2), Color(0.16, 0.14, 0.12)]
	var colors := [Color(0.3, 0.35, 0.3), Color(0.45, 0.32, 0.22), Color(0.22, 0.26, 0.34)]
	var frame_col: Color = frames[rng.randi() % frames.size()]
	var art_col: Color = colors[rng.randi() % colors.size()]
	var w := rng.randf_range(0.5, 1.1)
	var h := rng.randf_range(0.4, 0.8)
	var size := Vector3(w, h, 0.05) if along_x else Vector3(0.05, h, w)
	box(parent, size, pos, TextureLib.fabric(frame_col))
	var inner := Vector3(w - 0.1, h - 0.1, 0.03) if along_x else Vector3(0.03, h - 0.1, w - 0.1)
	var off := Vector3(0, 0, 0.03) if along_x else Vector3(0.03, 0, 0)
	box(parent, inner, pos + off, TextureLib.fabric(art_col))


static func plant(parent: Node3D, pos: Vector3, rng: RandomNumberGenerator) -> void:
	var pot := MeshInstance3D.new()
	var cyl_mesh := CylinderMesh.new()
	cyl_mesh.top_radius = 0.17
	cyl_mesh.bottom_radius = 0.13
	cyl_mesh.height = 0.3
	cyl_mesh.radial_segments = 8
	pot.mesh = cyl_mesh
	pot.material_override = TextureLib.fabric(Color(0.42, 0.26, 0.18))
	pot.position = pos + Vector3(0, 0.15, 0)
	parent.add_child(pot)
	var hemisphere := SphereMesh.new()
	hemisphere.radius = rng.randf_range(0.24, 0.36)
	hemisphere.height = hemisphere.radius * 1.6
	var leaves := MeshInstance3D.new()
	leaves.mesh = hemisphere
	leaves.material_override = TextureLib.foliage(Color(0.3, 0.36, 0.18))
	leaves.position = pos + Vector3(0, 0.55, 0)
	parent.add_child(leaves)


## Диван у стены: сиденье, спинка, подлокотники, подушки.
static func sofa(parent: Node3D, body: Node3D, pos: Vector3, along_x: bool, fab: Material) -> void:
	var long := 2.1
	var depth := 0.85
	var size := Vector3(long, 0.42, depth) if along_x else Vector3(depth, 0.42, long)
	solid(parent, body, pos + Vector3(0, 0.28, 0), size, fab)
	var back_size := Vector3(long, 0.6, 0.18) if along_x else Vector3(0.18, 0.6, long)
	var back_pos := pos + Vector3(0, 0.69, -depth * 0.5 + 0.09) if along_x else pos + Vector3(-depth * 0.5 + 0.09, 0.69, 0)
	box(parent, back_size, back_pos, fab)
	for side in [-1.0, 1.0]:
		var arm_size := Vector3(0.18, 0.28, depth) if along_x else Vector3(depth, 0.28, 0.18)
		var arm_pos := pos + Vector3(side * long * 0.5, 0.6, 0) if along_x else pos + Vector3(0, 0.6, side * long * 0.5)
		box(parent, arm_size, arm_pos, fab)
	for i in range(2):
		var cush := Vector3(0.55, 0.14, 0.6) if along_x else Vector3(0.6, 0.14, 0.55)
		var cp := pos + Vector3(-0.5 + i * 1.0, 0.56, -0.05) if along_x else pos + Vector3(-0.05, 0.56, -0.5 + i * 1.0)
		box(parent, cush, cp, TextureLib.fabric(Color(0.5, 0.42, 0.32)))


static func table(parent: Node3D, body: Node3D, pos: Vector3, w: float, d: float, mat: Material) -> void:
	solid(parent, body, pos + Vector3(0, 0.72, 0), Vector3(w, 0.07, d), mat)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			box(parent, Vector3(0.07, 0.72, 0.07), pos + Vector3(sx * (w * 0.5 - 0.12), 0.36, sz * (d * 0.5 - 0.12)), mat)


static func chair(parent: Node3D, pos: Vector3, rot_y: float, mat: Material) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)
	box(root, Vector3(0.42, 0.06, 0.42), Vector3(0, 0.45, 0), mat)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			box(root, Vector3(0.05, 0.45, 0.05), Vector3(sx * 0.17, 0.22, sz * 0.17), mat)
	box(root, Vector3(0.42, 0.5, 0.05), Vector3(0, 0.72, -0.19), mat)


static func bed(parent: Node3D, body: Node3D, pos: Vector3, rot_y: float, rng: RandomNumberGenerator) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)
	var wood := TextureLib.wood(true)
	solid(root, body, Vector3(0, 0.28, 0), Vector3(1.7, 0.3, 2.1), wood)
	box(root, Vector3(1.6, 0.22, 2.0), Vector3(0, 0.55, 0), TextureLib.fabric(Color(0.72, 0.7, 0.64)))
	box(root, Vector3(1.5, 0.1, 0.5), Vector3(0, 0.68, -0.72), TextureLib.fabric(Color(0.86, 0.84, 0.8)))
	var blanket := Color(0.34, 0.36, 0.42) if rng.randf() < 0.5 else Color(0.46, 0.3, 0.28)
	box(root, Vector3(1.62, 0.12, 1.35), Vector3(0, 0.66, 0.3), TextureLib.fabric(blanket))
	box(root, Vector3(1.7, 0.7, 0.08), Vector3(0, 0.75, -1.05), wood)
	box(root, Vector3(1.7, 0.4, 0.08), Vector3(0, 0.45, 1.05), wood)


static func wardrobe(parent: Node3D, body: Node3D, pos: Vector3, along_x: bool, rng: RandomNumberGenerator) -> void:
	var mat := TextureLib.wood(true)
	var size := Vector3(1.2, 2.0, 0.6) if along_x else Vector3(0.6, 2.0, 1.2)
	solid(parent, body, pos + Vector3(0, 1.0, 0), size, mat)
	var door_off := Vector3(0, 0, 0.31) if along_x else Vector3(0.31, 0, 0)
	var door_size := Vector3(0.55, 1.9, 0.04) if along_x else Vector3(0.04, 1.9, 0.55)
	for side in [-1.0, 1.0]:
		var p := pos + door_off
		if along_x:
			p += Vector3(side * 0.31, 1.0, 0)
		else:
			p += Vector3(0, 1.0, side * 0.31)
		box(parent, door_size, p, TextureLib.wood(false))
		var handle := MeshInstance3D.new()
		var h := SphereMesh.new()
		h.radius = 0.035
		h.height = 0.07
		handle.mesh = h
		handle.material_override = TextureLib.metal(false)
		handle.position = p + Vector3(0, 0, 0.04) if along_x else p + Vector3(0.04, 0, 0)
		parent.add_child(handle)


static func kitchen_run(parent: Node3D, body: Node3D, rect: Rect2, along_x: bool, rng: RandomNumberGenerator) -> void:
	var wood := TextureLib.wood(false)
	var metal := TextureLib.metal(false)
	var length := minf(rect.size.x if along_x else rect.size.y, 4.4)
	var pos := Vector3(rect.position.x + rect.size.x * 0.5, 0, rect.position.y + rect.size.y * 0.5)
	var depth := 0.62
	var counter_size := Vector3(length, 1.0, depth) if along_x else Vector3(depth, 1.0, length)
	solid(parent, body, pos + Vector3(0, 0.42, 0), Vector3(counter_size.x, 0.84, counter_size.z), wood)
	box(parent, Vector3(length + 0.04, 0.06, depth + 0.06) if along_x else Vector3(depth + 0.06, 0.06, length + 0.04),
		pos + Vector3(0, 0.86, 0), metal)
	# мойка и плита
	if along_x:
		box(parent, Vector3(0.7, 0.05, 0.45), pos + Vector3(-length * 0.25, 0.9, 0), TextureLib.metal(true))
		box(parent, Vector3(0.62, 0.02, 0.4), pos + Vector3(-length * 0.25, 0.88, 0), CityDetail.dark_mat())
		for i in range(4):
			var burner := MeshInstance3D.new()
			var c := CylinderMesh.new()
			c.top_radius = 0.11
			c.bottom_radius = 0.11
			c.height = 0.02
			c.radial_segments = 10
			burner.mesh = c
			burner.material_override = CityDetail.dark_mat()
			burner.position = pos + Vector3(length * 0.22 + (i % 2) * 0.26, 0.9, -0.12 + (i / 2) * 0.24)
			parent.add_child(burner)
	# верхние шкафы
	var upper_size := Vector3(length * 0.7, 0.7, 0.34) if along_x else Vector3(0.34, 0.7, length * 0.7)
	box(parent, upper_size, pos + Vector3(0, 1.65, 0) if along_x else pos + Vector3(0, 1.65, 0), wood)


## Обставить комнату по её прямоугольнику (локальные координаты, пол на y=0.12).
static func furnish_room(parent: Node3D, body: Node3D, rng: RandomNumberGenerator, rect: Rect2, kind: String) -> void:
	var cx := rect.position.x + rect.size.x * 0.5
	var cz := rect.position.y + rect.size.y * 0.5
	match kind:
		"living":
			var fab := TextureLib.fabric(Color(0.36, 0.32, 0.28) if rng.randf() < 0.5 else Color(0.34, 0.36, 0.4))
			sofa(parent, body, Vector3(rect.position.x + 0.7, 0.12, cz), false, fab)
			table(parent, body, Vector3(cx, 0.12, cz), 1.1, 0.7, TextureLib.wood(true))
			box(parent, Vector3(rect.size.x * 0.55, 0.02, rect.size.y * 0.5), Vector3(cx, 0.135, cz), TextureLib.fabric(Color(0.4, 0.24, 0.22)))
			# телевизор на тумбе у противоположной стены
			var tv_x := rect.position.x + rect.size.x - 0.5
			solid(parent, body, Vector3(tv_x, 0.12 + 0.25, cz), Vector3(0.5, 0.5, 1.4), TextureLib.wood(false))
			box(parent, Vector3(0.14, 0.8, 1.1), Vector3(tv_x, 0.12 + 0.9, cz), CityDetail.dark_mat())
			box(parent, Vector3(0.03, 0.66, 0.96), Vector3(tv_x - 0.08, 0.12 + 0.9, cz), TextureLib.glass(true, true))
			picture(parent, Vector3(cx, 1.75, rect.position.y + 0.06), true, rng)
			plant(parent, Vector3(rect.position.x + 0.6, 0.12, rect.position.y + rect.size.y - 0.6), rng)
			radiator(parent, Vector3(cx, 0.12, rect.position.y + 0.25), true)
		"bedroom":
			bed(parent, body, Vector3(rect.position.x + 1.4, 0.12, cz), 0.0, rng)
			wardrobe(parent, body, Vector3(rect.position.x + rect.size.x - 0.6, 0.12, cz - 0.4), false, rng)
			var night := Vector3(rect.position.x + 0.6, 0.12, rect.position.y + 0.6)
			solid(parent, body, night + Vector3(0, 0.28, 0), Vector3(0.5, 0.56, 0.5), TextureLib.wood(false))
			box(parent, Vector3(0.18, 0.26, 0.18), night + Vector3(0, 0.66, 0), TextureLib.fabric(Color(0.8, 0.72, 0.5)))
			picture(parent, Vector3(cx, 1.7, rect.position.y + 0.06), true, rng)
			box(parent, Vector3(rect.size.x * 0.5, 0.02, rect.size.y * 0.4), Vector3(cx, 0.135, cz + 0.4), TextureLib.fabric(Color(0.42, 0.36, 0.3)))
		"kitchen":
			kitchen_run(parent, body, Rect2(rect.position + Vector2(0.2, 0.1), Vector2(rect.size.x - 0.4, 0.6)), true, rng)
			var fridge := Vector3(rect.position.x + rect.size.x - 0.5, 0.12, rect.position.y + rect.size.y - 0.6)
			solid(parent, body, fridge + Vector3(0, 0.9, 0), Vector3(0.7, 1.8, 0.7), TextureLib.metal(false))
			table(parent, body, Vector3(cx, 0.12, cz + 0.3), 1.2, 0.8, TextureLib.wood(false))
			for side in [-1.0, 1.0]:
				chair(parent, Vector3(cx + side * 1.0, 0.12, cz + 0.3), PI * 0.5 * side, TextureLib.wood(true))
			for i in range(3):
				box(parent, Vector3(0.22, 0.16, 0.22), Vector3(cx - 0.3 + i * 0.3, 0.98, cz + 0.3),
					TextureLib.fabric(Color(0.78, 0.76, 0.7)))
			# плитка на стене
			box(parent, Vector3(rect.size.x - 0.6, 1.2, 0.04), Vector3(cx, 1.75, rect.position.y + 0.1), TextureLib.tile_wall())
		"bath":
			box(parent, Vector3(rect.size.x - 0.4, 1.7, 0.04), Vector3(cx, 1.05, rect.position.y + 0.08), TextureLib.tile_wall())
			box(parent, Vector3(1.6, 0.55, 0.75), Vector3(rect.position.x + 1.0, 0.4, rect.position.y + 0.55), TextureLib.fabric(Color(0.82, 0.82, 0.8)))
			box(parent, Vector3(1.4, 0.2, 0.6), Vector3(rect.position.x + 1.0, 0.62, rect.position.y + 0.55), TextureLib.water())
			box(parent, Vector3(0.5, 0.15, 0.4), Vector3(rect.position.x + rect.size.x - 0.6, 0.9, rect.position.y + 0.4), TextureLib.fabric(Color(0.85, 0.85, 0.82)))
			box(parent, Vector3(0.3, 0.7, 0.55), Vector3(rect.position.x + rect.size.x - 0.5, 0.5, rect.position.y + rect.size.y - 0.6), TextureLib.fabric(Color(0.85, 0.85, 0.82)))
			box(parent, Vector3(0.7, 0.5, 0.04), Vector3(cx, 1.6, rect.position.y + 0.12), TextureLib.glass(true, true))
		"office":
			for i in range(2):
				box(parent, Vector3(0.35, 1.8, rect.size.y * 0.6), Vector3(rect.position.x + 0.4 + i * 0.6, 1.02, cz), TextureLib.wood(true))
			table(parent, body, Vector3(cx, 0.12, cz), 1.4, 0.7, TextureLib.wood(false))
			chair(parent, Vector3(cx, 0.12, cz + 1.0), PI, TextureLib.wood(true))
			for i in range(3):
				box(parent, Vector3(0.5, 0.05, 0.35), Vector3(rect.position.x + 0.45, 1.2 + i * 0.5, cz + rng.randf_range(-1.0, 1.0)), TextureLib.fabric(Color(0.4, 0.42, 0.45)))
		_:
			table(parent, body, Vector3(cx, 0.12, cz), 1.2, 0.8, TextureLib.wood(false))


## Квартира на первом этаже: перегородка, две комнаты, свет и мебель.
static func furnish_apartment(parent: Node3D, body: Node3D, rng: RandomNumberGenerator, w: float, d: float, door_offset: float) -> void:
	var inner_w := w - 1.0
	var inner_d := d - 1.0
	var x_min := -inner_w * 0.5
	var z_min := -inner_d * 0.5
	# перегородка вдоль Z: слева большая комната, справа кухня и санузел
	var split := clampf(door_offset - inner_w * 0.18, x_min + inner_w * 0.35, x_min + inner_w * 0.62)
	var part_mat := TextureLib.plaster(rng.randi() % 4)
	var door_gap := 1.3
	var door_z := rng.randf_range(z_min + 1.6, z_min + inner_d - 1.6)
	var wall_len := inner_d
	var segment_a := door_z - door_gap * 0.5 - z_min
	var segment_b := z_min + wall_len - (door_z + door_gap * 0.5)
	if segment_a > 0.3:
		solid(parent, body, Vector3(split, 1.45, z_min + segment_a * 0.5), Vector3(0.16, 2.9, segment_a), part_mat)
	if segment_b > 0.3:
		solid(parent, body, Vector3(split, 1.45, z_min + wall_len - segment_b * 0.5), Vector3(0.16, 2.9, segment_b), part_mat)
	box(parent, Vector3(0.16, 0.55, door_gap), Vector3(split, 2.62, door_z), part_mat)

	# вторая перегородка на правой половине: кухня / санузел
	var right_w := x_min + inner_w - split - 0.3
	if right_w > 3.6:
		var mid_z := clampf(z_min + inner_d * 0.5, z_min + 1.4, z_min + inner_d - 1.4)
		var half := (x_min + inner_w - split) * 0.5
		solid(parent, body, Vector3(split + half, 1.45, mid_z), Vector3(half * 2.0 - 0.2, 2.9, 0.14), part_mat)

	var living := Rect2(Vector2(x_min + 0.3, z_min + 0.3), Vector2(split - x_min - 0.7, inner_d - 0.6))
	furnish_room(parent, body, rng, living, "living")
	# кухня — у входа (юг), санузел — в глубине (север)
	var kitchen := Rect2(Vector2(split + 0.35, z_min + inner_d * 0.52), Vector2(x_min + inner_w - split - 0.6, inner_d * 0.46 - 0.4))
	furnish_room(parent, body, rng, kitchen, "kitchen")
	var bath := Rect2(Vector2(split + 0.35, z_min + 0.3), Vector2(x_min + inner_w - split - 0.6, inner_d * 0.44 - 0.6))
	if bath.size.x > 2.0 and bath.size.y > 1.8:
		furnish_room(parent, body, rng, bath, "bath")

	# свет
	ceiling_lamp(parent, Vector3(living.position.x + living.size.x * 0.5, 2.82, living.position.y + living.size.y * 0.5), 1.0, Color(1.0, 0.86, 0.62), false)
	ceiling_lamp(parent, Vector3(kitchen.position.x + kitchen.size.x * 0.5, 2.82, kitchen.position.y + kitchen.size.y * 0.5), 0.7, Color(1.0, 0.92, 0.76), false)
	# обои на дальней стене
	box(parent, Vector3(inner_w - 0.8, 2.3, 0.04), Vector3(0, 1.3, z_min + 0.05), TextureLib.wallpaper())

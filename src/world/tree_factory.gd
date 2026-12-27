extends RefCounted
class_name TreeFactory
## Осенние деревья и кусты: ствол с ветками, рваная крона из склеенных сфер.
## Всё дерево — 2-3 MeshInstance3D, поэтому сотни деревьев стоят дёшево.

const FOLIAGE_TINTS := [
	Color(0.62, 0.31, 0.12),  # ржавая листва
	Color(0.47, 0.42, 0.16),  # оливковая
	Color(0.35, 0.38, 0.17),  # тёмно-зелёная
	Color(0.7, 0.55, 0.2),    # сухая жёлтая
	Color(0.4, 0.28, 0.16),   # бурая
]


static func _bark_mat() -> StandardMaterial3D:
	return TextureLib.bark()


static func _merge(items: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for item in items:
		st.append_from(item[0], 0, item[1])
	var mesh := st.commit()
	return mesh


static func _branch(from: Vector3, dir: Vector3, length: float, r0: float, r1: float) -> Array:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r1
	mesh.bottom_radius = r0
	mesh.height = length
	mesh.radial_segments = 6
	mesh.rings = 1
	var up := Vector3.UP
	var d := dir.normalized()
	var axis := up.cross(d)
	var basis := Basis()
	if axis.length() < 0.0005:
		basis = Basis()
	else:
		basis = Basis(axis.normalized(), up.angle_to(d))
	var origin := from + d * (length * 0.5)
	return [mesh, Transform3D(basis, origin)]


## Обычное дерево. bare_ratio — доля деревьев без листвы.
static func make(parent: Node3D, rng: RandomNumberGenerator, pos: Vector3,
		scale_mul: float = 1.0, bare_ratio: float = 0.42, collide: bool = true) -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(pos.x, 0.0, pos.z)
	root.rotation.y = rng.randf_range(0.0, TAU)
	root.add_to_group("trees")
	parent.add_child(root)

	var height := rng.randf_range(5.0, 9.4) * scale_mul
	var base_r := height * rng.randf_range(0.032, 0.048)
	var trunk_h := height * rng.randf_range(0.5, 0.66)
	var lean := Vector3(rng.randf_range(-0.035, 0.035), 0.0, rng.randf_range(-0.035, 0.035))

	var wood: Array = []
	var trunk := CylinderMesh.new()
	trunk.top_radius = base_r * 0.5
	trunk.bottom_radius = base_r
	trunk.height = trunk_h
	trunk.radial_segments = 9
	trunk.rings = 2
	wood.append([trunk, Transform3D(Basis(), Vector3(0.0, trunk_h * 0.5, 0.0))])

	# корни-подпорки у комля
	var root_count := rng.randi_range(3, 5)
	for i in range(root_count):
		var a := float(i) / float(root_count) * TAU + rng.randf_range(-0.3, 0.3)
		var d := Vector3(cos(a), -0.28, sin(a)).normalized()
		wood.append(_branch(Vector3(0.0, base_r * 1.6, 0.0), d, base_r * rng.randf_range(2.6, 4.2), base_r * 0.55, base_r * 0.2))

	# ветки от ствола
	var crown_base := trunk_h * rng.randf_range(0.62, 0.8)
	var branch_count := rng.randi_range(3, 6)
	var tips: Array = []
	for i in range(branch_count):
		var a := float(i) / float(branch_count) * TAU + rng.randf_range(-0.5, 0.5)
		var elev := rng.randf_range(0.35, 0.95)  # радианы вверх
		var d := Vector3(cos(a) * cos(elev), sin(elev), sin(a) * cos(elev)).normalized()
		var origin := Vector3(0.0, crown_base + rng.randf_range(-0.5, 0.6) * scale_mul, 0.0)
		var ln := height * rng.randf_range(0.16, 0.3)
		wood.append(_branch(origin, d, ln, base_r * 0.45, base_r * 0.16))
		tips.append(origin + d * ln)
		# ветка второго порядка
		if rng.randf() < 0.75:
			var d2 := (d + Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(0.05, 0.5), rng.randf_range(-0.5, 0.5))).normalized()
			wood.append(_branch(origin + d * ln * 0.6, d2, ln * rng.randf_range(0.4, 0.65), base_r * 0.18, base_r * 0.05))

	var bark := MeshInstance3D.new()
	bark.mesh = _merge(wood)
	bark.material_override = _bark_mat()
	root.add_child(bark)

	# крона
	var with_leaves := rng.randf() > bare_ratio
	if with_leaves:
		var tint: Color = FOLIAGE_TINTS[rng.randi() % FOLIAGE_TINTS.size()]
		var blobs: Array = []
		var crown_center := Vector3(0.0, trunk_h + height * 0.16, 0.0)
		var rx := height * rng.randf_range(0.2, 0.3)
		var ry := height * rng.randf_range(0.12, 0.2)
		var count := rng.randi_range(6, 11)
		for i in range(count):
			var a := rng.randf_range(0.0, TAU)
			var rr := sqrt(rng.randf()) * rx
			var off := Vector3(cos(a) * rr, rng.randf_range(-ry, ry) * 0.9, sin(a) * rr)
			var rad := height * rng.randf_range(0.075, 0.13)
			if i < 3:
				off = off * 0.45  # плотное ядро кроны
				rad *= 1.15
			var sphere := SphereMesh.new()
			sphere.radius = rad
			sphere.height = rad * rng.randf_range(1.4, 1.9)
			sphere.radial_segments = 7
			sphere.rings = 4
			var basis := Basis().scaled(Vector3(rng.randf_range(0.85, 1.2), rng.randf_range(0.7, 1.0), rng.randf_range(0.85, 1.2)))
			basis = basis.rotated(Vector3.UP, rng.randf_range(0.0, TAU))
			blobs.append([sphere, Transform3D(basis, crown_center + off)])
		# немного "веточек сквозь листву"
		for tip in tips:
			if rng.randf() < 0.5:
				wood.append(_branch(tip, Vector3(rng.randf_range(-0.6, 0.6), 0.7, rng.randf_range(-0.6, 0.6)).normalized(), rng.randf_range(0.5, 1.2) * scale_mul, base_r * 0.12, base_r * 0.02))
		var leaves := MeshInstance3D.new()
		leaves.mesh = _merge(blobs)
		leaves.material_override = TextureLib.foliage(tint)
		leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(leaves)
	else:
		# сухое дерево: голые сучья
		var bare: Array = []
		for tip in tips:
			for k in range(rng.randi_range(2, 4)):
				var d := Vector3(rng.randf_range(-0.9, 0.9), rng.randf_range(-0.2, 0.9), rng.randf_range(-0.9, 0.9)).normalized()
				bare.append(_branch(tip, d, height * rng.randf_range(0.06, 0.13), base_r * 0.12, base_r * 0.015))
		if bare.size() > 0:
			var twigs := MeshInstance3D.new()
			twigs.mesh = _merge(bare)
			twigs.material_override = _bark_mat()
			root.add_child(twigs)

	if collide:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = maxf(base_r * 1.5, 0.22)
		cyl.height = trunk_h
		shape.shape = cyl
		shape.position = Vector3(0.0, trunk_h * 0.5, 0.0)
		body.add_child(shape)
		root.add_child(body)

	return root


## Куст: без ствола, несколько низких шаров листвы.
static func make_bush(parent: Node3D, rng: RandomNumberGenerator, pos: Vector3, scale_mul: float = 1.0) -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(pos.x, 0.0, pos.z)
	root.rotation.y = rng.randf_range(0.0, TAU)
	parent.add_child(root)
	var tint: Color = FOLIAGE_TINTS[rng.randi() % FOLIAGE_TINTS.size()]
	var blobs: Array = []
	var count := rng.randi_range(3, 6)
	for i in range(count):
		var sphere := SphereMesh.new()
		var rad := rng.randf_range(0.35, 0.7) * scale_mul
		sphere.radius = rad
		sphere.height = rad * 1.5
		sphere.radial_segments = 6
		sphere.rings = 3
		var off := Vector3(rng.randf_range(-0.7, 0.7), rad * rng.randf_range(0.5, 0.9), rng.randf_range(-0.7, 0.7)) * scale_mul
		blobs.append([sphere, Transform3D(Basis(), off)])
	var leaves := MeshInstance3D.new()
	leaves.mesh = _merge(blobs)
	leaves.material_override = TextureLib.foliage(tint)
	root.add_child(leaves)
	return root

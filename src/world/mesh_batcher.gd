extends RefCounted
class_name MeshBatcher
## Склеивает статические меши здания по материалам: одна коробка на материал
## вместо сотен. Это главный способ поднять FPS в городе — меньше draw call'ов.

## Склеить все статические меши под root. Возвращает, сколько узлов убрано.
static func merge_static(root: Node3D, min_count: int = 4) -> int:
	if root == null or not is_instance_valid(root):
		return 0
	var groups: Dictionary = {}
	_collect(root, root, groups)
	var removed := 0
	for key in groups.keys():
		var items: Array = groups[key]
		if items.size() < min_count:
			continue
		var merged := _merge_group(items)
		if merged == null:
			continue
		var holder: Node3D = items[0]["parent"]
		if holder == null or not is_instance_valid(holder):
			holder = root
		holder.add_child(merged)
		for item in items:
			var node: MeshInstance3D = item["node"]
			if is_instance_valid(node) and node.get_parent() != null:
				node.get_parent().remove_child(node)
				node.queue_free()
				removed += 1
	return removed


static func _collect(node: Node, root: Node3D, groups: Dictionary) -> void:
	for child in node.get_children():
		# узлы со скриптами (лампы, лут, актёры) не трогаем
		if child.get_script() != null:
			continue
		if child is MeshInstance3D:
			var mi := child as MeshInstance3D
			if mi.mesh == null or mi.material_override == null or mi.has_meta("no_batch"):
				continue
			if mi.mesh.get_surface_count() != 1:
				continue
			# склеиваем только примитивы одного класса: у них одинаковый формат вершин
			if not (mi.mesh is PrimitiveMesh):
				continue
			var mat: Material = mi.material_override
			var key := "%d|%s" % [mat.get_instance_id(), mi.mesh.get_class()]
			var list: Array = groups.get(key, [])
			list.append({
				"node": mi,
				"mat": mat,
				"xform": _relative_xform(mi, root),
				"parent": mi.get_parent(),
				"shadow": mi.cast_shadow,
			})
			groups[key] = list
			continue
		if child is Node3D:
			_collect(child, root, groups)


static func _relative_xform(node: Node3D, root: Node3D) -> Transform3D:
	var xform := node.transform
	var parent := node.get_parent()
	while parent != null and parent != root:
		if parent is Node3D:
			xform = (parent as Node3D).transform * xform
		parent = parent.get_parent()
	return xform


static func _merge_group(items: Array) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cast_shadow := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for item in items:
		var node: MeshInstance3D = item["node"]
		st.append_from(node.mesh, 0, item["xform"])
		if int(item["shadow"]) == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
			cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var mesh := st.commit()
	if mesh == null:
		return null
	var inst := MeshInstance3D.new()
	inst.mesh = mesh
	inst.material_override = items[0]["mat"]
	inst.cast_shadow = cast_shadow
	inst.name = "batch"
	return inst


## Снять тени со всех мелких мешей под root (окна, рамы, подоконники, декор).
static func disable_small_shadows(root: Node3D, min_volume: float = 0.05) -> void:
	for child in root.get_children():
		if child.get_script() != null:
			continue
		if child is MeshInstance3D:
			var mi := child as MeshInstance3D
			if mi.mesh is BoxMesh:
				var size: Vector3 = (mi.mesh as BoxMesh).size
				if size.x * size.y * size.z < min_volume:
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif child is Node3D:
			disable_small_shadows(child as Node3D, min_volume)

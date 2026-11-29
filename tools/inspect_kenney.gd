## Model dosyalarının düğüm ağacını ve boyutlarını yazar.
## godot --headless --path . --script res://tools/inspect_models.gd
extends SceneTree


func _initialize() -> void:
	var files: Array[String] = []
	for d in ["res://assets/kenney/factory/", "res://assets/kenney/car/", "res://assets/kenney/characters/", "res://assets/kenney/furniture/"]:
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".glb") or f.ends_with(".obj"):
				files.append(d + f)
	for f in files:
		var res: Resource = load(f)
		var n: Node3D
		if res is PackedScene:
			n = (res as PackedScene).instantiate() as Node3D
		elif res is Mesh:
			n = MeshInstance3D.new()
			(n as MeshInstance3D).mesh = res as Mesh
		if n == null:
			print("!! ", f)
			continue
		var b := _aabb(n)
		var anim := ""
		var ap := n.find_children("*", "AnimationPlayer", true, false)
		if ap.size() > 0:
			anim = " anims=" + str((ap[0] as AnimationPlayer).get_animation_list())
		print(f.get_file(), " size=", b.size.snappedf(0.01), " pos=", b.position.snappedf(0.01), " kids=", n.get_child_count(), anim)
		n.free()
	quit()


func _dump(n: Node, depth: int) -> void:
	if depth > 4:
		return
	for c in n.get_children():
		var extra := ""
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			extra = " mesh aabb=%s tris~%d" % [_aabb(mi).size.snappedf(0.001), _tris(mi.mesh)]
		elif c is Node3D:
			extra = " aabb=%s" % _aabb(c as Node3D).size.snappedf(0.001)
		print("  ".repeat(depth), c.name, " [", c.get_class(), "]", extra)
		_dump(c, depth + 1)


func _tris(m: Mesh) -> int:
	var t := 0
	for i in m.get_surface_count():
		var a := m.surface_get_arrays(i)
		var idx: Variant = a[Mesh.ARRAY_INDEX]
		t += (idx.size() if idx != null else a[Mesh.ARRAY_VERTEX].size()) / 3
	return t


func _xf(base: Node, n: Node3D) -> Transform3D:
	var t := n.transform
	var p := n.get_parent()
	while p != null and p != base and p is Node3D:
		t = (p as Node3D).transform * t
		p = p.get_parent()
	return t


func _aabb(n: Node3D) -> AABB:
	var box := AABB()
	var first := true
	var list: Array = n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D:
		list.append(n)
	for mi in list:
		var m := mi as MeshInstance3D
		var t := _xf(n, m) if m != n else Transform3D.IDENTITY
		var b: AABB = t * m.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box

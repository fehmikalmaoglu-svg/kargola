## Raflarda ve masada görünen ürün modelleri. Model dosyası olan ürünler assets/models'tan
## yüklenir, boyutu ve tabanı normalleştirilir (taban ortası y=0'da). Dosyası olmayanlar
## kategori renginde küçük ürün kutusu olarak görünür. Her ürünün ilk örneği önbelleğe alınır,
## sonrakiler kopyalanır (ağlar paylaşılır).
class_name ProductModels
extends RefCounted

## ürün id -> {"path", "mesh" (yalnızca bu ağ; boşsa hepsi), "size" (en büyük boyut, m), "rot" (y derecesi)}
const MODELS := {
	"notebook": {"path": "res://assets/kenney/furniture_kit/books.glb", "mesh": "", "size": 0.24, "rot": 0.0},
	"lamp": {"path": "res://assets/kenney/furniture_kit/lampSquareTable.glb", "mesh": "", "size": 0.4, "rot": 0.0},
	"pillow": {"path": "res://assets/kenney/furniture_kit/pillow.glb", "mesh": "", "size": 0.36, "rot": 0.0},
	"speaker": {"path": "res://assets/kenney/furniture_kit/speakerSmall.glb", "mesh": "", "size": 0.2, "rot": 0.0},
	"backpack": {"path": "res://assets/models/cc0/backpack_quaternius.glb", "mesh": "", "size": 0.36, "rot": 0.0},
	# Claude Design ile proje için üretilenler (assets/models/design, docs/lisans_kaydi.md)
	"planner": {"path": "res://assets/models/design/planner.glb", "mesh": "", "size": 0.3, "rot": 0.0},
	"smartwatch": {"path": "res://assets/models/design/smartwatch.glb", "mesh": "", "size": 0.3, "rot": 0.0},
	"paint_kit": {"path": "res://assets/models/design/paint_kit.glb", "mesh": "", "size": 0.3, "rot": 0.0},
	"art_markers": {"path": "res://assets/models/design/art_markers.glb", "mesh": "", "size": 0.3, "rot": 0.0},
	"towel": {"path": "res://assets/models/design/towel.glb", "mesh": "", "size": 0.3, "rot": 0.0},
	"earbuds": {"path": "res://assets/models/design/earbuds.glb", "mesh": "", "size": 0.3, "rot": 0.0},
	"pen_set": {"path": "res://assets/models/design/pen_set.glb", "mesh": "", "size": 0.3, "rot": 0.0},
	"mug": {"path": "res://assets/models/design/mug.glb", "mesh": "", "size": 0.3, "rot": 0.0},
	"desk_organizer": {"path": "res://assets/models/design/desk_organizer.glb", "mesh": "", "size": 0.3, "rot": 0.0},
	"power_bank": {"path": "res://assets/models/design/power_bank.glb", "mesh": "", "size": 0.3, "rot": 0.0},
	"charger": {"path": "res://assets/models/design/charger.glb", "mesh": "", "size": 0.3, "rot": 0.0},
	"kettle": {"path": "res://assets/models/design/kettle.glb", "mesh": "", "size": 0.3, "rot": 0.0},
	"phone_case": {"path": "res://assets/models/design/phone_case.glb", "mesh": "", "size": 0.3, "rot": 0.0},
	"thermos": {"path": "res://assets/models/design/thermos.glb", "mesh": "", "size": 0.3, "rot": 0.0},
	"yoga_mat": {"path": "res://assets/models/design/yoga_mat.glb", "mesh": "", "size": 0.3, "rot": 0.0},
	"keyboard": {"path": "res://assets/kenney/furniture/computerKeyboard.obj", "mesh": "", "size": 0.4, "rot": 0.0},
	"monitor": {"path": "res://assets/kenney/furniture/computerScreen.obj", "mesh": "", "size": 0.4, "rot": 0.0},
	"coffee_machine": {"path": "res://assets/kenney/furniture/kitchenCoffeeMachine.obj", "mesh": "", "size": 0.4, "rot": 0.0},
}
const CATEGORY_COLORS := {
	"electronics": Color("#4f7cac"),
	"home": Color("#c9844f"),
	"stationery": Color("#6aa56a"),
}

static var _cache: Dictionary = {}


## Önbellekteki örnekleri serbest bırakır (sahne kapanırken).
static func clear() -> void:
	for n: Node in _cache.values():
		if is_instance_valid(n):
			n.free()
	_cache.clear()


static func has_model(pid: String) -> bool:
	return MODELS.has(pid)


## Bir ürün örneği (rafa konacak boyutta). data: ürünün kategorisi/hacmi için.
static func make(data: GameData, pid: String) -> Node3D:
	if not _cache.has(pid):
		_cache[pid] = _display(_build(data, pid))
	var proto: Node3D = _cache[pid]
	return proto.duplicate() as Node3D


static func _build(data: GameData, pid: String) -> Node3D:
	if MODELS.has(pid):
		var spec: Dictionary = MODELS[pid]
		var resource := load(str(spec["path"]))
		var src: Node3D
		if resource is PackedScene:
			src = (resource as PackedScene).instantiate() as Node3D
		elif resource is Mesh:
			var mesh_node := MeshInstance3D.new()
			mesh_node.mesh = resource as Mesh
			src = mesh_node
		else:
			src = null
		if src != null:
			var picked := src
			if str(spec["mesh"]) != "":
				var only := src.find_child(str(spec["mesh"]), true, false) as MeshInstance3D
				if only != null:
					picked = _copy_mesh(only)
			var out := fit(picked, float(spec["size"]))
			out.rotation_degrees.y = float(spec["rot"])
			var wrap := Node3D.new()
			wrap.add_child(out)
			if picked != src:
				src.free()
			return wrap
	var coded := _coded(pid)
	if coded != null:
		return Props.bake(coded)
	# Ne model ne çizim varsa: hacmine göre boyutlanan, kategori renginde ürün kutusu
	var p: Dictionary = data.products.get(pid, {})
	var col: Color = CATEGORY_COLORS.get(str(p.get("category", "")), Props.CARTON)
	var v := clampf(float(p.get("volume", 1.0)), 0.3, 30.0)
	var s := clampf(0.1 + 0.03 * sqrt(v), 0.12, 0.3)
	var root := Node3D.new()
	Props.box(root, Vector3(s, s * 0.8, s * 0.8), col.lerp(Color.WHITE, 0.15), Vector3(0, s * 0.4, 0))
	Props.box(root, Vector3(s * 0.6, s * 0.3, 0.005), Color("#F4F2EC"), Vector3(0, s * 0.45, s * 0.4 + 0.003))
	return root


## Bir model dosyasını yükleyip en büyük boyutu `size` metre olacak şekilde oturtur (süs eşyaları için).
## mesh verilirse yalnızca o ağ alınır. Dosya yoksa null.
static func load_fit(path: String, size: float, mesh := "", albedo := "") -> Node3D:
	var ps := load(path) as PackedScene
	if ps == null:
		return null
	var src := ps.instantiate() as Node3D
	var picked := src
	if mesh != "":
		var only := src.find_child(mesh, true, false) as MeshInstance3D
		if only != null:
			picked = _copy_mesh(only)
			src.free()
	if albedo != "":
		# Dokusu dosyanın içinde olmayan modeller: renk dokusu ayrıca verilir.
		var tex := load(albedo) as Texture2D
		if tex != null:
			var m := StandardMaterial3D.new()
			m.albedo_texture = tex
			m.roughness = 0.6
			m.metallic = 0.3
			for mi in picked.find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).material_override = m
	return fit(picked, size)


## Tek bir ağın kopyası (malzemeleriyle; dönüşüm sıfırlanmış).
static func _copy_mesh(mi: MeshInstance3D) -> MeshInstance3D:
	var c := MeshInstance3D.new()
	c.mesh = mi.mesh
	for i in mi.get_surface_override_material_count():
		c.set_surface_override_material(i, mi.get_surface_override_material(i))
	c.material_override = mi.material_override
	return c


## Düğümü en büyük boyutu `size` metre olacak şekilde ölçekler, tabanını ortalayıp y=0'a oturtur.
static func fit(n: Node3D, size: float) -> Node3D:
	var box := aabb_of(n)
	var holder := Node3D.new()
	if n.get_parent() != null:
		n.get_parent().remove_child(n)
	holder.add_child(n)
	var m := maxf(box.size.x, maxf(box.size.y, box.size.z))
	var k := size / m if m > 0.0001 else 1.0
	var c := box.get_center()
	n.transform = Transform3D(Basis.from_scale(Vector3.ONE * k), -Vector3(c.x, box.position.y, c.z) * k)
	return holder


## Düğümün kendi koordinatında bütün ağlarının sınır kutusu (sahnede olması gerekmez).
static func aabb_of(n: Node3D) -> AABB:
	var box := AABB()
	var first := true
	var list: Array = n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D:
		list.append(n)
	for mi in list:
		var m := mi as MeshInstance3D
		var t := Transform3D.IDENTITY
		if m != n:
			t = m.transform
			var p := m.get_parent()
			while p != null and p != n and p is Node3D:
				t = (p as Node3D).transform * t
				p = p.get_parent()
		var b: AABB = t * m.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


# --- Kodla yapılan ürünler (Claude Design "Raflardaki ürünler" çizimlerine göre) -------------
# Ölçüler metre; taban y=0, önü +z (rafın önü, kameraya bakar).

static func _b(r: Node3D, x: float, y: float, z: float, w: float, h: float, d: float, c: String) -> MeshInstance3D:
	return Props.box(r, Vector3(w, h, d), Color(c), Vector3(x, y + h * 0.5, z))


static func _c(r: Node3D, x: float, y: float, z: float, rad: float, h: float, c: String, top := -1.0) -> MeshInstance3D:
	return Props.cyl(r, rad, h, Color(c), Vector3(x, y + h * 0.5, z), 14, top)


## Okunurluk ölçeği: gerçek boyutlu ürünler izometrik kameradan nokta gibi kalır. Her ürün
## rafın bir bölmesini dolduracak boyuta getirilir (taban en geniş kenarı DISPLAY_W, yükseklik en
## çok DISPLAY_H); küçükler büyütülür, büyükler küçültülür. Taban ortası y=0'da kalır.
const DISPLAY_W := 0.33
const DISPLAY_H := 0.46


static func _display(n: Node3D) -> Node3D:
	var node := n
	var box := aabb_of(node)
	# Derinliğe uzanan ürünü (klavye gibi) rafın önüne paralel çevir.
	if box.size.z > box.size.x * 1.4:
		node = _wrap(node, Basis(Vector3.UP, PI * 0.5))
		box = aabb_of(node)
	# Yassı ürünler (kalem seti, boya seti, klavye) rafta görünmez: arkaya yaslanmış dik dursun.
	if box.size.y < 0.3 * maxf(box.size.x, box.size.z):
		node = _wrap(node, Basis(Vector3.RIGHT, deg_to_rad(-72.0)))
		box = aabb_of(node)
	var foot := maxf(box.size.x, box.size.z)
	var k := clampf(minf(DISPLAY_W / maxf(foot, 0.001), DISPLAY_H / maxf(box.size.y, 0.001)), 0.4, 3.0)
	var c := box.get_center()
	var wrap := Node3D.new()
	wrap.add_child(node)
	node.transform = Transform3D(Basis.from_scale(Vector3.ONE * k), -Vector3(c.x, box.position.y, c.z) * k) * node.transform
	return wrap


static func _wrap(n: Node3D, b: Basis) -> Node3D:
	var w := Node3D.new()
	w.add_child(n)
	n.transform = Transform3D(b, Vector3.ZERO) * n.transform
	return w


static func _coded(pid: String) -> Node3D:
	var r := Node3D.new()
	match pid:
		"charger":
			_b(r, 0, 0, 0, 0.07, 0.07, 0.06, "#F4F4F2")
			for z in [-0.012, 0.012]:
				_b(r, 0.045, 0.03, z, 0.02, 0.008, 0.006, "#B9BEC6")
			_b(r, 0, 0.07, 0, 0.03, 0.004, 0.012, "#4f7cac")
			for i in 3:
				_c(r, -0.07, 0.006 * i, 0.04, 0.035 - i * 0.003, 0.006, "#30343A")
		"pen_set":
			_b(r, 0, 0, 0, 0.2, 0.025, 0.09, "#DCE6F0")
			var cols := ["#2459B0", "#C0392B", "#2E8B57", "#1F2328"]
			for i in 4:
				_b(r, 0, 0.025, -0.03 + i * 0.02, 0.17, 0.012, 0.012, cols[i])
				_b(r, 0.09, 0.025, -0.03 + i * 0.02, 0.012, 0.012, 0.012, "#C9CED6")
		"towel":
			var cols := ["#3FA7A0", "#F4F2EC", "#E9826F"]
			for i in 3:
				_b(r, 0, i * 0.045, 0, 0.26, 0.042, 0.17, cols[i])
			_b(r, 0, 0, 0, 0.03, 0.137, 0.172, "#D9A15B")
		"speaker":
			_c(r, 0, 0, 0, 0.06, 0.17, "#2A2E33")
			_c(r, 0, 0.05, 0, 0.062, 0.008, "#2F6FD6")
			_c(r, 0, 0.17, 0, 0.035, 0.004, "#5B6068")
		"backpack":
			_b(r, 0, 0, 0, 0.26, 0.36, 0.13, "#2F6FD6")
			_b(r, 0, 0.04, 0.085, 0.2, 0.15, 0.04, "#24456E")
			_b(r, 0, 0.36, 0, 0.12, 0.03, 0.03, "#1F2328")
			_b(r, 0, 0.1, 0.106, 0.12, 0.012, 0.004, "#F2C230")
			for x in [-0.08, 0.08]:
				_b(r, x, 0.05, -0.075, 0.04, 0.28, 0.02, "#24456E")
		"lamp":
			_c(r, 0, 0, 0, 0.08, 0.025, "#2A2E33")
			_b(r, 0, 0.025, 0, 0.018, 0.25, 0.018, "#4A5059")
			_b(r, 0.06, 0.26, 0, 0.14, 0.018, 0.018, "#4A5059")
			_c(r, 0.13, 0.17, 0, 0.09, 0.1, "#F2C230", 0.04)
		"keyboard":
			# Uzun kenarı rafın derinliğine (z) yatırılır
			_b(r, 0, 0, 0, 0.14, 0.025, 0.44, "#2A2E33")
			for row in 4:
				for k in 12:
					_b(r, -0.045 + row * 0.03, 0.025, -0.19 + k * 0.0345, 0.024, 0.008, 0.028, "#4A5059")
			_b(r, 0.062, 0.025, 0, 0.012, 0.008, 0.2, "#4A5059")
		"pillow":
			_b(r, 0, 0, 0, 0.26, 0.1, 0.36, "#EFE3CF")
			_b(r, 0, 0.1, 0, 0.2, 0.025, 0.3, "#F6ECDC")
			_b(r, 0, 0.06, 0, 0.264, 0.008, 0.364, "#C9844F")
		"paint_kit":
			_b(r, 0, 0, 0, 0.26, 0.025, 0.14, "#F4F4F2")
			var cols := ["#C0392B", "#F2C230", "#2E8B57", "#2F6FD6", "#8E5CC4", "#1F2328"]
			for i in 6:
				_b(r, -0.09 + (i % 3) * 0.06, 0.025, -0.03 + (i / 3) * 0.055, 0.045, 0.008, 0.04, cols[i])
			_b(r, 0.11, 0.025, 0, 0.03, 0.006, 0.12, "#9C7246")
		"kettle":
			_c(r, 0, 0, 0, 0.1, 0.02, "#2A2E33")
			_c(r, 0, 0.02, 0, 0.085, 0.2, "#C9CED6")
			_b(r, -0.11, 0.08, 0, 0.03, 0.14, 0.03, "#2A2E33")
			_b(r, 0.1, 0.15, 0, 0.05, 0.03, 0.03, "#C9CED6")
			_c(r, 0, 0.22, 0, 0.03, 0.015, "#2A2E33")
		"monitor":
			# Rafta kutusuyla durur: kutunun önünde ekran resmi
			_b(r, 0, 0, 0, 0.3, 0.42, 0.14, "#E9E4DA")
			_b(r, 0, 0.1, 0.071, 0.26, 0.17, 0.004, "#1F2328")
			_b(r, 0, 0.11, 0.074, 0.23, 0.14, 0.004, "#8FD3FF")
			_b(r, 0, 0.33, 0.071, 0.2, 0.04, 0.004, "#4f7cac")
		"desk_organizer":
			_b(r, -0.06, 0, 0, 0.12, 0.14, 0.12, "#C89A62")
			_b(r, 0.07, 0, 0, 0.14, 0.07, 0.12, "#B5874F")
			_b(r, 0.07, 0.07, -0.04, 0.14, 0.05, 0.04, "#C89A62")
			var cols := ["#2459B0", "#C0392B", "#2E8B57"]
			for i in 3:
				_b(r, -0.08 + i * 0.02, 0.14, -0.02 + i * 0.015, 0.008, 0.07, 0.008, cols[i])
			_b(r, 0.07, 0.07, 0.02, 0.1, 0.012, 0.07, "#F4F2EC")
		"smartwatch":
			# Vitrin kutusunda saat: kayış, gövde, ekran
			_b(r, 0, 0, 0, 0.12, 0.03, 0.1, "#F4F4F2")
			_b(r, 0, 0.03, 0, 0.028, 0.006, 0.1, "#2A2E33")
			_b(r, 0, 0.036, 0, 0.05, 0.014, 0.05, "#30343A")
			_b(r, 0, 0.05, 0, 0.042, 0.003, 0.042, "#2F6FD6")
			_b(r, 0.028, 0.04, 0.012, 0.006, 0.008, 0.008, "#B9BEC6")
		"coffee_machine":
			_b(r, 0, 0, 0, 0.26, 0.03, 0.22, "#2A2E33")
			_b(r, 0, 0.03, -0.06, 0.26, 0.3, 0.1, "#30343A")
			_b(r, 0, 0.26, 0.02, 0.26, 0.07, 0.2, "#30343A")
			_b(r, 0, 0.27, 0.121, 0.12, 0.03, 0.004, "#8FD3FF")
			_c(r, 0.07, 0.03, 0.05, 0.035, 0.07, "#F4F2EC")
			_b(r, -0.04, 0.215, 0.05, 0.05, 0.045, 0.05, "#B9BEC6")
		"phone_case":
			_b(r, 0, 0, 0, 0.09, 0.012, 0.17, "#E9826F")
			_b(r, -0.022, 0.012, -0.06, 0.03, 0.004, 0.03, "#30343A")
			_b(r, 0, 0.012, 0.03, 0.05, 0.002, 0.05, "#F4D3C8")
		"planner":
			_b(r, 0, 0, 0, 0.16, 0.035, 0.22, "#24456E")
			_b(r, 0.004, 0.004, 0, 0.152, 0.027, 0.212, "#F4F2EC")
			_b(r, 0, 0.035, 0, 0.16, 0.002, 0.04, "#F2C230")
			_b(r, 0.07, 0.01, 0.09, 0.012, 0.03, 0.012, "#C0392B")
		"thermos":
			_c(r, 0, 0, 0, 0.04, 0.24, "#2E8B57")
			_c(r, 0, 0.24, 0, 0.042, 0.04, "#30343A")
			_c(r, 0, 0.09, 0, 0.0405, 0.05, "#C9CED6")
		"art_markers":
			_b(r, 0, 0, 0, 0.22, 0.03, 0.15, "#F4F4F2")
			var mcols := ["#C0392B", "#E9826F", "#F2C230", "#2E8B57", "#3FA7A0", "#2F6FD6", "#8E5CC4", "#1F2328"]
			for i in 8:
				_b(r, 0, 0.03, -0.06 + i * 0.017, 0.19, 0.012, 0.012, mcols[i])
		"yoga_mat":
			# Rulo hâlinde, uzun ekseni rafın derinliğine yatık
			var mat := _c(r, 0, 0, 0, 0.06, 0.4, "#8E5CC4")
			mat.rotation_degrees = Vector3(90, 0, 0)
			mat.position = Vector3(0, 0.06, 0)
			var band := _c(r, 0, 0, 0, 0.062, 0.03, "#30343A")
			band.rotation_degrees = Vector3(90, 0, 0)
			band.position = Vector3(0, 0.06, 0.12)
		"power_bank":
			_b(r, 0, 0, 0, 0.08, 0.025, 0.15, "#30343A")
			for i in 4:
				_b(r, -0.025 + i * 0.016, 0.025, 0.05, 0.01, 0.002, 0.01, "#4FD38A" if i < 3 else "#4A5059")
			_b(r, 0, 0.008, 0.076, 0.03, 0.008, 0.002, "#1F2328")
		_:
			r.free()
			return null
	return r

## Raflarda ve masada görünen ürün modelleri. Model dosyası olan ürünler assets/models'tan
## yüklenir, boyutu ve tabanı normalleştirilir (taban ortası y=0'da). Dosyası olmayanlar
## kategori renginde küçük ürün kutusu olarak görünür. Her ürünün ilk örneği önbelleğe alınır,
## sonrakiler kopyalanır (ağlar paylaşılır).
class_name ProductModels
extends RefCounted

## ürün id -> {"path", "mesh" (yalnızca bu ağ; boşsa hepsi), "size" (en büyük boyut, m), "rot" (y derecesi)}
const MODELS := {
	"earbuds": {"path": "res://assets/models/headphones.glb", "mesh": "", "size": 0.2, "rot": 0.0},
	"mug": {"path": "res://assets/models/cafe_cup.glb", "mesh": "Lowpoly Cup", "size": 0.15, "rot": -30.0},
	"notebook": {"path": "res://assets/models/books_lowpoly.glb", "mesh": "BOOKS_01", "size": 0.24, "rot": 0.0},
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
		_cache[pid] = _build(data, pid)
	var proto: Node3D = _cache[pid]
	return proto.duplicate() as Node3D


static func _build(data: GameData, pid: String) -> Node3D:
	if MODELS.has(pid):
		var spec: Dictionary = MODELS[pid]
		var ps := load(str(spec["path"])) as PackedScene
		if ps != null:
			var src := ps.instantiate() as Node3D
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
	# Model yoksa: hacmine göre boyutlanan, kategori renginde ürün kutusu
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
static func load_fit(path: String, size: float, mesh := "") -> Node3D:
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

## Düşük poligonlu 3B nesneler (kodla üretilir, dış model dosyası yok): raflar, masa,
## bant, rampa, insan, el arabası, kamyon, ağaç... Malzemeler renge göre önbelleklenir.
class_name Props
extends RefCounted

const WOOD := Color("#C89A62")
const WOOD_DARK := Color("#9C7246")
const METAL := Color("#8E959E")
const METAL_DARK := Color("#4A5059")
const RACK_UPRIGHT := Color("#2A2D33")
const RACK_BEAM := Color("#E9731C")
const CARTON := Color("#C8A06A")
const TAPE := Color("#E9D9A8")
const HAZARD := Color("#F2C230")
const HAZARD_DARK := Color("#22252A")
const RUBBER := Color("#1E2024")
const SKIN := Color("#E8B58C")

static var _mats: Dictionary = {}

## Bilinen renklerin yüzey özelliği: [pürüzlülük, metaliklik, yansıma (specular)].
## Metal parçalar gök ışığını hafifçe yansıtır, boyalı kirişler yarı mat, kauçuk ve karton mat.
## Listede olmayan renkler: yarı mat boya.
const SURFACES := {
	"8e959e": [0.38, 0.75, 0.5],   # METAL
	"4a5059": [0.45, 0.7, 0.5],    # METAL_DARK
	"2a2d33": [0.5, 0.55, 0.5],    # RACK_UPRIGHT
	"e9731c": [0.55, 0.0, 0.5],    # RACK_BEAM (boyalı çelik)
	"f2c230": [0.6, 0.0, 0.5],     # HAZARD
	"22252a": [0.7, 0.0, 0.4],     # HAZARD_DARK
	"1e2024": [0.95, 0.0, 0.25],   # RUBBER
	"c8a06a": [0.92, 0.0, 0.3],    # CARTON
	"e9d9a8": [0.45, 0.0, 0.5],    # TAPE (bant hafif parlak)
	"c89a62": [0.78, 0.0, 0.4],    # WOOD
	"9c7246": [0.8, 0.0, 0.4],     # WOOD_DARK
	"e8b58c": [0.7, 0.0, 0.45],    # SKIN
}


static func mat(c: Color, unshaded := false, emissive := 0.0) -> StandardMaterial3D:
	var key := "%s|%s|%s" % [c.to_html(), unshaded, emissive]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	var surf: Array = SURFACES.get(c.to_html(false), [0.72, 0.0, 0.45])
	m.roughness = surf[0]
	m.metallic = surf[1]
	m.metallic_specular = surf[2]
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if emissive > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emissive
	_mats[key] = m
	return m


static func box(parent: Node3D, size: Vector3, c: Color, pos := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat(c)
	mi.mesh = bm
	mi.position = pos
	if parent != null:
		parent.add_child(mi)
	return mi


static func cyl(parent: Node3D, radius: float, height: float, c: Color, pos := Vector3.ZERO, sides := 10, top := -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius if top < 0.0 else top
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = sides
	cm.rings = 1
	cm.material = mat(c)
	mi.mesh = cm
	mi.position = pos
	if parent != null:
		parent.add_child(mi)
	return mi


static func ball(parent: Node3D, radius: float, c: Color, pos := Vector3.ZERO, segs := 8) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = segs
	sm.rings = maxi(3, segs / 2)
	sm.material = mat(c)
	mi.mesh = sm
	mi.position = pos
	if parent != null:
		parent.add_child(mi)
	return mi


## Label3D yazısını `max_w` metreye sığdırır: gerekirse yazı boyutunu küçültür (ilk boyut
## "base_size" olarak saklanır, yazı kısalınca geri büyür). Tek satırlık yazılar için.
static func fit_text(l: Label3D, max_w: float) -> void:
	if not l.has_meta("base_size"):
		l.set_meta("base_size", l.font_size)
	var base: int = l.get_meta("base_size")
	l.font_size = base
	var f: Font = l.font if l.font != null else ThemeDB.fallback_font
	var w := f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, base).x * l.pixel_size
	if w > max_w and w > 0.0:
		l.font_size = maxi(8, int(floor(base * max_w / w)))


## Yazının metre cinsinden genişliği (o anki boyutuyla).
static func text_width(l: Label3D) -> float:
	var f: Font = l.font if l.font != null else ThemeDB.fallback_font
	return f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x * l.pixel_size


## Projeye ait model (assets/models/design/<ad>.glb): taban ortası y=0, en büyük boyutu `size` m,
## `rot` derece döndürülür. Modellerin önü -z'dir. Dosya yoksa boş düğüm.
static func design(name: String, size: float, rot := 0.0) -> Node3D:
	var holder := Node3D.new()
	var n := ProductModels.load_fit("res://assets/models/design/%s.glb" % name, size)
	if n != null:
		n.rotation_degrees.y = rot
		holder.add_child(n)
	return holder


## Projeye ait model, dosyadaki ölçü ve orijiniyle (ölçeklenmez, ortalanmaz). Dosya yoksa null.
static func design_raw(name: String) -> Node3D:
	var path := "res://assets/models/design/%s.glb" % name
	if not ResourceLoader.exists(path):
		return null
	var ps := load(path) as PackedScene
	return ps.instantiate() as Node3D if ps != null else null


## design_raw, `rot` derece döndürülmüş bir tutucunun içinde. Dosya yoksa null.
static func design_fixed(name: String, rot := 0.0) -> Node3D:
	var raw := design_raw(name)
	if raw == null:
		return null
	var holder := Node3D.new()
	raw.rotation_degrees.y = rot
	holder.add_child(raw)
	return holder


## Modelde `mat_name` adlı malzemeyi taşıyan yüzeyleri `col` rengine boyar (malzemenin kopyası). Aynı renkteki
## kopya kaynak malzemenin üstünde saklanır: örnekler paylaşır, birleştirme bozulmaz, kaynakla birlikte silinir.
static func tint(root: Node, mat_name: String, col: Color) -> void:
	var key := StringName("tint_" + col.to_html())
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for si in m.mesh.get_surface_count():
			var src := m.get_active_material(si) as BaseMaterial3D
			if src == null or src.resource_name != mat_name:
				continue
			if not src.has_meta(key):
				var made := src.duplicate() as BaseMaterial3D
				made.albedo_color = col
				src.set_meta(key, made)
			m.set_surface_override_material(si, src.get_meta(key))


## Modelde `mat_name` adlı malzemeyi taşıyan yüzeylere `mat` verir (ör. gece yanan ampul).
static func set_mat(root: Node, mat_name: String, mat: Material, shadows := true) -> void:
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for si in m.mesh.get_surface_count():
			var src := m.get_active_material(si)
			if src != null and src.resource_name == mat_name:
				m.set_surface_override_material(si, mat)
				if not shadows:
					m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## n'nin root koordinatındaki dönüşümü.
static func _xf_in(root: Node, n: Node3D) -> Transform3D:
	var xf := n.transform
	var p := n.get_parent()
	while p != null and p != root:
		if p is Node3D:
			xf = (p as Node3D).transform * xf
		p = p.get_parent()
	return xf


## root modelindeki parçanın root koordinatındaki sınır kutusu.
static func part_box(root: Node3D, part: Node3D) -> AABB:
	return _xf_in(root, part) * ProductModels.aabb_of(part)


## Modeldeki `part` parçasını, model koordinatındaki `pivot` noktasında dönen yeni bir düğüme taşır
## ve `dest`e ekler. base: model koordinatından dest koordinatına dönüşüm. Dönen düğüm `name` adını alır.
static func repivot(root: Node3D, part: Node3D, pivot: Vector3, dest: Node3D, base: Transform3D, name: String) -> Node3D:
	var xf := _xf_in(root, part)
	part.get_parent().remove_child(part)
	part.name = name + "_model"
	part.owner = null
	for d in part.find_children("*", "", true, false):
		d.owner = null
	var hinge := Node3D.new()
	hinge.name = name
	hinge.position = base * pivot
	part.transform = Transform3D(Basis(), -hinge.position) * base * xf
	hinge.add_child(part)
	dest.add_child(hinge)
	return hinge


## Firma logosu dokusu (assets/textures/logo_<firma>.png; beyaz, saydam zemin).
static func logo_tex(cid: String) -> Texture2D:
	var path := "res://assets/textures/logo_%s.png" % cid
	if cid == "" or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


## Doku basılı düz levha (yerel +z'ye bakar). col dokuyu boyar.
static func decal(parent: Node3D, tex: Texture2D, size: Vector2, col: Color, pos := Vector3.ZERO, unshaded := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.9
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q.material = m
	mi.mesh = q
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if parent != null:
		parent.add_child(mi)
	return mi


static func label(text: String, size: int = 40, billboard := true) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.006
	l.outline_size = 10
	l.font = UiStyle.font(600)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED if billboard else BaseMaterial3D.BILLBOARD_DISABLED
	l.no_depth_test = billboard
	return l


## Statik parçaları malzemeye göre tek ağda birleştirir (web'de çizim çağrısı azalır).
## Label3D ve adlandırılmış düğümler (Stack, Label, LegL...) olduğu gibi kalır.
static func bake(root: Node3D) -> Node3D:
	var groups := {}     # malzeme -> SurfaceTool
	var mats := {}
	var victims: Array[Node] = []
	_collect(root, root, Transform3D.IDENTITY, groups, mats, victims)
	if victims.size() < 2:
		return root
	var am := ArrayMesh.new()
	for key: Variant in groups:
		var st: SurfaceTool = groups[key]
		st.commit(am)
		am.surface_set_material(am.get_surface_count() - 1, mats[key])
	for v in victims:
		v.get_parent().remove_child(v)
		v.free()
	var mi := MeshInstance3D.new()
	mi.name = "Baked"
	mi.mesh = am
	root.add_child(mi)
	return root


static func _collect(root: Node3D, n: Node, xf: Transform3D, groups: Dictionary, mats: Dictionary, victims: Array[Node]) -> void:
	for c in n.get_children():
		if not (c is Node3D) or c is Label3D:
			continue
		if String(c.name) in ["Stack", "Label", "LegL", "LegR", "ArmL", "ArmR", "Paddle"]:
			continue
		var cxf := xf * (c as Node3D).transform
		if c is MeshInstance3D and (c as MeshInstance3D).mesh != null and (c as MeshInstance3D).get_child_count() == 0:
			var mi := c as MeshInstance3D
			var mesh := mi.mesh
			for si in mesh.get_surface_count():
				var m: Material = mi.get_active_material(si)
				if not groups.has(m):
					var st := SurfaceTool.new()
					st.begin(Mesh.PRIMITIVE_TRIANGLES)
					groups[m] = st
					mats[m] = m
				(groups[m] as SurfaceTool).append_from(mesh, si, cxf)
			victims.append(c)
		else:
			_collect(root, c, cxf, groups, mats, victims)


## Bantlı karton koli (taban ortada, y=0'da).
static func carton(parent: Node3D, size: Vector3, pos := Vector3.ZERO, c: Color = CARTON) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	var model := design_raw("carton")   # birim küp: koli boyuna ölçeklenir
	if model != null:
		model.scale = size
		if c != CARTON:
			tint(model, "karton", c.lightened(0.35))
		n.add_child(model)
		if parent != null:
			parent.add_child(n)
		return n
	box(n, size, c, Vector3(0, size.y * 0.5, 0))
	box(n, Vector3(size.x * 0.22, 0.012, size.z + 0.004), TAPE, Vector3(0, size.y + 0.002, 0))
	if parent != null:
		parent.add_child(n)
	return n


## Kargo etiketli koli: ön yüzde (+z) beyaz etiket, üstünde firma renginde şerit ve barkod çizgileri.
static func parcel(parent: Node3D, size: Vector3, pos: Vector3, band: Color) -> Node3D:
	var n := carton(null, size, pos)
	var lw := size.x * 0.62
	var lh := size.y * 0.62
	var front := size.z * 0.5 + 0.003
	box(n, Vector3(lw, lh, 0.004), Color.WHITE, Vector3(-size.x * 0.08, size.y * 0.5, front))
	box(n, Vector3(lw, lh * 0.24, 0.005), band, Vector3(-size.x * 0.08, size.y * 0.5 + lh * 0.38, front + 0.001))
	for k in 9:
		var bw := lw * (0.03 if k % 3 == 0 else 0.018)
		box(n, Vector3(bw, lh * 0.32, 0.005), Color("#15171A"), Vector3(-size.x * 0.08 - lw * 0.36 + k * lw * 0.09, size.y * 0.5 - lh * 0.18, front + 0.001))
	if parent != null:
		parent.add_child(n)
	return n


## Sarı-siyah ikaz şeridi: uzunluk boyunca dönüşümlü parçalar (x ekseninde).
static func hazard_strip(parent: Node3D, length: float, thick: Vector2, pos: Vector3, along_z := false) -> void:
	var n := maxi(2, int(round(length / 0.25)))
	var seg := length / n
	for i in n:
		var c := HAZARD if i % 2 == 0 else HAZARD_DARK
		var off := -length * 0.5 + seg * (i + 0.5)
		if along_z:
			box(parent, Vector3(thick.x, thick.y, seg), c, pos + Vector3(0, 0, off))
		else:
			box(parent, Vector3(seg, thick.y, thick.x), c, pos + Vector3(off, 0, 0))


# --- Depo parçaları (kökeni ayak izinin ortası; önü +z) ----------------------------------

## Raf katlarının tabla üst yükseklikleri (rafın kendi koordinatında).
const RACK_LEVELS: Array[float] = [0.14, 0.66, 1.18, 1.7]
const RACK_TOP := 2.25

## Siyah dikmeli, turuncu kirişli, ahşap tablalı 4 katlı raf (2x1). Ürünler ve kart main'de eklenir.
## Önü +z; tepede ürün kartının asıldığı kiriş.
static func rack_frame() -> Node3D:
	var model := design_fixed("rack", 180.0)   # modelin önü -z, rafın önü +z
	if model != null:
		return bake(model)
	var root := Node3D.new()
	var h := RACK_TOP
	for sx in [-0.95, 0.95]:
		for sz in [-0.4, 0.4]:
			box(root, Vector3(0.06, h, 0.06), RACK_UPRIGHT, Vector3(sx, h * 0.5, sz))
			box(root, Vector3(0.14, 0.03, 0.14), HAZARD, Vector3(sx, 0.015, sz))
		# Yan çaprazlar
		for k in 4:
			var y := 0.3 + k * 0.5
			var d := box(root, Vector3(0.03, 0.03, 0.86), RACK_UPRIGHT.lightened(0.15), Vector3(sx, y + 0.25, 0))
			d.rotation.x = 0.55 if k % 2 == 0 else -0.55
	for y: float in RACK_LEVELS:
		for sz in [-0.4, 0.4]:
			box(root, Vector3(1.9, 0.08, 0.05), RACK_BEAM, Vector3(0, y - 0.05, sz))
		box(root, Vector3(1.86, 0.025, 0.78), Color("#D9B98A"), Vector3(0, y - 0.0125, 0))
	for sz in [-0.4, 0.4]:
		box(root, Vector3(1.9, 0.08, 0.05), RACK_BEAM, Vector3(0, h - 0.04, sz))
	return bake(root)


## Paketleme masası: ahşap tabla, monitör, klavye, bant makinesi, etiket yazıcı, alt rafta katlı kartonlar.
static func table() -> Node3D:
	var model := design_fixed("packing_table")
	if model != null:
		return bake(model)
	var root := Node3D.new()
	var top_y := 0.86
	box(root, Vector3(1.92, 0.06, 0.86), WOOD, Vector3(0, top_y, 0))
	box(root, Vector3(1.92, 0.04, 0.05), WOOD_DARK, Vector3(0, top_y - 0.03, 0.43))
	for sx in [-0.88, 0.88]:
		for sz in [-0.36, 0.36]:
			box(root, Vector3(0.06, top_y, 0.06), METAL_DARK, Vector3(sx, top_y * 0.5, sz))
	box(root, Vector3(1.8, 0.03, 0.74), METAL, Vector3(0, 0.22, 0))
	for i in 4:
		box(root, Vector3(0.7, 0.025, 0.55), CARTON.darkened(0.05 * i), Vector3(-0.45, 0.25 + i * 0.027, 0))
	carton(root, Vector3(0.4, 0.3, 0.35), Vector3(0.45, 0.235, 0))
	# Bant tabancası (işçinin önünde) ve etiket yazıcı (sol arka köşe); sağ taraf ürünlere ve ekrana
	box(root, Vector3(0.2, 0.1, 0.12), Color("#C0392B"), Vector3(-0.72, top_y + 0.08, 0.2))
	cyl(root, 0.06, 0.05, TAPE, Vector3(-0.72, top_y + 0.16, 0.2)).rotation_degrees.x = 90
	box(root, Vector3(0.22, 0.16, 0.2), Color("#F4F4F2"), Vector3(-0.72, top_y + 0.11, -0.25))
	box(root, Vector3(0.14, 0.005, 0.1), Color.WHITE, Vector3(-0.72, top_y + 0.035, -0.08))
	return bake(root)


## Otomatik bantlama makinesi.
static func taper() -> Node3D:
	var model := design_fixed("taper", 180.0)   # düğmeler ve çıkış +z'de
	if model != null:
		return bake(model)
	var root := Node3D.new()
	box(root, Vector3(0.86, 0.6, 0.8), Color("#4C5A6B"), Vector3(0, 0.3, 0))
	for i in 5:
		cyl(root, 0.04, 0.8, METAL, Vector3(-0.34 + i * 0.17, 0.64, 0), 8).rotation_degrees.x = 90
	for sx in [-0.4, 0.4]:
		box(root, Vector3(0.06, 0.6, 0.06), HAZARD, Vector3(sx, 0.95, 0))
	box(root, Vector3(0.86, 0.14, 0.3), HAZARD, Vector3(0, 1.28, 0))
	cyl(root, 0.08, 0.1, TAPE, Vector3(0, 1.15, 0.0)).rotation_degrees.z = 90
	box(root, Vector3(0.14, 0.1, 0.04), Color("#2ECC71"), Vector3(0.3, 0.45, 0.41))
	return bake(root)


## Bekleme alanı (2x1): toplayıcı robotun sepetleri bıraktığı, mavi çizgili zemin.
static func staging() -> Node3D:
	var root := Node3D.new()
	box(root, Vector3(1.96, 0.02, 0.96), Color("#C9D3E0"), Vector3(0, 0.01, 0))
	for s in [-1.0, 1.0]:
		box(root, Vector3(1.96, 0.025, 0.06), Color("#2459B0"), Vector3(0, 0.013, 0.45 * s))
		box(root, Vector3(0.06, 0.025, 0.96), Color("#2459B0"), Vector3(0.95 * s, 0.013, 0))
	for i in 3:
		box(root, Vector3(0.06, 0.026, 0.6), Color("#2459B0", 0.5), Vector3(-0.5 + i * 0.5, 0.014, 0)).rotation_degrees.y = 45
	return bake(root)


## Masanın yanına takılan bant makinesi (küçük).
static func tape_machine() -> Node3D:
	var model := design_fixed("tape_machine", 180.0)   # düğmeler ve çıkış +z'de
	if model != null:
		return bake(model)
	var root := Node3D.new()
	box(root, Vector3(0.42, 0.34, 0.36), Color("#4C5A6B"), Vector3(0, 0.17, 0))
	box(root, Vector3(0.42, 0.08, 0.14), HAZARD, Vector3(0, 0.5, 0))
	for sx in [-0.18, 0.18]:
		box(root, Vector3(0.04, 0.2, 0.04), METAL, Vector3(sx, 0.4, 0))
	cyl(root, 0.06, 0.08, TAPE, Vector3(0, 0.44, 0.1)).rotation_degrees.z = 90
	box(root, Vector3(0.08, 0.06, 0.02), Color("#2ECC71"), Vector3(0.12, 0.26, 0.19))
	return bake(root)


## Etiket otomatı: yazıcı kutusu ve çıkan etiket.
static func label_machine() -> Node3D:
	var model := design_fixed("label_machine", 180.0)   # düğmeler ve çıkış +z'de
	if model != null:
		return bake(model)
	var root := Node3D.new()
	box(root, Vector3(0.36, 0.26, 0.3), Color("#E9ECEF"), Vector3(0, 0.13, 0))
	box(root, Vector3(0.36, 0.04, 0.3), Color("#2459B0"), Vector3(0, 0.28, 0))
	box(root, Vector3(0.2, 0.005, 0.14), Color.WHITE, Vector3(0, 0.305, 0.12))
	box(root, Vector3(0.06, 0.04, 0.02), Color("#2ECC71"), Vector3(-0.1, 0.18, 0.16))
	return bake(root)


## Toplayıcı robot: tekerlekli gövde, üstünde sepet. "Stack" düğümünde taşınan kutular.
static func picker_robot() -> Node3D:
	var root := Node3D.new()
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	var model := design_raw("picker_robot")   # önü -z (gittiği yön)
	if model != null:
		body.add_child(model)
		var tray := Node3D.new()
		tray.name = "Stack"
		tray.position = Vector3(0, 0.33, 0.04)
		body.add_child(tray)
		return root
	box(body, Vector3(0.62, 0.22, 0.72), Color("#2459B0"), Vector3(0, 0.17, 0))
	box(body, Vector3(0.64, 0.04, 0.74), HAZARD, Vector3(0, 0.07, 0))
	for sx in [-0.28, 0.28]:
		for sz in [-0.28, 0.28]:
			cyl(body, 0.07, 0.06, Color("#22262B"), Vector3(sx, 0.07, sz)).rotation_degrees.z = 90
	box(body, Vector3(0.1, 0.7, 0.1), METAL, Vector3(0, 0.62, -0.3))
	box(body, Vector3(0.3, 0.16, 0.06), Color("#22262B"), Vector3(0, 0.98, -0.3))
	box(body, Vector3(0.22, 0.05, 0.02), Color("#5EE0FF"), Vector3(0, 0.99, -0.265))
	box(body, Vector3(0.56, 0.04, 0.5), METAL, Vector3(0, 0.3, 0.06))
	var stack := Node3D.new()
	stack.name = "Stack"
	stack.position = Vector3(0, 0.32, 0.06)
	body.add_child(stack)
	return root


## Paketleme robotu: masaya sabit kol. "Arm" düğümü döner.
static func packer_robot() -> Node3D:
	var root := Node3D.new()
	var model := design_raw("packer_robot")
	var arm_part := model.find_child("Arm", true, false) as Node3D if model != null else null
	if arm_part != null:
		# Kol masaya (+z) uzanır; model kolu -z'ye uzattığı için 180° çevrilir. Arm tabanın üstünde döner.
		var base := Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
		var b := part_box(model, arm_part)
		repivot(model, arm_part, Vector3(0, b.position.y, 0), root, base, "Arm")
		model.transform = base
		root.add_child(model)
		return root
	cyl(root, 0.2, 0.12, Color("#4C5A6B"), Vector3(0, 0.06, 0), 14)
	var arm := Node3D.new()
	arm.name = "Arm"
	arm.position.y = 0.12
	root.add_child(arm)
	cyl(arm, 0.08, 0.5, HAZARD, Vector3(0, 0.25, 0), 10)
	ball(arm, 0.09, Color("#4C5A6B"), Vector3(0, 0.52, 0))
	box(arm, Vector3(0.08, 0.08, 0.5), HAZARD, Vector3(0, 0.56, 0.22))
	box(arm, Vector3(0.18, 0.06, 0.06), METAL, Vector3(0, 0.52, 0.48))
	return root


## Mal kabul alanı (2x2): ikaz çizgili zemin ve iki palet. "Stack" düğümü paletlerin üstünde.
static func receiving() -> Node3D:
	var root := Node3D.new()
	box(root, Vector3(1.96, 0.02, 1.96), Color("#BDB6A6"), Vector3(0, 0.01, 0))
	for s in [-1.0, 1.0]:
		hazard_strip(root, 1.96, Vector2(0.08, 0.025), Vector3(0, 0.013, 0.94 * s))
		hazard_strip(root, 1.96, Vector2(0.08, 0.025), Vector3(0.94 * s, 0.013, 0), true)
	for px in [-0.45, 0.45]:
		pallet(root, Vector3(px, 0, 0))
	var out := bake(root)
	out.scale.z = 0.5
	return out


static func pallet(parent: Node3D, pos: Vector3) -> void:
	var model := design_raw("pallet")
	if model != null:
		# Model 1,2 × 0,8 m; oyundaki palet yuvası 0,82 (x) × 1,7 (z), üstü 0,11 m.
		var b := ProductModels.aabb_of(model)
		var k := Vector3(0.82 / maxf(b.size.z, 0.01), 0.11 / maxf(b.size.y, 0.01), 1.7 / maxf(b.size.x, 0.01))
		model.transform = Transform3D(Basis.from_scale(k) * Basis(Vector3.UP, PI * 0.5), pos)
		parent.add_child(model)
		return
	for i in 3:
		box(parent, Vector3(0.12, 0.08, 1.7), WOOD_DARK, pos + Vector3(-0.32 + i * 0.32, 0.04, 0))
	for i in 5:
		box(parent, Vector3(0.82, 0.03, 0.22), WOOD, pos + Vector3(0, 0.095, -0.72 + i * 0.36))


## Firma alanı (4x3, kökeni ayak izinin ortası): zeminde firma renginde yarı saydam alan, kalın
## çerçeve ve köşe işaretleri, yerde firma adı, batı kenarında kızağın indiği palet, tavandan
## sarkan tabela. "Stack" düğümü paletin üstünde.
## Firma alanı tabelasının yüksekliği (alanın yerel koordinatında).
const SIGN_Y := 2.45
const SIGN_X := -0.2


static func ramp(col: Color, title: String = "", cid: String = "") -> Node3D:
	var root := Node3D.new()
	# Hafif renk tonu ve ince çerçeve; zeminde yazı yok, soluk büyük logo var.
	box(root, Vector3(3.96, 0.004, 2.96), Color(col.r, col.g, col.b, 0.1), Vector3(0, 0.004, 0))
	for sz in [-1.45, 1.45]:
		box(root, Vector3(3.96, 0.01, 0.06), col, Vector3(0, 0.008, sz))
	for sx in [-1.95, 1.95]:
		box(root, Vector3(0.06, 0.01, 2.96), col, Vector3(sx, 0.008, 0))
	# Kızağın indiği palet (batı kenarı)
	pallet(root, Vector3(-1.05, 0, 0))
	# Kapı önü sarı-siyah eşik (doğu kenarı)
	hazard_strip(root, 2.6, Vector2(0.1, 0.02), Vector3(1.8, 0.012, 0), true)
	var out := bake(root)
	var logo := logo_tex(cid)
	if logo != null:
		var fl := decal(out, logo, Vector2(2.3, 2.3), Color(col.r, col.g, col.b, 0.3), Vector3(0.55, 0.012, 0.05))
		fl.rotation_degrees.x = -90.0
	if title != "":
		# Tavandan sarkan tek tabela: firma renginde, solda logo, sağda ad; altındaki satırı
		# (doluluk ve alım saati) oyun yazar.
		var sign := Node3D.new()
		sign.name = "Sign"
		sign.position = Vector3(SIGN_X, SIGN_Y, 0)
		for sx in [-0.8, 0.8]:
			cyl(sign, 0.012, 1.4, METAL_DARK, Vector3(sx, 1.0, 0), 4)
		box(sign, Vector3(2.3, 0.66, 0.06), col, Vector3.ZERO)
		box(sign, Vector3(2.36, 0.72, 0.04), col.darkened(0.35), Vector3(0, 0, -0.012))
		if logo != null:
			decal(sign, logo, Vector2(0.52, 0.52), Color.WHITE, Vector3(-0.82, 0, 0.032), true)
		var sl := label(title, 46, false)
		sl.outline_size = 0
		sl.modulate = Color.WHITE
		sl.font = UiStyle.font(700)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		sl.position = Vector3(-0.5, 0.12, 0.034)
		fit_text(sl, 1.6)
		sign.add_child(sl)
		out.add_child(sign)
	var stack := Node3D.new()
	stack.name = "Stack"
	stack.position = Vector3(-1.05, 0.11, 0)
	out.add_child(stack)
	return out


## Ayırıcı (2 x n, kökeni ayak izinin ortası): batı sütunda kuzeye uzanan bant (omurga), her firma
## alanının hizasında doğuya inen rulolu kızak ve omurganın üstünde menteşeli ayırma kolu
## ("Paddle_<firma>"). drops: firma -> omurga boyunca yerel z.
static func sorter(length: float, drops: Dictionary) -> Node3D:
	var root := Node3D.new()
	# Omurga kuzey uçtan yatay bandın güney korkuluğuna kadar; batı korkuluğu bandın girdiği
	# ağızda kesilir (iki bant üst üste binmez).
	var spine := conveyor(length - 0.19, {-1: 0.62})
	spine.position = Vector3(-0.5, 0, -0.095)
	root.add_child(spine)
	for cid: String in drops:
		var z: float = drops[cid]
		var chute := Node3D.new()
		chute.position = Vector3(0.45, BELT_TOP - 0.17, z)
		chute.rotation.z = -0.28
		var chute_model := design_raw("sorter_chute")
		if chute_model != null:
			chute_model.position.y = -0.02
			chute.add_child(chute_model)
		else:
			box(chute, Vector3(1.1, 0.04, 0.6), METAL, Vector3.ZERO)
			for k in 6:
				cyl(chute, 0.03, 0.56, Color("#C3C8CE"), Vector3(-0.45 + k * 0.18, 0.04, 0), 6).rotation_degrees.x = 90
			for sz in [-0.31, 0.31]:
				box(chute, Vector3(1.1, 0.12, 0.03), HAZARD, Vector3(0, 0.07, sz))
		root.add_child(chute)
		for sz in [-0.22, 0.22]:
			box(root, Vector3(0.05, 0.22, 0.05), METAL_DARK, Vector3(0.9, 0.11, z + sz))
	var out := bake(root)
	for cid: String in drops:
		var z: float = drops[cid]
		var paddle := Node3D.new()
		paddle.name = "Paddle_" + cid
		paddle.position = Vector3(-0.78, BELT_TOP + 0.09, z + 0.3)
		out.add_child(paddle)
		var paddle_model := design_raw("sorter_paddle")   # orijin mil tabanında, palet -z'ye uzanır
		if paddle_model != null:
			paddle_model.position.y = -0.09
			paddle.add_child(paddle_model)
			continue
		box(paddle, Vector3(0.05, 0.14, 0.6), HAZARD, Vector3(0, 0, -0.3))
		cyl(paddle, 0.04, 0.22, METAL_DARK, Vector3(0, 0.02, 0), 8)
		# Kol menteşesinin üstünde küçük sinyal lambası
		var lamp := ball(null, 0.05, Color("#3DDC84"), Vector3(-0.85, BELT_TOP + 0.3, z + 0.3), 6)
		lamp.material_override = mat(Color("#3DDC84"), false, 1.5)
		out.add_child(lamp)
	return out


## Salon içi ofis (4x4, kökeni ayak izinin ortası): alçak cam bölme, masalar, bilgisayarlar,
## dolap, bitki. Kuzey kenarında salona bakan canlı pano için "Board" noktası.
static func office() -> Node3D:
	var root := Node3D.new()
	var w := 3.96
	var d := 3.96
	var frame := Color("#3A4048")
	box(root, Vector3(w, 0.05, d), Color("#8FA8C0"), Vector3(0, 0.025, 0))
	# Alçak dolu taban + cam bölme (kuzey ve doğu); güneyi açık
	for spec: Array in [[Vector3(w, 0.5, 0.08), Vector3(0, 0.25, -d * 0.5)], [Vector3(0.08, 0.5, d), Vector3(w * 0.5, 0.25, 0)]]:
		box(root, spec[0], Color("#E9E4DA"), spec[1])
	var glass := mat(Color("#BFE0F2", 0.3))
	for spec: Array in [[Vector3(w, 1.5, 0.04), Vector3(0, 1.25, -d * 0.5)], [Vector3(0.04, 1.5, d - 1.1), Vector3(w * 0.5, 1.25, 0.55)]]:
		var g := box(null, spec[0], Color.WHITE, spec[1])
		g.material_override = glass
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(g)
	for i in 5:
		box(root, Vector3(0.06, 2.0, 0.06), frame, Vector3(-w * 0.5 + i * w / 4.0, 1.0, -d * 0.5))
	for i in 4:
		box(root, Vector3(0.06, 2.0, 0.06), frame, Vector3(w * 0.5, 1.0, -d * 0.5 + 1.1 + i * (d - 1.1) / 3.0))
	box(root, Vector3(w, 0.06, 0.08), frame, Vector3(0, 2.0, -d * 0.5))
	box(root, Vector3(0.08, 0.06, d - 1.1), frame, Vector3(w * 0.5, 2.0, 0.55))
	# Su sebili (kuzeydoğu köşe; model önü odanın ortasına bakar)
	var cooler := design_fixed("water_cooler", 135.0)
	if cooler == null:
		box(root, Vector3(0.32, 0.9, 0.32), Color("#ECECEC"), Vector3(w * 0.5 - 0.35, 0.45, -d * 0.5 + 0.35))
		cyl(root, 0.14, 0.4, Color("#8FC6F0"), Vector3(w * 0.5 - 0.35, 1.1, -d * 0.5 + 0.35), 10)
	var out := bake(root)
	if cooler != null:
		cooler.position = Vector3(w * 0.5 - 0.35, 0, -d * 0.5 + 0.35)
		out.add_child(cooler)
	# Masalar, ekranlar (kameraya, güneye bakar), klavyeler, sandalyeler (assets/models/design)
	for i in 2:
		var dx := -0.9 + i * 1.6
		var dz := -0.6
		var desk := design("office_desk", 1.32, 180.0)
		desk.position = Vector3(dx, 0.05, dz)
		out.add_child(desk)
		var scr := design("monitor", 0.5, 180.0)
		scr.position = Vector3(dx, 0.74, dz - 0.12)
		out.add_child(scr)
		var kb := design("keyboard", 0.37, 180.0)
		kb.position = Vector3(dx, 0.74, dz + 0.12)
		out.add_child(kb)
		var chair := design("office_chair", 1.0, 15.0 - i * 30.0)
		chair.position = Vector3(dx, 0.05, dz + 0.7)
		out.add_child(chair)
	# Batı duvarında dolaplar (önleri ofise bakar), köşede saksı bitkisi, kahve makinesi
	for i in 2:
		var bc := design("cabinet", 1.45, -90.0)
		bc.position = Vector3(-w * 0.5 + 0.28, 0.05, 0.25 + i * 0.72)
		out.add_child(bc)
	var plant := design("potted_plant", 1.1)
	plant.position = Vector3(w * 0.5 - 0.4, 0.05, d * 0.5 - 0.4)
	out.add_child(plant)
	var coffee := design("coffee_machine", 0.4, 180.0)
	coffee.position = Vector3(w * 0.5 - 0.35, 0.95, -d * 0.5 + 0.9)
	out.add_child(coffee)
	box(out, Vector3(0.4, 0.9, 0.4), Color("#E9E4DA"), Vector3(w * 0.5 - 0.35, 0.45, -d * 0.5 + 0.9))
	var sign := label("OFİS", 54, false)
	sign.outline_size = 0
	sign.modulate = Color("#1F2328")
	sign.position = Vector3(w * 0.5 + 0.03, 1.75, -0.2)
	sign.rotation_degrees.y = 90
	out.add_child(sign)
	return out


## Yerde duran bant (uzunluk z ekseninde). Üst yüzü BELT_TOP yüksekliğinde.
const BELT_TOP := 0.46

## trim: yan (-1 sol / 1 sağ, yerel x) -> o yanın korkuluğu +z ucunda bu kadar kısa kalır
## (başka bandın girdiği kavşak ağzı).
static func conveyor(length: float, trim: Dictionary = {}) -> Node3D:
	var root := Node3D.new()
	if ResourceLoader.exists("res://assets/models/design/conveyor_module.glb"):
		# 1 m'lik modüller uç uca (uzunluğa göre hafif esnetilir), iki uçta tambur. trim: kavşak ağzında
		# o yanın korkulukları kaldırılır.
		var n := maxi(1, roundi(length))
		var seg := length / n
		for i in n + 2:
			var part: Node3D
			var z: float
			if i < n:
				part = design_raw("conveyor_module")
				z = -length * 0.5 + seg * (i + 0.5)
				part.scale = Vector3(1, 1, seg)
			else:
				part = design_raw("conveyor_end")
				if part == null:
					continue
				z = length * 0.5 if i == n else -length * 0.5
				part.rotation_degrees.y = 0.0 if i == n else 180.0
			part.position.z = z
			for side: int in trim:
				var cut: float = trim[side]
				if cut <= 0.0 or z + seg * 0.5 <= length * 0.5 - cut:
					continue
				for mi in part.find_children("*", "MeshInstance3D", true, false):
					var m := mi as MeshInstance3D
					var mat := m.get_active_material(0)
					var c := part_box(part, m).get_center()
					if mat != null and mat.resource_name in ["korkuluk", "serit"] and c.x * side > 0.1:
						m.get_parent().remove_child(m)
						m.free()
			root.add_child(part)
		return bake(root)
	box(root, Vector3(0.56, 0.03, length), Color("#2D3036"), Vector3(0, BELT_TOP - 0.07, 0))
	for sx in [-0.31, 0.31]:
		var cut: float = trim.get(int(signf(sx)), 0.0)
		var rl := length - cut
		box(root, Vector3(0.06, 0.14, rl), Color("#3A4048"), Vector3(sx, BELT_TOP - 0.02, -cut * 0.5))
		box(root, Vector3(0.065, 0.025, rl), HAZARD, Vector3(sx, BELT_TOP + 0.06, -cut * 0.5))
	var n := int(length)
	for i in n + 1:
		var z := -length * 0.5 + i * (length / n)
		for sx in [-0.28, 0.28]:
			box(root, Vector3(0.05, BELT_TOP - 0.1, 0.05), METAL_DARK, Vector3(sx, (BELT_TOP - 0.1) * 0.5, z))
		box(root, Vector3(0.6, 0.04, 0.05), METAL_DARK, Vector3(0, 0.12, z))
	# Rulolar: 12 cm arayla parlak metal silindirler (rulolu bant görünümü)
	var rollers := int(length / 0.12)
	for i in rollers:
		var rz := -length * 0.5 + (i + 0.5) * length / rollers
		cyl(root, 0.035, 0.54, Color("#B8BEC6"), Vector3(0, BELT_TOP - 0.01, rz), 8).rotation_degrees.z = 90
	for s in [-1.0, 1.0]:
		cyl(root, 0.07, 0.6, METAL, Vector3(0, BELT_TOP - 0.05, s * length * 0.5), 10).rotation_degrees.z = 90
	box(root, Vector3(0.3, 0.3, 0.4), Color("#2E8B57"), Vector3(0.45, 0.25, length * 0.5 - 0.4))
	return bake(root)


# --- Karakterler ve araçlar ------------------------------------------------------------

## Baretli, yelekli çalışan. Kol ve bacaklar adlandırılır (yürüme salınımı için). Önü -z.
## female: at kuyruğu saç, yanlarda saç tutamları ve biraz daha dar omuzlar.
static func person(vest: Color, helmet: Color = HAZARD, female := false) -> Node3D:
	var root := Node3D.new()
	var model := design_raw("worker_female" if female else "worker")
	if model != null and model.find_child("LegL", true, false) != null:
		tint(model, "yelek", vest)
		tint(model, "kask", helmet)
		# Kol ve bacaklar omuz/kalçadan dönsün diye kendi eklem düğümlerine taşınır (yürüme salınımı).
		for limb: String in ["LegL", "LegR", "ArmL", "ArmR"]:
			var part := model.find_child(limb, true, false) as Node3D
			if part == null:
				continue
			var b := part_box(model, part)
			var c := b.get_center()
			repivot(model, part, Vector3(c.x, b.end.y - 0.03, c.z), root, Transform3D.IDENTITY, limb)
		root.add_child(model)
		return root
	var pants := Color("#34495E")
	for sx in [-0.09, 0.09]:
		var leg := Node3D.new()
		leg.name = "LegL" if sx < 0 else "LegR"
		leg.position = Vector3(sx, 0.62, 0)
		box(leg, Vector3(0.13, 0.6, 0.15), pants, Vector3(0, -0.3, 0))
		box(leg, Vector3(0.14, 0.07, 0.22), RUBBER, Vector3(0, -0.585, -0.03))
		root.add_child(leg)
	box(root, Vector3(0.36, 0.5, 0.22), Color("#ECECEC"), Vector3(0, 0.88, 0))
	box(root, Vector3(0.38, 0.4, 0.24), vest, Vector3(0, 0.9, 0))
	box(root, Vector3(0.385, 0.05, 0.245), Color("#DDE3E8"), Vector3(0, 0.84, 0))
	for sx in ([-0.225, 0.225] if female else [-0.235, 0.235]):
		var arm := Node3D.new()
		arm.name = "ArmL" if sx < 0 else "ArmR"
		arm.position = Vector3(sx, 1.08, 0)
		box(arm, Vector3(0.1, 0.46, 0.12), Color("#ECECEC"), Vector3(0, -0.22, 0))
		box(arm, Vector3(0.09, 0.08, 0.1), SKIN, Vector3(0, -0.48, 0))
		root.add_child(arm)
	ball(root, 0.15, SKIN, Vector3(0, 1.3, 0), 10)
	var hat := ball(root, 0.165, helmet, Vector3(0, 1.36, 0), 10)
	hat.scale = Vector3(1, 0.62, 1)
	box(root, Vector3(0.3, 0.025, 0.12), helmet, Vector3(0, 1.36, -0.15))
	if female:
		var hair := Color("#5A3420")
		# Baretin altından taşan saç: yanlarda ve ensede, arkada at kuyruğu
		box(root, Vector3(0.32, 0.16, 0.2), hair, Vector3(0, 1.28, 0.05))
		var tail := ball(root, 0.075, hair, Vector3(0, 1.2, 0.2), 8)
		tail.scale = Vector3(0.9, 1.9, 0.9)
		box(root, Vector3(0.05, 0.05, 0.05), helmet, Vector3(0, 1.3, 0.17))
	return root


## Yürürken kol ve bacak salınımı. t: zaman (sn), moving: hareket ediyor mu.
static func animate_person(p: Node3D, t: float, moving: bool) -> void:
	var a := sin(t * 9.0) * 0.6 if moving else 0.0
	for n: String in ["LegL", "ArmR"]:
		var c := p.get_node_or_null(n) as Node3D
		if c != null:
			c.rotation.x = a
	for n: String in ["LegR", "ArmL"]:
		var c := p.get_node_or_null(n) as Node3D
		if c != null:
			c.rotation.x = -a


## Platformlu el arabası (önü -z, kişinin önünde durur).
static func cart() -> Node3D:
	var model := design_fixed("cart")   # önü -z, tutma kolu +z
	if model != null:
		return model
	var root := Node3D.new()
	box(root, Vector3(0.46, 0.05, 0.6), Color("#2F6FD6"), Vector3(0, 0.14, 0))
	for sx in [-0.2, 0.2]:
		for sz in [-0.24, 0.24]:
			cyl(root, 0.06, 0.04, RUBBER, Vector3(sx, 0.06, sz), 8).rotation_degrees.z = 90
	for sx in [-0.2, 0.2]:
		box(root, Vector3(0.03, 0.7, 0.03), METAL_DARK, Vector3(sx, 0.5, 0.29))
	box(root, Vector3(0.44, 0.03, 0.03), METAL_DARK, Vector3(0, 0.85, 0.29))
	return root


## Kargo kamyonu (önü +z). Kasada firma rengi şerit ve adı.
static func truck(col: Color, title: String, cid: String = "") -> Node3D:
	var model := design_raw("truck")
	var out: Node3D = null
	if model != null and model.find_child("DoorL", true, false) != null:
		out = Node3D.new()
		tint(model, "firma_rengi", col)
		# Model önü -z; kamyonun önü +z: 180° çevrilir ve arka ağzı oyundaki kapı hattına (z = -2,05) oturur.
		var mb := ProductModels.aabb_of(model)
		var base := Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, mb.end.z - 2.05))
		for door: String in ["DoorL", "DoorR"]:
			var part := model.find_child(door, true, false) as Node3D
			var gb := base * part_box(model, part)   # oyun koordinatında kanat kutusu
			var gc := gb.get_center()
			var left := gc.x < 0.0   # oyunda DoorL -x'te; menteşe kanadın dış kenarında, kasadan biraz dışarıda
			var edge := gb.position.x - 0.03 if left else gb.end.x + 0.03
			var pivot_game := Vector3(edge, gc.y, gb.position.z + gb.size.z * 0.5)
			repivot(model, part, base.affine_inverse() * pivot_game, out, base, "DoorL" if left else "DoorR")
		model.transform = base
		out.add_child(model)
	else:
		out = _truck_coded(col)
	if title == "":
		return out
	_truck_livery(out, col, title, cid)
	return out


static func _truck_coded(col: Color) -> Node3D:
	var root := Node3D.new()
	var white := Color("#F1F2F0")
	# Şasi ve tamponlar
	box(root, Vector3(1.6, 0.22, 4.7), METAL_DARK, Vector3(0, 0.46, 0.2))
	box(root, Vector3(1.74, 0.16, 0.12), Color("#2A2D33"), Vector3(0, 0.42, 2.62))
	box(root, Vector3(1.74, 0.12, 0.1), Color("#2A2D33"), Vector3(0, 0.5, -2.0))
	# Kasa: beyaz, dikey nervürlü, firma renginde alt şerit, arka kapı ve stop lambaları
	box(root, Vector3(1.76, 1.85, 3.4), white, Vector3(0, 1.55, -0.3))
	box(root, Vector3(1.8, 0.06, 3.44), Color("#D5D8DC"), Vector3(0, 2.5, -0.3))
	for k in 9:
		var z := -1.9 + k * 0.4
		for sx in [-0.89, 0.89]:
			box(root, Vector3(0.02, 1.8, 0.05), Color("#DADDE0"), Vector3(sx, 1.55, z))
	box(root, Vector3(1.8, 0.2, 3.44), col, Vector3(0, 0.72, -0.3))
	# Kapılar açılınca görünen karanlık kasa içi (kapı kanatları aşağıda, ayrı düğüm)
	box(root, Vector3(1.6, 1.7, 0.02), Color("#3A3F46"), Vector3(0, 1.55, -2.005))
	for sx in [-0.7, 0.7]:
		box(root, Vector3(0.12, 0.08, 0.03), Color("#D84A3A"), Vector3(sx, 0.62, -2.05))
	# Kabin: firma renginde, koyu camlar, farlar, aynalar
	box(root, Vector3(1.66, 1.45, 1.25), col, Vector3(0, 1.22, 1.95))
	box(root, Vector3(1.66, 0.25, 0.9), col.darkened(0.15), Vector3(0, 2.05, 1.8))
	box(root, Vector3(1.5, 0.55, 0.04), Color("#23313D"), Vector3(0, 1.6, 2.58))
	for sx in [-0.84, 0.84]:
		box(root, Vector3(0.03, 0.45, 0.6), Color("#23313D"), Vector3(sx, 1.6, 2.05))
		box(root, Vector3(0.05, 0.25, 0.12), METAL_DARK, Vector3(sx * 1.08, 1.55, 2.45))
		box(root, Vector3(0.3, 0.12, 0.04), Color("#FFF4C8"), Vector3(sx * 0.7, 0.8, 2.58))
	for sz in [-1.5, -0.6, 1.95]:
		for sx in [-0.8, 0.8]:
			cyl(root, 0.34, 0.26, RUBBER, Vector3(sx, 0.34, sz), 14).rotation_degrees.z = 90
			cyl(root, 0.17, 0.28, Color("#B9BEC4"), Vector3(sx, 0.34, sz), 10).rotation_degrees.z = 90
	var out := bake(root)
	# Arka kapı: iki kanat, dış kenarlarındaki menteşeden dışarı açılır ve kasanın yanlarına
	# yaslanır (DoorL / DoorR). Menteşe kasadan biraz dışarıda: açıkken kanat yan duvara gömülmez.
	for s in [-1.0, 1.0]:
		var hinge := Node3D.new()
		hinge.name = "DoorL" if s < 0.0 else "DoorR"
		hinge.position = Vector3(0.93 * s, 1.55, -2.05)
		out.add_child(hinge)
		box(hinge, Vector3(0.9, 1.82, 0.05), Color("#D5D8DC"), Vector3(-0.465 * s, 0, 0))
		box(hinge, Vector3(0.03, 1.6, 0.03), Color("#9AA0A6"), Vector3(-0.8 * s, 0, -0.03))
		box(hinge, Vector3(0.06, 0.2, 0.04), METAL_DARK, Vector3(-0.78 * s, -0.1, -0.05))
	return out


## Kasanın iki yanında firma kaplaması: renkli pano, logo, ad ve slogan.
static func _truck_livery(out: Node3D, col: Color, title: String, cid: String) -> void:
	var logo := logo_tex(cid)
	for s in [-1.0, 1.0]:
		var side := Node3D.new()
		side.position = Vector3(0.895 * s, 1.6, -0.3)
		side.rotation_degrees.y = 90.0 * s
		out.add_child(side)
		box(side, Vector3(2.9, 1.15, 0.01), col, Vector3(0, 0, 0.004))
		var tx := 0.0
		if logo != null:
			decal(side, logo, Vector2(0.8, 0.8), Color.WHITE, Vector3(-0.95 * s, 0.02, 0.012))
			tx = 0.35 * s
		var l := label(title, 70, false)
		l.outline_size = 0
		l.modulate = Color.WHITE
		l.font = UiStyle.font(700)
		l.position = Vector3(tx, 0.12, 0.012)
		fit_text(l, 1.75)
		side.add_child(l)
		var sub := label("Hızlı ve güvenli teslimat", 30, false)
		sub.outline_size = 0
		sub.modulate = Color(1, 1, 1, 0.85)
		sub.font = UiStyle.font(500)
		sub.position = Vector3(tx, -0.25, 0.012)
		side.add_child(sub)



## Park etmiş araba (assets/models/design; burnu +z'ye çevrilir). i: model çeşidi.
const CAR_MODELS := ["car_sedan", "car_suv", "car_hatchback", "car_van", "car_taxi", "car_suv_luxury", "car_sport"]


static func car(i: int) -> Node3D:
	return design(CAR_MODELS[i % CAR_MODELS.size()], 2.5, 180.0)


## Alçak poligonlu ağaç; v: 0..1 çeşit.
static func tree(v: float) -> Node3D:
	var model := design_fixed("tree_round" if v < 0.5 else "tree_cone")
	if model != null:
		model.scale = Vector3.ONE * (0.8 + v * 0.3)
		return model
	var root := Node3D.new()
	var h := 0.9 + v * 0.7
	cyl(root, 0.1, h, Color("#7A5534"), Vector3(0, h * 0.5, 0), 6)
	var green := Color("#5E9E4A").lerp(Color("#3F7D3A"), v)
	if v < 0.5:
		ball(root, 0.75 + v * 0.4, green, Vector3(0, h + 0.5, 0), 6)
		ball(root, 0.5, green.lightened(0.08), Vector3(0.25, h + 1.05, 0.1), 6)
	else:
		cyl(root, 0.85, 1.4, green, Vector3(0, h + 0.6, 0), 7, 0.0)
		cyl(root, 0.65, 1.1, green.lightened(0.06), Vector3(0, h + 1.3, 0), 7, 0.0)
	return root


static func bush(parent: Node3D, pos: Vector3, s: float) -> void:
	var model := design_raw("bush")
	if model != null:
		model.position = pos
		model.scale = Vector3.ONE * s
		model.rotation.y = pos.x * 1.7
		parent.add_child(model)
		return
	ball(parent, 0.35 * s, Color("#4F8F3F"), pos + Vector3(0, 0.25 * s, 0), 6)

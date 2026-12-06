## Paketleme masasındaki yakın plan: ürünler masada durur, kutu seçilince açık kutu belirir ve
## ürünler içine dizilir; bantlanınca kapaklar kapanır ve bant çekilir, etiket yazdırılınca
## kutunun üstüne etiket yapışır. Masanın görsel düğümüne çocuk olarak eklenir (masanın yerel
## koordinatları: üst yüzey y=0.89).
class_name PackView
extends Node3D

const TOP_Y := 0.89
const BOX_POS := Vector3(0.0, TOP_Y, 0.08)
const SCALE := 1.6
## Masada ürünlerin beklediği yer: kutunun sağı (işçi solda, önde durur).
const ITEMS_X := Vector2(0.42, 0.93)
const ITEMS_Z0 := 0.38
const FLAP_OPEN := 125.0
const CATEGORY_COLORS := {
	"electronics": Color("#4f7cac"),
	"home": Color("#c9844f"),
	"stationery": Color("#6aa56a"),
}

var data: GameData
var state: GameState   # firma adları için (kendi kargomuzun adı); yoksa veri adı
var _key := ""
var _box: Node3D
var _box_size := Vector3.ZERO
var _flaps: Array[Node3D] = []   # sol, sağ, arka, ön
var _tape: Node3D
var _label: Node3D
var _items: Array[Node3D] = []
var _tweens: Array[Tween] = []


func _init(game_data: GameData) -> void:
	data = game_data
	name = "PackView"


## Paketleme durumundaki değişikliği sahneye yansıtır (her karede çağrılabilir).
func sync(p: Packing) -> void:
	if p == null:
		return
	var key := "%s|%d" % [p.box_id, int(p.step)]
	if key == _key:
		return
	var prev_box := _key.get_slice("|", 0) if _key != "" else "?"
	var first := _key == ""
	_key = key
	if first:
		_make_items(p.order)
	if p.box_id != prev_box:
		_make_box(p.box_id)
		_place_items(not first)
	var closed := p.step >= Packing.Step.TAPED
	_set_flaps(closed, not first)
	if _tape != null:
		_tape.visible = closed
		if closed and not first:
			_tape.scale = Vector3(0.01, 1, 1)
			_tween().tween_property(_tape, "scale", Vector3.ONE, 0.25).set_delay(0.55)
	if _label != null:
		var labeled := p.step >= Packing.Step.LABELED
		if labeled and not _label.visible and not first:
			_label.scale = Vector3.ONE * 0.01
			_tween().tween_property(_label, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_label.visible = labeled
		_fill_label(p.order)


## Kameranın odaklanacağı nokta (dünya koordinatı).
func focus_point() -> Vector3:
	return to_global(BOX_POS + Vector3(0.18, 0, 0.12))


func _tween() -> Tween:
	var t := create_tween()
	_tweens.append(t)
	return t


static func box_size(data_ref: GameData, box_id: String) -> Vector3:
	var vol := 15.0
	for b: Dictionary in data_ref.boxes:
		if b["id"] == box_id:
			vol = float(b["volume"])
	return Vector3(1.3, 0.8, 1.0) * pow(vol / 1.04 / 1000.0, 1.0 / 3.0) * SCALE


func _make_items(o: Order) -> void:
	for pid: String in o.items:
		for i in int(o.items[pid]):
			# Raftaki okunurluk boyutunun %60'ı: masada yan yana sığsınlar.
			var item := Node3D.new()
			var inner := ProductModels.make(data, pid)
			inner.scale = Vector3.ONE * 0.6
			item.add_child(inner)
			var bb := ProductModels.aabb_of(item)
			var dims := Vector3(maxf(bb.size.x, 0.04), maxf(bb.size.y, 0.02), maxf(bb.size.z, 0.04))
			item.set_meta("dims", dims)
			add_child(item)
			_items.append(item)
	# Masada, kutunun sağında önden arkaya sıra sıra.
	var x := ITEMS_X.x
	var z := ITEMS_Z0
	var row_d := 0.0
	for it in _items:
		var d: Vector3 = it.get_meta("dims")
		if x + d.x > ITEMS_X.y and x > ITEMS_X.x:
			x = ITEMS_X.x
			z -= row_d + 0.03
			row_d = 0.0
		it.position = Vector3(x + d.x * 0.5, TOP_Y, z - d.z * 0.5)
		it.set_meta("table_pos", it.position)
		x += d.x + 0.03
		row_d = maxf(row_d, d.z)


func _make_box(box_id: String) -> void:
	if _box != null:
		_box.queue_free()
		_box = null
	_flaps.clear()
	_tape = null
	_label = null
	if box_id == "":
		return
	var s := box_size(data, box_id)
	_box_size = s
	_box = Node3D.new()
	_box.position = BOX_POS
	add_child(_box)
	var t := 0.012
	var c := Props.CARTON
	var inner := c.darkened(0.25)
	Props.box(_box, Vector3(s.x, t, s.z), inner, Vector3(0, t * 0.5, 0))
	for sz in [-1.0, 1.0]:
		Props.box(_box, Vector3(s.x, s.y, t), c, Vector3(0, s.y * 0.5, sz * (s.z - t) * 0.5))
	for sx in [-1.0, 1.0]:
		Props.box(_box, Vector3(t, s.y, s.z), c, Vector3(sx * (s.x - t) * 0.5, s.y * 0.5, 0))
	# Kapaklar: menteşe üst kenarda; dönüş 0 = kapalı (içe doğru yatık).
	for spec: Array in [[Vector3(-s.x * 0.5, s.y, 0), Vector3(s.x * 0.25, 0, 0), Vector3(s.x * 0.5, t, s.z), Vector3.BACK],
			[Vector3(s.x * 0.5, s.y, 0), Vector3(-s.x * 0.25, 0, 0), Vector3(s.x * 0.5, t, s.z), Vector3.FORWARD],
			[Vector3(0, s.y + t, -s.z * 0.5), Vector3(0, 0, s.z * 0.25), Vector3(s.x, t, s.z * 0.5), Vector3.LEFT],
			[Vector3(0, s.y + t, s.z * 0.5), Vector3(0, 0, -s.z * 0.25), Vector3(s.x, t, s.z * 0.5), Vector3.RIGHT]]:
		var hinge := Node3D.new()
		hinge.position = spec[0]
		Props.box(hinge, spec[2], c.lightened(0.05), spec[1])
		hinge.set_meta("axis", spec[3])
		_box.add_child(hinge)
		_flaps.append(hinge)
	_set_flaps(false, false)
	# Koli bandı: kapak birleşim yeri boyunca üstte, iki yan yüzden aşağı sarkar (kahve, parlak şeritli).
	_tape = Node3D.new()
	var tw := minf(0.065, s.z * 0.3)
	var tape_col := Color("#C8A15E")
	Props.box(_tape, Vector3(s.x + 0.016, 0.003, tw), tape_col, Vector3(0, s.y + 2 * t + 0.002, 0))
	Props.box(_tape, Vector3(s.x + 0.017, 0.001, tw * 0.25), tape_col.lightened(0.25), Vector3(0, s.y + 2 * t + 0.004, -tw * 0.2))
	for sx in [-1.0, 1.0]:
		Props.box(_tape, Vector3(0.003, minf(0.1, s.y * 0.5), tw), tape_col, Vector3(sx * (s.x * 0.5 + 0.007), s.y - minf(0.05, s.y * 0.25), 0))
	_tape.visible = false
	_box.add_child(_tape)
	# Kargo etiketi: kutunun ön yüzünde (kameraya bakar)
	_label = _shipping_label(s.x * 0.84, s.y * 0.84)
	_label.position = Vector3(0, s.y * 0.5, s.z * 0.5 + 0.004)
	_label.visible = false
	_box.add_child(_label)
	_box.scale = Vector3.ONE * 0.01
	_tween().tween_property(_box, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _set_flaps(closed: bool, animate: bool) -> void:
	for i in _flaps.size():
		var h := _flaps[i]
		var axis: Vector3 = h.get_meta("axis")
		var target := Vector3.ZERO if closed else axis * deg_to_rad(FLAP_OPEN)
		if animate:
			# Önce yan kapaklar, sonra uzun kapaklar.
			_tween().tween_property(h, "rotation", target, 0.25).set_delay(0.0 if i < 2 else 0.25)
		else:
			h.rotation = target


## Kutu varsa ürünler kutunun içine ızgara halinde dizilir (her biri hücresine ve kutunun
## yüksekliğine sığacak kadar küçülür, hiçbiri dışarıda kalmaz); kutu yoksa masaya döner.
func _place_items(animate: bool) -> void:
	var n := _items.size()
	var room := _box_size - Vector3(0.05, 0.03, 0.05)
	var cols := maxi(1, ceili(sqrt(n * room.x / maxf(room.z, 0.01))))
	var rows := maxi(1, ceili(n / float(cols)))
	var cell := Vector2(room.x / cols, room.z / rows)
	for i in n:
		var it := _items[i]
		var target: Vector3 = it.get_meta("table_pos")
		it.scale = Vector3.ONE
		if _box != null:
			var d: Vector3 = it.get_meta("dims")
			var k := minf(1.0, minf(cell.x * 0.92 / d.x, minf(cell.y * 0.92 / d.z, room.y * 0.9 / d.y)))
			it.scale = Vector3.ONE * k
			var cx := -room.x * 0.5 + cell.x * (i % cols + 0.5)
			var cz := -room.z * 0.5 + cell.y * (i / cols + 0.5)
			target = BOX_POS + Vector3(cx, 0.014, cz)
		if animate:
			var tw := _tween()
			var mid := (it.position + target) * 0.5 + Vector3(0, 0.25, 0)
			tw.tween_property(it, "position", mid, 0.18).set_delay(0.25 + i * 0.06)
			tw.tween_property(it, "position", target, 0.18)
		else:
			it.position = target


## Barkodlu kargo etiketi (yerel +z yönüne bakar). Üstte firma renginde şerit ve firma adı;
## altında ALICI adı (iri), şehir, sipariş kodu; altta barkod ve barkod numarası.
func _shipping_label(w: float, h: float) -> Node3D:
	var n := Node3D.new()
	n.set_meta("size", Vector2(w, h))
	Props.box(n, Vector3(w + 0.008, h + 0.008, 0.002), Color("#D9D4CA"), Vector3(0, 0, -0.0005))
	Props.box(n, Vector3(w, h, 0.002), Color("#FFFFFF"), Vector3.ZERO)
	var band := Props.box(n, Vector3(w, h * 0.2, 0.0025), Color.WHITE, Vector3(0, h * 0.4, 0.0004))
	band.name = "Band"
	# Satır yükseklikleri etiket boyuna göre (px: 1 yazı pikselinin metre karşılığı)
	var px := h / 220.0
	var left := -w * 0.46
	var specs := [["Carrier", 30, Vector3(left, h * 0.4, 0.002), Color.WHITE, 800],
		["ToHead", 13, Vector3(left, h * 0.235, 0.002), Color("#6B7078"), 600],
		["To", 30, Vector3(left, h * 0.13, 0.002), Color("#111316"), 800],
		["City", 22, Vector3(left, h * 0.0, 0.002), Color("#111316"), 600],
		["Code", 16, Vector3(w * 0.46, h * 0.235, 0.002), Color("#111316"), 700],
		["Num", 13, Vector3(0, -h * 0.43, 0.002), Color("#111316"), 500]]
	for sp: Array in specs:
		var l := Label3D.new()
		l.name = sp[0]
		l.font = UiStyle.font(int(sp[4]))
		l.font_size = sp[1]
		l.pixel_size = px
		l.outline_size = 0
		l.modulate = sp[3]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		if sp[0] == "Num":
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		elif sp[0] == "Code":
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		l.double_sided = false
		l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		l.position = sp[2]
		n.add_child(l)
	# Ayırıcı çizgi
	Props.box(n, Vector3(w * 0.92, h * 0.008, 0.0025), Color("#111316"), Vector3(0, -h * 0.08, 0.0005))
	var bars := Node3D.new()
	bars.name = "Bars"
	bars.position = Vector3(0, -h * 0.25, 0.0015)
	n.add_child(bars)
	return n


func _fill_label(o: Order) -> void:
	if _label == null or o == null:
		return
	var sz: Vector2 = _label.get_meta("size")
	var col: Color = Building.CARRIER_COLORS.get(o.carrier_id, Color("#5F646B"))
	(_label.get_node("Band") as MeshInstance3D).material_override = Props.mat(col)
	var tw := sz.x * 0.92
	var texts := {"Carrier": (state.carrier_name(o.carrier_id) if state != null else str(data.carriers[o.carrier_id]["name"])).replace("i", "İ").to_upper(),
		"ToHead": "ALICI", "To": o.recipient, "City": o.city.replace("i", "İ").to_upper(),
		"Code": o.display_code(),
		"Num": "%03d %04d %05d" % [o.id % 1000, (o.id * 7919) % 10000, (o.id * 104729) % 100000]}
	for key: String in texts:
		var l := _label.get_node(key) as Label3D
		l.text = texts[key]
		Props.fit_text(l, tw * (0.55 if key == "Code" or key == "ToHead" else 1.0))
	var bars: Node3D = _label.get_node("Bars")
	if bars.get_child_count() > 0:
		return
	# Barkod: sipariş numarasından türeyen, değişen kalınlıkta siyah çizgiler
	var rng := RandomNumberGenerator.new()
	rng.seed = o.id * 31 + 7
	var bw := sz.x * 0.86
	var x := -bw * 0.5
	while x < bw * 0.5:
		var thick := sz.x * 0.006 * rng.randi_range(1, 3)
		if rng.randf() < 0.62:
			Props.box(bars, Vector3(thick, sz.y * 0.24, 0.001), Color("#111316"), Vector3(x + thick * 0.5, 0, 0))
		x += thick + sz.x * 0.004 * rng.randi_range(1, 2)

## Paketleme masasındaki yakın plan: ürünler masada durur, kutu seçilince açık kutu belirir ve
## ürünler içine dizilir; bantlanınca kapaklar kapanır ve bant çekilir, etiket yazdırılınca
## kutunun üstüne etiket yapışır. Masanın görsel düğümüne çocuk olarak eklenir (masanın yerel
## koordinatları: üst yüzey y=0.89).
class_name PackView
extends Node3D

const TOP_Y := 0.89
const BOX_POS := Vector3(0.12, TOP_Y, 0.1)
const SCALE := 1.4
const FLAP_OPEN := 125.0
const CATEGORY_COLORS := {
	"electronics": Color("#4f7cac"),
	"home": Color("#c9844f"),
	"stationery": Color("#6aa56a"),
}

var data: GameData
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
		var lt: Label3D = _label.get_node("Text")
		lt.text = p.label_text().replace("  ", "\n")


## Kameranın odaklanacağı nokta (dünya koordinatı).
func focus_point() -> Vector3:
	return to_global(BOX_POS + Vector3(-0.1, 0, 0))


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
		var cat: String = data.products[pid]["category"]
		var side := pow(data.product_volume(pid) / 1000.0, 1.0 / 3.0) * SCALE
		var dims := Vector3(side * 1.25, side * 0.7, side)
		for i in int(o.items[pid]):
			var item := Node3D.new()
			Props.box(item, dims, CATEGORY_COLORS.get(cat, Color("#9AA3AD")), Vector3(0, dims.y * 0.5, 0))
			Props.box(item, Vector3(dims.x * 0.5, 0.004, dims.z * 0.4), Color("#F4F4F2"), Vector3(0, dims.y + 0.002, 0))
			item.set_meta("dims", dims)
			add_child(item)
			_items.append(item)
	# Masada, kutunun solunda sıra sıra.
	var x := -0.86
	var z := 0.3
	var row_d := 0.0
	for it in _items:
		var d: Vector3 = it.get_meta("dims")
		if x + d.x > -0.2:
			x = -0.86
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
	_tape = Node3D.new()
	Props.box(_tape, Vector3(s.x + 0.02, 0.004, 0.07), Props.TAPE, Vector3(0, s.y + 2 * t + 0.002, 0))
	for sx in [-1.0, 1.0]:
		Props.box(_tape, Vector3(0.004, 0.08, 0.07), Props.TAPE, Vector3(sx * (s.x * 0.5 + 0.008), s.y - 0.03, 0))
	_tape.visible = false
	_box.add_child(_tape)
	_label = Node3D.new()
	_label.position = Vector3(s.x * 0.22, s.y + 2 * t + 0.006, s.z * 0.18)
	Props.box(_label, Vector3(minf(0.2, s.x * 0.4), 0.003, minf(0.13, s.z * 0.3)), Color.WHITE)
	var txt := Props.label("", 24, false)
	txt.name = "Text"
	txt.rotation_degrees.x = -90
	txt.position.y = 0.004
	txt.pixel_size = 0.0007
	txt.modulate = Color("#1A1D21")
	txt.outline_size = 0
	_label.add_child(txt)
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


## Kutu varsa ürünler kutunun içine katman katman dizilir, yoksa masaya döner.
func _place_items(animate: bool) -> void:
	var i := 0
	var x := 0.0
	var z := 0.0
	var y := 0.0
	var row_d := 0.0
	var layer_h := 0.0
	for it in _items:
		var target: Vector3 = it.get_meta("table_pos")
		if _box != null:
			var d: Vector3 = it.get_meta("dims")
			var room := _box_size - Vector3(0.04, 0.02, 0.04)
			if x + d.x > room.x:
				x = 0.0
				z += row_d + 0.01
				row_d = 0.0
			if z + d.z > room.z:
				z = 0.0
				x = 0.0
				y += layer_h + 0.005
				layer_h = 0.0
			target = BOX_POS + Vector3(-room.x * 0.5 + x + d.x * 0.5, 0.013 + y, -room.z * 0.5 + z + d.z * 0.5)
			x += d.x + 0.01
			row_d = maxf(row_d, d.z)
			layer_h = maxf(layer_h, d.y)
		if animate:
			var tw := _tween()
			var mid := (it.position + target) * 0.5 + Vector3(0, 0.25, 0)
			tw.tween_property(it, "position", mid, 0.18).set_delay(0.25 + i * 0.06)
			tw.tween_property(it, "position", target, 0.18)
		else:
			it.position = target
		i += 1

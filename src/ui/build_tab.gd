## İnşa sekmesi (Depo yönetimi penceresinde): yerleştirilebilir parçalar, kilit durumları ve
## inşa moduna geçiş. Asıl yerleştirme sahnede, inşa modunda yapılır.
class_name BuildTab
extends PanelContainer

signal place_requested(piece_index: int)
signal edit_requested

const INFO := {
	"rack": "Bir ürün için %d adet stok. Sırtı duvara, erişim önünden.",
	"table": "Siparişler burada paketlenir; çalışanlar toplananları buraya bırakır.",
	"taper": "Otomatik bantlama makinesi. Paketleme masasının yanına konur.",
}

var state: GameState
var pieces: Array[String] = []
var _rows: Array[Dictionary] = []


func _init(game_state: GameState, piece_kinds: Array[String]) -> void:
	state = game_state
	pieces = piece_kinds
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	visible = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	add_child(v)
	var head := HBoxContainer.new()
	var t := UiStyle.title("Parçalar", 16)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var edit := UiStyle.button("Mevcut nesneleri taşı", 13)
	edit.pressed.connect(func() -> void: edit_requested.emit())
	head.add_child(edit)
	v.add_child(head)
	v.add_child(UiStyle.label("Parçayı seç, depoda yerini tıkla. R döndürür, Esc iptal eder. Bir nesneye tıklayınca taşınır.", 12, UiStyle.TEXT_DIM, true))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)
	for i in pieces.size():
		var kind := pieces[i]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UiStyle.card(12, 12))
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 6)
		card.add_child(cv)
		cv.add_child(UiStyle.label(str(WarehouseGrid.KINDS[kind]["name"]), 15, UiStyle.TEXT, true))
		var sz: Vector2i = WarehouseGrid.KINDS[kind]["size"]
		var text: String = INFO.get(kind, "")
		if kind == "rack":
			text = text % state.data.bal_int("shelf_capacity")
		var d := UiStyle.label("%s\nBoyut %d×%d" % [text, sz.x, sz.y], 12, UiStyle.TEXT_DIM, true)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size = Vector2(240, 0)
		cv.add_child(d)
		var b := UiStyle.button("Yerleştir", 13, "primary")
		b.pressed.connect(func() -> void: place_requested.emit(i))
		cv.add_child(b)
		grid.add_child(card)
		_rows.append({"button": b, "kind": kind})


func refresh() -> void:
	if not visible:
		return
	for r in _rows:
		var kind: String = r["kind"]
		var b: Button = r["button"]
		var open := state.piece_unlocked(kind)
		b.disabled = not open
		b.text = "Yerleştir" if open else "Seviye %d'de açılır" % Progression.piece_level(state.data, kind)

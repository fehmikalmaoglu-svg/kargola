## Raflar sekmesi (Depo yönetimi penceresinde): salonun sabit raf yerleri, dolu/boş durumu ve
## sıradaki raf yerine yeni raf satın alma. Yeni rafa ürün Stok sekmesinden atanır.
class_name RackTab
extends PanelContainer

signal message(text: String)
signal rack_bought

var state: GameState
var _summary: Label
var _slots: GridContainer
var _buy: Button
var _price: Label


func _init(game_state: GameState) -> void:
	state = game_state
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	visible = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)
	v.add_child(UiStyle.title("Raf yerleri", 16))
	v.add_child(UiStyle.label("Salonda %d raf yeri var. Her raf bir ürünün %d adet stoğunu tutar. Yeni raf sıradaki boş yere kurulur; ürününü Stok sekmesinden seç." % [
		GameState.RACK_SLOTS.size(), state.data.bal_int("shelf_capacity")], 12, UiStyle.TEXT_DIM, true))
	_slots = GridContainer.new()
	_slots.columns = 4
	_slots.add_theme_constant_override("h_separation", 8)
	_slots.add_theme_constant_override("v_separation", 8)
	v.add_child(_slots)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_summary = UiStyle.label("", 14, UiStyle.TEXT, true)
	_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_summary)
	_price = UiStyle.label("", 14, UiStyle.TEXT_DIM, true)
	row.add_child(_price)
	_buy = UiStyle.button("Raf satın al", 14, "primary")
	_buy.pressed.connect(_on_buy)
	row.add_child(_buy)
	v.add_child(row)


func refresh() -> void:
	if not visible:
		return
	for c in _slots.get_children():
		c.queue_free()
	var next := state.next_rack_slot()
	for i in GameState.RACK_SLOTS.size():
		var cell := GameState.RACK_SLOTS[i]
		var id := state.grid.object_at(cell)
		var name := slot_name(i)
		var text := ""
		var tone := "muted"
		if id >= 0 and state.shelves.has(id):
			var sh: Shelf = state.shelves[id]
			if sh.product_id == "":
				text = "%s · boş raf" % name
				tone = "warn"
			else:
				text = "%s · %s %d/%d" % [name, state.data.products[sh.product_id]["name"], sh.count, sh.capacity]
				tone = "ok"
		elif cell == next:
			text = "%s · sıradaki yer" % name
			tone = "info"
		elif not state.grid.is_unlocked(cell):
			var zone := state.grid.zone_of(cell)
			text = "%s · kilitli (%s)" % [name, str(zone.get("name", "ek bölge"))]
		else:
			text = "%s · boş yer" % name
		var p := UiStyle.pill(text, tone, 12, 8)
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.custom_minimum_size = Vector2(190, 30)
		p.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_slots.add_child(p)
	_summary.text = "%d / %d raf" % [state.shelves.size(), GameState.RACK_SLOTS.size()]
	match state.can_buy_rack():
		"full":
			_price.text = "Bütün raf yerleri dolu"
			_buy.disabled = true
		"money":
			_price.text = "%s ₺ · para yetmiyor" % TopBar._thousands(state.rack_price())
			_buy.disabled = true
		_:
			_price.text = "%s ₺" % TopBar._thousands(state.rack_price())
			_buy.disabled = false


## Raf yerinin adı: dörtlü sıralar halinde A1…A4, B1…B4, … (yer sayısı arttıkça harf ilerler).
static func slot_name(i: int) -> String:
	return "%s%d" % [char(65 + i / 4), i % 4 + 1]


func _on_buy() -> void:
	match state.buy_rack():
		"ok":
			message.emit("Yeni raf kuruldu — ürününü Stok sekmesinden seç")
			rack_bought.emit()
		"full":
			message.emit("Bütün raf yerleri dolu")
		"money":
			message.emit("Kasada yeterli para yok")
	refresh()

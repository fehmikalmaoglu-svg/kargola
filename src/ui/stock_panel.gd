## Stok sekmesi (Depo yönetimi penceresinde).
## Ürünler: depodaki / mal kabuldeki / yoldaki adet ve tedarikçiden koli siparişi.
## Raflar: her rafa tek ürün atama (raf doluyken değiştirilemez).
class_name StockPanel
extends PanelContainer

signal message(text: String)

var state: GameState
var _products_box: VBoxContainer
var _racks_box: VBoxContainer
var _product_rows: Dictionary[String, Dictionary] = {}
var _rack_rows: Dictionary[int, Dictionary] = {}
var _choices: Array[String] = []   # OptionButton sırası: "" + açık ürünler


func _init(game_state: GameState) -> void:
	state = game_state
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	visible = false
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	add_child(cols)
	_products_box = _column(cols, "Ürünler ve tedarik", "Koli %d adet · tır %d dk sonra mal kabule gelir" % [
		state.data.bal_int("carton_units"), state.data.bal_int("supply_delay_minutes")])
	_racks_box = _column(cols, "Raflar", "Her rafa tek ürün. Dolu rafın ürünü değiştirilemez.")


func _column(parent: Container, title: String, hint: String) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)
	col.add_child(UiStyle.title(title, 16))
	col.add_child(UiStyle.label(hint, 12, UiStyle.TEXT_DIM, true))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 6)
	scroll.add_child(box)
	parent.add_child(col)
	return box


static func _card_row() -> Array:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiStyle.card(10, 9))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)
	return [card, row]


func refresh() -> void:
	if not visible:
		return
	var unlocked := state.data.products_unlocked_at(state.level)
	if unlocked != _choices.slice(1):
		_rebuild_rows(unlocked)
	for pid: String in _product_rows:
		var r := _product_rows[pid]
		var on_shelf := state.stock_of(pid)
		var parts: PackedStringArray = ["rafta %d" % on_shelf]
		var rec := state.receiving_units(pid)
		if rec > 0:
			parts.append("mal kabulde %d" % rec)
		var inc := state.incoming_units(pid)
		if inc > 0:
			parts.append("yolda %d" % inc)
		if state.shelves_for(pid).is_empty():
			parts.append("rafı yok!")
		(r["info"] as Label).text = " · ".join(parts)
		(r["info"] as Label).add_theme_color_override("font_color",
			UiStyle.BAD if state.shelves_for(pid).is_empty() else UiStyle.TEXT_DIM)
		var b: Button = r["buy"]
		b.disabled = state.money < state.carton_price(pid)
	# Raflar: yeni yerleştirilenler için satır ekle, kaldırılanları sil.
	var ids: Array[int] = []
	ids.assign(state.shelves.keys())
	ids.sort()
	for id: int in _rack_rows.keys():
		if not state.shelves.has(id):
			(_rack_rows[id]["root"] as Node).queue_free()
			_rack_rows.erase(id)
	for i in ids.size():
		var id := ids[i]
		if not _rack_rows.has(id):
			_rack_rows[id] = _make_rack_row(id)
		var r := _rack_rows[id]
		var s := state.shelves[id]
		(r["name"] as Label).text = "Raf %d" % (i + 1)
		(r["fill"] as Label).text = "%d/%d" % [s.count, s.capacity]
		var opt: OptionButton = r["opt"]
		if not opt.get_popup().visible:
			opt.select(maxi(0, _choices.find(s.product_id)))
			opt.disabled = s.count > 0
			opt.tooltip_text = "Raf boşalınca değiştirilebilir" if s.count > 0 else ""


func _rebuild_rows(unlocked: Array[String]) -> void:
	_choices = [""]
	_choices.append_array(unlocked)
	for c in _products_box.get_children():
		c.queue_free()
	_product_rows.clear()
	for pid in unlocked:
		var p: Dictionary = state.data.products[pid]
		var cr := _card_row()
		var row: HBoxContainer = cr[1]
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 0)
		col.add_child(UiStyle.label("%s  ·  %.1f L" % [p["name"], float(p["volume"])], 14, UiStyle.TEXT, true))
		var info := UiStyle.label("", 12, UiStyle.TEXT_DIM, true)
		col.add_child(info)
		row.add_child(col)
		var buy := UiStyle.button("+1 koli %d ₺" % state.carton_price(pid), 13, "primary")
		buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		buy.pressed.connect(_on_buy.bind(pid))
		row.add_child(buy)
		_products_box.add_child(cr[0])
		_product_rows[pid] = {"info": info, "buy": buy}
	for id: int in _rack_rows:
		(_rack_rows[id]["root"] as Node).queue_free()
	_rack_rows.clear()


func _make_rack_row(id: int) -> Dictionary:
	var cr := _card_row()
	var row: HBoxContainer = cr[1]
	var lbl := UiStyle.label("", 14, UiStyle.TEXT, true)
	lbl.custom_minimum_size = Vector2(60, 0)
	row.add_child(lbl)
	var opt := OptionButton.new()
	opt.focus_mode = Control.FOCUS_NONE
	opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for pid in _choices:
		opt.add_item("— Atanmamış —" if pid == "" else state.data.products[pid]["name"])
	opt.item_selected.connect(_on_assign.bind(id))
	row.add_child(opt)
	var fill := UiStyle.label("", 13, UiStyle.TEXT_DIM, true)
	fill.custom_minimum_size = Vector2(52, 0)
	fill.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(fill)
	_racks_box.add_child(cr[0])
	return {"root": cr[0], "name": lbl, "opt": opt, "fill": fill}


func _on_buy(pid: String) -> void:
	if state.order_supply(pid):
		message.emit("%s: 1 koli sipariş edildi, tır %d dk sonra gelir" % [
			state.data.products[pid]["name"], state.data.bal_int("supply_delay_minutes")])
	else:
		message.emit("Para yetmiyor")
	refresh()


func _on_assign(index: int, id: int) -> void:
	var pid := _choices[index]
	if not state.assign_shelf(id, pid):
		message.emit("Bu rafın ürünü şu an değiştirilemez")
	refresh()

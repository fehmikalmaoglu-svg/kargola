## Stok sekmesi (Depo yönetimi penceresinde).
## Üstte otomatik tedarik anahtarı. Ürünler: raftaki / yoldaki adet, adet seçip tedarik.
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
var _qty: Dictionary[String, int] = {}  # ürün -> seçilen tedarik adedi
var _auto: CheckButton


func _init(game_state: GameState) -> void:
	state = game_state
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	visible = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)

	var auto_card := PanelContainer.new()
	auto_card.add_theme_stylebox_override("panel", UiStyle.card(12, 10))
	var ah := HBoxContainer.new()
	ah.add_theme_constant_override("separation", 10)
	auto_card.add_child(ah)
	_auto = CheckButton.new()
	_auto.focus_mode = Control.FOCUS_NONE
	_auto.text = "Otomatik tedarik"
	_auto.add_theme_font_override("font", UiStyle.bold_font())
	for k in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
		_auto.add_theme_color_override(k, UiStyle.TEXT)
	_auto.toggled.connect(_on_auto)
	ah.add_child(_auto)
	var hint := UiStyle.label("Stok + yoldaki %d adede inince, paran yetiyorsa %d adet tedarik verilir. Tedarik %s sonra mal kabule gelir." % [
		state.data.bal_int("auto_supply_at"), state.data.bal_int("auto_supply_units"),
		UiStyle.duration_text(state.data.bal_int("supply_delay_minutes"))], 12, UiStyle.TEXT_DIM, true)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ah.add_child(hint)
	v.add_child(auto_card)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(cols)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	for spec: Array in [["ÜRÜN / MALİYET", 0], ["RAFTA", 120], ["YOLDA", 48], ["SATIŞ", 150], ["ADET", 100], ["", 150]]:
		var l := UiStyle.caption(spec[0])
		if spec[1] == 0:
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		else:
			l.custom_minimum_size = Vector2(spec[1], 0)
		head.add_child(l)
	_products_box = _column(cols, "Ürünler ve tedarik", head, 3.0)
	_racks_box = _column(cols, "Raflar", UiStyle.label("Her rafa tek ürün atanır. Dolu rafı boşaltıp stoğu mal kabulde koruyabilir, sonra ürününü değiştirebilirsin.", 12, UiStyle.TEXT_DIM, true), 1.3)


func _column(parent: Container, title: String, sub: Control, ratio: float) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_stretch_ratio = ratio
	col.add_theme_constant_override("separation", 6)
	col.add_child(UiStyle.title(title, 16))
	if sub is Label:
		(sub as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(sub)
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
	card.add_theme_stylebox_override("panel", UiStyle.card(10, 8))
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
	_auto.set_pressed_no_signal(state.auto_supply)
	for pid: String in _product_rows:
		var r := _product_rows[pid]
		var on_shelf := state.stock_of(pid)
		var cap := 0
		for id in state.shelves_for(pid):
			cap += state.shelves[id].capacity
		var bar: ProgressBar = r["bar"]
		bar.max_value = maxi(cap, 1)
		bar.value = on_shelf
		(r["fill"] as Label).text = "%d/%d" % [on_shelf, cap]
		var inc := state.incoming_units(pid)
		(r["inc"] as Label).text = str(inc) if inc > 0 else "—"
		var sell_price := state.product_price(pid)
		var margin := roundi(float(sell_price - state.unit_cost(pid)) / maxf(1.0, float(sell_price)) * 100.0)
		var notes: PackedStringArray = ["maliyet %d ₺ · marj %%%d" % [state.unit_cost(pid), margin]]
		(r["price"] as Label).text = "%d ₺" % sell_price
		var min_price := maxi(1, roundi(state.data.product_price(pid) * 0.5))
		var max_price := maxi(min_price, roundi(state.data.product_price(pid) * 2.0))
		(r["price_minus"] as Button).disabled = sell_price <= min_price
		(r["price_plus"] as Button).disabled = sell_price >= max_price
		var suggested_price := state.recommended_product_price(pid)
		var suggest_button: Button = r["price_suggest"]
		suggest_button.disabled = suggested_price == sell_price
		suggest_button.tooltip_text = "Serbest stok + yoldaki: %d/%d · öneri ₺%d · en az %%30 brüt marj" % [
			state.price_pressure_units(pid), cap, suggested_price]
		var rec := state.receiving_units(pid)
		if rec > 0:
			notes.append("mal kabulde %d" % rec)
		var no_rack := state.shelves_for(pid).is_empty()
		if no_rack:
			notes.append("rafı yok!")
		(r["info"] as Label).text = " · ".join(notes)
		(r["info"] as Label).add_theme_color_override("font_color", UiStyle.BAD if no_rack else UiStyle.TEXT_DIM)
		var q: int = _qty.get(pid, 5)
		(r["qty"] as Label).text = str(q)
		var cost := q * state.unit_cost(pid)
		var b: Button = r["buy"]
		b.text = "Tedarik ver · %s ₺" % TopBar._thousands(cost)
		b.disabled = state.money < cost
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
		var unload: Button = r["unload"]
		unload.disabled = s.count <= 0
		unload.tooltip_text = "Stoku kaybetmeden mal kabule taşı; sonra rafın ürününü değiştir."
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
		col.add_theme_constant_override("separation", -2)
		col.add_child(UiStyle.label(str(p["name"]), 14, UiStyle.TEXT, true))
		var info := UiStyle.label("", 11, UiStyle.TEXT_DIM, true)
		col.add_child(info)
		row.add_child(col)
		var fillbox := HBoxContainer.new()
		fillbox.custom_minimum_size = Vector2(120, 0)
		fillbox.add_theme_constant_override("separation", 6)
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(56, 8)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fillbox.add_child(bar)
		var fill := UiStyle.label("", 13, UiStyle.TEXT, true)
		fill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fillbox.add_child(fill)
		row.add_child(fillbox)
		var inc := UiStyle.label("", 13, UiStyle.TEXT_DIM, true)
		inc.custom_minimum_size = Vector2(48, 0)
		inc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(inc)
		var price_box := HBoxContainer.new()
		price_box.custom_minimum_size = Vector2(150, 0)
		price_box.add_theme_constant_override("separation", 2)
		var price_minus := UiStyle.button("−", 12)
		price_minus.custom_minimum_size = Vector2(24, 28)
		price_minus.pressed.connect(_step_price.bind(pid, -1))
		price_box.add_child(price_minus)
		var price := UiStyle.label("", 12, UiStyle.TEXT, true)
		price.custom_minimum_size = Vector2(42, 0)
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		price_box.add_child(price)
		var price_plus := UiStyle.button("+", 12)
		price_plus.custom_minimum_size = Vector2(24, 28)
		price_plus.pressed.connect(_step_price.bind(pid, 1))
		price_box.add_child(price_plus)
		var price_suggest := UiStyle.button("Öner", 11, "ghost")
		price_suggest.custom_minimum_size = Vector2(48, 28)
		price_suggest.pressed.connect(_apply_price_suggestion.bind(pid))
		price_box.add_child(price_suggest)
		row.add_child(price_box)
		var qbox := HBoxContainer.new()
		qbox.custom_minimum_size = Vector2(100, 0)
		qbox.add_theme_constant_override("separation", 3)
		qbox.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var minus := UiStyle.button("–", 14)
		minus.custom_minimum_size = Vector2(28, 28)
		minus.pressed.connect(_step.bind(pid, -1))
		qbox.add_child(minus)
		var qty := UiStyle.label("", 14, UiStyle.TEXT, true)
		qty.custom_minimum_size = Vector2(34, 0)
		qty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		qty.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		qbox.add_child(qty)
		var plus := UiStyle.button("+", 14)
		plus.custom_minimum_size = Vector2(28, 28)
		plus.pressed.connect(_step.bind(pid, 1))
		qbox.add_child(plus)
		row.add_child(qbox)
		var buy := UiStyle.button("", 13, "primary")
		buy.custom_minimum_size = Vector2(150, 0)
		buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		buy.pressed.connect(_on_buy.bind(pid))
		row.add_child(buy)
		_products_box.add_child(cr[0])
		_product_rows[pid] = {"info": info, "buy": buy, "bar": bar, "fill": fill, "inc": inc,
			"price": price, "price_minus": price_minus, "price_plus": price_plus,
			"price_suggest": price_suggest, "qty": qty}
	for id: int in _rack_rows:
		(_rack_rows[id]["root"] as Node).queue_free()
	_rack_rows.clear()


func _make_rack_row(id: int) -> Dictionary:
	var cr := _card_row()
	var row: HBoxContainer = cr[1]
	var lbl := UiStyle.label("", 14, UiStyle.TEXT, true)
	lbl.custom_minimum_size = Vector2(52, 0)
	row.add_child(lbl)
	var opt := OptionButton.new()
	opt.focus_mode = Control.FOCUS_NONE
	opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt.clip_text = true
	for pid in _choices:
		opt.add_item("— Atanmamış —" if pid == "" else state.data.products[pid]["name"])
	opt.item_selected.connect(_on_assign.bind(id))
	row.add_child(opt)
	var unload := UiStyle.button("Boşalt", 12, "secondary")
	unload.custom_minimum_size = Vector2(70, 28)
	unload.pressed.connect(_unload_shelf.bind(id))
	row.add_child(unload)
	var fill := UiStyle.label("", 13, UiStyle.TEXT_DIM, true)
	fill.custom_minimum_size = Vector2(44, 0)
	fill.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(fill)
	_racks_box.add_child(cr[0])
	return {"root": cr[0], "name": lbl, "opt": opt, "unload": unload, "fill": fill}


func _unload_shelf(id: int) -> void:
	var units := state.unload_shelf(id)
	var left := state.shelves[id].count if state.shelves.has(id) else 0
	if left > 0:
		message.emit("%d adet mal kabule taşındı; %d adet açık siparişler için rafta kaldı" % [units, left])
	elif units > 0:
		message.emit("%d adet mal kabule taşındı; boş rafın ürününü değiştirebilirsin" % units)
	else:
		message.emit("Boşaltılacak raf stoğu yok")
	refresh()


func _on_buy(pid: String) -> void:
	var q: int = _qty.get(pid, 5)
	if state.order_supply_units(pid, q):
		var at := int(state.next_supply().get("arrive_at", state.clock.minute))
		message.emit("%s: %d adet tedarik tıra yüklendi, %s mal kabulde (%s sonra)" % [
			state.data.products[pid]["name"], q, UiStyle.clock_text(at), UiStyle.duration_text(maxi(0, at - state.clock.minute))])
	else:
		message.emit("Para yetmiyor")
	refresh()


func _step(pid: String, d: int) -> void:
	_qty[pid] = clampi(_qty.get(pid, 5) + d, 1, 50)
	refresh()


func _step_price(pid: String, direction: int) -> void:
	var base := state.data.product_price(pid)
	var step := maxi(1, roundi(base * 0.05))
	state.set_product_price(pid, state.product_price(pid) + direction * step)
	refresh()


func _apply_price_suggestion(pid: String) -> void:
	var suggested := state.recommended_product_price(pid)
	if state.set_product_price(pid, suggested):
		message.emit("%s fiyatı ₺%d olarak güncellendi" % [state.data.products[pid]["name"], suggested])
	refresh()


func _on_auto(on: bool) -> void:
	state.auto_supply = on
	message.emit("Otomatik tedarik " + ("açık" if on else "kapalı"))


func _on_assign(index: int, id: int) -> void:
	var pid := _choices[index]
	if not state.assign_shelf(id, pid):
		message.emit("Bu rafın ürünü şu an değiştirilemez")
	refresh()

## Sağdaki sipariş paneli. Her sipariş için numara, alıcı, şehir, ürünler, kargo firması,
## alım saati, kalan süre ve durum gösterilir. Satırlar sipariş id'sine göre saklanır ve
## yalnızca metinleri güncellenir; böylece tıklanan düğme yeniden kurulurken kaybolmaz.
class_name OrderPanel
extends PanelContainer

signal select_requested(order_id: int)
signal courier_requested(order_id: int)

var state: GameState
var _list: VBoxContainer
var _title: Label
var _rows: Dictionary[int, Dictionary] = {}  # id -> {"root", "head", "items", "info", "status", "action"}


func _init(game_state: GameState) -> void:
	state = game_state
	add_theme_stylebox_override("panel", UiStyle.panel(UiStyle.BG, 6, 8))
	custom_minimum_size = Vector2(330, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	_title = UiStyle.label("Siparişler", 18, UiStyle.ACCENT)
	box.add_child(_title)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_list)


func refresh() -> void:
	var now := state.clock.minute
	var ordered := state.sorted_orders()
	var alive: Dictionary[int, bool] = {}
	for i in ordered.size():
		var o := ordered[i]
		alive[o.id] = true
		if not _rows.has(o.id):
			_rows[o.id] = _make_row(o.id)
		var r: Dictionary = _rows[o.id]
		var root: PanelContainer = r["root"]
		if root.get_index() != i:
			_list.move_child(root, i)
		_fill_row(r, o, now)
	for id: int in _rows.keys():
		if not alive.has(id):
			(_rows[id]["root"] as Node).queue_free()
			_rows.erase(id)
	_title.text = "Siparişler (%d açık)" % state.open_order_count()


func _make_row(id: int) -> Dictionary:
	var root := PanelContainer.new()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	root.add_child(v)
	var head := UiStyle.label("", 15)
	var items := UiStyle.label("", 14, UiStyle.TEXT_DIM)
	items.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var info := UiStyle.label("", 13, UiStyle.TEXT_DIM)
	var bottom := HBoxContainer.new()
	var status := UiStyle.label("", 14)
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var action := UiStyle.button("", 13)
	action.pressed.connect(_on_action.bind(id))
	bottom.add_child(status)
	bottom.add_child(action)
	for c: Control in [head, items, info, bottom]:
		v.add_child(c)
	_list.add_child(root)
	return {"root": root, "head": head, "items": items, "info": info, "status": status, "action": action}


func _fill_row(r: Dictionary, o: Order, now: int) -> void:
	var active := o.id == state.active_order_id
	(r["root"] as PanelContainer).add_theme_stylebox_override("panel",
		UiStyle.panel(UiStyle.BG_ROW_ACTIVE if active else UiStyle.BG_ROW, 5, 7))
	(r["head"] as Label).text = "#%d  %s — %s" % [o.id, o.recipient, o.city]
	var parts: PackedStringArray = []
	for pid: String in o.items:
		var have: int = state.player.cart.get(pid, 0) if active else 0
		var mark := " ✓" if active and have >= o.items[pid] else ""
		parts.append("%s ×%d%s" % [state.data.products[pid]["name"], o.items[pid], mark])
	(r["items"] as Label).text = ", ".join(parts)
	var carrier: String = state.data.carriers[o.carrier_id]["name"]
	var pickup := state.next_pickup(o.carrier_id)
	var pickup_txt := UiStyle.clock_text(pickup) if pickup >= 0 else "yarın"
	var remain := "teslim " + UiStyle.clock_text(o.delivered_at) if o.status == Order.Status.DELIVERED \
		else "kalan " + UiStyle.minutes_text(o.remaining_minutes(now))
	(r["info"] as Label).text = "%s · alım %s · %s" % [carrier, pickup_txt, remain]

	var st := o.status_label(now)
	if o.status == Order.Status.DELIVERED and o.delivered_at > o.deadline:
		st = "Teslim edildi (geç)"
	elif state.waiting_for_stock(o):
		st += " · stok bekliyor"
	elif o.status != Order.Status.DELIVERED and o.status != Order.Status.AT_RAMP:
		if o.packer > 0:
			st += " · 👷 %s paketliyor" % _worker_name(o.packer)
		elif o.picker > 0:
			st += " · 👷 %s topluyor" % _worker_name(o.picker)
		elif o.is_staged():
			st = "Masada hazır" + (" · gecikti" if o.is_late(now) else "")
	var st_label: Label = r["status"]
	st_label.text = st
	st_label.add_theme_color_override("font_color", UiStyle.STATUS_COLORS.get(o.status_label(now), Color.WHITE))

	var b: Button = r["action"]
	b.visible = true
	b.disabled = false
	var worker_busy := o.picker > 0 or o.packer > 0
	match o.status:
		Order.Status.NEW, Order.Status.PICKING:
			if o.is_staged() and not active:
				b.text = "Masada"
				b.disabled = true
				b.tooltip_text = "Paketleme masasına tıkla"
			else:
				b.text = "Seçili" if active else "Hazırla"
				b.disabled = active or worker_busy
		Order.Status.AT_RAMP:
			b.text = "Acil kurye ₺%d" % state.data.bal_int("courier_fee")
			b.disabled = state.money < state.data.bal_int("courier_fee")
		_:
			b.visible = false
	(r["root"] as PanelContainer).modulate.a = 0.55 if o.status == Order.Status.DELIVERED else 1.0


func _worker_name(id: int) -> String:
	var w := state.worker_by_id(id)
	return w.name if w != null else "?"


func _on_action(id: int) -> void:
	if not state.orders.has(id):
		return
	if state.orders[id].status == Order.Status.AT_RAMP:
		courier_requested.emit(id)
	else:
		select_requested.emit(id)

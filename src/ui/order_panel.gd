## Soldaki sipariş paneli. Her kart: numara ve alıcı, kalan süre rozeti, şehir · firma · alım
## saati, ürünler (seçili siparişte toplananlar ✓), durum rozeti ve işlem düğmesi.
## Kartlar sipariş id'sine göre saklanır, yalnızca içerikleri güncellenir.
class_name OrderPanel
extends PanelContainer

signal select_requested(order_id: int)
signal courier_requested(order_id: int)

var state: GameState
var _list: VBoxContainer
var _count: Label
var _empty: Label
var _rows: Dictionary[int, Dictionary] = {}


func _init(game_state: GameState) -> void:
	state = game_state
	add_theme_stylebox_override("panel", UiStyle.shadowed(UiStyle.panel(UiStyle.BG, 14, 12, UiStyle.LINE)))
	custom_minimum_size = Vector2(300, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	head.add_child(TopBar._center(Icon.make("list", 17)))
	var t := UiStyle.title("Siparişler", 17)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	_count = UiStyle.pill("", "muted", 12)
	head.add_child(_count)
	box.add_child(head)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 8)
	scroll.add_child(inner)
	_empty = UiStyle.label("", 13, UiStyle.TEXT_DIM, true)
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty.custom_minimum_size = Vector2(250, 0)
	inner.add_child(_empty)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	inner.add_child(_list)


func _hours_text() -> String:
	return "%s–%s" % [UiStyle.clock_text(state.clock.day_start), UiStyle.clock_text(state.clock.day_end)]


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
	var open := state.open_order_count()
	UiStyle.set_pill(_count, "%d açık" % open, "muted")
	_empty.visible = open == 0
	_empty.text = "Şu an açık sipariş yok. Siparişler %s arasında düşer." % _hours_text()


func _make_row(id: int) -> Dictionary:
	var root := PanelContainer.new()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	root.add_child(v)
	var top := HBoxContainer.new()
	var head := UiStyle.label("", 14, UiStyle.TEXT, true)
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.clip_text = true
	top.add_child(head)
	var timer := UiStyle.pill("", "ok", 11)
	top.add_child(timer)
	v.add_child(top)
	var info := UiStyle.label("", 12, UiStyle.TEXT_DIM, true)
	v.add_child(info)
	var items := UiStyle.label("", 13, UiStyle.TEXT)
	items.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(items)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 6)
	var status := UiStyle.pill("", "muted", 11, 6)
	status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bottom.add_child(status)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(gap)
	var action := UiStyle.button("", 13, "primary")
	action.custom_minimum_size = Vector2(0, 30)
	action.pressed.connect(_on_action.bind(id))
	bottom.add_child(action)
	v.add_child(bottom)
	_list.add_child(root)
	return {"root": root, "head": head, "timer": timer, "items": items, "info": info, "status": status, "action": action, "kind": ""}


func _fill_row(r: Dictionary, o: Order, now: int) -> void:
	var active := o.id == state.active_order_id
	(r["root"] as PanelContainer).add_theme_stylebox_override("panel",
		UiStyle.card(11, 10, UiStyle.DARK if active else UiStyle.LINE, 2 if active else 1))
	(r["head"] as Label).text = "#%d · %s" % [o.id, o.recipient]
	var timer: Label = r["timer"]
	if o.status == Order.Status.DELIVERED:
		UiStyle.set_pill(timer, "teslim " + UiStyle.clock_text(o.delivered_at), "muted")
	else:
		var left := o.remaining_minutes(now)
		UiStyle.set_pill(timer, UiStyle.duration_text(left), UiStyle.time_tone(left))
	var cname: String = str(state.data.carriers[o.carrier_id]["name"]).split(" ")[0]
	var pickup := state.next_pickup(o.carrier_id)
	(r["info"] as Label).text = "%s · %s · alım %s" % [o.city, cname, UiStyle.clock_text(pickup) if pickup >= 0 else "yarın"]
	var parts: PackedStringArray = []
	for pid: String in o.items:
		var name: String = state.data.products[pid]["name"]
		if active:
			var have: int = state.player.cart.get(pid, 0) + o.staged.get(pid, 0)
			var need: int = o.items[pid]
			if have >= need:
				parts.append("✓ %s ×%d" % [name, need])
			else:
				parts.append("%s ×%d  (%d/%d)" % [name, need, have, need])
		else:
			parts.append("%s ×%d" % [name, o.items[pid]])
	(r["items"] as Label).text = ("\n" if active else ", ").join(parts)

	var label := o.status_label(now)
	var tone := label
	if o.status == Order.Status.DELIVERED and o.delivered_at > o.deadline:
		label = "Teslim edildi (geç)"
		tone = "warn"
	elif state.waiting_for_stock(o):
		label = "Stok bekliyor"
		tone = "bad"
	elif o.status != Order.Status.DELIVERED and o.status != Order.Status.AT_RAMP:
		if o.packer > 0:
			label = "%s paketliyor" % _worker_name(o.packer)
			tone = "Paketleniyor"
		elif o.picker > 0:
			label = "%s topluyor" % _worker_name(o.picker)
			tone = "Toplanıyor"
		elif o.is_staged():
			label = "Masada hazır"
			tone = "Masada hazır"
	UiStyle.set_pill(r["status"], label, tone, 6)

	var b: Button = r["action"]
	b.visible = true
	b.disabled = false
	b.tooltip_text = ""
	var kind := "primary"
	var worker_busy := o.picker > 0 or o.packer > 0
	match o.status:
		Order.Status.NEW, Order.Status.PICKING:
			if o.is_staged() and not active:
				b.text = "Masada"
				b.disabled = true
				b.tooltip_text = "Paketleme masasına tıkla"
			elif active:
				b.text = "Seçili"
				b.disabled = true
			else:
				b.text = "Hazırla"
				b.disabled = worker_busy
		Order.Status.AT_RAMP:
			b.text = "Acil kurye %d ₺" % state.data.bal_int("courier_fee")
			b.disabled = state.money < state.data.bal_int("courier_fee")
			kind = "secondary"
		_:
			b.visible = false
	if r["kind"] != kind:
		r["kind"] = kind
		UiStyle.style_button(b, kind)
	(r["root"] as PanelContainer).modulate.a = 0.6 if o.status == Order.Status.DELIVERED else 1.0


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

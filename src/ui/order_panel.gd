## Soldaki sipariş paneli. Kart: alıcı ve şehir, durum rozeti, sipariş no · firma · alım saati ve
## kalan süre, ürün etiketleri. Seçili kartta tutar ve "Siparişi bırak" / "Masaya git".
## Altta son gönderilenler ve verdikleri yıldız. Kartlar sipariş id'sine göre saklanır.
class_name OrderPanel
extends PanelContainer

signal select_requested(order_id: int)
signal courier_requested(order_id: int)
signal release_requested
signal putback_requested
signal table_requested
signal batch_add_requested(order_id: int)
signal batch_remove_requested(order_id: int)

const STRIPES := {
	"Yeni": Color("#8C929B"), "Toplanıyor": Color("#2459B0"), "Arabada": Color("#2459B0"),
	"Paketleniyor": Color("#6B3FA0"), "Masada hazır": Color("#9A5A0C"), "Bantta": Color("#1F8A8A"),
	"Bekleme alanında": Color("#9A5A0C"), "Robot topluyor": Color("#2459B0"), "Robot paketliyor": Color("#6B3FA0"),
	"Rampada": Color("#3B4CC0"), "Gecikti": Color("#C0392B"), "Stok bekliyor": Color("#C0392B"),
	"Kargoda": Color("#23704A"),
}

var state: GameState
var _list: VBoxContainer
var _count: Label
var _empty: Label
var _recent_title: Label
var _recent: VBoxContainer
var _recent_key := ""
var _rows: Dictionary[int, Dictionary] = {}


func _init(game_state: GameState) -> void:
	state = game_state
	add_theme_stylebox_override("panel", UiStyle.shadowed(UiStyle.panel(UiStyle.BG, 14, 12, UiStyle.LINE)))
	custom_minimum_size = Vector2(260, 0)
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
	_recent_title = UiStyle.caption("SON GÖNDERİLENLER")
	inner.add_child(_recent_title)
	_recent = VBoxContainer.new()
	_recent.add_theme_constant_override("separation", 6)
	inner.add_child(_recent)


func _hours_text() -> String:
	return "%s–%s" % [UiStyle.clock_text(state.clock.day_start), UiStyle.clock_text(state.clock.day_end)]


func refresh() -> void:
	var now := state.clock.minute
	var ordered: Array[Order] = []
	for o in state.panel_orders():
		if o.status != Order.Status.DELIVERED:
			ordered.append(o)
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
	_refresh_recent()


# --- Kart -------------------------------------------------------------------------

func _make_row(id: int) -> Dictionary:
	var root := PanelContainer.new()
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	root.add_child(h)
	var stripe := ColorRect.new()
	stripe.custom_minimum_size = Vector2(4, 0)
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(stripe)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4)
	h.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	var head := UiStyle.label("", 14, UiStyle.TEXT, true)
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.clip_text = true
	top.add_child(head)
	var late := UiStyle.pill("GECİKTİ", "bad", 10, 6)
	top.add_child(late)
	var status := UiStyle.pill("", "muted", 10, 6)
	top.add_child(status)
	v.add_child(top)
	var info_row := HBoxContainer.new()
	var info := UiStyle.label("", 11, UiStyle.TEXT_DIM, true)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_row.add_child(info)
	var timer := UiStyle.label("", 11, UiStyle.TEXT_DIM, true)
	info_row.add_child(timer)
	v.add_child(info_row)
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 4)
	chips.add_theme_constant_override("v_separation", 4)
	v.add_child(chips)
	var total := UiStyle.label("", 12, UiStyle.TEXT_DIM, true)
	v.add_child(total)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 6)
	var b1 := UiStyle.button("", 12)
	b1.custom_minimum_size = Vector2(0, 28)
	b1.pressed.connect(_on_secondary.bind(id))
	buttons.add_child(b1)
	var b0 := UiStyle.button("Fazlaları bırak", 12, "danger")
	b0.custom_minimum_size = Vector2(0, 28)
	b0.tooltip_text = "Siparişte olmayan ya da fazla alınan ürünler rafına geri konur"
	b0.visible = false
	b0.pressed.connect(func() -> void: putback_requested.emit())
	buttons.add_child(b0)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	buttons.add_child(gap)
	var b2 := UiStyle.button("", 12, "primary")
	b2.custom_minimum_size = Vector2(0, 28)
	b2.pressed.connect(_on_action.bind(id))
	buttons.add_child(b2)
	v.add_child(buttons)
	_list.add_child(root)
	return {"root": root, "stripe": stripe, "head": head, "late": late, "status": status, "info": info,
		"timer": timer, "chips": chips, "chips_key": "", "total": total, "secondary": b1, "action": b2, "putback": b0,
		"kind": "", "active": null}


## Kartın durum adı ve rozet tonu.
func _status(o: Order) -> String:
	if state.waiting_for_stock(o):
		return "Stok bekliyor"
	match o.status:
		Order.Status.NEW:
			return "Bekleme alanında" if o.is_staged() else "Yeni"
		Order.Status.PICKING:
			if o.picker == Automation.ROBOT:
				return "Robot topluyor"
			if o.picker == -1 and _cart_complete(o):
				return "Arabada"
			return "Toplanıyor"
		Order.Status.PACKING:
			if state.on_conveyor(o.id):
				return "Bantta"
			return "Robot paketliyor" if o.packer == Automation.ROBOT else "Paketleniyor"
		Order.Status.AT_RAMP:
			return "Rampada"
	return "Kargoda"


func _cart_complete(o: Order) -> bool:
	return state.cart_covers(o)


const TONES := {
	"Yeni": "Yeni", "Toplanıyor": "Toplanıyor", "Arabada": "info", "Paketleniyor": "Rampada",
	"Masada hazır": "warn", "Bekleme alanında": "warn", "Robot topluyor": "Toplanıyor",
	"Robot paketliyor": "Rampada", "Bantta": "info", "Rampada": "Toplanıyor", "Stok bekliyor": "bad", "Kargoda": "ok",
}


func _fill_row(r: Dictionary, o: Order, now: int) -> void:
	var active := o.id == state.active_order_id
	var in_tour := o.id in state.picking_orders()   # etkin ya da aynı turda toplanan ek sipariş
	var st := _status(o)
	var look := "active" if active else ("tour" if in_tour else "")
	if r["active"] != look:
		r["active"] = look
		var sb := UiStyle.card(11, 9, UiStyle.DARK if active else (UiStyle.BLUE if in_tour else UiStyle.LINE), 2 if in_tour else 1)
		sb.content_margin_left = 6
		(r["root"] as PanelContainer).add_theme_stylebox_override("panel", sb)
	var late := o.is_late(now)
	(r["stripe"] as ColorRect).color = STRIPES["Gecikti"] if late else STRIPES.get(st, UiStyle.LINE)
	(r["head"] as Label).text = "%s · %s" % [o.recipient, o.city]
	(r["late"] as Label).visible = false   # gecikme süre satırında kırmızı yazar; başlıkta yer kaplamasın
	UiStyle.set_pill(r["status"], st.replace("i", "İ").to_upper(), TONES.get(st, "muted"), 6)
	var cname: String = state.carrier_name(o.carrier_id).split(" ")[0]
	(r["info"] as Label).text = "%s · %s" % [o.display_code(), cname]
	var left := o.remaining_minutes(now)
	var timer: Label = r["timer"]
	timer.text = "%s · %s" % [UiStyle.clock_text(o.deadline), UiStyle.duration_text(left)] if not late else "Gecikti · %s" % UiStyle.clock_text(o.deadline)
	timer.add_theme_color_override("font_color", UiStyle.BAD if late else (UiStyle.WARN if left < 60 else UiStyle.TEXT_DIM))

	# Ürün etiketleri (yalnızca değişince yeniden kurulur)
	var parts: PackedStringArray = [o.special]
	for pid: String in o.items:
		var have: int = int(state.cart_share(o.id).get(pid, 0)) + o.staged.get(pid, 0) if in_tour else -1
		parts.append("%s:%d:%d" % [pid, o.items[pid], have])
	var excess: Dictionary = state.cart_excess() if active else {}
	for pid: String in excess:
		parts.append("x%s:%d" % [pid, excess[pid]])
	var key := ",".join(parts)
	if r["chips_key"] != key:
		r["chips_key"] = key
		var chips: HFlowContainer = r["chips"]
		for c in chips.get_children():
			c.queue_free()
		if o.is_special():
			var sp := UiStyle.pill("%s · +%%%d" % [Order.SPECIAL_LABELS[o.special],
				roundi(state.data.bal_float("special_order_bonus") * 100.0)], "warn", 11, 6)
			sp.tooltip_text = ("%s: robotlar işlemez. Sen ya da ustalığı en az %d olan çalışan yapar; "
				+ "bedeline prim eklenir.") % ["Kurumsal sözleşme siparişi" if o.special == Order.CORPORATE else "Özel sipariş",
				state.data.bal_int("special_min_mastery")]
			sp.mouse_filter = Control.MOUSE_FILTER_PASS
			chips.add_child(sp)
		for pid: String in o.items:
			var need: int = o.items[pid]
			var pname: String = state.data.products[pid]["name"]
			var text := "%d× %s" % [need, pname]
			var tone := "muted"
			if in_tour:
				var have: int = int(state.cart_share(o.id).get(pid, 0)) + o.staged.get(pid, 0)
				if have >= need:
					text = "✓ " + text
					tone = "ok"
				else:
					text += "  %d/%d" % [have, need]
			chips.add_child(UiStyle.pill(text, tone, 11, 6))
		for pid: String in excess:
			var ep := UiStyle.pill("✗ %d× %s fazla" % [excess[pid], state.data.products[pid]["name"]], "bad", 11, 6)
			ep.tooltip_text = "Yanlış/fazla alındı: rafına tıkla ya da Fazlaları bırak"
			chips.add_child(ep)

	var total: Label = r["total"]
	total.visible = in_tour or o.status == Order.Status.AT_RAMP
	total.text = "Tutar %s ₺ · %s" % [TopBar._thousands(o.value(state.data) + Delivery.special_bonus(state.data, o)),
		state.carrier_name(o.carrier_id)]

	var b1: Button = r["secondary"]
	var b2: Button = r["action"]
	b1.visible = false
	b1.disabled = false
	(r["putback"] as Button).visible = active and not excess.is_empty()
	b2.visible = true
	b2.disabled = false
	b2.tooltip_text = ""
	var kind := "primary"
	var robot_busy := o.picker == Automation.ROBOT or o.packer == Automation.ROBOT
	match o.status:
		Order.Status.NEW, Order.Status.PICKING:
			if in_tour:
				b1.visible = true
				b1.text = "Siparişi bırak" if active else "Turdan çıkar"
				b1.tooltip_text = "Turdaki bütün siparişler bırakılır, sepetteki ürünler rafına geri konur" if active 					else "Bu sipariş turdan çıkar; sepetteki payı fazlaya döner"
				b2.text = "Masaya git"
				b2.disabled = not _cart_complete(o)
				b2.tooltip_text = "" if _cart_complete(o) else "Önce sarı işaretli raflardan ürünleri topla"
			elif o.is_staged():
				b2.text = "Masada paketle"
				b2.disabled = o.packer != 0
				b2.tooltip_text = "Sepet bekleme alanında; masaya git ve paketle"
			elif robot_busy:
				b2.text = "Robot topluyor"
				b2.disabled = true
			else:
				b2.text = "Hazırla"
				var a := state.active_order()
				if a != null and a.status == Order.Status.PICKING and o.status == Order.Status.NEW:
					b1.visible = true
					b1.text = "+ Tura ekle"
					b1.disabled = state.picking_orders().size() >= state.batch_limit()
					b1.tooltip_text = "En çok %d sipariş aynı turda toplanır (sepet: %d adet)" % [state.batch_limit(), state.cart_capacity()]
		Order.Status.AT_RAMP:
			b2.text = "Acil kurye %d ₺" % state.data.bal_int("courier_fee")
			b2.disabled = state.money < state.data.bal_int("courier_fee")
			kind = "secondary"
		_:
			b2.visible = false
	(b2.get_parent() as Control).visible = b1.visible or b2.visible or (r["putback"] as Button).visible
	if r["kind"] != kind:
		r["kind"] = kind
		UiStyle.style_button(b2, kind)


# --- Son gönderilenler ------------------------------------------------------------

func _refresh_recent() -> void:
	var key := ""
	for x in state.recent:
		key += "%s;" % x["code"]
	_recent_title.visible = not state.recent.is_empty()
	if key == _recent_key:
		return
	_recent_key = key
	for c in _recent.get_children():
		c.queue_free()
	for x in state.recent:
		var card := PanelContainer.new()
		var sb := UiStyle.card(11, 8)
		sb.content_margin_left = 6
		card.add_theme_stylebox_override("panel", sb)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		card.add_child(h)
		var stripe := ColorRect.new()
		stripe.color = STRIPES["Kargoda"]
		stripe.custom_minimum_size = Vector2(4, 0)
		h.add_child(stripe)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 3)
		h.add_child(v)
		var top := HBoxContainer.new()
		var n := UiStyle.label("%s · %s" % [x["recipient"], x["city"]], 13, UiStyle.TEXT, true)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.clip_text = true
		top.add_child(n)
		top.add_child(UiStyle.pill("KARGODA", "ok", 10, 6))
		v.add_child(top)
		var mid := HBoxContainer.new()
		var c := UiStyle.label(str(x["code"]), 11, UiStyle.TEXT_DIM, true)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mid.add_child(c)
		var rating: int = x["rating"]
		var stars := UiStyle.label("★ %d yıldız" % rating, 11, UiStyle.WARN if rating < 4 else Color("#B8860B"), true)
		mid.add_child(stars)
		v.add_child(mid)
		var chips := HFlowContainer.new()
		chips.add_theme_constant_override("h_separation", 4)
		chips.add_theme_constant_override("v_separation", 4)
		var items: Dictionary = x["items"]
		for pid: String in items:
			var pname: String = state.data.products[pid]["name"] if state.data.products.has(pid) else pid
			chips.add_child(UiStyle.pill("%d× %s" % [items[pid], pname], "muted", 10, 6))
		v.add_child(chips)
		_recent.add_child(card)


func _on_action(id: int) -> void:
	if not state.orders.has(id):
		return
	var o: Order = state.orders[id]
	if o.status == Order.Status.AT_RAMP:
		courier_requested.emit(id)
	elif id in state.batch:
		state.select_order(id)   # turdaki bu siparişi öne al, masada önce bu paketlensin
		table_requested.emit()
	elif id == state.active_order_id or (o.is_staged() and o.status == Order.Status.NEW):
		table_requested.emit()
	else:
		select_requested.emit(id)


func _on_secondary(id: int) -> void:
	if id == state.active_order_id:
		release_requested.emit()
	elif id in state.batch:
		batch_remove_requested.emit(id)
	elif state.orders.has(id) and state.orders[id].status == Order.Status.NEW:
		batch_add_requested.emit(id)

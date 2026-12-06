## "Sözleşmeler" sekmesi: kurumsal itibar kademesi, süren sözleşmenin ilerlemesi ve açık teklifler (Corporate).
class_name CorporatePanel
extends PanelContainer

signal message(text: String)

var state: GameState
var _status: Label
var _tier: Label
var _body: VBoxContainer


func _init(game_state: GameState) -> void:
	state = game_state
	visible = false
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 10)
	scroll.add_child(root)
	root.add_child(UiStyle.title("Kurumsal sözleşmeler", 16))
	var intro := UiStyle.label(("Şirketler belli bir üründen, belli sürede birkaç kurumsal sipariş ister. Kabul edince teminat "
		+ "ödenir. Kurumsal siparişleri robotlar işlemez: sen ya da ustalığı en az %d olan çalışan hazırlar. Hepsini en çok "
		+ "%d gecikmeyle teslim edersen ödül ve teminat ödenir, kurumsal itibarın artar; itibar büyüdükçe sözleşmeler de büyür.")
		% [state.data.bal_int("special_min_mastery"), state.data.bal_int("deal_allowed_late")], 13, UiStyle.TEXT_DIM, true)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(intro)
	_tier = UiStyle.label("", 14, UiStyle.TEXT, true)
	root.add_child(_tier)
	_status = UiStyle.label("", 13, UiStyle.BLUE, true)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_status)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 10)
	root.add_child(_body)
	refresh()


func refresh() -> void:
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	var next := Corporate.next_tier_points(state)
	_tier.text = "Kurumsal itibar: %s · %d puan%s · tamamlanan %d, bozulan %d" % [Corporate.tier_name(state), state.deal_points,
		(" (sonraki kademe %d)" % next) if next >= 0 else " (en üst kademe)", state.deals_done, state.deals_failed]
	if not Corporate.is_unlocked(state):
		_status.text = "Kurumsal sözleşmeler seviye %d'de açılır." % state.data.bal_int("deal_level")
		_status.add_theme_color_override("font_color", UiStyle.WARN)
		return
	if Corporate.is_active(state):
		var d := state.deal
		_status.text = "Süren sözleşme: %s · %d / %d teslim · gecikme %d / %d · son gün %d" % [str(d["client"]),
			int(d["delivered"]), int(d["orders"]), int(d["late"]), state.data.bal_int("deal_allowed_late"), int(d["end_day"])]
		_status.add_theme_color_override("font_color", UiStyle.BLUE)
		_body.add_child(_card(d, -1))
		return
	if state.deal_offer.is_empty():
		_status.text = "Şu anda teklif yok. Yeni teklifler %d günde bir sabah gelir." % state.data.bal_int("deal_offer_every")
		_status.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
		return
	_status.text = "Açık teklifler (birini seç). Teklifler %d günde bir yenilenir." % state.data.bal_int("deal_offer_every")
	_status.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	for i in state.deal_offer.size():
		var c := _card(state.deal_offer[i], i)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(c)
	_body.add_child(row)


## index -1: süren sözleşme (düğme yok).
func _card(d: Dictionary, index: int) -> Control:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiStyle.card(10, 12, UiStyle.BLUE if index < 0 else UiStyle.LINE, 2 if index < 0 else 1))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	card.add_child(v)
	var head := HBoxContainer.new()
	var name_l := UiStyle.label(str(d["client"]), 15, UiStyle.TEXT, true)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_l)
	head.add_child(UiStyle.pill("SÜRÜYOR" if index < 0 else "TEKLİF", "info" if index < 0 else "dark", 11))
	v.add_child(head)
	var pname := str(state.data.products[str(d["product"])]["name"])
	v.add_child(UiStyle.label("%d kurumsal sipariş · %s · %d gün" % [int(d["orders"]), pname, int(d["days"])], 13, UiStyle.TEXT))
	var stock := state.stock_of(str(d["product"]))
	var need := int(d["orders"]) * state.data.bal_int("order_qty_max")
	var stock_l := UiStyle.label("Stok: %d adet (gerekebilecek en çok %d)" % [stock, need], 12, UiStyle.OK if stock >= need else UiStyle.WARN)
	v.add_child(stock_l)
	v.add_child(UiStyle.label("Ödül %s ₺ · teminat %s ₺ (başarınca geri)" % [TopBar._thousands(int(d["reward"])),
		TopBar._thousands(int(d["deposit"]))], 12, UiStyle.TEXT, true))
	if index >= 0:
		var b := UiStyle.button("Kabul et · teminat %s ₺" % TopBar._thousands(int(d["deposit"])), 13, "primary")
		b.disabled = Corporate.can_accept(state, index) != "ok"
		b.pressed.connect(_accept.bind(index))
		v.add_child(b)
	return card


func _accept(index: int) -> void:
	match Corporate.accept(state, index):
		"ok":
			var d := state.deal
			message.emit("Sözleşme başladı: %s · %d kurumsal sipariş, son gün %d" % [str(d["client"]), int(d["orders"]), int(d["end_day"])])
		"money": message.emit("Teminat için kasada yeterli para yok")
		"active": message.emit("Önce süren sözleşme bitsin")
		_: message.emit("Sözleşme kabul edilemedi")
	refresh()

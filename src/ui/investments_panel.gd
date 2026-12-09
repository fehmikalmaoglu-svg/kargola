## "Yatırımlar" sekmesi: geç oyunun büyük kalıcı yatırımları ve prestij (süs) alımları (Investments).
class_name InvestmentsPanel
extends PanelContainer

signal message(text: String)
signal bought(id: String)

var state: GameState
var _summary: Label
var _invest: HFlowContainer
var _prestige: HFlowContainer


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
	root.add_child(UiStyle.title("Büyük yatırımlar", 16))
	var intro := UiStyle.label("Pahalı ama kalıcı iyileştirmeler. Her biri bir kez alınır; etkisi hemen başlar.", 13, UiStyle.TEXT_DIM, true)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(intro)
	var tax := UiStyle.label("Vergi: seviye %d'dan itibaren günlük kârın %s ₺ üstünden %%%d kesilir; yatırımlar vergiyi düşürmez."
		% [state.data.bal_int("tax_level"), TopBar._thousands(state.data.bal_int("tax_free_profit")),
		roundi(state.data.bal_float("tax_rate") * 100.0)], 13, UiStyle.TEXT_DIM, true)
	tax.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(tax)
	_invest = HFlowContainer.new()
	_invest.add_theme_constant_override("h_separation", 12)
	_invest.add_theme_constant_override("v_separation", 12)
	root.add_child(_invest)
	root.add_child(UiStyle.title("Prestij", 16))
	var pintro := UiStyle.label("Depoyu güzelleştiren alımlar: oyunu kolaylaştırmaz, deponda görünür.", 13, UiStyle.TEXT_DIM, true)
	pintro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(pintro)
	_summary = UiStyle.label("", 13, UiStyle.BLUE, true)
	root.add_child(_summary)
	_prestige = HFlowContainer.new()
	_prestige.add_theme_constant_override("h_separation", 12)
	_prestige.add_theme_constant_override("v_separation", 12)
	root.add_child(_prestige)
	refresh()


func refresh() -> void:
	_summary.text = "Prestij puanı: %d" % Investments.prestige_points(state)
	for box: HFlowContainer in [_invest, _prestige]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	for item: Dictionary in Investments.of_kind(state.data, Investments.INVEST):
		_invest.add_child(_card(item))
	for item: Dictionary in Investments.of_kind(state.data, Investments.PRESTIGE):
		_prestige.add_child(_card(item))


func _card(item: Dictionary) -> Control:
	var id := str(item["id"])
	var st := Investments.can_buy(state, id)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(380, 0)
	card.add_theme_stylebox_override("panel", UiStyle.card(10, 12, UiStyle.OK if st == "owned" else UiStyle.LINE, 2 if st == "owned" else 1))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	card.add_child(v)
	var head := HBoxContainer.new()
	var name_l := UiStyle.label(str(item["name"]), 14, UiStyle.TEXT, true)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.add_child(name_l)
	match st:
		"owned": head.add_child(UiStyle.pill("ALINDI", "ok", 11))
		"level": head.add_child(UiStyle.pill("SEVİYE %d" % int(item.get("level", 1)), "muted", 11))
		"money": head.add_child(UiStyle.pill("PARA YETMİYOR", "warn", 11))
		_: head.add_child(UiStyle.pill("ALINABİLİR", "dark", 11))
	v.add_child(head)
	var desc := UiStyle.label(str(item.get("desc", "")), 12, UiStyle.TEXT_DIM)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(desc)
	if st != "owned":
		var b := UiStyle.button("Satın al · %s ₺" % TopBar._thousands(int(item.get("price", 0))), 13, "primary" if st == "ok" else "secondary")
		b.disabled = st != "ok"
		b.pressed.connect(_buy.bind(id))
		v.add_child(b)
	return card


func _buy(id: String) -> void:
	match Investments.buy(state, id):
		"ok":
			message.emit("%s alındı" % str(Investments.info(state.data, id)["name"]))
			bought.emit(id)
		"money": message.emit("Kasada yeterli para yok")
		"level": message.emit("Bu yatırım için seviyen yetmiyor")
		_: message.emit("Satın alınamadı")
	refresh()

## Haftalık yükseltme penceresi: teklifteki iki yükseltmeden biri satın alınır ya da sonraya bırakılır.
## Teklif bir sonraki teklif gününe kadar geçerlidir; seçilmezse her gün başında yeniden gösterilir.
class_name UpgradeDialog
extends PanelContainer

signal buy_requested(id: String)
signal closed

var state: GameState
var _subtitle: Label
var _cards: HBoxContainer


func _init(game_state: GameState) -> void:
	state = game_state
	visible = false
	var v := UiStyle.modal_shell(self, Vector2(620, 0))
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	head.add_child(TopBar._center(Icon.make("star", 20)))
	head.add_child(UiStyle.title("Haftalık yükseltme", 20))
	v.add_child(head)
	_subtitle = UiStyle.label("", 13, UiStyle.TEXT_DIM)
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle.custom_minimum_size = Vector2(560, 0)
	v.add_child(_subtitle)
	_cards = HBoxContainer.new()
	_cards.add_theme_constant_override("separation", 12)
	v.add_child(_cards)
	var later := UiStyle.button("Şimdi değil", 14)
	later.custom_minimum_size = Vector2(0, 40)
	later.pressed.connect(_on_close)
	v.add_child(later)


func open() -> void:
	for c in _cards.get_children():
		c.queue_free()
	var every := state.data.bal_int("upgrade_offer_every")
	var until := state.upgrade_offer_day + every
	_subtitle.text = ("İkisinden birini seç; kalıcıdır. Teklif %d. gün başına kadar geçerli, seçmezsen her sabah "
		+ "yeniden sorulur. Kasa: %s ₺") % [until, TopBar._thousands(state.money)]
	for id: String in state.upgrade_offer:
		_cards.add_child(_card(id))
	visible = true
	reset_size()


func _card(id: String) -> PanelContainer:
	var up := Upgrades.info(state.data, id)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiStyle.card(12, 14))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 6)
	card.add_child(c)
	c.add_child(UiStyle.label(str(up.get("name", id)), 16, UiStyle.TEXT, true))
	var lv := Upgrades.level_of(state, id)
	c.add_child(UiStyle.caption("KADEME %d → %d / %d" % [lv, lv + 1, int(up.get("max", 1))]))
	var desc := UiStyle.label(str(up.get("desc", "")), 13, UiStyle.TEXT_DIM)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(250, 0)
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.add_child(desc)
	var price := Upgrades.price(state, id)
	var b := UiStyle.button("Al · %s ₺" % TopBar._thousands(price), 14, "primary")
	b.custom_minimum_size = Vector2(0, 40)
	var r := Upgrades.can_buy(state, id)
	b.disabled = r != "ok"
	if r == "money":
		b.tooltip_text = "Kasa yetmiyor: %s ₺ eksik" % TopBar._thousands(price - state.money)
	b.pressed.connect(func() -> void: buy_requested.emit(id))
	c.add_child(b)
	return card


func _on_close() -> void:
	visible = false
	closed.emit()

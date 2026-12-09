## Gün sonu raporu. Oyuncu onaylamadan yeni gün başlamaz.
class_name DayReport
extends PanelContainer

signal confirmed

var state: GameState
var _title: Label
var _income: VBoxContainer
var _costs: VBoxContainer
var _net: Label
var _summary: Label
var _goals: VBoxContainer
var _stars: VBoxContainer
var _stars_note: Label
var _debt: Label


func _init(game_state: GameState) -> void:
	state = game_state
	visible = false
	var v := UiStyle.modal_shell(self, Vector2(560, 0))
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	head.add_child(TopBar._center(Icon.make("list", 20)))
	_title = UiStyle.title("", 20)
	head.add_child(_title)
	v.add_child(head)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 12)
	v.add_child(cols)
	_income = _col(cols, "TESLİMAT")
	_costs = _col(cols, "GİDERLER")
	_stars = _col(v, "MEMNUNİYET")
	_stars_note = UiStyle.label("", 13, UiStyle.TEXT_DIM)
	_stars_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stars_note.custom_minimum_size = Vector2(500, 0)
	_stars.get_parent().add_child(_stars_note)
	_goals = _col(v, "GÜNÜN HEDEFLERİ")

	var net_card := PanelContainer.new()
	net_card.add_theme_stylebox_override("panel", UiStyle.panel(UiStyle.BG_SOFT, 12, 12))
	var nh := HBoxContainer.new()
	net_card.add_child(nh)
	var nl := UiStyle.label("Günün neti", 15, UiStyle.TEXT, true)
	nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nh.add_child(nl)
	_net = UiStyle.label("", 18, UiStyle.TEXT, true)
	nh.add_child(_net)
	v.add_child(net_card)
	_summary = UiStyle.label("", 13, UiStyle.TEXT_DIM, true)
	v.add_child(_summary)
	_debt = UiStyle.label("", 13, UiStyle.BAD, true)
	_debt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_debt.custom_minimum_size = Vector2(520, 0)
	v.add_child(_debt)

	var b := UiStyle.button("Yeni güne başla", 15, "primary")
	b.custom_minimum_size = Vector2(0, 44)
	b.pressed.connect(_on_confirm)
	v.add_child(b)


func _col(parent: Container, title: String) -> VBoxContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiStyle.card(12, 12))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 4)
	card.add_child(c)
	c.add_child(UiStyle.caption(title))
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 3)
	c.add_child(rows)
	parent.add_child(card)
	return rows


func _row(parent: VBoxContainer, key: String, value: String, color: Color = UiStyle.TEXT) -> void:
	var h := HBoxContainer.new()
	var l := UiStyle.label(key, 14, UiStyle.TEXT_DIM)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	h.add_child(UiStyle.label(value, 14, color, true))
	parent.add_child(h)


func show_report() -> void:
	var d := state.day_stats
	var invest: int = d.get("investments", 0)
	var tips: int = d.get("tips", 0)
	var rewards: int = d.get("goal_rewards", 0)
	var deal_rewards: int = int(d.get("deal_rewards", 0))
	var interest: int = d.get("interest", 0)
	var salaries: int = d.get("salaries", 0)
	var marketing: int = int(d.get("marketing", 0))
	var maintenance: int = int(d.get("maintenance", 0))
	var utilities: int = int(d.get("utilities", 0))
	var tax: int = int(d.get("tax", 0))
	var expenses: int = d["box_costs"] + d["courier_costs"] + d["supply_costs"] + salaries + d["rent"] + invest + interest + marketing + maintenance + utilities + tax
	var open_late := 0
	for o: Order in state.orders.values():
		if o.status != Order.Status.DELIVERED and o.is_late(state.clock.minute):
			open_late += 1
	_title.text = "Gün %d bitti" % state.clock.day()
	for c in _income.get_children() + _costs.get_children() + _goals.get_children() + _stars.get_children():
		c.queue_free()
	_fill_stars()
	_row(_income, "Kazanç", "%s ₺" % TopBar._thousands(d["income"]), UiStyle.OK)
	if tips > 0:
		_row(_income, "Bahşiş", "%s ₺" % TopBar._thousands(tips), UiStyle.OK)
	if rewards > 0:
		_row(_income, "Hedef ödülü", "%s ₺" % TopBar._thousands(rewards), UiStyle.OK)
	if deal_rewards > 0:
		_row(_income, "Sözleşme ödülü", "%s ₺" % TopBar._thousands(deal_rewards), UiStyle.OK)
	_row(_income, "Teslim edilen", str(d["delivered"]))
	_row(_income, "Geç teslim", str(d["late"]), UiStyle.WARN if d["late"] > 0 else UiStyle.TEXT)
	_row(_income, "Bekleyen geciken", str(open_late), UiStyle.BAD if open_late > 0 else UiStyle.TEXT)
	for spec: Array in [["Kutu", d["box_costs"]], ["Kurye", d["courier_costs"]], ["Tedarik", d["supply_costs"]],
			["Maaş", salaries],
			["Kira", d["rent"]], ["Yatırım", invest], ["Reklam", marketing]]:
		_row(_costs, spec[0], "%s ₺" % TopBar._thousands(spec[1]))
	if maintenance > 0:
		_row(_costs, "Robot bakımı", "%s ₺" % TopBar._thousands(maintenance))
	if utilities > 0:
		_row(_costs, "İşletme gideri", "%s ₺" % TopBar._thousands(utilities))
	if tax > 0:
		_row(_costs, "Kurumlar vergisi", "%s ₺" % TopBar._thousands(tax))
	if interest > 0:
		_row(_costs, "Borç faizi", "%s ₺" % TopBar._thousands(interest), UiStyle.BAD)
	for g: Dictionary in state.goals:
		var res := "✓ " + DailyGoals.reward_text(g) if g["done"] else "✗ " + DailyGoals.progress_text(d, g)
		_row(_goals, DailyGoals.title(g), res, UiStyle.OK if g["done"] else UiStyle.TEXT_DIM)
	(_goals.get_parent().get_parent() as Control).visible = not state.goals.is_empty()
	var net: int = d["income"] + tips + rewards + deal_rewards - expenses
	_net.text = "%s%s ₺" % ["+" if net >= 0 else "−", TopBar._thousands(absi(net))]
	_net.add_theme_color_override("font_color", UiStyle.OK if net >= 0 else UiStyle.BAD)
	_summary.text = "Kasa %s ₺ · Memnuniyet %.1f · Seviye %d" % [TopBar._thousands(state.money), state.stars, state.level]
	var flow := Reputation.flow_percent(state.data, state.stars)
	if flow != 0:
		_summary.text += " · Sipariş akışı %%%d daha %s" % [absi(flow), "sık" if flow > 0 else "seyrek"]
	_debt.visible = state.money < 0
	_debt.text = ("Kasa eksi: borca her gün sonunda %%%d faiz işler. Siparişleri zamanında göndererek borcu kapat; "
		+ "borçluyken tedarik ve yatırım yapılamaz.") % roundi(state.data.bal_float("debt_interest") * 100.0)
	visible = true
	reset_size()


## Memnuniyet bölümü: yıldız nereden nereye, neden; düşük memnuniyetin bedeli ve ne yapılmalı.
func _fill_stars() -> void:
	var s := Reputation.day_summary(state)
	var up: bool = float(s["end"]) >= float(s["start"])
	_row(_stars, "Yıldız", "%s → %s" % [Reputation._num(s["start"], 2), Reputation._num(s["end"], 2)],
		UiStyle.OK if up else UiStyle.BAD)
	if int(s["on_time"]) > 0:
		_row(_stars, "Zamanında %d teslim" % int(s["on_time"]), "+%s" % Reputation._num(s["gain"], 2), UiStyle.OK)
	if int(s["late"]) > 0:
		_row(_stars, "Geç %d teslim" % int(s["late"]), "−%s" % Reputation._num(s["loss"], 2), UiStyle.BAD)
	var shown := 0
	for lo: Dictionary in s["late_orders"]:
		if shown == 3:
			break
		var cname := state.carrier_name(str(lo["carrier_id"]))
		_row(_stars, "   %s · %s" % [lo["code"], cname], "%s geç" % _late_text(int(lo["minutes"])), UiStyle.TEXT_DIM)
		shown += 1
	var notes: PackedStringArray = []
	var flow := int(s["flow"])
	if flow < 0:
		notes.append("Düşük memnuniyet siparişleri %%%d seyrekleştiriyor." % -flow)
	elif flow > 0:
		notes.append("Yüksek memnuniyet siparişleri %%%d sıklaştırıyor." % flow)
	if float(s["tip_rate"]) <= 0.0:
		notes.append("Bahşiş %s yıldızdan itibaren gelir." % Reputation._num(state.data.bal_float("tip_mid_stars"), 1))
	if int(s["late"]) > 0:
		notes.append("Her gecikme %s yıldız götürür: siparişleri paneldeki kargo saatine göre sırala, stok bitmeden tedarik ver."
			% Reputation._num(-state.data.bal_float("star_late"), 2))
	if s["recovery"]:
		notes.append("Toparlanma: %s yıldızın altında zamanında teslim %s kat yıldız kazandırır."
			% [Reputation._num(state.data.bal_float("star_recovery_below"), 1), Reputation._num(state.data.bal_float("star_recovery_mult"), 0)])
	_stars_note.text = " ".join(notes)
	_stars_note.visible = not notes.is_empty()


static func _late_text(m: int) -> String:
	return "%d sa %d dk" % [m / 60, m % 60] if m >= 60 else "%d dk" % m


func _on_confirm() -> void:
	visible = false
	confirmed.emit()

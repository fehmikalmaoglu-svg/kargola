## Depo talebini artıran reklam planları.
class_name MarketingPanel
extends PanelContainer

signal message(text: String)

var state: GameState
var _plans: VBoxContainer
var _status: Label

func _init(game_state: GameState) -> void:
	state = game_state
	visible = false
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	add_child(root)
	root.add_child(UiStyle.title("Reklam", 16))
	root.add_child(UiStyle.label("Reklam sipariş akışını hızlandırır. Ek siparişler için yeterli stok bulundur.", 13, UiStyle.TEXT_DIM, true))
	_status = UiStyle.label("", 13, UiStyle.WARN, true)
	root.add_child(_status)
	_plans = VBoxContainer.new()
	_plans.add_theme_constant_override("separation", 10)
	root.add_child(_plans)
	refresh()

func refresh() -> void:
	_status.text = "Etkin: %d gün kaldı" % state.marketing_days_left if state.marketing_days_left > 0 else "Şu anda etkin reklam yok."
	for child in _plans.get_children():
		_plans.remove_child(child)
		child.queue_free()
	for plan: Dictionary in state.data.marketing_plans:
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UiStyle.card(10, 10))
		var body := HBoxContainer.new()
		row.add_child(body)
		var detail := UiStyle.label("%s · %d gün · sipariş aralığı %%%d kısa · %s ₺\n%s" % [str(plan["name"]), int(plan["duration_days"]), roundi((1.0 - float(plan["order_interval_factor"])) * 100.0), TopBar._thousands(int(plan["price"])), str(plan.get("desc", ""))], 13, UiStyle.TEXT, true)
		detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_child(detail)
		var need := int(plan.get("level", 1))
		var buy := UiStyle.button("Başlat" if state.level >= need else "Seviye %d" % need, 12, "primary")
		buy.disabled = state.marketing_days_left > 0 or state.money < int(plan["price"]) or state.level < need
		buy.pressed.connect(_start.bind(str(plan["id"])))
		body.add_child(buy)
		_plans.add_child(row)

func _start(plan_id: String) -> void:
	var result := state.start_advertising(plan_id)
	match result:
		"ok": message.emit("Reklam başladı")
		"money": message.emit("Reklam için kasada yeterli para yok")
		"active": message.emit("Önce etkin reklamın süresi bitsin")
		"level": message.emit("Bu reklam için seviyen yetmiyor")
		_: message.emit("Reklam planı bulunamadı")
	refresh()

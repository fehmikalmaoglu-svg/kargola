## Gün sonu raporu. Oyuncu onaylamadan yeni gün başlamaz.
## (Maaş ve kira çalışan/ekonomi sistemiyle eklenecek.)
class_name DayReport
extends PanelContainer

signal confirmed

var state: GameState
var _body: Label


func _init(game_state: GameState) -> void:
	state = game_state
	add_theme_stylebox_override("panel", UiStyle.panel(Color(0.12, 0.13, 0.15, 0.97), 8, 20))
	set_anchors_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	custom_minimum_size = Vector2(420, 0)
	visible = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	add_child(v)
	v.add_child(UiStyle.label("Gün sonu raporu", 22, UiStyle.ACCENT))
	_body = UiStyle.label("", 17)
	v.add_child(_body)
	var b := UiStyle.button("Yeni güne başla", 17)
	b.custom_minimum_size = Vector2(0, 44)
	b.pressed.connect(_on_confirm)
	v.add_child(b)


func show_report() -> void:
	var d := state.day_stats
	var invest: int = d.get("investments", 0)
	var expenses: int = d["box_costs"] + d["courier_costs"] + d["supply_costs"] + d["salaries"] + d["rent"] + invest
	var open_late := 0
	for o: Order in state.orders.values():
		if o.status != Order.Status.DELIVERED and o.is_late(state.clock.minute):
			open_late += 1
	_body.text = "Gün %d\n\nKazanç: ₺%d\nKutu: ₺%d · Kurye: ₺%d · Tedarik: ₺%d\nMaaşlar: ₺%d · Kira: ₺%d · Bölge: ₺%d\nNet: ₺%d\n\nTeslim edilen: %d (geciken %d)\nBekleyen geciken sipariş: %d\nKasa: ₺%d   ·   ★ %.1f   ·   Seviye %d" % [
		state.clock.day(), d["income"], d["box_costs"], d["courier_costs"], d["supply_costs"],
		d["salaries"], d["rent"], invest, d["income"] - expenses,
		d["delivered"], d["late"], open_late, state.money, state.stars, state.level]
	visible = true


func _on_confirm() -> void:
	visible = false
	confirmed.emit()

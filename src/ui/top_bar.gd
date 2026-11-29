## Üst bar: para, memnuniyet, gün/saat, oyun hızı, açık sipariş sayısı,
## her firmanın sonraki alım saati ve geri sayımı, inşa düğmesi.
class_name TopBar
extends PanelContainer

signal speed_pressed(speed: int)
signal build_pressed
signal stock_pressed
signal workers_pressed
signal depot_pressed
signal settings_pressed

var state: GameState
var _money: Label
var _stars: Label
var _time: Label
var _orders: Label
var _carriers: Label
var _speed_buttons: Dictionary[int, Button] = {}
var build_button: Button
var stock_button: Button
var workers_button: Button
var depot_button: Button
var settings_button: Button
var _level: Label
var _warning: Label


func _init(game_state: GameState) -> void:
	state = game_state
	add_theme_stylebox_override("panel", UiStyle.panel(UiStyle.BG, 0, 8))
	set_anchors_preset(Control.PRESET_TOP_WIDE)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	add_child(row)
	_money = UiStyle.label("", 20, UiStyle.OK)
	_stars = UiStyle.label("", 20, UiStyle.WARN)
	_time = UiStyle.label("", 20)
	row.add_child(_money)
	row.add_child(_stars)
	row.add_child(_time)
	_level = UiStyle.label("", 18, UiStyle.ACCENT)
	row.add_child(_level)
	var speeds := HBoxContainer.new()
	speeds.add_theme_constant_override("separation", 2)
	for s: int in [0, 1, 2, 4]:
		var b := UiStyle.button("⏸" if s == 0 else "%dx" % s, 15)
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(40, 0)
		b.pressed.connect(func() -> void: speed_pressed.emit(s))
		speeds.add_child(b)
		_speed_buttons[s] = b
	row.add_child(speeds)
	_orders = UiStyle.label("", 16)
	row.add_child(_orders)
	_carriers = UiStyle.label("", 15, UiStyle.TEXT_DIM)
	_carriers.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_carriers)
	_warning = UiStyle.label("", 15, UiStyle.BAD)
	row.add_child(_warning)
	stock_button = UiStyle.button("📦 Stok", 15)
	stock_button.toggle_mode = true
	stock_button.pressed.connect(func() -> void: stock_pressed.emit())
	row.add_child(stock_button)
	workers_button = UiStyle.button("👷 Çalışanlar", 15)
	workers_button.toggle_mode = true
	workers_button.pressed.connect(func() -> void: workers_pressed.emit())
	row.add_child(workers_button)
	build_button = UiStyle.button("🔨 İnşa", 15)
	build_button.toggle_mode = true
	build_button.pressed.connect(func() -> void: build_pressed.emit())
	row.add_child(build_button)
	depot_button = UiStyle.button("🏢 Depo", 15)
	depot_button.toggle_mode = true
	depot_button.pressed.connect(func() -> void: depot_pressed.emit())
	row.add_child(depot_button)
	settings_button = UiStyle.button("⚙", 15)
	settings_button.toggle_mode = true
	settings_button.tooltip_text = "Kayıt ve ayarlar"
	settings_button.pressed.connect(func() -> void: settings_pressed.emit())
	row.add_child(settings_button)


func refresh() -> void:
	_money.text = "₺%d" % state.money
	_stars.text = "★ %.1f" % state.stars
	_time.text = "Gün %d  %s" % [state.clock.day(), state.clock.time_text()]
	var lo := Progression.xp_for_level(state.data, state.level)
	var hi := Progression.xp_for_level(state.data, state.level + 1)
	_level.text = "Sv %d" % state.level + (" · %d%%" % int(100.0 * (state.xp - lo) / maxi(1, hi - lo)) if hi > 0 else "")
	_level.tooltip_text = "XP %d" % state.xp + (" / %d" % hi if hi > 0 else "")
	_level.mouse_filter = Control.MOUSE_FILTER_PASS
	for s: int in _speed_buttons:
		_speed_buttons[s].set_pressed_no_signal(state.clock.speed == s)
	_orders.text = "Açık sipariş: %d" % state.open_order_count()
	var parts: PackedStringArray = []
	for cid in state.unlocked_carriers():
		var cname: String = state.data.carriers[cid]["name"].split(" ")[0]
		var nxt := state.next_pickup(cid)
		if nxt < 0:
			parts.append("%s: bugün bitti" % cname)
		else:
			parts.append("%s %s (%s)" % [cname, UiStyle.clock_text(nxt), UiStyle.minutes_text(nxt - state.clock.minute)])
	_carriers.text = "   ".join(parts)
	var un := state.unassigned_cartons()
	_warning.text = "⚠ %d koli rafsız bekliyor" % un if un > 0 else ""

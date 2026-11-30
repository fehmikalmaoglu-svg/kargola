## Üst bar: logo ve seviye, kasa, memnuniyet, oyun saati, hız, açık sipariş, kargo firmaları
## (sonraki alım ve geri sayım), rafsız koli uyarısı, Depo yönetimi, ses ve ayarlar.
## Altında sarı-siyah ikaz şeridi.
class_name TopBar
extends VBoxContainer

signal speed_pressed(speed: int)
signal manage_pressed
signal sound_pressed
signal settings_pressed

const CARRIER_ICONS := {"marti": "wave", "cinar": "tree", "yeni": "bolt"}
const CARRIER_FILL := {"marti": Color("#2F6FD6"), "cinar": Color("#2E8B57"), "yeni": Color("#7A4FC0")}
const CARRIER_TEXT := {"marti": Color("#2459B0"), "cinar": Color("#23704A"), "yeni": Color("#5E3A9C")}

var state: GameState
var _row: HBoxContainer
var _brand: Label
var _level: Label
var _ea: Label
var _money: Label
var _stars_box: HBoxContainer
var _stars_card: PanelContainer
var _stars: Array[Icon] = []
var _star_value: Label
var _time: Label
var _orders: Label
var _speed_buttons: Dictionary[int, Button] = {}
var _carriers_box: HBoxContainer
var _carrier_cards: Dictionary[String, Dictionary] = {}
var _supply_card: PanelContainer
var _supply_time: Label
var _warning: Label
var manage_button: Button
var sound_button: Button
var settings_button: Button
var _sound_icon: Icon
var muted := false


func _init(game_state: GameState) -> void:
	state = game_state
	set_anchors_preset(Control.PRESET_TOP_WIDE)
	add_theme_constant_override("separation", 0)
	var bar := PanelContainer.new()
	var sb := UiStyle.panel(Color.WHITE, 0, 0)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	bar.add_theme_stylebox_override("panel", sb)
	add_child(bar)
	add_child(HazardStripe.make(6))
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 7)
	bar.add_child(_row)

	# Logo + seviye
	var brand := HBoxContainer.new()
	brand.add_theme_constant_override("separation", 7)
	brand.add_child(_center(Icon.make("box", 28)))
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", -4)
	bv.alignment = BoxContainer.ALIGNMENT_CENTER
	_brand = UiStyle.label("Kargola", 19, UiStyle.TEXT, true)
	_brand.mouse_filter = Control.MOUSE_FILTER_PASS
	_brand.tooltip_text = "Deponun adı"
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 6)
	brow.add_child(_brand)
	_ea = UiStyle.pill("ERKEN ERİŞİM", "warn", 9, 5)
	_ea.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_ea.tooltip_text = "Kargola %s — oyun geliştirilmeye devam ediyor" % BuildInfo.text()
	_ea.mouse_filter = Control.MOUSE_FILTER_PASS
	brow.add_child(_ea)
	bv.add_child(brow)
	_level = UiStyle.label("", 11, UiStyle.TEXT_DIM, true)
	_level.mouse_filter = Control.MOUSE_FILTER_PASS
	bv.add_child(_level)
	brand.add_child(bv)
	_row.add_child(brand)

	_money = _value_card("KASA", Icon.make("coin", 20))
	var stars_card := _card()
	_stars_card = stars_card
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", -2)
	sv.alignment = BoxContainer.ALIGNMENT_CENTER
	sv.add_child(UiStyle.caption("MEMNUNİYET"))
	_stars_box = HBoxContainer.new()
	_stars_box.add_theme_constant_override("separation", 1)
	for i in 5:
		var st := Icon.make("star", 12, Color("#F2B01E"))
		_stars_box.add_child(_center(st))
		_stars.append(st)
	_star_value = UiStyle.label("", 15, UiStyle.TEXT, true)
	_stars_box.add_child(_star_value)
	sv.add_child(_stars_box)
	stars_card.get_child(0).add_child(sv)
	_row.add_child(stars_card)
	_time = _value_card("OYUN SAATİ", Icon.make("clock", 19))

	var speeds := _card(4)
	var sh: HBoxContainer = speeds.get_child(0)
	sh.add_theme_constant_override("separation", 2)
	for s: int in [0, 1, 2, 4]:
		var b := UiStyle.button("" if s == 0 else "%dx" % s, 13, "ghost")
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(34, 28)
		if s == 0:
			b.tooltip_text = "Duraklat (Boşluk)"
			var ic := Icon.make("pause", 11)
			ic.set_anchors_preset(Control.PRESET_CENTER)
			ic.position = Vector2(-5.5, -5.5)
			b.add_child(ic)
		b.pressed.connect(func() -> void: speed_pressed.emit(s))
		sh.add_child(b)
		_speed_buttons[s] = b
	_row.add_child(speeds)
	_orders = _value_card("AÇIK SİPARİŞ", Icon.make("list", 17))

	_carriers_box = HBoxContainer.new()
	_carriers_box.add_theme_constant_override("separation", 7)
	_row.add_child(_carriers_box)

	# Tedarik: en yakın tırın geliş saati ve geri sayım (yolda tedarik yoksa gizli).
	_supply_card = _card()
	var sh2: HBoxContainer = _supply_card.get_child(0)
	sh2.add_child(_center(Icon.make("box", 22, Color.WHITE, Color("#7F8C8D"))))
	var sv2 := VBoxContainer.new()
	sv2.add_theme_constant_override("separation", -3)
	sv2.alignment = BoxContainer.ALIGNMENT_CENTER
	sv2.add_child(UiStyle.caption("TEDARİK", Color("#5D6D7E")))
	_supply_time = UiStyle.label("", 12, UiStyle.TEXT, true)
	sv2.add_child(_supply_time)
	sh2.add_child(sv2)
	_supply_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_supply_card.visible = false
	_row.add_child(_supply_card)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_child(spacer)
	_warning = UiStyle.pill("", "bad", 12)
	_warning.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_warning.visible = false
	_row.add_child(_warning)

	manage_button = UiStyle.button("Depo yönetimi", 14, "primary")
	manage_button.custom_minimum_size = Vector2(0, 40)
	var mi := Icon.make("house", 15, Color.WHITE)
	manage_button.icon = null
	manage_button.add_theme_constant_override("h_separation", 8)
	var mb := HBoxContainer.new()
	mb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	manage_button.text = ""
	mb.add_theme_constant_override("separation", 8)
	mb.add_child(_center(mi))
	mb.add_child(UiStyle.label("Depo yönetimi", 14, Color.WHITE, true))
	mb.set_anchors_preset(Control.PRESET_FULL_RECT)
	mb.alignment = BoxContainer.ALIGNMENT_CENTER
	manage_button.custom_minimum_size = Vector2(150, 40)
	manage_button.add_child(mb)
	manage_button.pressed.connect(func() -> void: manage_pressed.emit())
	_row.add_child(manage_button)

	sound_button = _icon_button("speaker", "Ses")
	_sound_icon = sound_button.get_child(0)
	sound_button.pressed.connect(func() -> void: sound_pressed.emit())
	_row.add_child(sound_button)
	settings_button = _icon_button("gear", "Kayıt ve ayarlar")
	settings_button.toggle_mode = true
	settings_button.pressed.connect(func() -> void: settings_pressed.emit())
	_row.add_child(settings_button)


static func _center(c: Control) -> CenterContainer:
	var cc := CenterContainer.new()
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(c)
	return cc


func _card(pad: int = 10) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := UiStyle.card(10, 0)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = 3 if pad < 10 else 2
	sb.content_margin_bottom = 3 if pad < 10 else 2
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(0, 40)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 7)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(h)
	return p


func _value_card(caption: String, icon: Control) -> Label:
	var p := _card()
	var h: HBoxContainer = p.get_child(0)
	h.add_child(_center(icon))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -3)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(UiStyle.caption(caption))
	var val := UiStyle.label("", 15, UiStyle.TEXT, true)
	v.add_child(val)
	h.add_child(v)
	_row.add_child(p)
	return val


func _icon_button(kind: String, tip: String) -> Button:
	var b := UiStyle.button("", 14)
	b.custom_minimum_size = Vector2(40, 40)
	b.tooltip_text = tip
	var ic := Icon.make(kind, 18)
	ic.set_anchors_preset(Control.PRESET_CENTER)
	ic.position = Vector2(-9, -9)
	b.add_child(ic)
	return b


func _carrier_card(cid: String) -> Dictionary:
	var p := _card()
	var h: HBoxContainer = p.get_child(0)
	h.add_child(_center(Icon.make(CARRIER_ICONS.get(cid, "wave"), 24, Color.WHITE, CARRIER_FILL.get(cid, Color.GRAY))))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -3)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var cname: String = state.data.carriers[cid]["name"]
	v.add_child(UiStyle.caption(cname.to_upper(), CARRIER_TEXT.get(cid, UiStyle.TEXT_DIM)))
	var t := UiStyle.label("", 12, UiStyle.TEXT, true)
	v.add_child(t)
	h.add_child(v)
	_carriers_box.add_child(p)
	return {"root": p, "time": t}


func refresh() -> void:
	var data := state.data
	var lo := Progression.xp_for_level(data, state.level)
	var hi := Progression.xp_for_level(data, state.level + 1)
	_brand.text = state.profile.warehouse if state.profile.is_set() else "Kargola"
	_level.text = "Seviye %d" % state.level + (" · %%%d" % int(100.0 * (state.xp - lo) / maxi(1, hi - lo)) if hi > 0 else "")
	_level.tooltip_text = "XP %d" % state.xp + (" / %d" % hi if hi > 0 else "")
	_money.text = "%s ₺" % _thousands(state.money)
	_money.add_theme_color_override("font_color", UiStyle.BAD if state.money < 0 else UiStyle.TEXT)
	for i in 5:
		_stars[i].color = Color("#F2B01E") if state.stars >= i + 0.5 else Color("#DDD5C4")
		_stars[i].queue_redraw()
	_star_value.text = " %s" % ("%.1f" % state.stars).replace(".", ",")
	_stars_card.tooltip_text = Reputation.describe(data, state.stars)
	(_money.get_parent().get_parent().get_parent() as Control).tooltip_text = ("Kasa eksi: gün sonunda borca %%%d faiz işler (bu akşam ≈ %d ₺)."
		% [roundi(data.bal_float("debt_interest") * 100.0), ceili((-state.money + data.bal_int("rent_per_day")) * data.bal_float("debt_interest"))]
		if state.money < 0 else "")
	_time.text = "Gün %d · %s" % [state.clock.day(), state.clock.time_text()]
	for s: int in _speed_buttons:
		var on := state.clock.speed == s
		_speed_buttons[s].set_pressed_no_signal(on)
		if s == 0:
			var ic: Icon = _speed_buttons[s].get_child(0)
			ic.color = Color.WHITE if on else UiStyle.TEXT
			ic.queue_redraw()
	_orders.text = "%d/%d" % [state.open_order_count(), data.bal_int("max_open_orders")]
	var unlocked := state.unlocked_carriers()
	for cid in unlocked:
		if not _carrier_cards.has(cid):
			_carrier_cards[cid] = _carrier_card(cid)
		var nxt := state.next_pickup(cid)
		var t: Label = _carrier_cards[cid]["time"]
		t.text = "bugün bitti" if nxt < 0 else "%s · %s" % [UiStyle.clock_text(nxt), UiStyle.duration_text(nxt - state.clock.minute)]
	var ns := state.next_supply()
	_supply_card.visible = not ns.is_empty()
	if not ns.is_empty():
		var at := int(ns["arrive_at"])
		var more := state.supply.size() - 1
		_supply_time.text = "%s · %s" % [UiStyle.clock_text(at), UiStyle.duration_text(maxi(0, at - state.clock.minute))] + (
			"  +%d" % more if more > 0 else "")
		var tips: PackedStringArray = ["Yoldaki tedarik:"]
		var list := state.supply.duplicate()
		list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["arrive_at"]) < int(b["arrive_at"]))
		for s: Dictionary in list:
			tips.append("%s  %d adet %s" % [UiStyle.clock_text(int(s["arrive_at"])), state._supply_units(s),
				state.data.products[s["product_id"]]["name"]])
		_supply_card.tooltip_text = "\n".join(tips)
	var un := state.unassigned_cartons()
	_warning.visible = un > 0
	_warning.text = "%d koli rafsız" % un
	_sound_icon.set_kind("speaker_off" if muted else "speaker")
	# Dar ekranda yer aç: önce marka adını, sonra yıldızları gizle.
	_brand.visible = true
	_ea.visible = true
	_stars_box.get_child(1).visible = true
	for i in range(1, 5):
		_stars_box.get_child(i).visible = true
	if _row.get_combined_minimum_size().x + 24 > size.x and size.x > 0:
		_brand.visible = false
		_ea.visible = false
		if _row.get_combined_minimum_size().x + 24 > size.x:
			for i in range(1, 5):
				_stars_box.get_child(i).visible = false


static func _thousands(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out

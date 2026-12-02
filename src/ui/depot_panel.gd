## Depo sekmesi (Depo yönetimi penceresinde): seviye, XP çubuğu, bir sonraki seviyede açılacaklar ve satın alınabilir bölgeler.
class_name DepotPanel
extends PanelContainer

signal message(text: String)
signal zone_bought(zone_id: String)

var state: GameState
var _title: Label
var _xp_bar: ProgressBar
var _xp_text: Label
var _next_title: Label
var _next_body: Label
var _zone_rows: Dictionary[String, Dictionary] = {}
var _ramp_rows: Dictionary[String, Dictionary] = {}


func _init(game_state: GameState) -> void:
	state = game_state
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	visible = false
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	add_child(cols)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	cols.add_child(v)
	var lvl_card := PanelContainer.new()
	lvl_card.add_theme_stylebox_override("panel", UiStyle.card(12, 14))
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 7)
	lvl_card.add_child(lv)
	_title = UiStyle.title("", 18)
	lv.add_child(_title)
	_xp_bar = ProgressBar.new()
	_xp_bar.show_percentage = false
	_xp_bar.custom_minimum_size = Vector2(0, 10)
	lv.add_child(_xp_bar)
	_xp_text = UiStyle.label("", 13, UiStyle.TEXT_DIM, true)
	lv.add_child(_xp_text)
	lv.add_child(UiStyle.label("Zamanında teslim +%d XP · geç teslim +%d XP" % [
		state.data.bal_int("xp_on_time"), state.data.bal_int("xp_late")], 12, UiStyle.TEXT_DIM, true))
	v.add_child(lvl_card)
	var next_card := PanelContainer.new()
	next_card.add_theme_stylebox_override("panel", UiStyle.panel(UiStyle.BG_SOFT, 12, 14))
	var nv := VBoxContainer.new()
	nv.add_theme_constant_override("separation", 6)
	next_card.add_child(nv)
	_next_title = UiStyle.title("", 15)
	nv.add_child(_next_title)
	_next_body = UiStyle.label("", 13, UiStyle.TEXT, true)
	_next_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nv.add_child(_next_body)
	v.add_child(next_card)

	if state.data.zone_order.is_empty():
		return   # sabit salon: satın alınacak bölge yok
	var z := VBoxContainer.new()
	z.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	z.add_theme_constant_override("separation", 8)
	cols.add_child(z)
	z.add_child(UiStyle.title("Bölgeler", 16))
	z.add_child(UiStyle.label("Yeni bölge raf ve masa için yer açar.", 12, UiStyle.TEXT_DIM, true))
	for id in state.data.zone_order:
		z.add_child(_make_zone_row(id))
	z.add_child(UiStyle.title("Rampa kapasitesi", 16))
	z.add_child(UiStyle.label("Genişletme, firmaya özel dört paketlik alan ekler.", 12, UiStyle.TEXT_DIM, true))
	for cid: String in state.data.carrier_order:
		z.add_child(_make_ramp_row(cid))


func _make_zone_row(id: String) -> PanelContainer:
	var zd: Dictionary = state.data.zones[id]
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiStyle.card(11, 10))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 0)
	col.add_child(UiStyle.label(str(zd["name"]), 15, UiStyle.TEXT, true))
	var status := UiStyle.label("", 12, UiStyle.TEXT_DIM, true)
	col.add_child(status)
	row.add_child(col)
	var b := UiStyle.button("Satın al %d ₺" % int(zd["price"]), 13, "primary")
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(_on_buy.bind(id))
	row.add_child(b)
	_zone_rows[id] = {"status": status, "button": b}
	return card


func _make_ramp_row(cid: String) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiStyle.card(11, 8))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)
	var status := UiStyle.label("", 12, UiStyle.TEXT_DIM, true)
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(status)
	var button := UiStyle.button("", 12, "primary")
	button.pressed.connect(_on_expand_ramp.bind(cid))
	row.add_child(button)
	_ramp_rows[cid] = {"status": status, "button": button}
	return card


func refresh() -> void:
	if not visible:
		return
	var data := state.data
	var lvl := state.level
	var maxl := Progression.max_level(data)
	_title.text = "Depo — Seviye %d / %d" % [lvl, maxl]
	var lo := Progression.xp_for_level(data, lvl)
	var hi := Progression.xp_for_level(data, lvl + 1)
	if hi < 0:
		_xp_bar.min_value = 0
		_xp_bar.max_value = 1
		_xp_bar.value = 1
		_xp_text.text = "XP %d · en yüksek seviye" % state.xp
		_next_title.text = "Bütün içerik açık"
		_next_body.text = ""
	else:
		_xp_bar.min_value = lo
		_xp_bar.max_value = hi
		_xp_bar.value = state.xp
		_xp_text.text = "XP %d / %d · Sv %d için %d XP kaldı" % [state.xp, hi, lvl + 1, hi - state.xp]
		_next_title.text = "Seviye %d'de açılacaklar" % (lvl + 1)
		var lines := Progression.unlocks_text(data, Progression.unlocks_at(data, lvl + 1))
		_next_body.text = "\n".join(lines) if not lines.is_empty() else "Yeni içerik yok"
	for id: String in _zone_rows:
		var r := _zone_rows[id]
		var status: Label = r["status"]
		var b: Button = r["button"]
		match state.can_buy_zone(id):
			"owned":
				status.text = "✓ Açık"
				status.add_theme_color_override("font_color", UiStyle.OK)
				b.visible = false
			"level":
				status.text = "Seviye %d gerekli" % int(data.zones[id]["level"])
				status.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
				b.visible = true
				b.disabled = true
			"money":
				status.text = "Para yetmiyor"
				status.add_theme_color_override("font_color", UiStyle.WARN)
				b.visible = true
				b.disabled = true
			_:
				status.text = "Satın alınabilir"
				status.add_theme_color_override("font_color", UiStyle.OK)
				b.visible = true
				b.disabled = false
	for cid: String in _ramp_rows:
		var r: Dictionary = _ramp_rows[cid]
		var status: Label = r["status"]
		var button: Button = r["button"]
		var level := int(state.ramp_expansion_levels.get(cid, 0))
		status.text = "%s · %d koli kapasiteli · genişletme %d/%d" % [str(data.carriers[cid]["name"]), state.ramp_capacity(cid), level, data.bal_int("ramp_upgrade_max")]
		match state.can_buy_ramp_expansion(cid):
			"max":
				button.text = "En büyük"
				button.disabled = true
			"level":
				button.text = "Seviye %d gerekli" % int(data.carriers[cid]["level"])
				button.disabled = true
			"money":
				button.text = "₺%s" % TopBar._thousands(state.ramp_upgrade_price(cid))
				button.disabled = true
			_:
				button.text = "Genişlet · ₺%s" % TopBar._thousands(state.ramp_upgrade_price(cid))
				button.disabled = false


func _on_buy(id: String) -> void:
	match state.buy_zone(id):
		"ok":
			message.emit("%s satın alındı — inşa modunda raf koyabilirsin" % state.data.zones[id]["name"])
			zone_bought.emit(id)
		"level":
			message.emit("Önce seviye %d olmalı" % int(state.data.zones[id]["level"]))
		"money":
			message.emit("Kasada yeterli para yok")
	refresh()


func _on_expand_ramp(cid: String) -> void:
	match state.buy_ramp_expansion(cid):
		"ok": message.emit("%s rampasının kapasitesi %d oldu" % [str(state.data.carriers[cid]["name"]), state.ramp_capacity(cid)])
		"money": message.emit("Rampa genişletmesi için para yetmiyor")
		"max": message.emit("Bu rampa en yüksek kapasitede")
		"level": message.emit("Bu kargo firmasını açmak için seviye %d gerekli" % int(state.data.carriers[cid]["level"]))
	refresh()

## "Kargo firmaları" sekmesi: firmalarla ücret + yıldız şartıyla anlaşma yapılır; kendi kargo firmamız
## kurulum ücretiyle ve istediğimiz adla kurulur (ad sonradan ücretsiz değiştirilebilir).
class_name CarrierPanel
extends PanelContainer

signal message(text: String)
signal carriers_changed   # anlaşma imzalandı ya da ad değişti: rampa tabelaları yenilenmeli

var state: GameState
var _grid: GridContainer
var _name_edit: LineEdit   # kendi kargomuzun adı (kart yeniden kurulunca yazılan korunur)
var _draft_name := ""


func _init(game_state: GameState) -> void:
	state = game_state
	visible = false
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 10)
	add_child(root)
	root.add_child(UiStyle.title("Kargo firmaları", 16))
	var intro := UiStyle.label("Siparişler yalnızca anlaşmalı firmalara gelir. Her firmanın anlaşma ücreti ve en az memnuniyet (yıldız) şartı var; daha çok firma, daha çok alım saati ve rampa demek. Kendi kargo firmanı kurarsan adını sen koyarsın: rampa tabelasında, kamyonlarda, etiketlerde ve raporlarda o ad görünür.", 13, UiStyle.TEXT_DIM, true)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(intro)
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 10)
	root.add_child(_grid)
	refresh()


func refresh() -> void:
	if _name_edit != null and is_instance_valid(_name_edit):
		_draft_name = _name_edit.text
	_name_edit = null
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	for cid: String in state.data.carrier_order:
		_grid.add_child(_card(cid))


func _card(cid: String) -> Control:
	var c: Dictionary = state.data.carriers[cid]
	var own := bool(c.get("own", false))
	var signed := cid in state.contracts
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(440, 0)
	var col: Color = Building.CARRIER_COLORS.get(cid, UiStyle.LINE)
	card.add_theme_stylebox_override("panel", UiStyle.card(10, 10, col if signed else UiStyle.LINE, 2 if signed else 1))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	var name_l := UiStyle.label(state.carrier_name(cid), 15, UiStyle.TEXT, true)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_l)
	var pill := ["ANLAŞMALI", "ok"]
	if not signed:
		match state.can_found_own_carrier("xx") if own else state.can_sign_contract(cid):
			"stars": pill = ["%s★ GEREKLİ" % _num(state.contract_min_stars(cid)), "muted"]
			"money": pill = ["PARA YETMİYOR", "warn"]
			_: pill = ["KURULABİLİR" if own else "ANLAŞILABİLİR", "dark"]
	if own and signed:
		pill = ["KENDİ FİRMAN", "ok"]
	head.add_child(UiStyle.pill(str(pill[0]), str(pill[1]), 11))
	v.add_child(head)

	var times: PackedStringArray = []
	for p: int in c["pickups"]:
		times.append(UiStyle.clock_text(p))
	var fee := int(c.get("courier_fee", state.data.bal_int("courier_fee")))
	var info := UiStyle.label("Alım saatleri %s · rampa %d koli · paket başı kurye ücreti %d ₺" % [", ".join(times),
		state.ramp_capacity(cid), fee], 12, UiStyle.TEXT_DIM)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(info)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	if own:
		_name_edit = LineEdit.new()
		_name_edit.max_length = GameState.OWN_CARRIER_NAME_MAX
		_name_edit.placeholder_text = "Firma adı (ör. Deniz Ekspres)"
		_name_edit.text = _draft_name if _draft_name != "" else state.own_carrier_name
		_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_name_edit.custom_minimum_size = Vector2(0, 34)
		_name_edit.add_theme_font_override("font", UiStyle.font(500))
		_name_edit.add_theme_font_size_override("font_size", 14)
		_name_edit.add_theme_color_override("font_color", UiStyle.TEXT)
		_name_edit.add_theme_color_override("font_placeholder_color", Color(UiStyle.TEXT_DIM, 0.7))
		_name_edit.add_theme_color_override("caret_color", UiStyle.TEXT)
		_name_edit.add_theme_color_override("selection_color", Color(UiStyle.HAZARD, 0.5))
		_name_edit.add_theme_stylebox_override("normal", UiStyle.card(8, 8, UiStyle.LINE, 1))
		_name_edit.add_theme_stylebox_override("focus", UiStyle.card(8, 8, UiStyle.DARK, 2))
		row.add_child(_name_edit)
		var b: Button
		if signed:
			b = UiStyle.button("Adı değiştir", 12)
			b.pressed.connect(_rename)
			_name_edit.text_submitted.connect(func(_t: String) -> void: _rename())
		else:
			b = UiStyle.button("Kur · %s ₺" % TopBar._thousands(state.contract_cost(cid)), 12, "primary")
			b.disabled = state.money < state.contract_cost(cid)
			b.pressed.connect(_found)
			_name_edit.text_submitted.connect(func(_t: String) -> void: _found())
		row.add_child(b)
	else:
		var note := UiStyle.label("", 12, UiStyle.TEXT, true)
		note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(note)
		if signed:
			note.text = "Siparişler geliyor"
			note.add_theme_color_override("font_color", UiStyle.OK)
		else:
			var need := state.contract_min_stars(cid)
			note.text = "Şart: en az %s★ (şu an %s★)" % [_num(need), _num(state.stars)] if need > 0.0 else "Yıldız şartı yok"
			var b := UiStyle.button("Anlaş · %s ₺" % TopBar._thousands(state.contract_cost(cid)), 12, "primary")
			b.disabled = state.can_sign_contract(cid) != "ok"
			b.pressed.connect(_sign.bind(cid))
			row.add_child(b)
	v.add_child(row)
	return card


static func _num(x: float) -> String:
	return ("%.1f" % x).replace(".", ",").trim_suffix(",0")


func _sign(cid: String) -> void:
	match state.sign_contract(cid):
		"ok":
			message.emit("%s ile anlaşma imzalandı: siparişler gelmeye başlar" % state.carrier_name(cid))
			carriers_changed.emit()
		"stars": message.emit("Bu firma en az %s★ memnuniyet istiyor" % _num(state.contract_min_stars(cid)))
		"money": message.emit("Anlaşma ücreti için kasada yeterli para yok")
		_: message.emit("Anlaşma yapılamadı")
	refresh()


func _found() -> void:
	var raw := _name_edit.text if _name_edit != null else ""
	match state.found_own_carrier(raw):
		"ok":
			_draft_name = ""
			message.emit("%s kuruldu! Kendi rampan açıldı" % state.own_carrier_name)
			carriers_changed.emit()
		"name": message.emit("Firmana en az %d harfli bir ad ver" % GameState.OWN_CARRIER_NAME_MIN)
		"money": message.emit("Kuruluş ücreti için kasada yeterli para yok")
		_: message.emit("Firma kurulamadı")
	refresh()


func _rename() -> void:
	var raw := _name_edit.text if _name_edit != null else ""
	if GameState.clean_carrier_name(raw) == state.own_carrier_name:
		return
	match state.rename_own_carrier(raw):
		"ok":
			_draft_name = ""
			message.emit("Firmanın yeni adı: %s" % state.own_carrier_name)
			carriers_changed.emit()
		"name": message.emit("Firmana en az %d harfli bir ad ver" % GameState.OWN_CARRIER_NAME_MIN)
	refresh()

## Depo paneli: seviye, XP çubuğu, bir sonraki seviyede açılacaklar ve satın alınabilir bölgeler.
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


func _init(game_state: GameState) -> void:
	state = game_state
	add_theme_stylebox_override("panel", UiStyle.panel(UiStyle.BG, 6, 10))
	custom_minimum_size = Vector2(380, 0)
	visible = false
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	scroll.add_child(v)
	_title = UiStyle.label("", 20, UiStyle.ACCENT)
	v.add_child(_title)
	_xp_bar = ProgressBar.new()
	_xp_bar.show_percentage = false
	_xp_bar.custom_minimum_size = Vector2(0, 14)
	v.add_child(_xp_bar)
	_xp_text = UiStyle.label("", 14, UiStyle.TEXT_DIM)
	v.add_child(_xp_text)
	v.add_child(UiStyle.label("Zamanında teslim +%d XP, geç teslim +%d XP." % [
		state.data.bal_int("xp_on_time"), state.data.bal_int("xp_late")], 13, UiStyle.TEXT_DIM))
	v.add_child(HSeparator.new())
	_next_title = UiStyle.label("", 17, UiStyle.ACCENT)
	v.add_child(_next_title)
	_next_body = UiStyle.label("", 14)
	_next_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_next_body)
	v.add_child(HSeparator.new())
	v.add_child(UiStyle.label("Bölgeler", 17, UiStyle.ACCENT))
	v.add_child(UiStyle.label("Yeni bölge raf ve masa için yer açar.", 13, UiStyle.TEXT_DIM))
	for id in state.data.zone_order:
		v.add_child(_make_zone_row(id))


func _make_zone_row(id: String) -> PanelContainer:
	var z: Dictionary = state.data.zones[id]
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiStyle.panel(UiStyle.BG_ROW, 5, 8))
	var row := HBoxContainer.new()
	card.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(UiStyle.label(str(z["name"]), 15))
	var status := UiStyle.label("", 13, UiStyle.TEXT_DIM)
	col.add_child(status)
	row.add_child(col)
	var b := UiStyle.button("Satın al ₺%d" % int(z["price"]), 14)
	b.pressed.connect(_on_buy.bind(id))
	row.add_child(b)
	_zone_rows[id] = {"status": status, "button": b}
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

## "Yeni ürün" sekmesi (ürün çıkarma): numune al → talebi gör → lansman yap → satışa bak → tut ya da tasfiye et.
class_name LaunchPanel
extends PanelContainer

signal message(text: String)

var state: GameState
var _status: Label
var _grid: GridContainer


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
	root.add_child(UiStyle.title("Yeni ürün çıkar", 16))
	var intro := UiStyle.label("Önce numune al: ertesi sabah talebin (düşük, orta, yüksek) belli olur. Beğenirsen lansman yap; ürün sipariş havuzuna girer, ilk günler talep artar. Rafa ata ve tedarik ver. Satmazsa tasfiye et: stok maliyetinin yarısına satılır.", 13, UiStyle.TEXT_DIM, true)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(intro)
	_status = UiStyle.label("", 13, UiStyle.WARN, true)
	root.add_child(_status)
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 10)
	root.add_child(_grid)
	refresh()


func refresh() -> void:
	var need := state.data.bal_int("launch_level")
	_status.visible = not ProductLaunch.is_unlocked(state)
	_status.text = "Ürün çıkarma seviye %d'de açılır." % need
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	for pid: String in state.data.launch_products():
		_grid.add_child(_card(pid))


func _card(pid: String) -> Control:
	var p: Dictionary = state.data.products[pid]
	var st := ProductLaunch.stage(state, pid)
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(290, 0)
	var live := st == ProductLaunch.LIVE
	card.add_theme_stylebox_override("panel", UiStyle.card(10, 10, UiStyle.OK if live else UiStyle.LINE, 2 if live else 1))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)
	var head := HBoxContainer.new()
	var name_l := UiStyle.label(str(p["name"]), 14, UiStyle.TEXT, true)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_l)
	var pill := ["", "muted"]
	match st:
		ProductLaunch.SAMPLE: pill = ["NUMUNE YOLDA", "info"]
		ProductLaunch.TESTED: pill = ["TALEP " + ProductLaunch.DEMAND_NAMES[ProductLaunch.demand_tier(state, pid)].to_upper(), _tier_tone(state, pid)]
		ProductLaunch.LIVE: pill = ["SATIŞTA", "ok"]
		_:
			var lv := maxi(int(p["level"]), state.data.bal_int("launch_level"))
			pill = ["SEVİYE %d" % lv, "muted"] if state.level < lv else ["YENİ", "dark"]
	head.add_child(UiStyle.pill(str(pill[0]), str(pill[1]), 11))
	v.add_child(head)
	var cat := str(state.data.categories.get(str(p["category"]), {}).get("name", ""))
	var info := UiStyle.label("%s · satış %s ₺ · maliyet %s ₺\n%s" % [cat, TopBar._thousands(int(p["price"])),
		TopBar._thousands(int(p["cost"])), str(p.get("desc", ""))], 12, UiStyle.TEXT_DIM)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(info)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var note := UiStyle.label("", 12, UiStyle.TEXT, true)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(note)
	match st:
		"":
			note.text = "Talep bilinmiyor"
			var b := UiStyle.button("Numune · %s ₺" % TopBar._thousands(ProductLaunch.sample_cost(state, pid)), 12, "primary")
			b.disabled = ProductLaunch.can_sample(state, pid) != "ok"
			b.pressed.connect(_sample.bind(pid))
			row.add_child(b)
		ProductLaunch.SAMPLE:
			note.text = "Talep yarın sabah belli olur"
		ProductLaunch.TESTED:
			note.text = "Lansman sonrası %d gün talep ×%s" % [state.data.bal_int("launch_boost_days"), _num(state.data.bal_float("launch_boost"))]
			var b := UiStyle.button("Lansman · %s ₺" % TopBar._thousands(ProductLaunch.launch_cost(state, pid)), 12, "primary")
			b.disabled = ProductLaunch.can_launch(state, pid) != "ok"
			b.pressed.connect(_launch.bind(pid))
			row.add_child(b)
		ProductLaunch.LIVE:
			var shelves := state.shelves_for(pid).size()
			note.text = "%d adet satıldı · günde %s" % [int(state.launches[pid].get("sold", 0)), _num(ProductLaunch.daily_sales(state, pid))]
			if shelves == 0:
				note.text += "\nRafı yok: Stok sekmesinden raf ata"
				note.add_theme_color_override("font_color", UiStyle.WARN)
			var b := UiStyle.button("Tasfiye et", 12)
			var can := ProductLaunch.can_drop(state, pid)
			b.disabled = can != "ok"
			b.tooltip_text = "Açık siparişte ya da sepette olan ürün tasfiye edilemez." if can == "busy" else "Stok maliyetinin %%%d'sine satılır, ürün satıştan kalkar." % roundi(state.data.bal_float("liquidation_rate") * 100.0)
			b.pressed.connect(_drop.bind(pid))
			row.add_child(b)
	v.add_child(row)
	return card


static func _tier_tone(gs: GameState, pid: String) -> String:
	return ["bad", "warn", "ok"][ProductLaunch.demand_tier(gs, pid)]


static func _num(x: float) -> String:
	return ("%.1f" % x).replace(".", ",")


func _sample(pid: String) -> void:
	match ProductLaunch.sample(state, pid):
		"ok": message.emit("Numune sipariş edildi: %s. Talep yarın sabah belli olur" % str(state.data.products[pid]["name"]))
		"money": message.emit("Numune için kasada yeterli para yok")
		"level": message.emit("Bu ürün için seviyen yetmiyor")
		_: message.emit("Numune alınamadı")
	refresh()


func _launch(pid: String) -> void:
	match ProductLaunch.launch(state, pid):
		"ok": message.emit("%s satışta! Stok sekmesinden raf ata ve tedarik ver" % str(state.data.products[pid]["name"]))
		"money": message.emit("Lansman için kasada yeterli para yok")
		_: message.emit("Lansman yapılamadı")
	refresh()


func _drop(pid: String) -> void:
	var refund := ProductLaunch.drop(state, pid)
	if refund < 0:
		message.emit("Açık siparişte ya da sepette olan ürün tasfiye edilemez")
	else:
		message.emit("%s tasfiye edildi · %s ₺ geri geldi" % [str(state.data.products[pid]["name"]), TopBar._thousands(refund)])
	refresh()

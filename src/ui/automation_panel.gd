## Otomasyon sekmesi (Depo yönetimi penceresinde). Dört makine/robot sırayla satın alınır;
## her kartta ne yaptığı, fiyatı ve durumu (alındı / sıradaki / kilitli) görünür.
class_name AutomationPanel
extends PanelContainer

signal message(text: String)
signal bought(id: String)

var state: GameState
var _rows: Dictionary[String, Dictionary] = {}
var _status: Label
var _upgrade_summary: Label
var _upgrade_button: Button


func _init(game_state: GameState) -> void:
	state = game_state
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	visible = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)
	var head := HBoxContainer.new()
	var t := UiStyle.title("Makineler ve robotlar", 16)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	_status = UiStyle.label("", 12, UiStyle.TEXT_DIM, true)
	head.add_child(_status)
	v.add_child(head)
	var hint := UiStyle.label("Satın alma sırası: bant makinesi → etiket otomatı → toplayıcı robot → paketleme robotu → şarj istasyonu → ikinci toplayıcı robot. Kilitli kart, önce gereken adımı ya da seviyeyi gösterir.", 13, UiStyle.TEXT_DIM, true)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(hint)
	var upgrade_row := HBoxContainer.new()
	_upgrade_summary = UiStyle.label("", 13, UiStyle.TEXT_DIM, true)
	_upgrade_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	upgrade_row.add_child(_upgrade_summary)
	_upgrade_button = UiStyle.button("", 13, "primary")
	_upgrade_button.pressed.connect(_buy_packing_upgrade)
	upgrade_row.add_child(_upgrade_button)
	v.add_child(upgrade_row)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(grid)
	var i := 0
	for a: Dictionary in state.data.automation:
		i += 1
		_rows[a["id"]] = _make_card(grid, a, i)


func _make_card(parent: Container, a: Dictionary, index: int) -> Dictionary:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UiStyle.card(12, 14))
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 8)
	card.add_child(c)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var icon_box := PanelContainer.new()
	icon_box.add_theme_stylebox_override("panel", UiStyle.panel(UiStyle.BG_SOFT, 10, 8))
	icon_box.add_child(Icon.make(str(a.get("icon", "gear")), 26))
	h.add_child(icon_box)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", -2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(UiStyle.caption("%d. ADIM" % index))
	tv.add_child(UiStyle.title(str(a["name"]), 16))
	h.add_child(tv)
	var pill := UiStyle.pill("", "muted", 12)
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(pill)
	c.add_child(h)
	var desc := UiStyle.label(str(a["desc"]), 13, UiStyle.TEXT_DIM)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.add_child(desc)
	var work := UiStyle.label("", 12, UiStyle.TEXT, true)
	c.add_child(work)
	var btn := UiStyle.button("", 14, "primary")
	btn.custom_minimum_size = Vector2(0, 38)
	var id: String = a["id"]
	btn.pressed.connect(func() -> void: _buy(id))
	c.add_child(btn)
	# Robotlarda yıpranma satırı ve bakım düğmesi.
	var key := _robot_key(id)
	var health: Label = null
	var repair: Button = null
	if key != "":
		var hr := HBoxContainer.new()
		hr.add_theme_constant_override("separation", 8)
		health = UiStyle.label("", 12, UiStyle.TEXT_DIM, true)
		health.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		health.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hr.add_child(health)
		repair = UiStyle.button("", 13)
		repair.pressed.connect(func() -> void: _repair(key))
		hr.add_child(repair)
		c.add_child(hr)
	parent.add_child(card)
	return {"pill": pill, "button": btn, "work": work, "price": int(a["price"]), "health": health, "repair": repair}


const ROBOT_SHORT := {"picker": "Toplayıcı", "picker2": "Toplayıcı 2", "packer": "Paketleyici"}


static func _robot_key(id: String) -> String:
	for key: String in Automation.ROBOT_IDS:
		if Automation.ROBOT_IDS[key] == id:
			return key
	return ""


func _repair(key: String) -> void:
	match Automation.repair(state, key):
		"ok": message.emit("Robot bakımı yapıldı")
		"money": message.emit("Bakım için para yetmiyor")
		"busy": message.emit("Teknisyen bu robotu zaten onarıyor")
	refresh()


func _buy(id: String) -> void:
	var r := Automation.buy(state, id)
	if r == "ok":
		message.emit("%s alındı" % Automation.info(state.data, id)["name"])
		bought.emit(id)
	elif r == "place":
		message.emit("Şarj istasyonu için bekleme alanı yanında yer yok")
	refresh()


func refresh() -> void:
	if not visible:
		return
	_status.text = "%d / %d alındı" % [state.automation.size(), _rows.size()]
	var max_level := state.data.bal_int("packing_upgrade_max")
	_upgrade_summary.text = "Paketleme yükseltmesi %d/%d · %d dk · el arabası %d adet" % [
		state.packing_upgrade_level, max_level, state.packing_minutes(), state.cart_capacity()]
	_upgrade_button.disabled = state.packing_upgrade_level >= max_level or state.money < state.packing_upgrade_price()
	_upgrade_button.text = "En yüksek seviye" if state.packing_upgrade_level >= max_level else "Yükselt · ₺%s" % TopBar._thousands(state.packing_upgrade_price())
	for id: String in _rows:
		var r := _rows[id]
		var why := Automation.can_buy(state, id)
		var btn: Button = r["button"]
		var price := TopBar._thousands(int(r["price"]))
		match why:
			"owned":
				UiStyle.set_pill(r["pill"], "✓ ÇALIŞIYOR", "ok")
				btn.visible = false
			"order":
				UiStyle.set_pill(r["pill"], "KİLİTLİ", "muted")
				btn.visible = true
				btn.disabled = true
				var ids := Automation.order_list(state.data)
				var previous_id := ids[ids.find(id) - 1]
				var previous_name := str(Automation.info(state.data, previous_id).get("name", "önceki adım"))
				btn.text = "Önce %s al · %s ₺" % [previous_name, price]
			"level":
				UiStyle.set_pill(r["pill"], "SEVİYE %d" % int(Automation.info(state.data, id).get("level", 1)), "muted")
				btn.visible = true
				btn.disabled = true
				btn.text = "Seviye %d'de açılır · %s ₺" % [int(Automation.info(state.data, id).get("level", 1)), price]
			"money":
				UiStyle.set_pill(r["pill"], "SIRADAKİ", "warn")
				btn.visible = true
				btn.disabled = true
				btn.text = "Para yetmiyor · %s ₺" % price
			_:
				UiStyle.set_pill(r["pill"], "SIRADAKİ", "warn")
				btn.visible = true
				btn.disabled = false
				btn.text = "Satın al · %s ₺" % price
		(r["work"] as Label).text = _work_text(id) if why == "owned" else ""
		var key := _robot_key(id)
		if key != "":
			_refresh_health(r, key, why == "owned")


## Robot kartı: durum yüzdesi, yavaşlama/arıza açıklaması ve parayla bakım düğmesi.
func _refresh_health(r: Dictionary, key: String, owned: bool) -> void:
	var health: Label = r["health"]
	var repair: Button = r["repair"]
	health.get_parent().visible = owned
	if not owned:
		return
	var c := Automation.condition(state, key)
	var pct := roundi(c * 100.0)
	var slow := Automation.slowdown(state, key)
	if Automation.under_repair(state, key):
		health.text = "Durum %%%d · teknisyen onarıyor" % pct
		health.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
		UiStyle.set_pill(r["pill"], "BAKIMDA", "info")
	elif Automation.is_broken(state, key):
		health.text = "ARIZALI — çalışmıyor. Bakım yap ya da bir çalışanı teknisyen yap."
		health.add_theme_color_override("font_color", UiStyle.BAD)
		UiStyle.set_pill(r["pill"], "ARIZALI", "bad")
	else:
		health.text = "Durum %%%d%s" % [pct, " · işler %%%d yavaş" % roundi((slow - 1.0) * 100.0) if slow > 1.0 else ""]
		health.add_theme_color_override("font_color", UiStyle.WARN if slow > 1.0 else UiStyle.TEXT_DIM)
		if slow > 1.0:
			UiStyle.set_pill(r["pill"], "YIPRANDI", "warn")
	var cost := Automation.repair_cost(state, key)
	var why := Automation.can_repair(state, key)
	repair.text = "Bakım · %s ₺" % TopBar._thousands(cost) if cost > 0 else "Bakım gerekmiyor"
	repair.disabled = why != "ok"
	repair.tooltip_text = "Robot her işte biraz yıpranır; %%%d'nin altında yavaşlar, %%0'da durur." % roundi(
		state.data.bal_float("robot_slow_below") * 100.0) + (" Kasa yetmiyor." if why == "money" else "")


func _work_text(id: String) -> String:
	var key := _robot_key(id)
	if id == Automation.CHARGER:
		var parts: PackedStringArray = []
		for k: String in Automation.ROBOT_KEYS:
			if Automation.ROBOT_IDS[k] in state.automation:
				parts.append("%s %%%d" % [ROBOT_SHORT[k], roundi(float(state.robot_energy[k]))])
		return "Enerji: " + " · ".join(parts)
	elif key == "":
		return "Paketleme masasında hazır"
	var j: Dictionary = state.robots[key]
	if j.is_empty():
		return "Boşta — iş bekliyor"
	var pct := int(Automation.progress(state, key) * 100.0)
	match str(j["type"]):
		"pick":
			var o: Order = state.orders.get(int(j["order"]))
			var batch: Array = j.get("orders", [int(j["order"])])
			var extra := " +%d" % (batch.size() - 1) if batch.size() > 1 else ""
			return "Topluyor: %s%s · %%%d" % [o.display_code() if o != null else "?", extra, pct]
		"pack":
			var o: Order = state.orders.get(int(j["order"]))
			return "Paketliyor: %s · %%%d" % [o.display_code() if o != null else "?", pct]
		"putaway":
			return "Koli rafa diziliyor · %%%d" % pct
	return ""


func _buy_packing_upgrade() -> void:
	match state.buy_packing_upgrade():
		"ok": message.emit("Paketleme süresi kısaldı, el arabası kapasitesi arttı")
		"money": message.emit("Paketleme yükseltmesi için para yetmiyor")
		"max": message.emit("Paketleme yükseltmesi en yüksek seviyede")
	refresh()

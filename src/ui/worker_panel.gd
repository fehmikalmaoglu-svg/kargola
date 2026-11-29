## Çalışanlar sekmesi (Depo yönetimi penceresinde). Solda işe alım: adaylar hız, taşıma,
## paketleme ve maaşlarıyla. Sağda çalışan kartları: o anki iş, görev başına ustalık çubuğu
## ve öncelik, çalışma alanı, işten çıkarma.
class_name WorkerPanel
extends PanelContainer

signal message(text: String)

const AVATAR_TONES: Array[String] = ["info", "ok", "warn", "muted"]

var state: GameState
var _hire_info: Label
var _candidates_box: VBoxContainer
var _workers_box: VBoxContainer
var _payroll: Label
var _empty: Label
var _rows: Dictionary[int, Dictionary] = {}
var _candidate_sig := ""


func _init(game_state: GameState) -> void:
	state = game_state
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	visible = false
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	add_child(cols)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 7)
	cols.add_child(left)
	var lh := HBoxContainer.new()
	var lt := UiStyle.title("İşe alım", 16)
	lt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lh.add_child(lt)
	_hire_info = UiStyle.label("", 12, UiStyle.TEXT_DIM, true)
	lh.add_child(_hire_info)
	left.add_child(lh)
	_candidates_box = VBoxContainer.new()
	_candidates_box.add_theme_constant_override("separation", 7)
	left.add_child(_candidates_box)
	var grow := Control.new()
	grow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(grow)
	_payroll = UiStyle.label("", 13, UiStyle.TEXT_DIM, true)
	_payroll.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var pay_box := PanelContainer.new()
	pay_box.add_theme_stylebox_override("panel", UiStyle.panel(UiStyle.BG_SOFT, 10, 10))
	pay_box.add_child(_payroll)
	left.add_child(pay_box)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 7)
	cols.add_child(right)
	right.add_child(UiStyle.title("Çalışanlar", 16))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(scroll)
	var wv := VBoxContainer.new()
	wv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wv.add_theme_constant_override("separation", 7)
	scroll.add_child(wv)
	_empty = UiStyle.label("Henüz çalışan yok. Soldan bir aday işe al; çalışanlar siparişleri toplar, paketler ve kolileri rafa dizer.", 13, UiStyle.TEXT_DIM, true)
	_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	wv.add_child(_empty)
	_workers_box = VBoxContainer.new()
	_workers_box.add_theme_constant_override("separation", 7)
	wv.add_child(_workers_box)


static func _stats_text(walk: float, cap: int, pack: float) -> String:
	return ("Hız %.1f · Taşıma %d · Paketleme %.2fx" % [walk, cap, pack]).replace(".", ",")


static func _avatar(name: String, index: int) -> Label:
	var a := UiStyle.pill(name.substr(0, 1), AVATAR_TONES[index % AVATAR_TONES.size()], 15, 19)
	a.custom_minimum_size = Vector2(38, 38)
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	a.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return a


func refresh() -> void:
	if not visible:
		return
	var maxw := state.data.bal_int("max_workers")
	_hire_info.text = "%d/%d çalışan · adaylar her gün yenilenir" % [state.workers.size(), maxw]
	var sig := str(state.candidates) + str(state.can_hire())
	if sig != _candidate_sig:
		_candidate_sig = sig
		_rebuild_candidates()
	_payroll.text = "Günlük maaş toplamı %d ₺ · kira %d ₺ · gün sonunda ödenir" % [state.total_salaries(), state.data.bal_int("rent_per_day")]
	_empty.visible = state.workers.is_empty()
	var alive: Dictionary[int, bool] = {}
	for w in state.workers:
		alive[w.id] = true
		if not _rows.has(w.id):
			_rows[w.id] = _make_worker_row(w)
		_fill_worker_row(_rows[w.id], w)
	for id: int in _rows.keys():
		if not alive.has(id):
			(_rows[id]["root"] as Node).queue_free()
			_rows.erase(id)


func _rebuild_candidates() -> void:
	for c in _candidates_box.get_children():
		c.queue_free()
	if not state.can_hire():
		_candidates_box.add_child(UiStyle.label("İşe alım kapalı: en fazla %d çalışan." % state.data.bal_int("max_workers"), 13, UiStyle.WARN, true))
		return
	if state.candidates.is_empty():
		_candidates_box.add_child(UiStyle.label("Bugün başka aday yok.", 13, UiStyle.TEXT_DIM, true))
		return
	for i in state.candidates.size():
		var c := state.candidates[i]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UiStyle.card(11, 10))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)
		row.add_child(_avatar(c["name"], i))
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 0)
		col.add_child(UiStyle.label(c["name"], 15, UiStyle.TEXT, true))
		col.add_child(UiStyle.label(_stats_text(c["walk_speed"], c["capacity"], c["pack_skill"]), 12, UiStyle.TEXT_DIM, true))
		row.add_child(col)
		var sal := UiStyle.label("%d ₺/gün" % c["salary"], 13, UiStyle.TEXT, true)
		sal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(sal)
		var b := UiStyle.button("İşe al", 13, "primary")
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(_on_hire.bind(i))
		row.add_child(b)
		_candidates_box.add_child(card)


func _make_worker_row(w: Worker) -> Dictionary:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiStyle.card(11, 10))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	card.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	var dot := ColorRect.new()
	dot.custom_minimum_size = Vector2(12, 12)
	dot.color = WorkerColors.of(w.id)
	head.add_child(TopBar._center(dot))
	var title := UiStyle.label(w.name, 15, UiStyle.TEXT, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var status := UiStyle.pill("", "ok", 12, 6)
	head.add_child(status)
	v.add_child(head)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 3)
	v.add_child(grid)
	var mastery: Dictionary[String, Label] = {}
	var bars: Dictionary[String, ProgressBar] = {}
	var prio: Dictionary[String, OptionButton] = {}
	for t in Worker.TASKS:
		var m := UiStyle.label("", 12, UiStyle.TEXT, true)
		m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(m)
		mastery[t] = m
	for t in Worker.TASKS:
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 5)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(bar)
		bars[t] = bar
	for t in Worker.TASKS:
		var opt := OptionButton.new()
		opt.focus_mode = Control.FOCUS_NONE
		opt.add_theme_font_size_override("font_size", 12)
		opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for n in Worker.PRIORITY_NAMES:
			opt.add_item(n)
		opt.item_selected.connect(_on_priority.bind(w.id, t))
		grid.add_child(opt)
		prio[t] = opt
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	foot.add_child(UiStyle.label("Alan", 12, UiStyle.TEXT_DIM, true))
	var area := OptionButton.new()
	area.focus_mode = Control.FOCUS_NONE
	area.add_theme_font_size_override("font_size", 12)
	area.item_selected.connect(_on_area.bind(w.id))
	foot.add_child(area)
	var stats := UiStyle.label("", 12, UiStyle.TEXT_DIM, true)
	stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(stats)
	var fire := UiStyle.button("İşten çıkar", 12, "danger")
	fire.pressed.connect(_on_fire.bind(w.id))
	foot.add_child(fire)
	v.add_child(foot)
	_workers_box.add_child(card)
	return {"root": card, "status": status, "stats": stats, "mastery": mastery, "bars": bars, "prio": prio, "area": area, "zones": []}


func _fill_worker_row(r: Dictionary, w: Worker) -> void:
	UiStyle.set_pill(r["status"], w.status_text, "bad" if w.blocked else ("muted" if w.job.is_empty() else "ok"), 6)
	(r["stats"] as Label).text = "%d ₺/gün" % w.salary(state.data)
	(r["stats"] as Label).tooltip_text = _stats_text(w.walk_speed, w.capacity, w.pack_skill)
	(r["stats"] as Label).mouse_filter = Control.MOUSE_FILTER_PASS
	var mastery: Dictionary = r["mastery"]
	var bars: Dictionary = r["bars"]
	var prio: Dictionary = r["prio"]
	var th := state.data.mastery_thresholds()
	for t in Worker.TASKS:
		var nxt := w.next_threshold(t, state.data)
		var lv := w.level(t, state.data)
		(mastery[t] as Label).text = "%s  Sv %d" % [Worker.TASK_NAMES[t], lv]
		var bar: ProgressBar = bars[t]
		var lo: int = 0 if lv <= 1 else th[lv - 2]
		bar.min_value = lo
		bar.max_value = nxt if nxt > 0 else lo + 1
		bar.value = w.done[t] if nxt > 0 else bar.max_value
		bar.tooltip_text = "%d/%d iş" % [w.done[t], nxt] if nxt > 0 else "usta"
		var opt: OptionButton = prio[t]
		if not opt.get_popup().visible:
			opt.select(w.priorities[t])
	var zones: Array = [""]
	for z: Dictionary in state.grid.zones:
		if z["unlocked"]:
			zones.append(z["id"])
	var area: OptionButton = r["area"]
	if zones != r["zones"]:
		r["zones"] = zones
		area.clear()
		for z: String in zones:
			area.add_item("Tüm depo" if z == "" else _zone_name(z))
	if not area.get_popup().visible:
		area.select(maxi(0, zones.find(w.area)))


func _zone_name(id: String) -> String:
	if state.data.zones.has(id):
		return str(state.data.zones[id]["name"])
	return "Başlangıç alanı" if id == "start" else id


func _on_hire(index: int) -> void:
	var w := state.hire(index)
	if w != null:
		message.emit("%s işe alındı (%d ₺/gün)" % [w.name, w.salary(state.data)])
	refresh()


func _on_fire(worker_id: int) -> void:
	var w := state.worker_by_id(worker_id)
	if w != null and state.fire(worker_id):
		message.emit("%s işten çıkarıldı" % w.name)
	refresh()


func _on_priority(index: int, worker_id: int, task: String) -> void:
	var w := state.worker_by_id(worker_id)
	if w != null:
		w.priorities[task] = index


func _on_area(index: int, worker_id: int) -> void:
	var w := state.worker_by_id(worker_id)
	var r: Dictionary = _rows.get(worker_id, {})
	if w != null and not r.is_empty():
		w.area = r["zones"][index]

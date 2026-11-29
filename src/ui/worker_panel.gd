## Çalışan paneli (solda, üst bardaki "Çalışanlar" düğmesiyle açılır).
## İşe alım: adaylar hız, taşıma, paketleme ve maaşlarıyla. Çalışan kartı: o anki iş,
## görev türü başına öncelik, çalışma alanı ve her görevdeki ustalık seviyesi.
class_name WorkerPanel
extends PanelContainer

signal message(text: String)

var state: GameState
var _hire_title: Label
var _candidates_box: VBoxContainer
var _workers_box: VBoxContainer
var _payroll: Label
var _rows: Dictionary[int, Dictionary] = {}
var _candidate_sig := ""


func _init(game_state: GameState) -> void:
	state = game_state
	add_theme_stylebox_override("panel", UiStyle.panel(UiStyle.BG, 6, 10))
	custom_minimum_size = Vector2(400, 0)
	visible = false
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	scroll.add_child(v)
	_hire_title = UiStyle.label("", 18, UiStyle.ACCENT)
	v.add_child(_hire_title)
	v.add_child(UiStyle.label("Adaylar her gün yenilenir. Maaş gün sonunda ödenir.", 13, UiStyle.TEXT_DIM))
	_candidates_box = VBoxContainer.new()
	_candidates_box.add_theme_constant_override("separation", 4)
	v.add_child(_candidates_box)
	v.add_child(HSeparator.new())
	v.add_child(UiStyle.label("Çalışanlar", 18, UiStyle.ACCENT))
	_payroll = UiStyle.label("", 13, UiStyle.TEXT_DIM)
	v.add_child(_payroll)
	_workers_box = VBoxContainer.new()
	_workers_box.add_theme_constant_override("separation", 6)
	v.add_child(_workers_box)


static func _stats_text(walk: float, cap: int, pack: float, salary: int) -> String:
	return "Hız %.1f · Taşıma %d · Paketleme %.2fx · ₺%d/gün" % [walk, cap, pack, salary]


func refresh() -> void:
	if not visible:
		return
	var maxw := state.data.bal_int("max_workers")
	_hire_title.text = "İşe alım (%d/%d)" % [state.workers.size(), maxw]
	var sig := str(state.candidates) + str(state.can_hire())
	if sig != _candidate_sig:
		_candidate_sig = sig
		_rebuild_candidates()
	_payroll.text = "Günlük maaş toplamı: ₺%d · kira ₺%d" % [state.total_salaries(), state.data.bal_int("rent_per_day")]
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
		_candidates_box.add_child(UiStyle.label("İşe alım kapalı: en fazla %d çalışan." % state.data.bal_int("max_workers"), 14, UiStyle.WARN))
		return
	if state.candidates.is_empty():
		_candidates_box.add_child(UiStyle.label("Bugün başka aday yok.", 14, UiStyle.TEXT_DIM))
		return
	for i in state.candidates.size():
		var c := state.candidates[i]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UiStyle.panel(UiStyle.BG_ROW, 5, 7))
		var row := HBoxContainer.new()
		card.add_child(row)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(UiStyle.label(c["name"], 15))
		var st := UiStyle.label(_stats_text(c["walk_speed"], c["capacity"], c["pack_skill"], c["salary"]), 13, UiStyle.TEXT_DIM)
		st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(st)
		row.add_child(col)
		var b := UiStyle.button("İşe al", 14)
		b.pressed.connect(_on_hire.bind(i))
		row.add_child(b)
		_candidates_box.add_child(card)


func _make_worker_row(w: Worker) -> Dictionary:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiStyle.panel(UiStyle.BG_ROW, 5, 8))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	card.add_child(v)
	var head := HBoxContainer.new()
	var title := UiStyle.label(w.name, 16, UiStyle.ACCENT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var fire := UiStyle.button("İşten çıkar", 12)
	fire.pressed.connect(_on_fire.bind(w.id))
	head.add_child(fire)
	v.add_child(head)
	var status := UiStyle.label("", 14)
	v.add_child(status)
	var stats := UiStyle.label("", 13, UiStyle.TEXT_DIM)
	stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(stats)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	v.add_child(grid)
	var mastery: Dictionary[String, Label] = {}
	var prio: Dictionary[String, OptionButton] = {}
	for t in Worker.TASKS:
		grid.add_child(UiStyle.label(Worker.TASK_NAMES[t], 14))
		var m := UiStyle.label("", 13, UiStyle.TEXT_DIM)
		m.custom_minimum_size = Vector2(110, 0)
		grid.add_child(m)
		mastery[t] = m
		var opt := OptionButton.new()
		opt.focus_mode = Control.FOCUS_NONE
		for n in Worker.PRIORITY_NAMES:
			opt.add_item(n)
		opt.item_selected.connect(_on_priority.bind(w.id, t))
		grid.add_child(opt)
		prio[t] = opt
	var area_row := HBoxContainer.new()
	area_row.add_child(UiStyle.label("Çalışma alanı", 14))
	var area := OptionButton.new()
	area.focus_mode = Control.FOCUS_NONE
	area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	area.item_selected.connect(_on_area.bind(w.id))
	area_row.add_child(area)
	v.add_child(area_row)
	_workers_box.add_child(card)
	return {"root": card, "status": status, "stats": stats, "mastery": mastery, "prio": prio, "area": area, "zones": []}


func _fill_worker_row(r: Dictionary, w: Worker) -> void:
	var status: Label = r["status"]
	status.text = w.status_text
	status.add_theme_color_override("font_color", UiStyle.BAD if w.blocked else Color.WHITE)
	(r["stats"] as Label).text = _stats_text(w.walk_speed, w.capacity, w.pack_skill, w.salary(state.data))
	var mastery: Dictionary = r["mastery"]
	var prio: Dictionary = r["prio"]
	for t in Worker.TASKS:
		var nxt := w.next_threshold(t, state.data)
		var lv := w.level(t, state.data)
		(mastery[t] as Label).text = "Sv %d (%s)" % [lv, "%d/%d" % [w.done[t], nxt] if nxt > 0 else "usta"]
		var opt: OptionButton = prio[t]
		if not opt.get_popup().visible:
			opt.select(w.priorities[t])
	# Alan seçenekleri: tüm depo + açık bölgeler
	var zones: Array = ["" ]
	for z: Dictionary in state.grid.zones:
		if z["unlocked"]:
			zones.append(z["id"])
	var area: OptionButton = r["area"]
	if zones != r["zones"]:
		r["zones"] = zones
		area.clear()
		for z: String in zones:
			area.add_item("Tüm depo" if z == "" else "Bölge: %s" % z)
	if not area.get_popup().visible:
		area.select(maxi(0, zones.find(w.area)))


func _on_hire(index: int) -> void:
	var w := state.hire(index)
	if w != null:
		message.emit("%s işe alındı (₺%d/gün)" % [w.name, w.salary(state.data)])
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

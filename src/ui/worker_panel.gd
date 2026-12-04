## Çalışan adayları, işe alım ve görev dağıtımı.
class_name WorkerPanel
extends PanelContainer

signal message(text: String)

var state: GameState
var _candidate_list: VBoxContainer
var _worker_list: VBoxContainer
var _work_labels: Dictionary[int, Label] = {}
var _dismiss_buttons: Dictionary[int, Button] = {}
var _signature := ""


func _init(game_state: GameState) -> void:
	state = game_state
	visible = false
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	add_child(root)
	root.add_child(UiStyle.title("Çalışanlar", 16))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	scroll.add_child(body)
	body.add_child(UiStyle.caption("İŞE ALMA ADAYLARI"))
	_candidate_list = VBoxContainer.new()
	_candidate_list.add_theme_constant_override("separation", 8)
	body.add_child(_candidate_list)
	body.add_child(UiStyle.caption("ÇALIŞANLAR · GÖREV VE MAAŞ"))
	_worker_list = VBoxContainer.new()
	_worker_list.add_theme_constant_override("separation", 8)
	body.add_child(_worker_list)
	refresh()


func refresh() -> void:
	var signature := "%d/%d" % [state.worker_candidates.size(), state.workers.size()]
	for c: Dictionary in state.worker_candidates:
		signature += ":%s:%d:%d" % [str(c["name"]), int(c["picker_skill"]), int(c["packer_skill"])]
	for w: Dictionary in state.workers:
		signature += ":%d:%s:%d" % [int(w["id"]), str(w.get("role", "idle")), int(w.get("mastery", 0))]
	if signature != _signature:
		_signature = signature
		_rebuild()
	for worker_id: int in _work_labels:
		var job: Dictionary = state.worker_jobs.get(worker_id, {})
		_dismiss_buttons[worker_id].disabled = not job.is_empty()
		if job.is_empty():
			_work_labels[worker_id].text = "Boşta"
		else:
			var pct := int((1.0 - float(job["left"]) / maxf(1.0, float(job["total"]))) * 100.0)
			var task := "Topluyor" if job["type"] == WorkerSystem.PICKER else ("Robot onarıyor" if job["type"] == WorkerSystem.TECHNICIAN else "Paketliyor")
			_work_labels[worker_id].text = "%s · %%%d" % [task, pct]


func _rebuild() -> void:
	for child in _candidate_list.get_children():
		_candidate_list.remove_child(child)
		child.queue_free()
	for child in _worker_list.get_children():
		_worker_list.remove_child(child)
		child.queue_free()
	_work_labels.clear()
	_dismiss_buttons.clear()
	for i in state.worker_candidates.size():
		var candidate: Dictionary = state.worker_candidates[i]
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UiStyle.card(10, 10))
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 6)
		row.add_child(box)
		box.add_child(UiStyle.title(str(candidate["name"]), 14))
		box.add_child(UiStyle.label("Toplama %d / 3 · Paketleme %d / 3 · Günlük maaş %s ₺" % [
			int(candidate["picker_skill"]), int(candidate["packer_skill"]), TopBar._thousands(int(candidate["salary"]))], 12, UiStyle.TEXT_DIM, true))
		var buttons := HBoxContainer.new()
		for role: String in [WorkerSystem.PICKER, WorkerSystem.PACKER]:
			var role_name := "Toplayıcı" if role == WorkerSystem.PICKER else "Paketleyici"
			var hire := UiStyle.button("%s işe al · %s ₺" % [role_name, TopBar._thousands(int(candidate["hire_cost"]))], 12, "primary")
			hire.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hire.pressed.connect(_hire.bind(i, role))
			buttons.add_child(hire)
		box.add_child(buttons)
		_candidate_list.add_child(row)
	if state.worker_candidates.is_empty():
		_candidate_list.add_child(UiStyle.label("Şu an aday yok; yeni adaylar ertesi gün gelir.", 12, UiStyle.TEXT_DIM))
	for worker: Dictionary in state.workers:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var info := UiStyle.label("%s · ustalık %d/4 · %s ₺/gün" % [str(worker["name"]), int(worker.get("mastery", 0)), TopBar._thousands(int(worker["salary"]))], 12, UiStyle.TEXT, true)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var role := OptionButton.new()
		role.add_item("Boşta", 0)
		role.add_item("Toplayıcı", 1)
		role.add_item("Paketleyici", 2)
		role.add_item("Teknisyen", 3)
		role.selected = maxi(0, WorkerSystem.ROLES.find(str(worker.get("role", "idle"))))
		role.tooltip_text = "Teknisyen yıpranan robotları parasız onarır (%%%d altına düşünce)." % roundi(state.data.bal_float("technician_repair_below") * 100.0)
		var worker_id := int(worker["id"])
		role.item_selected.connect(func(index: int) -> void: _assign(worker_id, WorkerSystem.ROLES[index]))
		row.add_child(role)
		var job: Dictionary = state.worker_jobs.get(worker_id, {})
		var workload := UiStyle.label("Boşta", 11, UiStyle.TEXT_DIM)
		_work_labels[worker_id] = workload
		row.add_child(workload)
		var dismiss := UiStyle.button("İşten çıkar", 11, "secondary")
		dismiss.disabled = not job.is_empty()
		_dismiss_buttons[worker_id] = dismiss
		dismiss.pressed.connect(_dismiss.bind(worker_id))
		row.add_child(dismiss)
		_worker_list.add_child(row)
	if state.workers.is_empty():
		_worker_list.add_child(UiStyle.label("Henüz çalışan alınmadı.", 12, UiStyle.TEXT_DIM))


func _hire(candidate_index: int, role: String) -> void:
	var result := WorkerSystem.hire(state, candidate_index, role)
	match result:
		"ok": message.emit("Çalışan işe alındı")
		"money": message.emit("İşe alım bedeli için para yetmiyor")
		"limit": message.emit("Çalışan sınırına ulaştın")
		_: message.emit("Aday artık işe alınamıyor")
	refresh()


func _assign(worker_id: int, role: String) -> void:
	if not WorkerSystem.set_role(state, worker_id, role):
		message.emit("Çalışan işini bitirince görevini değiştirebilirsin")
		_signature = ""
	refresh()


func _dismiss(worker_id: int) -> void:
	if WorkerSystem.dismiss(state, worker_id):
		message.emit("Çalışan işten çıkarıldı")
	refresh()

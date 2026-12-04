## Çalışan adayları, işe alım ve görev otomasyonu. Sahne ve arayüzden bağımsızdır.
class_name WorkerSystem
extends RefCounted

const PICKER := "picker"
const PACKER := "packer"
const TECHNICIAN := "technician"   # robot bakımı yapar
const ROLES := ["idle", PICKER, PACKER, TECHNICIAN]


static func make_candidates(gs: GameState) -> void:
	gs.worker_candidates.clear()
	var names: Array[String] = gs.data.worker_names.duplicate()
	for i in gs.data.bal_int("candidate_count"):
		if names.is_empty():
			break
		var name_index := gs.hire_rng.randi_range(0, names.size() - 1)
		var name: String = names.pop_at(name_index)
		var picker_skill := gs.hire_rng.randi_range(1, 3)
		var packer_skill := gs.hire_rng.randi_range(1, 3)
		var skill := maxi(picker_skill, packer_skill)
		var salary := gs.data.bal_int("worker_salary_base") + skill * gs.data.bal_int("worker_salary_per_skill")
		gs.worker_candidates.append({"name": name, "picker_skill": picker_skill,
			"packer_skill": packer_skill, "salary": salary,
			"hire_cost": gs.data.bal_int("worker_hire_cost")})


static func hire(gs: GameState, candidate_index: int, role: String) -> String:
	if role != PICKER and role != PACKER and role != TECHNICIAN:
		return "role"
	if candidate_index < 0 or candidate_index >= gs.worker_candidates.size():
		return "candidate"
	if gs.workers.size() >= gs.data.bal_int("max_workers"):
		return "limit"
	var candidate: Dictionary = gs.worker_candidates[candidate_index]
	var cost := int(candidate["hire_cost"])
	if gs.money < cost:
		return "money"
	gs.money -= cost
	gs.day_stats["investments"] = int(gs.day_stats.get("investments", 0)) + cost
	var worker := candidate.duplicate(true)
	worker["id"] = gs.next_worker_id
	worker["role"] = role
	worker["mastery"] = 0
	worker["jobs_completed"] = 0
	gs.workers.append(worker)
	gs.next_worker_id += 1
	gs.worker_candidates.remove_at(candidate_index)
	gs.events.append({"type": "worker_hired", "worker_id": worker["id"], "role": role})
	return "ok"


static func set_role(gs: GameState, worker_id: int, role: String) -> bool:
	if not role in ROLES:
		return false
	if gs.worker_jobs.has(worker_id):
		return false
	for worker: Dictionary in gs.workers:
		if int(worker["id"]) == worker_id:
			worker["role"] = role
			return true
	return false


static func dismiss(gs: GameState, worker_id: int) -> bool:
	if gs.worker_jobs.has(worker_id):
		return false
	for i in gs.workers.size():
		if int(gs.workers[i]["id"]) == worker_id:
			gs.workers.remove_at(i)
			return true
	return false


static func tick(gs: GameState) -> void:
	for worker: Dictionary in gs.workers:
		var worker_id := int(worker["id"])
		var job: Dictionary = gs.worker_jobs.get(worker_id, {})
		if job.is_empty():
			job = _start_job(gs, worker)
			if job.is_empty():
				continue
		gs.worker_jobs[worker_id] = job
		job["left"] = int(job["left"]) - 1
		if int(job["left"]) <= 0:
			_complete_job(gs, worker_id, job)
		else:
			gs.worker_jobs[worker_id] = job


## Özel (kırılgan/VIP) siparişi ancak ustalığı special_min_mastery'ye ulaşmış çalışan yapar.
static func can_handle_special(gs: GameState, worker: Dictionary) -> bool:
	return int(worker.get("mastery", 0)) >= gs.data.bal_int("special_min_mastery")


static func _start_job(gs: GameState, worker: Dictionary) -> Dictionary:
	var worker_id := int(worker["id"])
	var role := str(worker.get("role", "idle"))
	if role == PICKER:
		var candidates: Array[Order] = []
		for order: Order in gs.orders.values():
			if order.status != Order.Status.NEW or order.picker != 0 or order.packer != 0 or order.is_staged():
				continue
			if order.id == gs.active_order_id or gs.waiting_for_stock(order):
				continue
			if order.is_special() and not can_handle_special(gs, worker):
				continue
			candidates.append(order)
		candidates.sort_custom(func(a: Order, b: Order) -> bool:
			var ap := gs.next_pickup(a.carrier_id)
			var bp := gs.next_pickup(b.carrier_id)
			if ap != bp:
				return (ap if ap >= 0 else 1 << 30) < (bp if bp >= 0 else 1 << 30)
			return a.deadline < b.deadline if a.deadline != b.deadline else a.id < b.id)
		if candidates.is_empty():
			return {}
		var order := candidates[0]
		var cart := {}
		for pid: String in order.items:
			var need: int = order.items[pid] - order.staged.get(pid, 0)
			if need > 0:
				if gs.stock_of(pid) < need:
					return {}
				gs.take_stock(pid, need)
				cart[pid] = need
		order.picker = worker_id
		order.status = Order.Status.PICKING
		var skill := int(worker.get("picker_skill", 1))
		var speed := clampf(1.0 - ((skill - 1) + int(worker.get("mastery", 0))) * gs.data.bal_float("mastery_speed_bonus") - Upgrades.effect(gs, Upgrades.TRAINING), 0.4, 1.0)
		var minutes := maxi(1, roundi(gs.data.bal_int("picker_minutes") * speed))
		minutes += Automation._picker_travel_minutes(gs, cart)
		return {"type": PICKER, "order": order.id, "cart": cart, "left": minutes, "total": minutes}
	if role == PACKER:
		for order: Order in gs.orders.values():
			if order.status != Order.Status.NEW or order.packer != 0 or order.picker != 0 or not order.is_staged():
				continue
			if order.id == gs.active_order_id:
				continue
			if order.is_special() and not can_handle_special(gs, worker):
				continue
			order.packer = worker_id
			order.status = Order.Status.PACKING
			var skill := int(worker.get("packer_skill", 1))
			var speed := clampf(1.0 - ((skill - 1) + int(worker.get("mastery", 0))) * gs.data.bal_float("mastery_speed_bonus") - Upgrades.effect(gs, Upgrades.TRAINING), 0.4, 1.0)
			var minutes := maxi(1, roundi(gs.packing_minutes(order) * speed))
			return {"type": PACKER, "order": order.id, "left": minutes, "total": minutes}
	if role == TECHNICIAN:
		# En yıpranmış (technician_repair_below altındaki), başkasının onarmadığı robotu onarır.
		var best := ""
		for key: String in Automation.ROBOT_IDS:
			if not Automation.ROBOT_IDS[key] in gs.automation or Automation.under_repair(gs, key):
				continue
			var c := Automation.condition(gs, key)
			if c < gs.data.bal_float("technician_repair_below") and (best == "" or c < Automation.condition(gs, best)):
				best = key
		if best == "":
			return {}
		var skill := maxi(int(worker.get("picker_skill", 1)), int(worker.get("packer_skill", 1)))
		var speed := clampf(1.0 - ((skill - 1) + int(worker.get("mastery", 0))) * gs.data.bal_float("mastery_speed_bonus") - Upgrades.effect(gs, Upgrades.TRAINING), 0.4, 1.0)
		var minutes := maxi(1, roundi(gs.data.bal_int("technician_repair_minutes") * speed))
		return {"type": TECHNICIAN, "robot": best, "left": minutes, "total": minutes}
	return {}


static func _complete_job(gs: GameState, worker_id: int, job: Dictionary) -> void:
	gs.worker_jobs.erase(worker_id)
	for worker: Dictionary in gs.workers:
		if int(worker["id"]) == worker_id:
			worker["jobs_completed"] = int(worker.get("jobs_completed", 0)) + 1
			var mastery := 0
			for threshold: int in gs.data.mastery_thresholds():
				if int(worker["jobs_completed"]) >= threshold:
					mastery += 1
			worker["mastery"] = mastery
			var best_skill := maxi(int(worker.get("picker_skill", 1)), int(worker.get("packer_skill", 1)))
			# Usta çalışan daha hızlıdır, maaşı da ustalık başına mastery_salary_bonus kadar artar.
			worker["salary"] = gs.data.bal_int("worker_salary_base") + best_skill * gs.data.bal_int("worker_salary_per_skill") 				+ mastery * gs.data.bal_int("mastery_salary_bonus")
			break
	if str(job.get("type", "")) == TECHNICIAN:
		Automation.repair_by_technician(gs, str(job.get("robot", "")))
		return
	var order: Order = gs.orders.get(int(job.get("order", -1)))
	if order == null:
		return
	if str(job["type"]) == PICKER:
		for pid: String in job["cart"]:
			order.staged[pid] = int(order.staged.get(pid, 0)) + int(job["cart"][pid])
		order.picker = 0
		order.status = Order.Status.NEW
		gs.events.append({"type": "worker_staged", "worker_id": worker_id, "order_id": order.id})
		return
	var packing := Packing.new(gs.data, order)
	packing.select_box(packing.recommended())
	packing.tape()
	packing.print_label()
	order.packer = 0
	gs.put_on_conveyor(packing)

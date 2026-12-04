extends TestCase

var data := GameData.load_default()


func _run_minutes(s: GameState, n: int) -> void:
	for i in n:
		s.clock.minute += 1
		s.tick(s.clock.minute)


func _rich(seed_value: int) -> GameState:
	var s := GameState.new_game(data, seed_value)
	s.money = 20000
	return s


func test_buy_in_order_only() -> bool:
	var s := _rich(1)
	assert_eq(Automation.buy(s, Automation.PICKER), "order", "önce öncekiler")
	var m := s.money
	assert_eq(Automation.buy(s, Automation.TAPE), "ok", "bant makinesi alındı")
	assert_eq(s.money, m - int(Automation.info(data, Automation.TAPE)["price"]), "parası düştü")
	assert_eq(Automation.buy(s, Automation.TAPE), "owned", "ikinci kez alınmaz")
	assert_eq(Automation.buy(s, Automation.LABEL), "ok", "etiket otomatı")
	s.money = 0
	assert_eq(Automation.buy(s, Automation.PICKER), "money", "para yetmiyor")
	return true


func test_charger_purchase_and_paused_job_preservation() -> bool:
	var s := _rich(12)
	for id: String in [Automation.TAPE, Automation.LABEL, Automation.PICKER, Automation.PACKER]:
		assert_eq(Automation.buy(s, id), "ok", "önkoşul alındı: %s" % id)
	assert_eq(Automation.buy(s, Automation.CHARGER), "ok", "şarj istasyonu alınır")
	assert_eq(s.grid.objects_of_kind("charger").size(), 1, "istasyon depoya yerleşir")
	s.robots["picker"] = {"type": "pick", "left": 7, "total": 7}
	s.robot_energy["picker"] = 0.0
	assert_false(Automation._can_work_or_charge(s, "picker"), "boş bataryada iş durur")
	assert_eq(s.robots["picker"]["left"], 7, "şarj sırasında iş korunur")
	assert_eq(s.robot_energy["picker"], 5.0, "istasyon robotu şarj eder")
	return true


func test_tape_and_label_assist_player() -> bool:
	var s := _rich(2)
	_run_minutes(s, 40)
	var o: Order = s.sorted_orders()[0]
	s.select_order(o.id)
	for pid: String in o.items:
		s.player.cart[pid] = o.items[pid]
	var p := s.begin_packing()
	p.select_box(p.recommended())
	assert_false(Automation.assist_packing(s, p), "makine yokken bir şey olmaz")
	assert_eq(p.step, Packing.Step.BOX_SELECTED, "kutu seçili kaldı")
	Automation.buy(s, Automation.TAPE)
	assert_false(Automation.assist_packing(s, p), "bant makinesi banda koymaz")
	assert_eq(p.step, Packing.Step.TAPED, "bantlandı")
	Automation.buy(s, Automation.LABEL)
	assert_true(Automation.assist_packing(s, p), "etiket otomatı etiketledi")
	assert_eq(p.step, Packing.Step.LABELED, "etiketlendi")
	assert_false(s.on_conveyor(o.id), "banda koymak paketleme süresini bekler")
	return true


func test_picker_robot_stages_order() -> bool:
	var s := _rich(3)
	for id in [Automation.TAPE, Automation.LABEL, Automation.PICKER]:
		Automation.buy(s, id)
	var guard := 0
	while (s.robots["picker"] as Dictionary).is_empty() and guard < 300:
		_run_minutes(s, 1)
		guard += 1
	var j: Dictionary = s.robots["picker"]
	assert_eq(j["type"], "pick", "robot bir siparişi topluyor")
	var o: Order = s.orders[int(j["order"])]
	assert_eq(o.picker, Automation.ROBOT, "sipariş robotta")
	assert_false(s.select_order(o.id), "oyuncu robotun siparişini seçemez")
	_run_minutes(s, int(j["total"]))
	assert_true(o.is_staged(), "bekleme alanına bırakıldı")
	assert_eq(o.picker, 0, "robot bıraktı")
	assert_true(s.ready_order() != null, "oyuncu paketleyebilir")
	return true


func test_full_automation_ships_without_player() -> bool:
	var s := _rich(4)
	for id in Automation.order_list(data):
		Automation.buy(s, id)
	_run_minutes(s, 600)
	var shipped := 0
	for o: Order in s.orders.values():
		if o.status == Order.Status.DELIVERED or o.status == Order.Status.AT_RAMP or s.on_conveyor(o.id):
			shipped += 1
	assert_true(shipped >= 5, "robotlar kendi başına gönderdi (%d)" % shipped)
	assert_true(s.day_stats["box_costs"] > 0, "kutu parası ödendi")
	return true


func test_picker_puts_away_cartons_when_idle() -> bool:
	var s := _rich(5)
	for id in [Automation.TAPE, Automation.LABEL, Automation.PICKER]:
		Automation.buy(s, id)
	var sid: int = s.shelves.keys()[0]
	var pid := s.shelves[sid].product_id
	s.shelves[sid].count = 0
	s.receiving.append({"product_id": pid, "units": 5})
	_run_minutes(s, data.bal_int("putaway_minutes") + Automation._putaway_travel_minutes(s, pid) + 1)
	assert_eq(s.receiving_units(pid), 0, "koli mal kabulden alındı")
	assert_true(s.shelves[sid].count >= 5 or s.stock_of(pid) >= 5, "rafa dizildi")
	return true


func test_worker_hiring_assignment_and_save() -> bool:
	var s := _rich(7)
	var candidate: Dictionary = s.worker_candidates[0]
	var money_before := s.money
	assert_eq(WorkerSystem.hire(s, 0, WorkerSystem.PICKER), "ok", "aday işe alındı")
	assert_eq(s.money, money_before - int(candidate["hire_cost"]), "işe alım bedeli düştü")
	assert_eq(s.day_stats["investments"], int(candidate["hire_cost"]), "bedel yatırım sayıldı")
	var worker: Dictionary = s.workers[0]
	assert_eq(worker["role"], WorkerSystem.PICKER, "toplayıcı görevi atandı")
	assert_true(WorkerSystem.set_role(s, int(worker["id"]), WorkerSystem.PACKER), "boş çalışan yeniden atanır")
	var loaded := SaveGame.parse(data, SaveGame.to_json(s, 1))
	assert_true(loaded["ok"], "çalışanlı kayıt yüklenir")
	var restored: GameState = loaded["state"]
	assert_eq(restored.workers, s.workers, "çalışan kaydı korunur")
	assert_eq(restored.worker_candidates, s.worker_candidates, "aday kaydı korunur")
	assert_eq(restored.hire_rng.state, s.hire_rng.state, "aday RNG durumu korunur")
	return true


func test_worker_picker_claims_and_stages_order() -> bool:
	var s := _rich(8)
	assert_eq(WorkerSystem.hire(s, 0, WorkerSystem.PICKER), "ok", "toplayıcı işe alındı")
	var worker_id: int = s.workers[0]["id"]
	var guard := 0
	while not s.worker_jobs.has(worker_id) and guard < 120:
		_run_minutes(s, 1)
		guard += 1
	assert_true(s.worker_jobs.has(worker_id), "çalışan sipariş aldı")
	var job: Dictionary = s.worker_jobs[worker_id]
	var order: Order = s.orders[int(job["order"])]
	assert_eq(order.picker, worker_id, "sipariş çalışana atanır")
	assert_false(s.select_order(order.id), "çalışanın siparişi oyuncuya açılamaz")
	_run_minutes(s, int(job["total"]))
	assert_true(order.is_staged(), "çalışan siparişi bekleme alanına bırakır")
	assert_eq(order.picker, 0, "sipariş sahipliği serbest kalır")
	return true


func test_worker_and_robot_use_order_specific_packing_time() -> bool:
	var s := GameState.new_game(data, 203)
	var order := Order.new()
	order.id = 9203
	order.recipient = "Can D."
	order.city = "Ankara"
	order.carrier_id = "marti"
	order.items = {"earbuds": 4}
	order.staged = {"earbuds": 4}
	s.orders[order.id] = order
	var worker := {"id": 1, "role": WorkerSystem.PACKER, "packer_skill": 1, "mastery": 0}
	var job := WorkerSystem._start_job(s, worker)
	var expected := s.packing_minutes(order)
	assert_eq(job["total"], expected, "çalışan siparişe özgü süre kullanır")
	order.packer = 0
	order.status = Order.Status.NEW
	s.automation.append(Automation.PACKER)
	Automation._tick_packer(s)
	assert_eq(s.robots["packer"]["total"], expected, "robot aynı siparişe özgü süreyi kullanır")
	return true


func test_staging_area_placed() -> bool:
	var s := GameState.new_game(data, 6)
	assert_eq(s.grid.objects_of_kind("staging").size(), 1, "bekleme alanı var")
	assert_true(s.grid.unreachable_objects(s.player.cell).is_empty(), "her şeye yol var")
	var d: Dictionary = JSON.parse_string(SaveGame.to_json(s, 1))
	var objs: Array = d["grid"]["objects"]
	for i in range(objs.size() - 1, -1, -1):
		if objs[i]["kind"] == "staging":
			objs.remove_at(i)
	var r := SaveGame.from_dict(data, d)
	assert_true(r["ok"], "eski kayıt yüklendi")
	assert_eq((r["state"] as GameState).grid.objects_of_kind("staging").size(), 1, "bekleme alanı eklendi")
	return true

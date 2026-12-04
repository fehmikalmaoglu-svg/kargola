extends TestCase
## Robot yıpranması ve bakım: her işte yıpranma, yavaşlama, arıza, parayla bakım, teknisyen.

var data := GameData.load_default()


func _state() -> GameState:
	var s := GameState.new_game(data, 1)
	s.automation = [Automation.TAPE, Automation.LABEL, Automation.PICKER, Automation.PACKER] as Array[String]
	s.money = 50000
	s.receiving.clear()
	return s


func _order(s: GameState, id: int) -> Order:
	var o := Order.new()
	o.id = id
	o.carrier_id = "marti"
	o.items = {"mug": 1}
	o.deadline = s.clock.minute + 300
	s.orders[id] = o
	return o


func test_wear_and_events() -> bool:
	var s := _state()
	var wear := data.bal_float("robot_wear_per_job")
	Automation._wear(s, "picker")
	assert_near(Automation.condition(s, "picker"), 1.0 - wear, 0.0001, "iş başına yıpranma")
	s.robot_condition["picker"] = data.bal_float("robot_slow_below") + wear * 0.5
	s.events.clear()
	Automation._wear(s, "picker")
	assert_eq(str(s.events[0]["type"]), "robot_worn", "yavaşlama eşiğinde uyarı")
	s.robot_condition["picker"] = wear * 0.5
	s.events.clear()
	Automation._wear(s, "picker")
	assert_true(Automation.is_broken(s, "picker"), "sıfırda arıza")
	assert_eq(str(s.events[0]["type"]), "robot_broken", "arıza olayı")
	return true


func test_slowdown_curve() -> bool:
	var s := _state()
	assert_near(Automation.slowdown(s, "packer"), 1.0, 0.0001, "yeni robot tam hız")
	s.robot_condition["packer"] = 0.0
	assert_near(Automation.slowdown(s, "packer"), data.bal_float("robot_max_slowdown"), 0.0001, "sıfırda en yavaş")
	s.robot_condition["packer"] = data.bal_float("robot_slow_below") / 2.0
	assert_near(Automation.slowdown(s, "packer"), (1.0 + data.bal_float("robot_max_slowdown")) / 2.0, 0.0001, "arada doğrusal")
	return true


func test_broken_robot_takes_no_job() -> bool:
	var s := _state()
	_order(s, 1)
	s.robot_condition["picker"] = 0.0
	Automation.tick(s)
	assert_true((s.robots["picker"] as Dictionary).is_empty(), "arızalı robot iş almaz")
	s.robot_condition["picker"] = 1.0
	Automation.tick(s)
	assert_false((s.robots["picker"] as Dictionary).is_empty(), "onarılınca iş alır")
	return true


func test_paid_repair() -> bool:
	var s := _state()
	assert_eq(Automation.can_repair(s, "picker"), "full", "yeni robota bakım gerekmez")
	s.robot_condition["picker"] = 0.2
	var cost := Automation.repair_cost(s, "picker")
	assert_true(cost > 0, "bakım ücretli")
	assert_eq(Automation.repair(s, "picker"), "ok", "bakım yapıldı")
	assert_eq(s.money, 50000 - cost, "kasadan düştü")
	assert_eq(int(s.day_stats["maintenance"]), cost, "gün raporunda bakım gideri")
	assert_near(Automation.condition(s, "picker"), 1.0, 0.0001, "robot yenilendi")
	s.automation = [] as Array[String]
	assert_eq(Automation.can_repair(s, "picker"), "none", "robot yoksa bakım yok")
	return true


func test_technician_repairs_for_free() -> bool:
	var s := _state()
	s.robot_condition["packer"] = 0.4
	s.robot_condition["picker"] = 0.9
	var worker := {"id": 5, "role": WorkerSystem.TECHNICIAN, "picker_skill": 1, "packer_skill": 1, "mastery": 0,
		"salary": 50, "jobs_completed": 0}
	s.workers.append(worker)
	var job := WorkerSystem._start_job(s, worker)
	assert_eq(str(job.get("robot", "")), "packer", "en yıpranmış robotu seçer (eşik altı)")
	s.worker_jobs[5] = job
	assert_true(Automation.under_repair(s, "packer"), "robot onarımda")
	assert_false(Automation._available(s, "packer"), "onarımdaki robot yeni iş almaz")
	var money := s.money
	WorkerSystem._complete_job(s, 5, job)
	assert_near(Automation.condition(s, "packer"), 1.0, 0.0001, "teknisyen onardı")
	assert_eq(s.money, money, "parasız")
	assert_true(WorkerSystem._start_job(s, worker).is_empty(), "eşik üstündeki robota dokunmaz")
	return true


func test_condition_and_technician_job_survive_save() -> bool:
	var s := _state()
	s.robot_condition["picker"] = 0.3
	s.workers.append({"id": 5, "name": "Ali", "role": WorkerSystem.TECHNICIAN, "picker_skill": 1, "packer_skill": 1,
		"mastery": 0, "salary": 50, "jobs_completed": 0, "hire_cost": 300})
	s.next_worker_id = 6
	s.worker_jobs[5] = {"type": WorkerSystem.TECHNICIAN, "robot": "picker", "left": 10, "total": 45}
	var r := SaveGame.from_dict(data, JSON.parse_string(SaveGame.to_json(s, 1)))
	assert_true(r["ok"], "kayıt açılır")
	if r["ok"]:
		var l: GameState = r["state"]
		assert_near(Automation.condition(l, "picker"), 0.3, 0.0001, "durum korunur")
		assert_eq(str(l.worker_jobs.get(5, {}).get("type", "")), WorkerSystem.TECHNICIAN, "teknisyen işi korunur")
	var d: Dictionary = JSON.parse_string(SaveGame.to_json(s, 1))
	d.erase("robot_condition")
	var r2 := SaveGame.from_dict(data, d)
	assert_true(r2["ok"], "eski kayıt açılır")
	if r2["ok"]:
		assert_near(Automation.condition(r2["state"], "picker"), 1.0, 0.0001, "eski kayıtta robot yeni")
	return true

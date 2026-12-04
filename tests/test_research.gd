extends TestCase
## Ar-Ge ağacı: kilitler, başlatma, gün sayımı, etkiler ve kayıt.

var data := GameData.load_default()


func _state(level: int) -> GameState:
	var s := GameState.new_game(data, 3)
	s.level = level
	s.money = 200000
	return s


func test_locks_level_prerequisite_and_one_at_a_time() -> bool:
	var s := _state(5)
	assert_false(Research.is_unlocked(s), "seviye 5'te kapalı")
	assert_eq(Research.can_start(s, "durable_parts"), "level", "seviye yetmez")
	s.level = 7
	assert_eq(Research.can_start(s, "predictive_maint"), "locked", "önkoşul bitmedi")
	assert_eq(Research.can_start(s, "durable_parts"), "ok", "ilk düğüm açık")
	assert_eq(Research.start(s, "durable_parts"), "ok", "başladı")
	assert_eq(Research.can_start(s, "ergonomic"), "busy", "aynı anda tek araştırma")
	assert_eq(Research.can_start(s, "durable_parts"), "active", "sürüyor")
	assert_eq(Research.can_start(s, "nope"), "unknown", "bilinmeyen")
	s.money = 0
	s.research_active = ""
	assert_eq(Research.can_start(s, "ergonomic"), "money", "para yetmez")
	return true


func test_start_charges_and_finishes_after_days() -> bool:
	var s := _state(6)
	var node := Research.info(data, "ergonomic")
	var before := s.packing_minutes()
	assert_eq(Research.start(s, "ergonomic"), "ok", "başladı")
	assert_eq(s.money, 200000 - int(node["price"]), "bedel başta ödenir")
	assert_eq(int(s.day_stats["investments"]), int(node["price"]), "yatırım olarak sayılır")
	for i in int(node["days"]) - 1:
		Research.on_day_start(s)
	assert_false(Research.is_done(s, "ergonomic"), "süre dolmadı")
	Research.on_day_start(s)
	assert_true(Research.is_done(s, "ergonomic"), "bitti")
	assert_eq(s.research_active, "", "yürüyen kalmadı")
	assert_true(s.events.any(func(e: Dictionary) -> bool: return e["type"] == "research_done"), "olay yayınlandı")
	assert_true(s.packing_minutes() <= before, "paketleme kısalır ya da aynı kalır")
	assert_eq(Research.start(s, "ergonomic"), "done", "ikinci kez yapılmaz")
	return true


func test_new_day_advances_research() -> bool:
	var s := _state(6)
	Research.start(s, "care_pack")
	var days := int(Research.info(data, "care_pack")["days"])
	for i in days:
		while not s.clock.day_over:
			s.step(30.0)
		s.start_next_day()
	assert_true(Research.is_done(s, "care_pack"), "gün geçişinde bitti")
	return true


func test_effects() -> bool:
	var s := _state(10)
	var rent := s.rent_today()
	var repair_before := 0
	s.automation = [Automation.TAPE, Automation.LABEL, Automation.PICKER] as Array[String]
	s.robot_condition["picker"] = 0.2
	repair_before = Automation.repair_cost(s, "picker")
	s.research_done = ["durable_parts", "predictive_maint", "lean_depot", "support"] as Array[String]
	assert_eq(s.rent_today(), roundi(rent * 0.8), "yalın depo kirayı %20 düşürür")
	assert_true(Automation.repair_cost(s, "picker") < repair_before, "öngörücü bakım ucuzlatır")
	assert_near(Research.factor(s, "robot_wear"), 0.6, 0.001, "yıpranma çarpanı")
	s.robot_condition["picker"] = 1.0
	Automation._wear(s, "picker")
	assert_near(s.robot_condition["picker"], 1.0 - data.bal_float("robot_wear_per_job") * 0.6, 0.0001, "daha az yıpranır")
	assert_near(Research.effect(s, "payout"), 0.0, 0.0001, "premium yokken etki yok")
	return true


func test_salary_reduced_at_day_close() -> bool:
	var s := _state(9)
	s.workers = [{"id": 1, "name": "A", "salary": 200, "role": "idle"}, {"id": 2, "name": "B", "salary": 100, "role": "idle"}] as Array[Dictionary]
	s.research_done = ["academy"] as Array[String]
	s._close_day()
	assert_eq(int(s.day_stats["salaries"]), roundi(300 * 0.85), "akademi maaşı düşürür")
	return true


func test_survives_save_and_old_save() -> bool:
	var s := _state(8)
	s.research_done = ["durable_parts", "ergonomic"] as Array[String]
	s.research_active = "lean_depot"
	s.research_days_left = 2
	var r := SaveGame.from_dict(data, JSON.parse_string(SaveGame.to_json(s, 1)))
	assert_true(r["ok"], "kayıt açılır")
	if r["ok"]:
		var l: GameState = r["state"]
		assert_eq(l.research_done, ["durable_parts", "ergonomic"] as Array[String], "bitenler korunur")
		assert_eq(l.research_active, "lean_depot", "yürüyen korunur")
		assert_eq(l.research_days_left, 2, "kalan gün korunur")
	var d: Dictionary = JSON.parse_string(SaveGame.to_json(s, 1))
	d.erase("research_done")
	d.erase("research_active")
	d.erase("research_days_left")
	var r2 := SaveGame.from_dict(data, d)
	assert_true(r2["ok"] and r2["state"].research_done.is_empty() and r2["state"].research_active == "", "eski kayıtta Ar-Ge yok")
	d["research_done"] = ["yok", "ergonomic", "ergonomic"]
	d["research_active"] = "ergonomic"
	d["research_days_left"] = 3
	var r3 := SaveGame.from_dict(data, d)
	assert_true(r3["ok"], "bozuk alanlı kayıt açılır")
	if r3["ok"]:
		assert_eq(r3["state"].research_done, ["ergonomic"] as Array[String], "bilinmeyen ve yinelenen atılır")
		assert_eq(r3["state"].research_active, "", "biten araştırma yeniden yürümez")
	return true


func test_status_shows_permanent_blockers_first() -> bool:
	var s := _state(8)
	Research.start(s, "ergonomic")
	assert_eq(Research.status(s, "ergonomic"), "active", "sürüyor")
	assert_eq(Research.status(s, "smart_robots"), "level", "seviye engeli önce")
	assert_eq(Research.status(s, "predictive_maint"), "locked", "önkoşul engeli")
	assert_eq(Research.status(s, "durable_parts"), "busy", "yalnız başka araştırma sürdüğü için bekler")
	return true

extends TestCase
## İkinci toplayıcı robot: satın alma kilidi, iki robotun aynı anda ayrı sipariş toplaması, bakım ve kayıt.

var data := GameData.load_default()


func _run_minutes(s: GameState, n: int) -> void:
	for i in n:
		s.clock.minute += 1
		s.tick(s.clock.minute)


func _with_robots(seed_value: int, level: int) -> GameState:
	var s := GameState.new_game(data, seed_value)
	s.money = 50000
	s.level = level
	for id: String in [Automation.TAPE, Automation.LABEL, Automation.PICKER, Automation.PACKER]:
		Automation.buy(s, id)
	return s


func test_buy_needs_charger_and_level() -> bool:
	var s := _with_robots(1, 5)
	assert_eq(Automation.can_buy(s, Automation.PICKER2), "order", "önce şarj istasyonu")
	assert_eq(Automation.buy(s, Automation.CHARGER), "ok", "şarj istasyonu")
	var need := int(Automation.info(data, Automation.PICKER2)["level"])
	assert_eq(Automation.can_buy(s, Automation.PICKER2), "level", "seviye yetmez")
	s.level = need
	var m := s.money
	assert_eq(Automation.buy(s, Automation.PICKER2), "ok", "alındı")
	assert_eq(s.money, m - int(Automation.info(data, Automation.PICKER2)["price"]), "parası düştü")
	assert_eq(Automation.picker_count(s), 2, "iki toplayıcı")
	assert_eq(Automation.can_buy(s, Automation.PICKER2), "owned", "bir kez alınır")
	return true


func test_two_pickers_work_different_orders_at_once() -> bool:
	var s := _with_robots(3, 9)
	Automation.buy(s, Automation.CHARGER)
	Automation.buy(s, Automation.PICKER2)
	# Yoğun başlangıç: ilk dakikalarda birçok sipariş gelir, ikinci robot ilk robot meşgulken iş alır.
	var guard := 0
	while ((s.robots["picker"] as Dictionary).is_empty() or (s.robots["picker2"] as Dictionary).is_empty()) and guard < 600:
		if guard < 12:
			s.next_order_at = 0
		_run_minutes(s, 1)
		guard += 1
	var a: Dictionary = s.robots["picker"]
	var b: Dictionary = s.robots["picker2"]
	assert_false(a.is_empty() or b.is_empty(), "iki robot da işte")
	if a.get("type", "") == "pick" and b.get("type", "") == "pick":
		var ids_a: Array = a.get("orders", [a["order"]])
		var ids_b: Array = b.get("orders", [b["order"]])
		for oid: Variant in ids_a:
			assert_false(oid in ids_b, "aynı siparişi iki robot toplamaz")
	# İkinci robot da işini bitirince yıpranır.
	var c0 := Automation.condition(s, "picker2")
	_run_minutes(s, int(b["total"]) + 1)
	assert_true(Automation.condition(s, "picker2") < c0, "ikinci robot yıprandı")
	return true


func test_second_picker_repair_and_save() -> bool:
	var s := _with_robots(5, 9)
	Automation.buy(s, Automation.CHARGER)
	Automation.buy(s, Automation.PICKER2)
	s.robot_condition["picker2"] = 0.4
	s.robot_energy["picker2"] = 55.0
	assert_eq(Automation.can_repair(s, "picker2"), "ok", "bakım yapılabilir")
	assert_true(Automation.repair_cost(s, "picker2") > Automation.repair_cost(s, "picker") or Automation.condition(s, "picker") < 1.0,
		"bakım bedeli ikinci robotun fiyatına göre")
	var r := SaveGame.from_dict(data, JSON.parse_string(SaveGame.to_json(s, 1)))
	assert_true(r["ok"], "kayıt açılır")
	if r["ok"]:
		var l: GameState = r["state"]
		assert_true(Automation.PICKER2 in l.automation, "robot kayıtta")
		assert_near(l.robot_condition["picker2"], 0.4, 0.001, "durum korunur")
		assert_near(l.robot_energy["picker2"], 55.0, 0.001, "enerji korunur")
	# Eski kayıt: ikinci robotun alanları yok.
	var d: Dictionary = JSON.parse_string(SaveGame.to_json(s, 1))
	(d["robots"] as Dictionary).erase("picker2")
	(d["robot_energy"] as Dictionary).erase("picker2")
	(d["robot_condition"] as Dictionary).erase("picker2")
	(d["automation"] as Array).erase(Automation.PICKER2)
	var r2 := SaveGame.from_dict(data, d)
	assert_true(r2["ok"], "eski kayıt açılır")
	if r2["ok"]:
		var l2: GameState = r2["state"]
		assert_true((l2.robots["picker2"] as Dictionary).is_empty(), "boş iş")
		assert_near(l2.robot_condition["picker2"], 1.0, 0.001, "yeni gibi")
		assert_eq(Automation.picker_count(l2), 1, "tek toplayıcı")
	return true

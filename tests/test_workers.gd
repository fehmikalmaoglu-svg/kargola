extends TestCase

var data := GameData.load_default()


func _sim(s: GameState, minutes: float) -> void:
	var t := 0.0
	while t < minutes and not s.clock.day_over:
		s.step(0.25)
		t += 0.25


func _only(w: Worker, task: String) -> void:
	for t in Worker.TASKS:
		w.priorities[t] = 3 if t == task else 0


func test_candidates_differ_and_hire_limit() -> bool:
	var s := GameState.new_game(data, 11)
	assert_true(s.candidates.size() >= 3, "en az 3 aday")
	var c0 := s.candidates[0]
	var differ := false
	for c in s.candidates:
		if c["walk_speed"] != c0["walk_speed"] or c["salary"] != c0["salary"] or c["capacity"] != c0["capacity"]:
			differ = true
	assert_true(differ, "adayların özellikleri farklı")
	for i in 20:
		if s.candidates.is_empty():
			s.roll_candidates()
		s.hire(0)
	assert_eq(s.workers.size(), data.bal_int("max_workers"), "en fazla 8 çalışan")
	assert_false(s.can_hire(), "8'den sonra işe alım kapalı")
	assert_true(s.hire(0) == null, "9. alınamaz")
	return true


func test_picker_stages_order_at_table() -> bool:
	var s := GameState.new_game(data, 3)
	var w := s.hire(0)
	_only(w, "pick")
	_sim(s, 10)
	var o: Order = s.sorted_orders()[0]
	_sim(s, 60)
	assert_true(o.is_staged(), "çalışan siparişi masaya hazırladı")
	assert_eq(o.picker, 0, "toplayıcı serbest kaldı")
	assert_true(w.done["pick"] >= 1, "toplama deneyimi")
	return true


func test_packer_ships_staged_order() -> bool:
	var s := GameState.new_game(data, 3)
	var a := s.hire(0)
	var b := s.hire(0)
	_only(a, "pick")
	_only(b, "pack")
	_sim(s, 10)
	var o: Order = s.sorted_orders()[0]
	_sim(s, 90)
	assert_true(o.status == Order.Status.AT_RAMP or o.status == Order.Status.DELIVERED, "oyuncu olmadan rampaya/teslime gitti")
	assert_true(b.done["pack"] >= 1, "paketleme deneyimi")
	assert_true(s.money < data.bal_int("start_money") or o.status == Order.Status.DELIVERED, "kutu parası ödendi")
	return true


func test_full_day_without_player() -> bool:
	var s := GameState.new_game(data, 5)
	for i in 3:
		var w := s.hire(0)
		w.priorities = {"pick": 3, "pack": 2, "putaway": 1}
	_sim(s, 720)
	assert_true(s.clock.day_over, "gün bitti")
	assert_true(s.day_stats["delivered"] >= 3, "çalışanlar sipariş teslim ettirdi (%d)" % s.day_stats["delivered"])
	assert_true(s.day_stats["salaries"] > 0, "maaş ödendi")
	assert_eq(s.day_stats["rent"], data.bal_int("rent_per_day"), "kira ödendi")
	return true


func test_same_seed_same_day_with_workers() -> bool:
	var snaps: Array = []
	for k in 2:
		var s := GameState.new_game(data, 77)
		for i in 3:
			s.hire(0)
		s.order_supply("mug", 1)
		_sim(s, 720)
		snaps.append(s.snapshot())
	assert_eq(snaps[0], snaps[1], "çalışanlı gün de aynı tohumla aynı sonucu verir")
	return true


func test_putaway_worker_stores_carton() -> bool:
	var s := GameState.new_game(data, 3)
	var w := s.hire(0)
	_only(w, "putaway")
	var rack: int = s.shelves_for("mug")[0]
	var before := s.shelves[rack].count
	s.receiving.append({"product_id": "mug", "units": 5})
	_sim(s, 30)
	assert_true(s.receiving.is_empty(), "mal kabul boşaldı")
	assert_eq(s.shelves[rack].count, before + 5, "rafa dizildi")
	assert_eq(w.done["putaway"], 1, "rafa dizme deneyimi")
	return true


func test_mastery_speeds_only_that_task_and_raises_salary() -> bool:
	var s := GameState.new_game(data, 3)
	var w := s.hire(0)
	var salary0 := w.salary(data)
	var pick0 := w.speed_mult("pick", data)
	var pack0 := w.speed_mult("pack", data)
	w.done["pick"] = data.mastery_thresholds()[0]
	assert_eq(w.level("pick", data), 2, "toplamada seviye 2")
	assert_true(w.speed_mult("pick", data) > pick0, "toplama hızlandı")
	assert_eq(w.speed_mult("pack", data), pack0, "paketleme değişmedi")
	assert_eq(w.salary(data), salary0 + data.bal_int("mastery_salary_bonus"), "maaş arttı")
	return true


func test_level_up_event() -> bool:
	var s := GameState.new_game(data, 3)
	var w := s.hire(0)
	w.done["putaway"] = data.mastery_thresholds()[0] - 1
	_only(w, "putaway")
	s.receiving.append({"product_id": "mug", "units": 5})
	_sim(s, 30)
	var leveled := false
	for e in s.events:
		if e["type"] == "worker_level" and e["task"] == "putaway":
			leveled = true
	assert_true(leveled, "seviye atlama bildirildi")
	return true


func test_blocked_path_waits_then_resumes() -> bool:
	var s := GameState.new_game(data, 3)
	var w := s.hire(0)
	_only(w, "putaway")
	# Mal kabulün erişim karesini kapat
	var access := s.grid.access_cell(s.receiving_object)
	var wall := s.grid.place("taper", access, 0)
	assert_true(wall > 0, "yol kapatıldı")
	s.receiving.append({"product_id": "mug", "units": 5})
	_sim(s, 10)
	assert_true(w.blocked, "çalışan yol kapalı diye bekliyor")
	assert_eq(s.receiving.size(), 1, "koli yerinde")
	s.grid.remove(wall)
	_sim(s, 30)
	assert_false(w.blocked, "yol açıldı")
	assert_true(s.receiving.is_empty(), "çalışan göreve devam edip koliyi dizdi")
	return true


func test_player_can_pack_worker_staged_order() -> bool:
	var s := GameState.new_game(data, 3)
	var w := s.hire(0)
	_only(w, "pick")
	_sim(s, 10)
	var o: Order = s.sorted_orders()[0]
	_sim(s, 60)
	assert_true(o.is_staged(), "masada hazır")
	var p := s.begin_packing()
	assert_true(p != null and p.order == o, "oyuncu masadaki hazır siparişi paketler")
	assert_true(p.select_box(p.recommended()) and p.tape() and p.print_label(), "adımlar")
	assert_true(s.put_on_conveyor(p), "banda kondu")
	assert_true(o.staged.is_empty(), "masa boşaldı")
	return true


func test_player_cannot_take_order_worker_is_picking() -> bool:
	var s := GameState.new_game(data, 3)
	var w := s.hire(0)
	_only(w, "pick")
	_sim(s, 10)
	var o: Order = null
	for x in s.sorted_orders():
		if x.picker == w.id:
			o = x
	assert_true(o != null, "çalışan bir sipariş aldı")
	assert_false(s.select_order(o.id), "oyuncu çalışanın siparişini seçemez")
	return true


func test_fire_releases_work() -> bool:
	var s := GameState.new_game(data, 3)
	var w := s.hire(0)
	_only(w, "putaway")
	s.receiving.append({"product_id": "mug", "units": 5})
	_sim(s, 3)
	assert_true(s.fire(w.id), "işten çıkarıldı")
	assert_eq(s.workers.size(), 0, "çalışan yok")
	assert_eq(s.receiving.size(), 1, "taşıdığı koli mal kabule döndü")
	return true

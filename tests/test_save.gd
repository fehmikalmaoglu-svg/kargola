extends TestCase

var data := GameData.load_default()


func _sim(s: GameState, minutes: float) -> void:
	var t := 0.0
	while t < minutes and not s.clock.day_over:
		s.step(0.25)
		t += 0.25


func _busy_state() -> GameState:
	var s := GameState.new_game(data, 42)
	for i in 3:
		s.hire(0)
	s.order_supply("mug", 2)
	_sim(s, 60.3)
	# Bir çalışan iki hücre arasında yürürken dur: iş yarıda kaydedilsin.
	var guard := 0
	while guard < 2000 and not _mid_work(s):
		s.step(0.25)
		guard += 1
	if s.active_order_id < 0:
		for o in s.sorted_orders():
			if s.select_order(o.id):
				break
	s.pick_from(s.shelves.keys()[0])
	return s


func _mid_work(s: GameState) -> bool:
	for w in s.workers:
		if not w.job.is_empty() and w.agent.is_moving() and w.agent.pos != Agent.center(w.agent.cell):
			return true
	return false


func _round_trip(s: GameState) -> GameState:
	var text := SaveGame.to_json(s, 1000)
	var r := SaveGame.parse(data, text)
	assert_true(r["ok"], "yüklendi: %s" % r["error"])
	return r["state"]


func test_round_trip_equal() -> bool:
	var s := _busy_state()
	var busy := false
	for w in s.workers:
		if not w.job.is_empty():
			busy = true
	assert_true(busy, "kayıt anında çalışan işte")
	var l := _round_trip(s)
	assert_eq(l.snapshot(), s.snapshot(), "yüklenen durum aynı")
	assert_eq(l.candidates, s.candidates, "adaylar aynı")
	assert_eq(l.clock.minute_f(), s.clock.minute_f(), "kesirli dakika aynı")
	return true


func test_round_trip_continues_identically() -> bool:
	var s := _busy_state()
	var l := _round_trip(s)
	_sim(s, 300)
	_sim(l, 300)
	assert_eq(l.snapshot(), s.snapshot(), "yüklenen oyun aynı şekilde devam eder")
	s.roll_candidates()
	l.roll_candidates()
	assert_eq(l.candidates, s.candidates, "aday RNG'si de korunur")
	return true


func test_job_ids_are_ints_after_load() -> bool:
	var l := _round_trip(_busy_state())
	for w in l.workers:
		for k: String in ["order", "target"]:
			if w.job.has(k):
				assert_eq(typeof(w.job[k]), TYPE_INT, "%s int" % k)
	for cid: String in l.ramps:
		for x: Variant in l.ramps[cid]:
			assert_eq(typeof(x), TYPE_INT, "rampa id int")
	return true


func test_saved_while_packing_returns_to_picking() -> bool:
	var s := GameState.new_game(data, 3)
	var w := s.hire(0)
	for t in Worker.TASKS:
		w.priorities[t] = 3 if t == "pick" else 0
	_sim(s, 70)
	var p := s.begin_packing()
	assert_true(p != null, "paketleme açıldı")
	var l := _round_trip(s)
	var o := l.orders[p.order.id]
	assert_eq(o.packer, 0, "paketleyen bırakıldı")
	assert_eq(o.status, Order.Status.PICKING, "toplama durumuna döndü")
	assert_true(l.begin_packing() != null, "yeniden paketlenebilir")
	return true


func test_metadata() -> bool:
	var d := SaveGame.to_dict(GameState.new_game(data, 1), 123)
	assert_eq(d["version"], SaveGame.VERSION, "biçim sürümü")
	assert_eq(d["saved_at"], 123, "kayıt zamanı")
	assert_eq(d["game_version"], SaveGame.game_version(), "oyun sürümü")
	return true


func test_migrate_v0() -> bool:
	var d: Dictionary = JSON.parse_string(SaveGame.to_json(GameState.new_game(data, 9), 50))
	# Eski biçim: sürüm, çalışan, tedarik ve seviye alanları yok.
	for k: String in ["version", "game_version", "workers", "candidates", "next_worker_id", "supply",
			"receiving", "level", "xp", "hire_rng", "saved_at"]:
		d.erase(k)
	(d["day_stats"] as Dictionary).erase("supply_costs")
	var r := SaveGame.from_dict(data, d)
	assert_true(r["ok"], "eski kayıt yüklendi: %s" % r["error"])
	assert_eq(r["migrated_from"], 0, "biçim 0'dan taşındı")
	var s: GameState = r["state"]
	assert_eq(s.workers.size(), 0, "çalışan yok")
	assert_eq(s.level, 1, "seviye 1")
	assert_eq(s.day_stats["supply_costs"], 0, "eksik istatistik eklendi")
	_sim(s, 60)
	assert_true(s.orders.size() > 0, "oyun devam ediyor")
	return true


func test_corrupt_files_rejected() -> bool:
	var good: Dictionary = JSON.parse_string(SaveGame.to_json(_busy_state(), 10))
	var bad_texts: Array[String] = ["", "{", "[1,2]", "null", "\"x\"", "{}"]
	for t in bad_texts:
		assert_false(SaveGame.parse(data, t)["ok"], "reddedildi: %s" % t)
	var mutations: Array[Callable] = [
		func(d: Dictionary) -> void: d["money"] = "çok",
		func(d: Dictionary) -> void: d.erase("grid"),
		func(d: Dictionary) -> void: d["clock"] = [],
		func(d: Dictionary) -> void: d["version"] = 99,
		func(d: Dictionary) -> void: d["rng"]["state"] = "abc",
		func(d: Dictionary) -> void: d["orders"].append({"id": 5}),
		func(d: Dictionary) -> void: d["orders"].append(7),
		func(d: Dictionary) -> void: d["shelves"][0]["product_id"] = "uzay_gemisi",
		func(d: Dictionary) -> void: d["shelves"].pop_back(),
		func(d: Dictionary) -> void: d["grid"]["objects"].append({"id": 99, "kind": "roket", "origin": [0, 0], "rot": 0}),
		func(d: Dictionary) -> void: d["workers"][0]["job"] = {"order": "x"},
		func(d: Dictionary) -> void: d["player"]["cart"] = {"mug": "iki"},
		func(d: Dictionary) -> void: d["ramps"]["marti"] = [123456],
	]
	for i in mutations.size():
		var d := good.duplicate(true)
		mutations[i].call(d)
		var r := SaveGame.from_dict(data, d)
		assert_false(r["ok"], "bozulma %d reddedildi" % i)
		assert_true(r["error"] != "", "hata açıklaması %d" % i)
	assert_true(SaveGame.from_dict(data, good)["ok"], "sağlam kayıt yüklenir")
	return true


func test_old_save_gets_current_cart_capacity() -> bool:
	var d: Dictionary = JSON.parse_string(SaveGame.to_json(GameState.new_game(data, 4), 1))
	d["player"]["capacity"] = 4
	var r := SaveGame.from_dict(data, d)
	assert_true(r["ok"], "yüklendi")
	assert_eq((r["state"] as GameState).player.capacity, data.bal_int("cart_capacity"), "sepet güncel kapasitede")
	return true


func test_new_fields_round_trip() -> bool:
	var s := GameState.new_game(data, 5)
	s.auto_supply = true
	s.day_seq = 4
	s.recent.append({"code": "K-1-01", "recipient": "A", "city": "B", "items": {"mug": 2}, "carrier_id": "marti", "rating": 4})
	s.order_supply_units("mug", 7)
	var r := SaveGame.from_dict(data, JSON.parse_string(SaveGame.to_json(s, 1)))
	assert_true(r["ok"], "yüklendi")
	var g: GameState = r["state"]
	assert_true(g.auto_supply, "otomatik tedarik")
	assert_eq(g.day_seq, 4, "gün sırası")
	assert_eq(g.recent[0]["rating"], 4, "son gönderilen")
	assert_eq(g.incoming_units("mug"), 7, "eksik koli adedi korunur")
	return true

extends TestCase

var data := GameData.load_default()


func test_no_workers_nothing_changes() -> bool:
	var s := GameState.new_game(data, 5)
	var before := s.snapshot()
	var r := Offline.apply(s, 5 * 3600)
	assert_false(r["applied"], "çalışan yok")
	assert_eq(s.snapshot(), before, "durum değişmedi")
	assert_true(Offline.report_text(s, r).contains("Çalışanın olmadığı"), "rapor bunu söyler")
	return true


func test_short_absence_ignored() -> bool:
	var s := GameState.new_game(data, 5)
	s.hire(0)
	var before := s.snapshot()
	assert_false(Offline.apply(s, 20)["applied"], "kısa süre sayılmaz")
	assert_eq(s.snapshot(), before, "değişmedi")
	return true


func test_workers_complete_orders_and_clock_stays() -> bool:
	var s := GameState.new_game(data, 5)
	for i in 2:
		s.hire(0)
	var money0 := s.money
	var minute0 := s.clock.minute
	var stock0 := 0
	for sh: Shelf in s.shelves.values():
		stock0 += sh.count
	var r := Offline.apply(s, 3 * 3600)
	assert_true(r["applied"], "uygulandı")
	assert_true(r["orders"] > 0, "sipariş tamamlandı (%d)" % r["orders"])
	assert_eq(s.money, money0 + r["income"] - r["box_costs"], "kasa raporla tutarlı")
	assert_eq(s.xp, r["xp"], "XP eklendi")
	assert_eq(s.clock.minute, minute0, "saat ilerlemedi")
	var stock1 := 0
	for sh: Shelf in s.shelves.values():
		stock1 += sh.count
	assert_true(stock1 < stock0, "stok azaldı")
	assert_true(stock1 >= 0, "stok eksiye düşmez")
	return true


func test_limited_by_stock() -> bool:
	var s := GameState.new_game(data, 5)
	for i in 4:
		s.hire(0)
	var r := Offline.apply(s, 12 * 3600)
	var total := 0
	for sh: Shelf in s.shelves.values():
		assert_true(sh.count >= 0, "raf eksiye düşmez")
		total += sh.count
	assert_true(r["short_on_stock"] > 0, "stok bitince siparişler kaçar")
	return true


func test_cap_12_hours() -> bool:
	var a := GameState.new_game(data, 5)
	var b := GameState.new_game(data, 5)
	for s: GameState in [a, b]:
		for i in 2:
			s.hire(0)
	var ra := Offline.apply(a, 12 * 3600)
	var rb := Offline.apply(b, 72 * 3600)
	assert_true(rb["capped"], "sınır aşıldı")
	assert_false(ra["capped"], "tam sınırda")
	assert_eq(rb["counted_seconds"], Offline.MAX_SECONDS, "12 saat sayıldı")
	assert_eq(a.snapshot(), b.snapshot(), "12 saatten fazlası fark etmez")
	return true


func test_supply_arrives_and_is_stored() -> bool:
	var s := GameState.new_game(data, 5)
	var w := s.hire(0)
	for t in Worker.TASKS:
		w.priorities[t] = 3 if t == "putaway" else 0
	var rack: int = s.shelves_for("mug")[0]
	var before := s.shelves[rack].count
	s.order_supply("mug", 1)
	var r := Offline.apply(s, 3600)
	assert_eq(r["cartons_arrived"], 1, "tedarik geldi")
	assert_eq(r["cartons_stored"], 1, "rafa dizildi")
	assert_eq(s.shelves[rack].count, before + data.bal_int("carton_units"), "stok arttı")
	assert_eq(r["orders"], 0, "toplayan yoksa sipariş yok")
	assert_eq(w.done["putaway"], 1, "ustalık işlendi")
	return true


func test_twelve_hours_is_at_most_one_shift() -> bool:
	var s := GameState.new_game(data, 5)
	for i in 8:
		s.hire(0)
	for sh: Shelf in s.shelves.values():
		sh.count = sh.capacity
	var r := Offline.apply(s, 12 * 3600)
	var shift := data.bal_int("day_end_minute") - data.bal_int("day_start_minute")
	assert_eq(r["work_minutes"], shift, "12 saat = bir mesai")
	var avg := (data.bal_int("order_interval_min") + data.bal_int("order_interval_max")) / 2.0
	assert_true(r["orders"] + r["short_on_stock"] <= int(shift / avg), "bir günlük siparişten fazla değil")
	var half := GameState.new_game(data, 5)
	half.hire(0)
	assert_eq(Offline.apply(half, 6 * 3600)["work_minutes"], shift / 2, "6 saat = yarım mesai")
	return true

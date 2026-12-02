extends TestCase

var data := GameData.load_default()


func _automated(seed_value: int, ids: Array[String]) -> GameState:
	var s := GameState.new_game(data, seed_value)
	s.automation.assign(ids)
	return s


func test_no_robot_nothing_changes() -> bool:
	var s := GameState.new_game(data, 5)
	var before := s.snapshot()
	var r := Offline.apply(s, 5 * 3600)
	assert_false(r["applied"], "robot yok")
	assert_eq(s.snapshot(), before, "durum değişmedi")
	assert_true(Offline.report_text(s, r).contains("robot olmadığı"), "rapor bunu söyler")
	return true


func test_short_absence_ignored() -> bool:
	var s := _automated(5, [Automation.PICKER, Automation.PACKER])
	var before := s.snapshot()
	assert_false(Offline.apply(s, 20)["applied"], "kısa süre sayılmaz")
	assert_eq(s.snapshot(), before, "değişmedi")
	return true


func test_robots_complete_orders_and_clock_stays() -> bool:
	var s := _automated(5, [Automation.PICKER, Automation.PACKER])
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
	return true


func test_picker_only_stores_but_no_orders() -> bool:
	var s := _automated(5, [Automation.PICKER])
	s.order_supply("mug", 1)
	var r := Offline.apply(s, 3 * 3600)
	assert_true(r["applied"], "uygulandı")
	assert_eq(r["orders"], 0, "paketleme robotu yok, sipariş yok")
	assert_true(r["cartons_stored"] > 0, "koliler rafa dizildi")
	return true


func test_limited_by_stock() -> bool:
	var s := _automated(5, [Automation.PICKER, Automation.PACKER])
	for shelf: Shelf in s.shelves.values():
		shelf.count = 0
	var r := Offline.apply(s, 12 * 3600)
	for sh: Shelf in s.shelves.values():
		assert_true(sh.count >= 0, "raf eksiye düşmez")
	assert_true(r["short_on_stock"] > 0, "stok bitince siparişler kaçar")
	return true


func test_cap_12_hours() -> bool:
	var a := _automated(5, [Automation.PICKER, Automation.PACKER])
	var b := _automated(5, [Automation.PICKER, Automation.PACKER])
	var ra := Offline.apply(a, 12 * 3600)
	var rb := Offline.apply(b, 72 * 3600)
	assert_true(rb["capped"], "sınır aşıldı")
	assert_false(ra["capped"], "tam sınırda")
	assert_eq(rb["counted_seconds"], Offline.MAX_SECONDS, "12 saat sayıldı")
	assert_eq(a.snapshot(), b.snapshot(), "12 saatten fazlası fark etmez")
	return true

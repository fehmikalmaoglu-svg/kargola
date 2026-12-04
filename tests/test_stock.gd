extends TestCase

var data := GameData.load_default()


func _run_minutes(s: GameState, n: int) -> void:
	for i in n:
		s.clock.minute += 1
		s.tick(s.clock.minute)


func _empty_rack(s: GameState) -> int:
	var id := s.grid.place("rack", Vector2i(7, 4), 0)
	s.shelves[id] = Shelf.new(data.bal_int("shelf_capacity"))
	return id


func test_receiving_area_placed_and_reachable() -> bool:
	var s := GameState.new_game(data, 1)
	assert_true(s.receiving_object > 0, "mal kabul alanı var")
	assert_true(WarehouseGrid.is_fixed("receiving"), "sabit")
	assert_true(s.grid.is_reachable(s.player.cell, s.grid.access_cell(s.receiving_object)), "ulaşılabilir")
	assert_false(s.grid.access_cell(s.receiving_object) == s.grid.access_cell(s.ramp_objects["kargola"]), "mal kabul Kargola rampasıyla aynı kareyi paylaşmaz")
	assert_false(s.grid.object_cells(s.receiving_object)[0].y == s.grid.object_cells(s.ramp_objects["kargola"])[0].y, "mal kabul ayrı kapı sırasındadır")
	return true


func test_assign_rules() -> bool:
	var s := GameState.new_game(data, 1)
	var rack := _empty_rack(s)
	assert_true(s.assign_shelf(rack, "mug"), "boş rafa atanır")
	assert_false(s.assign_shelf(rack, "monitor"), "kilitli ürün atanmaz")
	s.shelves[rack].add(3)
	assert_false(s.assign_shelf(rack, "pen_set"), "doluyken başka ürün atanmaz")
	assert_false(s.assign_shelf(rack, ""), "doluyken atama kaldırılmaz")
	s.shelves[rack].count = 0
	assert_true(s.assign_shelf(rack, ""), "boşken atama kaldırılır")
	assert_false(s.shelves[rack].is_assigned(), "atanmamış")
	return true


func test_unload_shelf_preserves_stock_and_allows_reassignment() -> bool:
	var s := GameState.new_game(data, 1)
	var rack: int = s.shelves_for("mug")[0]
	s.shelves[rack].count = 7
	var total_before := s.stock_units("mug")
	assert_eq(s.unload_shelf(rack), 7, "yedi adet mal kabule taşındı")
	assert_eq(s.shelves[rack].count, 0, "raf boşaldı")
	assert_eq(s.receiving_units("mug"), 7, "ürünler mal kabulde duruyor")
	assert_eq(s.stock_units("mug"), total_before, "toplam stok korunuyor")
	assert_true(s.assign_shelf(rack, "pen_set"), "boşalan raf yeni ürüne atanıyor")
	return true


func test_unloaded_product_without_shelf_is_not_ordered() -> bool:
	var s := GameState.new_game(data, 1)
	var rack: int = s.shelves_for("mug")[0]
	s.unload_shelf(rack)
	s.assign_shelf(rack, "pen_set")
	assert_true(s.shelves_for("mug").is_empty(), "kupanın rafı kalmadı")
	assert_eq(s.receiving_units("mug"), 10, "kupalar mal kabulde")
	assert_eq(int(s.free_stock().get("mug", 0)), 0, "rafı olmayan ürün satılabilir stok sayılmaz")
	_run_minutes(s, 400)
	for o: Order in s.orders.values():
		assert_false(o.items.has("mug"), "rafı olmayan üründen sipariş gelmez")
	return true


func test_unload_keeps_units_reserved_by_open_orders() -> bool:
	var s := GameState.new_game(data, 1)
	var rack: int = s.shelves_for("mug")[0]
	var o := Order.new()
	o.id = 9001
	o.carrier_id = "marti"
	o.items = {"mug": 3}
	o.deadline = s.clock.minute + 300
	s.orders[o.id] = o
	assert_eq(s.unload_shelf(rack), 7, "siparişe ayrılan 3 adet dışındakiler taşındı")
	assert_eq(s.shelves[rack].count, 3, "açık siparişin adetleri rafta kaldı")
	assert_false(s.waiting_for_stock(o), "sipariş stok beklemiyor")
	assert_false(s.assign_shelf(rack, "pen_set"), "stoklu raf başka ürüne atanamaz")
	return true


func test_rack_slot_names_cover_all_slots() -> bool:
	assert_eq(RackTab.slot_name(0), "A1", "ilk yer")
	assert_eq(RackTab.slot_name(12), "D1", "13. yer")
	assert_eq(RackTab.slot_name(GameState.RACK_SLOTS.size() - 1), "G3", "son yer")
	var s := GameState.new_game(data, 1)
	var tab := RackTab.new(s)
	(Engine.get_main_loop() as SceneTree).root.add_child(tab)
	tab.visible = true
	tab.refresh()
	assert_eq(tab._slots.get_child_count(), GameState.RACK_SLOTS.size(), "bütün raf yerleri listelendi")
	assert_eq(tab._summary.text, "%d / %d raf" % [s.shelves.size(), GameState.RACK_SLOTS.size()], "özet güncellendi")
	tab.queue_free()
	return true


func test_supply_order_pays_and_arrives_after_delay() -> bool:
	var s := GameState.new_game(data, 1)
	var price := s.carton_price("mug")
	assert_eq(price, 20 * data.bal_int("carton_units"), "koli fiyatı = maliyet × adet")
	var m0 := s.money
	assert_true(s.order_supply("mug", 2), "sipariş verildi")
	assert_eq(s.money, m0 - price * 2, "bedel hemen düştü")
	assert_eq(s.incoming_units("mug"), 2 * data.bal_int("carton_units"), "yolda")
	_run_minutes(s, data.bal_int("supply_delay_minutes") - 1)
	assert_true(s.receiving.is_empty(), "süre dolmadan gelmez")
	_run_minutes(s, 1)
	assert_eq(s.receiving.size(), 2, "tır mal kabule 2 koli indirdi")
	assert_eq(s.incoming_units("mug"), 0, "yolda kalmadı")
	return true


func test_supply_refused_without_money_or_locked() -> bool:
	var s := GameState.new_game(data, 1)
	s.money = 10
	assert_false(s.order_supply("mug"), "para yetmez")
	assert_eq(s.money, 10, "para değişmedi")
	s.money = 100000
	assert_false(s.order_supply("monitor"), "kilitli ürün sipariş edilmez")
	return true


func test_putaway_to_assigned_shelf() -> bool:
	var s := GameState.new_game(data, 1)
	var mug_rack: int = s.shelves_for("mug")[0]
	var before := s.shelves[mug_rack].count
	s.receiving.append({"product_id": "mug", "units": 5})
	var target := s.take_carton()
	assert_eq(target, mug_rack, "kupa kolisi kupa rafına")
	assert_true(s.receiving.is_empty(), "koli alındı")
	assert_eq(s.take_carton(), -1, "elde koli varken ikinci alınmaz")
	assert_eq(s.store_carton(target), 5, "5 adet dizildi")
	assert_eq(s.shelves[mug_rack].count, before + 5, "raf stoğu arttı")
	assert_true(s.player.carton.is_empty(), "el boşaldı")
	return true


func test_full_shelf_returns_remainder() -> bool:
	var s := GameState.new_game(data, 1)
	var rack: int = s.shelves_for("mug")[0]
	s.shelves[rack].count = s.shelves[rack].capacity - 2
	s.receiving.append({"product_id": "mug", "units": 5})
	var target := s.take_carton()
	assert_eq(s.store_carton(target), 2, "yalnızca 2 sığdı")
	assert_eq(s.receiving_units("mug"), 3, "3 adet mal kabule döndü")
	assert_eq(s.take_carton(), -1, "raf dolu: koli alınmaz")
	return true


func test_unassigned_cartons_wait_with_warning() -> bool:
	var s := GameState.new_game(data, 1)
	s.level = 2
	s.receiving.append({"product_id": "towel", "units": 5})
	assert_eq(s.unassigned_cartons(), 1, "rafsız koli uyarısı")
	assert_eq(s.take_carton(), -1, "rafsız koli alınmaz")
	var rack := _empty_rack(s)
	s.assign_shelf(rack, "towel")
	assert_eq(s.unassigned_cartons(), 0, "raf atanınca uyarı kalkar")
	assert_eq(s.take_carton(), rack, "şimdi alınır")
	return true


func test_return_carton_on_abort() -> bool:
	var s := GameState.new_game(data, 1)
	s.receiving.append({"product_id": "mug", "units": 5})
	s.take_carton()
	s.return_carton()
	assert_eq(s.receiving.size(), 1, "koli geri kondu")
	assert_true(s.player.carton.is_empty(), "el boş")
	return true


func test_stock_unblocks_waiting_order() -> bool:
	var s := GameState.new_game(data, 2)
	_run_minutes(s, 10)
	var o: Order = s.sorted_orders()[0]
	var pid: String = o.items.keys()[0]
	for id in s.shelves_for(pid):
		s.shelves[id].count = 0
	assert_true(s.waiting_for_stock(o), "stok yok: bekliyor")
	s.receiving.append({"product_id": pid, "units": 5})
	s.store_carton(s.take_carton())
	assert_false(s.waiting_for_stock(o), "rafa dizilince bekleme biter")
	return true


func test_supply_by_units_splits_into_cartons() -> bool:
	var s := GameState.new_game(data, 1)
	var m := s.money
	assert_true(s.order_supply_units("mug", 7), "7 adet sipariş")
	assert_eq(s.money, m - 7 * s.unit_cost("mug"), "adet başı ödenir")
	assert_eq(s.incoming_units("mug"), 7, "yolda 7")
	_run_minutes(s, data.bal_int("supply_delay_minutes"))
	assert_eq(s.receiving.size(), 2, "iki koli")
	assert_eq(s.receiving_units("mug"), 7, "toplam 7")
	assert_eq(int(s.receiving[1]["units"]), 7 - data.bal_int("carton_units"), "son koli eksik")
	return true


func test_auto_supply_triggers_at_five() -> bool:
	var at := data.bal_int("auto_supply_at")
	assert_eq(at, 5, "eşik 5 adet")
	var s := GameState.new_game(data, 1)
	var pid := s.shelves[s.shelves.keys()[0]].product_id
	var ids := s.shelves_for(pid)
	for id in ids:
		s.shelves[id].count = 0
	s.shelves[ids[0]].count = at + 1
	s.auto_supply = true
	s.tick(s.clock.minute)
	assert_eq(s.incoming_units(pid), 0, "6 adette sipariş yok")
	s.shelves[ids[0]].count = at
	s.tick(s.clock.minute)
	assert_eq(s.incoming_units(pid), data.bal_int("auto_supply_units"), "5 adete inince sipariş verildi")
	return true


func test_auto_supply_orders_when_low() -> bool:
	var s := GameState.new_game(data, 1)
	var sid: int = s.shelves.keys()[0]
	var pid := s.shelves[sid].product_id
	for id in s.shelves_for(pid):
		s.shelves[id].count = 0
	s.tick(s.clock.minute)
	assert_eq(s.incoming_units(pid), 0, "kapalıyken sipariş yok")
	s.auto_supply = true
	s.tick(s.clock.minute)
	assert_eq(s.incoming_units(pid), data.bal_int("auto_supply_units"), "eşik altında sipariş verildi")
	s.tick(s.clock.minute)
	assert_eq(s.incoming_units(pid), data.bal_int("auto_supply_units"), "yoldaki sayılır, ikinci sipariş yok")
	var s2 := GameState.new_game(data, 1)
	for id in s2.shelves_for(pid):
		s2.shelves[id].count = 0
	s2.money = 0
	s2.auto_supply = true
	s2.tick(s2.clock.minute)
	assert_eq(s2.incoming_units(pid), 0, "para yoksa sipariş yok")
	return true


func test_orders_only_for_stocked_products() -> bool:
	var s := GameState.new_game(data, 1)
	for id: int in s.shelves:
		s.shelves[id].count = 0
	s.receiving.clear()
	s.orders.clear()
	_run_minutes(s, 120)
	assert_eq(s.orders.size(), 0, "stok yokken sipariş gelmez")
	var mug_rack := -1
	for id: int in s.shelves:
		if s.shelves[id].product_id == "mug":
			mug_rack = id
	if mug_rack < 0:
		mug_rack = _empty_rack(s)
		s.assign_shelf(mug_rack, "mug")
	s.shelves[mug_rack].count = 2
	_run_minutes(s, 200)
	assert_true(s.orders.size() > 0, "stok gelince sipariş gelir")
	var total := 0
	for o: Order in s.orders.values():
		for pid: String in o.items:
			assert_eq(pid, "mug", "yalnızca stoktaki ürün")
			total += o.items[pid]
	assert_true(total <= 2, "serbest stoktan fazla sipariş yok")
	return true


func test_put_back_wrong_and_excess_items() -> bool:
	var s := GameState.new_game(data, 1)
	var rack := _empty_rack(s)
	s.assign_shelf(rack, "mug")
	s.shelves[rack].count = 5
	var before := s.stock_of("mug")
	assert_eq(s.put_back(rack), "not_in_cart", "sepette yok")
	assert_eq(s.pick_from(rack), "ok", "alındı")
	assert_eq(s.pick_from(rack), "ok", "alındı")
	assert_eq(int(s.cart_excess().get("mug", 0)), 2, "etkin sipariş yokken hepsi fazla")
	assert_eq(s.put_back(rack), "ok", "biri geri kondu")
	assert_eq(s.shelves[rack].count, 4, "raf arttı")
	assert_eq(s.put_back_excess(), 1, "kalan fazla geri kondu")
	assert_eq(s.player.cart_units(), 0, "sepet boş")
	assert_eq(s.stock_of("mug"), before, "raflardaki stok eski hâlinde")
	return true


func test_next_supply_is_soonest() -> bool:
	var s := GameState.new_game(data, 1)
	s.money = 100000
	assert_true(s.next_supply().is_empty(), "yolda tedarik yok")
	s.order_supply_units("mug", 5)
	s.clock.minute += 30
	s.order_supply_units("pen_set", 5)
	assert_eq(str(s.next_supply()["product_id"]), "mug", "en erken gelen")
	assert_eq(int(s.supply[0]["arrive_at"]), int(s.supply[1]["arrive_at"]), "tek tır: sonraki sipariş yoldaki tıra eklenir")
	s.order_supply_units("mug", 5)
	assert_eq(s.supply.size(), 2, "aynı ürün aynı tırda birleşir")
	assert_eq(s.incoming_units("mug"), 10, "adetler toplandı")
	_run_minutes(s, data.bal_int("supply_delay_minutes") + 30)
	assert_true(s.next_supply().is_empty(), "hepsi geldi")
	assert_eq(s.receiving_units("mug") >= 5 and s.receiving_units("pen_set") >= 5, true, "iki tedarik de mal kabulde")
	return true


func test_panel_orders_put_work_first_and_ramp_last() -> bool:
	var s := GameState.new_game(data, 1)
	s.orders.clear()
	var mk := func(id: int, st: Order.Status, dl: int) -> Order:
		var o := Order.new()
		o.id = id
		o.carrier_id = "marti"
		o.status = st
		o.deadline = dl
		o.items = {"mug": 1}
		s.orders[id] = o
		return o
	mk.call(1, Order.Status.AT_RAMP, 100)
	mk.call(2, Order.Status.NEW, 300)
	mk.call(3, Order.Status.NEW, 200)
	mk.call(4, Order.Status.PICKING, 400)
	s.active_order_id = 4
	var ids: Array = s.panel_orders().map(func(o: Order) -> int: return o.id)
	assert_eq(ids, [4, 3, 2, 1], "etkin, sonra yeniler (süreye göre), rampada en sonda")
	return true


func test_no_excess_while_packing() -> bool:
	var s := GameState.new_game(data, 1)
	var rack := _empty_rack(s)
	s.assign_shelf(rack, "mug")
	s.shelves[rack].count = 5
	var o := Order.new()
	o.id = 999
	o.carrier_id = "marti"
	o.items = {"mug": 2}
	o.deadline = s.clock.minute + 300
	s.orders[o.id] = o
	s.select_order(o.id)
	s.pick_from(rack)
	s.pick_from(rack)
	s.pick_from(rack)
	assert_eq(int(s.cart_excess().get("mug", 0)), 1, "toplarken 1 fazla")
	o.status = Order.Status.PACKING
	assert_eq(int(s.cart_excess().get("mug", 0)), 1, "paketlerken de yalnızca gerçek fazla")
	return true


## Toplayan çalışanın arabasındaki ürünler raftan düşer ama siparişe ayrılmış sayılır:
## serbest stok iki kez düşülmez, sipariş "stok bekliyor" görünmez.
func test_worker_cart_counts_as_reserved() -> bool:
	var s := GameState.new_game(data, 1)
	s.money = 100000
	WorkerSystem.make_candidates(s)
	assert_eq(WorkerSystem.hire(s, 0, WorkerSystem.PICKER), "ok", "çalışan alındı")
	var o := Order.new()
	o.id = 9002
	o.carrier_id = "marti"
	o.items = {"mug": 10}
	o.deadline = s.clock.minute + 300
	s.orders[o.id] = o
	var free0 := int(s.free_stock()["mug"])
	WorkerSystem.tick(s)
	assert_eq(o.picker > 0, true, "çalışan siparişi aldı")
	assert_eq(s.stock_of("mug"), 0, "ürünler raftan alındı")
	assert_eq(int(s.free_stock()["mug"]), free0, "serbest stok değişmedi")
	assert_false(s.waiting_for_stock(o), "sipariş stok beklemiyor")
	return true


func test_mastery_raises_salary() -> bool:
	var s := GameState.new_game(data, 1)
	WorkerSystem.make_candidates(s)
	assert_eq(WorkerSystem.hire(s, 0, WorkerSystem.PICKER), "ok", "işe alındı")
	var w: Dictionary = s.workers[0]
	var start := int(w["salary"])
	w["jobs_completed"] = s.data.mastery_thresholds()[0] - 1
	s.worker_jobs[int(w["id"])] = {"type": WorkerSystem.PICKER, "order": -1, "cart": {}}
	WorkerSystem._complete_job(s, int(w["id"]), s.worker_jobs[int(w["id"])])
	assert_eq(int(w["mastery"]), 1, "ilk ustalık")
	assert_eq(int(w["salary"]), start + s.data.bal_int("mastery_salary_bonus"), "ustalık maaşı artırır")
	return true

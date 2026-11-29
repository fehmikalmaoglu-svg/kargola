extends TestCase

var data := GameData.load_default()


func _run_minutes(s: GameState, n: int) -> void:
	for i in n:
		s.clock.minute += 1
		s.tick(s.clock.minute)


## Etkin siparişin ürünlerini doğrudan sepete koyar (yürümeden).
func _fill_cart_for(s: GameState, o: Order) -> void:
	for pid: String in o.items:
		s.player.cart[pid] = s.player.cart.get(pid, 0) + o.items[pid]


func _pack(s: GameState, o: Order) -> bool:
	s.select_order(o.id)
	_fill_cart_for(s, o)
	var p := s.begin_packing()
	if p == null:
		return false
	return p.select_box(p.recommended()) and p.tape() and p.print_label() and s.put_on_conveyor(p)


func test_new_game_layout() -> bool:
	var s := GameState.new_game(data, 1)
	assert_eq(s.grid.objects_of_kind("rack").size(), 5, "5 raf")
	assert_eq(s.grid.objects_of_kind("ramp").size(), 3, "3 rampa")
	assert_true(s.grid.unreachable_objects(s.player.cell).is_empty(), "başlangıçta her şeye yol var")
	assert_eq(s.money, 500, "başlangıç parası")
	return true


func test_orders_arrive_and_respect_cap() -> bool:
	var s := GameState.new_game(data, 5)
	_run_minutes(s, 600)
	assert_eq(s.open_order_count(), data.bal_int("max_open_orders"), "açık sipariş sınırı")
	return true


func test_same_seed_same_day() -> bool:
	var a := GameState.new_game(data, 99)
	var b := GameState.new_game(data, 99)
	for s: GameState in [a, b]:
		_run_minutes(s, 90)
		var first: Order = s.sorted_orders()[0]
		_pack(s, first)
		_run_minutes(s, 630)
	assert_eq(a.snapshot(), b.snapshot(), "aynı tohum → aynı gün")
	var c := GameState.new_game(data, 100)
	_run_minutes(c, 720)
	assert_true(c.snapshot() != a.snapshot(), "farklı tohum farklı gün")
	return true


func test_full_flow_pays_at_truck() -> bool:
	var s := GameState.new_game(data, 3)
	_run_minutes(s, 10)
	var o: Order = s.sorted_orders()[0]
	assert_eq(o.carrier_id, "marti", "seviye 1: Martı")
	var money0 := s.money
	assert_true(_pack(s, o), "paketlendi ve banda kondu")
	assert_eq(s.player.cart_units(), 0, "ürünler sepetten çıktı")
	assert_true(s.money < money0, "kutu parası düştü")
	assert_eq(o.status, Order.Status.PACKING, "bantta")
	_run_minutes(s, data.bal_int("conveyor_minutes"))
	assert_eq(o.status, Order.Status.AT_RAMP, "rampaya ulaştı")
	assert_eq(s.ramps["marti"].size(), 1, "rampa sayacı 1")
	var before := s.money
	var pickup := s.next_pickup("marti")
	_run_minutes(s, pickup - s.clock.minute)
	assert_eq(o.status, Order.Status.DELIVERED, "kamyon yükledi")
	assert_eq(s.ramps["marti"].size(), 0, "rampa boşaldı")
	assert_eq(s.money - before, Delivery.payout(data, o, pickup), "bedel kamyon anında kasaya girdi")
	assert_true(s.xp > 0, "deneyim kazanıldı")
	return true


func test_late_delivery_pays_less_and_drops_star() -> bool:
	var s := GameState.new_game(data, 3)
	_run_minutes(s, 10)
	var o: Order = s.sorted_orders()[0]
	o.deadline = s.clock.minute + 1   # kamyondan önce süresi dolsun
	_pack(s, o)
	var stars0 := s.stars
	var pickup := s.next_pickup("marti")
	_run_minutes(s, pickup - s.clock.minute)
	assert_eq(o.status, Order.Status.DELIVERED, "teslim edildi")
	assert_true(o.is_late(s.clock.minute), "geç")
	assert_true(Delivery.payout(data, o, pickup) < o.value(data), "daha az para")
	assert_true(s.stars < stars0, "yıldız düştü")
	assert_eq(s.day_stats["late"], 1, "geciken sayıldı")
	return true


func test_courier_delivers_now_for_fee() -> bool:
	var s := GameState.new_game(data, 4)
	_run_minutes(s, 10)
	var o: Order = s.sorted_orders()[0]
	_pack(s, o)
	assert_false(s.call_courier(o.id), "bantta iken kurye çağrılamaz")
	_run_minutes(s, data.bal_int("conveyor_minutes"))
	var before := s.money
	assert_true(s.call_courier(o.id), "rampadan kurye")
	assert_eq(o.status, Order.Status.DELIVERED, "hemen teslim")
	assert_eq(s.money - before, Delivery.payout(data, o, s.clock.minute) - data.bal_int("courier_fee"), "ücret düştü, bedel girdi")
	assert_eq(s.ramps["marti"].size(), 0, "rampadan çıktı")
	return true


func test_ramp_capacity_holds_packages_on_conveyor() -> bool:
	var s := GameState.new_game(data, 6)
	var cap := s.ramp_capacity("marti")
	for i in cap:
		s.ramps["marti"].append(-1 - i)  # rampayı sahte paketlerle doldur
	_run_minutes(s, 10)
	var o: Order = s.sorted_orders()[0]
	_pack(s, o)
	_run_minutes(s, 10)
	assert_eq(o.status, Order.Status.PACKING, "rampa doluyken bant ucunda bekler")
	assert_eq(s.conveyor.size(), 1, "bantta")
	return true


func test_packing_requires_selected_order_and_full_cart() -> bool:
	var s := GameState.new_game(data, 8)
	_run_minutes(s, 10)
	var o: Order = s.sorted_orders()[0]
	assert_true(s.begin_packing() == null, "sipariş seçilmeden paketlenmez")
	s.select_order(o.id)
	assert_eq(o.status, Order.Status.PICKING, "seçilince toplanıyor")
	assert_true(s.begin_packing() == null, "sepet eksikken paketlenmez")
	_fill_cart_for(s, o)
	var p := s.begin_packing()
	assert_true(p != null, "sepet tamamsa paketleme açılır")
	s.abort_packing(p)
	assert_eq(o.status, Order.Status.PICKING, "vazgeçince toplanıyora döner")
	return true


func test_waiting_for_stock() -> bool:
	var s := GameState.new_game(data, 2)
	_run_minutes(s, 10)
	var o: Order = s.sorted_orders()[0]
	assert_false(s.waiting_for_stock(o), "stok var")
	for sh: Shelf in s.shelves.values():
		sh.count = 0
	assert_true(s.waiting_for_stock(o), "stok bitince bekler")
	return true


func test_day_end_clears_delivered() -> bool:
	var s := GameState.new_game(data, 3)
	_run_minutes(s, 10)
	var o: Order = s.sorted_orders()[0]
	_pack(s, o)
	_run_minutes(s, s.next_pickup("marti") - s.clock.minute)
	assert_eq(s.day_stats["delivered"], 1, "1 teslim")
	s.clock.day_over = true
	s.start_next_day()
	assert_false(s.orders.has(o.id), "teslim edilen panelden kalktı")
	assert_eq(s.day_stats["delivered"], 0, "gün sayaçları sıfırlandı")
	assert_eq(s.clock.day(), 2, "2. gün")
	return true

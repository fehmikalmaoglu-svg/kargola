extends TestCase

var data := GameData.load_default()


func _rng(s: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = s
	return r


func test_data_loads() -> bool:
	assert_true(data != null, "veri yüklendi")
	assert_eq(data.boxes.size(), 3, "3 kutu boyu")
	assert_eq(data.carriers.size(), 4, "4 kargo firması")
	assert_eq(data.categories.size(), 3, "3 kategori")
	var catalog := data.products.size() - data.launch_products().size()
	assert_true(catalog >= 15 and catalog <= 20, "15–20 katalog ürünü")
	assert_eq(data.boxes[0]["id"], "small", "kutular küçükten büyüğe")
	return true


func test_same_seed_same_orders() -> bool:
	var g1 := OrderGenerator.new(data)
	var g2 := OrderGenerator.new(data)
	var r1 := _rng(42)
	var r2 := _rng(42)
	for i in 20:
		var a := g1.generate(r1, 500 + i * 30, 10)
		var b := g2.generate(r2, 500 + i * 30, 10)
		assert_eq(a.to_dict(), b.to_dict(), "sipariş %d aynı" % i)
	return true


func test_orders_respect_unlocks_and_box_limit() -> bool:
	var g := OrderGenerator.new(data)
	var r := _rng(7)
	var level1 := data.products_unlocked_at(1)
	for i in 200:
		var o := g.generate(r, 600, 1)
		assert_eq(o.carrier_id, "marti", "seviye 1'de yalnızca Martı")
		for pid: String in o.items:
			assert_true(pid in level1, "seviye 1 ürünü: %s" % pid)
		assert_true(o.deadline > o.created_at, "teslim süresi gelecekte")
	var g10 := OrderGenerator.new(data)
	for i in 500:
		var o := g10.generate(r, 600, 10)
		assert_true(o.total_units() > 0, "boş sipariş yok")
		assert_true(o.volume(data) <= data.max_box_volume(), "en büyük kutuya sığar")
	return true


func test_order_ids_increment() -> bool:
	var g := OrderGenerator.new(data)
	var r := _rng(1)
	var a := g.generate(r, 0, 1)
	var b := g.generate(r, 0, 1)
	assert_eq(b.id, a.id + 1, "numaralar artar")
	return true


func test_status_label_and_late() -> bool:
	var o := Order.new()
	o.created_at = 500
	o.deadline = 700
	assert_eq(o.status_label(600), "Yeni", "süre içinde yeni")
	assert_eq(o.status_label(701), "Gecikti", "süre geçti")
	o.status = Order.Status.DELIVERED
	o.delivered_at = 690
	assert_eq(o.status_label(800), "Teslim edildi", "teslim edildi")
	assert_false(o.is_late(800), "zamanında teslim gecikmiş sayılmaz")
	return true


func test_order_roundtrip() -> bool:
	var g := OrderGenerator.new(data)
	var o := g.generate(_rng(3), 555, 10)
	o.status = Order.Status.AT_RAMP
	var json := JSON.stringify(o.to_dict())
	var back := Order.from_dict(JSON.parse_string(json))
	assert_eq(back.to_dict(), o.to_dict(), "JSON üzerinden birebir geri gelir")
	return true


func test_payout_and_stars() -> bool:
	var o := Order.new()
	o.items = {"earbuds": 1, "mug": 2}  # 120 + 90 = 210
	o.deadline = 700
	assert_eq(o.value(data), 210, "sipariş değeri")
	assert_eq(Delivery.payout(data, o, 700), 210, "zamanında tam bedel")
	assert_eq(Delivery.payout(data, o, 701), 126, "geç teslim %60")
	assert_true(Delivery.star_delta(data, o, 701) < 0.0, "geç teslim yıldız düşürür")
	assert_near(Delivery.apply_star(4.98, 0.05), 5.0, 0.0001, "yıldız 5'te sınırlanır")
	assert_near(Delivery.apply_star(0.1, -0.25), 0.0, 0.0001, "yıldız 0'da sınırlanır")
	return true


func test_order_fits_player_cart() -> bool:
	var gen := OrderGenerator.new(data)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var cap := data.bal_int("cart_capacity")
	for lvl in [1, 3, 5, 10]:
		for i in 300:
			var o := gen.generate(rng, 500, lvl)
			assert_true(o.total_units() <= cap, "sipariş sepete sığar (%d > %d)" % [o.total_units(), cap])
	return true


func test_player_can_pick_whole_order() -> bool:
	for seed_value in 20:
		var s := GameState.new_game(data, seed_value)
		for sh: Shelf in s.shelves.values():
			sh.count = sh.capacity
		var o := s.generator.generate(s.rng, s.clock.minute, 1)
		s.orders[o.id] = o
		assert_true(s.select_order(o.id), "seçildi")
		for pid: String in o.items:
			for k in o.items[pid]:
				assert_eq(s.pick_from(s.shelves_for(pid)[0]), "ok", "sepet dolmadan alındı")
		assert_true(s.cart_covers(o), "tek seferde tamam")
	return true

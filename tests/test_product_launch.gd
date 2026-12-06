extends TestCase
## Ürün çıkarma: katalog dışı ürün, numune, lansman, sipariş havuzu, tasfiye ve kayıt.

var data := GameData.load_default()


func _state(level: int) -> GameState:
	var s := GameState.new_game(data, 3)
	s.level = level
	s.money = 100000
	return s


## Yeni oyunda boş raf yok: ilk rafı boşaltıp döndürür.
func _empty_shelf(s: GameState) -> int:
	var id: int = s.shelves.keys()[0]
	s.shelves[id].count = 0
	s.shelves[id].product_id = ""
	return id


func test_launch_products_stay_out_of_catalog() -> bool:
	var s := _state(10)
	assert_eq(data.launch_products().size(), 6, "altı ürün")
	for pid in data.launch_products():
		assert_false(pid in s.available_products(), "%s katalogda değil" % pid)
		assert_false(s.order_supply_units(pid, 10), "%s tedarik edilemez" % pid)
	return true


func test_sample_reveals_demand_next_morning() -> bool:
	var s := _state(4)
	assert_eq(ProductLaunch.can_sample(s, "thermos"), "level", "seviye 4'te kapalı")
	s.level = 5
	assert_eq(ProductLaunch.can_sample(s, "power_bank"), "level", "ürünün kendi seviyesi")
	var cost := ProductLaunch.sample_cost(s, "thermos")
	assert_eq(ProductLaunch.sample(s, "thermos"), "ok", "numune")
	assert_eq(s.money, 100000 - cost, "bedel düştü")
	assert_false(ProductLaunch.demand_known(s, "thermos"), "talep henüz bilinmiyor")
	assert_eq(ProductLaunch.can_launch(s, "thermos"), "not_tested", "numunesiz lansman yok")
	ProductLaunch.on_day_start(s)
	assert_eq(ProductLaunch.stage(s, "thermos"), ProductLaunch.TESTED, "numune geldi")
	assert_true(s.events.any(func(e: Dictionary) -> bool: return e["type"] == "launch_tested"), "olay")
	assert_eq(ProductLaunch.sample(s, "thermos"), "started", "ikinci numune yok")
	return true


func test_demand_is_deterministic_and_varied() -> bool:
	var a := _state(5)
	var b := _state(5)
	var tiers := {}
	for pid in data.launch_products():
		assert_eq(ProductLaunch.demand_tier(a, pid), ProductLaunch.demand_tier(b, pid), "aynı tohum aynı talep")
	for seed_value in range(1, 30):
		var s := GameState.new_game(data, seed_value)
		tiers[ProductLaunch.demand_tier(s, "thermos")] = true
	assert_eq(tiers.size(), 3, "tohumlar arasında üç kademe de çıkar")
	return true


func test_launch_adds_to_pool_and_orders() -> bool:
	var s := _state(6)
	s.launches["thermos"] = {"stage": ProductLaunch.TESTED}
	assert_eq(ProductLaunch.launch(s, "thermos"), "ok", "lansman")
	assert_true("thermos" in s.available_products(), "havuzda")
	assert_near(ProductLaunch.traffic(s), 0.0, 0.0001, "rafsız ürün trafik getirmez")
	var shelf := _empty_shelf(s)
	assert_true(s.assign_shelf(shelf, "thermos"), "raf atanır")
	s.shelves[shelf].add(20)
	assert_true(ProductLaunch.traffic(s) > 0.0, "rafı olan ürün sipariş sıklığı ekler")
	var seen := false
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 200:
		var o := s.generator.generate(rng, 0, s.level, true, {"thermos": 20}, {}, s.available_products(), ProductLaunch.weights(s))
		if o != null and o.items.has("thermos"):
			seen = true
			break
	assert_true(seen, "siparişlere girer")
	return true


func test_sale_counted_on_delivery() -> bool:
	var s := _state(6)
	s.launches["thermos"] = {"stage": ProductLaunch.LIVE, "live_day": s.clock.day(), "sold": 0}
	var o := Order.new()
	o.items = {"thermos": 2, "mug": 1}
	ProductLaunch.record_sale(s, o)
	assert_eq(int(s.launches["thermos"]["sold"]), 2, "satış sayıldı")
	assert_near(ProductLaunch.daily_sales(s, "thermos"), 2.0, 0.001, "günlük ortalama")
	return true


func test_drop_liquidates_stock() -> bool:
	var s := _state(6)
	s.launches["thermos"] = {"stage": ProductLaunch.LIVE, "live_day": 1, "sold": 0}
	var shelf := _empty_shelf(s)
	s.assign_shelf(shelf, "thermos")
	s.shelves[shelf].add(10)
	s.receiving.append({"product_id": "thermos", "units": 5})
	var o := Order.new()
	o.id = 99
	o.items = {"thermos": 1}
	s.orders[99] = o
	assert_eq(ProductLaunch.can_drop(s, "thermos"), "busy", "açık siparişte iken tasfiye yok")
	s.orders.erase(99)
	var before := s.money
	var refund := ProductLaunch.drop(s, "thermos")
	assert_eq(refund, floori(15 * s.unit_cost("thermos") * data.bal_float("liquidation_rate")), "15 adet yarı fiyata")
	assert_eq(s.money, before + refund, "kasaya girdi")
	assert_eq(s.shelves[shelf].product_id, "", "raf boşaldı")
	assert_eq(s.receiving_units("thermos"), 0, "mal kabul boşaldı")
	assert_false("thermos" in s.available_products(), "havuzdan çıktı")
	assert_eq(ProductLaunch.stage(s, "thermos"), ProductLaunch.TESTED, "yeniden lansman yapılabilir")
	return true


func test_survives_save_and_old_save() -> bool:
	var s := _state(6)
	s.launches = {"thermos": {"stage": ProductLaunch.LIVE, "live_day": 4, "sold": 12},
		"planner": {"stage": ProductLaunch.SAMPLE, "days_left": 1}, "phone_case": {"stage": ProductLaunch.TESTED}}
	var r := SaveGame.from_dict(data, JSON.parse_string(SaveGame.to_json(s, 1)))
	assert_true(r["ok"], "kayıt açılır")
	if r["ok"]:
		var l: GameState = r["state"]
		assert_eq(ProductLaunch.stage(l, "thermos"), ProductLaunch.LIVE, "satışta korunur")
		assert_eq(int(l.launches["thermos"]["sold"]), 12, "satış sayısı korunur")
		assert_eq(ProductLaunch.stage(l, "planner"), ProductLaunch.SAMPLE, "numune korunur")
		assert_eq(ProductLaunch.stage(l, "phone_case"), ProductLaunch.TESTED, "test korunur")
	var d: Dictionary = JSON.parse_string(SaveGame.to_json(s, 1))
	d.erase("launches")
	var r2 := SaveGame.from_dict(data, d)
	assert_true(r2["ok"] and r2["state"].launches.is_empty(), "eski kayıtta lansman yok")
	d["launches"] = {"mug": {"stage": "live"}, "thermos": {"stage": "uçuk"}, "planner": 5}
	var r3 := SaveGame.from_dict(data, d)
	assert_true(r3["ok"] and r3["state"].launches.is_empty(), "bozuk girdiler atılır")
	return true

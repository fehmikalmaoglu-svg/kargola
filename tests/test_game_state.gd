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
	assert_eq(s.grid.objects_of_kind("ramp").size(), 4, "4 rampa")
	assert_true(s.grid.unreachable_objects(s.player.cell).is_empty(), "başlangıçta her şeye yol var")
	assert_eq(s.money, data.bal_int("start_money"), "başlangıç parası")
	return true


func test_packing_upgrade_improves_time_capacity_and_costs() -> bool:
	var s := GameState.new_game(data, 82)
	s.money = 10000
	var cash := s.money
	assert_eq(s.packing_minutes(), data.bal_int("packer_minutes"), "temel paketleme süresi")
	assert_eq(s.buy_packing_upgrade(), "ok", "ilk yükseltme alınır")
	assert_eq(s.money, cash - data.bal_int("packing_upgrade_base_cost"), "bedel kasadan düşer")
	assert_eq(s.day_stats["investments"], data.bal_int("packing_upgrade_base_cost"), "yatırım rapora yazılır")
	assert_true(s.packing_minutes() < data.bal_int("packer_minutes"), "paketleme hızlanır")
	assert_eq(s.player.capacity, data.bal_int("cart_capacity") + 1, "el arabası kapasitesi artar")
	for i in 2:
		assert_eq(s.buy_packing_upgrade(), "ok", "sonraki yükseltme alınır")
	assert_eq(s.buy_packing_upgrade(), "max", "seviye sınırı uygulanır")
	return true


func test_packing_time_scales_with_order_size_and_machines() -> bool:
	var s := GameState.new_game(data, 202)
	var one := Order.new()
	one.items = {"earbuds": 1}
	var four := Order.new()
	four.items = {"earbuds": 4}
	assert_eq(s.packing_minutes(one), data.bal_int("packer_minutes"), "tek ürün temel sürede paketlenir")
	assert_true(s.packing_minutes(four) > s.packing_minutes(one), "çok ürünlü sipariş daha uzun sürer")
	s.automation.append(Automation.TAPE)
	assert_true(s.packing_minutes(four) < data.bal_int("packer_minutes") + 2, "bant makinesi iş süresini azaltır")
	return true


func test_ramp_expansion_increases_queue_capacity_and_costs() -> bool:
	var s := GameState.new_game(data, 83)
	var cid := "marti"
	var base := s.ramp_capacity(cid)
	s.money = 10000
	assert_eq(s.buy_ramp_expansion(cid), "ok", "rampa genişler")
	assert_eq(s.ramp_capacity(cid), base + data.bal_int("ramp_upgrade_capacity_bonus"), "dört paketlik yer açılır")
	assert_eq(s.day_stats["investments"], data.bal_int("ramp_upgrade_base_cost"), "yatırım gideri kaydedilir")
	for i in 2:
		assert_eq(s.buy_ramp_expansion(cid), "ok", "sonraki kapasite yatırımı alınır")
	assert_eq(s.buy_ramp_expansion(cid), "max", "rampa yükseltme sınırı uygulanır")
	return true


func test_expandable_warehouse_zone_unlocks_build_space() -> bool:
	var s := GameState.new_game(data, 81)
	assert_true(s.grid.size.y > WarehouseGrid.HALL_SIZE.y, "gridi genişleme alanlarını içerir")
	assert_eq(s.can_buy_zone("packing_annex"), "level", "seviye koşulu uygulanır")
	s.level = int(data.zones["packing_annex"]["level"])
	s.money = int(data.zones["packing_annex"]["price"])
	assert_eq(s.buy_zone("packing_annex"), "ok", "bölge satın alınır")
	assert_true(s.grid.is_unlocked(Vector2i(1, 13)), "satın alınan alan açılır")
	assert_true(s.grid.can_place("rack", Vector2i(2, 14), 0) != WarehouseGrid.PlaceResult.LOCKED_ZONE, "yeni alana raf konabilir")
	return true


func test_advertising_cost_duration_and_demand_factor() -> bool:
	var s := GameState.new_game(data, 17)
	var plan: Dictionary = data.marketing_plans[0]
	var before := s.money
	assert_eq(s.start_advertising(str(plan["id"])), "ok", "reklam başlatılır")
	assert_eq(s.money, before - int(plan["price"]), "reklam peşin ödenir")
	assert_eq(s.day_stats["marketing"], int(plan["price"]), "gider gün raporuna yazılır")
	assert_eq(s.marketing_interval_factor(), float(plan["order_interval_factor"]), "sipariş aralığı kısalır")
	assert_eq(s.start_advertising(str(plan["id"])), "active", "etkin reklam üst üste başlatılamaz")
	s.clock.day_over = true
	s.start_next_day()
	assert_eq(s.marketing_days_left, int(plan["duration_days"]) - 1, "süre gün geçişinde azalır")
	return true


func test_orders_arrive_and_respect_cap() -> bool:
	var old_cap: int = data.balance["max_open_orders"]
	data.balance["max_open_orders"] = 6
	var s := GameState.new_game(data, 5)
	_run_minutes(s, 500)
	data.balance["max_open_orders"] = old_cap
	assert_eq(s.open_order_count(), 6, "açık sipariş sınırı")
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
	s.stars = 5.0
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
	# 5 yıldızla zamanında teslim: bedel + bahşiş.
	assert_eq(s.money - before, Delivery.payout(data, o, pickup) + Reputation.tip(data, o, pickup, 5.0), "bedel kamyon anında kasaya girdi")
	assert_true(s.day_stats["tips"] > 0, "bahşiş sayıldı")
	assert_true(s.xp > 0, "deneyim kazanıldı")
	return true


func test_late_delivery_pays_less_and_drops_star() -> bool:
	var s := GameState.new_game(data, 3)
	s.stars = 3.0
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


func test_product_price_bounds_and_order_price_snapshot() -> bool:
	var s := GameState.new_game(data, 19)
	var pid := "earbuds"
	var base := data.product_price(pid)
	var order := Order.new()
	order.items[pid] = 2
	order.item_prices[pid] = base
	assert_true(s.set_product_price(pid, base * 5), "fiyat ayarlanır")
	assert_eq(s.product_price(pid), base * 2, "fiyat üst sınırda tutulur")
	assert_eq(order.value(data), base * 2, "açık sipariş eski fiyatı korur")
	var d: Dictionary = JSON.parse_string(SaveGame.to_json(s, 2))
	var restored := SaveGame.from_dict(data, d)
	assert_true(restored["ok"], "fiyatlı kayıt yüklenir")
	assert_eq((restored["state"] as GameState).product_price(pid), base * 2, "yeni fiyat kayıtta kalır")
	return true


func test_price_recommendation_tracks_stock_and_margin_floor() -> bool:
	var s := GameState.new_game(data, 204)
	var pid := "earbuds"
	var base := s.product_price(pid)
	assert_eq(s.recommended_product_price(pid), base, "orta stokta katalog fiyatı önerilir")
	for id in s.shelves_for(pid):
		s.shelves[id].count = s.shelves[id].capacity
	var high_stock := s.recommended_product_price(pid)
	assert_true(high_stock < base, "stok fazlasında fiyat düşürülür")
	for id in s.shelves_for(pid):
		s.shelves[id].count = 0
	var low_stock := s.recommended_product_price(pid)
	assert_true(low_stock > base, "stok azlığında fiyat artırılır")
	assert_true(float(low_stock - s.unit_cost(pid)) / low_stock >= 0.3, "öneri en az yüzde 30 brüt marjı korur")
	return true


func test_kargola_carrier_unlock_and_courier_fee() -> bool:
	var s := GameState.new_game(data, 21)
	s.money = 20000
	assert_eq(s.found_own_carrier("Deniz Ekspres"), "ok", "kendi kargom kurulur")
	assert_true(s.unlocked_carriers().has("kargola"), "kendi kargom anlaşmalı")
	var order := Order.new()
	order.id = 5001
	order.carrier_id = "kargola"
	order.status = Order.Status.AT_RAMP
	order.items["earbuds"] = 1
	s.orders[order.id] = order
	s.ramps["kargola"].append(order.id)
	var cash_before := s.money
	assert_true(s.call_courier(order.id), "kendi kargomda kurye çağrılır")
	assert_eq(s.money - cash_before, Delivery.payout(data, order, s.clock.minute) - 30, "kendi kurye ücreti indirimli")
	return true


func test_calendar_campaign_changes_flow_and_prices() -> bool:
	var s := GameState.new_game(data, 22)
	s.clock.minute = 9 * GameClock.MINUTES_PER_DAY + s.clock.day_start
	var campaign := s.active_campaign()
	assert_eq(campaign["id"], "black_friday", "Kara Cuma takvime göre açılır")
	assert_eq(s.campaign_product_prices()["earbuds"], roundi(s.product_price("earbuds") * 0.9), "kampanya fiyatı uygulanır")
	var saved := SaveGame.parse(data, SaveGame.to_json(s, 2))
	assert_true(saved["ok"], "kampanya gününde kayıt yüklenir")
	assert_eq((saved["state"] as GameState).active_campaign()["id"], "black_friday", "yüklemede takvim kampanyası sürer")
	s.clock.minute = 12 * GameClock.MINUTES_PER_DAY + s.clock.day_start
	assert_true(s.active_campaign().is_empty(), "kampanya bitiş gününde kapanır")
	return true


func test_courier_delivers_now_for_fee() -> bool:
	var s := GameState.new_game(data, 4)
	_run_minutes(s, 10)
	var o: Order = s.sorted_orders()[0]
	_pack(s, o)
	assert_false(s.call_courier(o.id), "bantta iken kurye çağrılamaz")
	_run_minutes(s, data.bal_int("conveyor_minutes"))
	var before := s.money
	var tip := Reputation.tip(data, o, s.clock.minute, s.stars)
	assert_true(s.call_courier(o.id), "rampadan kurye")
	assert_eq(o.status, Order.Status.DELIVERED, "hemen teslim")
	assert_eq(s.money - before, Delivery.payout(data, o, s.clock.minute) + tip - data.bal_int("courier_fee"), "ücret düştü, bedel girdi")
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


func test_floor_conveyor_layout() -> bool:
	var s := GameState.new_game(data, 1)
	var belts := s.grid.objects_of_kind("conveyor")
	assert_eq(belts.size(), 1, "yatay bant var")
	for x in range(7, 15):
		assert_false(s.grid.is_walkable(Vector2i(x, 11)), "bant (%d,11) yürünmez" % x)
	assert_eq(s.grid.size.x, WarehouseGrid.HALL_SIZE.x, "salon genişliği")
	assert_true(s.grid.size.y >= WarehouseGrid.HALL_SIZE.y, "salon başlangıç yüksekliği")
	assert_eq(s.grid.objects_of_kind("office").size(), 1, "ofis var")
	assert_eq(s.grid.objects_of_kind("sorter").size(), 1, "ayırıcı var")
	assert_eq(s.shelves.size(), GameState.START_RACK_COUNT, "başlangıç rafları")
	assert_eq(s.grid.access_cell(s.grid.objects_of_kind("table")[0]), Vector2i(5, 12), "masaya güneyden (kamera tarafından) erişilir")
	assert_true(s.grid.is_walkable(s.player.cell), "oyuncu boş karede başlar")
	assert_true(s.grid.unreachable_objects(s.player.cell).is_empty(), "her şeye yol var")
	return true


func test_old_save_gets_conveyor_and_agents_moved() -> bool:
	var s := GameState.new_game(data, 2)
	var d: Dictionary = JSON.parse_string(SaveGame.to_json(s, 1))
	var objs: Array = d["grid"]["objects"]
	for i in range(objs.size() - 1, -1, -1):
		if objs[i]["kind"] == "conveyor":
			objs.remove_at(i)
	d["player"]["cell"] = [10, 8]
	d["player"]["pos"] = [10.5, 8.5]
	var r := SaveGame.from_dict(data, d)
	assert_true(r["ok"], "yüklendi")
	var gs: GameState = r["state"]
	assert_eq(gs.grid.objects_of_kind("conveyor").size(), 1, "bant eklendi")
	assert_true(gs.grid.is_walkable(gs.player.cell), "oyuncu banttan indirildi")
	assert_true((gs.player.cell - Vector2i(10, 8)).length() <= 1.5, "en yakın kareye")
	return true


func test_order_codes_ratings_and_recent() -> bool:
	var s := GameState.new_game(data, 3)
	_run_minutes(s, 120)
	var os := s.sorted_orders()
	os.sort_custom(func(a: Order, b: Order) -> bool: return a.id < b.id)
	assert_true(os.size() >= 2, "siparişler geldi")
	assert_eq(os[0].code, "K-1-01", "ilk sipariş kodu")
	assert_eq(os[1].code, "K-1-02", "ikinci sipariş kodu")
	var o := os[0]
	assert_true(_pack(s, o), "paketlendi")
	_run_minutes(s, 900)
	assert_eq(o.status, Order.Status.DELIVERED, "teslim edildi")
	assert_true(o.rating >= 1 and o.rating <= 5, "puan verildi")
	assert_eq(s.recent[0]["code"], o.code, "son gönderilenlerde")
	var late := Order.new()
	late.deadline = 100
	assert_eq(Delivery.rating(late, 90), 5, "zamanında 5")
	assert_eq(Delivery.rating(late, 130), 4, "az gecikme 4")
	assert_eq(Delivery.rating(late, 1000), 1, "çok gecikme 1")
	return true


func test_release_order_returns_cart_to_shelves() -> bool:
	var s := GameState.new_game(data, 4)
	_run_minutes(s, 60)
	var o: Order = s.sorted_orders()[0]
	var sid: int = s.shelves.keys()[0]
	var pid := s.shelves[sid].product_id
	var before := s.stock_units(pid)
	assert_true(s.select_order(o.id), "seçildi")
	assert_eq(s.pick_from(sid), "ok", "raftan alındı")
	assert_true(s.release_order(), "bırakıldı")
	assert_eq(o.status, Order.Status.NEW, "yeniye döndü")
	assert_eq(s.active_order_id, -1, "etkin sipariş yok")
	assert_true(s.player.cart.is_empty(), "sepet boşaldı")
	assert_eq(s.stock_units(pid), before, "ürün rafına döndü")
	return true


func test_carrier_contracts() -> bool:
	var s := GameState.new_game(data, 22)
	assert_eq(s.unlocked_carriers(), ["marti"] as Array[String], "başta yalnızca Martı anlaşmalı")
	s.money = 10000
	s.stars = 2.5
	assert_eq(s.sign_contract("cinar"), "stars", "Çınar 3 yıldız ister")
	s.stars = 3.0
	assert_eq(s.sign_contract("cinar"), "ok", "şart sağlanınca anlaşılır")
	assert_eq(s.money, 8000, "anlaşma ücreti düşer")
	assert_eq(s.sign_contract("cinar"), "signed", "ikinci kez imzalanmaz")
	assert_eq(s.sign_contract("yeni"), "stars", "Şimşek 4 yıldız ister")
	s.stars = 4.2
	s.money = 5000
	assert_eq(s.sign_contract("yeni"), "money", "para yetmezse anlaşılmaz")
	assert_eq(s.sign_contract("kargola"), "own", "kendi kargomuz imzayla değil kurulumla açılır")
	assert_true("cinar" in s.unlocked_carriers() and not "yeni" in s.unlocked_carriers(), "liste anlaşmalara göre")
	return true


func test_own_carrier_name() -> bool:
	var s := GameState.new_game(data, 23)
	s.money = 9000
	assert_eq(s.found_own_carrier("  a "), "name", "ad çok kısa")
	assert_eq(s.found_own_carrier("  Deniz   Ekspres  "), "ok", "kurulur")
	assert_eq(s.money, 1000, "kuruluş ücreti 8.000")
	assert_eq(s.carrier_name("kargola"), "Deniz Ekspres", "ad temizlenip gösterilir")
	assert_eq(s.rename_own_carrier("Mavi Kargo"), "ok", "ad değiştirilir")
	assert_eq(s.carrier_name("kargola"), "Mavi Kargo", "yeni ad")
	assert_eq(s.carrier_name("marti"), "Martı Kargo", "diğer firmalar veri adıyla")
	var r := SaveGame.from_dict(data, JSON.parse_string(SaveGame.to_json(s, 1)))
	assert_true(r["ok"], "kayıt açılır")
	if r["ok"]:
		var loaded: GameState = r["state"]
		assert_eq(loaded.carrier_name("kargola"), "Mavi Kargo", "ad kayıtla korunur")
		assert_true("kargola" in loaded.contracts, "anlaşma kayıtla korunur")
	# Eski kayıt (anlaşma alanı yok): seviyesinde açık olan firmalar anlaşmalı sayılır.
	s.level = 3
	var d: Dictionary = JSON.parse_string(SaveGame.to_json(s, 1))
	d.erase("contracts")
	d.erase("own_carrier_name")
	var r2 := SaveGame.from_dict(data, d)
	assert_true(r2["ok"], "eski kayıt açılır")
	if r2["ok"]:
		var old: GameState = r2["state"]
		assert_eq(old.unlocked_carriers(), ["marti", "cinar", "kargola"] as Array[String], "seviye 3: eski açık firmalar")
		assert_eq(old.carrier_name("kargola"), "Kendi Kargom", "adsız eski kendi kargom")
	return true


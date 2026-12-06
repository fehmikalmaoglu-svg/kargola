extends TestCase
## Kurumsal sözleşmeler: kilit, teklif, kabul, sipariş akışı, başarı/bozulma, itibar kademesi ve kayıt.

var data := GameData.load_default()


func _state(level: int) -> GameState:
	var s := GameState.new_game(data, 5)
	s.level = level
	s.money = 200000
	return s


func _corporate_orders(s: GameState) -> Array[Order]:
	var out: Array[Order] = []
	for o: Order in s.orders.values():
		if o.special == Order.CORPORATE:
			out.append(o)
	return out


func test_locked_until_level_then_offers_two_deals() -> bool:
	var s := _state(7)
	Corporate.on_day_start(s)
	assert_true(s.deal_offer.is_empty(), "seviye 7'de teklif yok")
	assert_eq(Corporate.can_accept(s, 0), "locked", "kilitli")
	s.level = 8
	Corporate.on_day_start(s)
	assert_eq(s.deal_offer.size(), 2, "iki teklif")
	assert_true(str(s.deal_offer[0]["client"]) != str(s.deal_offer[1]["client"]), "farklı şirketler")
	assert_true(int(s.deal_offer[1]["orders"]) > int(s.deal_offer[0]["orders"]), "ikinci teklif daha büyük")
	assert_true(s.events.any(func(e: Dictionary) -> bool: return e["type"] == "deal_offer"), "olay yayınlandı")
	for d: Dictionary in s.deal_offer:
		assert_false(s.shelves_for(str(d["product"])).is_empty(), "rafı olan ürün istenir")
	return true


func test_deals_grow_with_tier() -> bool:
	var s := _state(8)
	var small := Corporate.make_deal(s, "A", "x", 0, false)
	s.deal_points = 14
	assert_eq(Corporate.tier(s), 4, "en üst kademe")
	assert_eq(Corporate.next_tier_points(s), -1, "sonraki kademe yok")
	var big := Corporate.make_deal(s, "A", "x", Corporate.tier(s), false)
	assert_true(int(big["orders"]) > int(small["orders"]), "sipariş sayısı büyür")
	assert_true(int(big["reward"]) > int(small["reward"]), "ödül büyür")
	assert_true(int(big["days"]) >= int(small["days"]), "süre kısalmaz")
	assert_eq(int(small["deposit"]), roundi(int(small["reward"]) * data.bal_float("deal_deposit_rate") / 50.0) * 50, "teminat ödülün oranı")
	return true


func test_accept_charges_deposit_and_spawns_corporate_orders() -> bool:
	var s := _state(8)
	Corporate.on_day_start(s)
	var offer: Dictionary = s.deal_offer[0]
	assert_eq(Corporate.accept(s, 0), "ok", "kabul")
	assert_eq(s.money, 200000 - int(offer["deposit"]), "teminat alınır")
	assert_eq(int(s.day_stats["investments"]), int(offer["deposit"]), "yatırım olarak sayılır")
	assert_true(Corporate.is_active(s), "sözleşme sürüyor")
	assert_true(s.deal_offer.is_empty(), "teklif kapandı")
	assert_eq(Corporate.can_accept(s, 0), "active", "ikinci sözleşme yok")
	Corporate.on_day_start(s)
	assert_true(s.deal_offer.is_empty(), "sözleşme sürerken teklif gelmez")
	while not s.clock.day_over:
		s.step(30.0)
	var corp := _corporate_orders(s)
	assert_true(corp.size() >= 1, "gün içinde kurumsal sipariş geldi")
	for o: Order in corp:
		assert_true(o.is_special(), "robotlar işlemez")
		assert_eq(o.items.keys(), [str(offer["product"])], "yalnız sözleşme ürünü")
		assert_true(o.code.begins_with("S-"), "S- kodlu")
	return true


func test_all_on_time_pays_reward_and_raises_reputation() -> bool:
	var s := _state(8)
	s.deal_offer = [Corporate.make_deal(s, "Atlas Market", Corporate.candidate_products(s)[0], 0, false)] as Array[Dictionary]
	Corporate.accept(s, 0)
	var d := s.deal.duplicate()
	var money0 := s.money
	for i in int(d["orders"]):
		var o := Order.new()
		o.special = Order.CORPORATE
		o.deadline = s.clock.minute + 100
		o.carrier_id = s.unlocked_carriers()[0]
		o.items = {str(d["product"]): 1}
		s.deal["spawned"] = int(s.deal["spawned"]) + 1
		s._deliver(o, s.clock.minute)
	assert_false(Corporate.is_active(s), "sözleşme bitti")
	assert_eq(s.deals_done, 1, "tamamlanan sayıldı")
	assert_eq(s.deal_points, 1, "itibar puanı")
	assert_true(s.money >= money0 + int(d["reward"]) + int(d["deposit"]), "ödül ve teminat ödendi")
	assert_eq(int(s.day_stats["deal_rewards"]), int(d["reward"]) + int(d["deposit"]), "gün raporuna yazılır")
	assert_true(s.events.any(func(e: Dictionary) -> bool: return e["type"] == "deal_done"), "olay yayınlandı")
	return true


func test_too_many_late_breaks_deal() -> bool:
	var s := _state(8)
	s.stars = 4.0
	s.deal_points = 3
	s.deal_offer = [Corporate.make_deal(s, "Mavi Ofis", Corporate.candidate_products(s)[0], 0, false)] as Array[Dictionary]
	Corporate.accept(s, 0)
	var waiting := Order.new()
	waiting.id = 9999
	waiting.special = Order.CORPORATE
	s.orders[waiting.id] = waiting
	for i in data.bal_int("deal_allowed_late") + 1:
		var o := Order.new()
		o.special = Order.CORPORATE
		o.deadline = s.clock.minute - 10
		o.carrier_id = s.unlocked_carriers()[0]
		o.items = {Corporate.candidate_products(s)[0]: 1}
		s._deliver(o, s.clock.minute)
	assert_false(Corporate.is_active(s), "sözleşme bozuldu")
	assert_eq(s.deals_failed, 1, "bozulan sayıldı")
	assert_eq(s.deal_points, 3 - data.bal_int("deal_fail_points"), "itibar düşer")
	assert_true(s.stars < 4.0, "memnuniyet düşer")
	assert_eq(waiting.special, "", "açık kurumsal sipariş sıradan siparişe döner")
	assert_true(s.events.any(func(e: Dictionary) -> bool: return e["type"] == "deal_failed" and e["reason"] == "late"), "gecikme nedeni")
	return true


func test_missing_stock_breaks_deal_on_last_day() -> bool:
	var s := _state(8)
	var pid := Corporate.candidate_products(s)[0]
	s.deal_offer = [Corporate.make_deal(s, "Kuzey Spor", pid, 0, false)] as Array[Dictionary]
	Corporate.accept(s, 0)
	for sid: int in s.shelves_for(pid):
		s.shelves[sid].count = 0
	s.receiving.clear()
	var guard := 0
	while Corporate.is_active(s) and guard < 10:
		while not s.clock.day_over:
			s.step(30.0)
		s.start_next_day()
		guard += 1
	assert_false(Corporate.is_active(s), "sözleşme sona erdi")
	assert_true(s.events.any(func(e: Dictionary) -> bool: return e["type"] == "deal_short"), "stok uyarısı")
	assert_eq(s.deals_failed, 1, "stok yetmeyince bozulur")
	return true


func test_survives_save_and_old_save() -> bool:
	var s := _state(9)
	Corporate.on_day_start(s)
	Corporate.accept(s, 1)
	s.deal_points = 4
	s.deals_done = 4
	s.deals_failed = 1
	var r := SaveGame.from_dict(data, JSON.parse_string(SaveGame.to_json(s, 1)))
	assert_true(r["ok"], "kayıt açılır")
	if r["ok"]:
		var l: GameState = r["state"]
		assert_eq(l.deal, s.deal, "süren sözleşme korunur")
		assert_eq(l.deal_points, 4, "itibar korunur")
		assert_eq(l.deals_done, 4, "tamamlanan korunur")
		assert_eq(l.deals_failed, 1, "bozulan korunur")
	var d: Dictionary = JSON.parse_string(SaveGame.to_json(s, 1))
	for k in ["deal", "deal_offer", "deal_offer_day", "deal_points", "deals_done", "deals_failed"]:
		d.erase(k)
	var r2 := SaveGame.from_dict(data, d)
	assert_true(r2["ok"] and r2["state"].deal.is_empty() and r2["state"].deal_points == 0, "eski kayıtta sözleşme yok")
	d["deal"] = {"client": "X", "product": "yok_boyle_urun"}
	d["deal_offer"] = [{"client": "Y"}, 5]
	var r3 := SaveGame.from_dict(data, d)
	assert_true(r3["ok"] and r3["state"].deal.is_empty() and r3["state"].deal_offer.is_empty(), "bozuk sözleşme atılır")
	var o := Order.new()
	o.special = Order.CORPORATE
	assert_eq(Order.from_dict(o.to_dict()).special, Order.CORPORATE, "kurumsal sipariş türü kayıtta kalır")
	return true

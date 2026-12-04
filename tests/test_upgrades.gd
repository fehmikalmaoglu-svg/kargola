extends TestCase
## Haftalık yükseltmeler: teklif, fiyat, satın alma, etkiler ve kayıt.

var data := GameData.load_default()


func _state(level: int) -> GameState:
	var s := GameState.new_game(data, 3)
	s.level = level
	s.money = 100000
	return s


func test_offer_only_on_offer_day_and_by_level() -> bool:
	var s := _state(1)
	var every := data.bal_int("upgrade_offer_every")
	assert_false(Upgrades.is_offer_day(s, every - 1), "teklif günü değil")
	assert_true(Upgrades.is_offer_day(s, every), "teklif günü")
	assert_true(Upgrades.make_offer(s, every).is_empty(), "seviye 1'de açık yükseltme yok")
	s.level = 6
	var offer := Upgrades.make_offer(s, every)
	assert_eq(offer.size(), 2, "iki seçenek")
	assert_true(offer[0] != offer[1], "seçenekler farklı")
	assert_eq(Upgrades.make_offer(s, every), offer, "aynı gün aynı teklif")
	return true


func test_price_grows_with_tier_and_level() -> bool:
	var s := _state(3)
	var p1 := Upgrades.price(s, Upgrades.BULK_SUPPLY)
	s.level = 6
	var p2 := Upgrades.price(s, Upgrades.BULK_SUPPLY)
	assert_true(p2 > p1, "seviyeyle pahalanır")
	s.upgrades[Upgrades.BULK_SUPPLY] = 1
	assert_true(Upgrades.price(s, Upgrades.BULK_SUPPLY) > p2, "kademeyle pahalanır")
	return true


func test_buy_closes_offer_and_charges() -> bool:
	var s := _state(6)
	s.upgrade_offer = [Upgrades.BULK_SUPPLY, Upgrades.BOX_DEAL] as Array[String]
	assert_eq(Upgrades.buy(s, Upgrades.LOYALTY), "not_offered", "teklifte olmayan alınmaz")
	var price := Upgrades.price(s, Upgrades.BULK_SUPPLY)
	assert_eq(Upgrades.buy(s, Upgrades.BULK_SUPPLY), "ok", "alındı")
	assert_eq(s.money, 100000 - price, "kasadan düştü")
	assert_eq(Upgrades.level_of(s, Upgrades.BULK_SUPPLY), 1, "kademe 1")
	assert_true(s.upgrade_offer.is_empty(), "teklif kapandı (iki seçenekten biri)")
	s.upgrade_offer = [Upgrades.BOX_DEAL] as Array[String]
	s.money = 10
	assert_eq(Upgrades.buy(s, Upgrades.BOX_DEAL), "money", "para yetmezse alınmaz")
	return true


func test_effects_apply() -> bool:
	var s := _state(6)
	var cost0 := s.unit_cost("mug")
	s.upgrades[Upgrades.BULK_SUPPLY] = 2
	assert_true(s.unit_cost("mug") < cost0, "toptan alım maliyeti düşürür")
	assert_near(Upgrades.factor(s, Upgrades.BULK_SUPPLY), 1.0 - 2 * float(Upgrades.info(data, Upgrades.BULK_SUPPLY)["effect"]), 0.0001, "kademe başına etki")
	s.upgrades[Upgrades.TRAINING] = 3
	var worker := {"id": 1, "role": WorkerSystem.PACKER, "packer_skill": 1, "mastery": 0}
	var o := Order.new()
	o.id = 1
	o.carrier_id = "marti"
	o.items = {"mug": 1}
	o.staged = {"mug": 1}
	o.deadline = s.clock.minute + 300
	s.orders[1] = o
	var job := WorkerSystem._start_job(s, worker)
	assert_true(int(job.get("total", 99)) < s.packing_minutes(o), "eğitim çalışanı hızlandırır")
	return true


func test_loyalty_adds_to_tip() -> bool:
	var s := _state(6)
	s.stars = 5.0
	var o := Order.new()
	o.id = 1
	o.carrier_id = "marti"
	o.items = {"mug": 2}
	o.deadline = 1000
	s.orders[1] = o
	var base := s._deliver(o, 900)
	var o2 := Order.new()
	o2.id = 2
	o2.carrier_id = "marti"
	o2.items = {"mug": 2}
	o2.deadline = 1000
	s.orders[2] = o2
	s.upgrades[Upgrades.LOYALTY] = 1
	var with_loyalty := s._deliver(o2, 900)
	assert_eq(with_loyalty - base, int(floor(o2.value(data) * float(Upgrades.info(data, Upgrades.LOYALTY)["effect"]))), "bahşişe sadakat payı")
	return true


func test_offer_and_tiers_survive_save() -> bool:
	var s := _state(6)
	s.upgrades = {Upgrades.BOX_DEAL: 2}
	s.upgrade_offer = [Upgrades.LOYALTY, Upgrades.TRAINING] as Array[String]
	s.upgrade_offer_day = 14
	var r := SaveGame.from_dict(data, JSON.parse_string(SaveGame.to_json(s, 1)))
	assert_true(r["ok"], "kayıt açılır")
	if r["ok"]:
		var l: GameState = r["state"]
		assert_eq(Upgrades.level_of(l, Upgrades.BOX_DEAL), 2, "kademe korunur")
		assert_eq(l.upgrade_offer, [Upgrades.LOYALTY, Upgrades.TRAINING] as Array[String], "teklif korunur")
		assert_eq(l.upgrade_offer_day, 14, "teklif günü korunur")
	var d: Dictionary = JSON.parse_string(SaveGame.to_json(s, 1))
	d.erase("upgrades")
	d.erase("upgrade_offer")
	d.erase("upgrade_offer_day")
	d["upgrades"] = {"yok_boyle": 3}
	var r2 := SaveGame.from_dict(data, d)
	assert_true(r2["ok"] and r2["state"].upgrades.is_empty(), "eski/bozuk kayıtta yükseltme yok")
	return true


func test_new_day_opens_offer() -> bool:
	var s := _state(6)
	var every := data.bal_int("upgrade_offer_every")
	for i in every - 1:
		while not s.clock.day_over:
			s.step(30.0)
		s.start_next_day()
	assert_eq(s.clock.day(), every, "teklif günü geldi")
	assert_eq(s.upgrade_offer.size(), 2, "teklif açıldı")
	var found := false
	for e: Dictionary in s.events:
		if str(e["type"]) == "upgrade_offer":
			found = true
	assert_true(found, "olay yayınlandı")
	return true

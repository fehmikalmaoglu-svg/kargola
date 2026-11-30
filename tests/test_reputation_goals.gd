extends TestCase

var data := GameData.load_default()


func _run_minutes(s: GameState, n: int) -> void:
	for i in n:
		s.clock.minute += 1
		s.tick(s.clock.minute)


## Gün sonuna kadar (tam dakikalarla) ilerletir; gün kapanır.
func _finish_day(s: GameState) -> void:
	while not s.clock.day_over:
		s.step(1.0)


func _order_count(stars: float, seed_value: int) -> int:
	var s := GameState.new_game(data, seed_value)
	s.stars = stars
	for sh: Shelf in s.shelves.values():
		sh.add(sh.capacity - sh.count)
	var n := 0
	for i in 600:
		s.clock.minute += 1
		s.tick(s.clock.minute)
		for e: Dictionary in s.events:
			if e["type"] == "order_new":
				n += 1
		s.events.clear()
		# Stok tükenip akışı kesmesin: gelen siparişler hemen kapatılır.
		for o: Order in s.orders.values():
			o.status = Order.Status.DELIVERED
	return n


# --- Memnuniyet ---------------------------------------------------------------------

func test_interval_factor_shape() -> bool:
	assert_near(Reputation.interval_factor(data, data.bal_float("rep_neutral")), 1.0, 0.0001, "nötrde 1")
	assert_near(Reputation.interval_factor(data, 5.0), data.bal_float("rep_interval_at_max"), 0.0001, "5 yıldız")
	assert_near(Reputation.interval_factor(data, 0.0), data.bal_float("rep_interval_at_zero"), 0.0001, "0 yıldız")
	assert_true(Reputation.interval_factor(data, 4.0) < 1.0, "yüksek yıldız: kısa aralık")
	assert_true(Reputation.interval_factor(data, 1.5) > 1.0, "düşük yıldız: uzun aralık")
	assert_true(Reputation.flow_percent(data, 5.0) > 0, "5 yıldız: akış artı")
	assert_true(Reputation.flow_percent(data, 1.0) < 0, "1 yıldız: akış eksi")
	return true


func test_high_stars_bring_more_orders() -> bool:
	var high := _order_count(5.0, 11)
	var low := _order_count(1.0, 11)
	assert_true(high > low, "5 yıldız (%d) 1 yıldızdan (%d) çok sipariş getirir" % [high, low])
	return true


func test_tips() -> bool:
	var o := Order.new()
	o.items = {"earbuds": 2}
	o.deadline = 1000
	var v := o.value(data)
	assert_eq(Reputation.tip(data, o, 900, 5.0), int(floor(v * data.bal_float("tip_high"))), "yüksek yıldız bahşişi")
	assert_eq(Reputation.tip(data, o, 900, 4.2), int(floor(v * data.bal_float("tip_mid"))), "orta bahşiş")
	assert_eq(Reputation.tip(data, o, 900, 3.0), 0, "düşük yıldızda bahşiş yok")
	assert_eq(Reputation.tip(data, o, 1001, 5.0), 0, "geç teslimde bahşiş yok")
	assert_true(Reputation.describe(data, 4.6).contains("bahşiş"), "açıklama bahşişi anlatır")
	return true


# --- Günlük hedefler ------------------------------------------------------------------

func test_goals_rotate_and_scale() -> bool:
	var g1 := DailyGoals.make(data, 1, 1)
	var g2 := DailyGoals.make(data, 2, 1)
	assert_eq(g1.size(), 2, "günde iki hedef")
	assert_true(g1[0]["kind"] != g2[1]["kind"] or g1[1]["kind"] != g2[1]["kind"], "hedefler günden güne değişir")
	assert_eq(DailyGoals.make(data, 4, 1), g1, "üç günde bir döner, aynı gün aynı hedef")
	var hi := DailyGoals.make(data, 1, 6)
	assert_true(int(hi[0]["target"]) > int(g1[0]["target"]), "seviye büyüdükçe hedef büyür")
	assert_true(int(hi[0]["money"]) > int(g1[0]["money"]), "ödül de büyür")
	var s := GameState.new_game(data, 1)
	assert_eq(s.goals.size(), 2, "yeni oyunda günün hedefleri var")
	return true


func test_goal_completes_and_rewards() -> bool:
	var s := GameState.new_game(data, 1)
	s.goals = [{"kind": DailyGoals.ON_TIME, "target": 2, "money": 150, "xp": 20, "done": false, "failed": false}]
	s.day_stats["delivered"] = 1
	DailyGoals.check(s)
	assert_false(s.goals[0]["done"], "henüz değil")
	var money0 := s.money
	var xp0 := s.xp
	s.day_stats["delivered"] = 2
	DailyGoals.check(s)
	assert_true(s.goals[0]["done"], "tamamlandı")
	assert_eq(s.money - money0, 150, "para ödülü")
	assert_eq(s.xp - xp0, 20, "XP ödülü")
	assert_eq(s.day_stats["goal_rewards"], 150, "gün raporunda sayılır")
	var found := false
	for e: Dictionary in s.events:
		found = found or e["type"] == "goal_done"
	assert_true(found, "olay yayınlandı")
	DailyGoals.check(s)
	assert_eq(s.money - money0, 150, "ödül bir kez verilir")
	return true


func test_no_late_goal() -> bool:
	var s := GameState.new_game(data, 1)
	s.goals = [{"kind": DailyGoals.NO_LATE, "target": 2, "money": 100, "xp": 10, "done": false, "failed": false}]
	s.day_stats["delivered"] = 3
	DailyGoals.check(s)
	assert_false(s.goals[0]["done"], "gecikmesizlik gün sonunda kesinleşir")
	DailyGoals.check(s, true)
	assert_true(s.goals[0]["done"], "gün sonunda tamam")
	var t := GameState.new_game(data, 1)
	t.goals = [{"kind": DailyGoals.NO_LATE, "target": 2, "money": 100, "xp": 10, "done": false, "failed": false}]
	t.day_stats["late"] = 1
	DailyGoals.check(t)
	assert_true(t.goals[0]["failed"], "gecikme olunca başarısız")
	return true


func test_unmet_goals_fail_at_day_end_and_renew() -> bool:
	var s := GameState.new_game(data, 1)
	s.tutorial_step = -1
	_finish_day(s)
	for g: Dictionary in s.goals:
		assert_true(g["done"] or g["failed"], "gün sonunda her hedef sonuçlandı")
	s.start_next_day()
	assert_eq(s.goals, DailyGoals.make(data, s.clock.day(), s.level), "yeni günün hedefleri")
	for g: Dictionary in s.goals:
		assert_false(g["done"] or g["failed"], "yeni hedefler açık")
	return true


func test_goals_round_trip() -> bool:
	var s := GameState.new_game(data, 2)
	s.goals[0]["done"] = true
	var r := SaveGame.from_dict(data, JSON.parse_string(SaveGame.to_json(s, 1)))
	assert_true(r["ok"], "yüklendi")
	assert_eq((r["state"] as GameState).goals, s.goals, "hedefler korunur")
	var d: Dictionary = JSON.parse_string(SaveGame.to_json(s, 1))
	d.erase("goals")
	d["day_stats"].erase("tips")
	var old := SaveGame.from_dict(data, d)
	assert_true(old["ok"], "hedefsiz eski kayıt yüklendi")
	var og: GameState = old["state"]
	assert_eq(og.goals.size(), 2, "eski kayda günün hedefleri üretildi")
	assert_eq(og.day_stats["tips"], 0, "eksik gün satırı sıfırla doldu")
	d["goals"] = [{"kind": "uçmak", "target": 1}]
	assert_eq((SaveGame.from_dict(data, d)["state"] as GameState).goals.size(), 2, "bozuk hedef listesi yeniden üretilir")
	return true


# --- Borç ve kilitlenme ---------------------------------------------------------------

func test_debt_interest_at_day_end() -> bool:
	var s := GameState.new_game(data, 1)
	s.tutorial_step = -1
	s.money = -1000
	s.goals = []
	_finish_day(s)
	var rent := data.bal_int("rent_per_day")
	var expected := ceili((1000 + rent) * data.bal_float("debt_interest"))
	assert_eq(s.day_stats["interest"], expected, "faiz kiradan sonraki borca işler")
	var t := GameState.new_game(data, 1)
	t.goals = []
	_finish_day(t)
	assert_eq(t.day_stats["interest"], 0, "artıdayken faiz yok")
	return true


func test_rescue_when_stuck() -> bool:
	var s := GameState.new_game(data, 1)
	for sh: Shelf in s.shelves.values():
		sh.count = 0
	s.money = 5
	assert_true(s.is_stuck(), "stok yok, para yok: kilitli")
	assert_true(s.rescue_if_stuck(), "tedarikçi veresiye gönderdi")
	assert_false(s.supply.is_empty(), "tedarik yolda")
	assert_true(s.money < 5, "bedel kasadan düştü")
	assert_false(s.is_stuck(), "artık kilitli değil")
	assert_false(s.rescue_if_stuck(), "ikinci kez gönderilmez")
	var n := 0
	for e: Dictionary in s.events:
		if e["type"] == "rescue_supply":
			n += 1
			assert_eq((e["products"] as Array).size(), data.bal_int("rescue_products"), "en ucuz birkaç ürün")
	assert_eq(n, 1, "bir olay")
	var rich := GameState.new_game(data, 1)
	for sh: Shelf in rich.shelves.values():
		sh.count = 0
	assert_false(rich.is_stuck(), "parası olan kilitli değil")
	return true


func test_late_level_content() -> bool:
	for lvl in [9, 10]:
		var u := Progression.unlocks_at(data, lvl)
		assert_false((u["products"] as Array).is_empty(), "seviye %d yeni ürün açar" % lvl)
	return true

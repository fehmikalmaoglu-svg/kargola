extends TestCase
## Geç oyun harcama yerleri: büyük yatırımlar, prestij alımları, işletme gideri, vergi, ulusal reklam ve kayıt.

var data := GameData.load_default()


func _rich(level := 10) -> GameState:
	var s := GameState.new_game(data, 1)
	s.money = 500000
	s.level = level
	return s


func test_buy_rules() -> bool:
	var s := _rich(1)
	assert_eq(Investments.can_buy(s, "yok"), "unknown", "bilinmeyen")
	assert_eq(Investments.buy(s, "solar_plant"), "level", "seviye yetmez")
	s.level = 10
	var price := int(Investments.info(data, "solar_plant")["price"])
	s.money = price - 1
	assert_eq(Investments.buy(s, "solar_plant"), "money", "para yetmez")
	assert_true(s.investments.is_empty(), "başarısız alım iz bırakmaz")
	s.money = price
	s.events.clear()
	assert_eq(Investments.buy(s, "solar_plant"), "ok", "alındı")
	assert_eq(s.money, 0, "parası düştü")
	assert_eq(int(s.day_stats["investments"]), price, "yatırım olarak yazıldı")
	assert_eq(str(s.events[0]["type"]), "investment_bought", "olay")
	s.money = price
	assert_eq(Investments.buy(s, "solar_plant"), "owned", "bir kez alınır")
	return true


func test_effects_join_research() -> bool:
	for item: Dictionary in Investments.of_kind(data, Investments.INVEST):
		var s := _rich()
		var stat := str(item["stat"])
		assert_near(Research.effect(s, stat), 0.0, 0.0001, "önce etki yok: %s" % stat)
		assert_eq(Investments.buy(s, str(item["id"])), "ok", "alındı")
		assert_near(Research.effect(s, stat), float(item["effect"]), 0.0001, "etki: %s" % stat)
	return true


func test_prestige_is_only_visual() -> bool:
	var s := _rich()
	var total := 0
	for item: Dictionary in Investments.of_kind(data, Investments.PRESTIGE):
		assert_false(item.has("stat"), "prestijin oyun etkisi yok")
		assert_eq(Investments.buy(s, str(item["id"])), "ok", "alındı")
		total += int(item["price"]) / 1000
	assert_true(total > 0, "prestij öğesi var")
	assert_eq(Investments.prestige_points(s), total, "prestij puanı")
	return true


## Verilen gelir ve seviyeyle gün sonu hesabı; [işletme gideri, vergi, kasadan düşen].
func _close(level: int, income: int, delivered: int) -> Array[int]:
	var s := _rich(level)
	s.day_stats["income"] = income
	s.day_stats["delivered"] = delivered
	var before := s.money
	Investments.close_day(s)
	var out: Array[int] = [int(s.day_stats["utilities"]), int(s.day_stats["tax"]), before - s.money]
	return out


func test_utilities_and_tax() -> bool:
	var per := data.bal_int("utility_per_order")
	var free := data.bal_int("tax_free_profit")
	var lv := data.bal_int("tax_level")
	var a := _close(lv, free + 1000 + per * 10, 10)
	assert_eq(a[0], per * 10, "teslim başına işletme gideri")
	assert_eq(a[1], roundi(1000 * data.bal_float("tax_rate")), "yalnız eşiğin üstü vergilenir")
	assert_eq(a[2], a[0] + a[1], "ikisi de kasadan düşer")
	assert_eq(_close(lv, free, 0)[1], 0, "eşikte vergi yok")
	assert_eq(_close(lv - 1, free * 5, 0)[1], 0, "düşük seviyede vergi yok")
	assert_eq(_close(lv, 0, 0)[2], 0, "boş günde gider yok")
	return true


func test_investment_does_not_reduce_tax() -> bool:
	var s := _rich()
	s.day_stats["income"] = 20000
	var plain := Investments.daily_profit(s.day_stats)
	Investments.buy(s, "green_depot")
	assert_eq(Investments.daily_profit(s.day_stats), plain, "yatırım kârdan düşülmez")
	return true


func test_national_tv_level_gate() -> bool:
	var s := _rich(9)
	assert_eq(s.start_advertising("national_tv"), "level", "seviye yetmez")
	assert_eq(s.marketing_days_left, 0, "reklam başlamadı")
	s.level = 10
	assert_eq(s.start_advertising("national_tv"), "ok", "başladı")
	return true


func test_save_round_trip() -> bool:
	var s := _rich()
	Investments.buy(s, "solar_plant")
	Investments.buy(s, "gold_sign")
	var r := SaveGame.from_dict(data, JSON.parse_string(SaveGame.to_json(s, 1)))
	assert_true(r["ok"], "kayıt açılır")
	if r["ok"]:
		assert_eq((r["state"] as GameState).investments, s.investments, "yatırımlar korunur")
	var d: Dictionary = JSON.parse_string(SaveGame.to_json(s, 1))
	d["investments"] = ["gold_sign", "gold_sign", "yok"]
	var r1 := SaveGame.from_dict(data, d)
	assert_true(r1["ok"], "bozuk liste kaydı düşürmez")
	if r1["ok"]:
		assert_eq((r1["state"] as GameState).investments.size(), 1, "tekrar ve bilinmeyen atılır")
	d.erase("investments")
	var r2 := SaveGame.from_dict(data, d)
	assert_true(r2["ok"], "eski kayıt açılır")
	if r2["ok"]:
		assert_true((r2["state"] as GameState).investments.is_empty(), "eski kayıtta yatırım yok")
	return true

extends TestCase

var data := GameData.load_default()


func test_ten_levels_and_thresholds() -> bool:
	assert_eq(Progression.max_level(data), 10, "10 seviye")
	assert_eq(Progression.level_for_xp(data, 0), 1, "0 XP = Sv 1")
	assert_eq(Progression.level_for_xp(data, data.levels[1] - 1), 1, "eşiğin altı")
	assert_eq(Progression.level_for_xp(data, data.levels[1]), 2, "eşikte Sv 2")
	assert_eq(Progression.level_for_xp(data, 999999), 10, "en fazla 10")
	for i in range(1, data.levels.size()):
		assert_true(data.levels[i] > data.levels[i - 1], "eşikler artan")
	return true


func test_unlocks_cover_all_content() -> bool:
	var products := 0
	var carriers := 0
	var zones := 0
	for lvl in range(1, 11):
		var u := Progression.unlocks_at(data, lvl)
		products += u["products"].size()
		carriers += u["carriers"].size()
		zones += u["zones"].size()
	assert_eq(products, data.product_order.size(), "her ürün bir seviyede açılır")
	assert_eq(carriers, data.carrier_order.size(), "her firma bir seviyede açılır")
	assert_eq(zones, 3, "3 satın alınabilir bölge")
	assert_true("taper" in Progression.unlocks_at(data, 4)["pieces"], "bantlama makinesi Sv 4")
	return true


func test_level_up_on_delivery_emits_event() -> bool:
	var s := GameState.new_game(data, 3)
	s.xp = data.levels[1] - 5
	s.events.clear()
	s.add_xp(10)
	assert_eq(s.level, 2, "seviye atladı")
	var found := false
	for e in s.events:
		if e["type"] == "level_up" and e["level"] == 2:
			found = true
			assert_true("cinar" in e["unlocks"]["carriers"], "Çınar açıldı")
	assert_true(found, "level_up olayı")
	assert_true("cinar" in s.unlocked_carriers(), "firma etkin")
	assert_true("towel" in data.products_unlocked_at(s.level), "yeni ürün")
	return true


func test_multi_level_jump_emits_each() -> bool:
	var s := GameState.new_game(data, 3)
	s.events.clear()
	s.add_xp(data.levels[3])
	assert_eq(s.level, 4, "Sv 4")
	var n := 0
	for e in s.events:
		if e["type"] == "level_up":
			n += 1
	assert_eq(n, 3, "her seviye için ayrı olay")
	assert_true(s.piece_unlocked("taper"), "bantlama açık")
	return true


func test_piece_locked_until_level() -> bool:
	var s := GameState.new_game(data, 3)
	assert_true(s.piece_unlocked("rack"), "raf açık")
	assert_false(s.piece_unlocked("taper"), "bantlama kilitli")
	return true


func test_buy_zone_rules() -> bool:
	var s := GameState.new_game(data, 3)
	assert_eq(s.buy_zone("nope"), "unknown")
	assert_eq(s.buy_zone("east"), "level", "seviye yetmez")
	s.add_xp(data.levels[2])
	s.money = 100
	assert_eq(s.buy_zone("east"), "money", "para yetmez")
	s.money = 2000
	var cell := Vector2i(14, 3)
	assert_false(s.grid.is_walkable(cell), "önce kapalı")
	assert_eq(s.buy_zone("east"), "ok")
	assert_eq(s.money, 500, "bedel düştü")
	assert_eq(s.day_stats["investments"], 1500, "gün raporuna yazıldı")
	assert_true(s.grid.is_walkable(cell), "bölge açıldı")
	assert_true(s.grid.find_path(s.player.cell, cell).size() > 0, "yürünebilir")
	assert_eq(s.grid.place("rack", cell, 0) > 0, true, "yeni bölgeye raf konur")
	assert_eq(s.buy_zone("east"), "owned", "ikinci kez alınmaz")
	assert_eq(s.buy_zone("south"), "level", "güney Sv 5")
	return true

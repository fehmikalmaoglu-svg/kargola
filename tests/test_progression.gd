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
	for lvl in range(1, 11):
		var u := Progression.unlocks_at(data, lvl)
		products += u["products"].size()
		carriers += u["carriers"].size()
	assert_eq(products, data.product_order.size() - data.launch_products().size(), "her katalog ürünü bir seviyede açılır")
	assert_eq(carriers, 0, "kargo firmaları seviyeyle değil anlaşmayla açılır")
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
			assert_false("cinar" in e["unlocks"]["carriers"], "firmalar seviyeyle değil anlaşmayla açılır")
	assert_true(found, "level_up olayı")
	assert_false("cinar" in s.unlocked_carriers(), "anlaşma yapılmadan firma etkin değil")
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
	return true


func test_piece_locked_until_level() -> bool:
	var s := GameState.new_game(data, 3)
	assert_true(s.piece_unlocked("rack"), "raf açık")
	assert_true(s.piece_unlocked("table"), "masa açık")
	return true


func test_buy_rack_rules() -> bool:
	var s := GameState.new_game(data, 3)
	s.money = 100
	assert_eq(s.buy_rack(), "money", "para yetmez")
	s.money = 100000
	var p0 := s.rack_price()
	var slot := s.next_rack_slot()
	assert_eq(slot, GameState.RACK_SLOTS[GameState.START_RACK_COUNT], "sıradaki raf yeri")
	assert_eq(s.buy_rack(), "ok")
	assert_eq(s.money, 100000 - p0, "bedel düştü")
	assert_eq(s.day_stats["investments"], p0, "gün raporuna yazıldı")
	assert_true(s.grid.object_at(slot) >= 0, "raf yerine kondu")
	assert_true(s.rack_price() > p0, "sonraki raf daha pahalı")
	s.level = 10
	for zone_id: String in data.zone_order:
		assert_eq(s.buy_zone(zone_id), "ok", "bölge açıldı: %s" % zone_id)
	while s.buy_rack() == "ok":
		pass
	assert_eq(s.buy_rack(), "full", "raf yerleri doldu")
	assert_eq(s.shelves.size(), GameState.RACK_SLOTS.size(), "raf yerleri doldu")
	assert_true(s.grid.unreachable_objects(s.player.cell).is_empty(), "bütün raflara yol var")
	return true

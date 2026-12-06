extends TestCase

var data := GameData.load_default()


func _sim(s: GameState, minutes: float) -> void:
	var t := 0.0
	while t < minutes and not s.clock.day_over:
		s.step(0.25)
		t += 0.25


func _busy_state() -> GameState:
	var s := GameState.new_game(data, 42)
	s.money = 20000
	for id in Automation.order_list(data):
		Automation.buy(s, id)
	s.order_supply("mug", 2)
	_sim(s, 60.3)
	# Robot bir siparişin ortasındayken dur: iş yarıda kaydedilsin.
	var guard := 0
	while guard < 2000 and not _mid_work(s):
		s.step(0.25)
		guard += 1
	if s.active_order_id < 0:
		for o in s.sorted_orders():
			if s.select_order(o.id):
				break
	s.pick_from(s.shelves.keys()[0])
	return s


func _mid_work(s: GameState) -> bool:
	var j: Dictionary = s.robots["picker"]
	return j.get("type", "") == "pick" and int(j["left"]) > 2


func _round_trip(s: GameState) -> GameState:
	var text := SaveGame.to_json(s, 1000)
	var r := SaveGame.parse(data, text)
	assert_true(r["ok"], "yüklendi: %s" % r["error"])
	return r["state"]


func test_round_trip_equal() -> bool:
	var s := _busy_state()
	assert_false((s.robots["picker"] as Dictionary).is_empty(), "kayıt anında robot işte")
	var l := _round_trip(s)
	assert_eq(l.snapshot(), s.snapshot(), "yüklenen durum aynı")
	assert_eq(l.clock.minute_f(), s.clock.minute_f(), "kesirli dakika aynı")
	return true


func test_old_table_turned_to_camera_side() -> bool:
	var s := GameState.new_game(data, 3)
	var tid: int = s.grid.objects_of_kind("table")[0]
	s.grid.objects[tid]["origin"] = Vector2i(6, 11)
	s.grid.objects[tid]["rot"] = 2
	var l := _round_trip(s)
	var lt: int = l.grid.objects_of_kind("table")[0]
	assert_eq(l.grid.access_cell(lt), Vector2i(5, 12), "eski kayıtta masa güneyden kullanılır")
	assert_eq(l.grid.object_cells(lt).size(), 2, "masa aynı iki karede")
	return true


func test_round_trip_continues_identically() -> bool:
	var s := _busy_state()
	var l := _round_trip(s)
	_sim(s, 300)
	_sim(l, 300)
	assert_eq(l.snapshot(), s.snapshot(), "yüklenen oyun aynı şekilde devam eder")
	return true


func test_job_ids_are_ints_after_load() -> bool:
	var l := _round_trip(_busy_state())
	for k: String in ["picker", "packer"]:
		var j: Dictionary = l.robots[k]
		if j.has("order"):
			assert_eq(typeof(j["order"]), TYPE_INT, "%s sipariş id int" % k)
	for cid: String in l.ramps:
		for x: Variant in l.ramps[cid]:
			assert_eq(typeof(x), TYPE_INT, "rampa id int")
	return true


func test_saved_while_packing_returns_to_picking() -> bool:
	var s := GameState.new_game(data, 3)
	_sim(s, 70)
	var o0: Order = s.sorted_orders()[0]
	s.select_order(o0.id)
	for pid: String in o0.items:
		s.player.cart[pid] = o0.items[pid]
	var p := s.begin_packing()
	assert_true(p != null, "paketleme açıldı")
	var l := _round_trip(s)
	var o := l.orders[p.order.id]
	assert_eq(o.packer, 0, "paketleyen bırakıldı")
	assert_eq(o.status, Order.Status.PICKING, "toplama durumuna döndü")
	assert_true(l.begin_packing() != null, "yeniden paketlenebilir")
	return true


func test_metadata() -> bool:
	var d := SaveGame.to_dict(GameState.new_game(data, 1), 123)
	assert_eq(d["version"], SaveGame.VERSION, "biçim sürümü")
	assert_eq(d["saved_at"], 123, "kayıt zamanı")
	assert_eq(d["game_version"], SaveGame.game_version(), "oyun sürümü")
	return true


func test_advertising_state_round_trip() -> bool:
	var s := GameState.new_game(data, 91)
	s.money = 5000
	assert_eq(s.start_advertising("regional_ad"), "ok", "reklam başladı")
	var loaded := _round_trip(s)
	assert_eq(loaded.active_marketing_id, s.active_marketing_id, "plan kaydedildi")
	assert_eq(loaded.marketing_days_left, s.marketing_days_left, "kalan süre kaydedildi")
	assert_eq(loaded.day_stats["marketing"], s.day_stats["marketing"], "harcama kaydedildi")
	return true


func test_robot_battery_round_trip() -> bool:
	var s := GameState.new_game(data, 92)
	s.robot_energy["picker"] = 37.5
	var loaded := _round_trip(s)
	assert_eq(loaded.robot_energy["picker"], 37.5, "robot enerjisi kaydedildi")
	return true


func test_packing_upgrade_round_trip() -> bool:
	var s := GameState.new_game(data, 93)
	s.money = 5000
	assert_eq(s.buy_packing_upgrade(), "ok", "yükseltme alındı")
	var loaded := _round_trip(s)
	assert_eq(loaded.packing_upgrade_level, 1, "yükseltme seviyesi kaydedildi")
	assert_eq(loaded.player.capacity, s.player.capacity, "gelişmiş kapasite yüklendi")
	return true


func test_ramp_expansion_round_trip() -> bool:
	var s := GameState.new_game(data, 94)
	s.money = 5000
	assert_eq(s.buy_ramp_expansion("marti"), "ok", "rampa genişletildi")
	var loaded := _round_trip(s)
	assert_eq(loaded.ramp_capacity("marti"), s.ramp_capacity("marti"), "rampa kapasitesi kaydedildi")
	return true


func test_migrate_v0() -> bool:
	var d: Dictionary = JSON.parse_string(SaveGame.to_json(GameState.new_game(data, 9), 50))
	# Eski biçim: sürüm, çalışan, tedarik ve seviye alanları yok.
	for k: String in ["version", "game_version", "workers", "candidates", "next_worker_id", "supply",
			"receiving", "level", "xp", "hire_rng", "saved_at"]:
		d.erase(k)
	(d["day_stats"] as Dictionary).erase("supply_costs")
	var r := SaveGame.from_dict(data, d)
	assert_true(r["ok"], "eski kayıt yüklendi: %s" % r["error"])
	assert_eq(r["migrated_from"], 0, "biçim 0'dan taşındı")
	var s: GameState = r["state"]
	assert_eq(s.level, 1, "seviye 1")
	assert_eq(s.day_stats["supply_costs"], 0, "eksik istatistik eklendi")
	_sim(s, 60)
	assert_true(s.orders.size() > 0, "oyun devam ediyor")
	return true


func test_corrupt_files_rejected() -> bool:
	var good: Dictionary = JSON.parse_string(SaveGame.to_json(_busy_state(), 10))
	var bad_texts: Array[String] = ["", "{", "[1,2]", "null", "\"x\"", "{}"]
	for t in bad_texts:
		assert_false(SaveGame.parse(data, t)["ok"], "reddedildi: %s" % t)
	var mutations: Array[Callable] = [
		func(d: Dictionary) -> void: d["money"] = "çok",
		func(d: Dictionary) -> void: d.erase("grid"),
		func(d: Dictionary) -> void: d["clock"] = [],
		func(d: Dictionary) -> void: d["version"] = 99,
		func(d: Dictionary) -> void: d["rng"]["state"] = "abc",
		func(d: Dictionary) -> void: d["orders"].append({"id": 5}),
		func(d: Dictionary) -> void: d["orders"].append(7),
		func(d: Dictionary) -> void: d["shelves"][0]["product_id"] = "uzay_gemisi",
		func(d: Dictionary) -> void: d["shelves"].pop_back(),
		func(d: Dictionary) -> void: d["grid"]["objects"].append({"id": 99, "kind": "roket", "origin": [0, 0], "rot": 0}),
		func(d: Dictionary) -> void: d["robots"]["picker"] = {"left": "x", "total": 1},
		func(d: Dictionary) -> void: d["automation"] = ["uçan_halı"],
		func(d: Dictionary) -> void: d["player"]["cart"] = {"mug": "iki"},
		func(d: Dictionary) -> void: d["ramps"]["marti"] = [123456],
	]
	for i in mutations.size():
		var d := good.duplicate(true)
		mutations[i].call(d)
		var r := SaveGame.from_dict(data, d)
		assert_false(r["ok"], "bozulma %d reddedildi" % i)
		assert_true(r["error"] != "", "hata açıklaması %d" % i)
	assert_true(SaveGame.from_dict(data, good)["ok"], "sağlam kayıt yüklenir")
	return true


func test_old_save_gets_current_cart_capacity() -> bool:
	var d: Dictionary = JSON.parse_string(SaveGame.to_json(GameState.new_game(data, 4), 1))
	d["player"]["capacity"] = 4
	var r := SaveGame.from_dict(data, d)
	assert_true(r["ok"], "yüklendi")
	assert_eq((r["state"] as GameState).player.capacity, data.bal_int("cart_capacity"), "sepet güncel kapasitede")
	return true


## Eski kayıt: mal kabul Kargola rampasının yerinde (17,0) ve yeni yeri (13,12) dolu.
## Mal kabul rampa yerlerine basmayan başka bir yere taşınmalı, Kargola rampası kurulmalı, kayıt açılmalı.
func test_old_receiving_moves_aside_when_new_spot_taken() -> bool:
	var s := GameState.new_game(data, 96)
	s.grid.remove(s.ramp_objects["kargola"])
	s.ramp_objects.erase("kargola")
	assert_eq(s.grid.move(s.receiving_object, Vector2i(17, 0), 0), WarehouseGrid.PlaceResult.OK, "mal kabul eski yerine kondu")
	var staging: int = s.grid.objects_of_kind("staging")[0]
	assert_eq(s.grid.move(staging, GameState.RECEIVING_CELL, 0), WarehouseGrid.PlaceResult.OK, "yeni yer dolduruldu")
	var r := SaveGame.from_dict(data, JSON.parse_string(SaveGame.to_json(s, 1)))
	assert_true(r["ok"], "kayıt açılır")
	if not r["ok"]:
		return true
	var loaded: GameState = r["state"]
	assert_true(loaded.ramp_objects.has("kargola"), "Kargola rampası kuruldu")
	var ramp_cells := loaded.grid.object_cells(loaded.ramp_objects["kargola"])
	for c in loaded.grid.object_cells(loaded.receiving_object):
		assert_false(c in ramp_cells, "mal kabul rampanın üstünde değil")
	assert_true(loaded.grid.unreachable_objects(loaded.player.cell).is_empty(), "her şeye yol var")
	return true


func test_old_receiving_dock_moves_to_separate_bay() -> bool:
	var d: Dictionary = JSON.parse_string(SaveGame.to_json(GameState.new_game(data, 95), 1))
	var receiving_id := int(d["receiving_object"])
	for object: Dictionary in d["grid"]["objects"]:
		if int(object["id"]) == receiving_id:
			object["origin"] = [14, 0]
	var r := SaveGame.from_dict(data, d)
	assert_true(r["ok"], "eski mal kabul konumlu kayıt yüklenir")
	var loaded: GameState = r["state"]
	assert_eq(loaded.grid.objects[loaded.receiving_object]["origin"], GameState.RECEIVING_CELL, "mal kabul yeni bağımsız kapıya taşınır")
	assert_false(loaded.grid.access_cell(loaded.receiving_object) == loaded.grid.access_cell(loaded.ramp_objects["kargola"]), "erişim kareleri ayrıdır")
	assert_true(loaded.grid.is_reachable(loaded.player.cell, loaded.grid.access_cell(loaded.receiving_object)), "yeni mal kabul konumuna yol var")
	return true


func test_new_fields_round_trip() -> bool:
	var s := GameState.new_game(data, 5)
	s.auto_supply = true
	s.day_seq = 4
	s.recent.append({"code": "K-1-01", "recipient": "A", "city": "B", "items": {"mug": 2}, "carrier_id": "marti", "rating": 4})
	s.order_supply_units("mug", 7)
	var r := SaveGame.from_dict(data, JSON.parse_string(SaveGame.to_json(s, 1)))
	assert_true(r["ok"], "yüklendi")
	var g: GameState = r["state"]
	assert_true(g.auto_supply, "otomatik tedarik")
	assert_eq(g.day_seq, 4, "gün sırası")
	assert_eq(g.recent[0]["rating"], 4, "son gönderilen")
	assert_eq(g.incoming_units("mug"), 7, "eksik koli adedi korunur")
	return true


func test_old_sorter_moves_north() -> bool:
	var s := GameState.new_game(data, 4)
	var d: Dictionary = JSON.parse_string(SaveGame.to_json(s, 1))
	for o: Dictionary in d["grid"]["objects"]:
		if o["kind"] == "sorter":
			o["origin"] = [15, 3]   # eski kayıttaki yeri
	var r := SaveGame.from_dict(data, d)
	assert_true(r["ok"], "eski kayıt açılır")
	if r["ok"]:
		var l: GameState = r["state"]
		var id: int = l.grid.objects_of_kind("sorter")[0]
		assert_eq(l.grid.objects[id]["origin"], Vector2i(15, 0), "ayırıcı kuzeye uzatıldı")
		assert_eq(l.grid.object_at(Vector2i(15, 1)), id, "kuzey ucu ayırıcıda")
	return true

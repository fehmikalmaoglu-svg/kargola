extends TestCase
## Özel siparişler (kırılgan/VIP): robot işlemez, usta çalışan ya da oyuncu yapar, primlidir.

var data := GameData.load_default()


func _order(s: GameState, id: int, special: String) -> Order:
	var o := Order.new()
	o.id = id
	o.recipient = "Ayşe Y."
	o.city = "İzmir"
	o.carrier_id = "marti"
	o.items = {"mug": 1}
	o.item_prices = {"mug": data.product_price("mug")}
	o.created_at = s.clock.minute
	o.deadline = s.clock.minute + 300
	o.special = special
	s.orders[id] = o
	return o


func test_special_kind_by_level_and_ratio() -> bool:
	var g := OrderGenerator.new(data)
	var lv := data.bal_int("special_order_level")
	assert_eq(g.special_kind(1234, lv - 1), "", "seviye altında özel sipariş yok")
	var counts := {"": 0, Order.FRAGILE: 0, Order.VIP: 0}
	for id in range(1001, 3001):
		counts[g.special_kind(id, lv)] += 1
	var ratio := float(counts[Order.FRAGILE] + counts[Order.VIP]) / 2000.0
	assert_near(ratio, data.bal_float("special_order_chance"), 0.04, "oran yaklaşık ayarlanan değer")
	assert_true(counts[Order.FRAGILE] > 0 and counts[Order.VIP] > 0, "iki tür de çıkar")
	return true


func test_special_order_pays_bonus() -> bool:
	var s := GameState.new_game(data, 1)
	var normal := _order(s, 1, "")
	var vip := _order(s, 2, Order.VIP)
	var v := normal.value(data)
	assert_eq(Delivery.payout(data, normal, 0), v, "normal sipariş primsiz")
	assert_eq(Delivery.payout(data, vip, 0), v + int(floor(v * data.bal_float("special_order_bonus"))), "özel siparişe prim")
	return true


func test_robots_skip_special_orders() -> bool:
	var s := GameState.new_game(data, 1)
	s.receiving.clear()
	var sp := _order(s, 1, Order.FRAGILE)
	assert_true(Automation._start_picker_job(s).is_empty(), "toplayıcı robot özel siparişi almaz")
	assert_eq(sp.picker, 0, "sipariş boşta kaldı")
	_order(s, 2, "")
	var job := Automation._start_picker_job(s)
	assert_eq(job.get("orders", []), [2], "normal siparişi alır")
	sp.staged = {"mug": 1}
	assert_eq(Automation._next_staged(s), null, "paketleme robotu masadaki özel siparişi almaz")
	return true


func test_only_master_workers_take_special() -> bool:
	var s := GameState.new_game(data, 1)
	_order(s, 1, Order.VIP)
	var worker := {"id": 7, "role": WorkerSystem.PICKER, "picker_skill": 1, "mastery": 0}
	assert_true(WorkerSystem._start_job(s, worker).is_empty(), "acemi çalışan özel siparişi almaz")
	worker["mastery"] = data.bal_int("special_min_mastery")
	assert_eq(int(WorkerSystem._start_job(s, worker).get("order", -1)), 1, "usta çalışan alır")
	return true


func test_special_survives_save() -> bool:
	var s := GameState.new_game(data, 1)
	_order(s, 1, Order.FRAGILE)
	var r := SaveGame.from_dict(data, JSON.parse_string(SaveGame.to_json(s, 1)))
	assert_true(r["ok"], "kayıt açılır")
	if r["ok"]:
		assert_eq(r["state"].orders[1].special, Order.FRAGILE, "özel tür korunur")
	var d := Order.new().to_dict()
	d.erase("special")
	assert_eq(Order.from_dict(d).special, "", "eski kayıtta normal")
	return true

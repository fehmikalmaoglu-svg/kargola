extends TestCase
## Bir turda birden çok sipariş toplama (Excel #6): etkin sipariş + ek siparişler, ortak sepet.

var data := GameData.load_default()


func _order(s: GameState, id: int, items: Dictionary) -> Order:
	var o := Order.new()
	o.id = id
	o.recipient = "Ayşe Y."
	o.city = "İzmir"
	o.carrier_id = "marti"
	for pid: String in items:
		o.items[pid] = int(items[pid])
	o.created_at = s.clock.minute
	o.deadline = s.clock.minute + 300
	s.orders[o.id] = o
	return o


func _fill(s: GameState, o: Order) -> void:
	for pid: String in o.items:
		var got := s.take_stock(pid, o.items[pid])
		s.player.cart[pid] = int(s.player.cart.get(pid, 0)) + got


func _pack(s: GameState) -> Order:
	var p := s.begin_packing()
	if p == null:
		return null
	p.select_box(p.recommended())
	p.tape()
	p.print_label()
	return p.order if s.put_on_conveyor(p) else null


func test_add_to_batch_limits() -> bool:
	var s := GameState.new_game(data, 1)
	var a := _order(s, 1, {"mug": 1})
	var b := _order(s, 2, {"pen_set": 1})
	var c := _order(s, 3, {"notebook": 1})
	var d := _order(s, 4, {"charger": 1})
	assert_eq(s.add_to_batch(b.id), "no_active", "etkin sipariş yokken tur olmaz")
	assert_true(s.select_order(a.id), "etkin sipariş seçildi")
	assert_eq(s.add_to_batch(b.id), "ok", "ikinci sipariş tura eklendi")
	assert_eq(b.picker, -1, "oyuncu sahiplendi (robot/çalışan almaz)")
	assert_eq(b.status, Order.Status.PICKING, "toplanıyor")
	assert_eq(s.add_to_batch(b.id), "same", "aynı sipariş iki kez eklenmez")
	assert_eq(s.add_to_batch(c.id), "ok", "üçüncü sipariş eklendi")
	assert_eq(s.add_to_batch(d.id), "full", "en çok 3 sipariş")
	assert_eq(s.picking_orders(), [1, 2, 3] as Array[int], "tur sırası")
	return true


func test_batch_respects_cart_capacity() -> bool:
	var s := GameState.new_game(data, 1)
	var a := _order(s, 1, {"mug": 2, "pen_set": 2})
	var b := _order(s, 2, {"notebook": 2, "charger": 1})
	s.select_order(a.id)
	assert_eq(s.add_to_batch(b.id), "cart", "toplam 7 adet, sepet 6")
	assert_eq(b.status, Order.Status.NEW, "eklenmeyen sipariş yeni kalır")
	return true


func test_one_trip_packs_orders_in_turn() -> bool:
	var s := GameState.new_game(data, 1)
	var a := _order(s, 1, {"mug": 1, "pen_set": 1})
	var b := _order(s, 2, {"mug": 1, "notebook": 2})
	s.select_order(a.id)
	s.add_to_batch(b.id)
	_fill(s, a)
	_fill(s, b)
	assert_true(s.cart_excess().is_empty(), "turdaki siparişlerin ürünleri fazla sayılmaz")
	assert_eq(s.cart_share(b.id), {"mug": 1, "notebook": 2}, "sepet siparişlere paylaştırılır")
	assert_eq(_pack(s), a, "önce etkin sipariş paketlenir")
	assert_eq(s.active_order_id, b.id, "sıradaki sipariş etkin oldu")
	assert_true(s.cart_covers(b), "ikinci siparişin ürünleri sepette")
	assert_eq(_pack(s), b, "ikinci sipariş aynı turda paketlenir")
	assert_eq(s.conveyor.size(), 2, "iki paket bantta")
	assert_eq(s.player.cart_units(), 0, "sepet boşaldı")
	assert_eq(s.active_order_id, -1, "tur bitti")
	return true


func test_complete_batch_order_is_packed_first() -> bool:
	var s := GameState.new_game(data, 1)
	var a := _order(s, 1, {"mug": 2})
	var b := _order(s, 2, {"pen_set": 1})
	s.select_order(a.id)
	s.add_to_batch(b.id)
	_fill(s, b)   # etkin siparişin ürünleri henüz yok
	assert_eq(_pack(s), b, "eksiksiz ek sipariş öne alınıp paketlenir")
	assert_eq(s.active_order_id, a.id, "eksik sipariş etkin kalır")
	return true


func test_release_returns_whole_batch() -> bool:
	var s := GameState.new_game(data, 1)
	var a := _order(s, 1, {"mug": 1})
	var b := _order(s, 2, {"pen_set": 1})
	var mug0 := s.stock_of("mug")
	s.select_order(a.id)
	s.add_to_batch(b.id)
	_fill(s, a)
	_fill(s, b)
	assert_true(s.release_order(), "bırakıldı")
	assert_eq(a.status, Order.Status.NEW, "etkin sipariş yeni")
	assert_eq(b.status, Order.Status.NEW, "ek sipariş yeni")
	assert_eq(b.picker, 0, "ek siparişin sahibi kalmadı")
	assert_true(s.batch.is_empty(), "tur temizlendi")
	assert_eq(s.player.cart_units(), 0, "sepet rafa döndü")
	assert_eq(s.stock_of("mug"), mug0, "stok geri geldi")
	return true


func test_stock_counts_cart_share_once() -> bool:
	var s := GameState.new_game(data, 1)
	var a := _order(s, 1, {"mug": 2})
	var b := _order(s, 2, {"mug": 3})
	var free0 := int(s.free_stock()["mug"])
	s.select_order(a.id)
	s.add_to_batch(b.id)
	_fill(s, a)
	_fill(s, b)
	assert_eq(int(s.free_stock()["mug"]), free0, "sepete alınan adetler serbest stoğu değiştirmez")
	assert_false(s.waiting_for_stock(b), "ek sipariş sepetteki payıyla stok beklemez")
	return true


func test_batch_survives_save_and_load() -> bool:
	var s := GameState.new_game(data, 1)
	var a := _order(s, 1, {"mug": 1})
	var b := _order(s, 2, {"pen_set": 1})
	s.select_order(a.id)
	s.add_to_batch(b.id)
	_fill(s, b)
	var r := SaveGame.from_dict(data, JSON.parse_string(SaveGame.to_json(s, 1)))
	assert_true(r["ok"], "kayıt açılır")
	if not r["ok"]:
		return true
	var l: GameState = r["state"]
	assert_eq(l.active_order_id, a.id, "etkin sipariş korunur")
	assert_eq(l.batch, [b.id] as Array[int], "tur korunur")
	assert_eq(l.orders[b.id].picker, -1, "ek siparişin sahibi oyuncu")
	return true

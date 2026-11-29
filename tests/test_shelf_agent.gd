extends TestCase


func test_shelf_single_product_and_capacity() -> bool:
	var s := Shelf.new(5)
	assert_eq(s.add(3), 0, "atanmamış rafa konmaz")
	assert_true(s.assign("mug"), "atandı")
	assert_eq(s.add(3), 3, "3 kabul")
	assert_false(s.assign("towel"), "doluyken başka ürün atanmaz")
	assert_eq(s.add(4), 2, "kapasite kadar kabul")
	assert_eq(s.free_space(), 0, "dolu")
	assert_true(s.take(), "1 alındı")
	assert_eq(s.count, 4, "stok 1 azaldı")
	s.count = 0
	assert_false(s.take(), "boş raftan alınmaz")
	assert_true(s.assign("towel"), "boşalınca yeniden atanır")
	return true


func test_agent_walks_path_in_game_time() -> bool:
	var a := Agent.new(Vector2i(0, 0))
	a.speed = 2.0
	var path: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0)]
	assert_true(a.follow(path), "yol alındı")
	assert_false(a.advance(1.0), "1 dk = 2 kare, varmadı")
	assert_eq(a.cell, Vector2i(2, 0), "2 kare ilerledi")
	assert_true(a.advance(1.0), "2. dakikada vardı")
	assert_eq(a.cell, Vector2i(4, 0), "hedefte")
	assert_false(a.is_moving(), "durdu")
	return true


func test_agent_movement_independent_of_step_size() -> bool:
	var path: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 2)]
	var a := Agent.new(Vector2i(0, 0))
	var b := Agent.new(Vector2i(0, 0))
	a.follow(path)
	b.follow(path)
	a.advance(0.5)
	for i in 50:
		b.advance(0.01)
	assert_near(a.pos.x, b.pos.x, 0.001, "x aynı")
	assert_near(a.pos.y, b.pos.y, 0.001, "y aynı")
	return true


func test_cart_capacity() -> bool:
	var a := Agent.new()
	a.capacity = 2
	assert_true(a.load_item("mug"), "1")
	assert_true(a.load_item("mug"), "2")
	assert_false(a.load_item("pen_set"), "dolu araba")
	assert_eq(a.cart, {"mug": 2} as Dictionary[String, int], "araba içeriği")
	return true

extends TestCase

var data := GameData.load_default()


func _order(items: Dictionary[String, int]) -> Order:
	var o := Order.new()
	o.id = 1001
	o.recipient = "Ayşe Y."
	o.city = "İzmir"
	o.carrier_id = "marti"
	o.items = items
	return o


func test_recommended_box_is_smallest_that_fits() -> bool:
	assert_eq(Packing.recommended_box(data, 0.5), "small", "0.5L küçük")
	assert_eq(Packing.recommended_box(data, 5.0), "small", "tam 5L küçük")
	assert_eq(Packing.recommended_box(data, 5.1), "medium", "5.1L orta")
	assert_eq(Packing.recommended_box(data, 40.0), "large", "40L büyük")
	assert_eq(Packing.recommended_box(data, 41.0), "", "hiçbiri yetmez")
	return true


func test_too_small_box_cannot_be_selected() -> bool:
	var p := Packing.new(data, _order({"towel": 2}))  # 6L
	assert_eq(p.recommended(), "medium", "öneri orta")
	assert_false(p.select_box("small"), "küçük kutu seçilemez")
	assert_eq(p.step, Packing.Step.EMPTY, "adım ilerlemedi")
	assert_true(p.select_box("large"), "büyük seçilebilir")
	assert_true(p.select_box("medium"), "bantlamadan önce değiştirilebilir")
	assert_eq(p.box_id, "medium", "seçili kutu")
	return true


func test_steps_only_in_order() -> bool:
	var p := Packing.new(data, _order({"earbuds": 1}))
	assert_false(p.tape(), "kutusuz bantlanmaz")
	assert_false(p.print_label(), "bantsız etiket basılmaz")
	assert_false(p.put_on_conveyor(), "etiketsiz banda konmaz")
	assert_true(p.select_box("small"), "kutu seç")
	assert_false(p.print_label(), "bant atlanamaz")
	assert_true(p.tape(), "bantla")
	assert_false(p.select_box("medium"), "bantlandıktan sonra kutu değişmez")
	assert_eq(p.label_text(), "", "etiket henüz yok")
	assert_true(p.print_label(), "etiket bas")
	assert_true(p.put_on_conveyor(), "banda koy")
	assert_eq(p.step, Packing.Step.ON_CONVEYOR, "bitti")
	assert_false(p.tape(), "tekrar bantlanmaz")
	return true


func test_label_shows_order_fields() -> bool:
	var p := Packing.new(data, _order({"mug": 1}))
	p.select_box("small")
	p.tape()
	p.print_label()
	var t := p.label_text()
	for part: String in ["1001", "Ayşe Y.", "İzmir", "Martı Kargo"]:
		assert_true(t.contains(part), "etikette %s" % part)
	return true

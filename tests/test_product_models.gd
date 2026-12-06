extends TestCase

var data := GameData.load_default()

func test_kenney_products_load_inside_display_bounds() -> bool:
	ProductModels.clear()
	for pid: String in ["keyboard", "monitor", "coffee_machine", "notebook", "lamp", "pillow", "speaker", "backpack", "planner", "smartwatch", "paint_kit", "art_markers", "towel", "earbuds", "pen_set", "mug", "desk_organizer", "power_bank", "charger", "kettle", "phone_case", "thermos", "yoga_mat"]:
		assert_true(ProductModels.has_model(pid), "%s ürün modeli tanımlı" % pid)
		var model := ProductModels.make(data, pid)
		var bounds := ProductModels.aabb_of(model)
		assert_true(bounds.size.x > 0.0 and bounds.size.y > 0.0 and bounds.size.z > 0.0, "%s ağ sınırları geçerli" % pid)
		assert_true(bounds.size.x <= ProductModels.DISPLAY_W + 0.01, "%s raf genişliğine sığar" % pid)
		assert_true(bounds.size.z <= ProductModels.DISPLAY_W + 0.01, "%s raf derinliğine sığar" % pid)
		assert_true(bounds.size.y <= ProductModels.DISPLAY_H + 0.01, "%s raf yüksekliğine sığar" % pid)
		model.free()
	ProductModels.clear()
	return true

extends TestCase


## Bölge mekanizması testleri için eski 4 bölgeli ızgara (oyunda artık tek salon var).
func _zoned() -> WarehouseGrid:
	var g := WarehouseGrid.new(Vector2i(24, 20))
	g.add_zone("start", Rect2i(0, 0, 12, 10), true)
	g.add_zone("east", Rect2i(12, 0, 12, 10), false)
	g.add_zone("south", Rect2i(0, 10, 12, 10), false)
	g.add_zone("southeast", Rect2i(12, 10, 12, 10), false)
	return g


func test_default_layout_zones() -> bool:
	var g := WarehouseGrid.create_default()
	assert_eq(g.zones.size(), 1, "tek salon")
	assert_eq(g.size, WarehouseGrid.HALL_SIZE, "22x13")
	assert_true(g.is_unlocked(Vector2i(21, 12)), "her yer açık")
	var z := _zoned()
	assert_false(z.is_unlocked(Vector2i(12, 0)), "bölge mekanizması: doğu kapalı")
	return true


func test_place_only_on_open_free_cells() -> bool:
	var g := _zoned()
	assert_eq(g.can_place("rack", Vector2i(2, 2), 0), WarehouseGrid.PlaceResult.OK, "açık bölgeye")
	var id := g.place("rack", Vector2i(2, 2), 0)
	assert_true(id > 0, "yerleşti")
	assert_eq(g.object_at(Vector2i(3, 2)), id, "2 kare kaplar")
	assert_eq(g.place("rack", Vector2i(3, 2), 0), -1, "dolu kareye konmaz")
	assert_eq(g.can_place("rack", Vector2i(3, 2), 0), WarehouseGrid.PlaceResult.OCCUPIED, "dolu")
	assert_eq(g.can_place("rack", Vector2i(11, 0), 0), WarehouseGrid.PlaceResult.LOCKED_ZONE, "yarısı kapalı bölgede")
	assert_eq(g.can_place("rack", Vector2i(-1, 0), 0), WarehouseGrid.PlaceResult.OUT_OF_BOUNDS, "ızgara dışı")
	g.unlock_zone("east")
	assert_eq(g.can_place("rack", Vector2i(11, 0), 0), WarehouseGrid.PlaceResult.OK, "bölge açılınca konur")
	return true


func test_rotation_footprint_and_access() -> bool:
	var fp := WarehouseGrid.footprint("rack", Vector2i(5, 5), 1)
	assert_true(Vector2i(5, 5) in fp and Vector2i(5, 6) in fp, "90° dönünce dikey")
	assert_eq(WarehouseGrid.access_for("rack", Vector2i(5, 5), 0), Vector2i(5, 6), "erişim önde")
	assert_eq(WarehouseGrid.access_for("rack", Vector2i(5, 5), 1), Vector2i(4, 5), "dönünce erişim yanda")
	return true


func test_move_and_remove() -> bool:
	var g := _zoned()
	var a := g.place("rack", Vector2i(1, 1), 0)
	var b := g.place("rack", Vector2i(4, 1), 0)
	assert_eq(g.move(a, Vector2i(3, 1), 0), WarehouseGrid.PlaceResult.OCCUPIED, "başkasının üstüne taşınmaz")
	assert_eq(g.object_at(Vector2i(1, 1)), a, "başarısız taşımada yerinde kalır")
	assert_eq(g.move(a, Vector2i(2, 1), 0), WarehouseGrid.PlaceResult.OK, "kendi karesiyle çakışan taşıma olur")
	assert_eq(g.object_at(Vector2i(1, 1)), -1, "eski kare boşaldı")
	assert_true(g.remove(b), "kaldırıldı")
	assert_true(g.is_walkable(Vector2i(4, 1)), "kaldırılan kare yürünebilir")
	return true


func test_path_blocked_then_reopened() -> bool:
	var g := WarehouseGrid.new(Vector2i(10, 5))
	g.add_zone("all", Rect2i(0, 0, 10, 5), true)
	var start := Vector2i(0, 2)
	var goal := Vector2i(9, 2)
	assert_true(g.is_reachable(start, goal), "başta yol var")
	# x=5 sütununu baştan sona kapat (5 kare: dikey raflar + bantlama)
	var ids: Array[int] = []
	ids.append(g.place("rack", Vector2i(5, 0), 1))
	ids.append(g.place("rack", Vector2i(5, 2), 1))
	ids.append(g.place("taper", Vector2i(5, 4), 0))
	for id in ids:
		assert_true(id > 0, "duvar parçası yerleşti")
	assert_false(g.is_reachable(start, goal), "yol kapanınca ulaşılamaz")
	assert_true(g.find_path(start, goal).is_empty(), "boş yol")
	g.remove(ids[1])
	var p := g.find_path(start, goal)
	assert_false(p.is_empty(), "yol açılınca ulaşılır")
	for c in p:
		assert_true(g.is_walkable(c), "yol yalnızca boş karelerden geçer")
	return true


func test_unreachable_objects_reported() -> bool:
	var g := WarehouseGrid.new(Vector2i(6, 3))
	g.add_zone("all", Rect2i(0, 0, 6, 3), true)
	var shelf := g.place("rack", Vector2i(4, 0), 0)  # erişim (4,1)
	assert_true(g.unreachable_objects(Vector2i(0, 1)).is_empty(), "başta hepsine ulaşılır")
	g.place("rack", Vector2i(2, 0), 1)  # (2,0),(2,1)
	var wall := g.place("taper", Vector2i(2, 2), 2)  # erişim (2,1): duvarın içinde, o da ulaşılamaz
	var bad := g.unreachable_objects(Vector2i(0, 1))
	assert_true(shelf in bad, "kapanan raf bildirilir")
	assert_true(wall in bad, "erişim karesi dolu olan makine bildirilir")
	assert_eq(bad.size(), 2, "soldaki raf ulaşılabilir kalır")
	return true


func test_no_diagonal_corner_cutting() -> bool:
	var g := WarehouseGrid.new(Vector2i(3, 3))
	g.add_zone("all", Rect2i(0, 0, 3, 3), true)
	g.place("taper", Vector2i(1, 0), 0)
	g.place("taper", Vector2i(0, 1), 0)
	assert_false(g.is_reachable(Vector2i(0, 0), Vector2i(1, 1)), "çapraz köşeden geçilmez")
	return true


func test_grid_roundtrip() -> bool:
	var g := _zoned()
	g.place("rack", Vector2i(1, 1), 0)
	g.place("table", Vector2i(6, 6), 2)
	g.unlock_zone("south")
	var back := WarehouseGrid.from_dict(JSON.parse_string(JSON.stringify(g.to_dict())))
	assert_eq(back.to_dict(), g.to_dict(), "birebir geri gelir")
	assert_eq(back.is_reachable(Vector2i(0, 0), Vector2i(5, 15)), g.is_reachable(Vector2i(0, 0), Vector2i(5, 15)), "yol bulma da aynı")
	return true


func test_orthogonal_route_has_no_diagonal_steps() -> bool:
	var s := GameState.new_game(GameData.load_default(), 1)
	var g := s.grid
	var pairs := [[Vector2i(4, 12), Vector2i(12, 3)], [Vector2i(2, 11), Vector2i(14, 6)], [Vector2i(9, 12), Vector2i(4, 2)]]
	for pr: Array in pairs:
		var raw := g.find_path(pr[0], pr[1])
		if raw.is_empty():
			continue
		var route := g.orthogonal_route(raw)
		assert_eq(route[0], raw[0], "başlangıç korunur")
		assert_eq(route[route.size() - 1], raw[raw.size() - 1], "bitiş korunur")
		var turns := 0
		for i in range(1, route.size()):
			var d: Vector2i = route[i] - route[i - 1]
			assert_eq(absi(d.x) + absi(d.y), 1, "yalnızca dik tek kare adım %s" % str(d))
			assert_true(g.is_walkable(route[i]) or i == route.size() - 1, "boş kareden geçer")
			if i >= 2 and d != route[i - 1] - route[i - 2]:
				turns += 1
		assert_true(turns <= raw.size(), "dönüş sayısı makul")
	return true


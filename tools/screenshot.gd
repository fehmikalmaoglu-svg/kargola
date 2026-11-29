## Ana sahneyi açar, bir sipariş akışını taklit eder ve ekran görüntüleri kaydeder.
## godot --path . --script res://tools/screenshot.gd -- <çıktı klasörü>
extends SceneTree


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "user://"
	var main: Node = load("res://src/game/main.tscn").instantiate()
	root.add_child(main)
	await _frames(2)   # kök ağaca ilk karede girer; main._ready ondan sonra çalışır
	var st: GameState = main.state
	st.clock.set_speed(4)
	while st.orders.size() < 3:   # birkaç sipariş gelsin (kare hızı değişken, süreye değil duruma bak)
		await process_frame
	var o: Order = st.sorted_orders()[0]
	main._on_select_order(o.id)
	await _frames(15)
	_shot(out_dir.path_join("01_orders.png"))

	# Toplamayı kısalt: ürünleri doğrudan sepete koy, karakteri masaya götür.
	for pid: String in o.items:
		st.player.cart[pid] = o.items[pid]
	var table_id: int = st.grid.objects_of_kind("table")[0]
	main._play_click(st.grid.object_cells(table_id)[0])
	for i in 400:
		await process_frame
		if not st.player.is_moving():
			break
	await _frames(10)
	var p: Packing = main._packing.packing
	if p == null:
		print("paketleme açılmadı: ", o.status_label(st.clock.minute))
	else:
		p.select_box(p.recommended())
		main._packing.refresh()
		await _frames(5)
		_shot(out_dir.path_join("02_packing.png"))
		main._packing._on_tape()
		main._packing._on_label()
		await _frames(5)
		_shot(out_dir.path_join("03_label.png"))
		main._packing._on_send()
		await _frames(50)
		_shot(out_dir.path_join("04_belt.png"))
	print("status=", o.status_label(st.clock.minute), " money=", st.money, " ramp=", st.ramps["marti"])
	quit(0)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(path: String) -> void:
	root.get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)

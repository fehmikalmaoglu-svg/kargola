## Yeni arayüzün bütün pencerelerini gerçek sahnede açıp kapatır (hata çıkıyor mu).
## Pencere açılmadan (başsız) çalışır, oyuncunun kaydına dokunmaz.
## godot --headless --path . --script res://tools/verify_ui.gd
## Pencereli çalıştırılırsa (--headless olmadan) user://_verify_ui_*.png ekran görüntüleri kaydeder.
extends SceneTree

const PFX := "user://_verify_ui"

var _shots := false


func _initialize() -> void:
	SaveIO.prefix = PFX
	SaveIO.pending_new_game = true
	_shots = DisplayServer.get_name() != "headless"
	var main: Node = load("res://src/game/main.tscn").instantiate()
	root.add_child(main)
	await _frames(3)
	# Yeni oyun profil ekranıyla açılır: oyuncu gibi ad yazıp başlat (yoksa ekran görüntülerini kapatır).
	main._profile_screen._name.text = "Deniz Kaya"
	main._profile_screen._on_name_changed("Deniz Kaya")
	main._profile_screen._on_start()
	await _frames(3)
	if main._tutorial_card.visible:
		main._tutorial_card.skip_pressed.emit()
	var st: GameState = main.state
	await _shot("hud")

	for tab in 4:
		main._open_management(tab)
		await _frames(2)
		print("tab ", tab, " visible=", main._management.tabs[tab].visible, " summary='", main._management._summary.text, "'")
		await _shot("tab%d" % tab)
	main._management.close_window()
	st.money = maxi(st.money, 10000)
	st.order_supply_units("mug", 5)
	main._top_bar.refresh()
	print("supply card visible=", main._top_bar._supply_card.visible, " text='", main._top_bar._supply_time.text, "'")
	var rk := -1
	for sid: int in st.shelves:
		if st.shelves[sid].is_assigned() and st.shelves[sid].count > 0:
			rk = sid
	if rk >= 0:
		st.pick_from(rk)
		main._refresh_ui()
		await _frames(1)
		print("excess=", st.cart_excess(), " putback=", st.put_back_excess())
	print("closed: any tab visible=", main._management.tabs.any(func(t: Control) -> bool: return t.visible))

	# Raflar sekmesi: sıradaki yere raf satın al, sahnede görünür
	st.money = 5000
	main._open_management(2)
	await _frames(1)
	var rt: RackTab = main._rack_tab
	print("racks tab: summary='", rt._summary.text, "' price='", rt._price.text, "' slots=", rt._slots.get_child_count())
	var slot := st.next_rack_slot()
	rt._buy.pressed.emit()
	await _frames(1)
	main._process(0.05)
	var new_id: int = st.grid.object_at(slot)
	print("  bought: id=", new_id, " visual=", main._visuals.has(new_id), " summary='", rt._summary.text, "' msg='", main._message.text, "'")
	main._management.close_window()
	# Ofise tıklamak Depo yönetimini açar
	main._play_click(GameState.OFFICE_CELL + Vector2i(1, 1))
	print("office click: management=", main._management.visible)
	main._management.close_window()
	# Sahnedeki ekranlar
	await _frames(2)
	print("screens: board=", main._board != null, " rows visible=", main._board._rows.filter(func(r: Dictionary) -> bool: return (r["panel"] as Control).visible).size(),
		" clock='", main._board._clock.text, "' table idle=", main._table_screen._idle.visible, " '", main._table_screen._ready_count.text, "'")
	for rid: int in st.shelves:
		var sh: Shelf = st.shelves[rid]
		var meshes: int = main._visuals[rid].find_children("*", "MeshInstance3D", true, false).size()
		print("  rack ", sh.product_id, " count=", sh.count, " model=", ProductModels.has_model(sh.product_id), " meshes=", meshes,
			" card='", (main._visuals[rid].find_child("CardText", true, false) as Label3D).text.replace("
", " "), "'")
	print("  walls=", main._building._sides.size(), " lamps=", main._building._lights.size(), " sorter paddles=",
		main._visuals[grid_first(main, "sorter")].find_children("Paddle_*", "", true, false).size())

	main._toggle_settings()
	await _frames(1)
	print("settings=", main._settings.visible)
	await _shot("settings")
	main._toggle_settings()
	main._toggle_sound()
	print("muted=", main._top_bar.muted, " bus=", AudioServer.is_bus_mute(0))
	main._toggle_sound()

	# Bir siparişi doğrudan sepete koyup paketleme ekranını aç.
	while st.orders.is_empty():
		st.tick(st.clock.minute + 1)
		st.clock.minute += 1
	var o: Order = st.orders.values()[0]
	st.select_order(o.id)
	for pid: String in o.items:
		st.player.cart[pid] = o.items[pid]
	main._refresh_ui()
	await _frames(1)
	await _shot("orders")
	var row: Dictionary = main._orders._rows[o.id]
	print("order card: head='", (row["head"] as Label).text, "' status='", (row["status"] as Label).text,
		"' action='", (row["action"] as Button).text, "' disabled=", (row["action"] as Button).disabled,
		" secondary='", (row["secondary"] as Button).text, "'")
	main._go_to_table()
	print("go to table: moving=", st.player.is_moving(), " pending=", main._pending)
	st.player.stop()
	main._pending = {}
	main._refresh_ui()
	print("table screen: busy=", main._table_screen._busy.visible, " code='", main._table_screen._code.text, "' next='", main._table_screen._next.text, "' box='", main._table_screen._box.text, "'")
	main._try_open_packing()
	await _frames(1)
	var ps: PackingScreen = main._packing
	print("packing visible=", ps.visible, " sub='", ps._sub.text, "' step0='", ps._steps[0].text, "'")
	await create_timer(1.0).timeout
	var cam: Camera3D = main._cam.camera
	var scr: Node3D = main._table_screen
	var vp := main.get_viewport().get_visible_rect().size
	var top_h: float = main._top_bar.get_global_rect().end.y * main.get_tree().root.content_scale_factor
	var ys: Array[float] = []
	for c in [Vector3(-0.31, 0.25, 0), Vector3(0.31, 0.25, 0), Vector3(-0.31, -0.25, 0), Vector3(0.31, -0.25, 0)]:
		ys.append(cam.unproject_position(scr.to_global(c)).y)
	var box_y := cam.unproject_position(main._pack_view.focus_point()).y
	print("pack box screen y=%.0f (%.0f%% of height)" % [box_y, 100.0 * box_y / vp.y])
	var pr := ps.get_global_rect()
	print("pack monitor screen y=%.0f..%.0f  top bar ends=%.0f  viewport h=%.0f  packing panel=%s  monitor fully visible=%s" % [
		ys.min(), ys.max(), top_h, vp.y, pr, ys.min() >= top_h and ys.max() <= vp.y])
	var pv: PackView = main._pack_view
	print("  close-up: cam focused=", main._cam.focused, " view=", snappedf(main._cam.view_size, 0.1), " items=", pv._items.size(), " box=", pv._box != null, " modal a=", main._modal.color.a, " dock bottom=", ps.anchor_top)
	ps._choose_box(ps.packing.recommended())
	await _frames(1)
	await create_timer(1.2).timeout
	var inside := 0
	for it: Node3D in pv._items:
		var bb := ProductModels.aabb_of(it)
		var lo := it.position + bb.position * it.scale.x - PackView.BOX_POS
		var hi := lo + bb.size * it.scale.x
		var half := pv._box_size * 0.5
		if lo.x >= -half.x and hi.x <= half.x and lo.z >= -half.z and hi.z <= half.z and hi.y <= pv._box_size.y + 0.002:
			inside += 1
	print("  items inside box: ", inside, "/", pv._items.size())
	print("  box: ", pv._box != null, " size=", pv._box_size.snappedf(0.01), " flaps=", pv._flaps.size(), " tape=", pv._tape.visible)
	ps._on_tape()
	await _frames(1)
	print("  taped: tape=", pv._tape.visible, " flap0 target closed key=", pv._key)
	ps._on_label()
	await _frames(1)
	print("  labeled: label=", pv._label.visible, " text='", (pv._label.get_node("Code") as Label3D).text, " / ", (pv._label.get_node("To") as Label3D).text, " bars=", pv._label.get_node("Bars").get_child_count(), "'")
	print("  steps: ", ps._steps.map(func(l: Label) -> String: return l.text), " label='", ps._label_preview.text, "'")
	await _shot("packing")
	main._refresh_ui()
	print("  table screen next='", main._table_screen._next.text, "'")
	ps._on_send()
	await _frames(1)
	var path: PackedVector3Array = main._belt_path(o.carrier_id)
	print("  belt path: ", path.size(), " pts, end=", path[path.size() - 1].snappedf(0.1))
	print("  after send visible=", ps.visible, " cam focused=", main._cam.focused, " pack_view=", main._pack_view)
	main._refresh_ui()
	print("  after send status='", (row["status"] as Label).text, "'")
	# Siparişi bırak: yeni bir sipariş seç, bir ürün al, bırak
	while st.orders.values().filter(func(x: Order) -> bool: return x.status == Order.Status.NEW).is_empty():
		st.tick(st.clock.minute + 1)
		st.clock.minute += 1
	var o2: Order = st.orders.values().filter(func(x: Order) -> bool: return x.status == Order.Status.NEW)[0]
	st.select_order(o2.id)
	main._on_release_order()
	print("release: status=", o2.status, " active=", st.active_order_id, " msg='", main._message.text, "'")
	st.auto_supply = true
	main._open_management(0)
	await _frames(1)
	print("stock auto toggle=", main._stock._auto.button_pressed, " rows=", main._stock._product_rows.size())
	main._management.close_window()

	# Otomasyon sekmesi: sırayla satın alma, makineli paketleme, robotlar sahnede
	st.money = 20000
	main._open_management(1)
	await _frames(1)
	var ap: AutomationPanel = main._automation_panel
	var tape_btn: Button = ap._rows[Automation.TAPE]["button"]
	var pick_btn: Button = ap._rows[Automation.PICKER]["button"]
	print("auto tab: tape='", tape_btn.text, "' disabled=", tape_btn.disabled, " picker='", pick_btn.text, "' disabled=", pick_btn.disabled)
	tape_btn.pressed.emit()
	(ap._rows[Automation.LABEL]["button"] as Button).pressed.emit()
	await _frames(1)
	print("  after buy: owned=", st.automation, " tape visible=", tape_btn.visible, " picker='", pick_btn.text, "' disabled=", pick_btn.disabled)
	await _shot("automation")
	main._management.close_window()
	while st.orders.values().filter(func(x: Order) -> bool: return x.status == Order.Status.NEW and not st.waiting_for_stock(x)).is_empty():
		st.tick(st.clock.minute + 1)
		st.clock.minute += 1
	var o3: Order = st.orders.values().filter(func(x: Order) -> bool: return x.status == Order.Status.NEW and not st.waiting_for_stock(x))[0]
	st.select_order(o3.id)
	for pid: String in o3.items:
		st.player.cart[pid] = o3.items[pid]
	main._try_open_packing()
	await _frames(1)
	print("  machine packing: tape btn='", ps._tape.text, "'")
	ps._choose_box(ps.packing.recommended())
	await _frames(1)
	print("  after box: visible=", ps.visible, " on_conveyor=", st.on_conveyor(o3.id))
	Automation.buy(st, Automation.PICKER)
	Automation.buy(st, Automation.PACKER)
	for i in 40:
		st.clock.minute += 1
		st.tick(st.clock.minute)
		main._process(0.05)
	await _frames(2)
	print("  robots: nodes=", main._robot_nodes.keys(), " picker job=", st.robots["picker"].get("type", "-"), " packer job=", st.robots["packer"].get("type", "-"))
	await _shot("robots")

	# Görsel: koridorlar, dış çizgi, gün ışığı ve lambalar
	await _frames(1)
	var floor_labels: Array = main._aisles.get_children().filter(func(n: Node) -> bool: return n is Label3D)
	print("visual: aisle nodes=", main._aisles.get_child_count(), " labels=", floor_labels.map(func(l: Label3D) -> String: return l.text))
	var rack_id: int = grid_first(main, "rack")
	main._set_outline(rack_id)
	var mis: Array = main._visuals[rack_id].find_children("*", "MeshInstance3D", true, false)
	print("  outline on rack=", main._outlined == rack_id, " overlay=", mis.size() > 0 and (mis[0] as MeshInstance3D).material_overlay != null)
	main._set_outline(-1)
	print("  outline cleared=", mis.size() > 0 and (mis[0] as MeshInstance3D).material_overlay == null)
	var m0 := st.clock.minute
	for mm: int in [480, 720, 1110, 1185]:
		st.clock.minute = st.clock.day() * 1440 + mm
		main._update_daylight()
		var lit: int = main._building._lights.filter(func(l: Light3D) -> bool: return l.visible).size()
		print("  %02d:%02d sun=%.2f amb=%.2f sky=%s lamps on=%d/%d" % [mm / 60, mm % 60, main._sun.light_energy, main._env.ambient_light_energy, main._env.background_color.to_html(false), lit, main._building._lights.size()])
	st.clock.minute = m0
	main._update_daylight()

	main._show_message("Deneme mesajı", 2.0)
	await _frames(1)
	print("message visible=", main._message.visible)
	main._report.show_report()
	await _frames(1)
	print("report title='", main._report._title.text, "' net='", main._report._net.text, "'")
	await _shot("report")
	main._report.visible = false
	main._info.show_info("Seviye 2!", "Yeni ürünler: Deneme")
	await _frames(1)
	await _shot("info")
	main._info._on_close()

	for suf in [".json", ".bak.json"]:
		if FileAccess.file_exists(PFX + suf):
			DirAccess.remove_absolute(PFX + suf)
	main._set_speed(2)
	main._open_pause()
	await _frames(2)
	print("pause: visible=", main._pause.visible, " speed=", main.state.clock.speed)
	await _shot("pause")
	main._close_pause()
	print("resume: visible=", main._pause.visible, " speed=", main.state.clock.speed)
	print("verify_ui bitti")
	main.queue_free()
	await _frames(2)
	quit()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	if not _shots:
		return
	await _frames(2)
	var img := root.get_texture().get_image()
	img.save_png("user://_verify_ui_%s.png" % name)


func grid_first(main: Node, kind: String) -> int:
	var ids: Array = main.grid.objects_of_kind(kind)
	return ids[0] if not ids.is_empty() else -1

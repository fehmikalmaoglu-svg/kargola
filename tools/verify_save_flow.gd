## Kayıt, çevrimdışı rapor, seviye ve bölge akışını gerçek sahne üzerinden başsız dener.
## Oyuncunun kaydına dokunmaz (ayrı dosya öneki kullanır).
## godot --headless --path . --script res://tools/verify_save_flow.gd
extends SceneTree

const PFX := "user://_verify_save"


func _clean() -> void:
	for suf in [".json", ".bak.json", ".corrupt.json"]:
		if FileAccess.file_exists(PFX + suf):
			DirAccess.remove_absolute(PFX + suf)


func _open() -> Node:
	var main: Node = load("res://src/game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	return main


func _close(main: Node) -> void:
	main.queue_free()
	await process_frame


func _initialize() -> void:
	SaveIO.prefix = PFX
	_clean()
	print("path=", SaveIO.LOCAL_PATH)

	# 1) İlk açılış: yeni oyun, hemen kaydedildi
	var main: Node = await _open()
	var st: GameState = main.state
	print("1 msg='", main._message.text, "' saved=", FileAccess.file_exists(SaveIO.LOCAL_PATH))
	st.money = 20000
	for aid in Automation.order_list(st.data):
		Automation.buy(st, aid)
	st.clock.set_speed(4)
	var frames := 0
	while st.day_stats["delivered"] < 3 and frames < 100000:
		await process_frame
		frames += 1
	print("2 delivered=", st.day_stats["delivered"], " money=", st.money, " xp=", st.xp, " lvl=", st.level, " t=", st.clock.time_text())
	var money_before := st.money
	var minute_before := st.clock.minute
	main._save_now()
	print("  settings label='", main._settings._last.text, "'")
	await _close(main)

	# 2) 3 saat önce kaydedilmiş gibi yap → sen yokken raporu
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveIO.LOCAL_PATH))
	d["saved_at"] = SaveIO.now() - 3 * 3600
	var f := FileAccess.open(SaveIO.LOCAL_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	main = await _open()
	st = main.state
	print("  file speed=", d["clock"]["speed"], " info_speed=", main._info_speed)
	print("3 msg='", main._message.text, "' minute same=", st.clock.minute == minute_before, " money ", money_before, " -> ", st.money)
	print("  info visible=", main._info.visible, " title='", main._info._title.text, "' speed=", st.clock.speed)
	print("  body:\n", main._info._body.text)
	main._info._on_close()
	await process_frame
	print("  after close: visible=", main._info.visible, " modal=", main._modal.visible, " speed=", st.clock.speed)
	# Açılışta hemen kaydedildi mi (ikinci kez sayılmasın)?
	var d2: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveIO.LOCAL_PATH))
	print("  resaved recent=", SaveIO.now() - int(d2["saved_at"]) < 10)

	# 3) Seviye atlama penceresi
	st.add_xp(Progression.xp_for_level(st.data, 4) - st.xp)
	await process_frame
	await process_frame
	print("4 lvl=", st.level, " info='", main._info._title.text, "' visible=", main._info.visible)
	print("  body:\n", main._info._body.text)
	main._info._on_close()
	await process_frame
	main._refresh_ui()
	print("  top level='", main._top_bar._level.text, "' table btn='", main._piece_buttons[1].text, "' auto=", main.state.automation.size())

	# 4) Depo paneli ve bölge satın alma
	main._open_management(3)
	st.money = 2000
	main._depot.refresh()
	var row: Dictionary = main._depot._zone_rows["east"]
	print("5 depot visible=", main._depot.visible, " title='", main._depot._title.text, "' xp='", main._depot._xp_text.text, "'")
	print("  next='", main._depot._next_body.text.replace("\n", " | "), "'")
	print("  east status='", (row["status"] as Label).text, "' btn disabled=", (row["button"] as Button).disabled,
		" south='", (main._depot._zone_rows["south"]["status"] as Label).text, "'")
	var floors_before: int = main._floor_root.get_child_count()
	main._depot._on_buy("east")
	await process_frame
	await process_frame
	print("  bought: money=", st.money, " walkable=", st.grid.is_walkable(Vector2i(14, 3)),
		" floor nodes ", floors_before, "->", main._floor_root.get_child_count(), " msg='", main._message.text, "'")
	main._toggle_settings()
	print("  panels: depot=", main._depot.visible, " settings=", main._settings.visible)
	for b: Node in main._settings.find_children("*", "Button", true, false):
		if (b as Button).text.strip_edges() == "Şimdi kaydet":
			(b as Button).pressed.emit()
	print("  save button msg='", main._message.text, "' last='", main._settings._last.text, "'")

	# 5) Bozuk içe aktarma reddedilir
	main._on_imported("{bozuk")
	await process_frame
	print("6 import bad: info='", main._info._title.text, "' body='", main._info._body.text.replace("\n", " "), "'")
	main._info._on_close()
	main._save_now()
	var good := FileAccess.get_file_as_string(SaveIO.LOCAL_PATH)
	await _close(main)

	# 6) Geçerli içe aktarma (sahne yeniden açılınca bekleyen metinle)
	SaveIO.pending_text = good
	main = await _open()
	print("7 import ok msg='", main._message.text, "' lvl=", main.state.level, " east=", main.state.zone_owned("east"))
	await _close(main)

	# 7) Bozuk otomatik kayıt: yedekten açılır; yedek de yoksa yeni oyun
	f = FileAccess.open(SaveIO.LOCAL_PATH, FileAccess.WRITE)
	f.store_string("{\"version\": 1, \"money\": \"x\"}")
	f.close()
	main = await _open()
	print("8 corrupt main msg='", main._message.text, "' lvl=", main.state.level, " corrupt kept=", FileAccess.file_exists(SaveIO.CORRUPT_PATH))
	await _close(main)
	f = FileAccess.open(SaveIO.LOCAL_PATH, FileAccess.WRITE)
	f.store_string("çöp")
	f.close()
	DirAccess.remove_absolute(SaveIO.BACKUP_PATH)
	main = await _open()
	print("9 corrupt both msg='", main._message.text, "' lvl=", main.state.level)
	await _close(main)

	# 8) Gün bitmişken kaydedilen oyun raporla açılır
	main = await _open()
	st = main.state
	st.clock.set_speed(4)
	while not st.clock.day_over:
		st.step(0.25)
	await process_frame
	main._save_now()
	await _close(main)
	main = await _open()
	await process_frame
	print("10 day_over load: report=", main._report.visible, " day_over=", main.state.clock.day_over)
	main._report._on_confirm()
	await process_frame
	print("  after confirm: day=", main.state.clock.day(), " time=", main.state.clock.time_text())
	await _close(main)

	# 9) Yeni oyun isteği
	SaveIO.pending_new_game = true
	main = await _open()
	print("11 new game msg='", main._message.text, "' day=", main.state.clock.day(), " lvl=", main.state.level)
	await _close(main)
	_clean()
	quit(0)

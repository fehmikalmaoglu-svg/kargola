## Günlük hedefler, memnuniyet ve borç arayüzünü görüntüler: hedef kartı (biri tamam), memnuniyet
## açıklaması, borçlu gün sonu raporu ve tedarikçi desteği penceresi.
## Oyuncunun kaydına dokunmaz (ayrı kayıt adı). godot --path . --script res://tools/goals_shots.gd -- <klasör>
extends SceneTree


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "user://"
	SaveIO.prefix = "user://_goals_shots"
	SaveIO.pending_new_game = true
	var main: Node = load("res://src/game/main.tscn").instantiate()
	root.add_child(main)
	await _frames(20)
	main._profile_screen._name.text = "Deniz Kaya"
	main._profile_screen._on_name_changed("Deniz Kaya")
	main._profile_screen._on_start()
	await _frames(5)
	var st: GameState = main.state
	main._tutorial_card.skip_pressed.emit()
	# Bir hedef tamam, biri yolda.
	st.day_stats["delivered"] = 6
	st.day_stats["income"] = 340
	DailyGoals.check(st)
	st.events.clear()
	main._refresh_ui()
	await _frames(20)
	_shot(out_dir.path_join("01_goals_card.png"))
	print("goals=", st.goals)
	print("stars tooltip:\n", Reputation.describe(st.data, st.stars))

	# Borçlu gün sonu.
	st.money = -650
	st.stars = 2.4
	st.day_stats["late"] = 2
	st.clock.minute = (st.clock.day() - 1) * GameClock.MINUTES_PER_DAY + st.clock.day_end - 1
	st.clock.set_speed(1)
	while not st.clock.day_over:
		await process_frame
	await _frames(20)
	_shot(out_dir.path_join("02_day_report_debt.png"))
	print("money=", st.money, " interest=", st.day_stats["interest"])

	# Kilitlenme: yeni günde tedarikçi desteği.
	for sh: Shelf in st.shelves.values():
		sh.count = 0
	st.orders.clear()
	st.receiving.clear()
	st.supply.clear()
	main._report._on_confirm()
	await _frames(30)
	_shot(out_dir.path_join("03_rescue.png"))
	print("supply=", st.supply, " money=", st.money)
	for f in ["", ".bak.json"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveIO.prefix + (".json" if f == "" else f)))
	quit(0)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(path: String) -> void:
	root.get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)

## Yeni oyuncu akışını görüntüler: profil ekranı, kadın karakter seçimi, öğretici kartı ve tabela.
## Oyuncunun kaydına dokunmaz (ayrı kayıt adı). godot --path . --script res://tools/profile_shots.gd -- <klasör>
extends SceneTree


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "user://"
	SaveIO.prefix = "user://_profile_shots"
	SaveIO.pending_new_game = true
	var main: Node = load("res://src/game/main.tscn").instantiate()
	root.add_child(main)
	await _frames(20)
	var ps: ProfileScreen = main._profile_screen
	print("profile visible=", ps.visible, " speed=", main.state.clock.speed)
	ps._name.text = "Ayşe Yılmaz"
	ps._on_name_changed(ps._name.text)
	ps._select("female")
	await _frames(20)
	_shot(out_dir.path_join("01_profile.png"))
	ps._on_start()
	await _frames(5)
	var st: GameState = main.state
	print("profile=", st.profile.to_dict(), " tutorial=", st.tutorial_step, " speed=", st.clock.speed)
	await _frames(20)
	_shot(out_dir.path_join("02_welcome.png"))
	main._tutorial_card.next_pressed.emit()
	main._tutorial_card.next_pressed.emit()
	st.clock.set_speed(4)
	while st.orders.is_empty():
		await process_frame
	await _frames(20)
	_shot(out_dir.path_join("03_first_order.png"))
	print("step=", Tutorial.current(st).get("id", "-"))
	# Tabela ve kadın karakter yakından
	main._cam.position = Vector3(11.5, 0, 2.0)
	main._cam.set_view_size(7.0)
	await _frames(20)
	_shot(out_dir.path_join("04_close.png"))
	for f in ["", ".bak.json"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveIO.LOCAL_PATH + f))
	quit(0)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(path: String) -> void:
	root.get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)

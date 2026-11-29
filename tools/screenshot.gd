## Ana sahneyi açar, bir rafa tıklamayı taklit eder ve ekran görüntüleri kaydeder.
## godot --path . --script res://tools/screenshot.gd -- <çıktı klasörü>
extends SceneTree


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "user://"
	var main: Node = load("res://src/game/main.tscn").instantiate()
	root.add_child(main)
	await _frames(30)
	_shot(out_dir.path_join("01_start.png"))
	main.clock.set_speed(4)
	main._play_click(Vector2i(4, 1))   # ikinci raf
	await _frames(150)
	_shot(out_dir.path_join("02_after_pick.png"))
	print("cart=", main.player.cart, " cell=", main.player.cell, " shelf=", main.shelves[2].count)
	main._set_build_mode(true)
	main._build_click(Vector2i(5, 7))   # karakter yolunu kapatmayan bir yere raf
	await _frames(10)
	_shot(out_dir.path_join("03_build.png"))
	quit(0)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(path: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(path)
	print("saved ", path)

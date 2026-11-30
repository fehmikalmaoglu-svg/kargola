## Ana sahneyi HD kalitede açar, saati sırayla gün içindeki anlara getirip ekran görüntüsü alır.
## Akşam ışığını gözle karşılaştırmak için: godot --path . --script res://tools/daylight_shots.gd -- <klasör>
extends SceneTree

const TIMES := [600, 900, 960, 1005, 1050, 1080, 1140]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "user://"
	GraphicsSettings.quality = GraphicsSettings.Quality.HD
	var main: Node = load("res://src/game/main.tscn").instantiate()
	root.add_child(main)
	await _frames(2)
	GraphicsSettings.quality = GraphicsSettings.Quality.HD
	GraphicsSettings.apply_quality(root.get_viewport(), main._env, main._sun)
	var st: GameState = main.state
	st.clock.set_speed(0)
	var day_base: int = st.clock.minute - st.clock.minute_of_day()
	for m: int in TIMES:
		st.clock.minute = day_base + m
		await _frames(30)   # gök ışıma haritası birkaç karede yenilenir
		var name := "%02d%02d.png" % [m / 60, m % 60]
		root.get_viewport().get_texture().get_image().save_png(out_dir.path_join(name))
		print("saved ", name)
	quit(0)


func _frames(n: int) -> void:
	for i in n:
		await process_frame

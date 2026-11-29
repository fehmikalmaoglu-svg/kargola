## Ana döngüdeki ağır işlerin süresini ölçer (başsız, oyuncunun kaydına dokunmaz).
## godot --headless --path . --script res://tools/perf_probe.gd
extends SceneTree


func _t(label: String, f: Callable, n := 20) -> void:
	var t0 := Time.get_ticks_usec()
	for i in n:
		f.call()
	print("%-16s %8.2f ms" % [label, (Time.get_ticks_usec() - t0) / 1000.0 / n])


func _initialize() -> void:
	SaveIO.prefix = "user://_perf_probe"
	SaveIO.pending_new_game = true
	var main: Node = load("res://src/game/main.tscn").instantiate()
	root.add_child(main)
	for i in 3:
		await process_frame
	_t("refresh_ui", main._refresh_ui)
	_t("top_bar", main._top_bar.refresh)
	_t("orders", main._orders.refresh)
	_t("management", main._management.refresh)
	_t("rack_labels", main._refresh_rack_labels)
	_t("ramps", main._refresh_ramps)
	_t("daylight", main._update_daylight)
	_t("packages", main._update_packages)
	_t("hover", main._update_hover)
	_t("save_now", main._save_now, 5)
	_t("process", func() -> void: main._process(0.016), 50)
	main.free()
	quit()

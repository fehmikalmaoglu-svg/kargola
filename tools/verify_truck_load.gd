## Kargo kamyonu yükleme sahnesini başsız çalıştırır: yanaşma, kapıların açılması, şoförün
## rampadaki kolileri kasaya taşıması ve para mesajının yükleme bitince çıkması.
## godot --headless --path . --script res://tools/verify_truck_load.gd
extends SceneTree


func _initialize() -> void:
	SaveIO.prefix = "user://_verify_truck"
	SaveIO.pending_new_game = true
	var main: Node = load("res://src/game/main.tscn").instantiate()
	root.add_child(main)
	for i in 3:
		await process_frame
	var st: GameState = main.state
	st.clock.set_speed(0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 5:
		var o := st.generator.generate(rng, st.clock.minute, 1)
		o.carrier_id = "marti"
		o.status = Order.Status.AT_RAMP
		st.orders[o.id] = o
		st.ramps["marti"].append(o.id)
	main._refresh_ramps()
	await process_frame
	var ramp: Node3D = main._visuals[st.ramp_objects["marti"]]
	var stack: Node3D = ramp.find_child("Stack", true, false)
	print("ramp parcels before=", stack.get_child_count())
	Engine.time_scale = 4.0
	st.truck_pickup("marti", st.clock.minute)
	main._handle_events()
	print("msg at pickup='", main._message.text, "'")
	var max_door := 0.0
	var min_stack := stack.get_child_count()
	var max_in_truck := 0
	var cash_msg_while_parcels := false
	var t0 := Time.get_ticks_msec()
	var truck: Node3D = null
	while Time.get_ticks_msec() - t0 < 30000:
		await process_frame
		main._refresh_ramps()
		for c in main.get_children():
			if c is Node3D and c.find_child("DoorL", false, false) != null:
				truck = c
		if truck != null and is_instance_valid(truck):
			var dl: Node3D = truck.find_child("DoorL", false, false)
			max_door = maxf(max_door, dl.rotation_degrees.y)
			var n := 0
			for c in truck.get_children():
				if c.get_child_count() > 0 and not c.name.begins_with("Door") and c is Node3D and c.position.y > 0.7 and c.position.z < -1.0:
					n += 1
			max_in_truck = maxi(max_in_truck, n)
		var sc := 0
		for c in stack.get_children():
			if not c.is_queued_for_deletion():
				sc += 1
		min_stack = mini(min_stack, sc)
		if "yükledi" in main._message.text and sc > 0 and main._ramp_loading.has("marti"):
			cash_msg_while_parcels = true
		if "yükledi" in main._message.text and not main._ramp_loading.has("marti"):
			break
	Engine.time_scale = 1.0
	print("door max open=%.0f deg  ramp parcels min=%d  parcels in truck=%d  loading done=%s  early cash msg=%s" % [
		max_door, min_stack, max_in_truck, not main._ramp_loading.has("marti"), cash_msg_while_parcels])
	print("msg after='", main._message.text, "'  delivered=", st.orders.values().filter(func(o: Order) -> bool: return o.status == Order.Status.DELIVERED).size())
	main.free()
	quit()

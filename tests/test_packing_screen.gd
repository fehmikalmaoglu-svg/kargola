extends TestCase

var data := GameData.load_default()


func test_manual_send_waits_for_packing_duration() -> bool:
	var state := GameState.new_game(data, 911)
	var order := Order.new()
	order.id = 911
	order.recipient = "Ayşe Y."
	order.city = "İzmir"
	order.carrier_id = "marti"
	order.items = {"earbuds": 1}
	state.orders[order.id] = order
	state.player.cart["earbuds"] = 1
	var screen := PackingScreen.new(state)
	(Engine.get_main_loop() as SceneTree).root.add_child(screen)
	screen.open(Packing.new(data, order))
	screen._choose_box("small")
	screen._on_tape()
	screen._on_label()
	assert_true(screen._send.disabled, "hazır paket çalışma süresi dolmadan gönderilemez")
	state.clock.minute += state.packing_minutes(order) - 1
	screen.refresh()
	assert_true(screen._send.disabled, "son oyun dakikasından önce gönderilemez")
	state.clock.minute += 1
	screen.refresh()
	assert_false(screen._send.disabled, "süre dolunca gönderme açılır")
	screen._on_send()
	assert_eq(state.conveyor.size(), 1, "paket süre dolunca banda gider")
	screen.free()
	return true


## Makineler adımları yapar ama paket yine paketleme süresi kadar sürer; etiket otomatı süre dolunca banda verir.
func test_machines_shorten_but_do_not_skip_packing_time() -> bool:
	var state := GameState.new_game(data, 912)
	state.automation.append(Automation.TAPE)
	state.automation.append(Automation.LABEL)
	var order := Order.new()
	order.id = 912
	order.recipient = "Can D."
	order.city = "Bursa"
	order.carrier_id = "marti"
	order.items = {"earbuds": 1}
	state.orders[order.id] = order
	state.player.cart["earbuds"] = 1
	var without := GameState.new_game(data, 912)
	assert_true(state.packing_minutes(order) < without.packing_minutes(order), "makineler süreyi kısaltır")
	var screen := PackingScreen.new(state)
	(Engine.get_main_loop() as SceneTree).root.add_child(screen)
	screen.open(Packing.new(data, order))
	screen._choose_box("small")
	assert_eq(screen.packing.step, Packing.Step.LABELED, "makineler bantlayıp etiketledi")
	assert_eq(state.conveyor.size(), 0, "süre dolmadan banda gitmez")
	state.clock.minute += state.packing_minutes(order)
	screen.refresh()
	assert_eq(state.conveyor.size(), 1, "süre dolunca etiket otomatı banda verdi")
	assert_false(screen.visible, "paketleme ekranı kapandı")
	screen.free()
	return true

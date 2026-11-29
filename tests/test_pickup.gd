extends TestCase
## Kargo alımı: kamyonlar rampadaki, bant ucunda bekleyen ve bantta yolda olan paketleri bırakmaz.

var data := GameData.load_default()


func _send(s: GameState, rng: RandomNumberGenerator) -> Order:
	var o := s.generator.generate(rng, s.clock.minute, s.level)
	s.orders[o.id] = o
	o.status = Order.Status.PACKING
	s.conveyor.append({"order_id": o.id, "carrier_id": o.carrier_id,
		"arrive_at": s.clock.minute + data.bal_int("conveyor_minutes")})
	return o


func _step(s: GameState) -> void:
	s.clock.minute += 1
	s.tick(s.clock.minute)


## Gönderilen dakikadan sonraki ilk alım saati (mutlak dakika).
func _next_slot(cid: String, sent: int) -> int:
	var day := sent / GameClock.MINUTES_PER_DAY
	while true:
		for p in data.carriers[cid]["pickups"]:
			var at := day * GameClock.MINUTES_PER_DAY + int(p)
			if at > sent:   # alım dakikası işlendikten sonra banda konan paket o kamyonu kaçırır
				return at
		day += 1
	return -1


func test_truck_waits_for_belt_packages() -> bool:
	var s := GameState.new_game(data, 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var p: int = data.carriers["marti"]["pickups"][0]
	s.clock.minute = p - 3
	var o := _send(s, rng)   # alımdan 3 dk önce banda kondu, alımdan 7 dk sonra rampada
	for i in 15:
		_step(s)
	assert_eq(o.status, Order.Status.DELIVERED, "kamyon bandı bekleyip paketi aldı")
	assert_true(o.delivered_at <= p + data.bal_int("conveyor_minutes"), "en geç bant süresi kadar bekler")
	return true


func test_truck_leaves_at_once_when_belt_empty() -> bool:
	var s := GameState.new_game(data, 1)
	var p: int = data.carriers["marti"]["pickups"][0]
	s.clock.minute = p - 1
	_step(s)
	assert_false(s.truck_wait.has("marti"), "bant boşsa beklemeden gider")
	return true


func test_truck_takes_packages_blocked_by_full_ramp() -> bool:
	var s := GameState.new_game(data, 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var cap := s.ramp_capacity("marti")
	var p: int = data.carriers["marti"]["pickups"][0]
	s.clock.minute = p - 60
	var sent: Array[Order] = []
	for i in cap + 4:
		sent.append(_send(s, rng))
	for i in 30:
		_step(s)
	assert_eq(s.ramps["marti"].size(), cap, "rampa dolu")
	for i in 40:
		_step(s)
	for o in sent:
		assert_eq(o.status, Order.Status.DELIVERED, "rampa dolu diye bekleyen paket de alındı")
	return true


func test_long_run_no_package_left_behind() -> bool:
	var s := GameState.new_game(data, 1)
	s.level = 6   # üç firma da açık
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var sent: Dictionary = {}   # order id -> gönderim dakikası
	var objs: Dictionary = {}   # order id -> Order (teslim edilenler gün sonunda listeden düşer)
	for day in 4:
		while not s.clock.day_over:
			if rng.randf() < 0.12:
				var o := _send(s, rng)
				sent[o.id] = s.clock.minute
				objs[o.id] = o
			var steps := s.clock.advance_game(1.0)
			for m in range(s.clock.minute - steps + 1, s.clock.minute + 1):
				s.tick(m)
			if s.clock.day_over:
				s._close_day()
		s.start_next_day()
	var checked := 0
	for oid: int in sent:
		var o: Order = objs[oid]
		var slot := _next_slot(o.carrier_id, int(sent[oid]))
		if slot + data.bal_int("conveyor_minutes") >= s.clock.minute:
			continue   # alımı henüz gelmedi
		checked += 1
		assert_eq(o.status, Order.Status.DELIVERED, "%s paketi alımda kalmadı (gönderim %d, alım %d)" % [o.carrier_id, sent[oid], slot])
		assert_true(o.delivered_at <= slot + data.bal_int("conveyor_minutes"), "ilk alımda gitti: %s gönderim %d alım %d teslim %d" % [o.carrier_id, sent[oid], slot, o.delivered_at])
	assert_true(checked > 100, "yeterince paket denetlendi (%d)" % checked)
	return true


func test_deadline_is_carrier_pickup() -> bool:
	var s := GameState.new_game(data, 1)
	var prep := data.bal_int("order_prep_minutes")
	var pk: Array = data.carriers["marti"]["pickups"]
	var base := s.clock.minute - s.clock.minute_of_day()
	# Sabah: hazırlık süresinden sonraki ilk alım.
	var dl := s.pickup_deadline("marti", base + int(pk[0]) - prep - 5)
	assert_eq(dl, base + int(pk[0]), "ilk alıma yetişir")
	dl = s.pickup_deadline("marti", base + int(pk[0]) - prep + 5)
	assert_eq(dl, base + int(pk[1]), "yetişmezse sonraki alım")
	# Son alımdan sonra: ertesi günün ilk alımı.
	dl = s.pickup_deadline("marti", base + int(pk[pk.size() - 1]) - 10)
	assert_eq(dl, base + GameClock.MINUTES_PER_DAY + int(pk[0]), "firma kapandı: ertesi güne aktarılır")
	return true


func test_evening_order_not_late_next_morning() -> bool:
	var s := GameState.new_game(data, 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var pk: Array = data.carriers["marti"]["pickups"]
	var base := s.clock.minute - s.clock.minute_of_day()
	s.clock.minute = base + int(pk[pk.size() - 1]) + 5   # son alımdan sonra geldi
	var o := _send(s, rng)
	o.created_at = s.clock.minute
	o.deadline = s.pickup_deadline("marti", o.created_at)
	while not s.clock.day_over:
		var st := s.clock.advance_game(1.0)
		for m in range(s.clock.minute - st + 1, s.clock.minute + 1):
			s.tick(m)
	s._close_day()
	assert_eq(o.status, Order.Status.AT_RAMP, "gece rampada bekler")
	s.start_next_day()
	for i in int(pk[0]) - s.clock.day_start + 15:
		_step(s)
	assert_eq(o.status, Order.Status.DELIVERED, "ertesi sabah alındı")
	assert_false(o.is_late(s.clock.minute), "gecikme sayılmadı")
	assert_eq(o.rating, 5, "5 yıldız")
	return true


func test_truck_wait_not_counted_late() -> bool:
	var s := GameState.new_game(data, 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var p: int = data.carriers["marti"]["pickups"][0]
	s.clock.minute = p - 2
	var o := _send(s, rng)
	o.deadline = p
	for i in 15:
		_step(s)
	assert_eq(o.status, Order.Status.DELIVERED, "bandı bekleyen kamyon aldı")
	assert_false(o.is_late(s.clock.minute), "alım saatinde teslim sayıldı")
	return true

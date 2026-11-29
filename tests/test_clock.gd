extends TestCase

var data := GameData.load_default()


func test_starts_at_day_start() -> bool:
	var c := GameClock.new(data)
	assert_eq(c.day(), 1, "1. gün")
	assert_eq(c.time_text(), "08:00", "08:00'de başlar")
	return true


func test_speed_multiplies_minutes() -> bool:
	for s: int in [1, 2, 4]:
		var c := GameClock.new(data)
		c.set_speed(s)
		var total := 0
		for i in 40:
			total += c.advance(0.25)  # 10 gerçek saniye
		assert_eq(total, 10 * s, "%dx hızda 10 sn" % s)
	return true


func test_pause_stops_time() -> bool:
	var c := GameClock.new(data)
	c.set_speed(0)
	assert_eq(c.advance(100.0), 0, "duraklatılınca ilerlemez")
	c.set_speed(3)
	assert_eq(c.speed, 0, "geçersiz hız yok sayılır")
	return true


func test_day_ends_and_waits_for_confirm() -> bool:
	var c := GameClock.new(data)
	c.set_speed(4)
	var total := c.advance(100000.0)
	var shift := data.bal_int("day_end_minute") - data.bal_int("day_start_minute")
	assert_eq(total, shift, "mesai süresi kadar ilerler")
	assert_true(c.day_over, "gün bitti")
	assert_eq(c.time_text(), UiStyle.clock_text(data.bal_int("day_end_minute")), "mesai bitiminde durur")
	assert_eq(c.advance(10.0), 0, "onaysız yeni gün başlamaz")
	c.start_next_day()
	assert_eq(c.day(), 2, "2. gün")
	assert_eq(c.time_text(), "08:00", "yeni gün 08:00")
	assert_false(c.day_over, "gün devam ediyor")
	return true

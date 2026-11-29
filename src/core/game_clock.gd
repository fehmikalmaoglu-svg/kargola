## Oyun saati. Simülasyon sabit adımla, oyun dakikası dakikası ilerler.
## Gün, mesai bitiminde durur ve oyuncu onaylayana kadar yeni gün başlamaz.
class_name GameClock
extends RefCounted

const MINUTES_PER_DAY := 1440
const SPEEDS: Array[int] = [0, 1, 2, 4]

var minute: int = 0           # oyun başından beri mutlak dakika
var speed: int = 1            # 0 = duraklatıldı
var day_over := false
var real_seconds_per_minute: float = 1.0
var day_start: int = 480
var day_end: int = 1200
var _acc := 0.0               # biriken kesirli oyun dakikası


func _init(data: GameData = null) -> void:
	if data != null:
		real_seconds_per_minute = data.bal_float("real_seconds_per_game_minute")
		day_start = data.bal_int("day_start_minute")
		day_end = data.bal_int("day_end_minute")
	minute = day_start


func day() -> int:
	return minute / MINUTES_PER_DAY + 1


func minute_of_day() -> int:
	return minute % MINUTES_PER_DAY


## Görsel ara değerler için kesirli dakika (bant üstündeki paket gibi).
func minute_f() -> float:
	return minute + _acc


func time_text() -> String:
	var m := minute_of_day()
	return "%02d:%02d" % [m / 60, m % 60]


func set_speed(s: int) -> void:
	if s in SPEEDS:
		speed = s


## Gerçek zamanı biriktirir ve simüle edilecek tam oyun dakikası sayısını döner.
## Saati de o kadar ilerletir; gün sonunda durur.
func advance(real_delta: float) -> int:
	if speed == 0:
		return 0
	return advance_game(real_delta * speed / real_seconds_per_minute)


## Oyun dakikası cinsinden ilerletir (simülasyon ve testler bunu kullanır).
func advance_game(game_minutes: float) -> int:
	if day_over:
		return 0
	_acc += game_minutes
	var steps := int(_acc)
	_acc -= steps
	var left := day_end - minute_of_day()
	if steps >= left:
		steps = left
		day_over = true
		_acc = 0.0
	minute += steps
	return steps


## Gün sonu raporu onaylanınca çağrılır.
func start_next_day() -> void:
	minute = day() * MINUTES_PER_DAY + day_start
	day_over = false
	_acc = 0.0


func to_dict() -> Dictionary:
	return {"minute": minute, "speed": speed, "day_over": day_over, "acc": _acc}


func load_dict(d: Dictionary) -> void:
	minute = int(d["minute"])
	speed = int(d["speed"])
	day_over = bool(d["day_over"])
	_acc = float(d.get("acc", 0.0))

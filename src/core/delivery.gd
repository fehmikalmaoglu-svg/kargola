## Teslimat bedeli ve memnuniyet yıldızı hesapları.
class_name Delivery
extends RefCounted


## Zamanında teslim tam bedel, geç teslim azaltılmış bedel.
static func payout(data: GameData, order: Order, delivered_at: int) -> int:
	var v := order.value(data)
	if order.is_special():
		v += special_bonus(data, order)
	if delivered_at > order.deadline:
		return int(floor(v * data.bal_float("late_payout_factor")))
	return v


static func star_delta(data: GameData, order: Order, delivered_at: int) -> float:
	if delivered_at > order.deadline:
		return data.bal_float("star_late")
	return data.bal_float("star_on_time")


## Müşterinin verdiği yıldız: zamanında 5; gecikmede saat başına düşer, en az 1.
static func rating(order: Order, delivered_at: int) -> int:
	var late := delivered_at - order.deadline
	if late <= 0:
		return 5
	return clampi(4 - late / 60, 1, 4)


static func apply_star(current: float, delta: float) -> float:
	return clampf(current + delta, 0.0, 5.0)


## Özel siparişin primi (zamanında ya da geç, bedele eklenir; geçte gecikme oranı uygulanır).
static func special_bonus(data: GameData, order: Order) -> int:
	return int(floor(order.value(data) * data.bal_float("special_order_bonus"))) if order.is_special() else 0

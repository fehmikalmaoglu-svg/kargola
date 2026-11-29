## Teslimat bedeli ve memnuniyet yıldızı hesapları.
class_name Delivery
extends RefCounted


## Zamanında teslim tam bedel, geç teslim azaltılmış bedel.
static func payout(data: GameData, order: Order, delivered_at: int) -> int:
	var v := order.value(data)
	if delivered_at > order.deadline:
		return int(floor(v * data.bal_float("late_payout_factor")))
	return v


static func star_delta(data: GameData, order: Order, delivered_at: int) -> float:
	if delivered_at > order.deadline:
		return data.bal_float("star_late")
	return data.bal_float("star_on_time")


static func apply_star(current: float, delta: float) -> float:
	return clampf(current + delta, 0.0, 5.0)

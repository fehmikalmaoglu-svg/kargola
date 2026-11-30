## Memnuniyetin (yıldız) oyuna etkisi: sipariş sıklığı ve zamanında teslimde bahşiş.
## Bütün eşikler ve oranlar oyun verisindeki balance'tan okunur.
class_name Reputation
extends RefCounted


## Sipariş aralığı çarpanı: nötr yıldızda (rep_neutral) 1; 5 yıldızda rep_interval_at_max
## (aralık kısalır, sipariş sıklaşır); 0 yıldızda rep_interval_at_zero (aralık uzar).
static func interval_factor(data: GameData, stars: float) -> float:
	var n := data.bal_float("rep_neutral")
	var s := clampf(stars, 0.0, 5.0)
	if s >= n:
		return lerpf(1.0, data.bal_float("rep_interval_at_max"), (s - n) / maxf(0.001, 5.0 - n))
	return lerpf(data.bal_float("rep_interval_at_zero"), 1.0, s / maxf(0.001, n))


## Sipariş akışının nötre göre farkı, yüzde (+25: %25 daha sık; −37: %37 daha seyrek).
static func flow_percent(data: GameData, stars: float) -> int:
	return roundi((1.0 / interval_factor(data, stars) - 1.0) * 100.0)


## Zamanında teslimde sipariş bedeline eklenen bahşiş oranı.
static func tip_rate(data: GameData, stars: float) -> float:
	if stars >= data.bal_float("tip_high_stars"):
		return data.bal_float("tip_high")
	if stars >= data.bal_float("tip_mid_stars"):
		return data.bal_float("tip_mid")
	return 0.0


## Bu teslimin bahşişi (geç teslimde yok). Yıldız teslimden önceki değerdir.
static func tip(data: GameData, order: Order, delivered_at: int, stars: float) -> int:
	if delivered_at > order.deadline:
		return 0
	return int(floor(order.value(data) * tip_rate(data, stars)))


## Üst bardaki memnuniyet kartının açıklaması.
static func describe(data: GameData, stars: float) -> String:
	var lines: PackedStringArray = ["Memnuniyet %s / 5" % ("%.1f" % stars).replace(".", ",")]
	var f := flow_percent(data, stars)
	if f > 0:
		lines.append("Sipariş akışı: %%%d daha sık" % f)
	elif f < 0:
		lines.append("Sipariş akışı: %%%d daha seyrek" % -f)
	else:
		lines.append("Sipariş akışı: normal")
	var t := tip_rate(data, stars)
	if t > 0.0:
		lines.append("Zamanında teslimde bahşiş: %%%d" % roundi(t * 100.0))
	else:
		lines.append("Bahşiş için en az %s yıldız" % ("%.1f" % data.bal_float("tip_mid_stars")).replace(".", ","))
	lines.append("Zamanında teslim yükseltir, gecikme düşürür.")
	return "\n".join(lines)

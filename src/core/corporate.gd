## Kurumsal sözleşmeler (geç oyun): seviye deal_level'dan itibaren deal_offer_every günde bir, bir şirket
## sözleşme önerir: "N gün içinde X ürününden K kurumsal sipariş". Kabul edince teminat ödenir; sözleşme
## siparişleri gün boyunca aralıklı gelir. Kurumsal siparişi robot işlemez (özel sipariş gibi): oyuncu ya da
## ustalığı yeten çalışan hazırlar. Hepsi en çok deal_allowed_late gecikmeyle teslim edilirse ödül ve teminat
## ödenir, kurumsal itibar puanı artar; fazla gecikme ya da süre içinde stok yetmemesi teminatı yakar ve
## memnuniyeti düşürür. İtibar kademeleri (deal_tier_points) büyüdükçe sözleşmeler büyür ve ödül artar:
## seviye 10'dan sonra da süren uzun bir hedef. Teklif rng kullanmaz (gün + oyun tohumu).
class_name Corporate
extends RefCounted

const CLIENTS: Array[String] = ["Atlas Market", "Mavi Ofis", "Kuzey Spor", "Güneş Kırtasiye", "Delta Teknoloji",
	"Ada Ev Gereçleri", "Yıldız Hediyelik", "Pera Kafe Zinciri"]
const TIER_NAMES: Array[String] = ["Yeni tedarikçi", "Güvenilir", "Tercih edilen", "Stratejik ortak", "Kurumsal lider"]


static func is_unlocked(gs: GameState) -> bool:
	return gs.level >= gs.data.bal_int("deal_level")


static func is_active(gs: GameState) -> bool:
	return not gs.deal.is_empty()


## Kurumsal itibar kademesi (0..4): biriken puan deal_tier_points eşiklerine göre.
static func tier(gs: GameState) -> int:
	var points: Array = gs.data.balance["deal_tier_points"]
	var t := 0
	for i in points.size():
		if gs.deal_points >= int(points[i]):
			t = i
	return mini(t, TIER_NAMES.size() - 1)


static func tier_name(gs: GameState) -> String:
	return TIER_NAMES[tier(gs)]


## Bir sonraki kademe için gereken puan (son kademede -1).
static func next_tier_points(gs: GameState) -> int:
	var points: Array = gs.data.balance["deal_tier_points"]
	var t := tier(gs)
	return int(points[t + 1]) if t + 1 < points.size() else -1


## Sözleşme verilebilecek ürünler: satışta ve en az bir rafı olan ürünler (veri sırasıyla).
static func candidate_products(gs: GameState) -> Array[String]:
	var out: Array[String] = []
	for pid: String in gs.available_products():
		if not gs.shelves_for(pid).is_empty() and not pid in out:
			out.append(pid)
	return out


## Kademe ve seçime göre bir teklif. Ödül sipariş başına deal_reward_per_order, kademe başına +deal_reward_tier_step.
static func make_deal(gs: GameState, client: String, pid: String, t: int, big: bool) -> Dictionary:
	var orders := gs.data.bal_int("deal_orders_base") + t * gs.data.bal_int("deal_orders_step") + (2 if big else 0)
	var days := gs.data.bal_int("deal_days_base") + t / 2 + (1 if big else 0)
	var reward := roundi(orders * gs.data.bal_int("deal_reward_per_order") * (1.0 + t * gs.data.bal_float("deal_reward_tier_step")) / 50.0) * 50
	var deposit := roundi(reward * gs.data.bal_float("deal_deposit_rate") / 50.0) * 50
	return {"client": client, "product": pid, "orders": orders, "days": days, "reward": reward, "deposit": deposit}


## Günün teklifi: en çok iki sözleşme (biri normal, biri daha büyük ve uzun), farklı şirket ve ürün.
static func make_offer(gs: GameState, day: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var products := candidate_products(gs)
	if products.is_empty():
		return out
	var mix := day * 6271 + posmod(gs.rng.seed, 8191)
	var t := tier(gs)
	var c0 := mix % CLIENTS.size()
	var p0 := (mix / 7) % products.size()
	out.append(make_deal(gs, CLIENTS[c0], products[p0], t, false))
	var c1 := (c0 + 1 + (mix / 3) % (CLIENTS.size() - 1)) % CLIENTS.size()
	var p1 := p0 if products.size() == 1 else (p0 + 1 + (mix / 11) % (products.size() - 1)) % products.size()
	out.append(make_deal(gs, CLIENTS[c1], products[p1], t, true))
	return out


static func is_offer_day(gs: GameState, day: int) -> bool:
	var every := gs.data.bal_int("deal_offer_every")
	return every > 0 and day % every == 0


## Gün başında: teklif günüyse ve süren sözleşme yoksa yeni teklif açılır (eskisi düşer).
static func on_day_start(gs: GameState) -> void:
	if not is_unlocked(gs) or is_active(gs):
		return
	var day := gs.clock.day()
	# Açık teklif yoksa (kilit yeni açıldı ya da sözleşme bitti) hemen gelir; varsa deal_offer_every günde bir yenilenir.
	if not is_offer_day(gs, day) and not gs.deal_offer.is_empty():
		return
	gs.deal_offer = make_offer(gs, day)
	gs.deal_offer_day = day
	if not gs.deal_offer.is_empty():
		gs.events.append({"type": "deal_offer", "count": gs.deal_offer.size()})


## Sonuç: "ok", "locked", "active", "index", "money".
static func can_accept(gs: GameState, index: int) -> String:
	if not is_unlocked(gs):
		return "locked"
	if is_active(gs):
		return "active"
	if index < 0 or index >= gs.deal_offer.size():
		return "index"
	if gs.money < int(gs.deal_offer[index]["deposit"]):
		return "money"
	return "ok"


## Kabul: teminat ödenir, sözleşme şimdi başlar. Öğleden sonra kabul edilirse bugün sayılmaz.
static func accept(gs: GameState, index: int) -> String:
	var r := can_accept(gs, index)
	if r != "ok":
		return r
	var d: Dictionary = gs.deal_offer[index].duplicate()
	gs.money -= int(d["deposit"])
	gs.day_stats["investments"] = int(gs.day_stats.get("investments", 0)) + int(d["deposit"])
	var now := gs.clock.minute
	var mod := gs.clock.minute_of_day()
	var end_day := gs.clock.day() + int(d["days"]) - (1 if mod < gs.data.bal_int("deal_late_accept_minute") else 0)
	var end_at := (end_day - 1) * GameClock.MINUTES_PER_DAY + gs.clock.day_end - gs.data.bal_int("deal_last_order_margin")
	var work := _work_minutes(gs, now, end_at)
	d["end_day"] = end_day
	d["end_at"] = end_at
	d["gap"] = maxi(20, work / maxi(1, int(d["orders"])))
	d["next_at"] = now + 5
	d["spawned"] = 0
	d["delivered"] = 0
	d["late"] = 0
	gs.deal = d
	gs.deal_offer.clear()
	gs.events.append({"type": "deal_started", "client": str(d["client"]), "orders": int(d["orders"]), "end_day": end_day})
	return "ok"


## a ile b arasındaki çalışma dakikası (gece saatleri sayılmaz).
static func _work_minutes(gs: GameState, a: int, b: int) -> int:
	var total := 0
	var m := a
	while m < b:
		var day0 := m / GameClock.MINUTES_PER_DAY * GameClock.MINUTES_PER_DAY
		var open_at := maxi(m, day0 + gs.clock.day_start)
		var close_at := mini(b, day0 + gs.clock.day_end)
		if close_at > open_at:
			total += close_at - open_at
		m = day0 + GameClock.MINUTES_PER_DAY
	return total


## m'den "gap" çalışma dakikası sonrası (gün kapanırsa ertesi sabaha taşar).
static func _add_work(gs: GameState, m: int, gap: int) -> int:
	var t := m + gap
	var day0 := m / GameClock.MINUTES_PER_DAY * GameClock.MINUTES_PER_DAY
	if t > day0 + gs.clock.day_end:
		t += GameClock.MINUTES_PER_DAY - gs.clock.day_end + gs.clock.day_start
	return t


## Her oyun dakikası: sırası gelen sözleşme siparişi açılır (ürün stoğu yoksa biraz sonra yeniden denenir).
static func tick(gs: GameState, minute: int) -> void:
	if gs.deal.is_empty():
		return
	var d := gs.deal
	if int(d["spawned"]) >= int(d["orders"]) or minute < int(d["next_at"]) or minute > int(d["end_at"]):
		return
	var pid := str(d["product"])
	var stock := gs.free_stock()
	if int(stock.get(pid, 0)) <= 0:
		d["next_at"] = minute + 15
		d["short"] = true   # stok yetmedi uyarısı (bir kez)
		if not bool(d.get("warned", false)):
			d["warned"] = true
			gs.events.append({"type": "deal_short", "product": pid})
		return
	var only: Array[String] = [pid]
	var o := gs.generator.generate(gs.rng, minute, gs.level, true, stock, gs.campaign_product_prices(), only, {}, gs.unlocked_carriers())
	if o == null:
		d["next_at"] = minute + 15
		return
	o.special = Order.CORPORATE
	o.deadline = gs.pickup_deadline(o.carrier_id, minute)
	gs.day_seq += 1
	o.code = "S-%d-%02d" % [gs.clock.day(), gs.day_seq]
	gs.orders[o.id] = o
	d["spawned"] = int(d["spawned"]) + 1
	d["next_at"] = _add_work(gs, minute, int(d["gap"]))
	gs.events.append({"type": "order_new", "order_id": o.id})


## Kurumsal sipariş teslim edildi: sayılır, sözleşme sonuçlanabilir.
static func on_delivered(gs: GameState, o: Order, late: bool) -> void:
	if gs.deal.is_empty() or o.special != Order.CORPORATE:
		return
	var d := gs.deal
	d["delivered"] = int(d["delivered"]) + 1
	if late:
		d["late"] = int(d["late"]) + 1
	if int(d["late"]) > gs.data.bal_int("deal_allowed_late"):
		_finish(gs, false, "late")
	elif int(d["delivered"]) >= int(d["orders"]):
		_finish(gs, true, "")


## Gün sonunda: bitiş günü geldiyse ve siparişlerin hepsi açılamadıysa (stok yetmedi) sözleşme bozulur.
## Hepsi açıldıysa kalanlar kendi teslim saatleriyle sonuçlanır.
static func on_day_close(gs: GameState) -> void:
	if gs.deal.is_empty():
		return
	var d := gs.deal
	if gs.clock.day() >= int(d["end_day"]) and int(d["spawned"]) < int(d["orders"]):
		_finish(gs, false, "stock")


static func _finish(gs: GameState, success: bool, reason: String) -> void:
	var d := gs.deal
	gs.deal = {}
	# Açık kalan kurumsal siparişler sıradan siparişe döner (robotlar da alabilir).
	for o: Order in gs.orders.values():
		if o.special == Order.CORPORATE and o.status != Order.Status.DELIVERED:
			o.special = ""
	var tier_before := tier(gs)
	if success:
		var paid := int(d["reward"]) + int(d["deposit"])
		gs.money += paid
		gs.day_stats["deal_rewards"] = int(gs.day_stats.get("deal_rewards", 0)) + paid
		gs.deal_points += 1
		gs.deals_done += 1
		gs.add_xp(gs.data.bal_int("deal_xp"))
	else:
		gs.deals_failed += 1
		gs.deal_points = maxi(0, gs.deal_points - gs.data.bal_int("deal_fail_points"))
		var before := gs.stars
		gs.stars = Delivery.apply_star(gs.stars, -gs.data.bal_float("deal_fail_star_penalty"))
		gs.day_stats["star_loss_c"] = int(gs.day_stats.get("star_loss_c", 0)) + roundi((before - gs.stars) * 100.0)
	gs.events.append({"type": "deal_done" if success else "deal_failed", "client": str(d["client"]),
		"reward": int(d["reward"]), "deposit": int(d["deposit"]), "reason": reason,
		"tier_up": tier(gs) > tier_before, "tier": tier(gs)})


## Kayıttan gelen sözleşme sözlüğü geçerli mi (eksik alan, bilinmeyen ürün)?
static func valid_deal(data: GameData, d: Variant, active: bool) -> bool:
	if not d is Dictionary:
		return false
	var keys := ["client", "product", "orders", "days", "reward", "deposit"]
	if active:
		keys.append_array(["end_day", "end_at", "gap", "next_at", "spawned", "delivered", "late"])
	for k: String in keys:
		if not (d as Dictionary).has(k):
			return false
		if k != "client" and k != "product" and not (d[k] is int or d[k] is float):
			return false
	return data.products.has(str(d["product"]))

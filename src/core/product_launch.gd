## Ürün çıkarma (#29): katalog dışı ürünler (veride "launch": true) seviyeyle kendiliğinden açılmaz.
## Oyuncu önce numune alır (launch_sample_days gün sonra talep ortaya çıkar: düşük/orta/yüksek), sonra
## lansman yapar; ürün sipariş havuzuna girer, ilk launch_boost_days gün talebi launch_boost kat artar.
## Tutmazsa tasfiye edilir: depodaki stok maliyetin liquidation_rate oranında satılır, ürün havuzdan çıkar
## (talebi bilindiği için yeniden lansman yapılabilir). Talep oyunun tohumundan türetilir, rng kullanmaz.
class_name ProductLaunch
extends RefCounted

const SAMPLE := "sample"   # numune yolda
const TESTED := "tested"   # talep biliniyor, lansman yapılabilir
const LIVE := "live"       # satışta

const DEMAND_LEVELS: Array[float] = [0.5, 1.0, 1.6]
const DEMAND_NAMES: Array[String] = ["düşük", "orta", "yüksek"]


static func is_unlocked(gs: GameState) -> bool:
	return gs.level >= gs.data.bal_int("launch_level")


static func stage(gs: GameState, pid: String) -> String:
	return str(gs.launches.get(pid, {}).get("stage", ""))


static func is_live(gs: GameState, pid: String) -> bool:
	return stage(gs, pid) == LIVE


static func live_products(gs: GameState) -> Array[String]:
	var out: Array[String] = []
	for pid: String in gs.data.launch_products():
		if is_live(gs, pid):
			out.append(pid)
	return out


## Talep kademesi 0..2 (gizli; numuneden sonra gösterilir): %30 düşük, %40 orta, %30 yüksek.
static func demand_tier(gs: GameState, pid: String) -> int:
	var h := 0   # kendi karma: motor sürümünden bağımsız, aynı tohum hep aynı talep
	for i in pid.length():
		h = (h * 31 + pid.unicode_at(i)) % 1000003
	h = posmod(h + gs.rng.seed * 7919, 1000)
	if h < 300:
		return 0
	return 1 if h < 700 else 2


static func demand_known(gs: GameState, pid: String) -> bool:
	return stage(gs, pid) in [TESTED, LIVE]


## Sipariş üretiminde ağırlık: talep × (lansmandan sonraki ilk günlerde) lansman etkisi.
static func weight(gs: GameState, pid: String) -> float:
	var w := DEMAND_LEVELS[demand_tier(gs, pid)]
	var since := gs.clock.day() - int(gs.launches.get(pid, {}).get("live_day", -999))
	if since >= 0 and since < gs.data.bal_int("launch_boost_days"):
		w *= gs.data.bal_float("launch_boost")
	return w


## Yeni ürün yeni müşteri getirir: satıştaki (rafı olan) her ürün, ağırlığı × launch_traffic kadar
## sipariş sıklığı ekler (ör. orta talep +%6). Sipariş aralığı 1 / (1 + toplam) ile çarpılır.
static func traffic(gs: GameState) -> float:
	var t := 0.0
	for pid in live_products(gs):
		if not gs.shelves_for(pid).is_empty():
			t += weight(gs, pid) * gs.data.bal_float("launch_traffic")
	return t


static func weights(gs: GameState) -> Dictionary:
	var out := {}
	for pid in live_products(gs):
		out[pid] = weight(gs, pid)
	return out


static func sample_cost(gs: GameState, pid: String) -> int:
	return int(gs.data.products[pid].get("sample_cost", 0))


static func launch_cost(gs: GameState, pid: String) -> int:
	return int(gs.data.products[pid].get("launch_cost", 0))


## Sonuç: "ok", "unknown", "level", "started" (numune alındı ya da satışta), "money".
static func can_sample(gs: GameState, pid: String) -> String:
	if not gs.data.is_launch_product(pid):
		return "unknown"
	if gs.level < maxi(int(gs.data.products[pid]["level"]), gs.data.bal_int("launch_level")):
		return "level"
	if stage(gs, pid) != "":
		return "started"
	if gs.money < sample_cost(gs, pid):
		return "money"
	return "ok"


static func sample(gs: GameState, pid: String) -> String:
	var r := can_sample(gs, pid)
	if r != "ok":
		return r
	var cost := sample_cost(gs, pid)
	_spend(gs, cost)
	gs.launches[pid] = {"stage": SAMPLE, "days_left": maxi(1, gs.data.bal_int("launch_sample_days"))}
	gs.events.append({"type": "launch_sampled", "product_id": pid, "price": cost})
	return "ok"


## Sonuç: "ok", "unknown", "not_tested", "live", "money".
static func can_launch(gs: GameState, pid: String) -> String:
	if not gs.data.is_launch_product(pid):
		return "unknown"
	match stage(gs, pid):
		LIVE:
			return "live"
		TESTED:
			pass
		_:
			return "not_tested"
	if gs.money < launch_cost(gs, pid):
		return "money"
	return "ok"


static func launch(gs: GameState, pid: String) -> String:
	var r := can_launch(gs, pid)
	if r != "ok":
		return r
	var cost := launch_cost(gs, pid)
	_spend(gs, cost)
	gs.launches[pid] = {"stage": LIVE, "live_day": gs.clock.day(), "sold": 0}
	gs.events.append({"type": "launch_live", "product_id": pid, "price": cost})
	return "ok"


## Tasfiye ancak ürün hiçbir açık siparişte, sepette ya da taşınan kolide değilse: "ok", "not_live", "busy".
static func can_drop(gs: GameState, pid: String) -> String:
	if not is_live(gs, pid):
		return "not_live"
	for o: Order in gs.orders.values():
		if o.status != Order.Status.DELIVERED and o.items.has(pid):
			return "busy"
	if int(gs.player.cart.get(pid, 0)) > 0:
		return "busy"
	if not gs.player.carton.is_empty() and str(gs.player.carton.get("product_id", "")) == pid:
		return "busy"
	for key: String in Automation.PICKER_KEYS:
		var job: Dictionary = gs.robots.get(key, {})
		if str(job.get("type", "")) == "putaway" and str(job["carton"].get("product_id", "")) == pid:
			return "busy"
	return "ok"


## Kalan stok (raflar, mal kabul, yoldaki tedarik) maliyetin liquidation_rate oranında satılır; ürün
## havuzdan çıkar, raflar boşalır. Döner: tasfiyeden gelen para (ya da -1).
static func drop(gs: GameState, pid: String) -> int:
	if can_drop(gs, pid) != "ok":
		return -1
	var units := 0
	for id in gs.shelves_for(pid):
		var s: Shelf = gs.shelves[id]
		units += s.count
		s.take(s.count)
		s.product_id = ""
	var keep: Array[Dictionary] = []
	for c: Dictionary in gs.receiving:
		if str(c["product_id"]) == pid:
			units += int(c["units"])
		else:
			keep.append(c)
	gs.receiving = keep
	var road: Array[Dictionary] = []
	for sp: Dictionary in gs.supply:
		if str(sp["product_id"]) == pid:
			units += gs._supply_units(sp)
		else:
			road.append(sp)
	gs.supply = road
	var refund := floori(units * gs.unit_cost(pid) * gs.data.bal_float("liquidation_rate"))
	gs.money += refund
	gs.launches[pid] = {"stage": TESTED}
	gs.events.append({"type": "launch_dropped", "product_id": pid, "units": units, "refund": refund})
	return refund


## Teslimde satış sayılır (kart istatistiği).
static func record_sale(gs: GameState, o: Order) -> void:
	for pid: String in o.items:
		if is_live(gs, pid):
			gs.launches[pid]["sold"] = int(gs.launches[pid].get("sold", 0)) + int(o.items[pid])


## Lansmandan bu yana gün sayısı (en az 1) ve günlük ortalama satış.
static func days_live(gs: GameState, pid: String) -> int:
	return maxi(1, gs.clock.day() - int(gs.launches.get(pid, {}).get("live_day", gs.clock.day())) + 1)


static func daily_sales(gs: GameState, pid: String) -> float:
	return float(gs.launches.get(pid, {}).get("sold", 0)) / days_live(gs, pid)


## Gün başında: yoldaki numuneler gelir, talep ortaya çıkar.
static func on_day_start(gs: GameState) -> void:
	for pid: String in gs.launches.keys():
		var e: Dictionary = gs.launches[pid]
		if str(e.get("stage", "")) != SAMPLE:
			continue
		e["days_left"] = int(e.get("days_left", 1)) - 1
		if int(e["days_left"]) <= 0:
			gs.launches[pid] = {"stage": TESTED}
			gs.events.append({"type": "launch_tested", "product_id": pid, "tier": demand_tier(gs, pid)})


static func _spend(gs: GameState, cost: int) -> void:
	gs.money -= cost
	gs.day_stats["investments"] = int(gs.day_stats.get("investments", 0)) + cost

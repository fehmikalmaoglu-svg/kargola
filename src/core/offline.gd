## Oyun kapalıyken geçen sürenin özeti. En fazla 12 saat sayılır; 12 saat en fazla bir tam mesai
## (gün başı–gün sonu) kadar iş eder, daha kısa süre orantılıdır. Çalışan yoksa hiçbir şey
## değişmez. Çalışanlar varsa yoldaki tedarik gelir, koliler rafa dizilir ve stok yettiği kadar
## sipariş zamanında tamamlanmış sayılır. Saat ilerlemez (gün geçmez, maaş ve kira ödenmez).
class_name Offline
extends RefCounted

const MAX_SECONDS := 12 * 3600
const MIN_SECONDS := 60
## Bir çalışanın bir siparişi toplayıp paketlemesi için ortalama oyun dakikası (kaba tahmin).
const MINUTES_PER_ORDER := 15.0


static func empty_report(seconds: int) -> Dictionary:
	return {"seconds": seconds, "counted_seconds": 0, "capped": false, "applied": false,
		"orders": 0, "income": 0, "box_costs": 0, "xp": 0, "cartons_arrived": 0,
		"cartons_stored": 0, "short_on_stock": 0, "level_before": 0, "level_after": 0, "work_minutes": 0}


static func _can(gs: GameState, task: String) -> Array[Worker]:
	var out: Array[Worker] = []
	for w in gs.workers:
		if w.priorities[task] > 0:
			out.append(w)
	return out


## elapsed_seconds: son kayıttan bu yana geçen gerçek süre.
static func apply(gs: GameState, elapsed_seconds: int) -> Dictionary:
	var counted := clampi(elapsed_seconds, 0, MAX_SECONDS)
	var r := empty_report(maxi(0, elapsed_seconds))
	r["capped"] = elapsed_seconds > MAX_SECONDS
	r["level_before"] = gs.level
	r["level_after"] = gs.level
	if counted < MIN_SECONDS or gs.workers.is_empty():
		return r
	r["applied"] = true
	r["counted_seconds"] = counted
	var shift := gs.clock.day_end - gs.clock.day_start
	var minutes := float(shift) * counted / MAX_SECONDS
	r["work_minutes"] = int(minutes)

	# 1) Yoldaki tedarik gelir.
	for s: Dictionary in gs.supply:
		for i in int(s["cartons"]):
			gs.receiving.append({"product_id": s["product_id"], "units": gs.data.bal_int("carton_units")})
			r["cartons_arrived"] += 1
	gs.supply.clear()

	# 2) Rafa dizme.
	var putters := _can(gs, "putaway")
	if not putters.is_empty():
		var left: Array[Dictionary] = []
		var turn := 0
		for c: Dictionary in gs.receiving:
			var target := gs.putaway_target(c["product_id"])
			if target < 0:
				left.append(c)
				continue
			var stored := gs.shelves[target].add(int(c["units"]))
			if stored < int(c["units"]):
				left.append({"product_id": c["product_id"], "units": int(c["units"]) - stored})
			putters[turn % putters.size()].done["putaway"] += 1
			turn += 1
			r["cartons_stored"] += 1
		gs.receiving = left

	# 3) Siparişler: toplayan ve paketleyen varsa, gelen sipariş sayısı ile çalışan kapasitesinin azı.
	var pickers := _can(gs, "pick")
	var packers := _can(gs, "pack")
	if pickers.is_empty() or packers.is_empty():
		return r
	var avg_interval := (gs.data.bal_int("order_interval_min") + gs.data.bal_int("order_interval_max")) / 2.0
	var by_arrival := int(minutes / avg_interval)
	var by_staff := int(minutes * mini(pickers.size(), packers.size()) / MINUTES_PER_ORDER)
	var count := mini(by_arrival, by_staff)
	var now := gs.clock.minute
	for i in count:
		var o := gs.generator.generate(gs.rng, now, gs.level)
		var ok := true
		for pid: String in o.items:
			if gs.stock_of(pid) < o.items[pid]:
				ok = false
		if not ok:
			r["short_on_stock"] += 1
			continue
		for pid: String in o.items:
			_take_stock(gs, pid, o.items[pid])
		var box := Packing.recommended_box(gs.data, o.volume(gs.data))
		var cost := Packing.box_cost(gs.data, box)
		var paid := Delivery.payout(gs.data, o, now)
		gs.money += paid - cost
		gs.stars = Delivery.apply_star(gs.stars, Delivery.star_delta(gs.data, o, now))
		var gained := gs.data.bal_int("xp_on_time")
		gs.add_xp(gained)
		pickers[i % pickers.size()].done["pick"] += 1
		packers[i % packers.size()].done["pack"] += 1
		r["orders"] += 1
		r["income"] += paid
		r["box_costs"] += cost
		r["xp"] += gained
	r["level_after"] = gs.level
	return r


static func _take_stock(gs: GameState, pid: String, n: int) -> void:
	var need := n
	for id in gs.shelves_for(pid):
		var s := gs.shelves[id]
		var take := mini(need, s.count)
		s.take(take)
		need -= take
		if need <= 0:
			return


static func _duration(m: int) -> String:
	return "%d sa %d dk" % [m / 60, m % 60] if m >= 60 else "%d dk" % m


static func report_text(gs: GameState, r: Dictionary) -> String:
	var hours := int(r["seconds"]) / 3600
	var mins := (int(r["seconds"]) % 3600) / 60
	var away := "%d sa %d dk" % [hours, mins] if hours > 0 else "%d dk" % mins
	var lines: PackedStringArray = ["%s uzaktaydın%s." % [away, " (en fazla 12 saat sayılır)" if r["capped"] else ""]]
	if not r["applied"]:
		lines.append("Çalışanın olmadığı için depo bekledi.")
		return "\n".join(lines)
	lines.append("Çalışanların yaklaşık %s iş çıkardı." % _duration(int(r["work_minutes"])))
	lines.append("")
	lines.append("Tamamlanan sipariş: %d" % r["orders"])
	lines.append("Kazanç: ₺%d · Kutu: ₺%d" % [r["income"], r["box_costs"]])
	lines.append("XP: +%d" % r["xp"])
	if r["cartons_arrived"] > 0:
		lines.append("Gelen tedarik kolisi: %d" % r["cartons_arrived"])
	if r["cartons_stored"] > 0:
		lines.append("Rafa dizilen koli: %d" % r["cartons_stored"])
	if r["short_on_stock"] > 0:
		lines.append("Stok yetmediği için kaçan sipariş: %d" % r["short_on_stock"])
	if r["level_after"] > r["level_before"]:
		lines.append("Depo seviyesi: %d → %d" % [r["level_before"], r["level_after"]])
	lines.append("")
	lines.append("Kasa: ₺%d · ★ %.1f" % [gs.money, gs.stars])
	return "\n".join(lines)

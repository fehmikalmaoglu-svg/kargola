## Başsız denge simülatörü: sahne olmadan GameState'i bir botla N gün oynatır ve gün gün
## ekonomiyi (kazanç, bahşiş, hedef ödülü, giderler, kasa, seviye, memnuniyet, hedefler, borç
## faizi, tedarikçi desteği) yazdırır. Kayıt dosyalarına dokunmaz.
##
##   godot --headless --path . --script res://tools/balance_sim.gd -- [gün] [tohum...] [--sloppy[=oran]] [--csv <yol>]
##
## Varsayılan: 15 gün, tohumlar 1 2 3, iyi oyuncu. --sloppy: siparişlerin bir kısmını (varsayılan %30)
## bilerek teslim saatinden sonraya bırakan ve daha yavaş çalışan dikkatsiz oyuncu.
extends SceneTree

# --- Botun zaman modeli (oyun dakikası) --------------------------------------------------
## Sipariş başına yürüyüş: masa ↔ raflar arası temel tur + her ek kalem için bir raf daha.
const WALK_BASE := 4.0
const WALK_PER_LINE := 1.0
## Mal kabulden rafa bir koli taşıma turu.
const PUTAWAY_MINUTES := 5.0
## Makineler paketlemeyi kısaltır (bant makinesi ve etiket otomatı her biri bu kadar).
const MACHINE_SAVING := 1.0

# --- Botun stratejisi ---------------------------------------------------------------------
## Stok + yoldaki bu adede inince rafları dolduracak kadar tedarik verilir.
const SUPPLY_AT := 6
## Yatırımdan (raf, otomasyon) sonra kasada en az bu kadar kalmalı.
const INVEST_RESERVE := 400
## Dikkatsiz oyuncu: elle iş süresi çarpanı.
const SLOPPY_SLOWNESS := 1.5

var days := 15
var seeds: Array[int] = []
var sloppy := false
var sloppy_rate := 0.3
var csv_path := ""
var csv_lines: PackedStringArray = []


func _initialize() -> void:
	_parse_args(OS.get_cmdline_user_args())
	if seeds.is_empty():
		seeds = [1, 2, 3]
	csv_lines.append("profil,tohum,gun,siparis,gec,kazanc,bahsis,hedef_odulu,kutu,kurye,tedarik,kira,faiz,yatirim,kasa,en_dusuk_kasa,xp,seviye,yildiz,hedef1,hedef1_tutuldu,hedef2,hedef2_tutuldu,destek")
	var summaries: Array[Dictionary] = []
	for sd in seeds:
		summaries.append(_run(sd))
	_print_overall(summaries)
	if csv_path != "":
		var f := FileAccess.open(csv_path, FileAccess.WRITE)
		if f == null:
			push_error("CSV yazılamadı: %s" % csv_path)
		else:
			f.store_string("\n".join(csv_lines) + "\n")
			f.close()
			print("CSV: ", csv_path)
	quit(0)


func _parse_args(args: PackedStringArray) -> void:
	var positional: Array[int] = []
	var i := 0
	while i < args.size():
		var a := args[i]
		if a == "--csv" and i + 1 < args.size():
			csv_path = args[i + 1]
			i += 1
		elif a.begins_with("--sloppy"):
			sloppy = true
			if a.contains("="):
				sloppy_rate = clampf(a.get_slice("=", 1).to_float(), 0.0, 1.0)
		elif a.is_valid_int():
			positional.append(a.to_int())
		i += 1
	if not positional.is_empty():
		days = maxi(1, positional[0])
		for k in range(1, positional.size()):
			seeds.append(positional[k])


# --- Bir oyun -------------------------------------------------------------------------------

## Botun o anki işi: {"type": "order"/"pack"/"putaway", "order", "until", "target"}
var _job: Dictionary = {}
var _defer: Dictionary = {}      # dikkatsiz oyuncu: sipariş id -> bu dakikadan önce dokunma (-1: erteleme yok)
var _bot_rng := RandomNumberGenerator.new()


func _run(seed_value: int) -> Dictionary:
	var s := GameState.new_game(GameData.load_default(), seed_value)
	s.tutorial_step = -1
	s.events.clear()
	_job = {}
	_defer = {}
	_bot_rng.seed = seed_value * 7919 + 17
	var profile_name := "dikkatsiz(%d%%)" % roundi(sloppy_rate * 100) if sloppy else "iyi"
	print("")
	print("=== Tohum %d · %s oyuncu · %d gün ===" % [seed_value, profile_name, days])
	print("%3s %4s %4s %7s %6s %6s %7s %8s %3s %4s %-14s %s" % ["gün", "sip", "geç", "kazanç", "bahş", "hedef", "gider", "kasa", "sv", "★", "hedefler", "notlar"])
	var sum := {"seed": seed_value, "level_day": {}, "min_money": s.money, "debt_days": 0,
		"goals": {}, "delivered": 0, "late": 0, "interest": 0, "rescues": 0, "tips": 0,
		"goal_rewards": 0, "income": 0, "final_money": 0, "final_level": 1, "final_stars": 0.0,
		"final_xp": 0, "automation": [], "racks": 0}
	var notes: Array[String] = []
	var day_min := s.money
	for d in days:
		while not s.clock.day_over:
			_bot_act(s)
			s.step(1.0)
			day_min = mini(day_min, s.money)
			_drain_events(s, sum, notes)
		# Gün sonu kaydı (kira ve faiz _close_day'de düştü).
		var st := s.day_stats
		var expenses := int(st["box_costs"]) + int(st["courier_costs"]) + int(st["supply_costs"]) \
			+ int(st["rent"]) + int(st["interest"])
		var goal_marks: PackedStringArray = []
		for g: Dictionary in s.goals:
			var kind := str(g["kind"])
			var gs: Dictionary = sum["goals"].get(kind, {"done": 0, "total": 0})
			gs["total"] = int(gs["total"]) + 1
			if g["done"]:
				gs["done"] = int(gs["done"]) + 1
			sum["goals"][kind] = gs
			goal_marks.append("%s%s" % [_goal_short(kind), "✓" if g["done"] else "✗"])
		if int(st.get("investments", 0)) > 0:
			notes.append("yatırım %d" % int(st["investments"]))
		if int(st["interest"]) > 0:
			notes.append("faiz %d" % int(st["interest"]))
		print("%3d %4d %4d %7d %6d %6d %7d %8d %3d %4s %-14s %s" % [s.clock.day(), int(st["delivered"]), int(st["late"]),
			int(st["income"]), int(st["tips"]), int(st["goal_rewards"]), expenses, s.money, s.level,
			("%.2f" % s.stars), " ".join(goal_marks), ", ".join(PackedStringArray(notes))])
		csv_lines.append(",".join([profile_name, str(seed_value), str(s.clock.day()), str(st["delivered"]), str(st["late"]),
			str(st["income"]), str(st["tips"]), str(st["goal_rewards"]), str(st["box_costs"]), str(st["courier_costs"]),
			str(st["supply_costs"]), str(st["rent"]), str(st["interest"]), str(st.get("investments", 0)), str(s.money),
			str(day_min), str(s.xp), str(s.level), "%.2f" % s.stars,
			str(s.goals[0]["kind"]), str(int(s.goals[0]["done"])), str(s.goals[1]["kind"]), str(int(s.goals[1]["done"])),
			"\"%s\"" % "; ".join(PackedStringArray(notes))]))
		sum["delivered"] = int(sum["delivered"]) + int(st["delivered"])
		sum["late"] = int(sum["late"]) + int(st["late"])
		sum["interest"] = int(sum["interest"]) + int(st["interest"])
		sum["tips"] = int(sum["tips"]) + int(st["tips"])
		sum["goal_rewards"] = int(sum["goal_rewards"]) + int(st["goal_rewards"])
		sum["income"] = int(sum["income"]) + int(st["income"])
		sum["min_money"] = mini(int(sum["min_money"]), day_min)
		if s.money < 0:
			sum["debt_days"] = int(sum["debt_days"]) + 1
		notes = []
		day_min = s.money
		if d < days - 1:
			s.start_next_day()
			_drain_events(s, sum, notes)   # gün başındaki tedarikçi desteği yeni günün notuna düşer
	sum["final_money"] = s.money
	sum["final_level"] = s.level
	sum["final_stars"] = s.stars
	sum["final_xp"] = s.xp
	sum["automation"] = s.automation.duplicate()
	sum["racks"] = s.shelves.size()
	_print_seed_summary(sum)
	return sum


func _drain_events(s: GameState, sum: Dictionary, notes: Array[String]) -> void:
	for e: Dictionary in s.events:
		match str(e["type"]):
			"level_up":
				var lv := int(e["level"])
				if not sum["level_day"].has(lv):
					sum["level_day"][lv] = s.clock.day()
				notes.append("sv%d" % lv)
			"rescue_supply":
				sum["rescues"] = int(sum["rescues"]) + 1
				notes.append("DESTEK %d₺" % int(e["cost"]))
			"automation_bought":
				notes.append("+%s" % str(e["id"]))
			"rack_bought":
				notes.append("+raf")
	s.events.clear()


# --- Bot ------------------------------------------------------------------------------------

func _bot_act(s: GameState) -> void:
	var now := s.clock.minute
	# Her 15 dakikada stok ve yatırım kararı.
	if now % 15 == 0:
		_resupply(s)
		_invest(s)
	if not _job.is_empty():
		if now < int(_job["until"]):
			return
		_finish_job(s)
	_start_job(s)


func _start_job(s: GameState) -> void:
	var now := s.clock.minute
	var slow := SLOPPY_SLOWNESS if sloppy else 1.0
	# 1) Robotun masaya bıraktığı (paketleme robotu yoksa) hazır siparişi paketle.
	if not Automation.PACKER in s.automation:
		var ready := s.ready_order()
		if ready != null:
			_job = {"type": "pack", "order": ready.id, "until": now + ceili(_pack_minutes(s) * slow)}
			return
	# 2) Alım saati en yakın, stoğu yeten bekleyen sipariş.
	var best: Order = null
	var best_key := 0
	for o: Order in s.orders.values():
		if o.status != Order.Status.NEW or o.picker != 0 or o.packer != 0 or o.is_staged():
			continue
		if s.waiting_for_stock(o) or not _may_touch(s, o):
			continue
		var pickup := s.next_pickup(o.carrier_id)
		var key := (pickup if pickup >= 0 else 1 << 30) * 4096 + o.deadline
		if best == null or key < best_key or (key == best_key and o.id < best.id):
			best = o
			best_key = key
	if best != null and s.select_order(best.id):
		var units := 0
		for pid: String in best.items:
			var need: int = best.items[pid] - best.staged.get(pid, 0)
			if need > 0:
				var got := s.take_stock(pid, need)
				s.player.cart[pid] = int(s.player.cart.get(pid, 0)) + got
				units += got
		var m := WALK_BASE + WALK_PER_LINE * (best.items.size() - 1) \
			+ s.data.bal_float("action_minutes") * units + _pack_minutes(s)
		_job = {"type": "order", "order": best.id, "until": now + ceili(m * slow)}
		return
	# 3) Boşta: mal kabuldeki bir koliyi rafa diz.
	var target := s.take_carton()
	if target >= 0:
		_job = {"type": "putaway", "target": target, "until": now + ceili(PUTAWAY_MINUTES * slow)}


func _finish_job(s: GameState) -> void:
	var j := _job
	_job = {}
	match str(j["type"]):
		"order", "pack":
			var p := s.begin_packing()
			if p == null:
				# Bir şey ters gitti (ör. sepet eksik): siparişi bırak, ürünler rafa döner.
				s.release_order()
				return
			if not (p.select_box(p.recommended()) and p.tape() and p.print_label() and s.put_on_conveyor(p)):
				s.abort_packing(p)
				s.release_order()
		"putaway":
			s.store_carton(int(j["target"]))
			s.return_carton()


func _pack_minutes(s: GameState) -> float:
	var m := s.data.bal_float("pack_minutes")
	if Automation.TAPE in s.automation:
		m -= MACHINE_SAVING
	if Automation.LABEL in s.automation:
		m -= MACHINE_SAVING
	return maxf(1.0, m)


## Dikkatsiz oyuncu: siparişlerin bir kısmını teslim saati geçene kadar elden bırakır.
func _may_touch(s: GameState, o: Order) -> bool:
	if not sloppy:
		return true
	if not _defer.has(o.id):
		_defer[o.id] = o.deadline + 1 if _bot_rng.randf() < sloppy_rate else -1
	return s.clock.minute >= int(_defer[o.id])


## Rafı olan her ürün stok + yoldaki SUPPLY_AT'e inince rafları dolduracak kadar (koli katı) tedarik.
func _resupply(s: GameState) -> void:
	var cu := s.data.bal_int("carton_units")
	for pid in s.data.products_unlocked_at(s.level):
		var ids := s.shelves_for(pid)
		if ids.is_empty():
			continue
		var cap := 0
		for id in ids:
			cap += s.shelves[id].capacity
		var have := s.stock_units(pid) + s.incoming_units(pid)
		if have > SUPPLY_AT:
			continue
		var units := mini(cap - have, s.money / maxi(1, s.unit_cost(pid)))
		units = units / cu * cu
		if units > 0:
			s.order_supply_units(pid, units)


## Önce yeni açılan ürünlere raf (boş raf yoksa satın al), sonra sıradaki otomasyon.
## Her alımdan sonra kasada INVEST_RESERVE kalmalı.
func _invest(s: GameState) -> void:
	var cu := s.data.bal_int("carton_units")
	for pid in s.data.products_unlocked_at(s.level):
		if not s.shelves_for(pid).is_empty():
			continue
		var free_id := _empty_shelf(s)
		if free_id < 0:
			if s.money < s.rack_price() + INVEST_RESERVE or s.buy_rack() != "ok":
				break
			free_id = _empty_shelf(s)
		if free_id < 0 or not s.assign_shelf(free_id, pid):
			break
		if s.money >= s.unit_cost(pid) * cu + INVEST_RESERVE:
			s.order_supply_units(pid, cu)
	for id in Automation.order_list(s.data):
		if id in s.automation:
			continue
		if s.money >= int(Automation.info(s.data, id)["price"]) + INVEST_RESERVE:
			Automation.buy(s, id)
		break


func _empty_shelf(s: GameState) -> int:
	for id: int in s.shelves:
		if not s.shelves[id].is_assigned():
			return id
	return -1


# --- Özetler --------------------------------------------------------------------------------

func _goal_short(kind: String) -> String:
	match kind:
		DailyGoals.ON_TIME:
			return "Z"
		DailyGoals.INCOME:
			return "K"
		_:
			return "G"


func _goal_name(kind: String) -> String:
	match kind:
		DailyGoals.ON_TIME:
			return "zamanında (Z)"
		DailyGoals.INCOME:
			return "kazanç (K)"
		_:
			return "gecikmesiz (G)"


func _level_day_text(sum: Dictionary, lv: int) -> String:
	return "gün %d" % int(sum["level_day"][lv]) if sum["level_day"].has(lv) else "—"


func _print_seed_summary(sum: Dictionary) -> void:
	var delivered := int(sum["delivered"])
	print("-- Özet: seviye 2: %s · seviye 5: %s · seviye 10: %s · son seviye %d (%d XP)" % [
		_level_day_text(sum, 2), _level_day_text(sum, 5), _level_day_text(sum, 10), int(sum["final_level"]), int(sum["final_xp"])])
	print("   en düşük kasa %d · borçlu gün %d · faiz toplam %d · tedarikçi desteği %d kez · son kasa %d · son ★ %.2f" % [
		int(sum["min_money"]), int(sum["debt_days"]), int(sum["interest"]), int(sum["rescues"]), int(sum["final_money"]), float(sum["final_stars"])])
	print("   teslim %d · geç %d (%%%d) · kazanç %d · bahşiş %d (%%%.1f) · hedef ödülü %d (%%%.1f)" % [
		delivered, int(sum["late"]), roundi(100.0 * int(sum["late"]) / maxi(1, delivered)),
		int(sum["income"]), int(sum["tips"]), 100.0 * int(sum["tips"]) / maxi(1, int(sum["income"])),
		int(sum["goal_rewards"]), 100.0 * int(sum["goal_rewards"]) / maxi(1, int(sum["income"]))])
	var parts: PackedStringArray = []
	for kind: String in DailyGoals.KINDS:
		if sum["goals"].has(kind):
			var g: Dictionary = sum["goals"][kind]
			parts.append("%s %d/%d" % [_goal_name(kind), int(g["done"]), int(g["total"])])
	print("   hedefler: %s" % " · ".join(parts))
	print("   raf %d · otomasyon: %s" % [int(sum["racks"]), ", ".join(sum["automation"]) if not sum["automation"].is_empty() else "yok"])


func _print_overall(all: Array[Dictionary]) -> void:
	if all.size() < 2:
		return
	print("")
	print("=== Tüm tohumlar (%d) ===" % all.size())
	for lv in [2, 5, 10]:
		var ds: PackedStringArray = []
		for sum in all:
			ds.append(str(sum["level_day"].get(lv, "—")))
		print("seviye %d'e ulaşılan gün: %s" % [lv, ", ".join(ds)])
	var totals := {}
	var mins: PackedStringArray = []
	var debts := 0
	var rescues := 0
	for sum in all:
		mins.append(str(sum["min_money"]))
		debts += int(sum["debt_days"])
		rescues += int(sum["rescues"])
		for kind: String in sum["goals"]:
			var t: Dictionary = totals.get(kind, {"done": 0, "total": 0})
			t["done"] = int(t["done"]) + int(sum["goals"][kind]["done"])
			t["total"] = int(t["total"]) + int(sum["goals"][kind]["total"])
			totals[kind] = t
	print("en düşük kasa: %s · borçlu gün toplam %d · tedarikçi desteği toplam %d" % [", ".join(mins), debts, rescues])
	var parts: PackedStringArray = []
	for kind: String in DailyGoals.KINDS:
		if totals.has(kind):
			var t: Dictionary = totals[kind]
			parts.append("%s %%%d (%d/%d)" % [_goal_name(kind), roundi(100.0 * int(t["done"]) / maxi(1, int(t["total"]))), int(t["done"]), int(t["total"])])
	print("hedef tutma: %s" % " · ".join(parts))

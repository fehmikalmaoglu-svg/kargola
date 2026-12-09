## Başsız denge simülatörü: sahne olmadan GameState'i bir botla N gün oynatır ve gün gün
## ekonomiyi (kazanç, bahşiş, hedef ödülü, giderler, kasa, seviye, memnuniyet, hedefler, borç
## faizi, tedarikçi desteği) yazdırır. Kayıt dosyalarına dokunmaz.
##
##   godot --headless --path . --script res://tools/balance_sim.gd -- [gün] [tohum...] [--sloppy[=oran]]
##       [--ads[=plan]] [--workers=N] [--technician] [--no-upgrades] [--no-deals] [--no-invest] [--csv <yol>]
##
## Varsayılan: 15 gün, tohumlar 1 2 3, iyi oyuncu. --sloppy: siparişlerin bir kısmını (varsayılan %30)
## bilerek teslim saatinden sonraya bırakan ve daha yavaş çalışan dikkatsiz oyuncu.
## --ads[=plan]: reklam bitince parası yetiyorsa yenisini başlatır (varsayılan local_ad).
## --workers=N: parası yettikçe N çalışana kadar işe alır (sırayla toplayıcı/paketleyici).
## Haftalık yükseltme teklifinden parası yetenini alır; --no-upgrades almaz.
## Kurumsal sözleşme teklifinin küçüğünü teminatı yetiyorsa kabul eder; --no-deals almaz.
## Geç oyun yatırımlarını ve prestij alımlarını (Investments) ucuzdan pahalıya alır; --no-invest almaz.
## Robot durumu %35'in altına inince parayla bakım yaptırır; --technician bir teknisyen işe alır (bakımı o yapar).
## Kampanyalar (Kara Cuma vb.) takvimden kendiliğinden işler. "meşg": botun gün içinde meşgul olduğu oran.
extends SceneTree

# --- Botun zaman modeli (oyun dakikası) --------------------------------------------------
## Sipariş başına yürüyüş: masa ↔ raflar arası temel tur + her ek kalem için bir raf daha.
const WALK_BASE := 4.0
const WALK_PER_LINE := 1.0
## Mal kabulden rafa bir koli taşıma turu.
const PUTAWAY_MINUTES := 5.0

# --- Botun stratejisi ---------------------------------------------------------------------
## Stok + yoldaki bu adede inince rafları dolduracak kadar tedarik verilir.
const SUPPLY_AT := 6
## Yatırımdan (raf, otomasyon) sonra kasada en az bu kadar kalmalı.
const INVEST_RESERVE := 400
## Büyük yatırım ve prestij alımlarından sonra kasada kalması gereken tutar.
const BIG_RESERVE := 5000
## Dikkatsiz oyuncu: elle iş süresi çarpanı.
const SLOPPY_SLOWNESS := 1.5

var days := 15
var seeds: Array[int] = []
var sloppy := false
var sloppy_rate := 0.3
var ads_plan := ""
var bot_workers := 0
var buy_upgrades := true
var do_deals := true
var do_big_invest := true
var hire_technician := false
var do_research := true
var do_launch := true
var csv_path := ""
var csv_lines: PackedStringArray = []


func _initialize() -> void:
	_parse_args(OS.get_cmdline_user_args())
	if seeds.is_empty():
		seeds = [1, 2, 3]
	csv_lines.append("profil,tohum,gun,siparis,gec,kazanc,bahsis,hedef_odulu,kutu,kurye,tedarik,kira,maas,reklam,faiz,yatirim,kasa,en_dusuk_kasa,xp,seviye,yildiz,hedef1,hedef1_tutuldu,hedef2,hedef2_tutuldu,mesgul,isletme,vergi,destek")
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
		elif a.begins_with("--ads"):
			ads_plan = a.get_slice("=", 1) if a.contains("=") else "local_ad"
		elif a == "--technician":
			hire_technician = true
		elif a == "--no-launch":
			do_launch = false
		elif a == "--no-research":
			do_research = false
		elif a == "--no-deals":
			do_deals = false
		elif a == "--no-invest":
			do_big_invest = false
		elif a == "--no-upgrades":
			buy_upgrades = false
		elif a.begins_with("--workers="):
			bot_workers = maxi(0, a.get_slice("=", 1).to_int())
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
	if ads_plan != "":
		profile_name += "+reklam(%s)" % ads_plan
	if bot_workers > 0:
		profile_name += "+%d çalışan" % bot_workers
	if not buy_upgrades:
		profile_name += " (yükseltmesiz)"
	if hire_technician:
		profile_name += "+teknisyen"
	if not do_research:
		profile_name += " (Ar-Gesiz)"
	if not do_launch:
		profile_name += " (ürün çıkarmasız)"
	print("")
	print("=== Tohum %d · %s oyuncu · %d gün ===" % [seed_value, profile_name, days])
	print("%3s %4s %4s %7s %6s %6s %7s %8s %3s %4s %4s %-14s %s" % ["gün", "sip", "geç", "kazanç", "bahş", "hedef", "gider", "kasa", "sv", "★", "meşg", "hedefler", "notlar"])
	var sum := {"seed": seed_value, "level_day": {}, "min_money": s.money, "debt_days": 0,
		"goals": {}, "delivered": 0, "late": 0, "interest": 0, "rescues": 0, "tips": 0,
		"goal_rewards": 0, "income": 0, "final_money": 0, "final_level": 1, "final_stars": 0.0,
		"final_xp": 0, "automation": [], "racks": 0, "salaries": 0, "marketing": 0, "busy": 0,
		"expenses": 0, "investments": 0, "workers": 0, "days": days}
	var notes: Array[String] = []
	var day_min := s.money
	var day_len := s.data.bal_int("day_end_minute") - s.data.bal_int("day_start_minute")
	for d in days:
		var busy := 0
		var camp := str(s.active_campaign().get("name", ""))
		if camp != "":
			notes.append("kampanya: %s" % camp)
		while not s.clock.day_over:
			_bot_act(s)
			if not _job.is_empty():
				busy += 1
			s.step(1.0)
			day_min = mini(day_min, s.money)
			_drain_events(s, sum, notes)
		# Gün sonu kaydı (kira ve faiz _close_day'de düştü).
		var st := s.day_stats
		var expenses := int(st["box_costs"]) + int(st["courier_costs"]) + int(st["supply_costs"]) \
			+ int(st["rent"]) + int(st["interest"]) + int(st.get("salaries", 0)) + int(st.get("marketing", 0)) 			+ int(st.get("maintenance", 0)) + int(st.get("utilities", 0)) + int(st.get("tax", 0))
		var busy_pct := roundi(100.0 * busy / maxi(1, day_len))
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
		print("%3d %4d %4d %7d %6d %6d %7d %8d %3d %4s %3d%% %-14s %s" % [s.clock.day(), int(st["delivered"]), int(st["late"]),
			int(st["income"]), int(st["tips"]), int(st["goal_rewards"]), expenses, s.money, s.level,
			("%.2f" % s.stars), busy_pct, " ".join(goal_marks), ", ".join(PackedStringArray(notes))])
		csv_lines.append(",".join([profile_name, str(seed_value), str(s.clock.day()), str(st["delivered"]), str(st["late"]),
			str(st["income"]), str(st["tips"]), str(st["goal_rewards"]), str(st["box_costs"]), str(st["courier_costs"]),
			str(st["supply_costs"]), str(st["rent"]), str(st.get("salaries", 0)), str(st.get("marketing", 0)),
			str(st["interest"]), str(st.get("investments", 0)), str(s.money),
			str(day_min), str(s.xp), str(s.level), "%.2f" % s.stars,
			str(s.goals[0]["kind"]), str(int(s.goals[0]["done"])), str(s.goals[1]["kind"]), str(int(s.goals[1]["done"])),
			str(busy_pct), str(st.get("utilities", 0)), str(st.get("tax", 0)), "\"%s\"" % "; ".join(PackedStringArray(notes))]))
		sum["salaries"] = int(sum["salaries"]) + int(st.get("salaries", 0))
		sum["marketing"] = int(sum["marketing"]) + int(st.get("marketing", 0))
		sum["maintenance"] = int(sum.get("maintenance", 0)) + int(st.get("maintenance", 0))
		sum["utilities"] = int(sum.get("utilities", 0)) + int(st.get("utilities", 0))
		sum["tax"] = int(sum.get("tax", 0)) + int(st.get("tax", 0))
		sum["expenses"] = int(sum["expenses"]) + expenses
		sum["investments"] = int(sum["investments"]) + int(st.get("investments", 0))
		sum["busy"] = int(sum["busy"]) + busy_pct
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
	sum["workers"] = s.workers.size()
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
			"zone_bought":
				notes.append("+bölge %s" % str(e["zone"]))
			"worker_hired":
				notes.append("+çalışan(%s)" % str(e["role"]))
			"advertising_started":
				notes.append("reklam")
			"robot_broken":
				notes.append("ARIZA %s" % str(e["robot"]))
				sum["breakdowns"] = int(sum.get("breakdowns", 0)) + 1
			"robot_repaired":
				if str(e["by"]) == "money":
					notes.append("bakım %d" % int(e["cost"]))
			"contract_signed":
				notes.append("anlaşma %s" % str(e["carrier_id"]))
				sum["contract_spend"] = int(sum.get("contract_spend", 0)) + int(e["price"])
			"upgrade_bought":
				notes.append("+%s%d" % [str(e["id"]), int(e["level"])])
				sum["upgrade_spend"] = int(sum.get("upgrade_spend", 0)) + int(e["price"])
			"research_started":
				notes.append("Ar-Ge %s" % str(e["id"]))
				sum["research_spend"] = int(sum.get("research_spend", 0)) + int(e["price"])
			"launch_sampled", "launch_live":
				notes.append(("numune %s" if e["type"] == "launch_sampled" else "lansman %s") % str(e["product_id"]))
				sum["launch_spend"] = int(sum.get("launch_spend", 0)) + int(e["price"])
				if e["type"] == "launch_live":
					sum["launched"] = int(sum.get("launched", 0)) + 1
			"research_done":
				sum["research_done"] = int(sum.get("research_done", 0)) + 1
			"investment_bought":
				notes.append("+%s" % str(e["id"]))
				var bkey := "big_" + str(e["kind"])
				sum[bkey] = int(sum.get(bkey, 0)) + int(e["price"])
				sum["big_last_day"] = s.clock.day()
				sum["big_count"] = int(sum.get("big_count", 0)) + 1
			"deal_started":
				notes.append("sözleşme %s (%d)" % [str(e["client"]), int(e["orders"])])
			"deal_done":
				notes.append("SÖZLEŞME ✓ +%d%s" % [int(e["reward"]), " kademe↑" if bool(e["tier_up"]) else ""])
				sum["deals_done"] = int(sum.get("deals_done", 0)) + 1
				sum["deal_rewards"] = int(sum.get("deal_rewards", 0)) + int(e["reward"])
				if bool(e["tier_up"]) and not sum.has("tier_day_%d" % int(e["tier"])):
					sum["tier_day_%d" % int(e["tier"])] = s.clock.day()
			"deal_failed":
				notes.append("SÖZLEŞME ✗ (%s)" % str(e["reason"]))
				sum["deals_failed"] = int(sum.get("deals_failed", 0)) + 1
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
	# 1) Masada hazır bekleyen siparişi paketle (paketleme robotu varsa yalnız robotun almadığı özel siparişi).
	var ready := s.ready_order()
	if ready != null and (not Automation.PACKER in s.automation or ready.is_special()):
		_job = {"type": "pack", "order": ready.id, "until": now + ceili(s.packing_minutes(ready) * slow)}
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
			+ s.data.bal_float("action_minutes") * units + s.packing_minutes(best)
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
	for pid in s.available_products():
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
	for pid in s.available_products():
		if not s.shelves_for(pid).is_empty():
			continue
		var free_id := _empty_shelf(s)
		if free_id < 0 and s.can_buy_rack() == "full":
			_buy_next_zone(s)   # raf yeri kalmadı: sıradaki ek bölgeyi aç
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
	if bot_workers > s.workers.size() and not s.worker_candidates.is_empty():
		var c: Dictionary = s.worker_candidates[0]
		# Beş günlük maaşı kasada tutabiliyorsa işe alır.
		if s.money >= int(c["hire_cost"]) + int(c["salary"]) * 5 + INVEST_RESERVE:
			WorkerSystem.hire(s, 0, WorkerSystem.PICKER if s.workers.size() % 2 == 0 else WorkerSystem.PACKER)
	# Robot bakımı: teknisyen yoksa durum %35'in altına inince parayla.
	for key: String in Automation.ROBOT_IDS:
		if Automation.condition(s, key) < 0.35 and not _has_technician(s) 				and s.money >= Automation.repair_cost(s, key) + INVEST_RESERVE:
			Automation.repair(s, key)
	if hire_technician and not _has_technician(s) and Automation.PICKER in s.automation and not s.worker_candidates.is_empty():
		var tc: Dictionary = s.worker_candidates[0]
		if s.money >= int(tc["hire_cost"]) + int(tc["salary"]) * 5 + INVEST_RESERVE:
			WorkerSystem.hire(s, 0, WorkerSystem.TECHNICIAN)
	# Kargo anlaşmaları: şartı sağlanan firmayla parası yetince anlaşır; kendi kargosunu da kurar.
	for cid: String in s.data.carrier_order:
		if cid in s.contracts or s.money < s.contract_cost(cid) + INVEST_RESERVE:
			continue
		if cid == s.data.own_carrier_id():
			s.found_own_carrier("Sim Kargo")
		else:
			s.sign_contract(cid)
	if do_deals and not Corporate.is_active(s) and not s.deal_offer.is_empty() 			and s.money >= int(s.deal_offer[0]["deposit"]) + INVEST_RESERVE:
		Corporate.accept(s, 0)
	if do_big_invest:
		var pick := ""
		for item: Dictionary in s.data.investments:
			var iid := str(item["id"])
			if Investments.can_buy(s, iid) == "ok" and (pick == "" or int(item["price"]) < int(Investments.info(s.data, pick)["price"])):
				pick = iid
		if pick != "" and s.money >= int(Investments.info(s.data, pick)["price"]) + BIG_RESERVE:
			Investments.buy(s, pick)
	if buy_upgrades:
		for uid: String in s.upgrade_offer:
			if s.money >= Upgrades.price(s, uid) + INVEST_RESERVE and Upgrades.buy(s, uid) == "ok":
				break
	# Ürün çıkarma: talebi orta/yüksek çıkanın lansmanını yapar; yoksa en ucuz numuneyi alır (aynı anda bir).
	if do_launch and ProductLaunch.is_unlocked(s):
		var waiting := false
		for pid: String in s.data.launch_products():
			if ProductLaunch.stage(s, pid) == ProductLaunch.SAMPLE:
				waiting = true
			elif ProductLaunch.stage(s, pid) == ProductLaunch.TESTED and ProductLaunch.demand_tier(s, pid) >= 1 					and s.money >= ProductLaunch.launch_cost(s, pid) + INVEST_RESERVE * 3:
				ProductLaunch.launch(s, pid)
		if not waiting:
			for pid: String in s.data.launch_products():
				if ProductLaunch.can_sample(s, pid) == "ok" and s.money >= ProductLaunch.sample_cost(s, pid) + INVEST_RESERVE * 3:
					ProductLaunch.sample(s, pid)
					break
	# Ar-Ge: başlatılabilenlerin en ucuzu, kasada yedek kalıyorsa.
	if do_research and s.research_active == "" and Research.is_unlocked(s):
		var best := ""
		for node: Dictionary in s.data.research:
			var rid := str(node["id"])
			if Research.can_start(s, rid) == "ok" and s.money >= int(node["price"]) + INVEST_RESERVE 					and (best == "" or int(node["price"]) < int(Research.info(s.data, best)["price"])):
				best = rid
		if best != "":
			Research.start(s, best)
	if ads_plan != "" and s.marketing_days_left <= 0:
		for plan: Dictionary in s.data.marketing_plans:
			if str(plan["id"]) == ads_plan and s.money >= int(plan["price"]) + INVEST_RESERVE:
				s.start_advertising(ads_plan)


func _has_technician(s: GameState) -> bool:
	for w: Dictionary in s.workers:
		if str(w.get("role", "")) == WorkerSystem.TECHNICIAN:
			return true
	return false


func _buy_next_zone(s: GameState) -> void:
	for zid: String in s.data.zone_order:
		if s.can_buy_zone(zid) == "ok" and s.money >= int(s.data.zones[zid]["price"]) + INVEST_RESERVE:
			s.buy_zone(zid)
			return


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
	print("   giderler %d (maaş %d, reklam %d) · yatırım %d · ortalama meşguliyet %%%d" % [int(sum["expenses"]),
		int(sum["salaries"]), int(sum["marketing"]), int(sum["investments"]), roundi(float(sum["busy"]) / maxi(1, int(sum["days"])))])
	print("   yükseltme harcaması %d · robot bakımı %d · arıza %d" % [int(sum.get("upgrade_spend", 0)),
		int(sum.get("maintenance", 0)), int(sum.get("breakdowns", 0))])
	print("   ürün çıkarma harcaması %d · lansman %d" % [int(sum.get("launch_spend", 0)), int(sum.get("launched", 0))])
	print("   kargo anlaşması harcaması %d" % int(sum.get("contract_spend", 0)))
	print("   Ar-Ge harcaması %d · tamamlanan %d / %d" % [int(sum.get("research_spend", 0)),
		int(sum.get("research_done", 0)), GameData.load_default().research.size()])
	var tdays: PackedStringArray = []
	for t in range(1, Corporate.TIER_NAMES.size()):
		tdays.append("%d: %s" % [t, str(sum.get("tier_day_%d" % t, "—"))])
	print("   kurumsal sözleşme: tamam %d · bozuldu %d · ödül %d · kademe günleri %s" % [int(sum.get("deals_done", 0)),
		int(sum.get("deals_failed", 0)), int(sum.get("deal_rewards", 0)), ", ".join(tdays)])
	print("   işletme gideri %d · vergi %d · büyük yatırım %d · prestij %d (alınan %d / %d, son alım günü %s)" % [
		int(sum.get("utilities", 0)), int(sum.get("tax", 0)), int(sum.get("big_invest", 0)), int(sum.get("big_prestige", 0)),
		int(sum.get("big_count", 0)), GameData.load_default().investments.size(), str(sum.get("big_last_day", "—"))])
	print("   raf %d · çalışan %d · otomasyon: %s" % [int(sum["racks"]), int(sum["workers"]), ", ".join(sum["automation"]) if not sum["automation"].is_empty() else "yok"])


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
	var finals: PackedStringArray = []
	var late := 0
	var delivered := 0
	var busy := 0
	var day_count := 0
	var salaries := 0
	var marketing := 0
	for sum in all:
		finals.append(str(sum["final_money"]))
		late += int(sum["late"])
		delivered += int(sum["delivered"])
		busy += int(sum["busy"])
		day_count += int(sum["days"])
		salaries += int(sum["salaries"])
		marketing += int(sum["marketing"])
	print("son kasa: %s · teslim %d, geç %%%d · meşguliyet %%%d · maaş %d · reklam %d" % [", ".join(finals), delivered,
		roundi(100.0 * late / maxi(1, delivered)), roundi(float(busy) / maxi(1, day_count)), salaries, marketing])
	var parts: PackedStringArray = []
	for kind: String in DailyGoals.KINDS:
		if totals.has(kind):
			var t: Dictionary = totals[kind]
			parts.append("%s %%%d (%d/%d)" % [_goal_name(kind), roundi(100.0 * int(t["done"]) / maxi(1, int(t["total"]))), int(t["done"]), int(t["total"])])
	print("hedef tutma: %s" % " · ".join(parts))

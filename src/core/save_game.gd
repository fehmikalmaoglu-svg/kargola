## Kayıt dosyası: GameState <-> JSON. Sahneden bağımsızdır (tarayıcı ve dosya işleri SaveIO'da).
## Dosyada biçim sürümü (VERSION), oyun sürümü ve kayıt zamanı bulunur. Eski biçimler
## `migrate` ile güncellenir; bozuk ya da tanınmayan dosya oyunu çökertmeden reddedilir.
class_name SaveGame
extends RefCounted

## Anlaşma sisteminden önce kargo firmalarının açıldığı seviyeler (eski kayıtları taşımak için).
const LEGACY_CARRIER_LEVELS := {"marti": 1, "cinar": 2, "kargola": 3, "yeni": 5}

const VERSION := 1

## Her alanın beklenen türü: "n" sayı, "s" metin, "b" mantıksal, "a" dizi, "d" sözlük.
const ROOT_SCHEMA := {"version": "n", "saved_at": "n", "clock": "d", "rng": "d",
	"next_order_id": "n", "grid": "d", "shelves": "a", "player": "d", "level": "n", "xp": "n",
	"money": "n", "stars": "n", "orders": "a", "active_order_id": "n", "ramps": "d",
	"ramp_objects": "d", "conveyor": "a", "supply": "a", "receiving": "a", "receiving_object": "n",
	"next_order_at": "n", "day_stats": "d"}
const CLOCK_SCHEMA := {"minute": "n", "speed": "n", "day_over": "b"}
const RNG_SCHEMA := {"seed": "s", "state": "s"}
const GRID_SCHEMA := {"size": "a", "zones": "a", "objects": "a", "next_id": "n"}
const ZONE_SCHEMA := {"id": "s", "rect": "a", "unlocked": "b"}
const OBJECT_SCHEMA := {"id": "n", "kind": "s", "origin": "a", "rot": "n"}
const SHELF_SCHEMA := {"id": "n", "product_id": "s", "capacity": "n", "count": "n"}
const AGENT_SCHEMA := {"cell": "a", "pos": "a", "cart": "d", "carton": "d", "path": "a"}
const ORDER_SCHEMA := {"id": "n", "recipient": "s", "city": "s", "items": "d", "carrier_id": "s",
	"created_at": "n", "deadline": "n", "status": "n", "delivered_at": "n"}
const CONVEYOR_SCHEMA := {"order_id": "n", "carrier_id": "s", "arrive_at": "n"}
const SUPPLY_SCHEMA := {"product_id": "s", "cartons": "n", "arrive_at": "n"}
const CARTON_SCHEMA := {"product_id": "s", "units": "n"}


static func game_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0"))


# --- Yazma ---------------------------------------------------------------------------

static func to_dict(gs: GameState, saved_at: int) -> Dictionary:
	var shelves: Array = []
	for id: int in gs.shelves:
		var sd := gs.shelves[id].to_dict()
		sd["id"] = id
		shelves.append(sd)
	var orders: Array = []
	for o: Order in gs.orders.values():
		orders.append(o.to_dict())
	return {
		"version": VERSION, "game_version": game_version(), "saved_at": saved_at,
		"product_prices": gs.product_prices.duplicate(),
		"clock": gs.clock.to_dict(),
		# RNG durumu 64 bit; JSON sayısı (double) bunu bozar, metin olarak saklanır.
		"rng": {"seed": str(gs.rng.seed), "state": str(gs.rng.state)},
		"hire_rng": {"seed": str(gs.hire_rng.seed), "state": str(gs.hire_rng.state)},
		"next_order_id": gs.generator.next_id,
		"grid": gs.grid.to_dict(), "shelves": shelves, "player": gs.player.to_dict(),
		"level": gs.level, "xp": gs.xp, "money": gs.money, "stars": gs.stars,
		"orders": orders, "active_order_id": gs.active_order_id, "batch": gs.batch.duplicate(),
		"ramps": gs.ramps.duplicate(true), "ramp_objects": gs.ramp_objects.duplicate(), "truck_wait": gs.truck_wait.duplicate(),
		"conveyor": gs.conveyor.duplicate(true), "supply": gs.supply.duplicate(true),
		"receiving": gs.receiving.duplicate(true), "receiving_object": gs.receiving_object,
		"next_order_at": gs.next_order_at, "day_stats": gs.day_stats.duplicate(),
		"automation": gs.automation.duplicate(), "robots": gs.robots.duplicate(true),
		"upgrades": gs.upgrades.duplicate(), "upgrade_offer": gs.upgrade_offer.duplicate(),
		"upgrade_offer_day": gs.upgrade_offer_day,
		"deal_offer": gs.deal_offer.duplicate(true), "deal_offer_day": gs.deal_offer_day, "deal": gs.deal.duplicate(true),
		"deal_points": gs.deal_points, "deals_done": gs.deals_done, "deals_failed": gs.deals_failed,
		"investments": gs.investments.duplicate(),
		"research_done": gs.research_done.duplicate(), "research_active": gs.research_active,
		"research_days_left": gs.research_days_left, "launches": gs.launches.duplicate(true),
		"robot_energy": gs.robot_energy.duplicate(), "robot_condition": gs.robot_condition.duplicate(),
		"packing_upgrade_level": gs.packing_upgrade_level,
		"auto_supply": gs.auto_supply, "recent": gs.recent.duplicate(true), "day_seq": gs.day_seq,
		"profile": gs.profile.to_dict(), "tutorial": gs.tutorial_step,
		"goals": gs.goals.duplicate(true), "workers": gs.workers.duplicate(true),
		"candidates": gs.worker_candidates.duplicate(true),
		"worker_jobs": gs.worker_jobs.duplicate(true), "next_worker_id": gs.next_worker_id,
		"active_marketing_id": gs.active_marketing_id, "marketing_days_left": gs.marketing_days_left,
		"ramp_expansion_levels": gs.ramp_expansion_levels.duplicate(),
		"contracts": gs.contracts.duplicate(), "own_carrier_name": gs.own_carrier_name,
	}


static func to_json(gs: GameState, saved_at: int) -> String:
	return JSON.stringify(_enc(to_dict(gs, saved_at)), "", false, true)


## Godot'nun JSON okuyucusu bazı ondalıkları son bitte yuvarlar; bu, yüklenen oyunun aynı
## şekilde devam etmesini bozar. Geri okununca aynı çıkmayan float'lar "f64:<bitler>" metni olur.
const F64 := "f64:"

static func _enc(v: Variant) -> Variant:
	if v is Dictionary:
		var out := {}
		for k: Variant in v:
			out[k] = _enc(v[k])
		return out
	if v is Array:
		var out: Array = []
		for x: Variant in v:
			out.append(_enc(x))
		return out
	if v is float:
		var f: float = v
		var back: Variant = JSON.parse_string(JSON.stringify(f, "", false, true))
		if back is float and back == f:
			return f
		var b := PackedByteArray()
		b.resize(8)
		b.encode_double(0, f)
		return F64 + str(b.decode_s64(0))
	return v


static func _dec(v: Variant) -> Variant:
	if v is Dictionary:
		var out := {}
		for k: Variant in v:
			out[k] = _dec(v[k])
		return out
	if v is Array:
		var out: Array = []
		for x: Variant in v:
			out.append(_dec(x))
		return out
	if v is String and (v as String).begins_with(F64):
		var bits := (v as String).substr(F64.length())
		if bits.is_valid_int():
			var b := PackedByteArray()
			b.resize(8)
			b.encode_s64(0, bits.to_int())
			return b.decode_double(0)
	return v


# --- Okuma ---------------------------------------------------------------------------

## Sonuç: {"ok": bool, "error": String, "state": GameState, "saved_at": int, "migrated_from": int}
static func parse(data: GameData, text: String) -> Dictionary:
	# JSON.parse_string bozuk metinde konsola hata basar; örnek nesne sessizce hata kodu döner.
	var json := JSON.new()
	var parsed: Variant = json.data if json.parse(text) == OK else null
	if not parsed is Dictionary:
		return _fail("Dosya okunamadı: geçerli bir Kargola kaydı değil.")
	return from_dict(data, parsed)


static func from_dict(data: GameData, raw: Dictionary) -> Dictionary:
	var from_version := int(raw.get("version", 0)) if _is_num(raw.get("version", 0)) else -1
	if from_version < 0:
		return _fail("Kayıt sürümü okunamadı.")
	if from_version > VERSION:
		return _fail("Bu kayıt oyunun daha yeni bir sürümüyle yapılmış (biçim %d)." % from_version)
	var d: Dictionary = migrate(_dec(raw))
	var err := validate(data, d)
	if err != "":
		return _fail("Kayıt bozuk: " + err)
	var gs := _build(data, d)
	if gs == null:
		return _fail("Depo yeni salon düzenine geçti; eski kayıt bu düzene taşınamıyor")
	err = _check_consistency(gs)
	if err != "":
		return _fail("Kayıt tutarsız: " + err)
	return {"ok": true, "error": "", "state": gs, "saved_at": int(d["saved_at"]), "migrated_from": from_version}


static func _fail(msg: String) -> Dictionary:
	return {"ok": false, "error": msg, "state": null, "saved_at": 0, "migrated_from": -1}


## Eski biçimleri sırayla güncel sürüme taşır.
static func migrate(d: Dictionary) -> Dictionary:
	var v := int(d.get("version", 0))
	if v < 1:
		d = _migrate_0_to_1(d)
	d["version"] = VERSION
	return d


## Biçim 0: çalışan, tedarik ve seviye sistemlerinden önceki kayıt (sürüm alanı yok).
static func _migrate_0_to_1(d: Dictionary) -> Dictionary:
	var defaults := {"saved_at": 0, "workers": [], "candidates": [], "worker_jobs": {}, "next_worker_id": 1,
		"supply": [], "receiving": [], "receiving_object": -1, "level": 1, "xp": 0,
		"active_order_id": -1, "conveyor": [], "active_marketing_id": "", "marketing_days_left": 0}
	for k: String in defaults:
		if not d.has(k):
			d[k] = defaults[k]
	if not d.has("hire_rng") and d.get("rng") is Dictionary:
		d["hire_rng"] = (d["rng"] as Dictionary).duplicate()
	var ds: Variant = d.get("day_stats", {})
	if ds is Dictionary:
		for k: String in ["income", "box_costs", "courier_costs", "supply_costs", "salaries", "rent",
				"investments", "delivered", "late"]:
			if not (ds as Dictionary).has(k):
				ds[k] = 0
	return d


## Boş metin: geçerli. Aksi halde ilk sorunun açıklaması.
static func validate(data: GameData, d: Dictionary) -> String:
	var e := _check(d, ROOT_SCHEMA, "kök")
	if e != "": return e
	e = _check(d["clock"], CLOCK_SCHEMA, "saat")
	if e != "": return e
	for k: String in ["rng"]:
		e = _check(d[k], RNG_SCHEMA, k)
		if e != "": return e
		if not (str(d[k]["state"]).is_valid_int() and str(d[k]["seed"]).is_valid_int()):
			return "%s sayı değil" % k
	var g: Dictionary = d["grid"]
	e = _check(g, GRID_SCHEMA, "ızgara")
	if e != "": return e
	if not _is_vec(g["size"], 2): return "ızgara boyutu"
	for z: Variant in g["zones"]:
		e = _check(z, ZONE_SCHEMA, "bölge")
		if e != "": return e
		if not _is_vec(z["rect"], 4): return "bölge alanı"
	for o: Variant in g["objects"]:
		e = _check(o, OBJECT_SCHEMA, "nesne")
		if e != "": return e
		if not WarehouseGrid.KINDS.has(o["kind"]): return "bilinmeyen nesne türü %s" % o["kind"]
		if not _is_vec(o["origin"], 2): return "nesne konumu"
	for s: Variant in d["shelves"]:
		e = _check(s, SHELF_SCHEMA, "raf")
		if e != "": return e
		if s["product_id"] != "" and not data.products.has(s["product_id"]): return "bilinmeyen ürün %s" % s["product_id"]
	e = _check_agent(d["player"], data, "oyuncu")
	if e != "": return e
	for o: Variant in d["orders"]:
		e = _check(o, ORDER_SCHEMA, "sipariş")
		if e != "": return e
		if not data.carriers.has(o["carrier_id"]): return "bilinmeyen kargo firması %s" % o["carrier_id"]
		e = _check_counts(o["items"], data, "sipariş ürünleri")
		if e != "": return e
		e = _check_counts(o.get("staged", {}), data, "masadaki ürünler")
		if e != "": return e
		if int(o["status"]) < 0 or int(o["status"]) > Order.Status.DELIVERED: return "sipariş durumu"
	for cid: String in d["ramps"]:
		if not data.carriers.has(cid) or not d["ramps"][cid] is Array: return "rampa %s" % cid
		for x: Variant in d["ramps"][cid]:
			if not _is_num(x): return "rampa içeriği"
	for cid: String in d["ramp_objects"]:
		if not data.carriers.has(cid) or not _is_num(d["ramp_objects"][cid]): return "rampa nesnesi %s" % cid
	for list_schema: Array in [["conveyor", CONVEYOR_SCHEMA], ["supply", SUPPLY_SCHEMA],
			["receiving", CARTON_SCHEMA]]:
		for x: Variant in d[list_schema[0]]:
			e = _check(x, list_schema[1], list_schema[0])
			if e != "": return e
	for x: Dictionary in d["supply"] + d["receiving"]:
		if not data.products.has(x["product_id"]): return "bilinmeyen ürün %s" % x["product_id"]
	var auto: Variant = d.get("automation", [])
	if not auto is Array: return "otomasyon"
	for a: Variant in auto:
		if not a is String or not Automation.info(data, a).size() > 0: return "bilinmeyen otomasyon"
	var rb: Variant = d.get("robots", {})
	if not rb is Dictionary: return "robotlar"
	for k: String in Automation.ROBOT_KEYS:
		var j: Variant = (rb as Dictionary).get(k, {})
		if not j is Dictionary: return "robot işi"
		var jd: Dictionary = j
		if not jd.is_empty():
			for f: String in ["left", "total"]:
				if not _is_num(jd.get(f)): return "robot işi"
			if jd.has("order") and not _is_num(jd["order"]): return "robot işi"
	for k: String in d["day_stats"]:
		if not _is_num(d["day_stats"][k]): return "gün istatistiği"
	return ""


static func _check_agent(a: Variant, data: GameData, what: String) -> String:
	var e := _check(a, AGENT_SCHEMA, what)
	if e != "": return e
	if not _is_vec(a["cell"], 2) or not _is_vec(a["pos"], 2): return "%s konumu" % what
	for p: Variant in a["path"]:
		if not _is_vec(p, 2): return "%s yolu" % what
	e = _check_counts(a["cart"], data, what + " sepeti")
	if e != "": return e
	if not (a["carton"] as Dictionary).is_empty():
		e = _check(a["carton"], CARTON_SCHEMA, what + " kolisi")
		if e != "": return e
	return ""


static func _check_counts(c: Variant, data: GameData, what: String) -> String:
	if not c is Dictionary:
		return what
	for k: Variant in c:
		if not k is String or not data.products.has(k) or not _is_num(c[k]):
			return what
	return ""


static func _check(v: Variant, schema: Dictionary, what: String) -> String:
	if not v is Dictionary:
		return "%s sözlük değil" % what
	var d: Dictionary = v
	for k: String in schema:
		if not d.has(k):
			return "%s: '%s' eksik" % [what, k]
		var ok := false
		match schema[k]:
			"n": ok = _is_num(d[k])
			"s": ok = d[k] is String
			"b": ok = d[k] is bool
			"a": ok = d[k] is Array
			"d": ok = d[k] is Dictionary
		if not ok:
			return "%s: '%s' türü yanlış" % [what, k]
	return ""


static func _is_num(v: Variant) -> bool:
	return v is int or v is float


static func _is_vec(v: Variant, n: int) -> bool:
	if not v is Array or (v as Array).size() != n:
		return false
	for x: Variant in v:
		if not _is_num(x):
			return false
	return true


static func _build(data: GameData, d: Dictionary) -> GameState:
	var gs := GameState.new()
	gs.data = data
	var saved_prices: Dictionary = d.get("product_prices", {})
	for pid: String in data.product_order:
		gs.product_prices[pid] = int(saved_prices.get(pid, data.product_price(pid)))
	gs.clock = GameClock.new(data)
	gs.clock.load_dict(d["clock"])
	gs.rng.seed = str(d["rng"]["seed"]).to_int()
	gs.rng.state = str(d["rng"]["state"]).to_int()
	var hire_rng: Dictionary = d.get("hire_rng", d["rng"])
	gs.hire_rng.seed = str(hire_rng["seed"]).to_int()
	gs.hire_rng.state = str(hire_rng["state"]).to_int()
	gs.generator = OrderGenerator.new(data)
	gs.generator.next_id = int(d["next_order_id"])
	gs.grid = WarehouseGrid.from_dict(d["grid"])
	gs.grid.ensure_zones(data.zones.values())
	var saved_ramp_levels: Dictionary = d.get("ramp_expansion_levels", {})
	for cid: String in data.carrier_order:
		gs.ramp_expansion_levels[cid] = clampi(int(saved_ramp_levels.get(cid, 0)), 0, data.bal_int("ramp_upgrade_max"))
	if gs.grid.size.x != WarehouseGrid.HALL_SIZE.x or gs.grid.size.y < WarehouseGrid.HALL_SIZE.y:
		return null   # eski serbest inşa düzeni: yeni salona taşınamaz
	# Eski kayıtlarda masa kuzeyden kullanılıyordu (köken (6, 11), rot 2): aynı karelerde güneye çevir.
	for tid in gs.grid.objects_of_kind("table"):
		var o: Dictionary = gs.grid.objects[tid]
		if o["origin"] == Vector2i(6, 11) and int(o["rot"]) == 2:
			o["origin"] = GameState.START_TABLE
			o["rot"] = GameState.TABLE_ROT
	for s: Dictionary in d["shelves"]:
		gs.shelves[int(s["id"])] = Shelf.from_dict(s)
	gs.player = Agent.from_dict(d["player"])
	# Sepet kapasitesi oyun verisinden gelir (eski kayıtlarda daha küçük olabilir).
	gs.packing_upgrade_level = clampi(int(d.get("packing_upgrade_level", 0)), 0, data.bal_int("packing_upgrade_max"))
	gs.player.capacity = gs.cart_capacity()
	gs.player.speed = data.bal_float("walk_cells_per_minute")
	gs.level = int(d["level"])
	gs.xp = int(d["xp"])
	gs.money = int(d["money"])
	gs.stars = float(d["stars"])
	# Kargo anlaşmaları. Eski kayıtlarda firmalar seviyeyle açılıyordu: o seviyede açık olanlar anlaşmalı sayılır.
	gs.contracts.clear()
	var saved_contracts: Variant = d.get("contracts", null)
	if saved_contracts is Array:
		for cid: Variant in saved_contracts:
			if data.carriers.has(str(cid)) and not str(cid) in gs.contracts:
				gs.contracts.append(str(cid))
	else:
		for cid: String in LEGACY_CARRIER_LEVELS:
			if data.carriers.has(cid) and gs.level >= int(LEGACY_CARRIER_LEVELS[cid]):
				gs.contracts.append(cid)
	for cid in data.starter_carriers():
		if not cid in gs.contracts:
			gs.contracts.append(cid)
	gs.own_carrier_name = GameState.clean_carrier_name(str(d.get("own_carrier_name", "")))
	for od: Dictionary in d["orders"]:
		var o := Order.from_dict(od)
		gs.orders[o.id] = o
	gs.active_order_id = int(d["active_order_id"])
	for v: Variant in d.get("batch", []):
		if _is_num(v) and gs.orders.has(int(v)) and not int(v) in gs.batch and int(v) != gs.active_order_id:
			gs.batch.append(int(v))
	for cid in data.carrier_order:
		var ids: Array = []
		for x: Variant in d["ramps"].get(cid, []):
			ids.append(int(x))
		gs.ramps[cid] = ids
	for cid: String in d["ramp_objects"]:
		gs.ramp_objects[cid] = int(d["ramp_objects"][cid])
	var tw: Variant = d.get("truck_wait", {})
	if tw is Dictionary:
		for cid: String in tw:
			if data.carriers.has(cid):
				gs.truck_wait[cid] = int(tw[cid])
	for c: Dictionary in d["conveyor"]:
		gs.conveyor.append({"order_id": int(c["order_id"]), "carrier_id": str(c["carrier_id"]), "arrive_at": int(c["arrive_at"])})
	for s: Dictionary in d["supply"]:
		var entry := {"product_id": str(s["product_id"]), "cartons": int(s["cartons"]), "arrive_at": int(s["arrive_at"])}
		if s.has("units"):
			entry["units"] = int(s["units"])
		gs.supply.append(entry)
	for c: Dictionary in d["receiving"]:
		gs.receiving.append({"product_id": str(c["product_id"]), "units": int(c["units"])})
	gs.receiving_object = int(d["receiving_object"])
	# Eski kayıtlarda mal kabul başka yerde (ör. Kargola rampasının yerinde): rampalardan önce taşınır.
	gs.ensure_receiving_placement()
	for cid in gs.data.carrier_order:
		if not gs.ramp_objects.has(cid) or not gs.grid.objects.has(int(gs.ramp_objects.get(cid, -1))):
			var ramp_id := gs.grid.place("ramp", GameState.RAMP_CELLS[cid], 0)
			if ramp_id >= 0:
				gs.ramp_objects[cid] = ramp_id
			if not gs.ramps.has(cid):
				gs.ramps[cid] = []
	gs.auto_supply = bool(d.get("auto_supply", false))
	gs.day_seq = int(d.get("day_seq", 0))
	gs.profile = Profile.from_dict(d.get("profile", {}))
	# Öğretici yalnızca kayıtta süren bir adım varsa devam eder; eski kayıtlarda yoktur.
	gs.tutorial_step = clampi(int(d.get("tutorial", -1)), -1, Tutorial.step_count() - 1) if _is_num(d.get("tutorial", -1)) else -1
	for r: Variant in d.get("recent", []):
		if r is Dictionary:
			var rd: Dictionary = r
			var items: Dictionary = {}
			for k: String in rd.get("items", {}):
				items[k] = int(rd["items"][k])
			gs.recent.append({"code": str(rd.get("code", "")), "recipient": str(rd.get("recipient", "")),
				"city": str(rd.get("city", "")), "items": items, "carrier_id": str(rd.get("carrier_id", "")),
				"rating": int(rd.get("rating", 0))})
	gs.next_order_at = int(d["next_order_at"])
	gs.day_stats = {}
	for k: String in d["day_stats"]:
		gs.day_stats[k] = int(d["day_stats"][k])
	# Eski kayıtlarda bahşiş, hedef ödülü ve faiz satırları yok.
	for k: String in ["tips", "goal_rewards", "interest", "marketing", "star_gain_c", "star_loss_c", "maintenance"]:
		if not gs.day_stats.has(k):
			gs.day_stats[k] = 0
	if not gs.day_stats.has("stars_start_c"):
		gs.day_stats["stars_start_c"] = roundi(gs.stars * 100.0)
	# Günlük hedefler: eski ya da bozuk kayıtta günün hedefleri yeniden üretilir.
	gs.goals = DailyGoals.from_save(d.get("goals"))
	gs.active_marketing_id = str(d.get("active_marketing_id", ""))
	gs.marketing_days_left = maxi(0, int(d.get("marketing_days_left", 0)))
	if gs.goals.is_empty():
		gs.goals = DailyGoals.make(data, gs.clock.day(), gs.level)
	for a: Variant in d.get("automation", []):
		gs.automation.append(str(a))
	# Haftalık yükseltmeler (eski kayıtta yok): bilinmeyen id atılır, kademe 0..max'a sıkıştırılır.
	var ups: Variant = d.get("upgrades", {})
	if ups is Dictionary:
		for id: Variant in ups:
			var info := Upgrades.info(data, str(id))
			if not info.is_empty() and _is_num(ups[id]):
				var lv := clampi(int(ups[id]), 0, int(info.get("max", 1)))
				if lv > 0:
					gs.upgrades[str(id)] = lv
	var offer: Variant = d.get("upgrade_offer", [])
	if offer is Array:
		for id: Variant in offer:
			if not Upgrades.info(data, str(id)).is_empty() and gs.upgrade_offer.size() < 2:
				gs.upgrade_offer.append(str(id))
	gs.upgrade_offer_day = int(d.get("upgrade_offer_day", 0)) if _is_num(d.get("upgrade_offer_day", 0)) else 0
	# Büyük yatırımlar ve prestij (eski kayıtta yok): bilinmeyen ya da yinelenen id atılır.
	var inv: Variant = d.get("investments", [])
	if inv is Array:
		for id: Variant in inv:
			if not Investments.info(data, str(id)).is_empty() and not str(id) in gs.investments:
				gs.investments.append(str(id))
	# Kurumsal sözleşmeler (eski kayıtta yok): eksik ya da bilinmeyen ürünlü sözleşme atılır.
	var doffer: Variant = d.get("deal_offer", [])
	if doffer is Array:
		for e: Variant in doffer:
			if Corporate.valid_deal(data, e, false) and gs.deal_offer.size() < 2:
				gs.deal_offer.append(_deal_ints(e))
	gs.deal_offer_day = int(d.get("deal_offer_day", 0)) if _is_num(d.get("deal_offer_day", 0)) else 0
	if Corporate.valid_deal(data, d.get("deal", {}), true):
		gs.deal = _deal_ints(d["deal"])
	for key: String in ["deal_points", "deals_done", "deals_failed"]:
		var v: Variant = d.get(key, 0)
		gs.set(key, maxi(0, int(v)) if _is_num(v) else 0)
	# Ar-Ge (eski kayıtta yok): bilinmeyen ya da yinelenen id atılır; yürüyen araştırma geçerli olmalı.
	var rdone: Variant = d.get("research_done", [])
	if rdone is Array:
		for id: Variant in rdone:
			if not Research.info(data, str(id)).is_empty() and not str(id) in gs.research_done:
				gs.research_done.append(str(id))
	var ractive := str(d.get("research_active", ""))
	var rleft: Variant = d.get("research_days_left", 0)
	if ractive != "" and not Research.info(data, ractive).is_empty() and not ractive in gs.research_done 			and _is_num(rleft) and int(rleft) > 0:
		gs.research_active = ractive
		gs.research_days_left = mini(int(rleft), maxi(1, int(Research.info(data, ractive).get("days", 1))))
	# Ürün çıkarma (eski kayıtta yok): yalnız bilinen lansman ürünleri ve geçerli aşamalar.
	var lch: Variant = d.get("launches", {})
	if lch is Dictionary:
		for pid: Variant in lch:
			var e: Variant = lch[pid]
			if not data.is_launch_product(str(pid)) or not e is Dictionary:
				continue
			var st := str(e.get("stage", ""))
			match st:
				ProductLaunch.SAMPLE:
					var dl: Variant = e.get("days_left", 1)
					gs.launches[str(pid)] = {"stage": st, "days_left": clampi(int(dl) if _is_num(dl) else 1, 1, 30)}
				ProductLaunch.TESTED:
					gs.launches[str(pid)] = {"stage": st}
				ProductLaunch.LIVE:
					var ld: Variant = e.get("live_day", 1)
					var sold: Variant = e.get("sold", 0)
					gs.launches[str(pid)] = {"stage": st, "live_day": int(ld) if _is_num(ld) else 1,
						"sold": maxi(0, int(sold) if _is_num(sold) else 0)}
	for worker: Dictionary in d.get("workers", []):
		gs.workers.append(_load_worker(worker, true))
	for candidate: Dictionary in d.get("candidates", []):
		gs.worker_candidates.append(_load_worker(candidate, false))
	if gs.worker_candidates.is_empty() and gs.workers.is_empty():
		WorkerSystem.make_candidates(gs)
	var saved_jobs: Dictionary = d.get("worker_jobs", {})
	for key: Variant in saved_jobs:
		gs.worker_jobs[int(key)] = _load_worker_job(saved_jobs[key])
	gs.next_worker_id = int(d.get("next_worker_id", 1))
	var rb: Dictionary = d.get("robots", {})
	for k: String in Automation.ROBOT_KEYS:
		gs.robots[k] = _load_robot_job(rb.get(k, {}))
	var energy: Dictionary = d.get("robot_energy", {})
	for k: String in Automation.ROBOT_KEYS:
		gs.robot_energy[k] = clampf(float(energy.get(k, 100.0)), 0.0, 100.0)
	var cond: Variant = d.get("robot_condition", {})   # eski kayıtta yok: yeni gibi
	for k: String in Automation.ROBOT_KEYS:
		var cv: Variant = (cond as Dictionary).get(k, 1.0) if cond is Dictionary else 1.0
		gs.robot_condition[k] = clampf(float(cv), 0.0, 1.0) if _is_num(cv) else 1.0
	# Eski kayıtta iş durumu olmayan çalışan siparişlerini serbest bırak.
	for o: Order in gs.orders.values():
		if o.picker > 0 and not gs.worker_jobs.has(o.picker):
			o.picker = 0
			if o.status == Order.Status.PICKING:
				o.status = Order.Status.NEW
		if o.packer > 0 and not gs.worker_jobs.has(o.packer):
			o.packer = 0
			if o.status == Order.Status.PACKING:
				o.status = Order.Status.NEW
	if gs.active_order_id >= 0 and gs.orders.has(gs.active_order_id) and gs.orders[gs.active_order_id].picker != -1:
		gs.active_order_id = -1
	# Turdaki ek siparişler: oyuncunun toplamadığı (durumu bozulmuş) olanlar turdan çıkar.
	for id in gs.batch.duplicate():
		var bo: Order = gs.orders[id]
		if bo.picker != -1 or bo.status != Order.Status.PICKING:
			gs.batch.erase(id)
	if gs.active_order_id < 0 and not gs.batch.is_empty():
		gs.active_order_id = gs.batch.pop_front()
	# Oyuncunun sahiplendiği ama turda olmayan sipariş kalmasın (robot ve çalışanlar atlıyordu).
	for o: Order in gs.orders.values():
		if o.picker == -1 and o.id != gs.active_order_id and not o.id in gs.batch and o.status == Order.Status.PICKING:
			o.picker = 0
			o.status = Order.Status.NEW
	# Otomatik bantlama artık bir otomasyon; eski kayıttaki bantlama parçaları kalkar.
	for id in gs.grid.objects_of_kind("taper"):
		gs.grid.remove(id)
	gs.ensure_conveyor()
	gs.ensure_staging()
	gs.relocate_stuck_agents()
	# Kayıt anında oyuncunun paketleme ekranı açıksa o oturum geri gelmez: sipariş toplamaya döner.
	for o: Order in gs.orders.values():
		if o.packer == -1:
			o.packer = 0
			if o.status == Order.Status.PACKING:
				o.status = Order.Status.PICKING
	gs.fit_deadlines_to_pickups()
	return gs


static func _load_robot_job(v: Variant) -> Dictionary:
	if not v is Dictionary or (v as Dictionary).is_empty():
		return {}
	var j: Dictionary = v
	var out := {"type": str(j.get("type", "")), "left": int(j["left"]), "total": int(j["total"])}
	if j.has("order"):
		out["order"] = int(j["order"])
	if j.has("cart"):
		var cart := {}
		for pid: String in j["cart"]:
			cart[pid] = int(j["cart"][pid])
		out["cart"] = cart
	if j.has("allocations"):
		var allocations: Array[Dictionary] = []
		var order_ids: Array[int] = []
		for allocation: Dictionary in j["allocations"]:
			var items := {}
			for pid: String in allocation.get("items", {}):
				items[pid] = int(allocation["items"][pid])
			var order_id := int(allocation["order_id"])
			allocations.append({"order_id": order_id, "items": items})
			order_ids.append(order_id)
		out["allocations"] = allocations
		out["orders"] = order_ids
	if j.has("carton"):
		out["carton"] = {"product_id": str(j["carton"]["product_id"]), "units": int(j["carton"]["units"])}
	return out


static func _load_worker(v: Dictionary, employed: bool) -> Dictionary:
	var out := v.duplicate(true)
	for key: String in ["picker_skill", "packer_skill", "salary", "hire_cost", "mastery", "jobs_completed"]:
		if out.has(key):
			out[key] = int(out[key])
	if employed and out.has("id"):
		out["id"] = int(out["id"])
	if out.has("name"):
		out["name"] = str(out["name"])
	if out.has("role"):
		out["role"] = str(out["role"])
	return out


static func _load_worker_job(v: Variant) -> Dictionary:
	if not v is Dictionary:
		return {}
	var out: Dictionary = (v as Dictionary).duplicate(true)
	for key: String in ["order", "left", "total"]:
		if out.has(key):
			out[key] = int(out[key])
	if out.has("type"):
		out["type"] = str(out["type"])
	if out.has("cart"):
		var cart: Dictionary = out["cart"]
		for pid: String in cart.keys():
			cart[pid] = int(cart[pid])
	return out


## Kayıttaki id'ler birbirini gösteriyor mu? (Sahne bunlara doğrudan erişir.)
static func _check_consistency(gs: GameState) -> String:
	for id: int in gs.shelves:
		if not gs.grid.objects.has(id) or gs.grid.objects[id]["kind"] != "rack":
			return "raf %d ızgarada yok" % id
	for id in gs.grid.objects_of_kind("rack"):
		if not gs.shelves.has(id):
			return "raf %d stoğu yok" % id
	for cid in gs.data.carrier_order:
		if not gs.ramp_objects.has(cid) or not gs.grid.objects.has(gs.ramp_objects[cid]):
			return "%s rampası yok" % cid
		for oid: int in gs.ramps[cid]:
			if not gs.orders.has(oid):
				return "rampadaki sipariş %d yok" % oid
	if not gs.grid.objects.has(gs.receiving_object):
		return "mal kabul alanı yok"
	for c: Dictionary in gs.conveyor:
		if not gs.orders.has(c["order_id"]):
			return "banttaki sipariş %d yok" % c["order_id"]
	if gs.active_order_id >= 0 and not gs.orders.has(gs.active_order_id):
		gs.active_order_id = -1
	for k: String in Automation.ROBOT_KEYS:
		var j: Dictionary = gs.robots[k]
		if j.has("order") and not gs.orders.has(int(j["order"])):
			gs.robots[k] = {}
			continue
		for allocation: Dictionary in j.get("allocations", []):
			if not gs.orders.has(int(allocation["order_id"])):
				gs.robots[k] = {}
				break
	for worker_id: int in gs.worker_jobs.keys():
		var job: Dictionary = gs.worker_jobs[worker_id]
		var employed := false
		for worker: Dictionary in gs.workers:
			if int(worker["id"]) == worker_id:
				employed = true
				break
		if employed and str(job.get("type", "")) == WorkerSystem.TECHNICIAN:
			continue   # teknisyen işi siparişe bağlı değil
		if not employed or not gs.orders.has(int(job.get("order", -1))):
			var order: Order = gs.orders.get(int(job.get("order", -1)))
			if order != null and order.picker == worker_id:
				order.picker = 0
				order.status = Order.Status.NEW
			if order != null and order.packer == worker_id:
				order.packer = 0
				order.status = Order.Status.NEW
			gs.worker_jobs.erase(worker_id)
	return ""


## Kayıttan gelen sözleşme: sayılar tamsayıya, metinler metne çevrilir.
static func _deal_ints(e: Dictionary) -> Dictionary:
	var out := {}
	for k: Variant in e:
		var v: Variant = e[k]
		if k == "client" or k == "product":
			out[str(k)] = str(v)
		elif v is bool:
			out[str(k)] = v
		elif v is int or v is float:
			out[str(k)] = int(v)
	return out

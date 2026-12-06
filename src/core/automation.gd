## Otomasyon: makineler ve robotlar. Sırayla satın alınır:
## bant makinesi → etiket otomatı → toplayıcı robot → paketleme robotu → şarj istasyonu → ikinci toplayıcı robot.
## Bir adımın "level" alanı varsa o seviyeden önce alınamaz.
## Robotlar dakika dakika ilerler (yol bulmaz); sahne ilerlemeye göre onları hareket ettirir.
class_name Automation
extends RefCounted

const TAPE := "tape_machine"
const LABEL := "label_machine"
const PICKER := "picker_robot"
const PACKER := "packer_robot"
const CHARGER := "charger_station"
const PICKER2 := "picker_robot_2"
const CHARGER_CELL := Vector2i(4, 10)
const PICKER_BATCH_SIZE := 2
## Siparişi robot tutuyorsa Order.picker / Order.packer bu değeri alır.
const ROBOT := -2


static func order_list(data: GameData) -> Array[String]:
	var out: Array[String] = []
	for a: Dictionary in data.automation:
		out.append(a["id"])
	return out


static func info(data: GameData, id: String) -> Dictionary:
	for a: Dictionary in data.automation:
		if a["id"] == id:
			return a
	return {}


## Satın alma kontrolü: "ok", "owned", "order" (öncekini al), "level", "money", "unknown".
static func can_buy(gs: GameState, id: String) -> String:
	var ids := order_list(gs.data)
	var i := ids.find(id)
	if i < 0:
		return "unknown"
	if id in gs.automation:
		return "owned"
	if i > 0 and not ids[i - 1] in gs.automation:
		return "order"
	if gs.level < int(info(gs.data, id).get("level", 1)):
		return "level"
	if gs.money < int(info(gs.data, id)["price"]):
		return "money"
	return "ok"


static func buy(gs: GameState, id: String) -> String:
	var r := can_buy(gs, id)
	if r != "ok":
		return r
	var price := int(info(gs.data, id)["price"])
	if id == CHARGER and gs.grid.can_place("charger", CHARGER_CELL, 0) != WarehouseGrid.PlaceResult.OK:
		return "place"
	gs.money -= price
	gs.day_stats["investments"] = int(gs.day_stats.get("investments", 0)) + price
	gs.automation.append(id)
	if id == CHARGER:
		gs.grid.place("charger", CHARGER_CELL, 0)
	gs.events.append({"type": "automation_bought", "id": id})
	return "ok"


# --- Robotlar (GameState.tick her oyun dakikasında çağırır) -------------------------------

static func tick(gs: GameState) -> void:
	for key: String in PICKER_KEYS:
		if ROBOT_IDS[key] in gs.automation and _available(gs, key):
			if _can_work_or_charge(gs, key):
				_tick_picker(gs, key)
	if PACKER in gs.automation and _available(gs, "packer"):
		if _can_work_or_charge(gs, "packer"):
			_tick_packer(gs)


# --- Yıpranma ve bakım ------------------------------------------------------------------

const ROBOT_IDS := {"picker": PICKER, "picker2": PICKER2, "packer": PACKER}
## Kayıt ve durum sözlüklerindeki bütün robot anahtarları; toplayıcılar sırayla iş alır.
const ROBOT_KEYS: Array[String] = ["picker", "picker2", "packer"]
const PICKER_KEYS: Array[String] = ["picker", "picker2"]


## Sahibi olunan toplayıcı robot sayısı.
static func picker_count(gs: GameState) -> int:
	var n := 0
	for key: String in PICKER_KEYS:
		if ROBOT_IDS[key] in gs.automation:
			n += 1
	return n


static func condition(gs: GameState, key: String) -> float:
	return float(gs.robot_condition.get(key, 1.0))


static func is_broken(gs: GameState, key: String) -> bool:
	return condition(gs, key) <= 0.0


## Teknisyen bu robotu onarıyor mu?
static func under_repair(gs: GameState, key: String) -> bool:
	for job: Dictionary in gs.worker_jobs.values():
		if str(job.get("type", "")) == WorkerSystem.TECHNICIAN and str(job.get("robot", "")) == key:
			return true
	return false


## Yeni işe başlayabilir mi: elindeki iş biter; arızalı ya da onarımdaysa yeni iş almaz.
static func _available(gs: GameState, key: String) -> bool:
	if not (gs.robots[key] as Dictionary).is_empty():
		return true
	return not is_broken(gs, key) and not under_repair(gs, key)


## İş süresi çarpanı: durum robot_slow_below'un altına inince doğrusal artar, 0'da robot_max_slowdown.
static func slowdown(gs: GameState, key: String) -> float:
	var below := gs.data.bal_float("robot_slow_below")
	var c := condition(gs, key)
	if c >= below or below <= 0.0:
		return 1.0
	return 1.0 + (below - c) / below * (gs.data.bal_float("robot_max_slowdown") - 1.0)


## İş bitince yıpranma: eşiklerden geçerken olay yayınlanır.
static func _wear(gs: GameState, key: String) -> void:
	var before := condition(gs, key)
	var after := maxf(0.0, before - gs.data.bal_float("robot_wear_per_job") * Research.factor(gs, "robot_wear"))
	gs.robot_condition[key] = after
	if after <= 0.0 and before > 0.0:
		gs.events.append({"type": "robot_broken", "robot": key})
	elif after < gs.data.bal_float("robot_slow_below") and before >= gs.data.bal_float("robot_slow_below"):
		gs.events.append({"type": "robot_worn", "robot": key})


## Parayla bakım: robot fiyatının robot_repair_rate kadarı × yıpranma (50'ye yuvarlı, en az 50).
static func repair_cost(gs: GameState, key: String) -> int:
	var c := condition(gs, key)
	if c >= 1.0:
		return 0
	var price := float(info(gs.data, ROBOT_IDS[key]).get("price", 0))
	var rate := gs.data.bal_float("robot_repair_rate") * Research.factor(gs, "repair_cost")
	return maxi(50, roundi(price * rate * (1.0 - c) / 50.0) * 50)


## Sonuç: "ok", "none" (robot yok), "full" (bakıma gerek yok), "busy" (teknisyen onarıyor), "money".
static func can_repair(gs: GameState, key: String) -> String:
	if not ROBOT_IDS.has(key) or not ROBOT_IDS[key] in gs.automation:
		return "none"
	if condition(gs, key) >= 1.0:
		return "full"
	if under_repair(gs, key):
		return "busy"
	if gs.money < repair_cost(gs, key):
		return "money"
	return "ok"


static func repair(gs: GameState, key: String) -> String:
	var r := can_repair(gs, key)
	if r != "ok":
		return r
	var cost := repair_cost(gs, key)
	gs.money -= cost
	gs.day_stats["maintenance"] = int(gs.day_stats.get("maintenance", 0)) + cost
	gs.robot_condition[key] = 1.0
	gs.events.append({"type": "robot_repaired", "robot": key, "cost": cost, "by": "money"})
	return "ok"


## Teknisyen onarımı (para yok, maaş zaten ödeniyor).
static func repair_by_technician(gs: GameState, key: String) -> void:
	gs.robot_condition[key] = 1.0
	gs.events.append({"type": "robot_repaired", "robot": key, "cost": 0, "by": "technician"})


static func _can_work_or_charge(gs: GameState, key: String) -> bool:
	var energy := float(gs.robot_energy.get(key, 100.0))
	var has_job := not (gs.robots[key] as Dictionary).is_empty()
	if energy <= 0.0:
		var charge_rate := 5.0 if CHARGER in gs.automation else 0.5
		gs.robot_energy[key] = minf(100.0, energy + charge_rate)
		return false
	gs.robot_energy[key] = maxf(0.0, energy - 1.0) if has_job else minf(100.0, energy + (3.0 if CHARGER in gs.automation else 0.5))
	return true


## Robotun işindeki ilerleme 0..1 (iş yoksa -1).
static func progress(gs: GameState, robot: String) -> float:
	var j: Dictionary = gs.robots.get(robot, {})
	if j.is_empty():
		return -1.0
	return 1.0 - float(j["left"]) / maxf(1.0, float(j["total"]))


## Kesirli ilerleme: dakika içindeki geçen kısmı da sayar (görsel akıcı yürüsün diye).
static func progress_smooth(gs: GameState, robot: String) -> float:
	var j: Dictionary = gs.robots.get(robot, {})
	if j.is_empty():
		return -1.0
	var frac := clampf(gs.clock.minute_f() - float(gs.clock.minute), 0.0, 1.0)
	return clampf(1.0 - (float(j["left"]) - frac) / maxf(1.0, float(j["total"])), 0.0, 1.0)


static func _tick_picker(gs: GameState, key: String) -> void:
	var j: Dictionary = gs.robots.get(key, {})
	if j.is_empty():
		j = _start_picker_job(gs, key)
		gs.robots[key] = j
		if j.is_empty():
			return
	j["left"] = int(j["left"]) - 1
	if int(j["left"]) > 0:
		return
	match str(j["type"]):
		"pick":
			var allocations: Array = j.get("allocations", [])
			if allocations.is_empty():
				allocations = [{"order_id": int(j["order"]), "items": j["cart"]}]
			for allocation: Dictionary in allocations:
				var o: Order = gs.orders.get(int(allocation["order_id"]))
				if o == null:
					continue
				var items: Dictionary = allocation["items"]
				for pid: String in items:
					o.staged[pid] = o.staged.get(pid, 0) + int(items[pid])
				o.picker = 0
				o.status = Order.Status.NEW
				gs.events.append({"type": "robot_staged", "order_id": o.id})
		"putaway":
			var c: Dictionary = j["carton"]
			var target := gs.putaway_target(str(c["product_id"]))
			var units := int(c["units"])
			if target >= 0:
				units -= gs.shelves[target].add(units)
			if units > 0:
				gs.receiving.append({"product_id": c["product_id"], "units": units})
	gs.robots[key] = {}
	_wear(gs, key)


## Sıradaki iş: önce alım saati en yakın, stoğu yeten bekleyen sipariş; yoksa mal kabuldeki bir koli.
static func _start_picker_job(gs: GameState, key := "picker") -> Dictionary:
	var candidates: Array[Dictionary] = []
	for o: Order in gs.orders.values():
		if o.status != Order.Status.NEW or o.picker != 0 or o.packer != 0 or o.is_staged():
			continue
		if o.id == gs.active_order_id or gs.waiting_for_stock(o) or o.is_special():
			continue
		var pickup := gs.next_pickup(o.carrier_id)
		var sort_key := (pickup if pickup >= 0 else 1 << 30) * 4096 + o.deadline
		candidates.append({"order": o, "key": sort_key})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["key"]) != int(b["key"]):
			return int(a["key"]) < int(b["key"])
		return (a["order"] as Order).id < (b["order"] as Order).id)
	var allocations: Array[Dictionary] = []
	var order_ids: Array[int] = []
	var cart := {}
	for candidate: Dictionary in candidates:
		if allocations.size() >= PICKER_BATCH_SIZE:
			break
		var o: Order = candidate["order"]
		# Önceki siparişe stok ayırdıktan sonra ikinci siparişin de stoğu kaldığını yeniden denetle.
		if gs.waiting_for_stock(o):
			continue
		var order_cart := {}
		var enough_stock := true
		for pid: String in o.items:
			var need: int = o.items[pid] - o.staged.get(pid, 0)
			if need > 0 and gs.stock_of(pid) < need:
				enough_stock = false
				break
			if need > 0:
				order_cart[pid] = need
		if not enough_stock:
			continue
		for pid: String in order_cart:
			gs.take_stock(pid, int(order_cart[pid]))
			cart[pid] = int(cart.get(pid, 0)) + int(order_cart[pid])
		o.picker = ROBOT
		o.status = Order.Status.PICKING
		order_ids.append(o.id)
		allocations.append({"order_id": o.id, "items": order_cart})
	if not allocations.is_empty():
		var base_minutes := gs.data.bal_int("picker_minutes")
		var batch_minutes := base_minutes + maxi(2, ceili(base_minutes * 0.5)) * (allocations.size() - 1)
		batch_minutes += _picker_travel_minutes(gs, cart)
		batch_minutes = maxi(1, roundi(batch_minutes * Upgrades.factor(gs, Upgrades.ROBOT_SOFTWARE) * Research.factor(gs, "robot_time") * slowdown(gs, key)))
		return {"type": "pick", "order": order_ids[0], "orders": order_ids,
			"allocations": allocations, "cart": cart, "left": batch_minutes, "total": batch_minutes}
	for i in gs.receiving.size():
		var c: Dictionary = gs.receiving[i]
		if gs.putaway_target(str(c["product_id"])) >= 0:
			gs.receiving.remove_at(i)
			var m := gs.data.bal_int("putaway_minutes") + _putaway_travel_minutes(gs, str(c["product_id"]))
			m = maxi(1, roundi(m * Upgrades.factor(gs, Upgrades.ROBOT_SOFTWARE) * Research.factor(gs, "robot_time") * slowdown(gs, key)))
			return {"type": "putaway", "carton": c, "left": m, "total": m}
	return {}


## İş süresine robotun aynı A* rotasında yürüyeceği dakika sayısını ekler.
static func _picker_travel_minutes(gs: GameState, cart: Dictionary) -> int:
	var staging := gs.grid.objects_of_kind("staging")
	if staging.is_empty():
		return 0
	var home := gs.grid.access_cell(staging[0])
	var current := home
	var distance := 0
	for pid: String in cart:
		var shelves := gs.shelves_for(pid)
		if shelves.is_empty():
			continue
		var destination := gs.grid.access_cell(shelves[0])
		var path := gs.grid.find_path(current, destination)
		if path.is_empty():
			continue
		distance += path.size() - 1
		current = destination
	var return_path := gs.grid.find_path(current, home)
	if not return_path.is_empty():
		distance += return_path.size() - 1
	var speed := maxf(0.1, gs.data.bal_float("walk_cells_per_minute"))
	return ceili(float(distance) / speed)


static func _putaway_travel_minutes(gs: GameState, product_id: String) -> int:
	var receiving := gs.grid.objects_of_kind("receiving")
	var staging := gs.grid.objects_of_kind("staging")
	var shelves := gs.shelves_for(product_id)
	if receiving.is_empty() or staging.is_empty() or shelves.is_empty():
		return 0
	var source := gs.grid.access_cell(staging[0])
	var current := gs.grid.access_cell(receiving[0])
	var distance := 0
	var path := gs.grid.find_path(source, current)
	if not path.is_empty():
		distance += path.size() - 1
	current = gs.grid.access_cell(shelves[0])
	path = gs.grid.find_path(gs.grid.access_cell(receiving[0]), current)
	if not path.is_empty():
		distance += path.size() - 1
	var back_path := gs.grid.find_path(current, source)
	if not back_path.is_empty():
		distance += back_path.size() - 1
	var speed := maxf(0.1, gs.data.bal_float("walk_cells_per_minute"))
	return ceili(float(distance) / speed)


static func _tick_packer(gs: GameState) -> void:
	var j: Dictionary = gs.robots.get("packer", {})
	if j.is_empty():
		var o := _next_staged(gs)
		if o == null:
			return
		o.packer = ROBOT
		o.status = Order.Status.PACKING
		var m := maxi(1, roundi(gs.packing_minutes(o) * Upgrades.factor(gs, Upgrades.ROBOT_SOFTWARE) * Research.factor(gs, "robot_time") * slowdown(gs, "packer")))
		j = {"type": "pack", "order": o.id, "left": m, "total": m}
		gs.robots["packer"] = j
	j["left"] = int(j["left"]) - 1
	if int(j["left"]) > 0:
		return
	var od: Order = gs.orders.get(int(j["order"]))
	gs.robots["packer"] = {}
	if od == null:
		return
	var p := Packing.new(gs.data, od)
	p.select_box(p.recommended())
	p.tape()
	p.print_label()
	od.packer = 0
	gs.put_on_conveyor(p)
	_wear(gs, "packer")


## Bekleme alanında (bütün kalemleri bırakılmış) kimsenin almadığı, teslim saati en yakın sipariş.
static func _next_staged(gs: GameState) -> Order:
	var best: Order = null
	for o: Order in gs.orders.values():
		if o.status != Order.Status.NEW or o.picker != 0 or o.packer != 0 or not o.is_staged():
			continue
		if o.is_special():   # özel siparişi robot paketlemez
			continue
		if best == null or o.deadline < best.deadline or (o.deadline == best.deadline and o.id < best.id):
			best = o
	return best


## Oyuncunun paketlemesine makine yardımı: kutu seçilince bant makinesi bantlar, etiket otomatı
## etiketler. Paketi banda koymaz: paketleme yine packing_minutes kadar sürer (makineler kısaltır),
## süre dolunca paketleme ekranı banda verir. Paket etiketlenip hazır olduysa true döner.
static func assist_packing(gs: GameState, p: Packing) -> bool:
	if p == null:
		return false
	if TAPE in gs.automation and p.step == Packing.Step.BOX_SELECTED:
		p.tape()
	if LABEL in gs.automation and p.step == Packing.Step.TAPED:
		p.print_label()
		return true
	return false
	if TAPE in gs.automation and p.step == Packing.Step.BOX_SELECTED:
		p.tape()
	if LABEL in gs.automation and p.step == Packing.Step.TAPED:
		p.print_label()
		return gs.put_on_conveyor(p)
	return false

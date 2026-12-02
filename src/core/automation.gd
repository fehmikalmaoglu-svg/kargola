## Otomasyon: makineler ve robotlar. Sırayla satın alınır:
## bant makinesi → etiket otomatı → toplayıcı robot → paketleme robotu.
## Robotlar dakika dakika ilerler (yol bulmaz); sahne ilerlemeye göre onları hareket ettirir.
class_name Automation
extends RefCounted

const TAPE := "tape_machine"
const LABEL := "label_machine"
const PICKER := "picker_robot"
const PACKER := "packer_robot"
const CHARGER := "charger_station"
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


## Satın alma kontrolü: "ok", "owned", "order" (öncekini al), "money", "unknown".
static func can_buy(gs: GameState, id: String) -> String:
	var ids := order_list(gs.data)
	var i := ids.find(id)
	if i < 0:
		return "unknown"
	if id in gs.automation:
		return "owned"
	if i > 0 and not ids[i - 1] in gs.automation:
		return "order"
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
	if PICKER in gs.automation:
		if _can_work_or_charge(gs, "picker"):
			_tick_picker(gs)
	if PACKER in gs.automation:
		if _can_work_or_charge(gs, "packer"):
			_tick_packer(gs)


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


static func _tick_picker(gs: GameState) -> void:
	var j: Dictionary = gs.robots.get("picker", {})
	if j.is_empty():
		j = _start_picker_job(gs)
		gs.robots["picker"] = j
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
	gs.robots["picker"] = {}


## Sıradaki iş: önce alım saati en yakın, stoğu yeten bekleyen sipariş; yoksa mal kabuldeki bir koli.
static func _start_picker_job(gs: GameState) -> Dictionary:
	var candidates: Array[Dictionary] = []
	for o: Order in gs.orders.values():
		if o.status != Order.Status.NEW or o.picker != 0 or o.packer != 0 or o.is_staged():
			continue
		if o.id == gs.active_order_id or gs.waiting_for_stock(o):
			continue
		var pickup := gs.next_pickup(o.carrier_id)
		var key := (pickup if pickup >= 0 else 1 << 30) * 4096 + o.deadline
		candidates.append({"order": o, "key": key})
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
		return {"type": "pick", "order": order_ids[0], "orders": order_ids,
			"allocations": allocations, "cart": cart, "left": batch_minutes, "total": batch_minutes}
	for i in gs.receiving.size():
		var c: Dictionary = gs.receiving[i]
		if gs.putaway_target(str(c["product_id"])) >= 0:
			gs.receiving.remove_at(i)
			var m := gs.data.bal_int("putaway_minutes") + _putaway_travel_minutes(gs, str(c["product_id"]))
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
		var m := gs.data.bal_int("packer_minutes")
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


## Bekleme alanında (bütün kalemleri bırakılmış) kimsenin almadığı, teslim saati en yakın sipariş.
static func _next_staged(gs: GameState) -> Order:
	var best: Order = null
	for o: Order in gs.orders.values():
		if o.status != Order.Status.NEW or o.picker != 0 or o.packer != 0 or not o.is_staged():
			continue
		if best == null or o.deadline < best.deadline or (o.deadline == best.deadline and o.id < best.id):
			best = o
	return best


## Oyuncunun paketlemesine makine yardımı: kutu seçilince bant makinesi bantlar, etiket otomatı
## etiketleyip banda koyar. Paket banda konduysa true döner.
static func assist_packing(gs: GameState, p: Packing) -> bool:
	if p == null:
		return false
	if TAPE in gs.automation and p.step == Packing.Step.BOX_SELECTED:
		p.tape()
	if LABEL in gs.automation and p.step == Packing.Step.TAPED:
		p.print_label()
		return gs.put_on_conveyor(p)
	return false

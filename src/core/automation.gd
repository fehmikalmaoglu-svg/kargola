## Otomasyon: makineler ve robotlar. Sırayla satın alınır:
## bant makinesi → etiket otomatı → toplayıcı robot → paketleme robotu.
## Robotlar dakika dakika ilerler (yol bulmaz); sahne ilerlemeye göre onları hareket ettirir.
class_name Automation
extends RefCounted

const TAPE := "tape_machine"
const LABEL := "label_machine"
const PICKER := "picker_robot"
const PACKER := "packer_robot"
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
	gs.money -= price
	gs.day_stats["investments"] = int(gs.day_stats.get("investments", 0)) + price
	gs.automation.append(id)
	gs.events.append({"type": "automation_bought", "id": id})
	return "ok"


# --- Robotlar (GameState.tick her oyun dakikasında çağırır) -------------------------------

static func tick(gs: GameState) -> void:
	if PICKER in gs.automation:
		_tick_picker(gs)
	if PACKER in gs.automation:
		_tick_packer(gs)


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
			var o: Order = gs.orders.get(int(j["order"]))
			if o != null:
				var cart: Dictionary = j["cart"]
				for pid: String in cart:
					o.staged[pid] = o.staged.get(pid, 0) + int(cart[pid])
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
	var best: Order = null
	var best_key := 0
	for o: Order in gs.orders.values():
		if o.status != Order.Status.NEW or o.picker != 0 or o.packer != 0 or o.is_staged():
			continue
		if o.id == gs.active_order_id or gs.waiting_for_stock(o):
			continue
		var pickup := gs.next_pickup(o.carrier_id)
		var key := (pickup if pickup >= 0 else 1 << 30) * 4096 + o.deadline
		if best == null or key < best_key or (key == best_key and o.id < best.id):
			best = o
			best_key = key
	if best != null:
		var cart := {}
		for pid: String in best.items:
			var need: int = best.items[pid] - best.staged.get(pid, 0)
			if need > 0:
				gs.take_stock(pid, need)
				cart[pid] = need
		best.picker = ROBOT
		best.status = Order.Status.PICKING
		var m := gs.data.bal_int("picker_minutes")
		return {"type": "pick", "order": best.id, "cart": cart, "left": m, "total": m}
	for i in gs.receiving.size():
		var c: Dictionary = gs.receiving[i]
		if gs.putaway_target(str(c["product_id"])) >= 0:
			gs.receiving.remove_at(i)
			var m := gs.data.bal_int("putaway_minutes")
			return {"type": "putaway", "carton": c, "left": m, "total": m}
	return {}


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

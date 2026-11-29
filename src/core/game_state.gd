## Bütün oyun durumu ve sipariş akışı: sipariş gelişi → toplama → paketleme → bant →
## rampa → kamyon/kurye → kasa. Sahneden bağımsızdır; sahne yalnızca bunu çağırır ve
## `events` kuyruğunu okuyup gösterir. Aynı tohumla aynı gün aynı sonucu verir.
class_name GameState
extends RefCounted

const RAMP_CELLS := {"marti": Vector2i(11, 1), "cinar": Vector2i(11, 4), "yeni": Vector2i(11, 7)}
const START_RACKS: Array[Vector2i] = [Vector2i(1, 1), Vector2i(4, 1), Vector2i(7, 1), Vector2i(1, 4), Vector2i(4, 4)]
const START_TABLE := Vector2i(8, 6)
const START_PLAYER := Vector2i(8, 8)
## Masadan rampalara giden yer bandı (x=10, y=1..8). Uçlarındaki y=0 ve y=9 geçit kalır.
const CONVEYOR_CELL := Vector2i(10, 1)
const RECEIVING_CELL := Vector2i(1, 7)

var data: GameData
var clock: GameClock
var rng := RandomNumberGenerator.new()
var generator: OrderGenerator
var grid: WarehouseGrid
var shelves: Dictionary[int, Shelf] = {}
var player: Agent

var level := 1
var xp := 0
var money := 0
var stars := 3.0
var orders: Dictionary[int, Order] = {}
var active_order_id := -1
var ramps: Dictionary[String, Array] = {}     # firma -> rampadaki sipariş id'leri
var ramp_objects: Dictionary[String, int] = {}  # firma -> ızgara nesne id
var conveyor: Array[Dictionary] = []            # {"order_id", "carrier_id", "arrive_at"}
var supply: Array[Dictionary] = []              # yoldaki tedarik: {"product_id", "cartons", "arrive_at"}
var receiving: Array[Dictionary] = []           # mal kabuldeki koliler: {"product_id", "units"}
var receiving_object := -1
var next_order_at := 0
var day_stats: Dictionary = {}
var workers: Array[Worker] = []
var candidates: Array[Dictionary] = []          # işe alım ekranındaki adaylar
var hire_rng := RandomNumberGenerator.new()     # adaylar sipariş akışını etkilemesin diye ayrı
var next_worker_id := 1
var auto_supply := false                         # stok azalınca kendiliğinden tedarik
var recent: Array[Dictionary] = []               # son teslim edilenler (yeniden eskiye)
var day_seq := 0                                 # günün sipariş sırası (K-gün-sıra)
## Sahnenin göstereceği olaylar: {"type": String, ...}. Sahne okuyup boşaltır.
var events: Array[Dictionary] = []


static func new_game(game_data: GameData, seed_value: int) -> GameState:
	var s := GameState.new()
	s.data = game_data
	s.clock = GameClock.new(game_data)
	s.rng.seed = seed_value
	s.hire_rng.seed = seed_value * 7919 + 1
	s.generator = OrderGenerator.new(game_data)
	s.money = game_data.bal_int("start_money")
	s.stars = game_data.bal_float("star_start")
	s.grid = WarehouseGrid.create_default()
	var products := game_data.products_unlocked_at(1)
	for i in START_RACKS.size():
		var id := s.grid.place("rack", START_RACKS[i], 0)
		var sh := Shelf.new(game_data.bal_int("shelf_capacity"))
		sh.assign(products[i % products.size()])
		sh.add(10)
		s.shelves[id] = sh
	s.grid.place("table", START_TABLE, 0)
	for cid: String in game_data.carrier_order:
		s.ramp_objects[cid] = s.grid.place("ramp", RAMP_CELLS[cid], 0)
		s.ramps[cid] = []
	s.receiving_object = s.grid.place("receiving", RECEIVING_CELL, 0)
	s.grid.place("conveyor", CONVEYOR_CELL, 0)
	s.player = Agent.new(START_PLAYER)
	s.player.speed = game_data.bal_float("walk_cells_per_minute")
	s.player.capacity = game_data.bal_int("cart_capacity")
	s._reset_day()
	s.roll_candidates()
	return s


## Eski kayıtlarda bant yok: yeri boşsa ve kimsenin erişim karesini kapatmıyorsa yerleştirir.
func ensure_conveyor() -> bool:
	if not grid.objects_of_kind("conveyor").is_empty():
		return true
	var fp := WarehouseGrid.footprint("conveyor", CONVEYOR_CELL, 0)
	for id: int in grid.objects:
		if WarehouseGrid.KINDS[grid.objects[id]["kind"]].get("no_access", false):
			continue
		if grid.access_cell(id) in fp:
			return false
	return grid.place("conveyor", CONVEYOR_CELL, 0) >= 0


## Yürünemeyen karede kalan karakterleri (ör. yeni bandın üstü) gittikleri yere ya da en yakın boş kareye alır.
func relocate_stuck_agents() -> void:
	var agents: Array[Agent] = [player]
	for w in workers:
		agents.append(w.agent)
	for a in agents:
		if grid.is_walkable(a.cell):
			continue
		var dest := a.cell
		if a.is_moving() and grid.is_walkable(a.path.back()):
			dest = a.path.back()
		else:
			dest = nearest_walkable(a.cell)
		a.stop()
		a.cell = dest
		a.pos = Agent.center(dest)


func nearest_walkable(from: Vector2i) -> Vector2i:
	var seen: Dictionary[Vector2i, bool] = {from: true}
	var queue: Array[Vector2i] = [from]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		if grid.is_walkable(c):
			return c
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := c + d
			if not seen.has(n) and Rect2i(Vector2i.ZERO, grid.size).has_point(n):
				seen[n] = true
				queue.append(n)
	return START_PLAYER


# --- Zaman ---------------------------------------------------------------------

const MAX_STEP := 0.25   # oyun dakikası; büyük kareler bu boyda parçalanır

## Gerçek zamanı ilerletir. Oyuncu bu karede hedefine vardıysa true döner.
func update(real_delta: float) -> bool:
	if clock.speed == 0 or clock.day_over:
		return false
	var total := real_delta * clock.speed / clock.real_seconds_per_minute
	var arrived := false
	while total > 0.0 and not clock.day_over:
		var dt := minf(total, MAX_STEP)
		arrived = step(dt) or arrived
		total -= dt
	return arrived


## Simülasyonun tek adımı (oyun dakikası). Testler ve çevrimdışı hesap doğrudan bunu kullanır.
func step(dt: float) -> bool:
	if clock.day_over:
		return false
	var arrived := player.advance(dt)
	for w in workers:
		WorkerAI.update(self, w, dt)
	var start := clock.minute
	var steps := clock.advance_game(dt)
	for m in range(start + 1, start + steps + 1):
		tick(m)
	if clock.day_over:
		_close_day()
	return arrived


## Gün sonu: maaş ve kira ödenir, rapor için olay yayınlanır.
func _close_day() -> void:
	var salaries := total_salaries()
	var rent := data.bal_int("rent_per_day")
	money -= salaries + rent
	day_stats["salaries"] = salaries
	day_stats["rent"] = rent
	events.append({"type": "day_over", "day": clock.day()})


## Bir oyun dakikası: sipariş gelişi, bant varışları, kamyon alımları.
func tick(minute: int) -> void:
	var mod := minute % GameClock.MINUTES_PER_DAY
	if minute >= next_order_at and open_order_count() < data.bal_int("max_open_orders"):
		var o := generator.generate(rng, minute, level)
		day_seq += 1
		o.code = "K-%d-%02d" % [clock.day(), day_seq]
		orders[o.id] = o
		events.append({"type": "order_new", "order_id": o.id})
		next_order_at = minute + generator.next_interval(rng)
	_advance_conveyor(minute)
	_advance_supply(minute)
	if auto_supply:
		_auto_supply()
	for cid in unlocked_carriers():
		var pickups: Array = data.carriers[cid]["pickups"]
		if mod in pickups:
			truck_pickup(cid, minute)


func start_next_day() -> void:
	clock.start_next_day()
	# Teslim edilenler gün sonu raporunda sayıldı; panelden kaldır.
	for id: int in orders.keys():
		if orders[id].status == Order.Status.DELIVERED:
			orders.erase(id)
	_reset_day()
	roll_candidates()


func _reset_day() -> void:
	next_order_at = clock.minute + 5
	day_seq = 0
	day_stats = {"income": 0, "box_costs": 0, "courier_costs": 0, "supply_costs": 0,
		"salaries": 0, "rent": 0, "investments": 0, "delivered": 0, "late": 0}


# --- Sorgular ---------------------------------------------------------------------

func unlocked_carriers() -> Array[String]:
	return data.carriers_unlocked_at(level)


func open_order_count() -> int:
	var n := 0
	for o: Order in orders.values():
		if o.status != Order.Status.DELIVERED:
			n += 1
	return n


## Panelde gösterilecek sıra: açık siparişler kalan süreye göre, teslim edilenler sonda.
func sorted_orders() -> Array[Order]:
	var out: Array[Order] = []
	out.assign(orders.values())
	out.sort_custom(func(a: Order, b: Order) -> bool:
		var ad := a.status == Order.Status.DELIVERED
		var bd := b.status == Order.Status.DELIVERED
		if ad != bd:
			return bd
		return a.deadline < b.deadline if a.deadline != b.deadline else a.id < b.id)
	return out


func stock_of(pid: String) -> int:
	var n := 0
	for s: Shelf in shelves.values():
		if s.product_id == pid:
			n += s.count
	return n


## Henüz toplanmamış ve depoda yeterli stoğu olmayan bir kalem varsa sipariş stok bekler.
func waiting_for_stock(o: Order) -> bool:
	if o.status != Order.Status.NEW and o.status != Order.Status.PICKING:
		return false
	for pid: String in o.items:
		var have: int = o.staged.get(pid, 0) + (player.cart.get(pid, 0) if o.id == active_order_id else 0)
		for w in workers:
			if w.job.get("order", -1) == o.id:
				have += w.agent.cart.get(pid, 0)
		if have + stock_of(pid) < o.items[pid]:
			return true
	return false


## Sepet ve masaya bırakılanlar bu siparişin bütün kalemlerini karşılıyor mu?
func cart_covers(o: Order) -> bool:
	for pid: String in o.items:
		if player.cart.get(pid, 0) + o.staged.get(pid, 0) < o.items[pid]:
			return false
	return true


## Firmanın bugünkü bir sonraki alım dakikası (mutlak); kalmadıysa -1.
func next_pickup(cid: String) -> int:
	var mod := clock.minute_of_day()
	var day_base := clock.minute - mod
	for p in data.carriers[cid]["pickups"]:
		if int(p) > mod:
			return day_base + int(p)
	return -1


func ramp_capacity(cid: String) -> int:
	return int(data.carriers[cid]["ramp_capacity"])


func carrier_of_ramp_object(id: int) -> String:
	for cid: String in ramp_objects:
		if ramp_objects[cid] == id:
			return cid
	return ""


# --- Oyuncu eylemleri ---------------------------------------------------------------

func select_order(id: int) -> bool:
	if not orders.has(id):
		return false
	var o := orders[id]
	if o.status != Order.Status.NEW and o.status != Order.Status.PICKING:
		return false
	if o.picker > 0 or o.packer != 0:
		return false   # bir çalışan üzerinde çalışıyor
	if active_order_id >= 0 and orders.has(active_order_id) and active_order_id != id:
		var prev := orders[active_order_id]
		if prev.status == Order.Status.PICKING:
			prev.status = Order.Status.NEW
		prev.picker = 0
	active_order_id = id
	o.status = Order.Status.PICKING
	o.picker = -1
	return true


func active_order() -> Order:
	return orders.get(active_order_id)


## "Siparişi bırak": etkin sipariş yeniye döner, sepetteki ürünleri rafına geri konur.
func release_order() -> bool:
	var o := active_order()
	if o == null or o.status != Order.Status.PICKING:
		return false
	o.status = Order.Status.NEW
	o.picker = 0
	active_order_id = -1
	for pid: String in player.cart.keys():
		var left: int = player.cart[pid]
		for id in shelves_for(pid):
			var put := mini(left, shelves[id].free_space())
			shelves[id].add(put)
			left -= put
		if left > 0:
			player.cart[pid] = left
		else:
			player.cart.erase(pid)
	return true


## Sipariş bantta mı (paketlendi, rampaya gidiyor)?
func on_conveyor(order_id: int) -> bool:
	for pkg: Dictionary in conveyor:
		if pkg["order_id"] == order_id:
			return true
	return false


## Raftan bir ürün al. Sonuç: "ok", "unassigned", "cart_full", "empty".
func pick_from(shelf_id: int) -> String:
	var s: Shelf = shelves.get(shelf_id)
	if s == null or not s.is_assigned():
		return "unassigned"
	if player.cart_full():
		return "cart_full"
	if not s.take():
		return "empty"
	player.load_item(s.product_id)
	return "ok"


## Paketleme masasında oturum açar: önce oyuncunun sepeti tamam olan etkin siparişi,
## yoksa çalışanların masaya hazır bıraktığı ve kimsenin paketlemediği bir siparişi alır.
func begin_packing() -> Packing:
	var o := active_order()
	if o == null or o.status != Order.Status.PICKING or not cart_covers(o):
		o = ready_order()
	if o == null:
		return null
	o.status = Order.Status.PACKING
	o.packer = -1
	return Packing.new(data, o)


## Masada hazır bekleyen, kimsenin paketlemediği ilk sipariş.
func ready_order() -> Order:
	for o in sorted_orders():
		if (o.status == Order.Status.NEW or o.status == Order.Status.PICKING) \
				and o.picker <= 0 and o.packer == 0 and o.is_staged():
			return o
	return null


## Paketleme yarıda bırakılırsa sipariş toplama durumuna döner.
func abort_packing(p: Packing) -> void:
	if p != null and p.step != Packing.Step.ON_CONVEYOR and p.order.status == Order.Status.PACKING:
		p.order.status = Order.Status.PICKING
		p.order.packer = 0


## "Banda koy" adımı: kutu parası düşer, ürünler sepetten çıkar, paket banda biner.
func put_on_conveyor(p: Packing) -> bool:
	if p == null or not p.put_on_conveyor():
		return false
	var o := p.order
	# Ürünler önce masadakilerden, eksik kalanı oyuncunun sepetinden düşer.
	for pid: String in o.items:
		var need: int = o.items[pid] - o.staged.get(pid, 0)
		if need > 0:
			player.cart[pid] = player.cart.get(pid, 0) - need
			if player.cart[pid] <= 0:
				player.cart.erase(pid)
	o.staged.clear()
	o.picker = 0
	o.packer = 0
	var cost := Packing.box_cost(data, p.box_id)
	money -= cost
	day_stats["box_costs"] += cost
	conveyor.append({"order_id": o.id, "carrier_id": o.carrier_id,
		"arrive_at": clock.minute + data.bal_int("conveyor_minutes")})
	if active_order_id == o.id:
		active_order_id = -1
	events.append({"type": "conveyor", "order_id": o.id})
	return true


## Rampadaki paketi ücret karşılığı hemen teslim et.
func call_courier(order_id: int) -> bool:
	if not orders.has(order_id) or orders[order_id].status != Order.Status.AT_RAMP:
		return false
	var fee := data.bal_int("courier_fee")
	var o := orders[order_id]
	ramps[o.carrier_id].erase(order_id)
	money -= fee
	day_stats["courier_costs"] += fee
	var paid := _deliver(o, clock.minute)
	events.append({"type": "courier", "order_id": order_id, "paid": paid, "fee": fee})
	return true


# --- Seviye ve bölgeler ---------------------------------------------------------------

## XP ekler; eşik aşıldıysa seviye atlar ve her yeni seviye için açılanlarla bir olay yayınlar.
func add_xp(n: int) -> void:
	xp += n
	var target := Progression.level_for_xp(data, xp)
	while level < target:
		level += 1
		events.append({"type": "level_up", "level": level, "unlocks": Progression.unlocks_at(data, level)})


func piece_unlocked(kind: String) -> bool:
	return Progression.piece_level(data, kind) <= level


func zone_owned(id: String) -> bool:
	for z: Dictionary in grid.zones:
		if z["id"] == id:
			return z["unlocked"]
	return false


## Bölge satın alma. Sonuç: "ok", "unknown", "owned", "level", "money".
func can_buy_zone(id: String) -> String:
	if not data.zones.has(id):
		return "unknown"
	if zone_owned(id):
		return "owned"
	if level < int(data.zones[id]["level"]):
		return "level"
	if money < int(data.zones[id]["price"]):
		return "money"
	return "ok"


func buy_zone(id: String) -> String:
	var r := can_buy_zone(id)
	if r != "ok":
		return r
	var price := int(data.zones[id]["price"])
	money -= price
	day_stats["investments"] = int(day_stats.get("investments", 0)) + price
	grid.unlock_zone(id)
	events.append({"type": "zone_bought", "zone": id})
	return "ok"


# --- Çalışanlar ---------------------------------------------------------------------

## İşe alım ekranı için yeni adaylar: farklı hız, taşıma, paketleme ve maaş.
func roll_candidates() -> void:
	candidates.clear()
	var used: Array[String] = []
	for w in workers:
		used.append(w.name)
	for i in data.bal_int("candidate_count"):
		var walk := snappedf(hire_rng.randf_range(3.0, 5.5), 0.1)
		var cap := hire_rng.randi_range(3, 8)
		var pack := snappedf(hire_rng.randf_range(0.7, 1.5), 0.05)
		var salary := int(round(25 + walk * 6 + cap * 4 + pack * 20 + hire_rng.randi_range(-8, 8)))
		var name := data.worker_names[hire_rng.randi_range(0, data.worker_names.size() - 1)]
		var tries := 0
		while name in used and tries < 20:
			name = data.worker_names[hire_rng.randi_range(0, data.worker_names.size() - 1)]
			tries += 1
		used.append(name)
		candidates.append({"name": name, "walk_speed": walk, "capacity": cap, "pack_skill": pack, "salary": salary})


func can_hire() -> bool:
	return workers.size() < data.bal_int("max_workers")


func hire(index: int) -> Worker:
	if not can_hire() or index < 0 or index >= candidates.size():
		return null
	var w := Worker.from_candidate(candidates.pop_at(index), next_worker_id, START_PLAYER + Vector2i(-1, 0))
	next_worker_id += 1
	workers.append(w)
	events.append({"type": "hired", "worker": w.id})
	return w


func fire(worker_id: int) -> bool:
	var w := worker_by_id(worker_id)
	if w == null:
		return false
	WorkerAI._abort(self, w)
	workers.erase(w)
	return true


func worker_by_id(worker_id: int) -> Worker:
	for w in workers:
		if w.id == worker_id:
			return w
	return null


func total_salaries() -> int:
	var n := 0
	for w in workers:
		n += w.salary(data)
	return n


# --- Stok ve tedarik ---------------------------------------------------------------

## Rafa ürün atar. Raf doluyken başka ürün atanamaz; "" atamayı kaldırır (raf boşsa).
func assign_shelf(shelf_id: int, pid: String) -> bool:
	var s: Shelf = shelves.get(shelf_id)
	if s == null:
		return false
	if pid == "":
		if s.count > 0:
			return false
		s.product_id = ""
		return true
	if not pid in data.products_unlocked_at(level):
		return false
	return s.assign(pid)


func carton_price(pid: String) -> int:
	return unit_cost(pid) * data.bal_int("carton_units")


func unit_cost(pid: String) -> int:
	return int(data.products[pid]["cost"])


## Tedarikçiden koli siparişi (eski arayüz): koli sayısı kadar tam koli.
func order_supply(pid: String, cartons: int = 1) -> bool:
	return order_supply_units(pid, cartons * data.bal_int("carton_units"))


## Adetle tedarik: bedel anında ödenir, tır gecikmeyle gelir, adetler kolilere bölünür.
func order_supply_units(pid: String, units: int) -> bool:
	if units <= 0 or not pid in data.products_unlocked_at(level):
		return false
	var cost := unit_cost(pid) * units
	if money < cost:
		return false
	money -= cost
	day_stats["supply_costs"] += cost
	var cu := data.bal_int("carton_units")
	supply.append({"product_id": pid, "cartons": ceili(float(units) / cu), "units": units,
		"arrive_at": clock.minute + data.bal_int("supply_delay_minutes")})
	return true


## Yoldaki (henüz gelmemiş) adet.
func incoming_units(pid: String) -> int:
	var n := 0
	for s: Dictionary in supply:
		if s["product_id"] == pid:
			n += _supply_units(s)
	return n


func _supply_units(s: Dictionary) -> int:
	return int(s.get("units", int(s["cartons"]) * data.bal_int("carton_units")))


## Depodaki toplam adet: raflar + mal kabul + taşınan koli + sepet.
func stock_units(pid: String) -> int:
	var n := receiving_units(pid) + int(player.cart.get(pid, 0))
	for id in shelves_for(pid):
		n += shelves[id].count
	if not player.carton.is_empty() and player.carton["product_id"] == pid:
		n += int(player.carton["units"])
	return n


## Otomatik tedarik: rafı olan açık ürünlerde stok + yoldaki eşiğin altına inince, para yetiyorsa sipariş verir.
func _auto_supply() -> void:
	var below := data.bal_int("auto_supply_below")
	var units := data.bal_int("auto_supply_units")
	for pid: String in data.products_unlocked_at(level):
		if shelves_for(pid).is_empty():
			continue
		if stock_units(pid) + incoming_units(pid) >= below:
			continue
		if order_supply_units(pid, units):
			events.append({"type": "auto_supply", "product_id": pid, "units": units})


func receiving_units(pid: String) -> int:
	var n := 0
	for c: Dictionary in receiving:
		if c["product_id"] == pid:
			n += int(c["units"])
	return n


func shelves_for(pid: String) -> Array[int]:
	var out: Array[int] = []
	for id: int in shelves:
		if shelves[id].product_id == pid:
			out.append(id)
	return out


## Bu ürünün kolisinin gideceği raf: aynı ürün atanmış, boş yeri olan, en dolu raf.
func putaway_target(pid: String) -> int:
	var best := -1
	for id in shelves_for(pid):
		var s := shelves[id]
		if s.free_space() > 0 and (best < 0 or s.count > shelves[best].count):
			best = id
	return best


## Mal kabulde bekleyen ve hiçbir rafa atanmamış ürünlerin kolileri (uyarı için).
func unassigned_cartons() -> int:
	var n := 0
	for c: Dictionary in receiving:
		if shelves_for(c["product_id"]).is_empty():
			n += 1
	return n


## Oyuncu mal kabulde: rafı hazır olan ilk koliyi alır, hedef raf id'sini döner.
## -1: alınacak koli yok (boş ya da hepsinin rafı yok/dolu) veya elde zaten koli var.
func take_carton() -> int:
	if not player.carton.is_empty():
		return -1
	for i in receiving.size():
		var target := putaway_target(receiving[i]["product_id"])
		if target >= 0:
			player.carton = receiving.pop_at(i)
			return target
	return -1


## Taşınan koliyi rafa dizer; sığmayan kısım mal kabule geri döner. Dizilen adedi döner.
func store_carton(shelf_id: int) -> int:
	if player.carton.is_empty() or not shelves.has(shelf_id):
		return 0
	var s := shelves[shelf_id]
	if s.product_id != player.carton["product_id"]:
		return 0
	var units := int(player.carton["units"])
	var stored := s.add(units)
	if stored < units:
		receiving.append({"product_id": s.product_id, "units": units - stored})
	player.carton = {}
	return stored


## Taşıma yarıda kalırsa koli mal kabule geri konur.
func return_carton() -> void:
	if not player.carton.is_empty():
		receiving.append(player.carton)
		player.carton = {}


func _advance_supply(minute: int) -> void:
	var still: Array[Dictionary] = []
	for s: Dictionary in supply:
		if minute >= int(s["arrive_at"]):
			var left := _supply_units(s)
			var cu := data.bal_int("carton_units")
			while left > 0:
				receiving.append({"product_id": s["product_id"], "units": mini(cu, left)})
				left -= cu
			events.append({"type": "supply_arrived", "product_id": s["product_id"], "cartons": s["cartons"]})
		else:
			still.append(s)
	supply = still


# --- Bant, rampa, kamyon ---------------------------------------------------------------

func _advance_conveyor(minute: int) -> void:
	var still: Array[Dictionary] = []
	for pkg: Dictionary in conveyor:
		var cid: String = pkg["carrier_id"]
		if minute >= int(pkg["arrive_at"]) and ramps[cid].size() < ramp_capacity(cid):
			ramps[cid].append(pkg["order_id"])
			orders[pkg["order_id"]].status = Order.Status.AT_RAMP
			events.append({"type": "at_ramp", "order_id": pkg["order_id"], "carrier_id": cid})
		else:
			still.append(pkg)  # yolda ya da rampa dolu: bant ucunda bekler
	conveyor = still


func truck_pickup(cid: String, minute: int) -> void:
	var loaded: Array = ramps[cid].duplicate()
	ramps[cid].clear()
	var total := 0
	for oid: int in loaded:
		total += _deliver(orders[oid], minute)
	events.append({"type": "truck", "carrier_id": cid, "count": loaded.size(), "paid": total})


func _deliver(o: Order, minute: int) -> int:
	var paid := Delivery.payout(data, o, minute)
	var late := minute > o.deadline
	o.status = Order.Status.DELIVERED
	o.delivered_at = minute
	money += paid
	stars = Delivery.apply_star(stars, Delivery.star_delta(data, o, minute))
	o.rating = Delivery.rating(o, minute)
	recent.push_front({"code": o.display_code(), "recipient": o.recipient, "city": o.city,
		"items": o.items.duplicate(), "carrier_id": o.carrier_id, "rating": o.rating})
	while recent.size() > data.bal_int("recent_shipments"):
		recent.pop_back()
	add_xp(data.bal_int("xp_late" if late else "xp_on_time"))
	day_stats["income"] += paid
	day_stats["delivered"] += 1
	if late:
		day_stats["late"] += 1
	return paid


## Kaydetme/karşılaştırma için durumun özeti (testlerde determinizm kontrolü).
func snapshot() -> Dictionary:
	var os: Array = []
	for o in sorted_orders():
		os.append(o.to_dict())
	return {"minute": clock.minute, "money": money, "stars": stars, "xp": xp, "level": level,
		"shelves": shelves.keys().map(func(k: int) -> Dictionary: return shelves[k].to_dict()),
		"player": player.to_dict(), "grid": grid.to_dict(), "rng": str(rng.state),
		"orders": os, "ramps": ramps.duplicate(true), "next_order_at": next_order_at,
		"supply": supply.duplicate(true), "receiving": receiving.duplicate(true),
		"workers": workers.map(func(w: Worker) -> Dictionary: return w.to_dict()),
		"next_id": generator.next_id, "day_stats": day_stats.duplicate()}

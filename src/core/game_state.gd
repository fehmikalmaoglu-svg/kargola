## Bütün oyun durumu ve sipariş akışı: sipariş gelişi → toplama → paketleme → bant →
## rampa → kamyon/kurye → kasa. Sahneden bağımsızdır; sahne yalnızca bunu çağırır ve
## `events` kuyruğunu okuyup gösterir. Aynı tohumla aynı gün aynı sonucu verir.
class_name GameState
extends RefCounted

## Sabit salon (22x13; kamera güneyden bakar, doğu duvarında kapılar):
## arkada üç sıra raf yeri, ön solda ofis, yanında paketleme masası, masadan doğuya yatay bant,
## bandın sonunda ayırıcı ve kızaklar, doğuda firma alanları, sağ arkada mal kabul.
const RAMP_CELLS := {"kargola": Vector2i(17, 0), "marti": Vector2i(17, 3), "cinar": Vector2i(17, 6), "yeni": Vector2i(17, 9)}
const RECEIVING_CELL := Vector2i(14, 0)
const RACK_SLOTS: Array[Vector2i] = [
	Vector2i(5, 1), Vector2i(7, 1), Vector2i(9, 1), Vector2i(11, 1),
	Vector2i(5, 4), Vector2i(7, 4), Vector2i(9, 4), Vector2i(11, 4),
	Vector2i(5, 7), Vector2i(7, 7), Vector2i(9, 7), Vector2i(11, 7),
	Vector2i(3, 1), Vector2i(13, 4), Vector2i(13, 7), Vector2i(5, 9), Vector2i(10, 9),
	Vector2i(2, 14), Vector2i(6, 14), Vector2i(10, 14), Vector2i(14, 14), Vector2i(18, 14),
	Vector2i(2, 18), Vector2i(6, 18), Vector2i(10, 18), Vector2i(14, 18), Vector2i(18, 18)]
const START_RACK_COUNT := 5
const START_TABLE := Vector2i(5, 11)   # rot 0: (5..6, 11), erişim güneyde (5, 12): işçi kamera tarafında
const TABLE_ROT := 0
const START_PLAYER := Vector2i(7, 10)
const OFFICE_CELL := Vector2i(0, 9)
## Masadan doğuya yatay bant (x=7..14, y=11), sonunda ayırıcı ve kızaklar (x=15..16, y=3..11).
const CONVEYOR_CELL := Vector2i(7, 11)
const SORTER_CELL := Vector2i(15, 3)
## Toplayıcı robotun sepeti bıraktığı bekleme alanı (masanın kuzeydoğusunda).
const STAGING_CELL := Vector2i(8, 9)

var data: GameData
var product_prices: Dictionary[String, int] = {}
var clock: GameClock
var rng := RandomNumberGenerator.new()
var generator: OrderGenerator
var grid: WarehouseGrid
var shelves: Dictionary[int, Shelf] = {}
var player: Agent
var hire_rng := RandomNumberGenerator.new()

var level := 1
var xp := 0
var money := 0
var stars := 3.0
var orders: Dictionary[int, Order] = {}
var active_order_id := -1
var ramps: Dictionary[String, Array] = {}     # firma -> rampadaki sipariş id'leri
var ramp_expansion_levels: Dictionary[String, int] = {}
## Kapıda bekleyen kamyon: firma -> geliş (alım) dakikası; en geç bant süresi sonra kalkar. Kamyon alım saatinde gelir, bantta
## kendi firmasının paketi varsa onlar rampaya inene kadar (en fazla bant süresi) bekler.
var truck_wait: Dictionary[String, int] = {}
var ramp_objects: Dictionary[String, int] = {}  # firma -> ızgara nesne id
var conveyor: Array[Dictionary] = []            # {"order_id", "carrier_id", "arrive_at"}
var supply: Array[Dictionary] = []              # yoldaki tedarik: {"product_id", "cartons", "arrive_at"}
var receiving: Array[Dictionary] = []           # mal kabuldeki koliler: {"product_id", "units"}
var receiving_object := -1
var next_order_at := 0
var day_stats: Dictionary = {}
var automation: Array[String] = []             # satın alınan makine ve robotlar (Automation)
var robots: Dictionary = {"picker": {}, "packer": {}}  # robotların süren işleri
var robot_energy: Dictionary[String, float] = {"picker": 100.0, "packer": 100.0}
var packing_upgrade_level := 0
var workers: Array[Dictionary] = []
var worker_candidates: Array[Dictionary] = []
var worker_jobs: Dictionary[int, Dictionary] = {}
var next_worker_id := 1
var auto_supply := false                         # stok azalınca kendiliğinden tedarik
var recent: Array[Dictionary] = []               # son teslim edilenler (yeniden eskiye)
var day_seq := 0                                 # günün sipariş sırası (K-gün-sıra)
var profile := Profile.new()                     # oyuncu adı, karakter, depo adı
var tutorial_step := -1                          # öğretici adımı (Tutorial); -1: yok/bitti
var goals: Array[Dictionary] = []                # günün hedefleri (DailyGoals)
var active_marketing_id := ""
var marketing_days_left := 0
## Sahnenin göstereceği olaylar: {"type": String, ...}. Sahne okuyup boşaltır.
var events: Array[Dictionary] = []


static func new_game(game_data: GameData, seed_value: int) -> GameState:
	var s := GameState.new()
	s.data = game_data
	for pid: String in game_data.product_order:
		s.product_prices[pid] = game_data.product_price(pid)
	s.clock = GameClock.new(game_data)
	s.rng.seed = seed_value
	s.hire_rng.seed = seed_value + 0x4B415247
	s.generator = OrderGenerator.new(game_data)
	s.money = game_data.bal_int("start_money")
	s.stars = game_data.bal_float("star_start")
	s.grid = WarehouseGrid.create_default(game_data.zones.values())
	var products := game_data.products_unlocked_at(1)
	for i in START_RACK_COUNT:
		var id := s.grid.place("rack", RACK_SLOTS[i], 0)
		var sh := Shelf.new(game_data.bal_int("shelf_capacity"))
		sh.assign(products[i % products.size()])
		sh.add(10)
		s.shelves[id] = sh
	s.grid.place("table", START_TABLE, TABLE_ROT)
	s.grid.place("office", OFFICE_CELL, 0)
	s.grid.place("sorter", SORTER_CELL, 0)
	for cid: String in game_data.carrier_order:
		s.ramp_objects[cid] = s.grid.place("ramp", RAMP_CELLS[cid], 0)
		s.ramps[cid] = []
		s.ramp_expansion_levels[cid] = 0
	s.receiving_object = s.grid.place("receiving", RECEIVING_CELL, 0)
	s.grid.place("conveyor", CONVEYOR_CELL, 0)
	s.grid.place("staging", STAGING_CELL, 0)
	s.player = Agent.new(START_PLAYER)
	s.player.speed = game_data.bal_float("walk_cells_per_minute")
	s.player.capacity = s.cart_capacity()
	s.tutorial_step = 0
	s._reset_day()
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


## Eski kayıtlarda bekleme alanı yok: önce varsayılan yere, olmazsa masaya yakın boş bir yere koyar.
func ensure_staging() -> bool:
	if not grid.objects_of_kind("staging").is_empty():
		return true
	var cands: Array[Vector2i] = [STAGING_CELL]
	var tables := grid.objects_of_kind("table")
	var base := grid.object_cells(tables[0])[0] if not tables.is_empty() else STAGING_CELL
	for r in range(1, 6):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				cands.append(base + Vector2i(dx, dy))
	var taken: Array[Vector2i] = []
	for id: int in grid.objects:
		if not WarehouseGrid.KINDS[grid.objects[id]["kind"]].get("no_access", false):
			taken.append(grid.access_cell(id))
	for c in cands:
		var fp := WarehouseGrid.footprint("staging", c, 0)
		var blocks := false
		for f in fp:
			if f in taken or f == player.cell:
				blocks = true
		if blocks or grid.can_place("staging", c, 0) != WarehouseGrid.PlaceResult.OK:
			continue
		grid.place("staging", c, 0)
		if grid.unreachable_objects(player.cell).is_empty():
			return true
		grid.remove(grid.objects_of_kind("staging")[0])
	return false


## Yürünemeyen karede kalan karakterleri (ör. yeni bandın üstü) gittikleri yere ya da en yakın boş kareye alır.
func relocate_stuck_agents() -> void:
	var agents: Array[Agent] = [player]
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
	var start := clock.minute
	var steps := clock.advance_game(dt)
	for m in range(start + 1, start + steps + 1):
		tick(m)
	if clock.day_over:
		_close_day()
	return arrived


## Gün sonu: kira ödenir, rapor için olay yayınlanır.
func _close_day() -> void:
	# Gün biterken kapıda bekleyen kamyon varsa yükünü alıp gider.
	for cid: String in truck_wait.keys():
		var slot: int = truck_wait[cid]
		truck_wait.erase(cid)
		truck_pickup(cid, clock.minute, slot)
	DailyGoals.check(self, true)
	var rent := data.bal_int("rent_per_day")
	money -= rent
	day_stats["rent"] = rent
	var salaries := 0
	for worker: Dictionary in workers:
		salaries += int(worker.get("salary", 0))
	money -= salaries
	day_stats["salaries"] = salaries
	# Kasa eksideyse borca günlük faiz işler.
	var interest := debt_interest()
	money -= interest
	day_stats["interest"] = interest
	events.append({"type": "day_over", "day": clock.day()})


## Bir oyun dakikası: sipariş gelişi, bant varışları, kamyon alımları.
func tick(minute: int) -> void:
	var mod := minute % GameClock.MINUTES_PER_DAY
	if minute >= next_order_at and open_order_count() < data.bal_int("max_open_orders"):
		# Müşteri yalnızca depoda serbest stoğu olan ürünleri sipariş eder.
		var o := generator.generate(rng, minute, level, true, free_stock(), campaign_product_prices())
		if o == null:
			next_order_at = minute + 10
		else:
			o.deadline = pickup_deadline(o.carrier_id, minute)
			day_seq += 1
			o.code = "K-%d-%02d" % [clock.day(), day_seq]
			orders[o.id] = o
			events.append({"type": "order_new", "order_id": o.id})
			# Memnuniyet yüksekse siparişler sıklaşır, düşükse seyrekleşir.
			var campaign := active_campaign()
			var campaign_factor := float(campaign.get("order_interval_factor", 1.0))
			next_order_at = minute + maxi(1, roundi(generator.next_interval(rng)
				* Reputation.interval_factor(data, stars) * campaign_factor * marketing_interval_factor()))
	_advance_conveyor(minute)
	_advance_supply(minute)
	if auto_supply:
		_auto_supply()
	Automation.tick(self)
	WorkerSystem.tick(self)
	for cid in unlocked_carriers():
		var pickups: Array = data.carriers[cid]["pickups"]
		if mod in pickups and not truck_wait.has(cid):
			truck_wait[cid] = minute
		if truck_wait.has(cid) and (minute >= truck_wait[cid] + data.bal_int("conveyor_minutes") or not _belt_has(cid)):
			var slot: int = truck_wait[cid]
			truck_wait.erase(cid)
			truck_pickup(cid, minute, slot)


## Bantta bu firmanın paketi var mı (rampaya henüz inmemiş)?
func _belt_has(cid: String) -> bool:
	for pkg: Dictionary in conveyor:
		if pkg["carrier_id"] == cid:
			return true
	return false


func start_next_day() -> void:
	clock.start_next_day()
	# Teslim edilenler gün sonu raporunda sayıldı; panelden kaldır.
	for id: int in orders.keys():
		if orders[id].status == Order.Status.DELIVERED:
			orders.erase(id)
	_reset_day()
	rescue_if_stuck()


func _reset_day() -> void:
	next_order_at = clock.minute + 5
	day_seq = 0
	day_stats = {"income": 0, "box_costs": 0, "courier_costs": 0, "supply_costs": 0,
		"salaries": 0, "rent": 0, "investments": 0, "delivered": 0, "late": 0,
		"tips": 0, "goal_rewards": 0, "interest": 0, "marketing": 0}
	goals = DailyGoals.make(data, clock.day(), level)
	if marketing_days_left > 0:
		marketing_days_left -= 1
		if marketing_days_left <= 0:
			active_marketing_id = ""
	WorkerSystem.make_candidates(self)
	for campaign: Dictionary in data.campaigns:
		if int(campaign["start_day"]) == clock.day():
			events.append({"type": "campaign_started", "name": str(campaign["name"]),
				"duration_days": int(campaign["duration_days"]), "discount": float(campaign["discount"])})


func active_campaign() -> Dictionary:
	for campaign: Dictionary in data.campaigns:
		var first_day := int(campaign["start_day"])
		if clock.day() >= first_day and clock.day() < first_day + int(campaign["duration_days"]):
			return campaign
	return {}


func campaign_product_prices() -> Dictionary:
	var prices: Dictionary = product_prices.duplicate()
	var campaign := active_campaign()
	var discount := float(campaign.get("discount", 0.0))
	if discount <= 0.0:
		return prices
	for pid: String in prices:
		prices[pid] = maxi(1, roundi(int(prices[pid]) * (1.0 - discount)))
	return prices


func marketing_interval_factor() -> float:
	for plan: Dictionary in data.marketing_plans:
		if str(plan.get("id", "")) == active_marketing_id and marketing_days_left > 0:
			return float(plan.get("order_interval_factor", 1.0))
	return 1.0


func start_advertising(plan_id: String) -> String:
	if not active_marketing_id.is_empty() and marketing_days_left > 0:
		return "active"
	for plan: Dictionary in data.marketing_plans:
		if str(plan.get("id", "")) != plan_id:
			continue
		var price := int(plan.get("price", 0))
		if money < price:
			return "money"
		money -= price
		day_stats["marketing"] = int(day_stats.get("marketing", 0)) + price
		active_marketing_id = plan_id
		marketing_days_left = int(plan.get("duration_days", 0))
		events.append({"type": "advertising_started", "name": str(plan.get("name", "Reklam")),
			"duration_days": marketing_days_left})
		return "ok"
	return "missing"


## Gün sonunda kasa eksideyse işleyecek faiz.
func debt_interest() -> int:
	return ceili(-money * data.bal_float("debt_interest")) if money < 0 else 0


## Oyun kilitlendi mi: açık sipariş, yolda tedarik ve serbest stok yok, para da bir koli
## almaya yetmiyor. Bu durumda müşteri sipariş veremez, para hiç gelmez.
func is_stuck() -> bool:
	if open_order_count() > 0 or not supply.is_empty():
		return false
	var free := free_stock()
	for pid: String in free:
		if int(free[pid]) > 0:
			return false
	var cheapest := -1
	for pid in data.products_unlocked_at(level):
		var c := carton_price(pid)
		if cheapest < 0 or c < cheapest:
			cheapest = c
	return money < cheapest


## Kilitlenmede tedarikçi veresiye mal gönderir: rafı olan en ucuz birkaç üründen;
## bedel kasadan düşer (eksiye inebilir), borca faiz işler. Gönderildiyse true.
func rescue_if_stuck() -> bool:
	if not is_stuck():
		return false
	var pids: Array[String] = []
	for pid in data.products_unlocked_at(level):
		if not shelves_for(pid).is_empty():
			pids.append(pid)
	if pids.is_empty():
		pids = data.products_unlocked_at(level)
	pids.sort_custom(func(a: String, b: String) -> bool: return unit_cost(a) < unit_cost(b))
	pids = pids.slice(0, data.bal_int("rescue_products"))
	var units := data.bal_int("rescue_units")
	var cost := 0
	for pid in pids:
		cost += unit_cost(pid) * units
		_add_supply(pid, units)
	money -= cost
	day_stats["supply_costs"] += cost
	events.append({"type": "rescue_supply", "products": pids, "units": units, "cost": cost})
	return true


# --- Sorgular ---------------------------------------------------------------------

func unlocked_carriers() -> Array[String]:
	return data.carriers_unlocked_at(level)


func open_order_count() -> int:
	var n := 0
	for o: Order in orders.values():
		if o.status != Order.Status.DELIVERED:
			n += 1
	return n


## Sipariş panelinin sırası: önce üzerinde çalışılan (toplanan/paketlenen), sonra iş bekleyen
## yeniler, sonra rampada kamyon bekleyenler, en sonda teslim edilenler; her grup kalan süreye göre.
func panel_orders() -> Array[Order]:
	var out := sorted_orders()
	var rank := func(o: Order) -> int:
		if o.id == active_order_id or o.status == Order.Status.PACKING:
			return 0
		match o.status:
			Order.Status.NEW, Order.Status.PICKING:
				return 1
			Order.Status.AT_RAMP:
				return 2
		return 3
	out.sort_custom(func(a: Order, b: Order) -> bool:
		var ra: int = rank.call(a)
		var rb: int = rank.call(b)
		if ra != rb:
			return ra < rb
		return a.deadline < b.deadline if a.deadline != b.deadline else a.id < b.id)
	return out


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
		have += picker_reserved_units(o.id, pid)
		if have + stock_of(pid) < o.items[pid]:
			return true
	return false


func picker_reserved_units(order_id: int, product_id: String) -> int:
	var job: Dictionary = robots.get("picker", {})
	if job.get("type", "") != "pick":
		return 0
	if job.has("allocations"):
		for allocation: Dictionary in job["allocations"]:
			if int(allocation["order_id"]) == order_id:
				return int((allocation["items"] as Dictionary).get(product_id, 0))
		return 0
	if int(job.get("order", -1)) == order_id:
		return int((job.get("cart", {}) as Dictionary).get(product_id, 0))
	return 0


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
	return int(data.carriers[cid]["ramp_capacity"]) + int(ramp_expansion_levels.get(cid, 0)) * data.bal_int("ramp_upgrade_capacity_bonus")


func ramp_upgrade_price(cid: String) -> int:
	return data.bal_int("ramp_upgrade_base_cost") + int(ramp_expansion_levels.get(cid, 0)) * data.bal_int("ramp_upgrade_cost_step")


func can_buy_ramp_expansion(cid: String) -> String:
	if not data.carriers.has(cid):
		return "unknown"
	if level < int(data.carriers[cid]["level"]):
		return "level"
	if int(ramp_expansion_levels.get(cid, 0)) >= data.bal_int("ramp_upgrade_max"):
		return "max"
	if money < ramp_upgrade_price(cid):
		return "money"
	return "ok"


func buy_ramp_expansion(cid: String) -> String:
	var result := can_buy_ramp_expansion(cid)
	if result != "ok":
		return result
	var price := ramp_upgrade_price(cid)
	money -= price
	day_stats["investments"] = int(day_stats.get("investments", 0)) + price
	ramp_expansion_levels[cid] = int(ramp_expansion_levels.get(cid, 0)) + 1
	events.append({"type": "ramp_expanded", "carrier_id": cid, "capacity": ramp_capacity(cid)})
	return "ok"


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
	if o.picker == Automation.ROBOT or o.picker > 0 or o.packer != 0:
		return false   # robot ya da çalışan üzerinde çalışıyor
	if active_order_id >= 0 and orders.has(active_order_id) and active_order_id != id:
		if player.cart_units() > 0:
			return false  # eldeki ürünler etkin siparişe aittir; önce tamamla ya da bırak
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


## Raflardan n adet düşer (robot ve çevrimdışı toplama). Alınan adedi döner.
func take_stock(pid: String, n: int) -> int:
	var need := n
	for id in shelves_for(pid):
		var sh := shelves[id]
		var t := mini(need, sh.count)
		sh.take(t)
		need -= t
		if need <= 0:
			break
	return n - need


## Sepette etkin siparişin gerektirdiğinden fazla olan (yanlış ya da fazla alınan) adetler.
func cart_excess() -> Dictionary:
	var o := active_order()
	var out := {}
	for pid: String in player.cart:
		var need := 0
		if o != null and (o.status == Order.Status.PICKING or o.status == Order.Status.PACKING):
			need = maxi(0, int(o.items.get(pid, 0)) - int(o.staged.get(pid, 0)))
		var extra := int(player.cart[pid]) - need
		if extra > 0:
			out[pid] = extra
	return out


## Sepetten bu rafın ürününden bir adet rafa geri bırakır.
## Sonuç: "ok", "unassigned", "not_in_cart", "full".
func put_back(shelf_id: int) -> String:
	var s: Shelf = shelves.get(shelf_id)
	if s == null or not s.is_assigned():
		return "unassigned"
	var pid := s.product_id
	if int(player.cart.get(pid, 0)) <= 0:
		return "not_in_cart"
	if s.free_space() <= 0:
		return "full"
	s.add(1)
	_cart_remove(pid, 1)
	return "ok"


## Sepetteki bütün fazla/yanlış ürünleri rafına geri koyar; geri konan adedi döner.
func put_back_excess() -> int:
	var moved := 0
	var ex := cart_excess()
	for pid: String in ex:
		var left: int = ex[pid]
		for id in shelves_for(pid):
			var put := shelves[id].add(left)
			left -= put
			moved += put
			_cart_remove(pid, put)
			if left <= 0:
				break
	return moved


func _cart_remove(pid: String, n: int) -> void:
	var left := int(player.cart.get(pid, 0)) - n
	if left > 0:
		player.cart[pid] = left
	else:
		player.cart.erase(pid)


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
	var o := orders[order_id]
	var fee := int(data.carriers[o.carrier_id].get("courier_fee", data.bal_int("courier_fee")))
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


## Raf yeri satın alma: sıradaki boş raf yerine yeni (ürünsüz) raf gelir.
## Sonuç: "ok", "full", "money".
func rack_price() -> int:
	return data.bal_int("rack_price") + data.bal_int("rack_price_step") * maxi(0, shelves.size() - START_RACK_COUNT)


func next_rack_slot() -> Vector2i:
	for c in RACK_SLOTS:
		if grid.can_place("rack", c, 0) == WarehouseGrid.PlaceResult.OK and player.cell not in WarehouseGrid.footprint("rack", c, 0):
			return c
	return Vector2i(-1, -1)


func can_buy_rack() -> String:
	if next_rack_slot().x < 0:
		return "full"
	if money < rack_price():
		return "money"
	return "ok"


func buy_rack() -> String:
	var r := can_buy_rack()
	if r != "ok":
		return r
	var price := rack_price()
	var id := grid.place("rack", next_rack_slot(), 0)
	shelves[id] = Shelf.new(data.bal_int("shelf_capacity"))
	money -= price
	day_stats["investments"] = int(day_stats.get("investments", 0)) + price
	events.append({"type": "rack_bought", "shelf": id})
	return "ok"


func cart_capacity() -> int:
	return data.bal_int("cart_capacity") + packing_upgrade_level * data.bal_int("packing_upgrade_cart_bonus")


func packing_minutes() -> int:
	var multiplier := 1.0 - packing_upgrade_level * data.bal_float("packing_upgrade_speed_bonus")
	return maxi(2, roundi(data.bal_int("packer_minutes") * multiplier))


func packing_upgrade_price() -> int:
	return data.bal_int("packing_upgrade_base_cost") + packing_upgrade_level * data.bal_int("packing_upgrade_cost_step")


func buy_packing_upgrade() -> String:
	if packing_upgrade_level >= data.bal_int("packing_upgrade_max"):
		return "max"
	var price := packing_upgrade_price()
	if money < price:
		return "money"
	money -= price
	day_stats["investments"] = int(day_stats.get("investments", 0)) + price
	packing_upgrade_level += 1
	player.capacity = cart_capacity()
	events.append({"type": "packing_upgrade_bought", "level": packing_upgrade_level})
	return "ok"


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


func product_price(pid: String) -> int:
	return int(product_prices.get(pid, data.product_price(pid)))


## Fiyatı katalog değerinin %50–200 aralığında, birim başına günceller.
func set_product_price(pid: String, price: int) -> bool:
	if not data.products.has(pid) or not data.products_unlocked_at(level).has(pid):
		return false
	var base := data.product_price(pid)
	var min_price := maxi(1, roundi(base * 0.5))
	var max_price := maxi(min_price, roundi(base * 2.0))
	product_prices[pid] = clampi(price, min_price, max_price)
	return true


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
	_add_supply(pid, units)
	return true


## Tedarik tırına adet ekler (bedel çağıranda).
func _add_supply(pid: String, units: int) -> void:
	var cu := data.bal_int("carton_units")
	# Tek tedarik tırı: yolda tır varsa yeni sipariş aynı tıra yüklenir, birlikte gelir.
	var at := clock.minute + data.bal_int("supply_delay_minutes")
	var ns := next_supply()
	if not ns.is_empty():
		at = int(ns["arrive_at"])
	for s: Dictionary in supply:
		if s["product_id"] == pid and int(s["arrive_at"]) == at:
			s["units"] = _supply_units(s) + units
			s["cartons"] = ceili(float(s["units"]) / cu)
			return
	supply.append({"product_id": pid, "cartons": ceili(float(units) / cu), "units": units, "arrive_at": at})


## Siparişin teslim saati = firmasının alımı: sipariş geldikten en az hazırlık süresi
## (order_prep_minutes) sonraki ilk alım. O gün yetişecek alım kalmadıysa (firma kapandıysa)
## ertesi günün alımına aktarılır; gece geçen süre gecikme sayılmaz.
func pickup_deadline(cid: String, created: int) -> int:
	var ready := created + data.bal_int("order_prep_minutes")
	var day0 := created / GameClock.MINUTES_PER_DAY
	var pickups: Array = data.carriers[cid]["pickups"]
	for d in 3:
		for p in pickups:
			var at := (day0 + d) * GameClock.MINUTES_PER_DAY + int(p)
			if at >= ready:
				return at
	return ready


## Eski kayıtlardaki açık siparişler: teslim saati geceye düşüyorsa firmanın alımına uzatılır.
func fit_deadlines_to_pickups() -> void:
	for o: Order in orders.values():
		if o.status == Order.Status.DELIVERED or not data.carriers.has(o.carrier_id):
			continue
		o.deadline = maxi(o.deadline, pickup_deadline(o.carrier_id, o.created_at))


## En erken gelecek tedarik (yoksa boş sözlük).
func next_supply() -> Dictionary:
	var best: Dictionary = {}
	for s: Dictionary in supply:
		if best.is_empty() or int(s["arrive_at"]) < int(best["arrive_at"]):
			best = s
	return best


## Açık siparişlere ayrılmamış stok (raflar + mal kabul): yeni müşteri siparişi yalnızca
## bundan üretilir, böylece depoda olmayan ürün sipariş edilmez.
func free_stock() -> Dictionary:
	var free := {}
	for pid: String in data.products_unlocked_at(level):
		free[pid] = stock_of(pid) + receiving_units(pid)
	for o: Order in orders.values():
		if o.status != Order.Status.NEW and o.status != Order.Status.PICKING:
			continue
		for pid: String in o.items:
			var have: int = o.staged.get(pid, 0)
			if o.id == active_order_id:
				have += int(player.cart.get(pid, 0))
			have += picker_reserved_units(o.id, pid)
			free[pid] = int(free.get(pid, 0)) - maxi(0, int(o.items[pid]) - have)
	return free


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
	var at := data.bal_int("auto_supply_at")   # stok + yoldaki bu sayıya inince (ya da altına) sipariş
	var units := data.bal_int("auto_supply_units")
	for pid: String in data.products_unlocked_at(level):
		if shelves_for(pid).is_empty():
			continue
		if stock_units(pid) + incoming_units(pid) > at:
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


## slot: kamyonun alım saati (bandı beklediği dakikalar gecikme sayılmaz).
func truck_pickup(cid: String, minute: int, slot := -1) -> void:
	if slot < 0:
		slot = minute
	var loaded: Array = ramps[cid].duplicate()
	ramps[cid].clear()
	# Rampa dolu olduğu için bant ucunda bekleyen paketleri de yükler.
	var still: Array[Dictionary] = []
	for pkg: Dictionary in conveyor:
		if pkg["carrier_id"] == cid and minute >= int(pkg["arrive_at"]):
			loaded.append(pkg["order_id"])
		else:
			still.append(pkg)
	conveyor = still
	var total := 0
	for oid: int in loaded:
		total += _deliver(orders[oid], slot)
	events.append({"type": "truck", "carrier_id": cid, "count": loaded.size(), "paid": total})


func _deliver(o: Order, minute: int) -> int:
	# Bahşiş teslimden önceki memnuniyete göre.
	var tip := Reputation.tip(data, o, minute, stars)
	var paid := Delivery.payout(data, o, minute) + tip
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
	day_stats["income"] += paid - tip
	day_stats["tips"] = int(day_stats.get("tips", 0)) + tip
	day_stats["delivered"] += 1
	if late:
		day_stats["late"] += 1
	DailyGoals.check(self)
	return paid


## Kaydetme/karşılaştırma için durumun özeti (testlerde determinizm kontrolü).
func snapshot() -> Dictionary:
	var os: Array = []
	for o in sorted_orders():
		os.append(o.to_dict())
	return {"minute": clock.minute, "money": money, "stars": stars, "xp": xp, "level": level,
		"shelves": shelves.keys().map(func(k: int) -> Dictionary: return shelves[k].to_dict()),
		"player": player.to_dict(), "grid": grid.to_dict(), "rng": str(rng.state),
		"hire_rng": str(hire_rng.state), "product_prices": product_prices.duplicate(),
		"orders": os, "ramps": ramps.duplicate(true), "truck_wait": truck_wait.duplicate(), "next_order_at": next_order_at,
		"supply": supply.duplicate(true), "receiving": receiving.duplicate(true),
		"automation": automation.duplicate(), "robots": robots.duplicate(true),
		"workers": workers.duplicate(true), "worker_candidates": worker_candidates.duplicate(true),
		"worker_jobs": worker_jobs.duplicate(true), "robot_energy": robot_energy.duplicate(),
		"packing_upgrade_level": packing_upgrade_level, "ramp_expansion_levels": ramp_expansion_levels.duplicate(),
		"next_id": generator.next_id, "day_stats": day_stats.duplicate(), "goals": goals.duplicate(true)}

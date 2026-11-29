## Çalışanların görev yürütmesi. Oyuncuyla aynı sipariş/raf/masa kurallarını kullanır.
## Görevler: toplama (raflardan ürün alıp masaya bırakma), paketleme (masada hazır
## siparişi paketleyip banda koyma), rafa dizme (mal kabulden koliyi rafa taşıma).
## Yol kapalıysa iş bekler ve her güncellemede yeniden denenir.
class_name WorkerAI
extends RefCounted


static func update(gs: GameState, w: Worker, dt: float) -> void:
	if w.agent.is_moving():
		w.agent.advance(dt)
		return
	if w.timer > 0.0:
		w.timer -= dt
		if w.timer > 0.0:
			return
		w.timer = 0.0
		_finish_action(gs, w)
		return
	if w.job.is_empty():
		_choose_job(gs, w)
		if w.job.is_empty():
			w.status_text = "Boşta"
			return
	_continue(gs, w)


# --- İş seçimi ---------------------------------------------------------------------

static func _choose_job(gs: GameState, w: Worker) -> void:
	for task in w.task_order():
		match task:
			"pick":
				var o := _claimable_pick(gs, w)
				if o != null:
					o.picker = w.id
					o.status = Order.Status.PICKING
					w.job = {"type": "pick", "order": o.id, "stage": "plan"}
					return
			"pack":
				var o := _claimable_pack(gs, w)
				if o != null:
					o.packer = w.id
					o.status = Order.Status.PACKING
					w.job = {"type": "pack", "order": o.id, "stage": "go_table", "target": _table(gs, w)}
					return
			"putaway":
				if gs.receiving_object >= 0 and w.in_area(gs.grid, gs.receiving_object) and _carton_index(gs, w) >= 0:
					w.job = {"type": "putaway", "stage": "go_receiving", "target": gs.receiving_object}
					return


static func _claimable_pick(gs: GameState, w: Worker) -> Order:
	if _table(gs, w) < 0:
		return null
	for o in gs.sorted_orders():
		if o.status == Order.Status.NEW and o.picker == 0 and o.packer == 0 \
				and not o.is_staged() and not gs.waiting_for_stock(o):
			return o
	return null


static func _claimable_pack(gs: GameState, w: Worker) -> Order:
	if _table(gs, w) < 0:
		return null
	for o in gs.sorted_orders():
		if (o.status == Order.Status.NEW or o.status == Order.Status.PICKING) \
				and o.picker <= 0 and o.packer == 0 and o.id != gs.active_order_id and o.is_staged():
			return o
	return null


static func _table(gs: GameState, w: Worker) -> int:
	for id in gs.grid.objects_of_kind("table"):
		if w.in_area(gs.grid, id):
			return id
	return -1


static func _carton_index(gs: GameState, w: Worker) -> int:
	for i in gs.receiving.size():
		var target := gs.putaway_target(gs.receiving[i]["product_id"])
		if target >= 0 and w.in_area(gs.grid, target):
			return i
	return -1


# --- Adımlar ---------------------------------------------------------------------

static func _continue(gs: GameState, w: Worker) -> void:
	var job := w.job
	match job["type"]:
		"pick":
			var o: Order = gs.orders.get(job["order"])
			if o == null or o.status == Order.Status.DELIVERED:
				w.job = {}
				return
			match job["stage"]:
				"plan":
					_plan_pick(gs, w, o)
				"go_shelf":
					_walk(gs, w, job["target"], "at_shelf", "pick")
					w.status_text = "Toplama: #%d" % o.id
				"at_shelf":
					_start_action(gs, w, "take", gs.data.bal_float("action_minutes"), "pick")
				"go_table":
					_walk(gs, w, job["target"], "at_table", "pick")
					w.status_text = "Toplama: #%d → masa" % o.id
				"at_table":
					_start_action(gs, w, "unload", gs.data.bal_float("action_minutes"), "pick")
		"pack":
			var o: Order = gs.orders.get(job["order"])
			if o == null:
				w.job = {}
				return
			match job["stage"]:
				"go_table":
					_walk(gs, w, job["target"], "at_table", "pack")
					w.status_text = "Paketleme: #%d" % o.id
				"at_table":
					var minutes := gs.data.bal_float("pack_minutes") / (w.pack_skill * w.speed_mult("pack", gs.data))
					_start_action(gs, w, "pack", minutes, "pack")
					w.status_text = "Paketliyor: #%d" % o.id
		"putaway":
			match job["stage"]:
				"go_receiving":
					_walk(gs, w, job["target"], "at_receiving", "putaway")
					w.status_text = "Rafa dizme: mal kabule"
				"at_receiving":
					_start_action(gs, w, "take_carton", gs.data.bal_float("action_minutes"), "putaway")
				"go_shelf":
					_walk(gs, w, job["target"], "at_shelf", "putaway")
					w.status_text = "Rafa dizme: %s" % gs.data.products[w.agent.carton["product_id"]]["name"]
				"at_shelf":
					_start_action(gs, w, "store", gs.data.bal_float("action_minutes"), "putaway")


## Siparişin kalan ürünleri için bir sonraki rafı seç; araba doluysa ya da raf kalmadıysa masaya git.
static func _plan_pick(gs: GameState, w: Worker, o: Order) -> void:
	var need := _remaining(o, w)
	var table := _table(gs, w)
	if need.is_empty() or w.agent.cart_full():
		w.job["stage"] = "go_table"
		w.job["target"] = table
		return
	var best := -1
	var best_d := 1 << 30
	for pid: String in need:
		for sid in gs.shelves_for(pid):
			if gs.shelves[sid].count <= 0 or not w.in_area(gs.grid, sid):
				continue
			var d := _manhattan(w.agent.cell, gs.grid.access_cell(sid))
			if d < best_d:
				best = sid
				best_d = d
	if best >= 0:
		w.job["stage"] = "go_shelf"
		w.job["target"] = best
	elif w.agent.cart_units() > 0:
		w.job["stage"] = "go_table"   # elindekini masaya bırak, kalanı sonra
		w.job["target"] = table
	else:
		_release_pick(o)
		w.job = {}


static func _remaining(o: Order, w: Worker) -> Dictionary[String, int]:
	var need: Dictionary[String, int] = {}
	for pid: String in o.items:
		var n: int = o.items[pid] - o.staged.get(pid, 0) - w.agent.cart.get(pid, 0)
		if n > 0:
			need[pid] = n
	return need


static func _release_pick(o: Order) -> void:
	o.picker = 0
	if o.status == Order.Status.PICKING:
		o.status = Order.Status.NEW


static func _manhattan(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


## Hedefe yürümeye başla; yol yoksa bekle (aynı aşamada kalır, sonra yeniden dener).
static func _walk(gs: GameState, w: Worker, obj_id: int, next_stage: String, task: String) -> void:
	if not gs.grid.objects.has(obj_id):
		_abort(gs, w)
		return
	var cell := gs.grid.access_cell(obj_id)
	if w.agent.cell == cell:
		w.job["stage"] = next_stage
		return
	var path := gs.grid.find_path(w.agent.cell, cell)
	if path.is_empty():
		if not w.blocked:
			gs.events.append({"type": "worker_blocked", "worker": w.id})
		w.blocked = true
		w.status_text = "Yol kapalı — bekliyor"
		return
	w.blocked = false
	w.agent.speed = w.walk_speed * w.speed_mult(task, gs.data)
	w.agent.follow(path)
	w.job["stage"] = next_stage


static func _start_action(gs: GameState, w: Worker, action: String, minutes: float, task: String) -> void:
	w.job["action"] = action
	w.timer = minutes / (1.0 if action == "pack" else w.speed_mult(task, gs.data))


static func _finish_action(gs: GameState, w: Worker) -> void:
	var job := w.job
	match job.get("action", ""):
		"take":
			var o: Order = gs.orders.get(job["order"])
			var s: Shelf = gs.shelves.get(job["target"])
			if o != null and s != null:
				var need: int = _remaining(o, w).get(s.product_id, 0)
				var n := mini(mini(need, w.capacity - w.agent.cart_units()), s.count)
				for i in n:
					s.take()
					w.agent.load_item(s.product_id)
				if n > 0:
					gs.events.append({"type": "shelf_changed", "shelf": job["target"]})
			job["stage"] = "plan"
		"unload":
			var o: Order = gs.orders.get(job["order"])
			if o != null:
				for pid: String in w.agent.cart:
					o.staged[pid] = o.staged.get(pid, 0) + w.agent.cart[pid]
				w.agent.cart.clear()
				if o.is_staged():
					o.picker = 0
					_credit(gs, w, "pick")
					gs.events.append({"type": "staged", "order_id": o.id, "worker": w.id})
					w.job = {}
					return
			job["stage"] = "plan"
		"pack":
			var o: Order = gs.orders.get(job["order"])
			if o != null:
				var p := Packing.new(gs.data, o)
				if p.select_box(p.recommended()) and p.tape() and p.print_label():
					gs.put_on_conveyor(p)
					_credit(gs, w, "pack")
			w.job = {}
		"take_carton":
			var i := _carton_index(gs, w)
			if i < 0 or not w.agent.carton.is_empty():
				w.job = {}
				return
			var target := gs.putaway_target(gs.receiving[i]["product_id"])
			w.agent.carton = gs.receiving.pop_at(i)
			job["target"] = target
			job["stage"] = "go_shelf"
		"store":
			var s: Shelf = gs.shelves.get(job["target"])
			var c := w.agent.carton
			if s != null and not c.is_empty() and s.product_id == c["product_id"]:
				var units := int(c["units"])
				var stored := s.add(units)
				if stored < units:
					gs.receiving.append({"product_id": s.product_id, "units": units - stored})
				gs.events.append({"type": "shelf_changed", "shelf": job["target"]})
				_credit(gs, w, "putaway")
			elif not c.is_empty():
				gs.receiving.append(c)
			w.agent.carton = {}
			w.job = {}
	job.erase("action")


static func _credit(gs: GameState, w: Worker, task: String) -> void:
	var before := w.level(task, gs.data)
	w.done[task] += 1
	var after := w.level(task, gs.data)
	if after > before:
		gs.events.append({"type": "worker_level", "worker": w.id, "task": task, "level": after})


## İşi bırak: taşıdıklarını geri koy, siparişi serbest bırak.
static func _abort(gs: GameState, w: Worker) -> void:
	var job := w.job
	if job.get("type", "") == "pick":
		var o: Order = gs.orders.get(job["order"])
		for pid: String in w.agent.cart:
			var sids := gs.shelves_for(pid)
			if not sids.is_empty():
				gs.shelves[sids[0]].count += w.agent.cart[pid]
		w.agent.cart.clear()
		if o != null:
			_release_pick(o)
	elif job.get("type", "") == "pack":
		var o: Order = gs.orders.get(job["order"])
		if o != null and o.status == Order.Status.PACKING:
			o.status = Order.Status.PICKING
			o.packer = 0
	if not w.agent.carton.is_empty():
		gs.receiving.append(w.agent.carton)
		w.agent.carton = {}
	w.agent.stop()
	w.timer = 0.0
	w.job = {}
	w.status_text = "Boşta"

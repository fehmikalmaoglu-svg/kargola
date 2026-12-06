## Depo zemini: kare ızgara, bölgeler, yerleştirme ve yol bulma.
## Hücre koordinatı Vector2i(x, z). Yol bulma AStarGrid2D ile yapılır ve her
## yerleştirme/kaldırma/bölge açılışında yalnızca değişen hücreler güncellenir.
class_name WarehouseGrid
extends RefCounted

enum PlaceResult { OK, OUT_OF_BOUNDS, LOCKED_ZONE, OCCUPIED, UNKNOWN_KIND }

## size: rot 0'daki kaplama; access: nesneyle etkileşim için durulan hücre (kökene göre).
const KINDS := {
	"rack": {"name": "Raf", "size": Vector2i(2, 1), "access": Vector2i(0, 1)},
	"table": {"name": "Paketleme masası", "size": Vector2i(2, 1), "access": Vector2i(0, 1)},
	"taper": {"name": "Otomatik bantlama", "size": Vector2i(1, 1), "access": Vector2i(0, 1)},
	"charger": {"name": "Robot şarj istasyonu", "size": Vector2i(1, 1), "access": Vector2i(0, 1), "fixed": true},
	"ramp": {"name": "Kargo alanı", "size": Vector2i(4, 3), "access": Vector2i(-1, 0), "fixed": true, "no_access": true},
	"staging": {"name": "Bekleme alanı", "size": Vector2i(2, 1), "access": Vector2i(0, 1), "fixed": true, "no_access": true},
	"conveyor": {"name": "Konveyör bant", "size": Vector2i(8, 1), "access": Vector2i(0, -1), "fixed": true, "no_access": true},
	"sorter": {"name": "Ayırıcı ve kızaklar", "size": Vector2i(2, 12), "access": Vector2i(-1, 0), "fixed": true, "no_access": true},
	"office": {"name": "Ofis", "size": Vector2i(4, 4), "access": Vector2i(4, 0), "fixed": true, "no_access": true},
	"receiving": {"name": "Mal kabul alanı", "size": Vector2i(2, 1), "access": Vector2i(-1, 0), "fixed": true},
}


static func is_fixed(kind: String) -> bool:
	return KINDS[kind].get("fixed", false)

var size: Vector2i
var zones: Array[Dictionary] = []          # {"id": String, "rect": Rect2i, "unlocked": bool}
var objects: Dictionary[int, Dictionary] = {}  # id -> {"kind", "origin": Vector2i, "rot": int}
var cells: Dictionary[Vector2i, int] = {}  # dolu hücre -> nesne id
var next_id := 1
var _astar := AStarGrid2D.new()


func _init(grid_size: Vector2i = Vector2i(24, 20)) -> void:
	size = grid_size
	_setup_astar()


func _setup_astar() -> void:
	_astar.region = Rect2i(Vector2i.ZERO, size)
	_astar.cell_size = Vector2.ONE
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_astar.update()
	_astar.fill_solid_region(_astar.region, true)  # bölge açılana kadar her yer kapalı


## Sabit salon: 22x13, tek bölge, hepsi açık.
const HALL_SIZE := Vector2i(22, 13)


static func create_default(extra_zones: Array = []) -> WarehouseGrid:
	var size := HALL_SIZE
	for z: Dictionary in extra_zones:
		var r: Array = z.get("rect", [])
		if r.size() == 4:
			size.x = maxi(size.x, int(r[0]) + int(r[2]))
			size.y = maxi(size.y, int(r[1]) + int(r[3]))
	var g := WarehouseGrid.new(size)
	g.add_zone("hall", Rect2i(Vector2i.ZERO, HALL_SIZE), true)
	for z: Dictionary in extra_zones:
		var r: Array = z.get("rect", [])
		if r.size() == 4:
			g.add_zone(str(z["id"]), Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3])), false)
	return g


func ensure_zones(extra_zones: Array) -> void:
	var target := size
	for z: Dictionary in extra_zones:
		var r: Array = z.get("rect", [])
		if r.size() == 4:
			target.x = maxi(target.x, int(r[0]) + int(r[2]))
			target.y = maxi(target.y, int(r[1]) + int(r[3]))
	if target != size:
		size = target
		_astar = AStarGrid2D.new()
		_setup_astar()
		for old_zone: Dictionary in zones:
			if old_zone["unlocked"]:
				_refresh_rect(old_zone["rect"])
	for z: Dictionary in extra_zones:
		var found := false
		for old: Dictionary in zones:
			if str(old["id"]) == str(z["id"]):
				found = true
				break
		if not found:
			var r: Array = z.get("rect", [])
			if r.size() == 4:
				add_zone(str(z["id"]), Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3])), false)
	for id: int in objects:
		for c in object_cells(id):
			_refresh_cell(c)


func add_zone(id: String, rect: Rect2i, unlocked: bool) -> void:
	zones.append({"id": id, "rect": rect, "unlocked": unlocked})
	if unlocked:
		_refresh_rect(rect)


func unlock_zone(id: String) -> bool:
	for z: Dictionary in zones:
		if z["id"] == id and not z["unlocked"]:
			z["unlocked"] = true
			_refresh_rect(z["rect"])
			return true
	return false


func zone_of(cell: Vector2i) -> Dictionary:
	for z: Dictionary in zones:
		if (z["rect"] as Rect2i).has_point(cell):
			return z
	return {}


func is_unlocked(cell: Vector2i) -> bool:
	var z := zone_of(cell)
	return not z.is_empty() and z["unlocked"]


func is_walkable(cell: Vector2i) -> bool:
	return is_unlocked(cell) and not cells.has(cell)


static func rotate_offset(v: Vector2i, rot: int) -> Vector2i:
	for i in posmod(rot, 4):
		v = Vector2i(-v.y, v.x)
	return v


static func footprint(kind: String, origin: Vector2i, rot: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var s: Vector2i = KINDS[kind]["size"]
	for x in s.x:
		for y in s.y:
			out.append(origin + rotate_offset(Vector2i(x, y), rot))
	return out


static func access_for(kind: String, origin: Vector2i, rot: int) -> Vector2i:
	return origin + rotate_offset(KINDS[kind]["access"], rot)


func access_cell(id: int) -> Vector2i:
	var o: Dictionary = objects[id]
	return access_for(o["kind"], o["origin"], o["rot"])


func object_cells(id: int) -> Array[Vector2i]:
	var o: Dictionary = objects[id]
	return footprint(o["kind"], o["origin"], o["rot"])


func object_at(cell: Vector2i) -> int:
	return cells.get(cell, -1)


func can_place(kind: String, origin: Vector2i, rot: int, ignore_id: int = -1) -> PlaceResult:
	if not KINDS.has(kind):
		return PlaceResult.UNKNOWN_KIND
	var bounds := Rect2i(Vector2i.ZERO, size)
	for c in footprint(kind, origin, rot):
		if not bounds.has_point(c):
			return PlaceResult.OUT_OF_BOUNDS
		if not is_unlocked(c):
			return PlaceResult.LOCKED_ZONE
		if cells.has(c) and cells[c] != ignore_id:
			return PlaceResult.OCCUPIED
	return PlaceResult.OK


## Başarılıysa yeni nesnenin id'sini, değilse -1 döner.
func place(kind: String, origin: Vector2i, rot: int) -> int:
	if can_place(kind, origin, rot) != PlaceResult.OK:
		return -1
	var id := next_id
	next_id += 1
	_put(id, kind, origin, posmod(rot, 4))
	return id


func remove(id: int) -> bool:
	if not objects.has(id):
		return false
	var fp := object_cells(id)
	objects.erase(id)
	for c in fp:
		cells.erase(c)
		_refresh_cell(c)
	return true


func move(id: int, origin: Vector2i, rot: int) -> PlaceResult:
	if not objects.has(id):
		return PlaceResult.UNKNOWN_KIND
	var kind: String = objects[id]["kind"]
	var r := can_place(kind, origin, rot, id)
	if r != PlaceResult.OK:
		return r
	remove(id)
	_put(id, kind, origin, posmod(rot, 4))
	return PlaceResult.OK


## Başlangıç ve hedef dahil hücre yolu; ulaşılamıyorsa boş dizi.
func find_path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var bounds := Rect2i(Vector2i.ZERO, size)
	if not bounds.has_point(from) or not bounds.has_point(to):
		return []
	if not is_walkable(to):
		return []
	# Başlangıç hücresi, üstüne yeni bir şey konmuşsa bile çıkış için geçici olarak açılır.
	var from_solid := _astar.is_point_solid(from)
	if from_solid:
		_astar.set_point_solid(from, false)
	var path := _astar.get_id_path(from, to)
	if from_solid:
		_astar.set_point_solid(from, true)
	return path


## Yolu yalnızca dik (yatay/dikey) adımlara çevirir ve dönüşleri azaltır: robot koridorlarda düz gider,
## açık zeminde çapraz kesmez. Her noktadan, yolun ilerisinde L biçiminde (önce x ya da önce y) boş
## karelerden ulaşılabilen en uzak noktaya gidilir. Başlangıç ve bitiş korunur.
func orthogonal_route(path: Array[Vector2i]) -> Array[Vector2i]:
	if path.size() < 2:
		return path.duplicate()
	var out: Array[Vector2i] = [path[0]]
	var i := 0
	while i < path.size() - 1:
		var a := path[i]
		var best := -1
		var best_cells: Array[Vector2i] = []
		for j in range(path.size() - 1, i, -1):
			var cells := _l_cells(a, path[j])
			if not cells.is_empty():
				best = j
				best_cells = cells
				break
		if best < 0:
			# L ile geçilemiyorsa (köşe dolu) bir sonraki adıma çapraz yerine iki dik adımla git.
			var b := path[i + 1]
			var corner := Vector2i(b.x, a.y) if is_walkable(Vector2i(b.x, a.y)) else Vector2i(a.x, b.y)
			if corner != a and corner != b:
				out.append(corner)
			out.append(b)
			i += 1
			continue
		out.append_array(best_cells)
		i = best
	return out


## a'dan b'ye L biçiminde (önce x, olmazsa önce y) boş kareler; a hariç, b dahil. Geçilemezse boş.
func _l_cells(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	for x_first in [true, false]:
		var corner := Vector2i(b.x, a.y) if x_first else Vector2i(a.x, b.y)
		var cells: Array[Vector2i] = []
		var ok := true
		for seg in [[a, corner], [corner, b]]:
			var p: Vector2i = seg[0]
			var q: Vector2i = seg[1]
			var step := (q - p).sign()
			while p != q:
				p += step
				if not is_walkable(p) and p != b:
					ok = false
					break
				cells.append(p)
			if not ok:
				break
		if ok:
			return cells
	return []


func is_reachable(from: Vector2i, to: Vector2i) -> bool:
	return from == to or not find_path(from, to).is_empty()


## Verilen hücreden erişim hücresine yol bulunamayan nesneler.
func unreachable_objects(from: Vector2i) -> Array[int]:
	var out: Array[int] = []
	for id: int in objects:
		# Rampa ve bant kendi kendine çalışır; yanına kimse yürümez.
		if KINDS[objects[id]["kind"]].get("no_access", false):
			continue
		if not is_reachable(from, access_cell(id)):
			out.append(id)
	return out


func objects_of_kind(kind: String) -> Array[int]:
	var out: Array[int] = []
	for id: int in objects:
		if objects[id]["kind"] == kind:
			out.append(id)
	return out


func to_dict() -> Dictionary:
	var zs: Array = []
	for z: Dictionary in zones:
		var r: Rect2i = z["rect"]
		zs.append({"id": z["id"], "rect": [r.position.x, r.position.y, r.size.x, r.size.y], "unlocked": z["unlocked"]})
	var objs: Array = []
	for id: int in objects:
		var o: Dictionary = objects[id]
		var og: Vector2i = o["origin"]
		objs.append({"id": id, "kind": o["kind"], "origin": [og.x, og.y], "rot": o["rot"]})
	return {"size": [size.x, size.y], "zones": zs, "objects": objs, "next_id": next_id}


static func from_dict(d: Dictionary) -> WarehouseGrid:
	var g := WarehouseGrid.new(Vector2i(int(d["size"][0]), int(d["size"][1])))
	for z: Dictionary in d["zones"]:
		var r: Array = z["rect"]
		g.add_zone(z["id"], Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3])), bool(z["unlocked"]))
	var objs: Array = d["objects"]
	for o: Dictionary in objs:
		var origin := Vector2i(int(o["origin"][0]), int(o["origin"][1]))
		# Eski kayıt: ayırıcı 9 hücreydi ve (15,3)'ten başlıyordu; şimdi 12 hücre, (15,0)'dan başlar
		# (en kuzeydeki rampanın kızağı boşta kalmasın). Kuzeydeki üç sıra boşsa taşınır.
		if str(o["kind"]) == "sorter" and origin == Vector2i(15, 3) and _cells_free(objs, o, Vector2i(15, 0)):
			origin = Vector2i(15, 0)
		g._put(int(o["id"]), o["kind"], origin, int(o["rot"]))
	g.next_id = int(d["next_id"])
	return g


## Kayıttaki diğer nesneler, verilen nesnenin yeni kökendeki ayak izine basmıyor mu.
static func _cells_free(objs: Array, moving: Dictionary, origin: Vector2i) -> bool:
	var want := footprint(str(moving["kind"]), origin, int(moving["rot"]))
	for o: Dictionary in objs:
		if o == moving:
			continue
		var fp := footprint(str(o["kind"]), Vector2i(int(o["origin"][0]), int(o["origin"][1])), int(o["rot"]))
		for c in fp:
			if c in want:
				return false
	return true


func _put(id: int, kind: String, origin: Vector2i, rot: int) -> void:
	objects[id] = {"kind": kind, "origin": origin, "rot": rot}
	for c in footprint(kind, origin, rot):
		cells[c] = id
		_refresh_cell(c)


func _refresh_cell(c: Vector2i) -> void:
	if Rect2i(Vector2i.ZERO, size).has_point(c):
		_astar.set_point_solid(c, not is_walkable(c))


func _refresh_rect(r: Rect2i) -> void:
	for x in range(r.position.x, r.end.x):
		for y in range(r.position.y, r.end.y):
			_refresh_cell(Vector2i(x, y))

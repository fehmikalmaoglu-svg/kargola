## Yürüyen bir karakter (oyuncu ya da çalışan). Konum hücre biriminde süreklidir:
## hücre merkezi = Vector2(cell) + 0.5. Hareket oyun dakikasıyla ilerler, böylece
## oyun hızı ve hızlandırılmış simülasyon aynı sonucu verir.
class_name Agent
extends RefCounted

var cell: Vector2i
var pos: Vector2
var speed: float = 4.0        # hücre / oyun dakikası
var capacity: int = 4         # el arabası kapasitesi (adet)
var cart: Dictionary[String, int] = {}
var carton: Dictionary = {}   # taşınan tedarik kolisi: {"product_id", "units"}; boşsa {}
var path: Array[Vector2i] = []
var _next := 0                # path içinde gidilen sıradaki nokta


func _init(start: Vector2i = Vector2i.ZERO) -> void:
	cell = start
	pos = center(start)


static func center(c: Vector2i) -> Vector2:
	return Vector2(c) + Vector2(0.5, 0.5)


func is_moving() -> bool:
	return _next < path.size()


## Grid'in döndürdüğü yolu izlemeye başlar. Yol boşsa false.
func follow(p: Array[Vector2i]) -> bool:
	if p.is_empty():
		path = []
		_next = 0
		return false
	path = p
	_next = 1 if p[0] == cell else 0
	return true


func stop() -> void:
	path = []
	_next = 0


## Dakika kadar ilerler. Bu adımda hedefe vardıysa true döner.
func advance(minutes: float) -> bool:
	if not is_moving():
		return false
	var dist := speed * minutes
	while dist > 0.0 and _next < path.size():
		var target := center(path[_next])
		var to := target - pos
		var d := to.length()
		if d <= dist:
			pos = target
			cell = path[_next]
			_next += 1
			dist -= d
		else:
			pos += to / d * dist
			dist = 0.0
	if _next >= path.size():
		path = []
		_next = 0
		return true
	return false


func cart_units() -> int:
	var n := 0
	for q: int in cart.values():
		n += q
	return n


func cart_full() -> bool:
	return cart_units() >= capacity


func to_dict() -> Dictionary:
	var p: Array = []
	for c in path:
		p.append([c.x, c.y])
	return {"cell": [cell.x, cell.y], "pos": [pos.x, pos.y], "speed": speed, "capacity": capacity,
		"cart": cart.duplicate(), "carton": carton.duplicate(), "path": p, "next": _next}


static func from_dict(d: Dictionary) -> Agent:
	var a := Agent.new(Vector2i(int(d["cell"][0]), int(d["cell"][1])))
	if d.has("pos"):
		a.pos = Vector2(float(d["pos"][0]), float(d["pos"][1]))
	a.speed = float(d.get("speed", a.speed))
	a.capacity = int(d.get("capacity", a.capacity))
	var c: Dictionary = d.get("cart", {})
	for k: String in c:
		a.cart[k] = int(c[k])
	var ct: Dictionary = d.get("carton", {})
	if not ct.is_empty():
		a.carton = {"product_id": str(ct["product_id"]), "units": int(ct["units"])}
	var p: Array[Vector2i] = []
	for e: Array in d.get("path", []):
		p.append(Vector2i(int(e[0]), int(e[1])))
	a.path = p
	a._next = clampi(int(d.get("next", 0)), 0, p.size())
	if a._next >= p.size():
		a.path = []
		a._next = 0
	return a


func load_item(pid: String) -> bool:
	if cart_full():
		return false
	cart[pid] = cart.get(pid, 0) + 1
	return true

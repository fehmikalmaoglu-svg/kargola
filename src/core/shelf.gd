## Bir rafın stoğu. Her rafa tek bir ürün atanır; kapasite dolunca koli kabul etmez.
class_name Shelf
extends RefCounted

var product_id: String = ""
var capacity: int = 20
var count: int = 0


func _init(cap: int = 20) -> void:
	capacity = cap


## Raf boşsa ya da aynı ürünse atama yapılır.
func assign(pid: String) -> bool:
	if count > 0 and pid != product_id:
		return false
	product_id = pid
	return true


func is_assigned() -> bool:
	return not product_id.is_empty()


func free_space() -> int:
	return capacity - count


## Kabul edilen adedi döner (kapasiteyi aşan kısım reddedilir).
func add(n: int) -> int:
	if not is_assigned():
		return 0
	var accepted := mini(n, free_space())
	count += accepted
	return accepted


func take(n: int = 1) -> bool:
	if count < n:
		return false
	count -= n
	return true


func to_dict() -> Dictionary:
	return {"product_id": product_id, "capacity": capacity, "count": count}


static func from_dict(d: Dictionary) -> Shelf:
	var s := Shelf.new(int(d["capacity"]))
	s.product_id = d["product_id"]
	s.count = int(d["count"])
	return s

## Tek bir müşteri siparişi. Zamanlar oyun başından beri geçen mutlak oyun dakikasıdır.
class_name Order
extends RefCounted

enum Status { NEW, PICKING, PACKING, AT_RAMP, DELIVERED }

const STATUS_LABELS := {
	Status.NEW: "Yeni",
	Status.PICKING: "Toplanıyor",
	Status.PACKING: "Paketleniyor",
	Status.AT_RAMP: "Rampada",
	Status.DELIVERED: "Teslim edildi",
}

var id: int = 0
var recipient: String = ""
var city: String = ""
var items: Dictionary[String, int] = {}  # ürün id -> adet
var carrier_id: String = ""
var created_at: int = 0
var deadline: int = 0
var status: Status = Status.NEW
var delivered_at: int = -1


func is_late(now: int) -> bool:
	if status == Status.DELIVERED:
		return delivered_at > deadline
	return now > deadline


func remaining_minutes(now: int) -> int:
	return deadline - now


## Sipariş panelinde gösterilecek durum: teslim edilmemiş ve süresi geçmişse "Gecikti".
func status_label(now: int) -> String:
	if status != Status.DELIVERED and is_late(now):
		return "Gecikti"
	return STATUS_LABELS[status]


func total_units() -> int:
	var n := 0
	for q: int in items.values():
		n += q
	return n


func volume(data: GameData) -> float:
	var v := 0.0
	for pid: String in items:
		v += data.product_volume(pid) * items[pid]
	return v


func value(data: GameData) -> int:
	var v := 0
	for pid: String in items:
		v += data.product_price(pid) * items[pid]
	return v


func to_dict() -> Dictionary:
	return {
		"id": id, "recipient": recipient, "city": city, "items": items.duplicate(),
		"carrier_id": carrier_id, "created_at": created_at, "deadline": deadline,
		"status": int(status), "delivered_at": delivered_at,
	}


static func from_dict(d: Dictionary) -> Order:
	var o := Order.new()
	o.id = int(d["id"])
	o.recipient = d["recipient"]
	o.city = d["city"]
	var raw: Dictionary = d["items"]
	for k: String in raw:
		o.items[k] = int(raw[k])
	o.carrier_id = d["carrier_id"]
	o.created_at = int(d["created_at"])
	o.deadline = int(d["deadline"])
	o.status = int(d["status"]) as Status
	o.delivered_at = int(d["delivered_at"])
	return o

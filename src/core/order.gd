## Tek bir müşteri siparişi. Zamanlar oyun başından beri geçen mutlak oyun dakikasıdır.
class_name Order
extends RefCounted

enum Status { NEW, PICKING, PACKING, AT_RAMP, DELIVERED }

## Özel sipariş: robot işlemez; oyuncu ya da ustalığı yeten çalışan yapar, bedeli primlidir.
const FRAGILE := "fragile"
const VIP := "vip"
const CORPORATE := "corporate"   # kurumsal sözleşme siparişi (Corporate)
const SPECIAL_LABELS := {FRAGILE: "Kırılgan", VIP: "VIP", CORPORATE: "Kurumsal"}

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
var item_prices: Dictionary[String, int] = {}  # sipariş açılırken sabitlenen satış fiyatları
var carrier_id: String = ""
var created_at: int = 0
var deadline: int = 0
var status: Status = Status.NEW
var delivered_at: int = -1
var picker: int = 0    # toplayan: 0 yok, -1 oyuncu, >0 çalışan id
var packer: int = 0    # paketleyen: 0 yok, -1 oyuncu, >0 çalışan id
var staged: Dictionary[String, int] = {}  # masaya bırakılmış ürünler
var code: String = ""      # ekranda görünen no: K-<gün>-<sıra>
var rating: int = 0        # teslimde verilen yıldız (1-5), teslim edilmediyse 0
var special: String = ""   # "" normal, FRAGILE, VIP ya da CORPORATE


func is_special() -> bool:
	return special != ""


## Ekranda gösterilecek sipariş no (eski kayıtlarda kod yoksa #id).
func display_code() -> String:
	return code if code != "" else "#%d" % id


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


## Masaya bırakılanlar bütün kalemleri karşılıyor mu (paketlenmeye hazır)?
func is_staged() -> bool:
	for pid: String in items:
		if staged.get(pid, 0) < items[pid]:
			return false
	return true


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
		v += int(item_prices.get(pid, data.product_price(pid))) * items[pid]
	return v


func to_dict() -> Dictionary:
	return {
		"id": id, "recipient": recipient, "city": city, "items": items.duplicate(), "item_prices": item_prices.duplicate(),
		"carrier_id": carrier_id, "created_at": created_at, "deadline": deadline,
		"status": int(status), "delivered_at": delivered_at,
		"picker": picker, "packer": packer, "staged": staged.duplicate(),
		"code": code, "rating": rating, "special": special,
	}


static func from_dict(d: Dictionary) -> Order:
	var o := Order.new()
	o.id = int(d["id"])
	o.recipient = d["recipient"]
	o.city = d["city"]
	var raw: Dictionary = d["items"]
	for k: String in raw:
		o.items[k] = int(raw[k])
	for k: String in d.get("item_prices", {}):
		o.item_prices[k] = int(d["item_prices"][k])
	o.carrier_id = d["carrier_id"]
	o.created_at = int(d["created_at"])
	o.deadline = int(d["deadline"])
	o.status = int(d["status"]) as Status
	o.delivered_at = int(d["delivered_at"])
	o.picker = int(d.get("picker", 0))
	o.packer = int(d.get("packer", 0))
	o.code = str(d.get("code", ""))
	o.rating = int(d.get("rating", 0))
	var sp := str(d.get("special", ""))
	o.special = sp if SPECIAL_LABELS.has(sp) else ""
	var st: Dictionary = d.get("staged", {})
	for k: String in st:
		o.staged[k] = int(st[k])
	return o

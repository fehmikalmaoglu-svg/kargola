## Statik oyun verisi: ürünler, kutular, kargo firmaları ve denge sabitleri.
## Sahneden bağımsızdır; testler ve oyun aynı nesneyi kullanır.
class_name GameData
extends RefCounted

const DEFAULT_PATH := "res://data/game_data.json"

var balance: Dictionary = {}
var products: Dictionary = {}   # id -> Dictionary
var product_order: Array[String] = []
var boxes: Array[Dictionary] = []  # hacme göre küçükten büyüğe
var carriers: Dictionary = {}   # id -> Dictionary
var carrier_order: Array[String] = []
var categories: Dictionary = {}
var recipients: Array[String] = []
var worker_names: Array[String] = []
var automation: Array[Dictionary] = []   # satın alma sırasıyla
var cities: Array[String] = []
var levels: Array[int] = [0]       # seviye n için gereken toplam XP: levels[n-1]
var zones: Dictionary = {}         # bölge id -> {"id","name","level","price"}
var zone_order: Array[String] = []
var campaigns: Array[Dictionary] = []
var marketing_plans: Array[Dictionary] = []
var upgrades: Array[Dictionary] = []   # haftalık yükseltme havuzu (Upgrades)
var research: Array[Dictionary] = []   # Ar-Ge ağacı (Research)
var investments: Array[Dictionary] = []   # geç oyun yatırımları ve prestij alımları (Investments)
var piece_levels: Dictionary = {}  # inşa parçası -> açıldığı seviye


static func load_default() -> GameData:
	return load_from_file(DEFAULT_PATH)


static func load_from_file(path: String) -> GameData:
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("GameData: %s okunamadı" % path)
		return null
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		push_error("GameData: %s geçerli JSON değil" % path)
		return null
	return from_dict(parsed)


static func from_dict(d: Dictionary) -> GameData:
	var g := GameData.new()
	g.balance = d.get("balance", {})
	for p: Dictionary in d.get("products", []):
		g.products[p["id"]] = p
		g.product_order.append(p["id"])
	for b: Dictionary in d.get("boxes", []):
		g.boxes.append(b)
	g.boxes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["volume"] < b["volume"])
	for c: Dictionary in d.get("carriers", []):
		# JSON sayıları float gelir; Array.has() int/float'ı eşit saymaz, alım saatleri int olmalı.
		var pickups: Array[int] = []
		for p: float in c["pickups"]:
			pickups.append(int(p))
		c["pickups"] = pickups
		g.carriers[c["id"]] = c
		g.carrier_order.append(c["id"])
	for c: Dictionary in d.get("categories", []):
		g.categories[c["id"]] = c
	for a: Dictionary in d.get("automation", []):
		g.automation.append(a)
	for r: String in d.get("recipients", []):
		g.recipients.append(r)
	for c: String in d.get("cities", []):
		g.cities.append(c)
	for name: String in d.get("worker_names", []):
		g.worker_names.append(name)
	if d.has("levels"):
		g.levels.clear()
		for x: float in d["levels"]:
			g.levels.append(int(x))
	for z: Dictionary in d.get("zones", []):
		g.zones[z["id"]] = z
		g.zone_order.append(z["id"])
	for campaign: Dictionary in d.get("campaigns", []):
		g.campaigns.append(campaign)
	for plan: Dictionary in d.get("marketing_plans", []):
		g.marketing_plans.append(plan)
	for up: Dictionary in d.get("upgrades", []):
		g.upgrades.append(up)
	for node: Dictionary in d.get("research", []):
		g.research.append(node)
	for item: Dictionary in d.get("investments", []):
		g.investments.append(item)
	g.piece_levels = d.get("piece_levels", {})
	return g


func bal_int(key: String) -> int:
	return int(balance[key])


func bal_float(key: String) -> float:
	return float(balance[key])


func mastery_thresholds() -> Array[int]:
	var out: Array[int] = []
	for t: float in balance["mastery_thresholds"]:
		out.append(int(t))
	return out


## Ürün çıkarma (ProductLaunch) ürünü: seviyeyle kendiliğinden açılmaz, oyuncu numune alıp lansman yapar.
func is_launch_product(id: String) -> bool:
	return bool(products.get(id, {}).get("launch", false))


func launch_products() -> Array[String]:
	var out: Array[String] = []
	for id in product_order:
		if is_launch_product(id):
			out.append(id)
	return out


func product_volume(id: String) -> float:
	return float(products[id]["volume"])


func product_price(id: String) -> int:
	return int(products[id]["price"])


func max_box_volume() -> float:
	return float(boxes[-1]["volume"]) if not boxes.is_empty() else 0.0


func products_unlocked_at(level: int) -> Array[String]:
	var out: Array[String] = []
	for id in product_order:
		if int(products[id]["level"]) <= level and not is_launch_product(id):
			out.append(id)
	return out


## Anlaşma gerektirmeyen (oyun başında açık) kargo firmaları.
func starter_carriers() -> Array[String]:
	var out: Array[String] = []
	for id in carrier_order:
		if int(carriers[id].get("contract_cost", 0)) <= 0 and not bool(carriers[id].get("own", false)):
			out.append(id)
	return out


## Oyuncunun kendi adıyla kurduğu kargo firmasının kimliği ("" yoksa).
func own_carrier_id() -> String:
	for id in carrier_order:
		if bool(carriers[id].get("own", false)):
			return id
	return ""

## Depo seviyesi: XP eşikleri ve her seviyede açılan içerik (ürün, kargo firması,
## satın alınabilir bölge, inşa parçası). Hepsi oyun verisinden okunur.
class_name Progression
extends RefCounted


static func max_level(data: GameData) -> int:
	return data.levels.size()


static func level_for_xp(data: GameData, xp: int) -> int:
	var lvl := 1
	for i in range(1, data.levels.size()):
		if xp >= data.levels[i]:
			lvl = i + 1
	return lvl


## Bu seviyeye ulaşmak için gereken toplam XP; seviye yoksa -1.
static func xp_for_level(data: GameData, lvl: int) -> int:
	if lvl < 1 or lvl > data.levels.size():
		return -1
	return data.levels[lvl - 1]


static func piece_level(data: GameData, kind: String) -> int:
	return int(data.piece_levels.get(kind, 1))


## Tam olarak bu seviyede açılanlar.
static func unlocks_at(data: GameData, lvl: int) -> Dictionary:
	var out := {"products": [], "carriers": [], "zones": [], "pieces": []}
	for id in data.product_order:
		if int(data.products[id]["level"]) == lvl and not data.is_launch_product(id):
			out["products"].append(id)
	for id in data.carrier_order:
		if int(data.carriers[id]["level"]) == lvl:
			out["carriers"].append(id)
	for id in data.zone_order:
		if int(data.zones[id]["level"]) == lvl:
			out["zones"].append(id)
	for kind: String in data.piece_levels:
		if int(data.piece_levels[kind]) == lvl and lvl > 1:
			out["pieces"].append(kind)
	return out


## Açılanların okunur listesi ("Havlu, Bluetooth Hoparlör · Çınar Lojistik …").
static func unlocks_text(data: GameData, u: Dictionary) -> PackedStringArray:
	var lines: PackedStringArray = []
	var names: PackedStringArray = []
	for id: String in u["products"]:
		names.append(data.products[id]["name"])
	if not names.is_empty():
		lines.append("Yeni ürünler: " + ", ".join(names))
	for id: String in u["carriers"]:
		lines.append("Yeni kargo firması: " + str(data.carriers[id]["name"]))
	for id: String in u["zones"]:
		lines.append("Satın alınabilir bölge: %s (₺%d)" % [data.zones[id]["name"], int(data.zones[id]["price"])])
	for kind: String in u["pieces"]:
		lines.append("Yeni inşa parçası: " + str(WarehouseGrid.KINDS[kind]["name"]))
	return lines

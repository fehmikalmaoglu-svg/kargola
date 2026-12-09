## Geç oyun harcama yerleri (veri `investments`):
## - "invest": seviye kilidi olan pahalı, kalıcı yatırımlar. Etkileri Ar-Ge'nin etki türlerini ("stat") kullanır;
##   Research.effect bunları da toplar (ör. güneş santrali "rent").
## - "prestige": oyunu kolaylaştırmayan görsel alımlar (depo süsleri, tabela). Sahne Building'de çizer.
## Her biri bir kez alınır; bedel yatırım olarak gün raporuna yazılır.
class_name Investments
extends RefCounted

const INVEST := "invest"
const PRESTIGE := "prestige"


static func info(data: GameData, id: String) -> Dictionary:
	for item: Dictionary in data.investments:
		if str(item["id"]) == id:
			return item
	return {}


static func of_kind(data: GameData, kind: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item: Dictionary in data.investments:
		if str(item.get("kind", INVEST)) == kind:
			out.append(item)
	return out


static func owned(gs: GameState, id: String) -> bool:
	return id in gs.investments


## Alınmış yatırımlardan bu türdeki etkilerin toplamı (Research.effect çağırır).
static func effect(gs: GameState, stat: String) -> float:
	var total := 0.0
	for id: String in gs.investments:
		var item := info(gs.data, id)
		if str(item.get("stat", "")) == stat:
			total += float(item.get("effect", 0.0))
	return total


## Prestij puanı: alınan prestij öğelerinin bedeli / 1000 (yalnızca gösterim).
static func prestige_points(gs: GameState) -> int:
	var total := 0
	for id: String in gs.investments:
		var item := info(gs.data, id)
		if str(item.get("kind", INVEST)) == PRESTIGE:
			total += int(item.get("price", 0)) / 1000
	return total


## Sonuç: "ok", "unknown", "owned", "level", "money".
static func can_buy(gs: GameState, id: String) -> String:
	var item := info(gs.data, id)
	if item.is_empty():
		return "unknown"
	if owned(gs, id):
		return "owned"
	if gs.level < int(item.get("level", 1)):
		return "level"
	if gs.money < int(item.get("price", 0)):
		return "money"
	return "ok"


static func buy(gs: GameState, id: String) -> String:
	var r := can_buy(gs, id)
	if r != "ok":
		return r
	var item := info(gs.data, id)
	var cost := int(item.get("price", 0))
	gs.money -= cost
	gs.day_stats["investments"] = int(gs.day_stats.get("investments", 0)) + cost
	gs.investments.append(id)
	gs.events.append({"type": "investment_bought", "id": id, "kind": str(item.get("kind", INVEST)), "price": cost})
	return "ok"


# --- Vergi ve işletme giderleri (gün sonunda) ---------------------------------------------

## Gün sonu: teslim başına işletme gideri (elektrik, su, sigorta) ve seviye tax_level'dan itibaren günün
## kârının tax_free_profit üstündeki kısmından kurumlar vergisi. Yatırımlar kâra gider sayılmaz (vergiyi
## düşürmez). day_stats'a "utilities" ve "tax" yazılır; tutarlar kasadan düşer.
static func close_day(gs: GameState) -> void:
	var d := gs.day_stats
	var utilities := int(d.get("delivered", 0)) * gs.data.bal_int("utility_per_order")
	gs.money -= utilities
	d["utilities"] = utilities
	var tax := 0
	if gs.level >= gs.data.bal_int("tax_level"):
		var profit := daily_profit(d)
		var taxable := profit - gs.data.bal_int("tax_free_profit")
		if taxable > 0:
			tax = roundi(taxable * gs.data.bal_float("tax_rate"))
	gs.money -= tax
	d["tax"] = tax


## Günün faaliyet kârı: gelirler − işletme giderleri (yatırım ve faiz hariç).
static func daily_profit(d: Dictionary) -> int:
	var income := int(d.get("income", 0)) + int(d.get("tips", 0)) + int(d.get("goal_rewards", 0)) + int(d.get("deal_rewards", 0))
	var costs := int(d.get("box_costs", 0)) + int(d.get("courier_costs", 0)) + int(d.get("supply_costs", 0)) \
		+ int(d.get("salaries", 0)) + int(d.get("rent", 0)) + int(d.get("marketing", 0)) \
		+ int(d.get("maintenance", 0)) + int(d.get("utilities", 0))
	return income - costs

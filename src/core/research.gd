## Ar-Ge ağacı: seviye research_level'dan itibaren açılan kalıcı araştırmalar. Üç dal (otomasyon, operasyon,
## müşteri), her dalda sırayla açılan üç düğüm. Bir anda tek araştırma yürür; bedel başta ödenir, araştırma
## "days" gün sonra bir sabah biter. Etki türü "stat" ile verilir; aynı türden etkiler toplanır.
## Geç oyunda biriken kasaya kalıcı ve seçimli harcama yeri.
class_name Research
extends RefCounted

const BRANCHES: Array[String] = ["automation", "operations", "customers"]
const BRANCH_NAMES := {"automation": "Otomasyon", "operations": "Operasyon", "customers": "Müşteri"}


static func info(data: GameData, id: String) -> Dictionary:
	for node: Dictionary in data.research:
		if str(node["id"]) == id:
			return node
	return {}


static func branch_nodes(data: GameData, branch: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for node: Dictionary in data.research:
		if str(node.get("branch", "")) == branch:
			out.append(node)
	return out


static func is_unlocked(gs: GameState) -> bool:
	return gs.level >= gs.data.bal_int("research_level")


static func is_done(gs: GameState, id: String) -> bool:
	return id in gs.research_done


## Biten araştırmalardan ve alınan büyük yatırımlardan (Investments) bu türdeki etkilerin toplamı (ör. "rent" → 0,2).
static func effect(gs: GameState, stat: String) -> float:
	var total := Investments.effect(gs, stat)
	for id: String in gs.research_done:
		var node := info(gs.data, id)
		if str(node.get("stat", "")) == stat:
			total += float(node.get("effect", 0.0))
	return total


## Süre/maliyet çarpanı: 1 − etki, en az 0,3.
static func factor(gs: GameState, stat: String) -> float:
	return maxf(0.3, 1.0 - effect(gs, stat))


## Sonuç: "ok", "unknown", "done", "active", "busy", "level", "locked" (önkoşul), "money".
static func can_start(gs: GameState, id: String) -> String:
	var node := info(gs.data, id)
	if node.is_empty():
		return "unknown"
	if is_done(gs, id):
		return "done"
	if gs.research_active == id:
		return "active"
	if gs.research_active != "":
		return "busy"
	if gs.level < maxi(int(node.get("level", 1)), gs.data.bal_int("research_level")):
		return "level"
	var req := str(node.get("requires", ""))
	if req != "" and not is_done(gs, req):
		return "locked"
	if gs.money < int(node.get("price", 0)):
		return "money"
	return "ok"


static func start(gs: GameState, id: String) -> String:
	var r := can_start(gs, id)
	if r != "ok":
		return r
	var node := info(gs.data, id)
	var cost := int(node.get("price", 0))
	gs.money -= cost
	gs.day_stats["investments"] = int(gs.day_stats.get("investments", 0)) + cost
	gs.research_active = id
	gs.research_days_left = maxi(1, int(node.get("days", 1)))
	gs.events.append({"type": "research_started", "id": id, "price": cost, "days": gs.research_days_left})
	return "ok"


## Gün başında çağrılır: yürüyen araştırmanın kalan günü azalır, sıfırsa biter.
static func on_day_start(gs: GameState) -> void:
	if gs.research_active == "":
		return
	gs.research_days_left -= 1
	if gs.research_days_left > 0:
		return
	var id := gs.research_active
	gs.research_done.append(id)
	gs.research_active = ""
	gs.research_days_left = 0
	gs.events.append({"type": "research_done", "id": id})


## Kart metni için durum (önce kalıcı engeller): "done", "active", "level", "locked", "busy", "money", "available".
static func status(gs: GameState, id: String) -> String:
	var node := info(gs.data, id)
	if is_done(gs, id):
		return "done"
	if gs.research_active == id:
		return "active"
	if gs.level < maxi(int(node.get("level", 1)), gs.data.bal_int("research_level")):
		return "level"
	var req := str(node.get("requires", ""))
	if req != "" and not is_done(gs, req):
		return "locked"
	var r := can_start(gs, id)
	return "available" if r == "ok" else r

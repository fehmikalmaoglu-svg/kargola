## Günlük hedefler: her gün iki hedef, ödülü para ve XP. Hedefler gün ve seviyeden
## belirlenir (rastgelelik yok), böylece sipariş akışını değiştirmez ve kayıtla birebir döner.
## Hedef: {"kind", "target", "money", "xp", "done", "failed"}
class_name DailyGoals
extends RefCounted

const ON_TIME := "on_time"   # N siparişi zamanında teslim et
const INCOME := "income"     # günün teslimat kazancı en az ₺N
const NO_LATE := "no_late"   # en az N teslim, hiç gecikme yok
const KINDS: Array[String] = [ON_TIME, INCOME, NO_LATE]
const ROTATION := [[ON_TIME, INCOME], [ON_TIME, NO_LATE], [INCOME, NO_LATE]]


static func make(data: GameData, day: int, level: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for kind: String in ROTATION[posmod(day - 1, ROTATION.size())]:
		out.append({"kind": kind, "target": target(data, kind, level),
			"money": data.bal_int("goal_reward_money") + data.bal_int("goal_reward_money_step") * (level - 1),
			"xp": data.bal_int("goal_reward_xp") + data.bal_int("goal_reward_xp_step") * (level - 1),
			"done": false, "failed": false})
	return out


static func target(data: GameData, kind: String, level: int) -> int:
	match kind:
		ON_TIME:
			return mini(data.bal_int("goal_on_time_base") + data.bal_int("goal_on_time_step") * (level - 1),
				data.bal_int("goal_on_time_max"))
		INCOME:
			return data.bal_int("goal_income_base") + data.bal_int("goal_income_step") * (level - 1)
		_:
			return mini(data.bal_int("goal_no_late_min") + data.bal_int("goal_no_late_step") * (level - 1),
				data.bal_int("goal_on_time_max"))


static func progress(stats: Dictionary, g: Dictionary) -> int:
	var delivered := int(stats.get("delivered", 0))
	match str(g["kind"]):
		ON_TIME:
			return delivered - int(stats.get("late", 0))
		INCOME:
			return int(stats.get("income", 0))
		_:
			return delivered


static func title(g: Dictionary) -> String:
	var t := int(g["target"])
	match str(g["kind"]):
		ON_TIME:
			return "%d siparişi zamanında teslim et" % t
		INCOME:
			return "Teslimattan %s ₺ kazan" % _thousands(t)
		_:
			return "En az %d teslim, hiç gecikme yok" % t


static func progress_text(stats: Dictionary, g: Dictionary) -> String:
	var p := mini(progress(stats, g), int(g["target"]))
	if str(g["kind"]) == INCOME:
		return "%s / %s ₺" % [_thousands(p), _thousands(int(g["target"]))]
	return "%d / %d" % [p, int(g["target"])]


static func reward_text(g: Dictionary) -> String:
	return "+%s ₺ · +%d XP" % [_thousands(int(g["money"])), int(g["xp"])]


## Teslimden sonra ve gün sonunda (final) çağrılır: tamamlananların ödülü verilir,
## gecikme olan ya da gün biterken tutmayan hedefler başarısız sayılır.
static func check(gs: GameState, final := false) -> void:
	for g: Dictionary in gs.goals:
		if g["done"] or g["failed"]:
			continue
		var reached := progress(gs.day_stats, g) >= int(g["target"])
		if str(g["kind"]) == NO_LATE:
			if int(gs.day_stats.get("late", 0)) > 0:
				g["failed"] = true
				continue
			if final and reached:
				_complete(gs, g)
		elif reached:
			_complete(gs, g)
		if final and not g["done"]:
			g["failed"] = true


static func _complete(gs: GameState, g: Dictionary) -> void:
	g["done"] = true
	gs.money += int(g["money"])
	gs.day_stats["goal_rewards"] = int(gs.day_stats.get("goal_rewards", 0)) + int(g["money"])
	gs.events.append({"type": "goal_done", "goal": g.duplicate()})
	gs.add_xp(int(g["xp"]))


## Kayıttan okunan hedefler; biçimi tutmayan liste boş döner (çağıran yeniden üretir).
static func from_save(v: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not v is Array:
		return out
	for x: Variant in v:
		if not x is Dictionary:
			return []
		var d: Dictionary = x
		if not str(d.get("kind", "")) in KINDS:
			return []
		for k in ["target", "money", "xp"]:
			if not (d.get(k) is int or d.get(k) is float):
				return []
		out.append({"kind": str(d["kind"]), "target": int(d["target"]), "money": int(d["money"]),
			"xp": int(d["xp"]), "done": bool(d.get("done", false)), "failed": bool(d.get("failed", false))})
	return out


static func _thousands(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out

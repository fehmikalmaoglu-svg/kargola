## Bir çalışan: temel özellikler, görev öncelikleri, çalışma alanı ve görev başına ustalık.
## Hareket ve görev yürütme WorkerAI içindedir; burası yalnızca veri ve hesaplardır.
class_name Worker
extends RefCounted

const TASKS: Array[String] = ["pick", "pack", "putaway"]
const TASK_NAMES := {"pick": "Toplama", "pack": "Paketleme", "putaway": "Rafa dizme"}
const PRIORITY_NAMES: Array[String] = ["Kapalı", "Düşük", "Normal", "Yüksek"]

var id: int = 0
var name: String = ""
var walk_speed: float = 4.0     # hücre / oyun dakikası
var capacity: int = 4           # el arabası (adet)
var pack_skill: float = 1.0     # paketleme hız çarpanı
var base_salary: int = 60       # gün başına
var priorities: Dictionary[String, int] = {"pick": 2, "pack": 2, "putaway": 2}  # 0 kapalı … 3 yüksek
var area: String = ""           # "" = tüm depo, aksi halde bölge id
var done: Dictionary[String, int] = {"pick": 0, "pack": 0, "putaway": 0}
var agent: Agent

# Çalışma anı durumu
var job: Dictionary = {}
var timer := 0.0
var blocked := false
var status_text := "Boşta"


## Aday sözlüğünden ({"name","walk_speed","capacity","pack_skill","salary"}) çalışan.
static func from_candidate(c: Dictionary, worker_id: int, start: Vector2i) -> Worker:
	var w := Worker.new()
	w.id = worker_id
	w.name = c["name"]
	w.walk_speed = float(c["walk_speed"])
	w.capacity = int(c["capacity"])
	w.pack_skill = float(c["pack_skill"])
	w.base_salary = int(c["salary"])
	w.agent = Agent.new(start)
	w.agent.speed = w.walk_speed
	w.agent.capacity = w.capacity
	return w


## Seviye 1'den başlar; her eşik aşılınca +1 (eşikler tamamlanan iş sayısıdır).
static func level_for(count: int, thresholds: Array[int]) -> int:
	var lvl := 1
	for t in thresholds:
		if count >= t:
			lvl += 1
	return lvl


func level(task: String, data: GameData) -> int:
	return level_for(done[task], data.mastery_thresholds())


## Bir sonraki seviye için gereken toplam iş sayısı; son seviyedeyse -1.
func next_threshold(task: String, data: GameData) -> int:
	for t in data.mastery_thresholds():
		if done[task] < t:
			return t
	return -1


## Bu görevdeki hız çarpanı (yürüme ve iş süresi). Diğer görevleri etkilemez.
func speed_mult(task: String, data: GameData) -> float:
	return 1.0 + data.bal_float("mastery_speed_bonus") * (level(task, data) - 1)


## Maaş: temel + her görevde atlanan her seviye için zam.
func salary(data: GameData) -> int:
	var ups := 0
	for t in TASKS:
		ups += level(t, data) - 1
	return base_salary + ups * data.bal_int("mastery_salary_bonus")


func in_area(grid: WarehouseGrid, obj_id: int) -> bool:
	if area == "":
		return true
	var z := grid.zone_of(grid.object_cells(obj_id)[0])
	return not z.is_empty() and z["id"] == area


## Öncelik sırasına göre açık görevler (yüksekten düşüğe; eşitlikte TASKS sırası).
func task_order() -> Array[String]:
	var out: Array[String] = []
	for p in [3, 2, 1]:
		for t in TASKS:
			if priorities[t] == p:
				out.append(t)
	return out


func to_dict() -> Dictionary:
	return {"id": id, "name": name, "walk_speed": walk_speed, "capacity": capacity,
		"pack_skill": pack_skill, "base_salary": base_salary, "priorities": priorities.duplicate(),
		"area": area, "done": done.duplicate(), "cell": [agent.cell.x, agent.cell.y],
		"agent": agent.to_dict(), "job": job.duplicate(), "timer": timer, "blocked": blocked,
		"status_text": status_text}


static func from_dict(d: Dictionary) -> Worker:
	var w := from_candidate({"name": d["name"], "walk_speed": d["walk_speed"], "capacity": d["capacity"],
		"pack_skill": d["pack_skill"], "salary": d["base_salary"]}, int(d["id"]),
		Vector2i(int(d["cell"][0]), int(d["cell"][1])))
	for t in TASKS:
		w.priorities[t] = int(d["priorities"][t])
		w.done[t] = int(d["done"][t])
	w.area = d["area"]
	if d.has("agent"):
		w.agent = Agent.from_dict(d["agent"])
	var j: Dictionary = d.get("job", {})
	w.job = {}
	for k: String in j:
		# JSON sayıları float gelir; sipariş ve hedef nesne id'leri int olmalı.
		w.job[k] = int(j[k]) if k in ["order", "target"] else j[k]
	w.timer = float(d.get("timer", 0.0))
	w.blocked = bool(d.get("blocked", false))
	w.status_text = str(d.get("status_text", "Boşta"))
	return w

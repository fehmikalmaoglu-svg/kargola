## Paketleme kuralları ve masa başındaki adım sırası.
## Sıra: kutu seç → bantla → etiket bas → banda koy. Oyuncu, çalışan ve makine aynı sınıfı kullanır.
class_name Packing
extends RefCounted

enum Step { EMPTY, BOX_SELECTED, TAPED, LABELED, ON_CONVEYOR }

var data: GameData
var order: Order
var step: Step = Step.EMPTY
var box_id: String = ""


func _init(game_data: GameData, for_order: Order) -> void:
	data = game_data
	order = for_order


## İçeriğe yeten en küçük kutu; hiçbiri yetmiyorsa "".
static func recommended_box(game_data: GameData, volume: float) -> String:
	for b: Dictionary in game_data.boxes:
		if float(b["volume"]) >= volume:
			return b["id"]
	return ""


static func box_fits(game_data: GameData, id: String, volume: float) -> bool:
	for b: Dictionary in game_data.boxes:
		if b["id"] == id:
			return float(b["volume"]) >= volume
	return false


static func box_cost(game_data: GameData, id: String) -> int:
	for b: Dictionary in game_data.boxes:
		if b["id"] == id:
			return int(b["cost"])
	return 0


func recommended() -> String:
	return recommended_box(data, order.volume(data))


## Bantlamadan önce kutu değiştirilebilir. Yetmeyen kutu seçilemez.
func select_box(id: String) -> bool:
	if step != Step.EMPTY and step != Step.BOX_SELECTED:
		return false
	if not box_fits(data, id, order.volume(data)):
		return false
	box_id = id
	step = Step.BOX_SELECTED
	return true


func tape() -> bool:
	return _advance(Step.BOX_SELECTED, Step.TAPED)


func print_label() -> bool:
	return _advance(Step.TAPED, Step.LABELED)


func put_on_conveyor() -> bool:
	return _advance(Step.LABELED, Step.ON_CONVEYOR)


## carrier_label: ekranda görünen firma adı (kendi kargomuzun adı); boşsa veri adı.
func label_text(carrier_label := "") -> String:
	if step < Step.LABELED:
		return ""
	var cname := carrier_label if carrier_label != "" else str(data.carriers[order.carrier_id]["name"])
	return "%s  %s — %s  [%s]" % [order.display_code(), order.recipient, order.city, cname]


func _advance(from: Step, to: Step) -> bool:
	if step != from:
		return false
	step = to
	return true

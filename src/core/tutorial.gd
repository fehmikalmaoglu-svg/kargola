## Yeni oyuncu öğreticisi: sırayla ilerleyen adımlar. Bazı adımlar "Devam" ile, bazıları oyuncu
## istenen işi yapınca kendiliğinden geçer. Sahneden bağımsızdır; adım GameState.tutorial_step'te
## saklanır (-1: öğretici yok ya da bitti).
class_name Tutorial
extends RefCounted

## id, başlık, metin, elle mi geçilir ("Devam" düğmesi)
const STEPS := [
	{"id": "welcome", "title": "Hoş geldin, {name}!",
		"text": "{warehouse} artık senin. Siparişleri toplayıp paketleyecek, kargo kamyonlarına yetiştireceksin. Kısa bir turla başlayalım.",
		"manual": true, "button": "Başlayalım"},
	{"id": "camera", "title": "Depoda gezin",
		"text": "Sol tuşla sürükle: kaydır. Sağ tuşla sürükle: döndür. Tekerlek: yakınlaştır. Boşluk oyunu durdurur, 1/2/3 hızı değiştirir.",
		"manual": true, "button": "Anladım"},
	{"id": "select", "title": "İlk sipariş",
		"text": "Soldaki panelde bir sipariş belirince \"Hazırla\"ya bas. Sipariş birazdan gelecek.",
		"manual": false},
	{"id": "pick", "title": "Ürünleri topla",
		"text": "Sarı çerçeveli raflara tıkla: karakterin yürüyüp ürünü el arabasına alır. Siparişteki bütün ürünleri topla.",
		"manual": false},
	{"id": "table", "title": "Paketleme masasına git",
		"text": "Ürünler tamam. Masaya tıkla ya da siparişte \"Masaya git\"e bas.",
		"manual": false},
	{"id": "pack", "title": "Paketle ve gönder",
		"text": "Önerilen kutuyu seç, bantla, etiketle ve banda gönder. Bant koliyi kargo firmasının alanına taşır.",
		"manual": false},
	{"id": "truck", "title": "Kamyonu bekle",
		"text": "Kargo kamyonu firmanın alım saatinde gelip rampadaki kolileri alır, para kasaya girer. Ofise tıklayınca Depo yönetimi açılır: stok, raflar ve otomasyon orada.",
		"manual": true, "button": "Öğreticiyi bitir"},
]


static func step_count() -> int:
	return STEPS.size()


static func is_active(gs: GameState) -> bool:
	return gs.tutorial_step >= 0 and gs.tutorial_step < STEPS.size()


static func current(gs: GameState) -> Dictionary:
	return STEPS[gs.tutorial_step] if is_active(gs) else {}


## Metindeki {name} ve {warehouse} yerine profil bilgisi konur.
static func fill(text: String, gs: GameState) -> String:
	return text.replace("{name}", gs.profile.display_name()).replace("{warehouse}", gs.profile.warehouse)


## Elle geçilen adımı ilerletir ("Devam" düğmesi).
static func next(gs: GameState) -> void:
	if is_active(gs):
		gs.tutorial_step += 1
		if gs.tutorial_step >= STEPS.size():
			gs.tutorial_step = -1


static func skip(gs: GameState) -> void:
	gs.tutorial_step = -1


## Oyun durumuna bakıp kendiliğinden geçen adımları ilerletir. Adım değiştiyse true.
## Oyuncu birkaç adımı birden yaptıysa (ör. hem seçip hem topladıysa) hepsini atlar.
static func update(gs: GameState) -> bool:
	var changed := false
	while is_active(gs) and not bool(current(gs)["manual"]) and _done(gs, str(current(gs)["id"])):
		gs.tutorial_step += 1
		changed = true
	if gs.tutorial_step >= STEPS.size():
		gs.tutorial_step = -1
	return changed


static func _done(gs: GameState, id: String) -> bool:
	var sent := _any_sent(gs)
	match id:
		"select":
			return sent or gs.active_order() != null or _any_status(gs, Order.Status.PACKING)
		"pick":
			var o := gs.active_order()
			return sent or _any_status(gs, Order.Status.PACKING) or (o != null and gs.cart_covers(o))
		"table":
			return sent or _any_status(gs, Order.Status.PACKING)
		"pack":
			return sent
	return false


static func _any_status(gs: GameState, st: Order.Status) -> bool:
	for o: Order in gs.orders.values():
		if o.status == st:
			return true
	return false


## Banda verilmiş, rampaya inmiş ya da teslim edilmiş bir sipariş var mı?
static func _any_sent(gs: GameState) -> bool:
	return not gs.conveyor.is_empty() or _any_status(gs, Order.Status.AT_RAMP) \
		or _any_status(gs, Order.Status.DELIVERED) or gs.day_stats.get("delivered", 0) > 0

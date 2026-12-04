## Haftalık yükseltmeler: her upgrade_offer_every günde bir, havuzdan iki yükseltme önerilir; oyuncu
## birini satın alır (ya da almaz). Teklif bir sonraki teklife kadar geçerlidir. Fiyat kademeyle
## (upgrade_price_growth) ve seviyeyle (upgrade_price_level_step) büyür: geç oyunda biriken paraya harcama yeri.
## Teklif rng kullanmaz (gün numarası ve oyunun tohumundan seçilir), sipariş akışını değiştirmez.
class_name Upgrades
extends RefCounted

const BULK_SUPPLY := "bulk_supply"
const BOX_DEAL := "box_deal"
const LOYALTY := "loyalty"
const SOCIAL_MEDIA := "social_media"
const ROBOT_SOFTWARE := "robot_software"
const TRAINING := "training"


static func info(data: GameData, id: String) -> Dictionary:
	for up: Dictionary in data.upgrades:
		if str(up["id"]) == id:
			return up
	return {}


static func level_of(gs: GameState, id: String) -> int:
	return int(gs.upgrades.get(id, 0))


## Kademe başına etki × alınan kademe (ör. 2 kademe toptan alım → 0,12).
static func effect(gs: GameState, id: String) -> float:
	var up := info(gs.data, id)
	return float(up.get("effect", 0.0)) * level_of(gs, id)


## Süre/maliyet çarpanı: 1 − etki, en az 0,4.
static func factor(gs: GameState, id: String) -> float:
	return maxf(0.4, 1.0 - effect(gs, id))


static func price(gs: GameState, id: String) -> int:
	var up := info(gs.data, id)
	var growth := pow(gs.data.bal_float("upgrade_price_growth"), level_of(gs, id))
	var level_scale := 1.0 + gs.data.bal_float("upgrade_price_level_step") * (gs.level - 1)
	return roundi(float(up.get("base_price", 0)) * growth * level_scale / 50.0) * 50


## Teklife girebilecekler: seviyesi açılmış, en üst kademeye ulaşmamış yükseltmeler (veri sırasıyla).
static func available(gs: GameState) -> Array[String]:
	var out: Array[String] = []
	for up: Dictionary in gs.data.upgrades:
		var id := str(up["id"])
		if gs.level >= int(up.get("level", 1)) and level_of(gs, id) < int(up.get("max", 1)):
			out.append(id)
	return out


## Teklif günü mü: her upgrade_offer_every günde bir (7, 14, 21...).
static func is_offer_day(gs: GameState, day: int) -> bool:
	var every := gs.data.bal_int("upgrade_offer_every")
	return every > 0 and day > 0 and day % every == 0


## Günün teklifi: uygun yükseltmelerden gün numarasına göre seçilen en çok iki farklı yükseltme.
static func make_offer(gs: GameState, day: int) -> Array[String]:
	var pool := available(gs)
	var out: Array[String] = []
	if pool.is_empty():
		return out
	# Oyunun tohumu da karışır: her oyun farklı teklif dizisi görür, aynı oyun hep aynısını.
	var mix := day * 7919 + posmod(gs.rng.seed, 9973)
	var a := mix % pool.size()
	out.append(pool[a])
	if pool.size() > 1:
		var b := (a + 1 + (mix * 31 + day) % (pool.size() - 1)) % pool.size()
		out.append(pool[b])
	return out


## Gün başında çağrılır: teklif günüyse yeni teklif açılır (eskisi düşer) ve olay yayınlanır.
static func on_day_start(gs: GameState) -> void:
	var day := gs.clock.day()
	if not is_offer_day(gs, day):
		return
	gs.upgrade_offer = make_offer(gs, day)
	gs.upgrade_offer_day = day
	if not gs.upgrade_offer.is_empty():
		gs.events.append({"type": "upgrade_offer", "ids": gs.upgrade_offer.duplicate()})


## Sonuç: "ok", "not_offered", "max", "money".
static func can_buy(gs: GameState, id: String) -> String:
	if not id in gs.upgrade_offer:
		return "not_offered"
	if level_of(gs, id) >= int(info(gs.data, id).get("max", 1)):
		return "max"
	if gs.money < price(gs, id):
		return "money"
	return "ok"


## Satın alınca teklif kapanır (iki seçenekten biri).
static func buy(gs: GameState, id: String) -> String:
	var r := can_buy(gs, id)
	if r != "ok":
		return r
	var cost := price(gs, id)
	gs.money -= cost
	gs.day_stats["investments"] = int(gs.day_stats.get("investments", 0)) + cost
	gs.upgrades[id] = level_of(gs, id) + 1
	gs.upgrade_offer.clear()
	gs.events.append({"type": "upgrade_bought", "id": id, "level": int(gs.upgrades[id]), "price": cost})
	return "ok"

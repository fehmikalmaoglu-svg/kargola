## Sipariş üretici. Bütün rastgelelik dışarıdan verilen RandomNumberGenerator'dan gelir;
## aynı tohum ve aynı durumla aynı siparişler üretilir.
class_name OrderGenerator
extends RefCounted

var data: GameData
var next_id: int = 1001


func _init(game_data: GameData) -> void:
	data = game_data


## Bir sonraki siparişin kaç oyun dakikası sonra geleceği.
func next_interval(rng: RandomNumberGenerator) -> int:
	return rng.randi_range(data.bal_int("order_interval_min"), data.bal_int("order_interval_max"))


## stock verilirse (limit_stock) yalnızca serbest stoğu olan ürünlerden ve en fazla o kadar adet
## sipariş üretir; hiçbir ürün stokta yoksa null döner.
## product_list verilirse havuz odur (lansmanı yapılmış ürünler dahil); weights: ürün -> talep çarpanı.
## carrier_list: anlaşmalı firmalar (boşsa yalnızca başlangıç firmaları).
func generate(rng: RandomNumberGenerator, now: int, level: int, limit_stock := false, stock: Dictionary = {}, price_overrides: Dictionary = {}, product_list: Array[String] = [], weights: Dictionary = {}, carrier_list: Array[String] = []) -> Order:
	var products: Array[String] = product_list.duplicate() if not product_list.is_empty() else data.products_unlocked_at(level)
	var carriers: Array[String] = carrier_list if not carrier_list.is_empty() else data.starter_carriers()
	assert(not products.is_empty() and not carriers.is_empty(), "açık ürün/firma yok")
	if limit_stock:
		var avail: Array[String] = []
		for pid in products:
			if int(stock.get(pid, 0)) > 0:
				avail.append(pid)
		if avail.is_empty():
			return null
		products = avail

	var o := Order.new()
	o.id = next_id
	next_id += 1
	o.recipient = data.recipients[rng.randi_range(0, data.recipients.size() - 1)]
	o.city = data.cities[rng.randi_range(0, data.cities.size() - 1)]
	o.carrier_id = carriers[rng.randi_range(0, carriers.size() - 1)]
	o.created_at = now
	o.deadline = now + rng.randi_range(data.bal_int("order_deadline_min"), data.bal_int("order_deadline_max"))

	var max_vol := data.max_box_volume()
	var lines := rng.randi_range(1, mini(data.bal_int("order_lines_max"), products.size()))
	var pool := products.duplicate()
	var vol := 0.0
	for i in lines:
		var pid := _choose_product(pool, rng, price_overrides, weights)
		var qty := rng.randi_range(1, data.bal_int("order_qty_max"))
		if limit_stock:
			qty = mini(qty, int(stock[pid]))
		var pv := data.product_volume(pid)
		# En büyük kutuya sığmayacak kalemleri azalt ya da atla.
		# Oyuncunun sepeti tek seferde taşıyabilsin: toplam adet sepet kapasitesini aşmaz.
		while qty > 0 and (vol + pv * qty > max_vol or o.total_units() + qty > data.bal_int("cart_capacity")):
			qty -= 1
		if qty == 0:
			continue
		o.items[pid] = qty
		o.item_prices[pid] = int(price_overrides.get(pid, data.product_price(pid)))
		vol += pv * qty
	if o.items.is_empty():
		# Tek kalem bile sığmadıysa açık ürünlerin en küçüğünden bir tane koy.
		var smallest := products[0]
		for pid in products:
			if data.product_volume(pid) < data.product_volume(smallest):
				smallest = pid
		o.items[smallest] = 1
		o.item_prices[smallest] = int(price_overrides.get(smallest, data.product_price(smallest)))
	o.special = special_kind(o.id, level)
	return o


## Siparişin özel olup olmadığı numarasından türetilir (rng akışı değişmesin, aynı tohum aynı siparişler):
## special_order_level ve üstünde yaklaşık special_order_chance oranında; yarısı kırılgan, yarısı VIP.
func special_kind(order_id: int, level: int) -> String:
	if level < data.bal_int("special_order_level"):
		return ""
	var h := (order_id * 2654435761) % 4294967296
	if (h % 1000) >= roundi(data.bal_float("special_order_chance") * 1000.0):
		return ""
	return Order.FRAGILE if (h / 1000) % 2 == 0 else Order.VIP


func _choose_product(pool: Array[String], rng: RandomNumberGenerator, price_overrides: Dictionary, demand: Dictionary = {}) -> String:
	var changed := false
	for pid: String in pool:
		if int(price_overrides.get(pid, data.product_price(pid))) != data.product_price(pid) or demand.has(pid):
			changed = true
			break
	if not changed:
		return pool.pop_at(rng.randi_range(0, pool.size() - 1))
	var total_weight := 0.0
	var weights: Array[float] = []
	for pid: String in pool:
		var base := float(data.product_price(pid))
		var asking := maxf(1.0, float(price_overrides.get(pid, base)))
		var weight := clampf(base / asking, 0.5, 2.0) * float(demand.get(pid, 1.0))
		weights.append(weight)
		total_weight += weight
	var roll := rng.randf() * total_weight
	for i in pool.size():
		roll -= weights[i]
		if roll <= 0.0:
			return pool.pop_at(i)
	return pool.pop_back()

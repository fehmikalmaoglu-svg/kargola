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
func generate(rng: RandomNumberGenerator, now: int, level: int, limit_stock := false, stock: Dictionary = {}) -> Order:
	var products := data.products_unlocked_at(level)
	var carriers := data.carriers_unlocked_at(level)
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
		var pid: String = pool.pop_at(rng.randi_range(0, pool.size() - 1))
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
		vol += pv * qty
	if o.items.is_empty():
		# Tek kalem bile sığmadıysa açık ürünlerin en küçüğünden bir tane koy.
		var smallest := products[0]
		for pid in products:
			if data.product_volume(pid) < data.product_volume(smallest):
				smallest = pid
		o.items[smallest] = 1
	return o

## Bütün ürün modellerini kurar, boyutlarını yazar (rafa sığıyor mu).
## godot --headless --path . --script res://tools/check_products.gd
extends SceneTree


func _initialize() -> void:
	var data := GameData.load_default()
	for pid: String in data.product_order:
		var n := ProductModels.make(data, pid)
		var b := ProductModels.aabb_of(n)
		print("%-15s model=%s boyut=%s taban=%.3f" % [pid, ProductModels.has_model(pid), b.size.snappedf(0.01), b.position.y])
		n.free()
	ProductModels.clear()
	quit()

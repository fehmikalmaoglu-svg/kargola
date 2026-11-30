## Oyuncu profili: ad, karakter (erkek/kadın) ve deponun adı. Yeni oyunda bir kez sorulur,
## kayıtta saklanır. Sahneden bağımsızdır.
class_name Profile
extends RefCounted

const GENDERS: Array[String] = ["male", "female"]
const MAX_NAME := 18
const MAX_WAREHOUSE := 22
const DEFAULT_WAREHOUSE := "Kargola Depo"

var name := ""
var gender := ""          # "male" | "female"; boşsa profil henüz oluşturulmadı
var warehouse := ""


func is_set() -> bool:
	return gender in GENDERS


## Girilen değerleri temizleyip uygular. Ad boş olabilir; depo adı boşsa varsayılan kullanılır.
func apply(p_name: String, p_gender: String, p_warehouse: String) -> void:
	name = clean(p_name, MAX_NAME)
	gender = p_gender if p_gender in GENDERS else "male"
	warehouse = clean(p_warehouse, MAX_WAREHOUSE)
	if warehouse.is_empty():
		warehouse = DEFAULT_WAREHOUSE


## Baştaki/sondaki ve art arda gelen boşlukları atar, kontrol karakterlerini çıkarır, kısaltır.
static func clean(s: String, max_len: int) -> String:
	var out := ""
	var space := false
	for ch in s.strip_edges():
		var c := ch.unicode_at(0)
		if c < 32 or c == 127:
			continue
		if ch == " ":
			if space:
				continue
			space = true
		else:
			space = false
		out += ch
	return out.substr(0, max_len).strip_edges()


func display_name() -> String:
	return name if not name.is_empty() else "Depo sorumlusu"


func to_dict() -> Dictionary:
	return {"name": name, "gender": gender, "warehouse": warehouse}


static func from_dict(d: Variant) -> Profile:
	var p := Profile.new()
	if d is Dictionary:
		p.name = clean(str(d.get("name", "")), MAX_NAME)
		var g := str(d.get("gender", ""))
		p.gender = g if g in GENDERS else ""
		p.warehouse = clean(str(d.get("warehouse", "")), MAX_WAREHOUSE)
	return p

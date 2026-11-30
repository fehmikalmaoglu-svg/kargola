extends TestCase

var data := GameData.load_default()


func test_profile_clean_and_defaults() -> bool:
	var p := Profile.new()
	assert_false(p.is_set(), "yeni profil boş")
	p.apply("  Ayşe   Yılmaz \t", "female", "   ")
	assert_eq(p.name, "Ayşe Yılmaz", "boşluklar temizlenir")
	assert_eq(p.gender, "female", "kadın")
	assert_eq(p.warehouse, Profile.DEFAULT_WAREHOUSE, "boş depo adı varsayılana döner")
	assert_true(p.is_set(), "profil tamam")
	p.apply("x".repeat(50), "uzaylı", "Depo\nAdı")
	assert_eq(p.name.length(), Profile.MAX_NAME, "ad kısaltılır")
	assert_eq(p.gender, "male", "tanınmayan karakter erkek olur")
	assert_eq(p.warehouse, "DepoAdı", "kontrol karakterleri atılır")
	return true


func test_profile_saved_and_old_saves_have_none() -> bool:
	var s := GameState.new_game(data, 5)
	s.profile.apply("Can", "male", "Can Lojistik")
	s.tutorial_step = 3
	var r := SaveGame.parse(data, SaveGame.to_json(s, 1))
	assert_true(r["ok"], "yüklendi")
	var l: GameState = r["state"]
	assert_eq(l.profile.to_dict(), s.profile.to_dict(), "profil aynı")
	assert_eq(l.tutorial_step, 3, "öğretici adımı aynı")
	var d: Dictionary = SaveGame._enc(SaveGame.to_dict(s, 1))
	d.erase("profile")
	d.erase("tutorial")
	var old := SaveGame.parse(data, JSON.stringify(d))
	assert_true(old["ok"], "profilsiz eski kayıt yüklenir")
	assert_false((old["state"] as GameState).profile.is_set(), "eski kayıtta profil sorulacak")
	assert_eq((old["state"] as GameState).tutorial_step, -1, "eski kayıtta öğretici yok")
	return true


func test_tutorial_follows_first_order() -> bool:
	var s := GameState.new_game(data, 7)
	s.profile.apply("Deniz", "female", "Deniz Depo")
	assert_eq(s.tutorial_step, 0, "yeni oyunda öğretici başlar")
	assert_true(Tutorial.fill(Tutorial.current(s)["title"], s).contains("Deniz"), "ad başlıkta")
	Tutorial.next(s)
	Tutorial.next(s)
	assert_eq(Tutorial.current(s)["id"], "select", "sipariş seçme adımı")
	assert_false(Tutorial.update(s), "sipariş seçilmeden ilerlemez")
	var guard := 0
	while s.orders.is_empty() and guard < 200:
		s.step(1.0)
		guard += 1
	assert_false(s.orders.is_empty(), "sipariş geldi")
	var o: Order = s.orders.values()[0]
	assert_true(s.select_order(o.id), "seçildi")
	assert_true(Tutorial.update(s), "seçince ilerler")
	assert_eq(Tutorial.current(s)["id"], "pick", "toplama adımı")
	for pid: String in o.items:
		s.player.cart[pid] = o.items[pid]
	Tutorial.update(s)
	assert_eq(Tutorial.current(s)["id"], "table", "toplayınca masa adımı")
	assert_true(s.begin_packing() != null, "paketleme açıldı")
	Tutorial.update(s)
	assert_eq(Tutorial.current(s)["id"], "pack", "paketleme adımı")
	s.conveyor.append({"order_id": o.id, "carrier_id": o.carrier_id, "arrive_at": s.clock.minute + 5})
	Tutorial.update(s)
	assert_eq(Tutorial.current(s)["id"], "truck", "gönderince son adım")
	Tutorial.next(s)
	assert_false(Tutorial.is_active(s), "öğretici biter")
	return true


func test_tutorial_skip() -> bool:
	var s := GameState.new_game(data, 9)
	Tutorial.skip(s)
	assert_false(Tutorial.is_active(s), "atlanınca kapanır")
	assert_false(Tutorial.update(s), "kapalıyken bir şey yapmaz")
	return true

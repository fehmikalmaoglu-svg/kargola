extends TestCase
## Otomatik kaydın diske yazılışı: geçici dosya → doğrula → yedekle → yerine taşı.

const PFX := "user://_test_save_io"

var data := GameData.load_default()


func _cleanup() -> void:
	for suffix in [".json", ".bak.json", ".corrupt.json", ".tmp.json"]:
		DirAccess.remove_absolute(PFX + suffix)


func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func test_save_is_written_and_temp_removed() -> bool:
	var old_prefix := SaveIO.prefix
	SaveIO.prefix = PFX
	_cleanup()
	var s := GameState.new_game(data, 1)
	assert_true(SaveIO.save_local(s), "kaydedildi")
	assert_true(SaveGame.parse(data, FileAccess.get_file_as_string(SaveIO.LOCAL_PATH))["ok"], "kayıt okunur")
	assert_false(FileAccess.file_exists(SaveIO.TEMP_PATH), "geçici dosya kalmadı")
	s.money = 4321
	assert_true(SaveIO.save_local(s), "ikinci kayıt eskisinin üzerine yazıldı")
	var r := SaveIO.load_local(data)
	assert_true(r["ok"] and r["state"].money == 4321, "son kayıt yüklenir")
	_cleanup()
	SaveIO.prefix = old_prefix
	return true


func test_corrupt_main_does_not_overwrite_good_backup() -> bool:
	var old_prefix := SaveIO.prefix
	SaveIO.prefix = PFX
	_cleanup()
	var s := GameState.new_game(data, 1)
	s.money = 111
	SaveIO.save_local(s)
	s.money = 222
	SaveIO.save_local(s)   # yedek = 111, asıl = 222
	_write(SaveIO.LOCAL_PATH, "{bozuk")
	s.money = 333
	assert_true(SaveIO.save_local(s), "bozuk asıl kaydın yerine yenisi yazıldı")
	var b := SaveGame.parse(data, FileAccess.get_file_as_string(SaveIO.BACKUP_PATH))
	assert_true(b["ok"], "yedek bozuk dosyayla ezilmedi")
	assert_eq(b["state"].money if b["ok"] else -1, 111, "yedek son sağlam kayıt")
	_cleanup()
	SaveIO.prefix = old_prefix
	return true

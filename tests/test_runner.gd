## Sahnesiz test koşucusu.
## godot --headless --path . --script res://tests/test_runner.gd
## res://tests/ altındaki test_*.gd dosyalarını bulur (test_case.gd ve bu dosya hariç),
## her birindeki test_* metotlarını çalıştırır ve başarısızlık varsa 1 ile çıkar.
extends SceneTree

const TEST_DIR := "res://tests/"
const SKIP := ["test_runner.gd", "test_case.gd"]


func _initialize() -> void:
	var passed := 0
	var failed := 0
	var tests_run := 0
	var files := DirAccess.get_files_at(TEST_DIR)
	files.sort()
	for file: String in files:
		if not file.begins_with("test_") or not file.ends_with(".gd") or file in SKIP:
			continue
		var script: GDScript = load(TEST_DIR + file)
		if script == null or not script.can_instantiate():
			failed += 1
			push_error("FAIL %s: yüklenemedi (ayrıştırma hatası?)" % file)
			continue
		var case: TestCase = script.new()
		for m: Dictionary in script.get_script_method_list():
			var name: String = m["name"]
			if not name.begins_with("test_"):
				continue
			tests_run += 1
			case.current_test = "%s::%s" % [file.get_basename(), name]
			if case.call(name) != true:
				case.failed += 1
				push_error("FAIL [%s] tamamlanmadı (çalışma hatası?)" % case.current_test)
		passed += case.passed
		failed += case.failed
	print("Kargola testleri: %d test, %d doğrulama geçti, %d başarısız" % [tests_run, passed, failed])
	quit(1 if failed > 0 or tests_run == 0 else 0)

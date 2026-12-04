## Kayıtların diske ve tarayıcıya gidişi. Otomatik kayıt user:// altına yazılır (Web'de
## tarayıcının IndexedDB deposu). Dışa aktarma Web'de indirme, masaüstünde dosya penceresiyle
## yapılır; içe aktarma da aynı şekilde. Biçim ve doğrulama SaveGame'dedir.
class_name SaveIO
extends Node

signal imported(text: String)
signal exported(where: String)

## Kayıt dosyalarının ön eki. Doğrulama betikleri oyuncunun kaydına dokunmasın diye değiştirir.
static var prefix := "user://kargola_save"
static var LOCAL_PATH: String:
	get: return prefix + ".json"
static var BACKUP_PATH: String:
	get: return prefix + ".bak.json"
static var CORRUPT_PATH: String:
	get: return prefix + ".corrupt.json"
static var TEMP_PATH: String:
	get: return prefix + ".tmp.json"

## Sahne yeniden yüklenirken taşınan istek (içe aktarılan metin ya da yeni oyun).
static var pending_text := ""
static var pending_new_game := false

var _dialog: FileDialog
var _js_callback: JavaScriptObject
var _export_text := ""


static func is_web() -> bool:
	return OS.has_feature("web")


static func now() -> int:
	return int(Time.get_unix_time_from_system())


## Kaydı güvenli yazar: önce geçici dosyaya yazıp geri okuyarak doğrular, sonra eski kaydı
## yedekler ve geçici dosyayı asıl adına taşır. Yazma yarıda kalırsa (çökme, disk dolu) asıl kayıt
## bozulmaz. Asıl kayıt zaten bozuksa sağlam yedeğin üzerine yazılmaz.
static func save_local(gs: GameState) -> bool:
	var text := SaveGame.to_json(gs, now())
	var f := FileAccess.open(TEMP_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("SaveIO: kayıt yazılamadı (%s)" % error_string(FileAccess.get_open_error()))
		return false
	f.store_string(text)
	var write_error := f.get_error()
	f.close()
	if write_error != OK or FileAccess.get_file_as_string(TEMP_PATH) != text:
		push_warning("SaveIO: kayıt doğrulanamadı (%s)" % error_string(write_error))
		DirAccess.remove_absolute(TEMP_PATH)
		return false
	if FileAccess.file_exists(LOCAL_PATH) 			and SaveGame.parse(gs.data, FileAccess.get_file_as_string(LOCAL_PATH))["ok"]:
		DirAccess.copy_absolute(LOCAL_PATH, BACKUP_PATH)
	if DirAccess.rename_absolute(TEMP_PATH, LOCAL_PATH) != OK:
		# Bazı sistemlerde var olan dosyanın üzerine taşınamaz: eskisini silip yeniden dene.
		DirAccess.remove_absolute(LOCAL_PATH)
		if DirAccess.rename_absolute(TEMP_PATH, LOCAL_PATH) != OK:
			push_warning("SaveIO: kayıt yerine konamadı")
			return false
	return true


static func has_local() -> bool:
	return FileAccess.file_exists(LOCAL_PATH) or FileAccess.file_exists(BACKUP_PATH)


## Otomatik kaydı okur; bozuksa yedeği dener. Sonuç SaveGame.parse gibidir, ek olarak
## "missing" (hiç kayıt yok) ve "from_backup".
static func load_local(data: GameData) -> Dictionary:
	if not has_local():
		var none := SaveGame._fail("Kayıt yok.")
		none["missing"] = true
		return none
	var r := SaveGame.parse(data, FileAccess.get_file_as_string(LOCAL_PATH))
	r["missing"] = false
	r["from_backup"] = false
	if r["ok"]:
		return r
	# Bozuk dosyayı incelemek için ayrı adla sakla; üzerine otomatik kayıt yazılacak.
	if FileAccess.file_exists(LOCAL_PATH):
		DirAccess.copy_absolute(LOCAL_PATH, CORRUPT_PATH)
	if FileAccess.file_exists(BACKUP_PATH):
		var b := SaveGame.parse(data, FileAccess.get_file_as_string(BACKUP_PATH))
		if b["ok"]:
			b["missing"] = false
			b["from_backup"] = true
			return b
	return r


static func file_name() -> String:
	var t := Time.get_datetime_dict_from_system()
	return "kargola_%04d-%02d-%02d_%02d%02d.json" % [t["year"], t["month"], t["day"], t["hour"], t["minute"]]


func export_save(gs: GameState) -> void:
	var text := SaveGame.to_json(gs, now())
	if is_web():
		JavaScriptBridge.download_buffer(text.to_utf8_buffer(), file_name(), "application/json")
		exported.emit(file_name())
		return
	_export_text = text
	_open_dialog(FileDialog.FILE_MODE_SAVE_FILE)


func import_save() -> void:
	if is_web():
		_web_pick_file()
		return
	_open_dialog(FileDialog.FILE_MODE_OPEN_FILE)


func _open_dialog(mode: FileDialog.FileMode) -> void:
	if _dialog != null:
		_dialog.queue_free()
	_dialog = FileDialog.new()
	_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_dialog.file_mode = mode
	_dialog.use_native_dialog = true
	_dialog.filters = PackedStringArray(["*.json ; Kargola kaydı"])
	_dialog.current_file = file_name()
	_dialog.file_selected.connect(_on_file_selected.bind(mode))
	add_child(_dialog)
	_dialog.popup_centered(Vector2i(800, 500))


func _on_file_selected(path: String, mode: FileDialog.FileMode) -> void:
	if mode == FileDialog.FILE_MODE_SAVE_FILE:
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f == null:
			exported.emit("")
			return
		f.store_string(_export_text)
		f.close()
		exported.emit(path)
	else:
		imported.emit(FileAccess.get_file_as_string(path))


## Tarayıcıda gizli bir <input type=file> açar; seçilen dosyanın metni geri çağrıyla gelir.
func _web_pick_file() -> void:
	_js_callback = JavaScriptBridge.create_callback(_on_web_file)
	var win := JavaScriptBridge.get_interface("window")
	win.kargolaOnFile = _js_callback
	JavaScriptBridge.eval("""
		(function () {
			var input = document.createElement('input');
			input.type = 'file';
			input.accept = '.json,application/json';
			input.onchange = function (e) {
				var file = e.target.files[0];
				if (!file) { return; }
				var reader = new FileReader();
				reader.onload = function () { window.kargolaOnFile(String(reader.result)); };
				reader.readAsText(file);
			};
			input.click();
		})();
	""", true)


func _on_web_file(args: Array) -> void:
	imported.emit(str(args[0]) if not args.is_empty() else "")

## Ayarlar paneli: kaydet, kaydı dosyaya indir, dosyadan yükle, yeni oyun.
class_name SettingsPanel
extends PanelContainer

signal save_requested
signal export_requested
signal import_requested
signal new_game_requested

var _last: Label
var _new_game: Button
var _confirm_left := 0.0


func _init() -> void:
	add_theme_stylebox_override("panel", UiStyle.panel(UiStyle.BG, 6, 10))
	custom_minimum_size = Vector2(340, 0)
	visible = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	add_child(v)
	v.add_child(UiStyle.label("Kayıt", 20, UiStyle.ACCENT))
	var info := UiStyle.label("Oyun gün sonunda, birkaç dakikada bir ve sekmeden çıkınca otomatik kaydedilir. Kapalıyken çalışanların en fazla 12 saat çalışır.", 13, UiStyle.TEXT_DIM)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(info)
	_last = UiStyle.label("Henüz kaydedilmedi", 14)
	v.add_child(_last)
	for spec: Array in [["💾 Şimdi kaydet", save_requested], ["⬇ Kaydı dosyaya indir", export_requested],
			["⬆ Dosyadan kayıt yükle", import_requested]]:
		var b := UiStyle.button(spec[0], 15)
		b.custom_minimum_size = Vector2(0, 38)
		b.pressed.connect((spec[1] as Signal).emit)
		v.add_child(b)
	v.add_child(HSeparator.new())
	_new_game = UiStyle.button("", 15)
	_new_game.custom_minimum_size = Vector2(0, 38)
	_new_game.pressed.connect(_on_new_game)
	v.add_child(_new_game)
	_update_new_game_text()
	v.add_child(UiStyle.label("Kayıt %d · oyun %s" % [SaveGame.VERSION, SaveGame.game_version()], 12, UiStyle.TEXT_DIM))


func set_last_saved(text: String) -> void:
	_last.text = text


func _process(delta: float) -> void:
	if _confirm_left > 0.0:
		_confirm_left -= delta
		if _confirm_left <= 0.0:
			_update_new_game_text()


func _update_new_game_text() -> void:
	_new_game.text = "⚠ Emin misin? Bütün ilerleme silinir — tekrar bas" if _confirm_left > 0.0 else "Yeni oyun başlat"
	_new_game.add_theme_color_override("font_color", UiStyle.BAD if _confirm_left > 0.0 else Color.WHITE)


## İki adımlı onay: ilk basış uyarır, 4 saniye içindeki ikinci basış yeni oyunu başlatır.
func _on_new_game() -> void:
	if _confirm_left > 0.0:
		_confirm_left = 0.0
		_update_new_game_text()
		new_game_requested.emit()
		return
	_confirm_left = 4.0
	_update_new_game_text()

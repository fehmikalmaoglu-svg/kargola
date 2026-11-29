## Ayarlar (dişli simgesinin altındaki açılır kart): görüntü (tam ekran, grafik kalitesi),
## kaydet, kaydı dosyaya indir, dosyadan yükle, yeni oyun.
class_name SettingsPanel
extends PanelContainer

signal save_requested
signal export_requested
signal import_requested
signal new_game_requested
signal graphics_changed

var _last: Label
var _new_game: Button
var _confirm_left := 0.0


func _init() -> void:
	add_theme_stylebox_override("panel", UiStyle.shadowed(UiStyle.panel(UiStyle.BG, 14, 14, UiStyle.LINE), 16))
	custom_minimum_size = Vector2(340, 0)
	visible = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	add_child(v)
	var opts := OptionsBox.new(false)
	opts.graphics_changed.connect(graphics_changed.emit)
	v.add_child(opts)
	v.add_child(UiStyle.hsep())
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	head.add_child(TopBar._center(Icon.make("save", 18)))
	head.add_child(UiStyle.title("Kayıt", 17))
	v.add_child(head)
	var info := UiStyle.label("Oyun gün sonunda, birkaç dakikada bir ve sekmeden çıkınca otomatik kaydedilir. Kapalıyken çalışanların en fazla 12 saat çalışır.", 12, UiStyle.TEXT_DIM, true)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(info)
	_last = UiStyle.pill("Henüz kaydedilmedi", "muted", 12, 8)
	_last.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(_last)
	for spec: Array in [["Şimdi kaydet", "save", save_requested, "primary"],
			["Kaydı dosyaya indir", "download", export_requested, "secondary"],
			["Dosyadan kayıt yükle", "upload", import_requested, "secondary"]]:
		var b := UiStyle.button("      " + str(spec[0]), 14, spec[3])
		b.custom_minimum_size = Vector2(0, 38)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var ic := Icon.make(spec[1], 16, Color.WHITE if spec[3] == "primary" else UiStyle.TEXT)
		ic.position = Vector2(12, 11)
		b.add_child(ic)
		b.pressed.connect((spec[2] as Signal).emit)
		v.add_child(b)
	v.add_child(UiStyle.hsep())
	_new_game = UiStyle.button("", 14, "danger")
	_new_game.custom_minimum_size = Vector2(0, 38)
	_new_game.pressed.connect(_on_new_game)
	v.add_child(_new_game)
	_update_new_game_text()
	v.add_child(UiStyle.label("Kayıt %d · oyun %s" % [SaveGame.VERSION, SaveGame.game_version()], 11, UiStyle.TEXT_DIM))


func set_last_saved(text: String) -> void:
	UiStyle.set_pill(_last, text, "bad" if text.begins_with("⚠") else "ok", 8)


func _process(delta: float) -> void:
	if _confirm_left > 0.0:
		_confirm_left -= delta
		if _confirm_left <= 0.0:
			_update_new_game_text()


func _update_new_game_text() -> void:
	_new_game.text = "Emin misin? Bütün ilerleme silinir — tekrar bas" if _confirm_left > 0.0 else "Yeni oyun başlat"
	UiStyle.style_button(_new_game, "primary" if _confirm_left > 0.0 else "danger")


## İki adımlı onay: ilk basış uyarır, 4 saniye içindeki ikinci basış yeni oyunu başlatır.
func _on_new_game() -> void:
	if _confirm_left > 0.0:
		_confirm_left = 0.0
		_update_new_game_text()
		new_game_requested.emit()
		return
	_confirm_left = 4.0
	_update_new_game_text()

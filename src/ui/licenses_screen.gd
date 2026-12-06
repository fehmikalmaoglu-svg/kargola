## Lisanslar penceresi (Esc menüsünden açılır): oyunla birlikte dağıtılması gereken telif ve
## lisans metinleri. Godot'nun ve içindeki bileşenlerin metinleri motordan okunur; yazı tipi
## metni res://assets/fonts/OFL.txt (dışa aktarma filtresine eklidir).
class_name LicensesScreen
extends Control

const FONT_LICENSE := "res://assets/fonts/OFL.txt"

var _body: RichTextLabel


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.08, 0.09, 0.11, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiStyle.shadowed(UiStyle.panel(UiStyle.BG, 18, 22, UiStyle.LINE), 24))
	card.anchor_left = 0.18
	card.anchor_right = 0.82
	card.anchor_top = 0.07
	card.anchor_bottom = 0.93
	add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)
	v.add_child(UiStyle.title("Lisanslar", 22))
	_body = RichTextLabel.new()
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.selection_enabled = true
	_body.add_theme_color_override("default_color", UiStyle.TEXT)
	_body.add_theme_font_size_override("normal_font_size", 13)
	v.add_child(_body)
	var back := UiStyle.button("Geri", 15, "primary")
	back.custom_minimum_size = Vector2(0, 42)
	back.pressed.connect(hide)
	v.add_child(back)


func open() -> void:
	if _body.text.is_empty():
		_body.text = build_text()
	_body.scroll_to_line(0)
	visible = true


static func build_text() -> String:
	var parts := PackedStringArray()
	parts.append("OYUNDA KULLANILANLAR\n\n"
			+ "Godot Engine — MIT lisansı\n"
			+ "Rubik yazı tipi — SIL Open Font License 1.1\n"
			+ "Car Kit, Factory Kit, Furniture Pack, Furniture Kit — Kenney (www.kenney.nl), CC0
"
			+ "Backpack — Quaternius (quaternius.com), CC0")
	parts.append("GODOT ENGINE\n\n" + Engine.get_license_text().strip_edges())
	parts.append("RUBIK YAZI TİPİ\n\n" + FileAccess.get_file_as_string(FONT_LICENSE).strip_edges())

	var components := PackedStringArray()
	for c: Dictionary in Engine.get_copyright_info():
		var lines := PackedStringArray([str(c["name"])])
		for p: Dictionary in c["parts"]:
			for holder: String in p["copyright"]:
				lines.append("  © " + holder)
			lines.append("  Lisans: " + str(p["license"]))
		components.append("\n".join(lines))
	parts.append("GODOT İÇİNDEKİ BİLEŞENLER\n\n" + "\n\n".join(components))

	var texts := PackedStringArray()
	var licenses := Engine.get_license_info()
	for id: String in licenses:
		texts.append("— %s —\n\n%s" % [id, str(licenses[id]).strip_edges()])
	parts.append("BİLEŞEN LİSANS METİNLERİ\n\n" + "\n\n".join(texts))
	return "\n\n\n".join(parts)

## Ortada çıkan bilgi penceresi: başlık, metin ve tek düğme ("sen yokken" raporu,
## seviye atlama, kayıt hataları).
class_name InfoDialog
extends PanelContainer

signal closed

var _title: Label
var _body: Label
var _button: Button


func _init() -> void:
	add_theme_stylebox_override("panel", UiStyle.panel(Color(0.12, 0.13, 0.15, 0.97), 8, 20))
	set_anchors_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	custom_minimum_size = Vector2(440, 0)
	visible = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	add_child(v)
	_title = UiStyle.label("", 22, UiStyle.ACCENT)
	v.add_child(_title)
	_body = UiStyle.label("", 17)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size = Vector2(400, 0)
	v.add_child(_body)
	_button = UiStyle.button("Tamam", 17)
	_button.custom_minimum_size = Vector2(0, 44)
	_button.pressed.connect(_on_close)
	v.add_child(_button)


func show_info(title: String, body: String, button_text := "Tamam") -> void:
	_title.text = title
	_body.text = body
	_button.text = button_text
	visible = true
	reset_size()


func _on_close() -> void:
	visible = false
	closed.emit()

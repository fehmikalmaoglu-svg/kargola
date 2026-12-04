## Ortada çıkan bilgi penceresi: başlık, metin ve tek düğme ("sen yokken" raporu,
## seviye atlama, kayıt hataları).
class_name InfoDialog
extends PanelContainer

signal closed

var _title: Label
var _body: Label
var _button: Button


func _init() -> void:
	visible = false
	var v := UiStyle.modal_shell(self, Vector2(460, 0))
	_title = UiStyle.title("", 20)
	v.add_child(_title)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiStyle.card(12, 14))
	v.add_child(card)
	_body = UiStyle.label("", 15)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size = Vector2(390, 0)
	card.add_child(_body)
	_button = UiStyle.button("Tamam", 15, "primary")
	_button.custom_minimum_size = Vector2(0, 42)
	_button.pressed.connect(_on_close)
	v.add_child(_button)


func _ready() -> void:
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()


func _fit_to_viewport() -> void:
	var viewport_width := get_viewport_rect().size.x
	var dialog_width := clampf(viewport_width - 32.0, 280.0, 460.0)
	custom_minimum_size.x = dialog_width
	_body.custom_minimum_size.x = maxf(0.0, dialog_width - 70.0)


func show_info(title: String, body: String, button_text := "Tamam") -> void:
	_title.text = title
	_body.text = body
	_button.text = button_text
	visible = true
	reset_size()


func _on_close() -> void:
	visible = false
	closed.emit()

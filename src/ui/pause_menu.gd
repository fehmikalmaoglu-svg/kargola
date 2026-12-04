## Esc menüsü: oyun durur, ekran kararır. Devam et, Kaydet, görüntü ve ses ayarları,
## Yeni oyun (iki adımlı onay), Oyundan çık (önce kaydeder).
class_name PauseMenu
extends Control

signal resume_requested
signal save_requested
signal new_game_requested
signal quit_requested
signal graphics_changed

var _new_game: Button
var _confirm_left := 0.0
var _saved: Label
var _licenses: LicensesScreen


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(0.08, 0.09, 0.11, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiStyle.shadowed(UiStyle.panel(UiStyle.BG, 18, 22, UiStyle.LINE), 24))
	card.custom_minimum_size = Vector2(420, 0)
	center.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	head.add_child(TopBar._center(Icon.make("pause", 22)))
	head.add_child(UiStyle.title("Oyun duraklatıldı", 22))
	v.add_child(head)
	_saved = UiStyle.label("", 12, UiStyle.TEXT_DIM)
	v.add_child(_saved)
	var resume := UiStyle.button("Devam et", 16, "primary")
	resume.custom_minimum_size = Vector2(0, 44)
	resume.pressed.connect(resume_requested.emit)
	v.add_child(resume)
	var save := UiStyle.button("Kaydet", 15, "secondary")
	save.custom_minimum_size = Vector2(0, 40)
	save.pressed.connect(save_requested.emit)
	v.add_child(save)
	v.add_child(UiStyle.hsep())
	var opts := OptionsBox.new(true)
	opts.graphics_changed.connect(graphics_changed.emit)
	v.add_child(opts)
	var licenses := UiStyle.button("Lisanslar", 14, "secondary")
	licenses.custom_minimum_size = Vector2(0, 36)
	licenses.pressed.connect(func() -> void: _licenses.open())
	v.add_child(licenses)
	v.add_child(UiStyle.hsep())
	_new_game = UiStyle.button("", 14, "danger")
	_new_game.custom_minimum_size = Vector2(0, 38)
	_new_game.pressed.connect(_on_new_game)
	v.add_child(_new_game)
	var quit := UiStyle.button("Oyundan çık", 15, "secondary")
	quit.custom_minimum_size = Vector2(0, 40)
	quit.pressed.connect(quit_requested.emit)
	v.add_child(quit)
	v.add_child(UiStyle.label("Esc: menüyü kapat · Çıkarken oyun kaydedilir", 11, UiStyle.TEXT_DIM))
	v.add_child(UiStyle.label("Kargola %s — oyun geliştirilmeye devam ediyor, kayıtlar güncellemelerde korunur" % BuildInfo.text(), 11, UiStyle.TEXT_DIM))
	_update_new_game_text()
	_licenses = LicensesScreen.new()
	add_child(_licenses)


func open(last_saved: String) -> void:
	_licenses.hide()
	_saved.text = last_saved
	_confirm_left = 0.0
	_update_new_game_text()
	visible = true


func _process(delta: float) -> void:
	if _confirm_left > 0.0:
		_confirm_left -= delta
		if _confirm_left <= 0.0:
			_update_new_game_text()


func _update_new_game_text() -> void:
	_new_game.text = "Emin misin? Bütün ilerleme silinir — tekrar bas" if _confirm_left > 0.0 else "Yeni oyun başlat"
	UiStyle.style_button(_new_game, "primary" if _confirm_left > 0.0 else "danger")


func _on_new_game() -> void:
	if _confirm_left > 0.0:
		_confirm_left = 0.0
		_update_new_game_text()
		new_game_requested.emit()
		return
	_confirm_left = 4.0
	_update_new_game_text()

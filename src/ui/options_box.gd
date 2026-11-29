## Görüntü ve ses ayarları (Ayarlar kartında ve Esc menüsünde ortak): tam ekran, grafik
## kalitesi (Dengeli / HD), ana ses, efektler, ortam sesi. Değişiklikler hemen uygulanır ve saklanır.
class_name OptionsBox
extends VBoxContainer

signal graphics_changed

var _quality_buttons: Array[Button] = []
var _scale_buttons: Array[Button] = []


func _init(with_sound := true) -> void:
	add_theme_constant_override("separation", 8)
	add_child(UiStyle.title("Görüntü", 17))
	var fs := CheckButton.new()
	fs.text = "Tam ekran"
	fs.button_pressed = GraphicsSettings.fullscreen
	fs.toggled.connect(func(on: bool) -> void:
		GraphicsSettings.fullscreen = on
		GraphicsSettings.apply_window()
		GraphicsSettings.save_cfg())
	add_child(fs)
	var qrow := HBoxContainer.new()
	qrow.add_theme_constant_override("separation", 6)
	var ql := UiStyle.label("Grafik", 14, UiStyle.TEXT)
	ql.custom_minimum_size = Vector2(70, 0)
	qrow.add_child(ql)
	for spec: Array in [["Dengeli", GraphicsSettings.Quality.BALANCED], ["HD", GraphicsSettings.Quality.HD]]:
		var qb := UiStyle.button(str(spec[0]), 13, "secondary")
		qb.custom_minimum_size = Vector2(96, 32)
		qb.set_meta("q", spec[1])
		qb.pressed.connect(func() -> void:
			GraphicsSettings.quality = qb.get_meta("q")
			GraphicsSettings.save_cfg()
			refresh()
			graphics_changed.emit())
		_quality_buttons.append(qb)
		qrow.add_child(qb)
	add_child(qrow)
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 6)
	var sl0 := UiStyle.label("Arayüz", 14, UiStyle.TEXT)
	sl0.custom_minimum_size = Vector2(70, 0)
	srow.add_child(sl0)
	for spec: Array in GraphicsSettings.UI_SCALES:
		var sb := UiStyle.button(str(spec[0]), 13, "secondary")
		sb.custom_minimum_size = Vector2(66, 32)
		sb.set_meta("s", spec[1])
		sb.pressed.connect(func() -> void:
			GraphicsSettings.ui_scale = sb.get_meta("s")
			GraphicsSettings.apply_ui_scale(get_tree())
			GraphicsSettings.save_cfg()
			refresh())
		_scale_buttons.append(sb)
		srow.add_child(sb)
	add_child(srow)
	if with_sound:
		add_child(UiStyle.title("Ses", 17))
		for spec: Array in [["Ana ses", "master"], ["Müzik", "music"], ["Efektler", "sfx"], ["Ortam", "ambience"]]:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			var l := UiStyle.label(str(spec[0]), 14, UiStyle.TEXT)
			l.custom_minimum_size = Vector2(70, 0)
			row.add_child(l)
			var sl := HSlider.new()
			sl.min_value = 0.0
			sl.max_value = 1.0
			sl.step = 0.05
			sl.value = Sfx.level(str(spec[1]))
			sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sl.custom_minimum_size = Vector2(160, 24)
			var key := str(spec[1])
			sl.value_changed.connect(func(v: float) -> void:
				Sfx.set_level(key, v))
			sl.drag_ended.connect(func(_c: bool) -> void:
				Sfx.save_cfg()
				Sfx.play("pick"))
			row.add_child(sl)
			add_child(row)
	refresh()


func refresh() -> void:
	for sb in _scale_buttons:
		UiStyle.style_button(sb, "primary" if is_equal_approx(float(sb.get_meta("s")), GraphicsSettings.ui_scale) else "secondary")
	for qb in _quality_buttons:
		UiStyle.style_button(qb, "primary" if qb.get_meta("q") == GraphicsSettings.quality else "secondary")

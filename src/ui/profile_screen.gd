## Yeni oyuncu ekranı: logo, oyuncunun adı, karakter seçimi (erkek/kadın, döner 3B önizleme) ve
## deponun adı. "Başla" ile `done` yayılır; ekran kapanınca oyun başlar.
class_name ProfileScreen
extends Control

signal done(player_name: String, gender: String, warehouse: String)

const LOGO := "res://assets/logo/kargola_mark.svg"

var _name: LineEdit
var _warehouse: LineEdit
var _gender := "male"
var _cards: Dictionary = {}          # gender -> Button
var _models: Array[Node3D] = []
var _warehouse_touched := false
var _start: Button


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.08, 0.09, 0.1, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var win := PanelContainer.new()
	add_child(win)
	var v := UiStyle.modal_shell(win, Vector2(620, 0), 28)
	v.add_theme_constant_override("separation", 16)

	# Logo ve karşılama
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	var logo := TextureRect.new()
	logo.texture = load(LOGO)
	logo.custom_minimum_size = Vector2(76, 76)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	head.add_child(logo)
	var hv := VBoxContainer.new()
	hv.alignment = BoxContainer.ALIGNMENT_CENTER
	hv.add_theme_constant_override("separation", 0)
	hv.add_child(UiStyle.label("Kargola", 34, UiStyle.TEXT, true))
	hv.add_child(UiStyle.caption("Deponu kur, siparişleri kapıya yetiştir."))
	head.add_child(hv)
	v.add_child(head)
	v.add_child(UiStyle.hsep())

	v.add_child(_field_label("ADIN"))
	_name = _line_edit("Adını yaz", Profile.MAX_NAME)
	_name.text_changed.connect(_on_name_changed)
	v.add_child(_name)

	v.add_child(_field_label("KARAKTERİN"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	for g: String in Profile.GENDERS:
		row.add_child(_character_card(g))
	v.add_child(row)

	v.add_child(_field_label("DEPONUN ADI"))
	_warehouse = _line_edit(Profile.DEFAULT_WAREHOUSE, Profile.MAX_WAREHOUSE)
	_warehouse.text_changed.connect(func(_t: String) -> void: _warehouse_touched = true)
	v.add_child(_warehouse)
	v.add_child(UiStyle.caption("Depo adı duvardaki tabelada ve üst barda yazar."))

	_start = UiStyle.button("Başla", 17, "primary")
	_start.custom_minimum_size = Vector2(0, 48)
	_start.pressed.connect(_on_start)
	v.add_child(_start)
	_name.text_submitted.connect(func(_t: String) -> void: _warehouse.grab_focus())
	_warehouse.text_submitted.connect(func(_t: String) -> void: _on_start())
	_select("male")


func open() -> void:
	visible = true
	_name.grab_focus.call_deferred()


func _process(delta: float) -> void:
	for m in _models:
		m.rotate_y(delta * 0.8)


func _field_label(t: String) -> Label:
	var l := UiStyle.label(t, 12, UiStyle.TEXT_DIM, true)
	return l


func _line_edit(placeholder: String, max_len: int) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = placeholder
	e.max_length = max_len
	e.custom_minimum_size = Vector2(0, 46)
	e.add_theme_font_override("font", UiStyle.font(500))
	e.add_theme_font_size_override("font_size", 17)
	e.add_theme_color_override("font_color", UiStyle.TEXT)
	e.add_theme_color_override("font_placeholder_color", Color(UiStyle.TEXT_DIM, 0.7))
	e.add_theme_color_override("caret_color", UiStyle.TEXT)
	e.add_theme_color_override("selection_color", Color(UiStyle.HAZARD, 0.5))
	var sb := UiStyle.card(10, 12, UiStyle.LINE, 2)
	e.add_theme_stylebox_override("normal", sb)
	var fsb := UiStyle.card(10, 12, UiStyle.DARK, 2)
	e.add_theme_stylebox_override("focus", fsb)
	return e


## Karakter kartı: döner 3B önizleme (kendi dünyasında küçük bir SubViewport) ve alt yazı.
func _character_card(g: String) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.custom_minimum_size = Vector2(0, 220)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_ALL
	b.tooltip_text = "Erkek karakter" if g == "male" else "Kadın karakter"
	b.pressed.connect(_select.bind(g))
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 8
	vb.offset_right = -8
	vb.offset_top = 8
	vb.offset_bottom = -10
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(vb)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(svc)
	var sv := SubViewport.new()
	sv.own_world_3d = true
	sv.transparent_bg = true
	sv.msaa_3d = Viewport.MSAA_4X
	svc.add_child(sv)
	var cam := Camera3D.new()
	cam.fov = 30.0
	cam.position = Vector3(0, 1.05, 3.2)
	cam.rotation_degrees.x = -6.0
	sv.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	sun.light_energy = 1.2
	sv.add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#FFE9D2")
	env.ambient_light_energy = 0.7
	var we := WorldEnvironment.new()
	we.environment = env
	sv.add_child(we)
	var person := Props.person(Color("#F28C28"), Props.HAZARD, g == "female")
	person.rotation_degrees.y = 200.0
	sv.add_child(person)
	_models.append(person)
	var cap := UiStyle.label("Erkek" if g == "male" else "Kadın", 16, UiStyle.TEXT, true)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(cap)
	_cards[g] = b
	return b


func _select(g: String) -> void:
	_gender = g
	for k: String in _cards:
		var b: Button = _cards[k]
		var on := k == g
		b.set_pressed_no_signal(on)
		var sb := UiStyle.card(14, 8, UiStyle.DARK if on else UiStyle.LINE, 3 if on else 1)
		sb.bg_color = Color("#FFF6E8") if on else UiStyle.BG_ROW
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			b.add_theme_stylebox_override(st, sb)


## Depo adına dokunulmadıysa addan öneri: "Ayşe" -> "Ayşe Kargo".
func _on_name_changed(t: String) -> void:
	if _warehouse_touched:
		return
	var n := Profile.clean(t, Profile.MAX_NAME)
	_warehouse.placeholder_text = (n.split(" ")[0] + " Kargo") if not n.is_empty() else Profile.DEFAULT_WAREHOUSE


func _on_start() -> void:
	var wh := _warehouse.text if not _warehouse.text.strip_edges().is_empty() else _warehouse.placeholder_text
	visible = false
	done.emit(_name.text, _gender, wh)

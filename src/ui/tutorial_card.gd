## Öğretici kartı: sağ üstte, üst barın altında. Adım sayacı, başlık, metin; elle geçilen adımlarda
## "Devam" düğmesi, her adımda "Öğreticiyi atla".
class_name TutorialCard
extends PanelContainer

signal next_pressed
signal skip_pressed

var _count: Label
var _title: Label
var _body: Label
var _next: Button
var _dots: HBoxContainer


func _init() -> void:
	visible = false
	add_theme_stylebox_override("panel", UiStyle.shadowed(UiStyle.panel(UiStyle.BG, 14, 0), 18))
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	offset_top = 76
	offset_right = -12
	custom_minimum_size = Vector2(360, 0)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 0)
	add_child(outer)
	outer.add_child(HazardStripe.make(5))
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 16)
	outer.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	m.add_child(v)
	var top := HBoxContainer.new()
	_count = UiStyle.label("", 12, UiStyle.TEXT_DIM, true)
	_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_count)
	_dots = HBoxContainer.new()
	_dots.add_theme_constant_override("separation", 4)
	_dots.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in Tutorial.step_count():
		var d := ColorRect.new()
		d.custom_minimum_size = Vector2(14, 5)
		d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_dots.add_child(d)
	top.add_child(_dots)
	v.add_child(top)
	_title = UiStyle.title("", 19)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_title)
	_body = UiStyle.label("", 15)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size = Vector2(328, 0)
	v.add_child(_body)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var skip := UiStyle.button("Öğreticiyi atla", 13, "ghost")
	skip.pressed.connect(func() -> void: skip_pressed.emit())
	row.add_child(skip)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp)
	_next = UiStyle.button("Devam", 15, "primary")
	_next.custom_minimum_size = Vector2(120, 40)
	_next.pressed.connect(func() -> void: next_pressed.emit())
	row.add_child(_next)
	v.add_child(row)


func show_step(gs: GameState) -> void:
	if not Tutorial.is_active(gs):
		visible = false
		return
	var st := Tutorial.current(gs)
	_count.text = "ÖĞRETİCİ · ADIM %d/%d" % [gs.tutorial_step + 1, Tutorial.step_count()]
	_title.text = Tutorial.fill(str(st["title"]), gs)
	_body.text = Tutorial.fill(str(st["text"]), gs)
	var manual := bool(st["manual"])
	_next.visible = manual
	_next.text = str(st.get("button", "Devam"))
	for i in _dots.get_child_count():
		(_dots.get_child(i) as ColorRect).color = UiStyle.DARK if i <= gs.tutorial_step else UiStyle.LINE
	visible = true
	reset_size()

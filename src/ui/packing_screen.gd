## Paketleme paneli: masaya yakın plan kamerayla birlikte ekranın altında açılır.
## Üst satırda başlık ve adımlar (Kutu seç → Bantla → Etiket yazdır → Banda koy),
## altta üç kart: sipariş içeriği · kutu seçimi · etiket ve işlem düğmeleri.
class_name PackingScreen
extends PanelContainer

signal finished(sent: bool)
signal changed

const STEPS: Array[String] = ["Kutu seç", "Bantla", "Etiket yazdır", "Banda koy"]

var state: GameState
var packing: Packing
var _sub: Label
var _steps: Array[Label] = []
var _contents: VBoxContainer
var _volume: Label
var _box_buttons: Dictionary[String, Button] = {}
var _tape: Button
var _label_btn: Button
var _send: Button
var _label_card: PanelContainer
var _label_preview: Label


func _init(game_state: GameState) -> void:
	state = game_state
	visible = false
	add_theme_stylebox_override("panel", UiStyle.shadowed(UiStyle.panel(UiStyle.BG, 16, 0), 24))
	set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	offset_left = 284
	offset_right = -12
	offset_bottom = -12
	offset_top = -12
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	clip_contents = true
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 0)
	add_child(outer)
	outer.add_child(HazardStripe.make(5))
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 14)
	outer.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	m.add_child(v)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	head.add_child(TopBar._center(Icon.make("box", 22)))
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", -2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(UiStyle.title("Paketleme masası", 20))
	_sub = UiStyle.label("", 13, UiStyle.TEXT_DIM, true)
	tv.add_child(_sub)
	head.add_child(tv)
	var steps := HBoxContainer.new()
	steps.add_theme_constant_override("separation", 6)
	steps.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for i in STEPS.size():
		var p := UiStyle.pill("%d  %s" % [i + 1, STEPS[i]], "muted", 13, 10)
		p.custom_minimum_size = Vector2(118, 0)
		p.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		steps.add_child(p)
		_steps.append(p)
	head.add_child(steps)
	var close := UiStyle.button("Vazgeç", 13, "ghost")
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(func() -> void: close_screen())
	head.add_child(close)
	v.add_child(head)


	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 12)
	v.add_child(cols)

	var left := _card(cols, "SİPARİŞ İÇERİĞİ")
	_contents = VBoxContainer.new()
	_contents.add_theme_constant_override("separation", 4)
	left.add_child(_contents)

	var mid := _card(cols, "KUTU")
	_volume = UiStyle.label("", 13, UiStyle.TEXT_DIM, true)
	mid.add_child(_volume)
	for b: Dictionary in state.data.boxes:
		var btn := UiStyle.button("", 14)
		btn.toggle_mode = true
		btn.custom_minimum_size = Vector2(0, 34)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var id: String = b["id"]
		btn.pressed.connect(func() -> void: _choose_box(id))
		mid.add_child(btn)
		_box_buttons[id] = btn

	var right := _card(cols, "ETİKET")
	_label_card = PanelContainer.new()
	_label_card.add_theme_stylebox_override("panel", UiStyle.card(8, 10, UiStyle.TEXT, 2))
	_label_card.custom_minimum_size = Vector2(0, 58)
	_label_preview = UiStyle.label("", 13, UiStyle.TEXT, true)
	_label_preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label_card.add_child(_label_preview)
	right.add_child(_label_card)
	_tape = UiStyle.button("Bantla", 14)
	_label_btn = UiStyle.button("Etiket yazdır", 14)
	_send = UiStyle.button("Banda koy", 14)
	var acts := HBoxContainer.new()
	acts.add_theme_constant_override("separation", 6)
	right.add_child(acts)
	for b: Button in [_tape, _label_btn, _send]:
		b.custom_minimum_size = Vector2(0, 38)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		acts.add_child(b)
	_tape.pressed.connect(_on_tape)
	_label_btn.pressed.connect(_on_label)
	_send.pressed.connect(_on_send)


func _card(parent: Container, title: String) -> VBoxContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiStyle.card(12, 12))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 6)
	card.add_child(c)
	c.add_child(UiStyle.caption(title))
	parent.add_child(card)
	return c


func open(p: Packing) -> void:
	packing = p
	visible = true
	refresh()


func close_screen() -> void:
	if packing != null:
		state.abort_packing(packing)
	packing = null
	visible = false
	finished.emit(false)


## Etkin adım: 0 kutu seç, 1 bantla, 2 etiket, 3 banda koy.
func _current_step() -> int:
	match packing.step:
		Packing.Step.EMPTY:
			return 0
		Packing.Step.BOX_SELECTED:
			return 1
		Packing.Step.TAPED:
			return 2
		_:
			return 3


func refresh() -> void:
	if packing == null:
		return
	var o := packing.order
	_sub.text = "%s · %s · %s · %s" % [o.display_code(), o.recipient, o.city, state.data.carriers[o.carrier_id]["name"]]
	var cur := _current_step()
	for i in _steps.size():
		var tone := "ok" if i < cur else ("dark" if i == cur else "muted")
		UiStyle.set_pill(_steps[i], ("✓ " if i < cur else "%d  " % (i + 1)) + STEPS[i], tone, 10)
	for c in _contents.get_children():
		c.queue_free()
	for pid: String in o.items:
		var have: int = state.player.cart.get(pid, 0)
		var need: int = o.items[pid]
		var ok := have >= need
		var h := HBoxContainer.new()
		var n := UiStyle.label("%d × %s" % [need, state.data.products[pid]["name"]], 14, UiStyle.TEXT, true)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(n)
		h.add_child(UiStyle.pill("✓" if ok else "%d/%d" % [mini(have, need), need], "ok" if ok else "bad", 12))
		_contents.add_child(h)
	var vol := o.volume(state.data)
	_volume.text = "İçerik hacmi %.1f L" % vol
	var rec := packing.recommended()
	var locked := packing.step >= Packing.Step.TAPED
	for b: Dictionary in state.data.boxes:
		var id: String = b["id"]
		var btn := _box_buttons[id]
		var fits := Packing.box_fits(state.data, id, vol)
		btn.text = "%s · %.0f L · %d ₺%s" % [b["name"], float(b["volume"]), int(b["cost"]), "   ★ Önerilen" if id == rec else ""]
		btn.disabled = not fits or locked
		btn.tooltip_text = "" if fits else "İçerik bu kutuya sığmıyor"
		btn.set_pressed_no_signal(packing.box_id == id)
	var auto_tape := Automation.TAPE in state.automation
	var auto_label := Automation.LABEL in state.automation
	_tape.text = "Bantla ⚙" if auto_tape else "Bantla"
	_label_btn.text = "Etiket ⚙" if auto_label else "Etiket yazdır"
	_tape.tooltip_text = "Bant makinesi kutu seçilince bantlar" if auto_tape else ""
	_label_btn.tooltip_text = "Etiket otomatı etiketleyip banda koyar" if auto_label else ""
	_tape.disabled = packing.step != Packing.Step.BOX_SELECTED
	_label_btn.disabled = packing.step != Packing.Step.TAPED
	_send.disabled = packing.step != Packing.Step.LABELED
	UiStyle.style_button(_tape, "primary" if cur == 1 else "secondary")
	UiStyle.style_button(_label_btn, "primary" if cur == 2 else "secondary")
	UiStyle.style_button(_send, "primary" if cur == 3 else "secondary")
	var lt := packing.label_text()
	_label_preview.text = lt if lt != "" else "Etiket henüz yazdırılmadı"
	_label_preview.add_theme_color_override("font_color", UiStyle.TEXT if lt != "" else UiStyle.TEXT_DIM)
	changed.emit()


func _choose_box(id: String) -> void:
	packing.select_box(id)
	if Automation.assist_packing(state, packing):
		changed.emit()   # sahnedeki kutu kapanıp etiketlensin
		packing = null
		visible = false
		finished.emit(true)
		return
	refresh()


func _on_tape() -> void:
	packing.tape()
	refresh()


func _on_label() -> void:
	packing.print_label()
	refresh()


func _on_send() -> void:
	if state.put_on_conveyor(packing):
		packing = null
		visible = false
		finished.emit(true)

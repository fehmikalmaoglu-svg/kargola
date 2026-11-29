## Paketleme ekranı. Sol: sipariş içeriği ve sepet karşılaştırması · orta: kutu boyu ·
## sağ: paketleme adımları (Bantla → Etiket bas → Banda koy) ve etiket önizlemesi.
class_name PackingScreen
extends PanelContainer

signal finished(sent: bool)

var state: GameState
var packing: Packing
var _title: Label
var _contents: VBoxContainer
var _volume: Label
var _box_buttons: Dictionary[String, Button] = {}
var _tape: Button
var _label_btn: Button
var _send: Button
var _label_preview: Label


func _init(game_state: GameState) -> void:
	state = game_state
	add_theme_stylebox_override("panel", UiStyle.panel(Color(0.12, 0.13, 0.15, 0.97), 8, 16))
	set_anchors_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	custom_minimum_size = Vector2(780, 340)
	visible = false

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	add_child(v)
	_title = UiStyle.label("", 20, UiStyle.ACCENT)
	v.add_child(_title)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 24)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(cols)

	var left := _column(cols, "Sipariş / Sepet")
	_contents = VBoxContainer.new()
	left.add_child(_contents)

	var mid := _column(cols, "Kutu boyu")
	_volume = UiStyle.label("", 14, UiStyle.TEXT_DIM)
	mid.add_child(_volume)
	for b: Dictionary in state.data.boxes:
		var btn := UiStyle.button("", 15)
		btn.toggle_mode = true
		btn.custom_minimum_size = Vector2(0, 40)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var id: String = b["id"]
		btn.pressed.connect(func() -> void: _choose_box(id))
		mid.add_child(btn)
		_box_buttons[id] = btn

	var right := _column(cols, "Adımlar")
	_tape = UiStyle.button("1. Bantla", 16)
	_label_btn = UiStyle.button("2. Etiket bas", 16)
	_send = UiStyle.button("3. Banda koy", 16)
	for b: Button in [_tape, _label_btn, _send]:
		b.custom_minimum_size = Vector2(0, 40)
		right.add_child(b)
	_tape.pressed.connect(_on_tape)
	_label_btn.pressed.connect(_on_label)
	_send.pressed.connect(_on_send)
	_label_preview = UiStyle.label("", 14)
	_label_preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(_label_preview)

	var close := UiStyle.button("Kapat", 14)
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	close.pressed.connect(func() -> void: close_screen())
	v.add_child(close)


func _column(parent: Container, title: String) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.add_theme_constant_override("separation", 6)
	c.add_child(UiStyle.label(title, 16))
	parent.add_child(c)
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


func refresh() -> void:
	if packing == null:
		return
	var o := packing.order
	_title.text = "Paketleme — #%d  %s, %s" % [o.id, o.recipient, o.city]
	for c in _contents.get_children():
		c.queue_free()
	for pid: String in o.items:
		var have: int = state.player.cart.get(pid, 0)
		var ok := have >= o.items[pid]
		_contents.add_child(UiStyle.label("%s  %d/%d %s" % [state.data.products[pid]["name"], mini(have, o.items[pid]), o.items[pid], "✓" if ok else "✗"],
			15, UiStyle.OK if ok else UiStyle.BAD))
	var vol := o.volume(state.data)
	_volume.text = "İçerik hacmi: %.1f L" % vol
	var rec := packing.recommended()
	var locked := packing.step >= Packing.Step.TAPED
	for b: Dictionary in state.data.boxes:
		var id: String = b["id"]
		var btn := _box_buttons[id]
		var fits := Packing.box_fits(state.data, id, vol)
		btn.text = "%s · %.0f L · ₺%d%s" % [b["name"], float(b["volume"]), int(b["cost"]), "   ★ Önerilen" if id == rec else ""]
		btn.disabled = not fits or locked
		btn.tooltip_text = "" if fits else "İçerik bu kutuya sığmıyor"
		btn.set_pressed_no_signal(packing.box_id == id)
	_tape.disabled = packing.step != Packing.Step.BOX_SELECTED
	_label_btn.disabled = packing.step != Packing.Step.TAPED
	_send.disabled = packing.step != Packing.Step.LABELED
	var lt := packing.label_text()
	_label_preview.text = "Etiket:\n" + lt if lt != "" else ""


func _choose_box(id: String) -> void:
	packing.select_box(id)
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

## "Depo yönetimi" penceresi: Stok · Otomasyon · Raflar · Depo ve seviye sekmeleri tek pencerede.
class_name ManagementWindow
extends PanelContainer

signal closed

const TAB_NAMES: Array[String] = ["Stok", "Otomasyon", "Raflar", "Depo ve seviye", "Çalışanlar", "Reklam", "Ar-Ge", "Yeni ürün", "Kargo firmaları", "Sözleşmeler", "Yatırımlar"]

var state: GameState
var tabs: Array[Control] = []
var current := 0
var _tab_buttons: Array[Button] = []
var _wraps: Array[ScrollContainer] = []   # her sekme kaydırılabilir kapta: sığmayan içerik kesilmez
var _summary: Label


func _init(game_state: GameState, tab_panels: Array[Control]) -> void:
	state = game_state
	tabs = tab_panels
	var sb := UiStyle.shadowed(UiStyle.panel(UiStyle.BG, 16, 0), 24)
	add_theme_stylebox_override("panel", sb)
	set_anchors_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	# Taban çözünürlük 1920×1080 (stretch "expand"): pencere her ekranda sığar, üst çubuğun altında kalır.
	custom_minimum_size = Vector2(1280, 720)
	clip_contents = true
	visible = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	add_child(v)
	v.add_child(HazardStripe.make(6))
	var body := MarginContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "bottom"]:
		body.add_theme_constant_override("margin_" + side, 18)
	body.add_theme_constant_override("margin_top", 12)
	v.add_child(body)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 12)
	body.add_child(bv)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	head.add_child(TopBar._center(Icon.make("house", 20)))
	var t := UiStyle.title("Depo yönetimi", 20)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	_summary = UiStyle.label("", 13, UiStyle.TEXT_DIM, true)
	head.add_child(_summary)
	var close := UiStyle.button("", 14)
	close.custom_minimum_size = Vector2(36, 36)
	close.tooltip_text = "Kapat (Esc)"
	var ci := Icon.make("close", 14)
	ci.set_anchors_preset(Control.PRESET_CENTER)
	ci.position = Vector2(-7, -7)
	close.add_child(ci)
	close.pressed.connect(close_window)
	head.add_child(close)
	bv.add_child(head)

	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 6)
	for i in TAB_NAMES.size():
		var b := UiStyle.button(TAB_NAMES[i], 14)
		b.custom_minimum_size = Vector2(0, 36)
		b.toggle_mode = true
		b.pressed.connect(show_tab.bind(i))
		tab_row.add_child(b)
		_tab_buttons.append(b)
	bv.add_child(tab_row)

	var content := Control.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bv.add_child(content)
	for p in tabs:
		var wrap := ScrollContainer.new()
		wrap.set_anchors_preset(Control.PRESET_FULL_RECT)
		wrap.visible = false
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.size_flags_vertical = Control.SIZE_EXPAND_FILL
		wrap.add_child(p)
		content.add_child(wrap)
		_wraps.append(wrap)


func open(tab: int = -1) -> void:
	visible = true
	show_tab(current if tab < 0 else tab)


func close_window() -> void:
	if visible:
		visible = false
		for k in tabs.size():
			tabs[k].visible = false
			_wraps[k].visible = false
		closed.emit()


func show_tab(i: int) -> void:
	current = i
	for k in tabs.size():
		tabs[k].visible = k == i and visible
		_wraps[k].visible = k == i and visible
		if k == i:
			_wraps[k].scroll_vertical = 0
		UiStyle.style_button(_tab_buttons[k], "primary" if k == i else "secondary")
		_tab_buttons[k].set_pressed_no_signal(k == i)
	refresh()


func refresh() -> void:
	if not visible:
		return
	_summary.text = "Seviye %d · Kasa %s ₺" % [state.level, TopBar._thousands(state.money)]
	var p := tabs[current]
	if p.has_method("refresh"):
		p.call("refresh")

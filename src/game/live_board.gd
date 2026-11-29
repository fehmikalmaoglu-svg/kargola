## Ofisin salona bakan duvarındaki canlı sipariş panosu. Bir SubViewport'ta çizilen arayüz,
## sahnede ekran yüzeyine doku olarak basılır: en acil 5 açık sipariş (geciken en üstte),
## günün sayıları ve iki firmanın sıradaki kamyon saati.
class_name LiveBoard
extends Node3D

const PX := Vector2i(860, 520)
const BG := Color("#0E1A2B")
const DIM := Color("#7F93AE")
const GOLD := Color("#FFD27A")
const RED := Color("#FF8A7D")
const COLS: Array[int] = [96, 0, 110, 150, 90]    # 0: kalan genişliği doldurur
const STATUS := {
	"late": ["GECİKTİ", Color("#FF8A7D"), Color("#FF6B5B")],
	"new": ["YENİ", Color("#C9CED6"), Color("#8C929B")],
	"ready": ["HAZIR", Color("#FFD27A"), Color("#FFD27A")],
	"pick": ["TOPLANIYOR", Color("#B5D2FF"), Color("#7FB2FF")],
	"pack": ["PAKETLENİYOR", Color("#D9BEFF"), Color("#C9A0FF")],
}

var state: GameState
var size_m := Vector2(3.2, 1.94)
var _clock: Label
var _rows: Array[Dictionary] = []
var _empty: Label
var _stat_values: Array[Label] = []
var _stat_titles: Array[Label] = []


func _init(game_state: GameState) -> void:
	state = game_state


func _ready() -> void:
	var root := make_screen(self, PX, size_m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	root.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	var dot := ColorRect.new()
	dot.color = Color("#3DDC84")
	dot.custom_minimum_size = Vector2(12, 12)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(dot)
	head.add_child(_text("CANLI SİPARİŞLER", 24, Color.WHITE))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	_clock = _text("", 24, GOLD)
	head.add_child(_clock)
	v.add_child(head)
	var titles := ["SİPARİŞ", "ALICI", "KARGO", "DURUM", "KALAN"]
	var th := HBoxContainer.new()
	for i in titles.size():
		var l := _text(titles[i], 13, DIM)
		_col(l, i)
		th.add_child(l)
	v.add_child(_pad(th, 10, 0))
	for i in 5:
		var panel := PanelContainer.new()
		var h := HBoxContainer.new()
		panel.add_child(h)
		var cells: Array[Label] = []
		for k in 5:
			var l := _text("", 17, Color.WHITE)
			_col(l, k)
			h.add_child(l)
			cells.append(l)
		v.add_child(panel)
		_rows.append({"panel": panel, "cells": cells})
	_empty = _text("Açık sipariş yok", 18, DIM)
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_empty)
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(fill)
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 10)
	for i in 4:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _box(Color(1, 1, 1, 0.07), Color(0, 0, 0, 0), 6))
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 0)
		card.add_child(cv)
		var t := _text("", 12, DIM)
		var val := _text("", 26, Color.WHITE)
		cv.add_child(t)
		cv.add_child(val)
		_stat_titles.append(t)
		_stat_values.append(val)
		stats.add_child(card)
	v.add_child(stats)
	refresh()


## Bir SubViewport ve onu gösteren ekran yüzeyi (çerçeveli) kurar; içine yerleştirilecek kenar
## boşluklu kökü döner. Yüzey yerel +z yönüne bakar.
static func make_screen(parent: Node3D, px: Vector2i, size_m: Vector2, pad := 18) -> MarginContainer:
	var vp := SubViewport.new()
	vp.size = px
	vp.disable_3d = true
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	parent.add_child(vp)
	var bg := ColorRect.new()
	bg.color = BG
	bg.size = Vector2(px)
	vp.add_child(bg)
	var m := MarginContainer.new()
	m.theme = UiStyle.theme()
	m.size = Vector2(px)
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, pad)
	vp.add_child(m)
	var quad := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = size_m
	quad.mesh = qm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = vp.get_texture()
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	quad.material_override = mat
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.name = "Screen"
	quad.position.z = 0.012
	parent.add_child(quad)
	Props.box(parent, Vector3(size_m.x + 0.1, size_m.y + 0.1, 0.05), Color("#22252A"), Vector3(0, 0, -0.02))
	return m


static func _text(t: String, size: int, c: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.add_theme_font_override("font", UiStyle.bold_font())
	l.clip_text = true
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


static func _box(bg: Color, edge: Color, radius: int, left := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = edge
	sb.border_width_left = left
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


func _col(l: Label, i: int) -> void:
	if COLS[i] == 0:
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.custom_minimum_size.x = 120
	else:
		l.custom_minimum_size.x = COLS[i]
	if i == COLS.size() - 1:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _pad(c: Control, h: int, v: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", h)
	m.add_theme_constant_override("margin_right", h)
	m.add_theme_constant_override("margin_top", v)
	m.add_theme_constant_override("margin_bottom", v)
	m.add_child(c)
	return m


## Siparişin panodaki durumu: STATUS anahtarı.
static func status_key(o: Order, now: int) -> String:
	if o.is_late(now):
		return "late"
	match o.status:
		Order.Status.PICKING:
			return "pick"
		Order.Status.PACKING:
			return "pack"
	return "ready" if o.is_staged() and o.total_units() > 0 else "new"


static func left_text(m: int) -> String:
	var a := absi(m)
	return "%s%d:%02d" % ["−" if m < 0 else "", a / 60, a % 60]


## Panoda görünen siparişler: teslim edilmemiş ve henüz rampaya inmemiş, en acil 5 tane.
static func open_orders(s: GameState, limit := 5) -> Array[Order]:
	var out: Array[Order] = []
	for o in s.sorted_orders():
		if o.status == Order.Status.DELIVERED or o.status == Order.Status.AT_RAMP:
			continue
		out.append(o)
		if out.size() >= limit:
			break
	return out


func refresh() -> void:
	if _clock == null:
		return
	var now := state.clock.minute
	_clock.text = "Gün %d · %s" % [state.clock.day(), state.clock.time_text()]
	var list := open_orders(state)
	var blink := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)
	for i in _rows.size():
		var r := _rows[i]
		var panel: PanelContainer = r["panel"]
		panel.visible = i < list.size()
		if not panel.visible:
			continue
		var o := list[i]
		var key := status_key(o, now)
		var st: Array = STATUS[key]
		var bg := Color(0.75, 0.22, 0.17, 0.18 + 0.17 * blink) if key == "late" else Color(1, 1, 1, 0.05)
		panel.add_theme_stylebox_override("panel", _box(bg, st[2], 4, 5))
		var cells: Array[Label] = []
		cells.assign(r["cells"])
		var ccol: Color = Building.CARRIER_COLORS.get(o.carrier_id, Color.WHITE)
		cells[0].text = o.display_code()
		cells[1].text = "%s · %s" % [o.recipient, o.city]
		cells[1].add_theme_color_override("font_color", Color("#DDE5F0"))
		cells[2].text = str(state.data.carriers[o.carrier_id]["name"]).get_slice(" ", 0)
		cells[2].add_theme_color_override("font_color", ccol.lightened(0.35))
		cells[3].text = st[0]
		cells[3].add_theme_color_override("font_color", st[1])
		var left := o.remaining_minutes(now)
		cells[4].text = left_text(left)
		cells[4].add_theme_color_override("font_color", RED if left < 0 else (GOLD if left < 60 else Color.WHITE))
	_empty.visible = list.is_empty()
	var late := 0
	for o: Order in state.orders.values():
		if o.status != Order.Status.DELIVERED and o.is_late(now):
			late += 1
	_stat_titles[0].text = "BUGÜN GÖNDERİLEN"
	_stat_values[0].text = str(int(state.day_stats.get("delivered", 0)))
	_stat_titles[1].text = "GECİKEN"
	_stat_values[1].text = str(late)
	_stat_values[1].add_theme_color_override("font_color", RED if late > 0 else Color.WHITE)
	var carriers := state.unlocked_carriers()
	for k in 2:
		var t := _stat_titles[2 + k]
		var val := _stat_values[2 + k]
		if k >= carriers.size():
			t.text = ""
			val.text = ""
			continue
		var cid: String = carriers[k]
		t.text = "%s KAMYONU" % str(state.data.carriers[cid]["name"]).get_slice(" ", 0).to_upper()
		t.add_theme_color_override("font_color", (Building.CARRIER_COLORS.get(cid, DIM) as Color).lightened(0.35))
		var nxt := state.next_pickup(cid)
		val.text = "%s · %s" % [UiStyle.clock_text(nxt), left_text(nxt - now)] if nxt >= 0 else "yarın"

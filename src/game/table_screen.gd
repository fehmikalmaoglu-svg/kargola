## Paketleme masasındaki küçük ekran: seçili ya da paketlenen siparişin kodu, firması, kalan
## süresi, kalemleri (sepette/masada olanlar ✓), önerilen kutu ve sıradaki adım. Seçili sipariş
## yokken bekleme alanında hazır sepet sayısını gösterir. Yüzey yerel +z yönüne bakar.
class_name TableScreen
extends Node3D

const PX := Vector2i(412, 330)
const DIM := Color("#7F93AE")
const GOLD := Color("#FFD27A")
const GREEN := Color("#3DDC84")

var state: GameState
var size_m := Vector2(0.62, 0.5)
var _busy: VBoxContainer
var _idle: VBoxContainer
var _code: Label
var _carrier: Label
var _timer: Label
var _who: Label
var _items: Array[Label] = []
var _box: Label
var _next: Label
var _next_panel: PanelContainer
var _ready_count: Label


func _init(game_state: GameState) -> void:
	state = game_state


func _ready() -> void:
	var root := LiveBoard.make_screen(self, PX, size_m, 16)
	var stack := Control.new()
	root.add_child(stack)
	_busy = VBoxContainer.new()
	_busy.set_anchors_preset(Control.PRESET_FULL_RECT)
	_busy.add_theme_constant_override("separation", 7)
	stack.add_child(_busy)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	_code = LiveBoard._text("", 24, Color.WHITE)
	head.add_child(_code)
	_carrier = LiveBoard._text("", 13, Color("#0E1A2B"))
	_carrier.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_carrier)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	_timer = LiveBoard._text("", 18, GOLD)
	head.add_child(_timer)
	_busy.add_child(head)
	_who = LiveBoard._text("", 15, Color("#C9D4E3"))
	_busy.add_child(_who)
	for i in 4:
		var l := LiveBoard._text("", 16, Color.WHITE)
		_busy.add_child(l)
		_items.append(l)
	_box = LiveBoard._text("", 16, Color.WHITE)
	var bp := PanelContainer.new()
	bp.add_theme_stylebox_override("panel", LiveBoard._box(Color(1.0, 0.82, 0.48, 0.15), Color(0, 0, 0, 0), 5))
	bp.add_child(_box)
	_busy.add_child(bp)
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_busy.add_child(fill)
	_next_panel = PanelContainer.new()
	_next = LiveBoard._text("", 18, Color("#0E1A2B"))
	_next_panel.add_child(_next)
	_busy.add_child(_next_panel)

	_idle = VBoxContainer.new()
	_idle.set_anchors_preset(Control.PRESET_FULL_RECT)
	_idle.alignment = BoxContainer.ALIGNMENT_CENTER
	_idle.add_theme_constant_override("separation", 10)
	stack.add_child(_idle)
	for spec: Array in [["PAKETLEME MASASI", 14, DIM], ["Sipariş bekleniyor", 24, Color.WHITE]]:
		var l := LiveBoard._text(spec[0], spec[1], spec[2])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_idle.add_child(l)
	_ready_count = LiveBoard._text("", 16, GOLD)
	_ready_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_idle.add_child(_ready_count)
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	refresh(null)


## packing: masada açık paketleme (yoksa null; o zaman oyuncunun seçili siparişi gösterilir).
func refresh(packing: Packing) -> void:
	if _busy == null:
		return
	var o: Order = packing.order if packing != null else state.active_order()
	_busy.visible = o != null
	_idle.visible = o == null
	if o == null:
		var n := 0
		for x: Order in state.orders.values():
			if x.status == Order.Status.NEW and x.is_staged() and x.total_units() > 0:
				n += 1
		_ready_count.text = "Bekleme alanında hazır: %d" % n if n > 0 else "Soldaki panelden bir sipariş seç"
		return
	var now := state.clock.minute
	var data := state.data
	var col: Color = Building.CARRIER_COLORS.get(o.carrier_id, Color.WHITE)
	_code.text = o.display_code()
	_carrier.text = str(data.carriers[o.carrier_id]["name"]).get_slice(" ", 0).to_upper()
	_carrier.add_theme_stylebox_override("normal", LiveBoard._box(col.lightened(0.35), Color(0, 0, 0, 0), 4))
	var left := o.remaining_minutes(now)
	_timer.text = LiveBoard.left_text(left)
	_timer.add_theme_color_override("font_color", LiveBoard.RED if left < 0 else GOLD)
	_who.text = "%s · %s" % [o.recipient, o.city]
	var pids: Array[String] = []
	pids.assign(o.items.keys())
	var all_in := true
	for i in _items.size():
		var l := _items[i]
		l.visible = i < pids.size()
		if not l.visible:
			continue
		var pid := pids[i]
		var need: int = o.items[pid]
		var have: int = int(state.player.cart.get(pid, 0)) + int(o.staged.get(pid, 0))
		var ok := packing != null or have >= need
		all_in = all_in and ok
		l.text = "%s  %d × %s" % ["✓" if ok else "·", need, data.products[pid]["name"]]
		l.add_theme_color_override("font_color", GREEN if ok else Color("#C9D4E3"))
	var rec := Packing.recommended_box(data, o.volume(data))
	var box_name := "sığan kutu yok"
	for b: Dictionary in data.boxes:
		if b["id"] == rec:
			box_name = "%s · %d L" % [b["name"], int(float(b["volume"]))]
	_box.text = "KUTU   %s" % box_name
	var step := "Raflardan topla"
	if packing != null:
		match packing.step:
			Packing.Step.EMPTY:
				step = "Kutu seç"
			Packing.Step.BOX_SELECTED:
				step = "Bantla"
			Packing.Step.TAPED:
				step = "Etiket bas"
			_:
				step = "Banda koy"
	elif all_in:
		step = "Masada paketle"
	_next.text = "SIRADAKİ   %s" % step
	_next_panel.add_theme_stylebox_override("panel", LiveBoard._box(GREEN if packing != null or all_in else GOLD, Color(0, 0, 0, 0), 5))

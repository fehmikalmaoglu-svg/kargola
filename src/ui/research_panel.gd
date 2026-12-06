## "Ar-Ge" sekmesi: üç dallı araştırma ağacı. Her dal yukarıdan aşağı sırayla açılır; bir anda tek araştırma
## yürür, bedel başta ödenir, araştırma birkaç gün sonra bir sabah biter (Research).
class_name ResearchPanel
extends PanelContainer

signal message(text: String)

const STATUS_PILLS := {
	"done": ["TAMAMLANDI", "ok"], "active": ["SÜRÜYOR", "info"], "available": ["BAŞLATILABİLİR", "dark"],
	"money": ["PARA YETMİYOR", "warn"], "busy": ["BEKLİYOR", "muted"], "locked": ["KİLİTLİ", "muted"],
	"level": ["SEVİYE", "muted"],
}

var state: GameState
var _status: Label
var _columns: HBoxContainer


func _init(game_state: GameState) -> void:
	state = game_state
	visible = false
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 10)
	scroll.add_child(root)
	root.add_child(UiStyle.title("Araştırma ve geliştirme", 16))
	var intro := UiStyle.label("Kalıcı iyileştirmeler. Bir anda tek araştırma yürür; bedel başta ödenir, araştırma birkaç gün sonra sabah biter. Her dal yukarıdan aşağı açılır.", 13, UiStyle.TEXT_DIM, true)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(intro)
	_status = UiStyle.label("", 13, UiStyle.BLUE, true)
	root.add_child(_status)
	_columns = HBoxContainer.new()
	_columns.add_theme_constant_override("separation", 12)
	root.add_child(_columns)
	refresh()


func refresh() -> void:
	var need := state.data.bal_int("research_level")
	if not Research.is_unlocked(state):
		_status.text = "Ar-Ge seviye %d'de açılır." % need
		_status.add_theme_color_override("font_color", UiStyle.WARN)
	elif state.research_active != "":
		_status.text = "Sürüyor: %s · %d gün kaldı" % [str(Research.info(state.data, state.research_active)["name"]), state.research_days_left]
		_status.add_theme_color_override("font_color", UiStyle.BLUE)
	else:
		_status.text = "Şu anda araştırma yok. %d / %d tamamlandı." % [state.research_done.size(), state.data.research.size()]
		_status.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	for child in _columns.get_children():
		_columns.remove_child(child)
		child.queue_free()
	for branch: String in Research.BRANCHES:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 8)
		col.add_child(UiStyle.label(str(Research.BRANCH_NAMES[branch]).to_upper(), 12, UiStyle.TEXT_DIM, true))
		for node: Dictionary in Research.branch_nodes(state.data, branch):
			col.add_child(_card(node))
		_columns.add_child(col)


func _card(node: Dictionary) -> Control:
	var id := str(node["id"])
	var st := Research.status(state, id)
	var card := PanelContainer.new()
	var border := UiStyle.OK if st == "done" else (UiStyle.BLUE if st == "active" else UiStyle.LINE)
	card.add_theme_stylebox_override("panel", UiStyle.card(10, 10, border, 2 if st in ["done", "active"] else 1))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)
	var head := HBoxContainer.new()
	var name_l := UiStyle.label(str(node["name"]), 14, UiStyle.TEXT, true)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.add_child(name_l)
	var pill_info: Array = STATUS_PILLS.get(st, ["", "muted"])
	var pill_text := str(pill_info[0])
	if st == "level":
		pill_text = "SEVİYE %d" % maxi(int(node.get("level", 1)), state.data.bal_int("research_level"))
	elif st == "active":
		pill_text = "%d GÜN KALDI" % state.research_days_left
	head.add_child(UiStyle.pill(pill_text, str(pill_info[1]), 11))
	v.add_child(head)
	var desc := UiStyle.label(str(node.get("desc", "")), 12, UiStyle.TEXT_DIM)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(desc)
	if st == "locked":
		var req := Research.info(state.data, str(node.get("requires", "")))
		v.add_child(UiStyle.label("Önce: %s" % str(req.get("name", "?")), 12, UiStyle.WARN))
	if st != "done":
		var row := HBoxContainer.new()
		var cost := UiStyle.label("%s ₺ · %d gün" % [TopBar._thousands(int(node.get("price", 0))), int(node.get("days", 1))], 12, UiStyle.TEXT, true)
		cost.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(cost)
		if st != "active":
			var b := UiStyle.button("Başlat", 12, "primary" if st == "available" else "secondary")
			b.disabled = st != "available"
			b.pressed.connect(_start.bind(id))
			row.add_child(b)
		v.add_child(row)
	return card


func _start(id: String) -> void:
	var r := Research.start(state, id)
	match r:
		"ok": message.emit("Araştırma başladı: %s (%d gün)" % [str(Research.info(state.data, id)["name"]), state.research_days_left])
		"money": message.emit("Araştırma için kasada yeterli para yok")
		"busy": message.emit("Önce yürüyen araştırma bitsin")
		"level": message.emit("Bu araştırma için seviyen yetmiyor")
		"locked": message.emit("Önce bu daldaki önceki araştırmayı bitir")
		_: message.emit("Araştırma başlatılamadı")
	refresh()

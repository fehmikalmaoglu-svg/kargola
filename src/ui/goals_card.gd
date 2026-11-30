## Günün hedefleri kartı: sağ üstte, üst barın altında. Her hedefte durum (✓ tamam, ✗ kaçtı),
## ilerleme ve ödül. Öğretici sürerken gizlenir (aynı yeri kullanır). Tıklamaları geçirir.
class_name GoalsCard
extends PanelContainer

var state: GameState
var _rows: VBoxContainer
var _shown_key := ""


func _init(game_state: GameState) -> void:
	state = game_state
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", UiStyle.shadowed(UiStyle.panel(UiStyle.BG, 12, 12), 10))
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	offset_top = 76
	offset_right = -12
	custom_minimum_size = Vector2(290, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)
	v.add_child(UiStyle.caption("GÜNÜN HEDEFLERİ"))
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 6)
	_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_rows)


func refresh() -> void:
	visible = not state.goals.is_empty() and state.tutorial_step < 0
	if not visible:
		return
	# Yalnızca değişince yeniden kur (her karede çağrılabilir).
	var key := var_to_str([state.goals, state.day_stats.get("delivered", 0), state.day_stats.get("income", 0)])
	if key == _shown_key:
		return
	_shown_key = key
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	for g: Dictionary in state.goals:
		_rows.add_child(_row(g))
	reset_size()


func _row(g: Dictionary) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon: Icon
	var tone := UiStyle.TEXT
	if g["done"]:
		icon = Icon.make("check", 16, UiStyle.OK)
		tone = UiStyle.OK
	elif g["failed"]:
		icon = Icon.make("close", 14, UiStyle.BAD)
		tone = UiStyle.TEXT_DIM
	else:
		icon = Icon.make("star", 14, Color("#F2B01E"))
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(icon)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(UiStyle.label(DailyGoals.title(g), 14, tone, true))
	var sub := "Tamamlandı · " + DailyGoals.reward_text(g) if g["done"] else (
		"Kaçtı" if g["failed"] else DailyGoals.progress_text(state.day_stats, g) + " · " + DailyGoals.reward_text(g))
	v.add_child(UiStyle.label(sub, 12, UiStyle.TEXT_DIM))
	h.add_child(v)
	return h

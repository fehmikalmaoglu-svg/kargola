## Sarı-siyah ikaz şeridi (üst barın altı, pencere başlıkları).
class_name HazardStripe
extends Control

const STEP := 12.0


static func make(height: float = 6.0) -> HazardStripe:
	var h := HazardStripe.new()
	h.custom_minimum_size = Vector2(0, height)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.clip_contents = true
	return h


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	var h := size.y
	draw_rect(Rect2(Vector2.ZERO, size), UiStyle.DARK)
	var x := -h
	var i := 0
	while x < size.x + h:
		if i % 2 == 0:
			draw_colored_polygon(PackedVector2Array([Vector2(x, h), Vector2(x + h, 0), Vector2(x + h + STEP, 0), Vector2(x + STEP, h)]), UiStyle.HAZARD)
		x += STEP
		i += 1

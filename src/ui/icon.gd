## Basit vektör simgeler (emoji ya da görsel dosya yerine çizim). Boyut custom_minimum_size'dır.
class_name Icon
extends Control

var kind := "box"
var color := UiStyle.TEXT
var fill := Color(0, 0, 0, 0)


static func make(icon_kind: String, px: int = 18, c: Color = UiStyle.TEXT, fill_color := Color(0, 0, 0, 0)) -> Icon:
	var i := Icon.new()
	i.kind = icon_kind
	i.color = c
	i.fill = fill_color
	i.custom_minimum_size = Vector2(px, px)
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return i


func set_kind(k: String) -> void:
	if k != kind:
		kind = k
		queue_redraw()


func _p(x: float, y: float) -> Vector2:
	# 0..1 birimden piksele
	return Vector2(x, y) * size


func _line(pts: Array, w: float = 1.7, closed := false) -> void:
	var arr := PackedVector2Array()
	for p: Vector2 in pts:
		arr.append(_p(p.x, p.y))
	if closed:
		arr.append(arr[0])
	draw_polyline(arr, color, w * size.x / 18.0, true)


func _poly(pts: Array, c: Color) -> void:
	var arr := PackedVector2Array()
	for p: Vector2 in pts:
		arr.append(_p(p.x, p.y))
	draw_colored_polygon(arr, c)


func _circle(cx: float, cy: float, r: float, c: Color, filled := true, w := 1.7) -> void:
	if filled:
		draw_circle(_p(cx, cy), r * size.x, c)
	else:
		draw_arc(_p(cx, cy), r * size.x, 0, TAU, 32, c, w * size.x / 18.0, true)


func _draw() -> void:
	var V := func(x: float, y: float) -> Vector2: return Vector2(x, y)
	match kind:
		"box":
			_poly([V.call(.14, .32), V.call(.5, .14), V.call(.86, .32), V.call(.86, .72), V.call(.5, .9), V.call(.14, .72)], Color("#D9A15B"))
			color = Color("#8A5A22")
			_line([V.call(.14, .32), V.call(.5, .14), V.call(.86, .32), V.call(.86, .72), V.call(.5, .9), V.call(.14, .72)], 1.4, true)
			_line([V.call(.14, .32), V.call(.5, .5), V.call(.86, .32)], 1.4)
			_line([V.call(.5, .5), V.call(.5, .9)], 1.4)
		"coin":
			_circle(.5, .5, .42, Color("#F2C230"))
			_circle(.5, .5, .42, Color("#B5891A"), false, 1.4)
			color = Color("#8A6512")
			_line([V.call(.42, .3), V.call(.42, .7)], 1.6)
			_line([V.call(.42, .3), V.call(.62, .3)], 1.6)
			_line([V.call(.42, .5), V.call(.6, .5)], 1.6)
		"star":
			var pts: Array = []
			for i in 10:
				var a := -PI / 2 + i * PI / 5
				var r := 0.48 if i % 2 == 0 else 0.2
				pts.append(V.call(0.5 + cos(a) * r, 0.53 + sin(a) * r))
			_poly(pts, color)
		"clock":
			_circle(.5, .5, .4, color, false)
			_line([V.call(.5, .27), V.call(.5, .5), V.call(.66, .62)], 1.7)
		"list":
			for y in [.25, .5, .75]:
				_circle(.16, y, .06, color)
				_line([V.call(.33, y), V.call(.86, y)], 1.7)
		"pause":
			_poly([V.call(.22, .15), V.call(.4, .15), V.call(.4, .85), V.call(.22, .85)], color)
			_poly([V.call(.6, .15), V.call(.78, .15), V.call(.78, .85), V.call(.6, .85)], color)
		"house":
			_line([V.call(.1, .42), V.call(.5, .12), V.call(.9, .42), V.call(.9, .88), V.call(.1, .88)], 1.6, true)
			_line([V.call(.32, .88), V.call(.32, .6), V.call(.68, .6), V.call(.68, .88)], 1.6)
		"speaker", "speaker_off":
			_line([V.call(.14, .38), V.call(.32, .38), V.call(.55, .2), V.call(.55, .8), V.call(.32, .62), V.call(.14, .62)], 1.6, true)
			if kind == "speaker":
				draw_arc(_p(.55, .5), .22 * size.x, -0.9, 0.9, 12, color, 1.6 * size.x / 18.0, true)
				draw_arc(_p(.55, .5), .36 * size.x, -0.9, 0.9, 12, color, 1.6 * size.x / 18.0, true)
			else:
				_line([V.call(.68, .36), V.call(.92, .64)], 1.6)
				_line([V.call(.92, .36), V.call(.68, .64)], 1.6)
		"gear":
			_circle(.5, .5, .15, color, false)
			for i in 8:
				var a := i * TAU / 8
				_line([V.call(.5 + cos(a) * .27, .5 + sin(a) * .27), V.call(.5 + cos(a) * .42, .5 + sin(a) * .42)], 1.8)
			_circle(.5, .5, .27, color, false, 1.5)
		"close":
			_line([V.call(.22, .22), V.call(.78, .78)], 1.9)
			_line([V.call(.78, .22), V.call(.22, .78)], 1.9)
		"check":
			_line([V.call(.18, .52), V.call(.42, .74), V.call(.84, .28)], 2.0)
		"wave":    # Martı
			_circle(.5, .5, .5, fill)
			color = Color.WHITE
			draw_arc(_p(.36, .56), .14 * size.x, PI, TAU, 10, color, 1.6 * size.x / 18.0, true)
			draw_arc(_p(.64, .56), .14 * size.x, PI, TAU, 10, color, 1.6 * size.x / 18.0, true)
		"tree":    # Çınar
			_circle(.5, .5, .5, fill)
			color = Color.WHITE
			_line([V.call(.5, .2), V.call(.74, .58), V.call(.26, .58)], 1.5, true)
			_line([V.call(.5, .58), V.call(.5, .8)], 1.5)
		"bolt":    # 3. firma
			_circle(.5, .5, .5, fill)
			color = Color.WHITE
			_line([V.call(.56, .18), V.call(.36, .54), V.call(.56, .54), V.call(.44, .84)], 1.6)
		"warn":
			_poly([V.call(.5, .1), V.call(.92, .86), V.call(.08, .86)], color)
			color = Color.WHITE
			_line([V.call(.5, .38), V.call(.5, .6)], 1.8)
			_circle(.5, .72, .05, Color.WHITE)
		"build":
			_line([V.call(.18, .82), V.call(.6, .4)], 2.0)
			_line([V.call(.5, .2), V.call(.8, .5), V.call(.66, .64), V.call(.36, .34)], 1.6, true)
		"people":
			_circle(.36, .32, .14, color, false, 1.5)
			_line([V.call(.12, .84), V.call(.14, .66), V.call(.36, .54), V.call(.58, .66), V.call(.6, .84)], 1.5)
			_circle(.7, .36, .11, color, false, 1.4)
			_line([V.call(.66, .56), V.call(.86, .64), V.call(.9, .8)], 1.4)
		"save":
			_line([V.call(.16, .14), V.call(.72, .14), V.call(.86, .28), V.call(.86, .86), V.call(.16, .86)], 1.6, true)
			_line([V.call(.32, .14), V.call(.32, .36), V.call(.66, .36), V.call(.66, .14)], 1.4)
		"download", "upload":
			var up := kind == "upload"
			_line([V.call(.5, .14 if not up else .66), V.call(.5, .66 if not up else .14)], 1.7)
			_line([V.call(.3, .46 if not up else .34), V.call(.5, .66 if not up else .14), V.call(.7, .46 if not up else .34)], 1.7)
			_line([V.call(.16, .7), V.call(.16, .86), V.call(.84, .86), V.call(.84, .7)], 1.6)

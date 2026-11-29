## Arayüz için ortak renkler ve küçük yapıcılar.
class_name UiStyle
extends RefCounted

const BG := Color(0.11, 0.12, 0.14, 0.92)
const BG_ROW := Color(0.17, 0.18, 0.21, 1.0)
const BG_ROW_ACTIVE := Color(0.22, 0.27, 0.20, 1.0)
const ACCENT := Color("#f2a33a")
const TEXT_DIM := Color(1, 1, 1, 0.62)
const OK := Color("#7cd67c")
const WARN := Color("#f2c94c")
const BAD := Color("#ef6b5b")

const STATUS_COLORS := {
	"Yeni": Color("#9ecbff"),
	"Toplanıyor": Color("#f2c94c"),
	"Paketleniyor": Color("#f2a33a"),
	"Rampada": Color("#b99cff"),
	"Teslim edildi": Color("#7cd67c"),
	"Gecikti": Color("#ef6b5b"),
}


static func panel(bg: Color = BG, radius: int = 6, pad: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	return sb


static func label(text: String = "", size: int = 15, color: Color = Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func button(text: String, size: int = 15) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return b


static func minutes_text(m: int) -> String:
	var sign := "-" if m < 0 else ""
	m = absi(m)
	return "%s%d:%02d" % [sign, m / 60, m % 60]


static func clock_text(abs_minute: int) -> String:
	var m := abs_minute % GameClock.MINUTES_PER_DAY
	return "%02d:%02d" % [m / 60, m % 60]

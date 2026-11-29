## Arayüz teması ve küçük yapıcılar. Açık tema: krem zemin, beyaz kartlar, koyu vurgu,
## sarı-siyah ikaz şeridi (tasarım: Claude Design "Kargola — Arayüz tasarımı").
class_name UiStyle
extends RefCounted

const BG := Color("#FBF7EE")          # panel zemini (krem)
const BG_ROW := Color("#FFFFFF")      # kart
const BG_ROW_ACTIVE := Color("#FFFFFF")
const BG_SOFT := Color("#F3EDE0")     # bilgi kutusu
const LINE := Color("#E6DECF")
const TEXT := Color("#1F2328")
const TEXT_DIM := Color("#5F646B")
const DARK := Color("#22252A")        # birincil düğme, seçili durum
const ACCENT := Color("#1F2328")      # başlıklar
const HAZARD := Color("#F2C230")
const OK := Color("#23704A")
const WARN := Color("#9A5A0C")
const BAD := Color("#C0392B")
const BLUE := Color("#2459B0")

## Durum rozeti renkleri: [yazı, zemin]
const BADGES := {
	"Yeni": [Color("#5F646B"), Color("#F1EEE7")],
	"Toplanıyor": [Color("#2459B0"), Color("#E3ECFB")],
	"Paketleniyor": [Color("#9A5A0C"), Color("#FBEBD3")],
	"Masada hazır": [Color("#9A5A0C"), Color("#FBEBD3")],
	"Rampada": [Color("#6B3FA0"), Color("#EEE5F8")],
	"Teslim edildi": [Color("#23704A"), Color("#DFF1E6")],
	"Gecikti": [Color("#C0392B"), Color("#F8E1DE")],
	"ok": [Color("#23704A"), Color("#DFF1E6")],
	"warn": [Color("#9A5A0C"), Color("#FBEBD3")],
	"bad": [Color("#C0392B"), Color("#F8E1DE")],
	"info": [Color("#2459B0"), Color("#E3ECFB")],
	"muted": [Color("#5F646B"), Color("#EFE8D9")],
	"dark": [Color("#FFFFFF"), Color("#22252A")],
}
## Eski kodla uyum: durum adı -> yazı rengi
const STATUS_COLORS := {
	"Yeni": Color("#5F646B"),
	"Toplanıyor": Color("#2459B0"),
	"Paketleniyor": Color("#9A5A0C"),
	"Rampada": Color("#6B3FA0"),
	"Teslim edildi": Color("#23704A"),
	"Gecikti": Color("#C0392B"),
}

static var _bold: FontVariation
static var _theme: Theme


static var _fonts: Dictionary = {}
const FONT_PATH := "res://assets/fonts/Rubik.ttf"


## Rubik (değişken ağırlıklı) yazı tipi: weight 300..900. Dosya yoksa motorun varsayılanı.
static func font(weight: int = 400) -> Font:
	if _fonts.has(weight):
		return _fonts[weight]
	var base := load(FONT_PATH) as Font
	var f := FontVariation.new()
	f.base_font = base if base != null else ThemeDB.fallback_font
	if base != null:
		f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	else:
		f.variation_embolden = 0.75 if weight >= 600 else 0.0
	_fonts[weight] = f
	return f


static func bold_font() -> Font:
	if _bold == null:
		_bold = font(600) as FontVariation
	return _bold


static func panel(bg: Color = BG, radius: int = 12, pad: int = 10, border: Color = Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	if border.a > 0.0:
		sb.border_color = border
		sb.set_border_width_all(1)
	return sb


## Beyaz, ince çerçeveli kart.
static func card(radius: int = 11, pad: int = 10, border: Color = LINE, width: int = 1) -> StyleBoxFlat:
	var sb := panel(BG_ROW, radius, pad)
	sb.border_color = border
	sb.set_border_width_all(width)
	return sb


static func shadowed(sb: StyleBoxFlat, size: int = 14) -> StyleBoxFlat:
	sb.shadow_color = Color(0.1, 0.1, 0.05, 0.18)
	sb.shadow_size = size
	sb.shadow_offset = Vector2(0, 5)
	return sb


static func label(text: String = "", size: int = 15, color: Color = TEXT, bold: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if bold:
		l.add_theme_font_override("font", bold_font())
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func title(text: String, size: int = 18) -> Label:
	return label(text, size, TEXT, true)


## Küçük büyük harfli başlık ("KASA").
static func caption(text: String, color: Color = TEXT_DIM) -> Label:
	return label(text, 10, color, true)


## kind: "secondary" (beyaz), "primary" (koyu), "ghost" (çerçevesiz), "danger" (kırmızı yazı)
static func button(text: String, size: int = 15, kind: String = "secondary") -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_font_override("font", bold_font())
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	style_button(b, kind)
	return b


static func style_button(b: Button, kind: String) -> void:
	var normal: StyleBoxFlat
	var hover: StyleBoxFlat
	var pressed := panel(DARK, 9, 0)
	var disabled := panel(Color("#F4F0E7"), 9, 0, LINE)
	var fg := TEXT
	match kind:
		"primary":
			normal = panel(DARK, 9, 0)
			hover = panel(Color("#3A3E45"), 9, 0)
			fg = Color.WHITE
		"ghost":
			normal = panel(Color(0, 0, 0, 0), 8, 0)
			hover = panel(Color("#EFE8D9"), 8, 0)
		_:
			normal = panel(BG_ROW, 9, 0, LINE)
			hover = panel(Color("#F7F2E8"), 9, 0, Color("#D8CEBB"))
	for sb: StyleBoxFlat in [normal, hover, pressed, disabled]:
		sb.content_margin_left = 12
		sb.content_margin_right = 12
		sb.content_margin_top = 5
		sb.content_margin_bottom = 5
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("hover_pressed", pressed)
	b.add_theme_stylebox_override("disabled", disabled)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", BAD if kind == "danger" else fg)
	b.add_theme_color_override("font_hover_color", BAD if kind == "danger" else fg)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_hover_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color("#9A9EA4"))


## Renkli yuvarlak rozet. tone: BADGES anahtarı.
static func pill(text: String, tone: String = "muted", size: int = 12, radius: int = 999) -> Label:
	var l := label(text, size, TEXT, true)
	set_pill(l, text, tone, radius)
	return l


static func set_pill(l: Label, text: String, tone: String, radius: int = 999) -> void:
	var c: Array = BADGES.get(tone, BADGES["muted"])
	l.text = text
	l.add_theme_color_override("font_color", c[0])
	var sb := panel(c[1], mini(radius, 12), 0)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	l.add_theme_stylebox_override("normal", sb)


## Kalan süreye göre rozet tonu.
static func time_tone(minutes_left: int) -> String:
	if minutes_left < 30:
		return "bad"
	if minutes_left < 90:
		return "warn"
	return "ok"


static func hsep() -> HSeparator:
	var s := HSeparator.new()
	var sb := StyleBoxLine.new()
	sb.color = LINE
	sb.thickness = 1
	s.add_theme_stylebox_override("separator", sb)
	return s


## Ortadaki pencerelerin ortak kabuğu: krem zemin, gölge, üstte ikaz şeridi.
## Pencereyi biçimlendirir, içeriğin ekleneceği kutuyu döndürür.
static func modal_shell(win: PanelContainer, min_size: Vector2, pad: int = 20) -> VBoxContainer:
	win.add_theme_stylebox_override("panel", shadowed(panel(BG, 16, 0), 24))
	win.set_anchors_preset(Control.PRESET_CENTER)
	win.grow_horizontal = Control.GROW_DIRECTION_BOTH
	win.grow_vertical = Control.GROW_DIRECTION_BOTH
	win.custom_minimum_size = min_size
	win.clip_contents = true
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 0)
	win.add_child(outer)
	outer.add_child(HazardStripe.make(6))
	var m := MarginContainer.new()
	m.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, pad)
	outer.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	m.add_child(v)
	return v


## Bütün arayüze uygulanan tema: OptionButton, açılır menü, kaydırma çubuğu, ilerleme çubuğu, ipucu.
static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = font(400)
	t.set_color("font_color", "Label", TEXT)
	for cls in ["Button", "OptionButton"]:
		var n := panel(BG_ROW, 8, 0, LINE)
		var h := panel(Color("#F7F2E8"), 8, 0, Color("#D8CEBB"))
		var d := panel(Color("#F4F0E7"), 8, 0, LINE)
		for sb: StyleBoxFlat in [n, h, d]:
			sb.content_margin_left = 10
			sb.content_margin_right = 10
			sb.content_margin_top = 4
			sb.content_margin_bottom = 4
		t.set_stylebox("normal", cls, n)
		t.set_stylebox("hover", cls, h)
		t.set_stylebox("pressed", cls, h)
		t.set_stylebox("disabled", cls, d)
		t.set_stylebox("focus", cls, StyleBoxEmpty.new())
		t.set_color("font_color", cls, TEXT)
		t.set_color("font_hover_color", cls, TEXT)
		t.set_color("font_pressed_color", cls, TEXT)
		t.set_color("font_disabled_color", cls, Color("#9A9EA4"))
	var pm := panel(BG_ROW, 8, 6, LINE)
	t.set_stylebox("panel", "PopupMenu", shadowed(pm, 8))
	t.set_stylebox("hover", "PopupMenu", panel(Color("#EFE8D9"), 6, 4))
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_color("font_hover_color", "PopupMenu", TEXT)
	var tip := panel(BG_ROW, 8, 8, LINE)
	t.set_stylebox("panel", "TooltipPanel", shadowed(tip, 6))
	t.set_color("font_color", "TooltipLabel", TEXT)
	var bg := panel(Color("#EFE8D9"), 3, 0)
	var fill := panel(Color("#2F6FD6"), 3, 0)
	t.set_stylebox("background", "ProgressBar", bg)
	t.set_stylebox("fill", "ProgressBar", fill)
	var grab := panel(Color("#CFC5B2"), 4, 0)
	var track := panel(Color(0, 0, 0, 0), 4, 0)
	for cls in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", cls, track)
		t.set_stylebox("grabber", cls, grab)
		t.set_stylebox("grabber_highlight", cls, grab)
		t.set_stylebox("grabber_pressed", cls, grab)
	var sep := StyleBoxLine.new()
	sep.color = LINE
	t.set_stylebox("separator", "HSeparator", sep)
	_theme = t
	return t


static func minutes_text(m: int) -> String:
	var sign := "-" if m < 0 else ""
	m = absi(m)
	return "%s%d:%02d" % [sign, m / 60, m % 60]


## "2 sa 15 dk" / "45 dk" / "gecikti 10 dk"
static func duration_text(m: int) -> String:
	if m < 0:
		return "gecikti %s" % duration_text(-m)
	if m >= 60:
		return "%d sa %02d dk" % [m / 60, m % 60]
	return "%d dk" % m


static func clock_text(abs_minute: int) -> String:
	var m := abs_minute % GameClock.MINUTES_PER_DAY
	return "%02d:%02d" % [m / 60, m % 60]

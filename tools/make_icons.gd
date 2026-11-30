## Logodan uygulama simgelerini üretir: icon.png (256 px, Godot pencere simgesi) ve
## installer/kargola.ico (16–256 px; exe, kısayollar ve kurulum). Logo değişince bir kez çalıştır:
## godot --headless --path . --script res://tools/make_icons.gd
extends SceneTree

const BIG := "res://assets/logo/kargola_icon.svg"
const SMALL := "res://assets/logo/kargola_icon_small.svg"   # 32 px ve altı: bantsız, kalın çizgi
const SIZES := [16, 24, 32, 48, 64, 128, 256]


func _initialize() -> void:
	var pngs: Array[PackedByteArray] = []
	for s: int in SIZES:
		var img := _render(SMALL if s <= 32 else BIG, s)
		pngs.append(img.save_png_to_buffer())
		if s == 256:
			img.save_png(ProjectSettings.globalize_path("res://icon.png"))
	_write_ico(ProjectSettings.globalize_path("res://installer/kargola.ico"), pngs)
	print("icon.png ve kargola.ico yazıldı")
	quit(0)


## SVG'yi 120 px tabanından istenen boya ölçekleyerek çizer.
func _render(path: String, px: int) -> Image:
	var img := Image.new()
	var err := img.load_svg_from_string(FileAccess.get_file_as_string(path), px / 120.0)
	assert(err == OK, "SVG okunamadı: " + path)
	if img.get_width() != px:
		img.resize(px, px, Image.INTERPOLATE_LANCZOS)
	return img


## ICO: başlık + her boy için dizin girdisi + PNG verileri (Vista ve sonrası PNG girdilerini okur).
func _write_ico(path: String, pngs: Array[PackedByteArray]) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_16(0)
	f.store_16(1)
	f.store_16(pngs.size())
	var offset := 6 + 16 * pngs.size()
	for i in pngs.size():
		var s: int = SIZES[i]
		f.store_8(0 if s >= 256 else s)
		f.store_8(0 if s >= 256 else s)
		f.store_8(0)
		f.store_8(0)
		f.store_16(1)
		f.store_16(32)
		f.store_32(pngs[i].size())
		f.store_32(offset)
		offset += pngs[i].size()
	for p in pngs:
		f.store_buffer(p)
	f.close()

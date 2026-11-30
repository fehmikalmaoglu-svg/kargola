## Görüntü ayarları: tam ekran ve grafik kalitesi. user://settings.cfg dosyasında saklanır.
## Dengeli: FXAA, 4K gölge, ekran uzayı yansıması kapalı. HD: 4x MSAA, 8K yumuşak gölge,
## yansıma ve yüksek kaliteli ortam gölgelemesi (SSAO), 16x doku süzme. Dolaylı ışık (SSIL)
## ikisinde de açık: Dengeli'de düşük, HD'de orta kalite (yarım çözünürlük).
class_name GraphicsSettings
extends RefCounted

enum Quality { BALANCED, HD }

const PATH := "user://settings.cfg"

static var fullscreen := false
static var quality := Quality.HD
## Arayüz ölçeği (yalnızca 2B arayüz; 3B sahne tam çözünürlükte kalır).
const UI_SCALES := [["Küçük", 0.75], ["Orta", 0.85], ["Büyük", 1.0]]
static var ui_scale := 0.85


static func load_cfg() -> void:
	var cf := ConfigFile.new()
	if cf.load(PATH) == OK:
		fullscreen = bool(cf.get_value("display", "fullscreen", false))
		quality = int(cf.get_value("display", "quality", Quality.HD)) as Quality
		ui_scale = float(cf.get_value("display", "ui_scale", ui_scale))


static func save_cfg() -> void:
	var cf := ConfigFile.new()
	cf.load(PATH)   # ses ayarları da aynı dosyada: korunur
	cf.set_value("display", "fullscreen", fullscreen)
	cf.set_value("display", "quality", int(quality))
	cf.set_value("display", "ui_scale", ui_scale)
	cf.save(PATH)


static func apply_ui_scale(tree: SceneTree) -> void:
	tree.root.content_scale_factor = ui_scale


static func apply_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)


## Kaliteyi sahneye uygular (ortam, güneş ve görüntü alanı).
static func apply_quality(vp: Viewport, env: Environment, sun: DirectionalLight3D) -> void:
	var hd := quality == Quality.HD
	vp.msaa_3d = Viewport.MSAA_4X if hd else Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if hd else Viewport.SCREEN_SPACE_AA_FXAA
	vp.anisotropic_filtering_level = Viewport.ANISOTROPY_16X if hd else Viewport.ANISOTROPY_4X
	if env != null:
		env.ssr_enabled = hd
		env.ssao_enabled = true
		env.glow_enabled = true
		env.ssil_enabled = true   # dolaylı ışık: renkli yüzeyler çevresine hafif renk sektirir
	RenderingServer.environment_set_ssil_quality(
		RenderingServer.ENV_SSIL_QUALITY_MEDIUM if hd else RenderingServer.ENV_SSIL_QUALITY_LOW, true, 0.5, 2, 50, 300)
	RenderingServer.directional_shadow_atlas_set_size(8192 if hd else 4096, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(
		RenderingServer.SHADOW_QUALITY_SOFT_HIGH if hd else RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	RenderingServer.environment_set_ssao_quality(
		RenderingServer.ENV_SSAO_QUALITY_HIGH if hd else RenderingServer.ENV_SSAO_QUALITY_MEDIUM, true, 0.5, 2, 50, 300)
	if sun != null:
		sun.shadow_blur = 1.5 if hd else 1.0

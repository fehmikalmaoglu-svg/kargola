## Depo sahnesi: GameState'i gösterir ve oyuncu girdisini ona iletir.
## Oyun kuralı burada değil, src/core içindedir.
extends Node3D

const CATEGORY_COLORS := {
	"electronics": Color("#4f7cac"),
	"home": Color("#c9844f"),
	"stationery": Color("#6aa56a"),
}
const CARRIER_COLORS := Building.CARRIER_COLORS
const COLOR_GRID := Color(0, 0, 0, 0.05)
const COLOR_CARTON := Color("#c8a06a")
## Masadan doğuya giden yatay bandın ekseni (z) ve ayırıcı omurgasının ekseni (x).
const BELT_Z := 11.5
const SPINE_X := 15.5
const AUTOSAVE_SECONDS := 120.0
const MAX_QUEUED_WORLD_CLICKS := 12
const TUTORIAL := "Soldaki panelden bir siparişte \"Hazırla\"ya bas, sonra raflardan ürünleri topla."

var state: GameState
var data: GameData
var grid: WarehouseGrid

var _cam: IsoCamera
var _visuals: Dictionary[int, Node3D] = {}
var _floor_root: Node3D
var _player_node: Node3D
var _player_body: Node3D
var _cart_node: Node3D
var _carton_node: Node3D
var _building: Building
var _board: LiveBoard
var _table_screen: TableScreen
var _anim_time := 0.0
var _receiving_count := -1
var _hover: MeshInstance3D
var _sun: DirectionalLight3D
var _fill: DirectionalLight3D
var _env: Environment
var _sky_mat: ProceduralSkyMaterial
var _sky_minute := -1          # gök renkleri en son hangi oyun dakikasında güncellendi
var _shadow_view := -1.0       # gölge mesafesi en son hangi kamera yakınlığına göre ayarlandı
var _aisles: Node3D
var _aisles_dirty := true
var _outlined := -1                  # fare altında dış çizgisi çizilen nesne
var _outline_mat: ShaderMaterial
var _packages: Dictionary[int, Node3D] = {}  # bant üstündeki paketler
var _ramp_counts: Dictionary[String, int] = {}
var _ramp_loading: Dictionary[String, bool] = {}   # kamyon yüklerken rampa görseli donuk kalır
var _truck_jobs: Array[Dictionary] = []
var _truck_dispatching := false
var _truck_exit_right := true
const PICKER_LANE_OFFSET := 0.2   # iki toplayıcı robotun koridordaki şerit kayması (m)
var _picker_routes: Dictionary = {}   # toplayıcı robot anahtarı -> {"key": iş anahtarı, "route": hücreler}

var _pending := {}           # vardığında yapılacak iş: {"type": "pick"|"pack", "id": int}
var _queued_world_clicks: Array[Dictionary] = []
var _speed_before_pause := 1
var _ui_timer := 0.0

var _top_bar: TopBar
var _orders: OrderPanel
var _orders_toggle: Button
var _orders_quick: Button
var _table_quick: Button
var _stock: StockPanel
var _automation_panel: AutomationPanel
var _robot_nodes: Dictionary[String, Node3D] = {}    # "picker"/"packer"/"tape"/"label" -> düğüm
var _packing: PackingScreen
var _pack_view: PackView
var _report: DayReport
var _modal: ColorRect
var _message: Label
var _tooltip: Label
var _message_timer := 0.0
var _depot: DepotPanel
var _settings: SettingsPanel
var _pause: PauseMenu
var _speed_before_menu := 1
var _last_pack_step := -1
var _management: ManagementWindow
var _rack_tab: RackTab
var _worker_panel: WorkerPanel
var _marketing_panel: MarketingPanel
var _research_panel: ResearchPanel
var _launch_panel: LaunchPanel
var _carrier_panel: CarrierPanel
var _corporate_panel: CorporatePanel
var _investments_panel: InvestmentsPanel
var _info: InfoDialog
var _info_queue: Array[Dictionary] = []
var _upgrade_dialog: UpgradeDialog
var _upgrade_speed := -1   # yükseltme penceresi açılınca durdurulan hız
var _upgrade_pending := false   # bilgi penceresi kapanınca yükseltme penceresi açılacak
var _info_speed := -1          # bilgi penceresi açılırken durdurulan hız
var _save_io: SaveIO
var _autosave_timer := AUTOSAVE_SECONDS
var _startup_message := ""
var _profile_screen: ProfileScreen
var _tutorial_card: TutorialCard
var _goals_card: GoalsCard
var _profile_speed := -1       # profil ekranı açılırken durdurulan hız


func _ready() -> void:
	add_child(Sfx.new())   # önce: sonra eklenen her düğme tık sesi alır
	get_window().title = "Kargola — %s" % BuildInfo.text()
	InputSetup.ensure()
	data = GameData.load_default()
	var away := _create_state()
	grid = state.grid
	_save_io = SaveIO.new()
	_save_io.imported.connect(_on_imported)
	_save_io.exported.connect(_on_exported)
	add_child(_save_io)

	_build_environment()
	_cam = IsoCamera.new()
	_cam.name = "IsoCamera"
	_cam.bounds = Rect2(Vector2(-12, -9), Vector2(grid.size) + Vector2(22, 17))   # otopark ve kamyon sahası dahil
	_cam.position = Vector3(11.5, 0, 7.0)
	_cam.yaw_deg = 340.0
	add_child(_cam)
	_cam.set_view_size(14.0)
	_building = Building.new()
	_building.name = "Building"
	add_child(_building)
	_building.setup(state)
	_floor_root = Node3D.new()
	add_child(_floor_root)
	_aisles = Node3D.new()
	_aisles.name = "Aisles"
	add_child(_aisles)
	_rebuild_floor()
	for id: int in grid.objects:
		_refresh_visual(id)
	_build_player()
	_build_markers()
	_build_ui()
	_building.update_walls(_cam.yaw_deg, 0.0)
	_refresh_ui()
	# Soldaki sipariş paneli depoyu örtmesin: depoyu ekranın sağına al.
	_cam.pan_pixels(Vector2(120, 0))
	_show_message(_startup_message, 6.0)
	if not state.profile.is_set():
		_open_profile()
	else:
		_tutorial_card.show_step(state)
	if not away.is_empty():
		_queue_info("Sen yokken", Offline.report_text(state, away))
	if state.clock.day_over:
		state.events.append({"type": "day_over", "day": state.clock.day()})
	# Hemen kaydet: çevrimdışı kazanç ikinci kez sayılmasın, yeni/aktarılan oyun kalıcı olsun.
	_save_now()


## Açılışta oyun durumu: yeni oyun isteği > içe aktarılan dosya > otomatik kayıt > yeni oyun.
## Otomatik kayıttan açılınca "sen yokken" raporunu döner (yoksa boş sözlük).
func _create_state() -> Dictionary:
	var seed_value := int(Time.get_unix_time_from_system())
	if SaveIO.pending_new_game:
		SaveIO.pending_new_game = false
		state = GameState.new_game(data, seed_value)
		_startup_message = "Yeni oyun başladı"
		return {}
	if SaveIO.pending_text != "":
		var imp := SaveGame.parse(data, SaveIO.pending_text)
		SaveIO.pending_text = ""
		if imp["ok"]:
			state = imp["state"]
			_startup_message = "Kayıt dosyası yüklendi"
			return {}
	var r := SaveIO.load_local(data)
	if r["ok"]:
		state = r["state"]
		_startup_message = "Kayıt yüklendi" + (" (yedekten)" if r.get("from_backup", false) else "")
		var rep := Offline.apply(state, SaveIO.now() - int(r["saved_at"]))
		return rep if int(rep["seconds"]) >= Offline.MIN_SECONDS else {}
	state = GameState.new_game(data, seed_value)
	_startup_message = "" if r.get("missing", false) else "Kayıt okunamadı, yeni oyun başladı (%s)" % r["error"]
	return {}


# --- Ortam ve zemin ---------------------------------------------------------------

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#9DB8C9")
	# Ortam ışığı gökten gelir (gölgede kalan yerler gökyüzü tonunu alır, metaller gökü yansıtır);
	# arka plan düz renk kalır. Gök renkleri gün ışığıyla birlikte değişir (_update_daylight).
	_sky_mat = ProceduralSkyMaterial.new()
	_sky_mat.ground_bottom_color = Color("#6E6358")
	_sky_mat.sun_angle_max = 20.0
	var sky := Sky.new()
	sky.sky_material = _sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color("#FFE4C4")
	env.ambient_light_sky_contribution = 0.65   # kalan %35 sıcak düz renk: iç mekân soğumasın
	env.ambient_light_energy = 0.3
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ssil_enabled = true
	env.ssil_radius = 4.0
	env.ssil_intensity = 0.9
	env.ssil_sharpness = 0.98
	env.ssil_normal_rejection = 1.0
	# AgX: parlak alanlarda beyaza patlamadan yumuşak geçiş, daha doğal renk
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.18
	env.adjustment_contrast = 1.08
	env.ssr_enabled = true
	env.ssr_max_steps = 48
	env.ssr_fade_in = 0.2
	env.ssr_fade_out = 1.5
	env.ssr_depth_tolerance = 0.3
	# Sis kapalı: ortografik kamera uzakta durduğu için bütün sahneyi beyazlatıyordu.
	env.fog_enabled = false
	env.fog_light_color = Color("#9DB8C9")
	env.fog_density = 0.004
	_env = env
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -38, 0)
	sun.light_color = Color("#FFE9CC")
	sun.light_energy = 0.9
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.9
	sun.shadow_blur = 1.5
	sun.directional_shadow_max_distance = 70.0
	sun.directional_shadow_blend_splits = true   # gölge katmanları arasında ani geçiş olmasın
	add_child(sun)
	_sun = sun
	# Karşı yönden gölgesiz, hafif serin dolgu ışığı: gölgede kalan yerler okunur kalsın.
	_fill = DirectionalLight3D.new()
	_fill.rotation_degrees = Vector3(-55, 150, 0)
	_fill.light_color = Color("#DCE6FF")
	_fill.light_energy = 0.14
	_fill.shadow_enabled = false
	add_child(_fill)
	GraphicsSettings.load_cfg()
	GraphicsSettings.apply_window()
	GraphicsSettings.apply_ui_scale(get_tree())
	GraphicsSettings.apply_quality(get_viewport(), _env, _sun)
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
uniform vec4 color : source_color = vec4(1.0, 0.78, 0.2, 1.0);
uniform float grow = 0.035;
void vertex() { VERTEX += NORMAL * grow; }
void fragment() { ALBEDO = color.rgb; }
"""
	_outline_mat = ShaderMaterial.new()
	_outline_mat.shader = sh


static func _mat(c: Color, unshaded := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


static func _box(size: Vector3, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = _mat(c)
	mi.mesh = bm
	return mi


func _rebuild_floor() -> void:
	for ch in _floor_root.get_children():
		ch.queue_free()
	# Yalnızca açık bölgeler döşenir; kilitli genişleme alanı dışarıda çimenli arsa olarak görünür.
	var rects: Array[Rect2i] = []
	for z: Dictionary in grid.zones:
		if bool(z["unlocked"]):
			rects.append(z["rect"])
	if rects.is_empty():
		rects.append(Rect2i(Vector2i.ZERO, grid.size))
	# Cilalı beton: dokulu (4 m'de bir tekrar), hafif parlak; ekran uzayı yansıması lambaları yansıtır.
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color("#FFF8EE")
	fm.albedo_texture = load("res://assets/textures/concrete.png") as Texture2D
	fm.uv1_world_triplanar = true
	fm.uv1_triplanar = true
	fm.uv1_scale = Vector3(0.25, 0.25, 0.25)
	fm.roughness = 0.42
	fm.metallic_specular = 0.6
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_LINES, _mat(COLOR_GRID, true))
	for r in rects:
		var plane := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(r.size)
		pm.material = fm
		plane.mesh = pm
		plane.position = Vector3(r.position.x + r.size.x * 0.5, 0, r.position.y + r.size.y * 0.5)
		_floor_root.add_child(plane)
		# Beton döşeme derzleri (2 karede bir, çok hafif)
		for x in range(r.position.x, r.end.x + 1, 2):
			im.surface_add_vertex(Vector3(x, 0.006, r.position.y))
			im.surface_add_vertex(Vector3(x, 0.006, r.end.y))
		for y in range(r.position.y, r.end.y + 1, 2):
			im.surface_add_vertex(Vector3(r.position.x, 0.006, y))
			im.surface_add_vertex(Vector3(r.end.x, 0.006, y))
	im.surface_end()
	var lines := MeshInstance3D.new()
	lines.mesh = im
	lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_floor_root.add_child(lines)


func _label3d(text: String, size: int = 40) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.006
	l.outline_size = 10
	l.font = UiStyle.font(600)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	return l


func _build_player() -> void:
	_player_node = Node3D.new()
	_player_body = Props.person(Color("#F28C28"), Props.HAZARD, state.profile.gender == "female")
	_player_node.add_child(_player_body)
	_cart_node = Props.cart()
	_cart_node.position = Vector3(0, 0, -0.62)
	_player_node.add_child(_cart_node)
	_carton_node = Props.carton(null, Vector3(0.48, 0.36, 0.46), Vector3(0, 0.17, -0.62))
	_carton_node.visible = false
	_player_node.add_child(_carton_node)
	add_child(_player_node)
	_sync_player(0.0)


func _build_markers() -> void:
	_hover = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.96, 0.96)
	pm.material = _mat(Color(1, 1, 1, 0.35), true)
	_hover.mesh = pm
	_hover.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hover.visible = false
	add_child(_hover)


# --- Arayüz -------------------------------------------------------------------------

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiStyle.theme()
	layer.add_child(root)

	_top_bar = TopBar.new(state)
	_top_bar.speed_pressed.connect(_set_speed)
	_top_bar.manage_pressed.connect(_toggle_management)
	_top_bar.sound_pressed.connect(_toggle_sound)
	_top_bar.settings_pressed.connect(_toggle_settings)
	root.add_child(_top_bar)

	_orders = OrderPanel.new(state)
	_orders.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	_orders.offset_left = 12
	_orders.offset_right = 272
	_orders.offset_top = 112
	_orders.offset_bottom = -12
	_orders.select_requested.connect(_on_select_order)
	_orders.courier_requested.connect(_on_courier)
	_orders.release_requested.connect(_on_release_order)
	_orders.putback_requested.connect(_on_putback_excess)
	_orders.table_requested.connect(_go_to_table)
	_orders.batch_add_requested.connect(_on_batch_add)
	_orders.batch_remove_requested.connect(_on_batch_remove)
	root.add_child(_orders)
	_orders_toggle = UiStyle.button("Sipariş panelini gizle", 12)
	_orders_toggle.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_orders_toggle.offset_left = 12
	_orders_toggle.offset_right = 272
	_orders_toggle.offset_top = 76
	_orders_toggle.offset_bottom = 106
	_orders_toggle.pressed.connect(_toggle_orders_panel)
	root.add_child(_orders_toggle)
	_orders_quick = UiStyle.button("Sıradaki siparişi seç", 12)
	_orders_quick.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_orders_quick.offset_left = 12
	_orders_quick.offset_right = 272
	_orders_quick.offset_top = 112
	_orders_quick.offset_bottom = 144
	_orders_quick.pressed.connect(_quick_select_order)
	root.add_child(_orders_quick)
	_table_quick = UiStyle.button("Masaya git", 12)
	_table_quick.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_table_quick.offset_left = 12
	_table_quick.offset_right = 272
	_table_quick.offset_top = 150
	_table_quick.offset_bottom = 182
	_table_quick.pressed.connect(_go_to_table)
	root.add_child(_table_quick)
	# Hızlı düğmeler yalnızca sipariş paneli gizliyken: açık panelin başlığını örtmesin.
	_orders_quick.visible = not _orders.visible
	_table_quick.visible = not _orders.visible
	_refresh_orders_quick()

	_goals_card = GoalsCard.new(state)
	root.add_child(_goals_card)

	_stock = StockPanel.new(state)
	_stock.message.connect(_show_message)
	_automation_panel = AutomationPanel.new(state)
	_automation_panel.message.connect(_show_message)
	_rack_tab = RackTab.new(state)
	_rack_tab.message.connect(_show_message)
	_rack_tab.rack_bought.connect(_handle_events)
	_depot = DepotPanel.new(state)
	_depot.message.connect(_show_message)
	_depot.zone_bought.connect(_on_zone_bought)
	_worker_panel = WorkerPanel.new(state)
	_worker_panel.message.connect(_show_message)
	_marketing_panel = MarketingPanel.new(state)
	_marketing_panel.message.connect(_show_message)
	_research_panel = ResearchPanel.new(state)
	_research_panel.message.connect(_show_message)
	_launch_panel = LaunchPanel.new(state)
	_launch_panel.message.connect(_show_message)
	_carrier_panel = CarrierPanel.new(state)
	_carrier_panel.message.connect(_show_message)
	_carrier_panel.carriers_changed.connect(_on_carriers_changed)
	_corporate_panel = CorporatePanel.new(state)
	_corporate_panel.message.connect(_show_message)
	_investments_panel = InvestmentsPanel.new(state)
	_investments_panel.message.connect(_show_message)
	_investments_panel.bought.connect(func(_id: String) -> void: _building.rebuild())
	var tabs: Array[Control] = [_stock, _automation_panel, _rack_tab, _depot, _worker_panel, _marketing_panel, _research_panel, _launch_panel, _carrier_panel, _corporate_panel, _investments_panel]
	_management = ManagementWindow.new(state, tabs)
	_management.closed.connect(_refresh_ui)

	_settings = SettingsPanel.new()
	_settings.save_requested.connect(_on_save_requested)
	_settings.export_requested.connect(func() -> void: _save_io.export_save(state))
	_settings.import_requested.connect(func() -> void: _save_io.import_save())
	_settings.new_game_requested.connect(_on_new_game_requested)
	_settings.graphics_changed.connect(func() -> void: GraphicsSettings.apply_quality(get_viewport(), _env, _sun))
	_settings.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_settings.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_settings.offset_left = -352
	_settings.offset_right = -12
	_settings.offset_top = 76
	root.add_child(_settings)

	_message = UiStyle.label("", 15, Color.WHITE, true)
	var msb := UiStyle.panel(Color(UiStyle.DARK, 0.94), 18, 0)
	msb.content_margin_left = 18
	msb.content_margin_right = 18
	msb.content_margin_top = 8
	msb.content_margin_bottom = 8
	_message.add_theme_stylebox_override("normal", msb)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.custom_minimum_size.x = 600
	_message.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_message.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_message.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_message.offset_top = -58
	_message.offset_bottom = -20
	_message.visible = false
	root.add_child(_message)
	get_viewport().size_changed.connect(_fit_message_to_viewport)
	_fit_message_to_viewport()

	var help := UiStyle.label("Sol tık: yürü / al · Sol sürükle: kaydır · Sağ sürükle: döndür · Tekerlek: yakınlaştır", 12, Color(1, 1, 1, 0.92), true)
	var hsb := UiStyle.panel(Color(UiStyle.DARK, 0.62), 14, 0)
	hsb.content_margin_left = 12
	hsb.content_margin_right = 12
	hsb.content_margin_top = 5
	hsb.content_margin_bottom = 5
	help.add_theme_stylebox_override("normal", hsb)
	help.text = "Sol tık: yürü / al · Ofise tıkla: Depo yönetimi · Sol sürükle: kaydır · Sağ sürükle: döndür · Tekerlek: yakınlaştır"
	help.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	help.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	help.grow_vertical = Control.GROW_DIRECTION_BEGIN
	help.offset_right = -12
	help.offset_bottom = -12
	help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(help)

	_tooltip = UiStyle.label("", 13, UiStyle.TEXT, true)
	_tooltip.add_theme_stylebox_override("normal", UiStyle.shadowed(UiStyle.card(8, 8), 6))
	_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip.visible = false
	root.add_child(_tooltip)

	root.add_child(_management)

	_tutorial_card = TutorialCard.new()
	_tutorial_card.next_pressed.connect(func() -> void:
		Tutorial.next(state)
		_tutorial_card.show_step(state))
	_tutorial_card.skip_pressed.connect(func() -> void:
		Tutorial.skip(state)
		_tutorial_card.show_step(state)
		_show_message("Öğretici kapatıldı. " + TUTORIAL, 6.0))
	root.add_child(_tutorial_card)

	_modal = ColorRect.new()
	_modal.color = Color(0, 0, 0, 0.35)
	_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal.visible = false
	root.add_child(_modal)

	_packing = PackingScreen.new(state)
	_packing.finished.connect(_on_packing_finished)
	_packing.changed.connect(_on_packing_changed)
	root.add_child(_packing)
	_report = DayReport.new(state)
	_report.confirmed.connect(_on_new_day)
	root.add_child(_report)
	_info = InfoDialog.new()
	_info.closed.connect(_on_info_closed)
	root.add_child(_info)
	_upgrade_dialog = UpgradeDialog.new(state)
	_upgrade_dialog.buy_requested.connect(_on_upgrade_buy)
	_upgrade_dialog.closed.connect(_on_upgrade_closed)
	root.add_child(_upgrade_dialog)
	_pause = PauseMenu.new()
	_pause.resume_requested.connect(_close_pause)
	_pause.save_requested.connect(func() -> void:
		_pause.open("Kaydedildi · %s" % Time.get_time_string_from_system() if _save_now() else "⚠ Kayıt yazılamadı"))
	_pause.new_game_requested.connect(_on_new_game_requested)
	_pause.quit_requested.connect(func() -> void:
		_save_now()
		get_tree().quit())
	_pause.graphics_changed.connect(func() -> void: GraphicsSettings.apply_quality(get_viewport(), _env, _sun))
	root.add_child(_pause)
	_profile_screen = ProfileScreen.new()
	_profile_screen.visible = false
	_profile_screen.done.connect(_on_profile_done)
	root.add_child(_profile_screen)


func _open_pause() -> void:
	if _settings.visible:
		_toggle_settings()
	_speed_before_menu = state.clock.speed
	_set_speed(0)
	_pause.open("Oyun saati %s · Gün %d" % [UiStyle.clock_text(state.clock.minute_of_day()), state.clock.day() + 1])


func _close_pause() -> void:
	_pause.visible = false
	_set_speed(_speed_before_menu)


func _refresh_ui() -> void:
	_top_bar.refresh()
	_goals_card.refresh()
	_top_bar.settings_button.set_pressed_no_signal(_settings.visible)
	_management.refresh()
	_orders.refresh()
	_refresh_orders_quick()
	_refresh_table_labels()
	if _board != null:
		_board.refresh()
	if _table_screen != null:
		_table_screen.refresh(_packing.packing if _packing.visible else null)
	_refresh_rack_labels()
	_refresh_ramps()
	_refresh_receiving()


func _show_message(text: String, seconds := 3.5) -> void:
	_message.text = text
	_message_timer = seconds
	_message.modulate.a = 1.0
	_message.visible = text != ""


func _fit_message_to_viewport() -> void:
	if _message == null:
		return
	_message.custom_minimum_size.x = clampf(get_viewport().get_visible_rect().size.x - 48.0, 240.0, 760.0)


func _set_speed(s: int) -> void:
	if s == 0 and state.clock.speed != 0:
		_speed_before_pause = state.clock.speed
	state.clock.set_speed(s)
	_top_bar.refresh()


func _open_modal(on: bool) -> void:
	_modal.visible = on


# --- Gün ışığı, koridorlar, dış çizgi ----------------------------------------------

## Güneş gün boyunca doğudan batıya döner ve alçalır; sabah ılık, öğlen beyaz, 15:30'dan sonra
## altın saat, 17:00'de turuncu gün batımı, mesai sonunda (18:00) mavi alacakaranlık. Lambalar
## 16:00'dan itibaren güçlenir, dış lambalar akşam yanar.
const DAYLIGHT := [
	# dakika, güneş rengi, güneş gücü, ortam gücü, gök rengi
	[480, Color("#FFD2A6"), 0.85, 0.26, Color("#B9C9D3")],
	[600, Color("#FFF1DC"), 1.1, 0.3, Color("#A4C1D3")],
	[870, Color("#FFF1DC"), 1.1, 0.3, Color("#A4C1D3")],
	# Akşam ortam ışığı fazla düşmez: salon içi lambalarla aydınlık kalır, yalnızca dışarısı kararır.
	[940, Color("#FFD7A8"), 1.0, 0.29, Color("#B7B9BE")],
	[1005, Color("#FFA866"), 0.8, 0.28, Color("#D49A7A")],
	[1050, Color("#DA7250"), 0.4, 0.27, Color("#6A5677")],
	[1080, Color("#7078B8"), 0.14, 0.26, Color("#252B45")],
]


func _update_daylight() -> void:
	if _sun == null:
		return
	# Kesirli dakika: güneş her karede biraz döner; tam dakikada sıçramadığı için gölgeler
	# takılmadan, akıcı kayar.
	var m := fmod(state.clock.minute_f(), float(GameClock.MINUTES_PER_DAY))
	var i := 0
	while i < DAYLIGHT.size() - 2 and m > float(DAYLIGHT[i + 1][0]):
		i += 1
	var a: Array = DAYLIGHT[i]
	var b: Array = DAYLIGHT[i + 1]
	var t := clampf((m - float(a[0])) / float(int(b[0]) - int(a[0])), 0.0, 1.0)
	_sun.light_color = (a[1] as Color).lerp(b[1], t)
	_sun.light_energy = lerpf(a[2], b[2], t)
	_env.ambient_light_energy = lerpf(a[3], b[3], t)
	var sky := (a[4] as Color).lerp(b[4], t)
	_env.background_color = sky
	_env.fog_light_color = sky
	# Gök ışığı (ortam + yansıma): her karede değil, oyun dakikası değişince; ışıma haritası
	# birkaç karede yenilenir, bu yüzden geçiş fark edilmez.
	if _sky_mat != null and int(m) != _sky_minute:
		_sky_minute = int(m)
		var sun_c := _sun.light_color
		_sky_mat.sky_top_color = sky.darkened(0.12)
		_sky_mat.sky_horizon_color = sky.lerp(sun_c, 0.35).lightened(0.1)
		_sky_mat.ground_horizon_color = _sky_mat.sky_horizon_color.darkened(0.15)
		_sky_mat.sky_energy_multiplier = lerpf(0.5, 1.0, clampf(_sun.light_energy / 1.1, 0.0, 1.0))
	var dayf := clampf((m - 480.0) / 600.0, 0.0, 1.0)
	_sun.rotation_degrees = Vector3(-16.0 - 40.0 * sin(dayf * PI), -80.0 + 110.0 * dayf, 0)
	var night := clampf((m - 960.0) / 110.0, 0.0, 1.0)
	_building.set_night(night)
	# Akşam gök kararıp maviye döner; ortam ışığında gökün payı azalır, sıcak düz renk (lamba
	# ışığı tonu) ağır basar. Böylece iç mekân çamurlaşmaz, soğuk griye de dönmez.
	_env.ambient_light_sky_contribution = lerpf(0.65, 0.3, night)
	# Dolgu ışığı gölgeleri yumuşatır; akşam azalır, yerini lambalar alır.
	if _fill != null:
		_fill.light_energy = lerpf(0.14, 0.05, night)


## Güneş gölgesinin mesafesi kameraya göre: yakınken gölge haritası küçük alana yayılır, gölgeler
## keskinleşir; uzaklaşınca tüm görünen alanı kapsar. Kamera merkeze uzaklık + görüş payı.
func _update_shadow_distance() -> void:
	if _sun == null or _cam == null or is_equal_approx(_cam.view_size, _shadow_view):
		return
	_shadow_view = _cam.view_size
	var cam_dist := _cam.view_size * 0.5 / tan(deg_to_rad(IsoCamera.FOV_DEG * 0.5))
	_sun.directional_shadow_max_distance = clampf(cam_dist + _cam.view_size * 1.3, 22.0, 75.0)


## Rafların önü koridor: açık mavi zemin, raf kenarında sarı şerit, koridor başında zemine boyalı harf.
func _rebuild_aisles() -> void:
	for c in _aisles.get_children():
		c.queue_free()
	var tint := Props.mat(Color("#7FA7D9", 0.16))
	var stripe := Props.mat(Props.HAZARD)
	var lanes: Dictionary[Vector2i, bool] = {}
	var runs: Dictionary[String, Array] = {}    # "yön|çizgi" -> koridor kareleri
	for id: int in grid.objects:
		if grid.objects[id]["kind"] != "rack":
			continue
		var cells := grid.object_cells(id)
		var acc := grid.access_cell(id)
		var normal := Vector2i.ZERO
		for f in cells:
			var d := acc - f
			if absi(d.x) + absi(d.y) == 1:
				normal = d
		if normal == Vector2i.ZERO:
			continue
		for f in cells:
			var lane := f + normal
			var edge := Vector3(f.x + 0.5 + normal.x * 0.5, 0.012, f.y + 0.5 + normal.y * 0.5)
			var sm := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.94 if normal.x == 0 else 0.06, 0.006, 0.94 if normal.y == 0 else 0.06)
			bm.material = stripe
			sm.mesh = bm
			sm.position = edge
			sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_aisles.add_child(sm)
			if grid.object_at(lane) < 0 and grid.is_unlocked(lane):
				lanes[lane] = true
				var key := "%d,%d|%d" % [normal.x, normal.y, lane.y if normal.x == 0 else lane.x]
				if not runs.has(key):
					runs[key] = []
				runs[key].append(lane)
	for lane: Vector2i in lanes:
		var pm := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(0.98, 0.98)
		plane.material = tint
		pm.mesh = plane
		pm.position = Vector3(lane.x + 0.5, 0.008, lane.y + 0.5)
		pm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_aisles.add_child(pm)
	# Koridor başına zemine boyalı harf (en az 2 kare kesintisiz)
	var keys := runs.keys()
	keys.sort()
	var letter := 0
	for key: String in keys:
		var cells: Array = runs[key]
		var horizontal := key.begins_with("0,")
		cells.sort_custom(func(p: Vector2i, q: Vector2i) -> bool: return p.x < q.x if horizontal else p.y < q.y)
		var start := 0
		for k in range(1, cells.size() + 1):
			var gap := k == cells.size()
			if not gap:
				var prev: Vector2i = cells[k - 1]
				var cur: Vector2i = cells[k]
				gap = (cur - prev).length_squared() != 1
			if gap:
				if k - start >= 2 and letter < 26:
					var first: Vector2i = cells[start]
					var l := Props.label(char(65 + letter), 72, false)
					l.rotation_degrees = Vector3(-90, 0 if horizontal else 90, 0)
					l.position = Vector3(first.x + 0.5, 0.02, first.y + 0.5)
					l.modulate = Color("#2459B0", 0.75)
					l.outline_size = 0
					_aisles.add_child(l)
					letter += 1
				start = k


func _set_outline(id: int) -> void:
	if id == _outlined:
		return
	if _outlined >= 0 and _visuals.has(_outlined):
		_apply_overlay(_visuals[_outlined], null)
	_outlined = id
	if id >= 0 and _visuals.has(id):
		_apply_overlay(_visuals[id], _outline_mat)


func _apply_overlay(n: Node, m: Material) -> void:
	if n is MeshInstance3D:
		(n as MeshInstance3D).material_overlay = m
	if n is PackView:
		return
	for c in n.get_children():
		_apply_overlay(c, m)


# --- Nesne görselleri -----------------------------------------------------------------

func _refresh_visual(id: int) -> void:
	_aisles_dirty = true
	if id == _outlined:
		_outlined = -1
	if _visuals.has(id):
		_visuals[id].queue_free()
		_visuals.erase(id)
	if not grid.objects.has(id):
		return
	var o: Dictionary = grid.objects[id]
	var node := _make_piece_mesh(o["kind"], id)
	node.position = _footprint_center(grid.object_cells(id))
	node.rotation_degrees.y = -90.0 * int(o["rot"])
	add_child(node)
	_visuals[id] = node


func _make_piece_mesh(kind: String, id: int) -> Node3D:
	var root := Node3D.new()
	match kind:
		"rack":
			root.add_child(Props.rack_frame())
			var shelf: Shelf = state.shelves.get(id)
			_fill_rack(root, shelf)
			var label := _label3d("")
			label.position.y = 3.1
			label.name = "Label"
			root.add_child(label)
		"table":
			root.add_child(Props.table())
			var l := _label3d("Paketleme")
			l.position.y = 1.95
			l.name = "Label"
			root.add_child(l)
			# Canlı masa ekranı: masanın oyuncu tarafında, kameraya (güneye) bakar.
			var stand := Node3D.new()
			stand.position = Vector3(0.7, 0.86, -0.28)
			stand.rotation_degrees.y = 90.0 * int(grid.objects[id]["rot"]) + 25.0   # güneydoğudaki kameraya bak
			Props.box(stand, Vector3(0.2, 0.02, 0.14), Props.METAL_DARK, Vector3(0, 0.01, 0))
			Props.box(stand, Vector3(0.04, 0.36, 0.04), Props.METAL_DARK, Vector3(0, 0.18, -0.03))
			_table_screen = TableScreen.new(state)
			_table_screen.position = Vector3(0, 0.62, 0)
			_table_screen.rotation_degrees.x = -8.0
			stand.add_child(_table_screen)
			root.add_child(stand)
		"taper":
			root.add_child(Props.taper())
		"charger":
			var station := Props.design_fixed("charger", 180.0)   # ekran +z'ye bakar
			if station != null:
				station.position = Vector3(0.5, 0, 0.5)
				root.add_child(station)
			else:
				Props.box(root, Vector3(0.75, 0.7, 0.55), Color("#3D6077"), Vector3(0.5, 0.35, 0.5))
				Props.box(root, Vector3(0.24, 0.12, 0.08), Color("#75D6B5"), Vector3(0.5, 0.58, 0.78))
		"staging":
			root.add_child(Props.staging())
			var stack := Node3D.new()
			stack.name = "Stack"
			stack.position.y = 0.03
			root.add_child(stack)
			var sl := _label3d("Bekleme alanı")
			sl.position.y = 0.9
			sl.name = "Label"
			root.add_child(sl)
		"receiving":
			root.add_child(Props.receiving())
			var stack := Node3D.new()
			stack.name = "Stack"
			stack.position.y = 0.11
			stack.scale.z = 0.5
			root.add_child(stack)
			var label := _label3d("")
			label.position.y = 1.7
			label.name = "Label"
			root.add_child(label)
			_receiving_count = -1
		"conveyor":
			# Yatay bant (x boyunca); doğu ucu ayırıcı omurgasına girer.
			var sz: Vector2i = WarehouseGrid.KINDS["conveyor"]["size"]
			var belt := Props.conveyor(float(sz.x) + 0.81, {1: 0.62})
			belt.rotation_degrees.y = 90.0
			belt.position.x = 0.405
			root.add_child(belt)
		"sorter":
			var sz: Vector2i = WarehouseGrid.KINDS["sorter"]["size"]
			var center := _object_center(id)
			var drops := {}
			for cid: String in state.ramp_objects:
				drops[cid] = _object_center(state.ramp_objects[cid]).z - center.z
			root.add_child(Props.sorter(float(sz.y), drops))
		"office":
			root.add_child(Props.office())
			# Canlı sipariş panosu: ofisin kuzey camının üstünde, salona ve kameraya bakar.
			_board = LiveBoard.new(state)
			_board.position = Vector3(0, 2.75, -1.9)
			_board.rotation_degrees.x = -6.0
			for sx in [-1.2, 1.2]:
				Props.box(root, Vector3(0.08, 1.8, 0.08), Props.METAL_DARK, Vector3(sx, 0.9 + 0.95, -1.98))
			root.add_child(_board)
			var ol := _label3d("Ofis · Depo yönetimi")
			ol.position.y = 3.95
			ol.name = "Label"
			ol.font_size = 34
			root.add_child(ol)
		"ramp":
			var cid := state.carrier_of_ramp_object(id)
			root.add_child(Props.ramp(CARRIER_COLORS.get(cid, Color.YELLOW), state.carrier_name(cid), cid))
			# Doluluk ve alım saati tabelanın alt satırında (havada yazı yok).
			var label := _card_text("", 30, 500, Color.WHITE, 0.006)
			label.position = Vector3(Props.SIGN_X - 0.5, Props.SIGN_Y - 0.15, 0.035)
			label.name = "Label"
			root.add_child(label)
			_ramp_counts[cid] = -1
	return root


## Rafa stok kadar ürün dizer (alttan üste, her katta 5) ve önüne asılı ürün kartı koyar.
func _fill_rack(root: Node3D, shelf: Shelf) -> void:
	root.add_child(_rack_card(shelf))
	if shelf == null or not shelf.is_assigned():
		return
	var per := maxi(1, ceili(shelf.capacity / float(Props.RACK_LEVELS.size())))
	var spacing := 1.7 / per
	for i in shelf.count:
		var lvl := mini(i / per, Props.RACK_LEVELS.size() - 1)
		var k := i % per
		var unit := ProductModels.make(data, shelf.product_id)
		unit.position = Vector3(-0.85 + spacing * (k + 0.5), Props.RACK_LEVELS[lvl], 0.12)
		root.add_child(unit)


## Raf kartı (modern): yumuşak gölgeli beyaz levha, solda ürün kategorisi renginde dikey şerit,
## üstte ürün adı (karta sığacak kadar küçülür), altında iri stok sayısı ve "/20 adet",
## en altta ince doluluk çubuğu (yeşil; azaldıkça turuncu, boşken kırmızı) ve yüzde.
## Üst kirişten iki ince askıyla öne eğik sarkar.
func _rack_card(shelf: Shelf) -> Node3D:
	const W := 0.96
	const H := 0.5
	const PX := 0.004
	var card := Node3D.new()
	card.name = "Card"
	card.position = Vector3(-0.42, Props.RACK_TOP, 0.42)
	card.rotation_degrees.x = -14.0
	var body := Node3D.new()
	body.name = "Body"
	body.position.y = H * 0.5 + 0.09
	card.add_child(body)
	# Toplanacak ürünün işareti: kartın çevresinde parlayan sarı çerçeve ve üstünde ok
	var mark := Node3D.new()
	mark.name = "Mark"
	mark.visible = false
	var glow := Props.mat(Color("#FFC21A"), false, 2.2)
	for spec: Array in [[Vector3(W + 0.08, 0.035, 0.02), Vector3(0, H * 0.5 + 0.03, -0.004)],
			[Vector3(W + 0.08, 0.035, 0.02), Vector3(0, -H * 0.5 - 0.03, -0.004)],
			[Vector3(0.035, H + 0.08, 0.02), Vector3(-W * 0.5 - 0.03, 0, -0.004)],
			[Vector3(0.035, H + 0.08, 0.02), Vector3(W * 0.5 + 0.03, 0, -0.004)]]:
		var bar := Props.box(mark, spec[0], Color.WHITE, spec[1])
		bar.material_override = glow
	var arrow := Props.cyl(mark, 0.09, 0.14, Color.WHITE, Vector3(0, H * 0.5 + 0.17, 0), 3, 0.0)
	arrow.rotation_degrees.z = 180.0
	arrow.material_override = glow
	body.add_child(mark)
	for sx in [-0.32, 0.32]:
		Props.box(body, Vector3(0.012, 0.12, 0.012), Props.METAL_DARK, Vector3(sx, -H * 0.5 - 0.05, -0.012))
	# Gölge (arkada, hafif aşağıda) + levha
	Props.box(body, Vector3(W + 0.02, H + 0.02, 0.01), Color(0, 0, 0, 0.22), Vector3(0.012, -0.018, -0.02))
	Props.box(body, Vector3(W, H, 0.024), Color("#FFFFFF"), Vector3.ZERO)
	var assigned := shelf != null and shelf.is_assigned()
	var accent := Color("#B8BDC4")
	if assigned:
		var cat := str(data.products[shelf.product_id].get("category", ""))
		accent = ProductModels.CATEGORY_COLORS.get(cat, Props.RACK_BEAM)
	Props.box(body, Vector3(0.05, H, 0.026), accent, Vector3(-W * 0.5 + 0.025, 0, 0.001))
	var left := -W * 0.5 + 0.1
	var inner_w := W - 0.16
	var name := "Boş raf" if not assigned else str(data.products[shelf.product_id]["name"])
	var name_l := _card_text(name, 34, 600, Color("#1F2328"), PX)
	name_l.position = Vector3(left, H * 0.5 - 0.1, 0.014)
	name_l.name = "CardText"
	Props.fit_text(name_l, inner_w)
	body.add_child(name_l)
	if not assigned:
		var hint := _card_text("Stok sekmesinden ürün seç", 22, 500, Color("#9A5A0C"), PX)
		hint.position = Vector3(left, -0.05, 0.014)
		Props.fit_text(hint, inner_w)
		body.add_child(hint)
		return card
	var big := _card_text(str(shelf.count), 62, 700, Color("#1F2328"), PX)
	big.position = Vector3(left, -0.035, 0.014)
	body.add_child(big)
	var unit := _card_text("/ %d adet" % shelf.capacity, 24, 500, Color("#7A7F86"), PX)
	unit.position = Vector3(left + Props.text_width(big) + 0.03, -0.06, 0.014)
	body.add_child(unit)
	var fill := float(shelf.count) / maxf(1.0, float(shelf.capacity))
	var pct := _card_text("%%%d" % roundi(fill * 100.0), 22, 600, Color("#7A7F86"), PX)
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pct.position = Vector3(W * 0.5 - 0.05, -0.06, 0.014)
	body.add_child(pct)
	var bar_w := inner_w
	var bar_x := left + bar_w * 0.5
	Props.box(body, Vector3(bar_w, 0.026, 0.004), Color("#ECEAE5"), Vector3(bar_x, -H * 0.5 + 0.06, 0.014))
	if fill > 0.0:
		var col := Color("#3BAA5C") if fill >= 0.3 else Color("#E08A2E")
		Props.box(body, Vector3(bar_w * fill, 0.028, 0.006), col, Vector3(left + bar_w * fill * 0.5, -H * 0.5 + 0.06, 0.016))
	else:
		Props.box(body, Vector3(0.05, 0.028, 0.006), Color("#C0392B"), Vector3(left + 0.025, -H * 0.5 + 0.06, 0.016))
	return card


func _card_text(text: String, size: int, weight: int, col: Color, px: float) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UiStyle.font(weight)
	l.font_size = size
	l.pixel_size = px
	l.outline_size = 0
	l.modulate = col
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	l.no_depth_test = false
	l.double_sided = false
	return l


func _refresh_rack_labels() -> void:
	# Turdaki bütün siparişlerin (etkin + ek) henüz sepette olmayan ürünleri işaretlenir.
	var need_all := {}
	for oid in state.picking_orders():
		var po: Order = state.orders[oid]
		if po.status != Order.Status.PICKING:
			continue
		for pid: String in po.items:
			need_all[pid] = int(need_all.get(pid, 0)) + maxi(0, int(po.items[pid]) - int(po.staged.get(pid, 0)))
	for id: int in state.shelves:
		if not _visuals.has(id):
			continue
		var label: Label3D = _visuals[id].get_node_or_null("Label")
		if label == null:
			continue
		var s := state.shelves[id]
		if not s.is_assigned():
			label.text = ""
			continue
		var needed: bool = int(state.player.cart.get(s.product_id, 0)) < int(need_all.get(s.product_id, 0))
		# Raf kartı adı ve stoğu gösterir; üstteki işaret yalnızca toplanacak ürünün rafında çıkar.
		label.text = ""
		var mark := _visuals[id].find_child("Mark", true, false) as Node3D
		if mark != null:
			mark.visible = needed


func _refresh_ramps() -> void:
	var unlocked := state.unlocked_carriers()
	for cid: String in state.ramp_objects:
		var id := state.ramp_objects[cid]
		if not _visuals.has(id):
			continue
		var node := _visuals[id]
		var label: Label3D = node.get_node("Label")
		if not cid in unlocked:
			label.text = "Anlaşma yok · Kargo firmaları sekmesi"
			label.modulate = Color(1, 1, 1, 0.7)
			Props.fit_text(label, 1.6)
			continue
		var count: int = state.ramps[cid].size()
		var nxt := state.next_pickup(cid)
		label.text = "%d/%d koli · alım %s" % [count, state.ramp_capacity(cid), UiStyle.clock_text(nxt) if nxt >= 0 else "yarın"]
		label.modulate = Color.WHITE
		Props.fit_text(label, 1.6)
		if _ramp_counts.get(cid, -1) != count and not _ramp_loading.has(cid):
			_ramp_counts[cid] = count
			var stack: Node3D = node.find_child("Stack", true, false)
			for c in stack.get_children():
				c.queue_free()
			for i in count:
				Props.parcel(stack, Vector3(0.36, 0.26, 0.4), Vector3(-0.2 + (i % 2) * 0.4, (i / 6) * 0.27, -0.55 + ((i / 2) % 3) * 0.55), CARRIER_COLORS.get(cid, Color.GRAY))


func _refresh_table_labels() -> void:
	var ready := 0
	for o: Order in state.orders.values():
		if o.status != Order.Status.DELIVERED and o.status != Order.Status.AT_RAMP and o.packer == 0 and o.is_staged():
			ready += 1
	for id in grid.objects_of_kind("table"):
		if _visuals.has(id):
			var l: Label3D = _visuals[id].get_node_or_null("Label")
			if l != null:
				l.text = "Paketleme" + ("\n%d sipariş hazır" % ready if ready > 0 else "")
				l.modulate = UiStyle.WARN if ready > 0 else Color.WHITE


func _refresh_receiving() -> void:
	if not _visuals.has(state.receiving_object):
		return
	var node := _visuals[state.receiving_object]
	var label: Label3D = node.get_node("Label")
	var n := state.receiving.size()
	var un := state.unassigned_cartons()
	label.text = "Mal kabul  %d koli" % n + ("\n⚠ %d rafsız" % un if un > 0 else "")
	label.modulate = UiStyle.BAD if un > 0 else Color.WHITE
	if n == _receiving_count:
		return
	_receiving_count = n
	var stack: Node3D = node.get_node("Stack")
	for c in stack.get_children():
		c.queue_free()
	for i in mini(n, 24):
		Props.carton(stack, Vector3(0.42, 0.32, 0.42), Vector3(-0.6 + (i % 3) * 0.6, (i / 9) * 0.34, -0.6 + ((i / 3) % 3) * 0.6),
			COLOR_CARTON.darkened(0.1 * (i % 2)))


func _shelf_tooltip(s: Shelf) -> String:
	if not s.is_assigned():
		return "Atanmamış raf"
	var p: Dictionary = data.products[s.product_id]
	return "%s\nStok: %d/%d\nHacim: %.1f L · Fiyat: ₺%d" % [p["name"], s.count, s.capacity, float(p["volume"]), int(p["price"])]


static func _footprint_center(fp: Array[Vector2i]) -> Vector3:
	var sum := Vector2.ZERO
	for c in fp:
		sum += Agent.center(c)
	sum /= fp.size()
	return Vector3(sum.x, 0, sum.y)


# --- Bant paketleri ve kamyon ---------------------------------------------------------

## Paketin yolu: masadan yatay banda, bant boyunca doğuya, ayırıcı omurgasında kuzeye firmasının
## hizasına, oradan kızaktan aşağı firma alanındaki palete.
func _belt_path(cid: String) -> PackedVector3Array:
	var table := grid.objects_of_kind("table")[0]
	var tc := _footprint_center(grid.object_cells(table))
	var rc := _footprint_center(grid.object_cells(state.ramp_objects[cid]))
	var on_belt := Props.BELT_TOP + 0.01
	var start_x := float(GameState.CONVEYOR_CELL.x) + 0.2
	return PackedVector3Array([
		Vector3(tc.x, 0.95, tc.z), Vector3(start_x, on_belt + 0.2, BELT_Z), Vector3(start_x + 0.3, on_belt, BELT_Z),
		Vector3(SPINE_X, on_belt, BELT_Z), Vector3(SPINE_X, on_belt, rc.z),
		Vector3(SPINE_X + 1.4, on_belt - 0.3, rc.z), Vector3(rc.x - 1.05, 0.2, rc.z)])


static func _along(path: PackedVector3Array, t: float) -> Vector3:
	var total := 0.0
	for i in path.size() - 1:
		total += path[i].distance_to(path[i + 1])
	var d := clampf(t, 0.0, 1.0) * total
	for i in path.size() - 1:
		var seg := path[i].distance_to(path[i + 1])
		if d <= seg:
			return path[i].lerp(path[i + 1], d / seg if seg > 0.0 else 1.0)
		d -= seg
	return path[path.size() - 1]


func _update_packages() -> void:
	var now := state.clock.minute_f()
	var dur := float(data.bal_int("conveyor_minutes"))
	var alive: Dictionary[int, bool] = {}
	for pkg: Dictionary in state.conveyor:
		var oid: int = pkg["order_id"]
		alive[oid] = true
		if not _packages.has(oid):
			var b := Props.parcel(self, Vector3(0.4, 0.3, 0.4), Vector3.ZERO, CARRIER_COLORS.get(str(pkg["carrier_id"]), Color.GRAY))
			_packages[oid] = b
		var t := 1.0 - (float(pkg["arrive_at"]) - now) / dur
		_packages[oid].position = _along(_belt_path(pkg["carrier_id"]), t)
	_update_paddles(now, dur)
	for oid: int in _packages.keys():
		if not alive.has(oid):
			_packages[oid].queue_free()
			_packages.erase(oid)


## Ayırma kolları: firmasının paketi kavşağa yaklaşınca kol bandın üstüne döner.
func _update_paddles(now: float, dur: float) -> void:
	var dt := get_process_delta_time()
	for cid: String in state.ramp_objects:
		var id := state.ramp_objects[cid]
		if not _visuals.has(id):
			continue
		var sorters := grid.objects_of_kind("sorter")
		if sorters.is_empty() or not _visuals.has(sorters[0]):
			continue
		var paddle := _visuals[sorters[0]].find_child("Paddle_" + cid, true, false) as Node3D
		if paddle == null:
			continue
		var rz := _footprint_center(grid.object_cells(id)).z
		var open := false
		for pkg: Dictionary in state.conveyor:
			if pkg["carrier_id"] != cid:
				continue
			var t := 1.0 - (float(pkg["arrive_at"]) - now) / dur
			var p := _along(_belt_path(cid), t)
			if absf(p.z - rz) < 1.2 and absf(p.x - SPINE_X) < 0.6 and p.y < 1.0:
				open = true
		paddle.rotation.y = lerpf(paddle.rotation.y, deg_to_rad(-50.0) if open else 0.0, minf(1.0, dt * 8.0))


func _spawn_truck(cid: String, on_done := Callable()) -> void:
	var rc := _footprint_center(grid.object_cells(state.ramp_objects[cid]))
	# Yükleme bitene kadar rampadaki koli görselleri yerinde kalır (şoför tek tek taşır).
	var done := func() -> void:
		_ramp_loading.erase(cid)
		_ramp_counts[cid] = -1
		if on_done.is_valid():
			on_done.call()
	_queue_truck({"door_z": rc.z, "color": CARRIER_COLORS.get(cid, Color.WHITE),
		"title": state.carrier_name(cid), "carrier_id": cid, "load_ramp": cid, "on_done": done})


func _spawn_supply_truck() -> void:
	var rc := _footprint_center(grid.object_cells(state.receiving_object))
	var job := {"door_z": rc.z, "color": Color("#7F8C8D"), "title": "Tedarik",
		"carrier_id": "", "load_ramp": "", "on_done": Callable()}
	if rc.z < 1.0:   # mal kabul arka duvarda: kamyon binanın arkasına dolanır
		job["north_x"] = rc.x
	_queue_truck(job)


## Araçlar tek bir yükleme yolunu ve kapı alanını paylaşır; tüm gelişler FIFO kuyruğundan geçer.
func _queue_truck(job: Dictionary) -> void:
	_truck_jobs.append(job)
	if not _truck_dispatching:
		call_deferred("_dispatch_next_truck")


func _dispatch_next_truck() -> void:
	if _truck_dispatching or _truck_jobs.is_empty() or not is_inside_tree():
		return
	_truck_dispatching = true
	var job: Dictionary = _truck_jobs.pop_front()
	var on_done: Callable = job["on_done"]
	var carrier_id := str(job["load_ramp"])
	var vehicle_color: Color = job["color"]
	if carrier_id != "":
		_ramp_loading[carrier_id] = true
	if job.has("north_x"):
		await _drive_supply_truck(float(job["north_x"]), vehicle_color, str(job["title"]))
	else:
		await _drive_truck(float(job["door_z"]), vehicle_color, str(job["title"]),
			str(job["carrier_id"]), str(job["load_ramp"]), on_done)
	if not is_inside_tree():
		return
	_truck_dispatching = false
	if not _truck_jobs.is_empty():
		call_deferred("_dispatch_next_truck")


## Kamyon güneydeki yoldan sahaya girer, kapının hizasında döner, geri geri kapıya yanaşır.
## Yanaşınca şoför iner, arka kapıları açar; kargo kamyonunda rampadaki kolileri tek tek
## (çoksa birkaç tanesini kucaklayarak) kasaya taşır. Sonra kapıları kapatır, biner ve gider.
## on_done: yükleme bitince çağrılır (para mesajı vb.).
func _drive_truck(door_z: float, col: Color, title: String, cid: String, load_ramp := "", on_done := Callable()) -> void:
	var truck := Props.truck(col, title, cid)
	var lane_x := Building.TRUCK_LOT.position.x + 5.2
	var dock_x := float(grid.size.x) + 0.35 + 2.1
	truck.position = Vector3(lane_x, 0, Building.ROAD.get_center().y)
	truck.rotation_degrees.y = 180.0
	add_child(truck)
	Sfx.play("truck_engine", -6.0, 0.05)
	var tw := create_tween()
	tw.tween_property(truck, "position:z", door_z, 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(truck, "rotation_degrees:y", 90.0, 0.5)
	await tw.finished
	if not is_instance_valid(truck):
		return
	# Kapılar yanaşmadan önce, sahada açılıp kasanın yanlarına yaslanır (rampaya gömülmez).
	await _truck_doors(truck, true)
	if not is_instance_valid(truck):
		return
	Sfx.play("truck_beep", -8.0, 0.0)
	var back := create_tween()
	back.tween_property(truck, "position:x", dock_x, 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await back.finished
	if not is_instance_valid(truck):
		return
	# Şoför kabinden iner ve kasanın arkasına yürür.
	var driver := Props.person(col.lightened(0.15), Color("#F4F4F2"))
	add_child(driver)
	driver.global_position = truck.to_global(Vector3(1.05, 0, 1.6))
	Sfx.play("door", -6.0)
	await _walk(driver, truck.to_global(Vector3(0.0, 0, -2.6)))
	if load_ramp != "":
		await _carry_parcels(driver, truck, load_ramp)
	else:
		await get_tree().create_timer(1.4).timeout
	if not is_instance_valid(truck):
		return
	if on_done.is_valid():
		on_done.call()
	await _walk(driver, truck.to_global(Vector3(1.05, 0, 1.6)))
	driver.queue_free()
	Sfx.play("door", -6.0)
	Sfx.play("truck_engine", -7.0, 0.05)
	var pull := create_tween()
	pull.tween_property(truck, "position:x", lane_x, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	await pull.finished
	if not is_instance_valid(truck):
		return
	await _truck_doors(truck, false)   # rampadan uzaklaşınca kapanır
	if not is_instance_valid(truck):
		return
	var out := create_tween()
	out.tween_property(truck, "rotation_degrees:y", 0.0, 0.5)
	out.tween_property(truck, "position:z", Building.ROAD.get_center().y, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	var exit_right := _truck_exit_right
	_truck_exit_right = not _truck_exit_right
	var road_end_x := Building.ROAD.end.x + 6.0 if exit_right else Building.ROAD.position.x - 6.0
	out.tween_property(truck, "rotation_degrees:y", 90.0 if exit_right else -90.0, 0.45)
	out.tween_property(truck, "position:x", road_end_x, 2.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	out.tween_callback(truck.queue_free)
	await out.finished


## Tedarik kamyonu: yoldan kamyon sahasına girer, kuzeye sürüp binanın arkasına dolanır, tedarik
## kapısının hizasında burnu kuzeye dönük durur ve geri geri kapıya yanaşır. Şoför iner, kapıları
## açar, kısa bir bekleme (koliler mal kabule iner), sonra aynı yoldan sahaya ve yola döner.
func _drive_supply_truck(door_x: float, col: Color, title: String) -> void:
	var truck := Props.truck(col, title, "")
	var lane_x := Building.TRUCK_LOT.position.x + 5.2
	var lane_z := Building.SUPPLY_LANE_Z
	var dock_z := -0.35 - 2.1
	truck.position = Vector3(lane_x, 0, Building.ROAD.get_center().y)
	truck.rotation_degrees.y = 180.0
	add_child(truck)
	Sfx.play("truck_engine", -6.0, 0.05)
	var tw := create_tween()
	tw.tween_property(truck, "position:z", lane_z, 2.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(truck, "rotation_degrees:y", 270.0, 0.5)
	tw.tween_property(truck, "position:x", door_x, 1.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(truck, "rotation_degrees:y", 180.0, 0.5)
	await tw.finished
	if not is_instance_valid(truck):
		return
	await _truck_doors(truck, true)
	if not is_instance_valid(truck):
		return
	Sfx.play("truck_beep", -8.0, 0.0)
	var back := create_tween()
	back.tween_property(truck, "position:z", dock_z, 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await back.finished
	if not is_instance_valid(truck):
		return
	var driver := Props.person(col.lightened(0.15), Color("#F4F4F2"))
	add_child(driver)
	driver.global_position = truck.to_global(Vector3(1.05, 0, 1.6))
	Sfx.play("door", -6.0)
	await _walk(driver, truck.to_global(Vector3(0.0, 0, -2.6)))
	await get_tree().create_timer(1.4).timeout
	if not is_instance_valid(truck):
		return
	await _walk(driver, truck.to_global(Vector3(1.05, 0, 1.6)))
	driver.queue_free()
	Sfx.play("door", -6.0)
	Sfx.play("truck_engine", -7.0, 0.05)
	var pull := create_tween()
	pull.tween_property(truck, "position:z", lane_z, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	await pull.finished
	if not is_instance_valid(truck):
		return
	await _truck_doors(truck, false)
	if not is_instance_valid(truck):
		return
	var out := create_tween()
	out.tween_property(truck, "rotation_degrees:y", 90.0, 0.5)
	out.tween_property(truck, "position:x", lane_x, 1.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	out.tween_property(truck, "rotation_degrees:y", 0.0, 0.5)
	out.tween_property(truck, "position:z", Building.ROAD.get_center().y, 2.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	var exit_right := _truck_exit_right
	_truck_exit_right = not _truck_exit_right
	out.tween_property(truck, "rotation_degrees:y", 90.0 if exit_right else -90.0, 0.45)
	out.tween_property(truck, "position:x", Building.ROAD.end.x + 6.0 if exit_right else Building.ROAD.position.x - 6.0, 2.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	out.tween_callback(truck.queue_free)
	await out.finished


## Kişiyi yürüterek hedefe götürür (yüzü yürüdüğü yöne döner).
func _walk(n: Node3D, target: Vector3, speed := 2.8) -> void:
	if not is_instance_valid(n):
		return
	var d := target - n.global_position
	d.y = 0.0
	var dist := d.length()
	if dist < 0.02:
		return
	n.rotation.y = atan2(-d.x, -d.z)
	var dur := dist / speed
	var tw := create_tween()
	tw.tween_property(n, "global_position", Vector3(target.x, n.global_position.y, target.z), dur)
	tw.parallel().tween_method(func(v: float) -> void: Props.animate_person(n, v, true), 0.0, dur, dur)
	await tw.finished
	if is_instance_valid(n):
		Props.animate_person(n, 0.0, false)


func _truck_doors(truck: Node3D, open: bool) -> void:
	var tw := create_tween().set_parallel(true)
	for spec: Array in [["DoorL", 1.0], ["DoorR", -1.0]]:
		var h := truck.find_child(str(spec[0]), false, false) as Node3D
		if h != null:
			tw.tween_property(h, "rotation_degrees:y", 265.0 * float(spec[1]) if open else 0.0, 0.8) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	Sfx.play("door", -5.0, 0.1)
	await tw.finished


const MAX_LOAD_TRIPS := 6


## Şoför rampadaki koli görsellerini kasaya taşır. Koli çoksa her seferde birkaçını kucaklar.
func _carry_parcels(driver: Node3D, truck: Node3D, cid: String) -> void:
	var node: Node3D = _visuals.get(state.ramp_objects.get(cid, -1))
	var stack: Node3D = node.find_child("Stack", true, false) if node != null else null
	var parcels: Array[Node3D] = []
	if stack != null:
		for c in stack.get_children():
			if c is Node3D and not c.is_queued_for_deletion():
				parcels.append(c)
	if parcels.is_empty():
		await get_tree().create_timer(1.2).timeout
		return
	var per_trip := ceili(float(parcels.size()) / MAX_LOAD_TRIPS)
	var rear := truck.to_global(Vector3(0.0, 0, -2.6))
	var loaded := 0
	while not parcels.is_empty() and is_instance_valid(driver) and is_instance_valid(truck):
		# Üstteki koliler önce alınır.
		var batch: Array[Node3D] = []
		for k in mini(per_trip, parcels.size()):
			batch.append(parcels.pop_back())
		var first := batch[0].global_position
		var away := (rear - first)
		away.y = 0.0
		await _walk(driver, first + away.normalized() * 0.5)
		if not is_instance_valid(driver):
			return
		for j in batch.size():
			var pc := batch[j]
			if not is_instance_valid(pc):
				continue
			pc.reparent(driver, false)
			pc.position = Vector3(0, 0.78 + j * 0.27, -0.32)
			pc.rotation = Vector3.ZERO
		Sfx.play("pick", -6.0, 0.1)
		await _walk(driver, rear)
		if not is_instance_valid(truck):
			return
		# Kasaya diz (kapılar kapanınca görünmez, kamyonla birlikte gider).
		for pc in batch:
			if not is_instance_valid(pc):
				continue
			pc.reparent(truck, false)
			pc.position = Vector3(-0.4 + (loaded % 3) * 0.4, 0.82 + ((loaded / 3) % 4) * 0.28, -1.75 + (loaded / 12) * 0.42)
			pc.rotation = Vector3.ZERO
			loaded += 1
		Sfx.play("box", -8.0, 0.1)


# --- Döngü ------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if state.update(delta):
		_on_player_arrived()
	_handle_events()
	_anim_time += delta
	_sync_player(delta)
	_sync_robots(delta)
	_building.update_walls(_cam.yaw_deg, delta)
	_update_daylight()
	_update_shadow_distance()
	if _aisles_dirty:
		_aisles_dirty = false
		_rebuild_aisles()
	_update_packages()
	_update_hover()
	_ui_timer -= delta
	if _ui_timer <= 0.0:
		_ui_timer = 0.2
		_refresh_ui()
		if Tutorial.update(state):
			_tutorial_card.show_step(state)
	if _message_timer > 0.0:
		_message_timer -= delta
		_message.modulate.a = clampf(_message_timer, 0.0, 1.0)
		if _message_timer <= 0.0:
			_message.visible = false
	_pump_info()
	_autosave_timer -= delta
	if _autosave_timer <= 0.0:
		_save_now()


func _exit_tree() -> void:
	ProductModels.clear()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if state != null and _settings != null:
			_save_now()


func _handle_events() -> void:
	var level_lines: PackedStringArray = []
	var top_level := 0
	var arrived: PackedStringArray = []
	for e: Dictionary in state.events:
		match e["type"]:
			"level_up":
				Sfx.play("levelup", 0.0, 0.0)
				top_level = maxi(top_level, int(e["level"]))
				level_lines.append_array(Progression.unlocks_text(data, e["unlocks"]))
			"rack_bought":
				_refresh_visual(e["shelf"])
			"order_new":
				var o: Order = state.orders.get(e["order_id"])
				if o != null:
					Sfx.play("order", -3.0, 0.0)
					_show_message("Yeni sipariş %s — %s, %s" % [o.display_code(), o.recipient, o.city], 2.5)
			"truck":
				var cname: String = state.carrier_name(str(e["carrier_id"]))
				var cnt := int(e["count"])
				var paid := int(e["paid"])
				if cnt > 0:
					_show_message("%s kamyonu yanaşıyor — %d paket yüklenecek" % [cname, cnt], 3.0)
					_spawn_truck(e["carrier_id"], func() -> void:
						Sfx.play("cash", -2.0, 0.0)
						_show_message("%s kamyonu %d paket yükledi: +₺%d" % [cname, cnt, paid], 4.0))
				else:
					_spawn_truck(e["carrier_id"])
					_show_message("%s kamyonu geldi, rampada paket yoktu" % cname, 3.0)
			"automation_bought":
				if str(e["id"]) == Automation.CHARGER:
					for charger_id: int in grid.objects_of_kind("charger"):
						_refresh_visual(charger_id)
				_refresh_ui()
			"campaign_started":
				_show_message("%s başladı: %d gün, ürünlerde %%%d indirim ve sipariş akışında artış" % [
					str(e["name"]), int(e["duration_days"]), roundi(float(e["discount"]) * 100.0)], 6.0)
			"advertising_started":
				_show_message("%s başladı · %d gün" % [str(e["name"]), int(e["duration_days"])], 5.0)
			"robot_worn":
				_show_message("%s yıprandı: işleri yavaşladı. Depo yönetimi → Otomasyon'dan bakım yap ya da teknisyen ata"
					% _robot_name(str(e["robot"])), 5.0)
			"robot_broken":
				Sfx.play("error", -4.0, 0.0)
				_show_message("%s ARIZALANDI ve durdu. Depo yönetimi → Otomasyon'dan bakım yap" % _robot_name(str(e["robot"])), 7.0)
			"launch_tested":
				_show_message("%s numunesi geldi: talep %s. Depo yönetimi → Yeni ürün" % [str(data.products[str(e["product_id"])]["name"]),
					ProductLaunch.DEMAND_NAMES[int(e["tier"])]], 6.0)
			"research_done":
				Sfx.play("levelup", -6.0, 0.0)
				_show_message("Ar-Ge tamamlandı: %s" % str(Research.info(data, str(e["id"])).get("name", "")), 6.0)
			"robot_repaired":
				_show_message("%s onarıldı%s" % [_robot_name(str(e["robot"])), " (teknisyen)" if str(e["by"]) == "technician" else ""], 3.0)
			"robot_staged":
				var so: Order = state.orders.get(e["order_id"])
				if so != null and not Automation.PACKER in state.automation:
					_show_message("Toplayıcı robot %s sepetini bekleme alanına bıraktı" % so.display_code(), 3.0)
			"shelf_changed":
				_refresh_visual(e["shelf"])
			"supply_arrived":
				arrived.append("%d koli %s" % [e["cartons"], data.products[e["product_id"]]["name"]])
			"courier":
				Sfx.play("cash", -2.0, 0.0)
				var co: Order = state.orders.get(e["order_id"])
				_show_message("Acil kurye %s siparişini götürdü: +%d ₺, ücret %d ₺" % [co.display_code() if co != null else "", e["paid"], e["fee"]], 4.0)
			"deal_offer":
				_show_message("Yeni kurumsal sözleşme teklifi var. Depo yönetimi → Sözleşmeler", 6.0)
			"deal_short":
				Sfx.play("error", -4.0, 0.0)
				_show_message("Sözleşme ürünü %s tükendi: kurumsal sipariş gelemiyor, tedarik ver"
					% str(data.products[str(e["product"])]["name"]), 6.0)
			"deal_done":
				Sfx.play("levelup", -6.0, 0.0)
				_show_message("Sözleşme tamamlandı: %s — ödül %s ₺ + teminat geri%s" % [str(e["client"]),
					TopBar._thousands(int(e["reward"])), (" · yeni kademe: %s" % Corporate.TIER_NAMES[int(e["tier"])]) if bool(e["tier_up"]) else ""], 7.0)
			"deal_failed":
				Sfx.play("error", -4.0, 0.0)
				_show_message("Sözleşme bozuldu: %s — %s. Teminat yandı, memnuniyet düştü" % [str(e["client"]),
					"çok gecikme oldu" if str(e["reason"]) == "late" else "süre içinde stok yetmedi"], 7.0)
			"investment_bought":
				Sfx.play("levelup", -6.0, 0.0)
				_show_message(("Deponun yeni görünümü hazır: %s" if str(e["kind"]) == Investments.PRESTIGE else "Yatırım devrede: %s")
					% str(Investments.info(data, str(e["id"]))["name"]), 5.0)
			"goal_done":
				Sfx.play("cash", -2.0, 0.0)
				_show_message("Günün hedefi tamam: %s — %s" % [DailyGoals.title(e["goal"]), DailyGoals.reward_text(e["goal"])], 4.5)
			"rescue_supply":
				var names: PackedStringArray = []
				for pid: String in e["products"]:
					names.append(data.products[pid]["name"])
				_queue_info("Tedarikçi desteği", ("Depoda satılacak ürün kalmadı ve kasa tedarike yetmiyordu.

"
					+ "Tedarikçi veresiye gönderiyor: %d'er adet %s.
Bedel (%d ₺) kasadan düştü; kasa eksideyse "
					+ "gün sonunda borca %%%d faiz işler.") % [int(e["units"]), ", ".join(names), int(e["cost"]),
					roundi(data.bal_float("debt_interest") * 100.0)])
			"auto_supply":
				_show_message("Otomatik tedarik: %d adet %s" % [e["units"], data.products[e["product_id"]]["name"]], 3.0)
			"day_over":
				_close_packing()
				_open_modal(true)
				_report.show_report()
				_save_now()
	state.events.clear()
	if not arrived.is_empty():
		# Aynı anda gelen tedarikler tek tırla gelir; tırlar üst üste binmesin diye sıraya girer.
		_spawn_supply_truck()
		_show_message("Tedarik tırı geldi: %s mal kabule indi" % ", ".join(arrived), 5.0)
	if top_level > 0:
		_show_message("Depo seviye %d oldu!" % top_level, 4.0)
		_queue_info("Seviye %d!" % top_level, "\n".join(level_lines) if not level_lines.is_empty() else "Depon büyüyor.")


func _sync_player(delta: float) -> void:
	var target := Vector3(state.player.pos.x, 0, state.player.pos.y)
	var dir := target - _player_node.position
	if dir.length() > 0.001 and delta > 0.0:
		_player_node.rotation.y = lerp_angle(_player_node.rotation.y, atan2(-dir.x, -dir.z), minf(1.0, delta * 12.0))
	_player_node.position = target
	Props.animate_person(_player_body, _anim_time, state.player.is_moving())
	# El arabası yalnızca ürün toplarken (ya da içinde ürün varken) elinde.
	var active := state.active_order()
	_cart_node.visible = state.player.cart_units() > 0 or (active != null and active.status == Order.Status.PICKING)
	_sync_cart_items()
	_carton_node.visible = not state.player.carton.is_empty()



## El arabasının platformunda toplanan ürünler (küçültülmüş modeller, 3 sütun, katlar halinde).
var _cart_key := ""


func _sync_cart_items() -> void:
	var key := str(state.player.cart)
	if key == _cart_key:
		return
	var before := 0
	var holder := _cart_node.get_node_or_null("Items") as Node3D
	if holder != null:
		before = holder.get_child_count()
	if state.player.cart_units() > before and _cart_key != "":
		Sfx.play("pick")
	_cart_key = key
	if holder == null:
		holder = Node3D.new()
		holder.name = "Items"
		holder.position = Vector3(0, 0.17, 0)
		_cart_node.add_child(holder)
	for c in holder.get_children():
		c.queue_free()
	var i := 0
	for pid: String in state.player.cart:
		for u in int(state.player.cart[pid]):
			var it := ProductModels.make(data, pid)
			it.scale = Vector3.ONE * 0.45
			var slot := i % 12
			it.position = Vector3(-0.15 + (slot % 3) * 0.15, (i / 12) * 0.19, -0.2 + (slot / 3) * 0.14)
			holder.add_child(it)
			i += 1


## Robotlar ve makineler: alınanlar sahnede görünür. Toplayıcı robot işinin ilerlemesine göre
## bekleme alanı → raflar → bekleme alanı arasında gider gelir; paketleme kolu masada döner.
func _sync_robots(delta: float) -> void:
	var tables := grid.objects_of_kind("table")
	var stagings := grid.objects_of_kind("staging")
	if tables.is_empty() or stagings.is_empty():
		return
	var table_pos := _object_center(tables[0])
	var stage_cell := grid.access_cell(stagings[0])
	var stage_center := Agent.center(stage_cell)
	var stage_pos := Vector3(stage_center.x, 0, stage_center.y)
	var want := {
		"tape": Automation.TAPE in state.automation, "label": Automation.LABEL in state.automation,
		"picker": Automation.PICKER in state.automation, "packer": Automation.PACKER in state.automation,
		"picker2": Automation.PICKER2 in state.automation,
	}
	for k: String in want:
		if want[k] and not _robot_nodes.has(k):
			var n: Node3D
			match k:
				"tape": n = Props.tape_machine()
				"label": n = Props.label_machine()
				"picker", "picker2": n = Props.picker_robot()
				_: n = Props.packer_robot()
			add_child(n)
			_robot_nodes[k] = n
			if k in Automation.PICKER_KEYS:
				n.position = stage_pos + _picker_home_offset(k)
		elif not want[k] and _robot_nodes.has(k):
			_robot_nodes[k].queue_free()
			_robot_nodes.erase(k)
	# Masa üstündeki makineler masaya göre konumlanır (masa taşınırsa onlar da gelir).
	var trot := float(grid.objects[tables[0]]["rot"]) * -90.0
	var basis := Basis(Vector3.UP, deg_to_rad(trot))
	if _robot_nodes.has("tape"):
		_robot_nodes["tape"].position = table_pos + basis * Vector3(-0.62, 0.86, 0.05)
		_robot_nodes["tape"].rotation_degrees.y = trot
	if _robot_nodes.has("label"):
		_robot_nodes["label"].position = table_pos + basis * Vector3(-0.3, 0.86, -0.27)
		_robot_nodes["label"].rotation_degrees.y = trot
	if _robot_nodes.has("packer"):
		var arm_root := _robot_nodes["packer"]
		arm_root.position = table_pos + basis * Vector3(0, 0, -0.9)
		arm_root.rotation_degrees.y = trot
		var arm: Node3D = arm_root.get_node("Arm")
		var working := not (state.robots["packer"] as Dictionary).is_empty()
		var target_y := sin(_anim_time * 2.4) * 70.0 if working else 0.0
		arm.rotation_degrees.y = lerpf(arm.rotation_degrees.y, target_y, minf(1.0, delta * 6.0))
	for pk: String in Automation.PICKER_KEYS:
		if _robot_nodes.has(pk):
			_move_picker(_robot_nodes[pk], stage_pos, delta, pk)
	_refresh_staging(stagings[0])


func _object_center(id: int) -> Vector3:
	return _footprint_center(grid.object_cells(id))


## Toplayıcı robotun yolu: iş yoksa bekleme alanında; toplarken siparişin raflarını sırayla dolaşıp
## döner; koli dizerken mal kabulden rafa gider.
func _move_picker(robot: Node3D, home: Vector3, delta: float, robot_key := "picker") -> void:
	var job: Dictionary = state.robots[robot_key]
	var target := home + _picker_home_offset(robot_key)
	var carrying := 0
	var heading := Vector3.ZERO
	var rs: Dictionary = _picker_routes.get(robot_key, {"key": "", "route": [] as Array[Vector2i]})
	_picker_routes[robot_key] = rs
	if job.is_empty():
		rs["key"] = ""
		(rs["route"] as Array).clear()
	else:
		var key := _picker_job_key(job)
		if key != str(rs["key"]):
			rs["key"] = key
			rs["route"] = _build_picker_route(job)
		var route: Array[Vector2i] = rs["route"]
		if route.size() > 1:
			var progress := Automation.progress_smooth(state, robot_key)
			var distance := progress * float(route.size() - 1)
			var segment := mini(int(distance), route.size() - 2)
			var from := Agent.center(route[segment])
			var to := Agent.center(route[segment + 1])
			target = Vector3(from.x, 0, from.y).lerp(Vector3(to.x, 0, to.y), distance - float(segment))
			# Rotanın başı ve sonu robotun kendi bekleme yerine kayar (ikinci robot bekleme alanının yanından çıkar).
			var edge := minf(distance, float(route.size() - 1) - distance)
			target += _picker_home_offset(robot_key) * clampf(1.0 - edge, 0.0, 1.0)
			if to != from:
				heading = Vector3(to.x - from.x, 0, to.y - from.y)
			if str(job["type"]) == "pick":
				carrying = clampi(int(progress * 4.0), 0, 3)
			else:
				carrying = 1
	# İki toplayıcı varsa her biri koridorun kendi şeridinden gider (biri bir yanda, öteki öbür yanda), böylece
	# karşılaşınca ya da aynı rafa gidince iç içe girmezler. Şerit dönüşlerde yumuşakça değişir.
	var lane_target := Vector3.ZERO
	if not job.is_empty() and heading != Vector3.ZERO and Automation.picker_count(state) >= 2:
		var side := -1.0 if robot_key == "picker" else 1.0
		var perp := Vector3(0, 0, 1) if absf(heading.x) > absf(heading.z) else Vector3(1, 0, 0)
		lane_target = perp * PICKER_LANE_OFFSET * side
	var lane: Vector3 = rs.get("lane", Vector3.ZERO)
	lane = lane.lerp(lane_target, minf(1.0, delta * 6.0))
	rs["lane"] = lane
	target += lane
	# Yön, rotanın o anki parçasından alınır: kare başına adım çok küçük olsa da robot gittiği yöne bakar.
	var turn := minf(1.0, delta * 10.0 * maxf(1.0, float(state.clock.speed)))
	if heading != Vector3.ZERO:
		robot.rotation.y = lerp_angle(robot.rotation.y, atan2(-heading.x, -heading.z), turn)
	var dir := target - robot.position
	# İşteyken robot rotanın (ve şeridinin) üstünde durur, köşe kesmez; iş yokken kısa adımlar yürüyerek yumuşatılır.
	if job.is_empty() and dir.length() > 0.05 and dir.length() < 1.0:
		if dir.length() > 0.1:
			robot.rotation.y = lerp_angle(robot.rotation.y, atan2(-dir.x, -dir.z), turn)
		robot.position = robot.position.move_toward(target, delta * 8.0)
	else:
		robot.position = target
	var stack: Node3D = robot.get_node("Body/Stack")
	if stack.get_child_count() != carrying:
		for c in stack.get_children():
			c.queue_free()
		for i in carrying:
			Props.carton(stack, Vector3(0.24, 0.16, 0.22), Vector3(-0.13 + (i % 2) * 0.26, 0.08 + (i / 2) * 0.17, 0))


## İkinci toplayıcı boştayken bekleme alanının yanında durur (iki robot üst üste binmesin).
func _picker_home_offset(robot_key: String) -> Vector3:
	return Vector3(0.75, 0, 0) if robot_key == "picker2" else Vector3.ZERO


func _picker_job_key(job: Dictionary) -> String:
	if str(job.get("type", "")) == "pick":
		var products: Array[String] = []
		for pid: String in job["cart"]:
			products.append(pid)
		products.sort()
		return "pick:%d:%s" % [int(job["order"]), ",".join(PackedStringArray(products))]
	return "putaway:%s" % str(job["carton"]["product_id"])


func _build_picker_route(job: Dictionary) -> Array[Vector2i]:
	var route: Array[Vector2i] = []
	var staging := grid.objects_of_kind("staging")
	if staging.is_empty():
		return route
	var home := grid.access_cell(staging[0])
	route.append(home)
	var current := home
	var stops: Array[Vector2i] = []
	if str(job["type"]) == "pick":
		var cart: Dictionary = job["cart"]
		for pid: String in cart:
			var shelves := state.shelves_for(pid)
			if not shelves.is_empty():
				stops.append(grid.access_cell(shelves[0]))
	else:
		var receiving := grid.objects_of_kind("receiving")
		if not receiving.is_empty():
			stops.append(grid.access_cell(receiving[0]))
		var target_shelf := state.putaway_target(str(job["carton"]["product_id"]))
		if target_shelf >= 0:
			stops.append(grid.access_cell(target_shelf))
	stops.append(home)
	for destination: Vector2i in stops:
		# Robot koridorlarda dik gider (insan gibi çapraz kesmez).
		var path := grid.orthogonal_route(grid.find_path(current, destination))
		if path.is_empty():
			var fallback: Array[Vector2i] = [home]
			return fallback
		for index in range(1, path.size()):
			route.append(path[index])
		current = destination
	return route

## Bekleme alanında robotun bıraktığı (paketlenmeyi bekleyen) sepet sayısı kadar kutu.
func _refresh_staging(id: int) -> void:
	var n := 0
	for o: Order in state.orders.values():
		if o.status == Order.Status.NEW and o.is_staged() and o.total_units() > 0:
			n += 1
	var node: Node3D = _visuals.get(id)
	if node == null:
		return
	var stack: Node3D = node.get_node_or_null("Stack")
	if stack == null or stack.get_child_count() == mini(n, 6):
		return
	for c in stack.get_children():
		c.queue_free()
	for i in mini(n, 6):
		Props.carton(stack, Vector3(0.3, 0.22, 0.3), Vector3(-0.7 + (i % 3) * 0.7, 0.11 + (i / 3) * 0.23, 0))
	(node.get_node("Label") as Label3D).text = "Bekleme alanı · %d" % n if n > 0 else "Bekleme alanı"


# --- Girdi ---------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	# Esc: açık menü/pencere varsa onu kapatır, yoksa duraklatma menüsünü açar.
	if event.is_action_pressed(&"cancel"):
		if _pause.visible:
			_close_pause()
		elif _modal.visible:
			return
		elif _management.visible:
			_management.close_window()
		elif _settings.visible:
			_toggle_settings()
		else:
			_open_pause()
		get_viewport().set_input_as_handled()
		return
	if _modal.visible or _pause.visible:
		return
	if event.is_action_pressed(&"pause"):
		_set_speed(_speed_before_pause if state.clock.speed == 0 else 0)
	elif event.is_action_pressed(&"speed_1"):
		_set_speed(1)
	elif event.is_action_pressed(&"speed_2"):
		_set_speed(2)
	elif event.is_action_pressed(&"speed_4"):
		_set_speed(4)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			if _cam.consume_drag():
				return
			var cell := _cell_at(mb.position)
			if cell.x < 0:
				return
			_play_click(cell)
		elif mb.button_index == MOUSE_BUTTON_RIGHT and not mb.pressed:
			# Sağ tık rafa: sepetten o ürünü bir adet rafa geri bırak.
			var rcell := _cell_at(mb.position)
			if rcell.x < 0 or _cam.consume_drag():
				return
			var rid := _rack_id_for_click(rcell)
			if rid >= 0 and grid.objects[rid]["kind"] == "rack":
				_play_click(rcell, true)


func _cell_at(screen_pos: Vector2) -> Vector2i:
	var hit: Variant = _cam.ground_point(screen_pos)
	if hit == null:
		return Vector2i(-1, -1)
	var p: Vector3 = hit
	var c := Vector2i(floori(p.x), floori(p.z))
	if not Rect2i(Vector2i.ZERO, grid.size).has_point(c):
		return Vector2i(-1, -1)
	return c


func _play_click(cell: Vector2i, right := false) -> void:
	if state.player.is_moving():
		if not _queued_world_clicks.is_empty():
			var last_click: Dictionary = _queued_world_clicks.back()
			if last_click["cell"] == cell and bool(last_click["right"]) == right:
				return
		if _queued_world_clicks.size() >= MAX_QUEUED_WORLD_CLICKS:
			_show_message("Tıklama kuyruğu dolu — biraz bekleyip tekrar dene")
			return
		_queued_world_clicks.append({"cell": cell, "right": right})
		return
	var id := _rack_id_for_click(cell)
	var target := cell
	_pending = {}
	if id >= 0 and grid.objects[id]["kind"] == "office":
		_queued_world_clicks.clear()
		_open_management()
		return
	if id >= 0:
		target = grid.access_cell(id)
		match grid.objects[id]["kind"]:
			"rack":
				# Sepette bu raftan fazla/yanlış ürün varsa (ya da sağ tık) önce geri bırakılır.
				var rs: Shelf = state.shelves.get(id)
				var extra := rs != null and rs.is_assigned() and state.cart_excess().has(rs.product_id)
				_pending = {"type": "putback" if right or extra else "pick", "id": id}
			"table":
				_pending = {"type": "pack", "id": id}
			"receiving":
				_pending = {"type": "take", "id": id}
		if grid.objects[id]["kind"] == "rack" and not state.player.carton.is_empty():
			_pending = {"type": "store", "id": id}
	elif not grid.is_walkable(cell):
		_show_message("Oraya gidilemez")
		return
	var path := grid.find_path(state.player.cell, target)
	if path.is_empty() and state.player.cell != target:
		_pending = {}
		_show_message("Oraya giden yol kapalı")
		return
	state.player.follow(path)
	if not state.player.is_moving():
		_on_player_arrived()


## Rafın kendi hücresine ya da hemen yanındaki boş karoya tıklamak rafı seçer.
func _rack_id_for_click(cell: Vector2i) -> int:
	var id := grid.object_at(cell)
	if id >= 0:
		return id
	for offset: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var neighbor := cell + offset
		id = grid.object_at(neighbor)
		if id >= 0 and grid.objects[id]["kind"] == "rack":
			return id
	return -1


func _on_putback_excess() -> void:
	var n := state.put_back_excess()
	if n > 0:
		_show_message("%d fazla ürün rafına geri kondu" % n, 3.0)
		for id: int in state.shelves:
			_refresh_visual(id)
	_refresh_ui()


func _on_batch_add(id: int) -> void:
	var o: Order = state.orders.get(id)
	match state.add_to_batch(id):
		"ok":
			_show_message("%s tura eklendi — %d sipariş birlikte toplanıyor; sarı raflardan topla" % [o.display_code(), state.picking_orders().size()], 4.0)
		"full":
			_show_message("Bir turda en çok %d sipariş toplanır" % state.batch_limit(), 3.5)
		"cart":
			_show_message("Sepete sığmaz — turdaki siparişler en çok %d adet olabilir" % state.cart_capacity(), 3.5)
		"no_active":
			_on_select_order(id)
			return
		_:
			_show_message("Bu sipariş tura eklenemez", 3.0)
	_refresh_ui()


func _on_batch_remove(id: int) -> void:
	if state.remove_from_batch(id):
		var hint := " — fazla ürünleri rafına bırak" if not state.cart_excess().is_empty() else ""
		_show_message("%s turdan çıktı%s" % [state.orders[id].display_code(), hint], 3.5)
	_refresh_ui()


func _on_release_order() -> void:
	if state.release_order():
		_pending = {}
		_queued_world_clicks.clear()
		_show_message("Sipariş bırakıldı — sepetteki ürünler rafına kondu", 3.0)
	_refresh_ui()


func _go_to_table() -> void:
	var tables := grid.objects_of_kind("table")
	if tables.is_empty():
		_show_message("Depoda paketleme masası yok")
		return
	_play_click(grid.object_cells(tables[0])[0])


func _on_player_arrived() -> void:
	if _pending.is_empty():
		if not _queued_world_clicks.is_empty():
			call_deferred("_play_next_queued_click")
		return
	var job := _pending
	_pending = {}
	match job["type"]:
		"putback":
			var ps: Shelf = state.shelves.get(job["id"])
			match state.put_back(job["id"]):
				"ok":
					Sfx.play("pick", -4.0)
					_show_message("−1 %s rafa geri kondu" % data.products[ps.product_id]["name"], 1.5)
					_refresh_visual(job["id"])
				"not_in_cart":
					_show_message("Sepette bu üründen yok")
				"full":
					_show_message("Raf dolu — başka rafına bırak")
				"unassigned":
					_show_message("Bu rafa ürün atanmamış")
		"pick":
			var s: Shelf = state.shelves.get(job["id"])
			match state.pick_from(job["id"]):
				"ok":
					_show_message("+1 %s" % data.products[s.product_id]["name"], 1.5)
					_refresh_visual(job["id"])
				"unassigned":
					_show_message("Bu rafa ürün atanmamış")
				"cart_full":
					_show_message("El arabası dolu — paketleme masasına git")
				"empty":
					_show_message("Rafta stok yok")
		"pack":
			_try_open_packing()
		"take":
			_take_carton()
		"store":
			var stored := state.store_carton(job["id"])
			var sh: Shelf = state.shelves[job["id"]]
			if stored > 0:
				_show_message("+%d %s rafa dizildi" % [stored, data.products[sh.product_id]["name"]], 2.0)
				_refresh_visual(job["id"])
			else:
				_show_message("Koli bu rafa uymuyor — ürünün rafına götür")
	_refresh_ui()
	if _modal.visible or _management.visible or _pause.visible:
		_queued_world_clicks.clear()
	elif not _queued_world_clicks.is_empty():
		call_deferred("_play_next_queued_click")


func _play_next_queued_click() -> void:
	if state.player.is_moving() or _modal.visible or _management.visible or _pause.visible:
		return
	if _queued_world_clicks.is_empty():
		return
	var click: Dictionary = _queued_world_clicks.pop_front()
	_play_click(click["cell"], bool(click["right"]))


## Mal kabulde: elde koli varsa geri bırak; yoksa rafı hazır ilk koliyi al ve rafına yürü.
func _take_carton() -> void:
	if not state.player.carton.is_empty():
		state.return_carton()
		_show_message("Koli mal kabule bırakıldı")
		return
	if state.receiving.is_empty():
		_show_message("Mal kabulde koli yok — Depo yönetimi › Stok sekmesinden tedarik sipariş et")
		return
	var target := state.take_carton()
	if target < 0:
		_show_message("Kolilerin rafı yok ya da raflar dolu — Depo yönetimi › Stok sekmesinden raf ata")
		return
	var path := grid.find_path(state.player.cell, grid.access_cell(target))
	if path.is_empty() and state.player.cell != grid.access_cell(target):
		state.return_carton()
		_show_message("Rafa giden yol kapalı — koli mal kabulde bekliyor")
		return
	_pending = {"type": "store", "id": target}
	state.player.follow(path)
	if not state.player.is_moving():
		_on_player_arrived()


func _try_open_packing() -> void:
	var p := state.begin_packing()
	if p == null:
		var o := state.active_order()
		if o == null:
			_show_message("Önce soldaki panelden bir sipariş seç (Hazırla) — masada hazır sipariş yok")
		else:
			_show_message("Sepette eksik ürün var — sarı işaretli raflara git")
		return
	_open_modal(true)
	_modal.color.a = 0.0   # yakın planda sahne görünür kalsın; tıklamalar yine dünyaya gitmez
	_open_pack_view(p)
	_packing.open(p)


func _close_packing() -> void:
	if _packing.visible:
		_packing.close_screen()


## Masaya yakın plan: kutu ve ürünler masanın üstünde, kamera açısı değişmeden yaklaşır.
func _open_pack_view(p: Packing) -> void:
	_free_pack_view()
	var tables := grid.objects_of_kind("table")
	if tables.is_empty() or not _visuals.has(tables[0]):
		return
	_pack_view = PackView.new(data)
	_pack_view.state = state
	_visuals[tables[0]].add_child(_pack_view)
	_pack_view.rotation_degrees.y = 90.0 * int(grid.objects[tables[0]]["rot"])   # dünya yönünde: önü kameraya
	_pack_view.sync(p)
	# İşçi masanın kamera tarafında (güney), masaya dönük; kamera güneydoğudan, işçinin sağ
	# omzunun üstünden bakar (işçi kutuyu kapatmaz). Yazılar ve tabelalar gizlenir.
	_player_node.rotation.y = float(grid.objects[tables[0]]["rot"]) * -PI * 0.5
	# Odak kutu ile masa ekranının arasında: ikisi de üst bar ile alt paket panelinin arasında tam görünür.
	var fp := _pack_view.focus_point()
	if _table_screen != null and is_instance_valid(_table_screen):
		fp = fp.lerp(_table_screen.global_position, 0.45)
	_cam.focus(fp, 3.0, 0.6, 25.0, -48.0)
	_set_world_labels(false)


## Sahnedeki havada duran yazılar (Paketleme, Bekleme alanı, raf işaretleri...): yakın planda gizlenir.
func _set_world_labels(on: bool) -> void:
	for n: Node3D in _visuals.values():
		for l in n.find_children("*", "Label3D", true, false):
			if (l as Label3D).billboard != BaseMaterial3D.BILLBOARD_DISABLED:
				(l as Label3D).visible = on


func _free_pack_view() -> void:
	if _pack_view != null:
		_pack_view.queue_free()
		_pack_view = null


func _on_packing_changed() -> void:
	if _pack_view != null and is_instance_valid(_pack_view):
		_pack_view.sync(_packing.packing)
	var p := _packing.packing
	if p != null and int(p.step) != _last_pack_step:
		match p.step:
			Packing.Step.BOX_SELECTED:
				Sfx.play("box")
			Packing.Step.TAPED:
				Sfx.play("tape")
			Packing.Step.LABELED:
				Sfx.play("print")
		_last_pack_step = int(p.step)


func _on_packing_finished(sent: bool) -> void:
	_open_modal(false)
	_modal.color.a = 0.35
	_cam.unfocus()
	# Havadaki yazılar kamera geri çekildikten sonra açılır (yakındayken dev görünmesinler).
	get_tree().create_timer(0.5).timeout.connect(func() -> void:
		if not _cam.focused:
			_set_world_labels(true))
	# Gönderilen kutuyu banttaki paket görseli aynı yerden devralır (iki kutu görünmez).
	_free_pack_view()
	_last_pack_step = -1
	if sent:
		Sfx.play("send")
	if sent:
		var next := state.active_order()
		if next != null and next.status == Order.Status.PICKING and state.cart_covers(next):
			_show_message("Paket banda kondu — sıradaki %s sepette hazır, masada paketle" % next.display_code(), 3.0)
		elif next != null and next.status == Order.Status.PICKING:
			_show_message("Paket banda kondu — sıradaki %s için eksikleri topla" % next.display_code(), 3.0)
		else:
			_show_message("Paket banda kondu — rampaya gidiyor", 2.5)
	_refresh_ui()


func _on_select_order(id: int) -> void:
	if state.select_order(id):
		var o := state.orders[id]
		if state.waiting_for_stock(o):
			_show_message("%s için stok yetersiz — sipariş stok bekliyor" % o.display_code(), 4.0)
		else:
			_show_message("%s hazırlanıyor — sarı işaretli raflardan topla, sonra masaya git" % o.display_code(), 4.0)
	elif state.player.cart_units() > 0:
		_show_message("Sepette ürün var — siparişi değiştirmeden önce tamamla ya da siparişi bırak", 4.0)
	elif state.orders.has(id) and (state.orders[id].picker > 0 or state.orders[id].packer > 0):
		_show_message("Bu sipariş bir çalışan tarafından hazırlanıyor", 4.0)
	_refresh_ui()


func _toggle_orders_panel() -> void:
	_orders.visible = not _orders.visible
	_orders_quick.visible = not _orders.visible
	_table_quick.visible = not _orders.visible
	_orders_toggle.text = "%s · %d açık" % ["Sipariş panelini gizle" if _orders.visible else "Sipariş panelini aç", state.open_order_count()]


func _refresh_orders_quick() -> void:
	if _orders_toggle == null:
		return
	_orders_toggle.text = "%s · %d açık" % ["Sipariş panelini gizle" if _orders.visible else "Sipariş panelini aç", state.open_order_count()]
	if _orders_quick == null:
		return
	var active := state.active_order()
	_orders_quick.text = "Seçili %s · başka sipariş seç" % active.display_code() if active != null else "Sıradaki siparişi seç"
	_table_quick.disabled = active == null


func _quick_select_order() -> void:
	var candidates: Array[Order] = []
	for o: Order in state.panel_orders():
		if o.status in [Order.Status.NEW, Order.Status.PICKING] and o.picker != Automation.ROBOT and o.packer == 0:
			candidates.append(o)
	if candidates.is_empty():
		_show_message("Seçilebilecek sipariş yok")
		return
	var next_index := 0
	for i in candidates.size():
		if candidates[i].id == state.active_order_id:
			next_index = (i + 1) % candidates.size()
			break
	_on_select_order(candidates[next_index].id)


func _on_courier(id: int) -> void:
	state.call_courier(id)
	_handle_events()
	_refresh_ui()


func _on_new_day() -> void:
	_open_modal(false)
	state.start_next_day()
	_show_message("Gün %d başladı" % state.clock.day(), 2.5)
	_save_now()
	_refresh_ui()
	if not state.upgrade_offer.is_empty():
		if _info.visible:
			_upgrade_pending = true
		else:
			_open_upgrades()


## Haftalık yükseltme penceresi; açıkken oyun durur.
func _open_upgrades() -> void:
	if _upgrade_speed < 0:
		_upgrade_speed = state.clock.speed
		state.clock.set_speed(0)
	_open_modal(true)
	_upgrade_dialog.open()


func _on_upgrade_buy(id: String) -> void:
	var r := Upgrades.buy(state, id)
	if r == "ok":
		Sfx.play("cash", -2.0, 0.0)
		_show_message("%s alındı (kademe %d)" % [str(Upgrades.info(data, id)["name"]), Upgrades.level_of(state, id)], 4.0)
		_upgrade_dialog.visible = false
		_on_upgrade_closed()
	else:
		_show_message("Kasa yetmiyor" if r == "money" else "Bu yükseltme artık alınamıyor", 3.0)


func _on_upgrade_closed() -> void:
	_open_modal(false)
	if _upgrade_speed >= 0:
		state.clock.set_speed(_upgrade_speed)
		_upgrade_speed = -1
	_refresh_ui()
	_pump_info()


# --- Kayıt, bilgi pencereleri -------------------------------------------------------------

func _save_now() -> bool:
	_autosave_timer = AUTOSAVE_SECONDS
	var ok := SaveIO.save_local(state)
	if _settings != null:
		_settings.set_last_saved("Son kayıt: %s" % Time.get_time_string_from_system() if ok else "⚠ Kayıt yazılamadı")
	return ok


func _on_save_requested() -> void:
	_show_message("Kaydedildi" if _save_now() else "Kayıt yazılamadı", 2.0)


func _on_exported(where: String) -> void:
	_show_message("Kayıt dosyası: %s" % where.get_file() if where != "" else "Kayıt dosyası yazılamadı", 4.0)


## İçe aktarılan dosya önce doğrulanır; geçerliyse sahne o kayıtla yeniden açılır.
func _on_imported(text: String) -> void:
	var r := SaveGame.parse(data, text)
	if not r["ok"]:
		_queue_info("Kayıt yüklenemedi", str(r["error"]) + "\n\nMevcut oyunun değişmedi.")
		return
	SaveIO.pending_text = text
	get_tree().reload_current_scene()


## Yeni oyuncu: ad, karakter ve depo adı sorulur. Açıkken oyun durur, dünyaya tıklanmaz.
func _open_profile() -> void:
	_profile_speed = state.clock.speed
	state.clock.set_speed(0)
	_open_modal(true)
	_modal.color.a = 0.0          # profil ekranının kendi karartması var
	_profile_screen.open()


func _on_profile_done(player_name: String, gender: String, warehouse: String) -> void:
	state.profile.apply(player_name, gender, warehouse)
	_modal.color.a = 0.35
	_open_modal(false)
	# Karakter modeli seçilen karaktere göre yeniden kurulur.
	var t := _player_body.transform
	_player_body.queue_free()
	_player_body = Props.person(Color("#F28C28"), Props.HAZARD, state.profile.gender == "female")
	_player_body.transform = t
	_player_node.add_child(_player_body)
	_building.set_sign_name(state.profile.warehouse)
	if Tutorial.is_active(state):
		# Öğreticide ilk sipariş beklemeden gelsin.
		state.next_order_at = mini(state.next_order_at, state.clock.minute + 2)
	state.clock.set_speed(maxi(_profile_speed, 1))
	_profile_speed = -1
	_tutorial_card.show_step(state)
	_show_message("%s açıldı. Kolay gelsin, %s!" % [state.profile.warehouse, state.profile.display_name()], 5.0)
	_refresh_ui()
	_save_now()


func _on_new_game_requested() -> void:
	SaveIO.pending_new_game = true
	get_tree().reload_current_scene()


func _queue_info(title: String, body: String) -> void:
	_info_queue.append({"title": title, "body": body})


## Sıradaki bilgi penceresini açar (başka bir pencere açıkken bekler). Açıkken oyun durur.
func _pump_info() -> void:
	if _info.visible or _modal.visible or _info_queue.is_empty():
		return
	var i: Dictionary = _info_queue.pop_front()
	if _info_speed < 0:
		_info_speed = state.clock.speed
		state.clock.set_speed(0)
	_open_modal(true)
	_info.show_info(i["title"], i["body"])


func _on_info_closed() -> void:
	_open_modal(false)
	if _info_queue.is_empty() and _info_speed >= 0:
		state.clock.set_speed(_info_speed)
		_info_speed = -1
	_refresh_ui()
	if _upgrade_pending and _info_queue.is_empty() and not state.upgrade_offer.is_empty():
		_upgrade_pending = false
		_open_upgrades()


func _on_zone_bought(_id: String) -> void:
	_rebuild_floor()
	_cam.bounds = Rect2(Vector2(-12, -9), Vector2(grid.size) + Vector2(22, 17))
	_building.rebuild()
	_aisles_dirty = true
	_handle_events()
	_refresh_ui()


## Anlaşma imzalandı ya da kendi kargomuzun adı değişti: rampa tabelaları ve kapı yazıları yenilenir.
func _on_carriers_changed() -> void:
	for cid: String in state.ramp_objects:
		_refresh_visual(state.ramp_objects[cid])
	_building.rebuild()
	_handle_events()
	_refresh_ui()


# --- Pencereler ------------------------------------------------------------------------------

## Depo yönetimi penceresi (Stok · Otomasyon · Raflar · Depo ve seviye). Ofise tıklayınca da açılır.
func _toggle_management() -> void:
	if _management.visible:
		_management.close_window()
	else:
		_open_management()


func _open_management(tab: int = -1) -> void:
	_settings.visible = false
	_management.open(tab)
	_refresh_ui()


func _toggle_settings() -> void:
	_settings.visible = not _settings.visible
	if _settings.visible:
		_management.close_window()
	_refresh_ui()


func _toggle_sound() -> void:
	_top_bar.muted = not _top_bar.muted
	AudioServer.set_bus_mute(0, _top_bar.muted)
	_top_bar.refresh()


# --- Fare üstü ------------------------------------------------------------------------------

func _update_hover() -> void:
	var mp := get_viewport().get_mouse_position()
	_tooltip.visible = false
	var over_ui := get_viewport().gui_get_hovered_control() != null
	var cell := Vector2i(-1, -1) if over_ui or _modal.visible else _cell_at(mp)
	if cell.x < 0:
		_hover.visible = false
		_set_outline(-1)
		return
	_hover.visible = true
	_hover.position = Vector3(cell.x + 0.5, 0.02, cell.y + 0.5)
	var id := grid.object_at(cell)
	_set_outline(id if id >= 0 and not grid.objects[id]["kind"] in ["conveyor", "sorter"] else -1)
	var tip := ""
	if id >= 0 and state.shelves.has(id):
		tip = _shelf_tooltip(state.shelves[id])
	elif id >= 0 and grid.objects[id]["kind"] == "ramp":
		var cid := state.carrier_of_ramp_object(id)
		var nxt := state.next_pickup(cid)
		tip = "%s alanı\nPaket: %d/%d\nSonraki alım: %s" % [state.carrier_name(cid), state.ramps[cid].size(),
			state.ramp_capacity(cid), UiStyle.clock_text(nxt) if nxt >= 0 else "yarın"]
	elif id >= 0 and grid.objects[id]["kind"] == "receiving":
		tip = "Mal kabul alanı: %d koli\nTıkla: koliyi alıp rafına taşı" % state.receiving.size()
		if state.unassigned_cartons() > 0:
			tip += "\n⚠ %d kolinin rafı yok" % state.unassigned_cartons()
	elif id >= 0 and grid.objects[id]["kind"] == "office":
		tip = "Ofis\nTıkla: Depo yönetimi (stok, otomasyon, raflar, seviye)"
	elif id >= 0 and grid.objects[id]["kind"] == "sorter":
		tip = "Ayırıcı\nPaketler firmasının kızağından alanına iner"
	elif id >= 0 and grid.objects[id]["kind"] == "table":
		tip = "Paketleme masası\nSeçili siparişin ürünleri sepetteyse tıkla"
	if tip != "":
		_tooltip.text = tip
		_tooltip.visible = true
		_tooltip.position = mp + Vector2(16, 16)


func _robot_name(key: String) -> String:
	return str(Automation.info(data, Automation.ROBOT_IDS.get(key, "")).get("name", "Robot"))

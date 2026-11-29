## Depo sahnesi: GameState'i gösterir ve oyuncu girdisini ona iletir.
## Oyun kuralı burada değil, src/core içindedir.
extends Node3D

const CATEGORY_COLORS := {
	"electronics": Color("#4f7cac"),
	"home": Color("#c9844f"),
	"stationery": Color("#6aa56a"),
}
const CARRIER_COLORS := Building.CARRIER_COLORS
const COLOR_GRID := Color(0, 0, 0, 0.12)
const COLOR_OK := Color(0.3, 0.85, 0.4, 0.45)
const COLOR_BAD := Color(0.95, 0.3, 0.25, 0.45)
const COLOR_CARTON := Color("#c8a06a")
const PIECES: Array[String] = ["rack", "table"]
const FEED_Y := 1.9            # masadan banda giden askı hattının yüksekliği
const BELT_X := 10.5           # yer bandının ekseni (x=10 sütunu)
const AUTOSAVE_SECONDS := 120.0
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
var _feeder: Node3D
var _anim_time := 0.0
var _receiving_count := -1
var _hover: MeshInstance3D
var _sun: DirectionalLight3D
var _env: Environment
var _aisles: Node3D
var _aisles_dirty := true
var _outlined := -1                  # fare altında dış çizgisi çizilen nesne
var _outline_mat: ShaderMaterial
var _ghost: MeshInstance3D
var _packages: Dictionary[int, Node3D] = {}  # bant üstündeki paketler
var _ramp_counts: Dictionary[String, int] = {}

var _pending := {}           # vardığında yapılacak iş: {"type": "pick"|"pack", "id": int}
var _build_mode := false
var _piece := 0
var _piece_rot := 0
var _moving_id := -1
var _speed_before_pause := 1
var _ui_timer := 0.0

var _top_bar: TopBar
var _orders: OrderPanel
var _stock: StockPanel
var _automation_panel: AutomationPanel
var _robot_nodes: Dictionary[String, Node3D] = {}    # "picker"/"packer"/"tape"/"label" -> düğüm
var _packing: PackingScreen
var _pack_view: PackView
var _report: DayReport
var _modal: ColorRect
var _build_bar: PanelContainer
var _piece_buttons: Array[Button] = []
var _message: Label
var _tooltip: Label
var _message_timer := 0.0
var _depot: DepotPanel
var _settings: SettingsPanel
var _management: ManagementWindow
var _build_tab: BuildTab
var _info: InfoDialog
var _info_queue: Array[Dictionary] = []
var _info_speed := -1          # bilgi penceresi açılırken durdurulan hız
var _save_io: SaveIO
var _autosave_timer := AUTOSAVE_SECONDS
var _startup_message := ""


func _ready() -> void:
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
	_cam.bounds = Rect2(Vector2.ZERO, Vector2(grid.size)).grow(4.0)
	_cam.position = Vector3(6, 0, 5)
	add_child(_cam)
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
	_feeder = Node3D.new()
	add_child(_feeder)
	for id: int in grid.objects:
		_refresh_visual(id)
	_build_feeder()
	_build_player()
	_build_markers()
	_build_ui()
	_building.update_walls(_cam.yaw_deg, 0.0)
	_refresh_ui()
	# Soldaki sipariş paneli depoyu örtmesin: depoyu ekranın sağına al.
	_cam.pan_pixels(Vector2(150, 0))
	_show_message(_startup_message, 6.0)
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
		_startup_message = "Yeni oyun başladı. " + TUTORIAL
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
	_startup_message = TUTORIAL if r.get("missing", false) else "Kayıt okunamadı, yeni oyun başladı (%s)" % r["error"]
	return {}


# --- Ortam ve zemin ---------------------------------------------------------------

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#BFDCEB")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#DCE3EC")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color("#BFDCEB")
	env.fog_density = 0.004
	_env = env
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -38, 0)
	sun.light_color = Color("#FFF4E2")
	sun.light_energy = 1.05
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.75
	sun.directional_shadow_max_distance = 70.0
	add_child(sun)
	_sun = sun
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
	if _building != null and _floor_root.get_child_count() > 0:
		_building.rebuild()
	for z: Dictionary in grid.zones:
		if not z["unlocked"]:
			continue
		var r: Rect2i = z["rect"]
		var plane := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(r.size)
		pm.material = Props.mat(Building.FLOOR)
		plane.mesh = pm
		plane.position = Vector3(r.position.x + r.size.x * 0.5, 0, r.position.y + r.size.y * 0.5)
		_floor_root.add_child(plane)
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_LINES, _mat(COLOR_GRID, true))
	for z: Dictionary in grid.zones:
		if not z["unlocked"]:
			continue
		var r: Rect2i = z["rect"]
		for x in range(r.position.x, r.end.x + 1):
			im.surface_add_vertex(Vector3(x, 0.01, r.position.y))
			im.surface_add_vertex(Vector3(x, 0.01, r.end.y))
		for y in range(r.position.y, r.end.y + 1):
			im.surface_add_vertex(Vector3(r.position.x, 0.01, y))
			im.surface_add_vertex(Vector3(r.end.x, 0.01, y))
	im.surface_end()
	var lines := MeshInstance3D.new()
	lines.mesh = im
	lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_floor_root.add_child(lines)


## Masadan yer bandına askı hattı: masa taşınınca yeniden kurulur.
func _build_feeder() -> void:
	for c in _feeder.get_children():
		c.queue_free()
	var tables := grid.objects_of_kind("table")
	if tables.is_empty():
		return
	var tc := _footprint_center(grid.object_cells(tables[0]))
	var drop := _feed_drop_z(tc.z)
	var dark := Color("#3B3F46")
	var a := Vector3(tc.x, FEED_Y, tc.z)
	var b := Vector3(BELT_X, FEED_Y, drop)
	var mid := Vector3(a.x, FEED_Y, b.z)
	for seg: Array in [[a, mid], [mid, b]]:
		var p0: Vector3 = seg[0]
		var p1: Vector3 = seg[1]
		var l := p0.distance_to(p1)
		if l < 0.05:
			continue
		var rail := Props.box(_feeder, Vector3(0.36 if absf(p1.x - p0.x) < 0.01 else l, 0.06, l if absf(p1.x - p0.x) < 0.01 else 0.36), dark, (p0 + p1) * 0.5 + Vector3(0, -0.2, 0))
		rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for p: Vector3 in [a, mid, b]:
		Props.box(_feeder, Vector3(0.06, FEED_Y - 0.2, 0.06), Props.METAL_DARK, Vector3(p.x + 0.25, (FEED_Y - 0.2) * 0.5, p.z + 0.25))
	# Bandın üstüne inen oluk
	Props.box(_feeder, Vector3(0.4, FEED_Y - Props.BELT_TOP - 0.25, 0.4), Color("#A7ADB5"), Vector3(BELT_X, (FEED_Y - 0.2 + Props.BELT_TOP + 0.05) * 0.5, drop))


## Paketin banda indiği nokta: masanın hizası, bandın boyu içinde.
func _feed_drop_z(z: float) -> float:
	return clampf(z, 1.4, 8.6)


func _label3d(text: String, size: int = 40) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.006
	l.outline_size = 10
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	return l


func _build_player() -> void:
	_player_node = Node3D.new()
	_player_body = Props.person(Color("#F28C28"))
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
	_ghost = MeshInstance3D.new()
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.visible = false
	add_child(_ghost)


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
	_orders.offset_right = 312
	_orders.offset_top = 76
	_orders.offset_bottom = -12
	_orders.select_requested.connect(_on_select_order)
	_orders.courier_requested.connect(_on_courier)
	_orders.release_requested.connect(_on_release_order)
	_orders.table_requested.connect(_go_to_table)
	root.add_child(_orders)

	_stock = StockPanel.new(state)
	_stock.message.connect(_show_message)
	_automation_panel = AutomationPanel.new(state)
	_automation_panel.message.connect(_show_message)
	_build_tab = BuildTab.new(state, PIECES)
	_build_tab.place_requested.connect(_on_place_requested)
	_build_tab.edit_requested.connect(_on_place_requested.bind(-1))
	_depot = DepotPanel.new(state)
	_depot.message.connect(_show_message)
	_depot.zone_bought.connect(_on_zone_bought)
	var tabs: Array[Control] = [_stock, _automation_panel, _build_tab, _depot]
	_management = ManagementWindow.new(state, tabs)
	_management.closed.connect(_refresh_ui)

	_settings = SettingsPanel.new()
	_settings.save_requested.connect(_on_save_requested)
	_settings.export_requested.connect(func() -> void: _save_io.export_save(state))
	_settings.import_requested.connect(func() -> void: _save_io.import_save())
	_settings.new_game_requested.connect(_on_new_game_requested)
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
	_message.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_message.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_message.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_message.offset_top = -58
	_message.offset_bottom = -20
	_message.visible = false
	root.add_child(_message)

	var help := UiStyle.label("Sol tık: yürü / al · Sol sürükle: kaydır · Sağ sürükle: döndür · Tekerlek: yakınlaştır", 12, Color(1, 1, 1, 0.92), true)
	var hsb := UiStyle.panel(Color(UiStyle.DARK, 0.62), 14, 0)
	hsb.content_margin_left = 12
	hsb.content_margin_right = 12
	hsb.content_margin_top = 5
	hsb.content_margin_bottom = 5
	help.add_theme_stylebox_override("normal", hsb)
	help.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	help.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	help.grow_vertical = Control.GROW_DIRECTION_BEGIN
	help.offset_right = -12
	help.offset_bottom = -12
	help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(help)

	_build_bar = PanelContainer.new()
	_build_bar.add_theme_stylebox_override("panel", UiStyle.shadowed(UiStyle.card(14, 8), 10))
	_build_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_build_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_build_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_build_bar.offset_top = -126
	_build_bar.offset_bottom = -70
	var bb := HBoxContainer.new()
	bb.add_theme_constant_override("separation", 6)
	_build_bar.add_child(bb)
	bb.add_child(TopBar._center(Icon.make("build", 18)))
	bb.add_child(TopBar._center(UiStyle.label("İnşa", 14, UiStyle.TEXT, true)))
	for i in PIECES.size():
		var b := UiStyle.button(WarehouseGrid.KINDS[PIECES[i]]["name"], 14)
		b.toggle_mode = true
		b.pressed.connect(_select_piece.bind(i))
		bb.add_child(b)
		_piece_buttons.append(b)
	var rot := UiStyle.button("Döndür (R)", 14)
	rot.pressed.connect(_rotate_piece)
	bb.add_child(rot)
	var done := UiStyle.button("Bitti", 14, "primary")
	done.pressed.connect(_set_build_mode.bind(false))
	bb.add_child(done)
	_build_bar.visible = false
	root.add_child(_build_bar)

	_tooltip = UiStyle.label("", 13, UiStyle.TEXT, true)
	_tooltip.add_theme_stylebox_override("normal", UiStyle.shadowed(UiStyle.card(8, 8), 6))
	_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip.visible = false
	root.add_child(_tooltip)

	root.add_child(_management)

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


func _refresh_ui() -> void:
	_top_bar.refresh()
	_top_bar.settings_button.set_pressed_no_signal(_settings.visible)
	_management.refresh()
	_orders.refresh()
	_refresh_table_labels()
	for i in _piece_buttons.size():
		_piece_buttons[i].set_pressed_no_signal(i == _piece and _moving_id < 0)
		var kind := PIECES[i]
		var open := state.piece_unlocked(kind)
		_piece_buttons[i].disabled = not open
		_piece_buttons[i].text = str(WarehouseGrid.KINDS[kind]["name"]) + ("" if open else " · Sv %d" % Progression.piece_level(data, kind))
	_refresh_rack_labels()
	_refresh_ramps()
	_refresh_receiving()


func _show_message(text: String, seconds := 3.5) -> void:
	_message.text = text
	_message_timer = seconds
	_message.modulate.a = 1.0
	_message.visible = text != ""


func _set_speed(s: int) -> void:
	if s == 0 and state.clock.speed != 0:
		_speed_before_pause = state.clock.speed
	state.clock.set_speed(s)
	_top_bar.refresh()


func _open_modal(on: bool) -> void:
	_modal.visible = on


# --- Gün ışığı, koridorlar, dış çizgi ----------------------------------------------

## Güneş gün boyunca doğudan batıya döner; sabah ılık, öğlen beyaz, akşam turuncu, mesai
## sonunda alacakaranlık. Akşamüstü lambalar yanar.
const DAYLIGHT := [
	# dakika, güneş rengi, güneş gücü, ortam gücü, gök rengi
	[480, Color("#FFD9B0"), 0.8, 0.45, Color("#CFE0EA")],
	[600, Color("#FFF4E2"), 1.05, 0.55, Color("#BFDCEB")],
	[930, Color("#FFF4E2"), 1.05, 0.55, Color("#BFDCEB")],
	[1080, Color("#FFC08A"), 0.85, 0.47, Color("#F0C9A4")],
	[1170, Color("#E08A6A"), 0.45, 0.36, Color("#8D7A9E")],
	[1200, Color("#8A8FD0"), 0.22, 0.28, Color("#323C5C")],
]


func _update_daylight() -> void:
	if _sun == null:
		return
	var m := float(state.clock.minute_of_day())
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
	var dayf := clampf((m - 480.0) / 720.0, 0.0, 1.0)
	_sun.rotation_degrees = Vector3(-30.0 - 26.0 * sin(dayf * PI), -80.0 + 110.0 * dayf, 0)
	_building.set_night(clampf((m - 1050.0) / 120.0, 0.0, 1.0))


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
	if o["kind"] == "table" and _feeder != null:
		_build_feeder()


func _make_piece_mesh(kind: String, id: int) -> Node3D:
	var root := Node3D.new()
	match kind:
		"rack":
			var shelf: Shelf = state.shelves.get(id)
			var col := Color("#B0B0B0")
			if shelf != null and shelf.is_assigned():
				col = CATEGORY_COLORS.get(data.products[shelf.product_id]["category"], col)
			var fill := 0.0 if shelf == null else float(shelf.count) / shelf.capacity
			root.add_child(Props.rack(fill, col))
			var label := _label3d("")
			label.position.y = 2.65
			label.name = "Label"
			root.add_child(label)
		"table":
			root.add_child(Props.table())
			var l := _label3d("Paketleme")
			l.position.y = 1.75
			l.name = "Label"
			root.add_child(l)
		"taper":
			root.add_child(Props.taper())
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
			root.add_child(stack)
			var label := _label3d("")
			label.position.y = 1.7
			label.name = "Label"
			root.add_child(label)
			_receiving_count = -1
		"conveyor":
			var sz: Vector2i = WarehouseGrid.KINDS["conveyor"]["size"]
			root.add_child(Props.conveyor(float(sz.y)))
		"ramp":
			var cid := state.carrier_of_ramp_object(id)
			root.add_child(Props.ramp(CARRIER_COLORS.get(cid, Color.YELLOW), str(data.carriers[cid]["name"])))
			var stack := Node3D.new()
			stack.name = "Stack"
			stack.position = Vector3(-0.05, 0.0, 0)
			root.add_child(stack)
			var label := _label3d("")
			label.position.y = 1.7
			label.name = "Label"
			root.add_child(label)
			_ramp_counts[cid] = -1
	return root


func _refresh_rack_labels() -> void:
	var active := state.active_order()
	for id: int in state.shelves:
		if not _visuals.has(id):
			continue
		var label: Label3D = _visuals[id].get_node_or_null("Label")
		if label == null:
			continue
		var s := state.shelves[id]
		if not s.is_assigned():
			label.text = "Atanmamış raf"
			label.modulate = Color(1, 1, 1, 0.7)
			continue
		var needed: bool = active != null and active.status == Order.Status.PICKING \
			and active.items.has(s.product_id) \
			and state.player.cart.get(s.product_id, 0) < active.items[s.product_id]
		label.text = "%s%s  %d/%d" % ["▶ " if needed else "", data.products[s.product_id]["name"], s.count, s.capacity]
		label.modulate = UiStyle.WARN if needed else Color.WHITE
		label.font_size = 48 if needed else 40


func _refresh_ramps() -> void:
	var unlocked := state.unlocked_carriers()
	for cid: String in state.ramp_objects:
		var id := state.ramp_objects[cid]
		if not _visuals.has(id):
			continue
		var node := _visuals[id]
		var label: Label3D = node.get_node("Label")
		var cname: String = data.carriers[cid]["name"]
		if not cid in unlocked:
			label.text = "%s\n(kilitli, Sv %d)" % [cname, int(data.carriers[cid]["level"])]
			label.modulate = Color(1, 1, 1, 0.45)
			continue
		var count: int = state.ramps[cid].size()
		var nxt := state.next_pickup(cid)
		label.text = "%s  %d/%d\nalım %s" % [cname, count, state.ramp_capacity(cid), UiStyle.clock_text(nxt) if nxt >= 0 else "yarın"]
		label.modulate = Color.WHITE
		if _ramp_counts.get(cid, -1) != count:
			_ramp_counts[cid] = count
			var stack: Node3D = node.get_node("Stack")
			for c in stack.get_children():
				c.queue_free()
			for i in count:
				Props.carton(stack, Vector3(0.34, 0.26, 0.34), Vector3(-0.17 + (i % 2) * 0.36, (i / 6) * 0.27, -0.6 + ((i / 2) % 3) * 0.4))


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

func _belt_path(cid: String) -> PackedVector3Array:
	var table := grid.objects_of_kind("table")[0]
	var tc := _footprint_center(grid.object_cells(table))
	var rc := _footprint_center(grid.object_cells(state.ramp_objects[cid]))
	var drop := _feed_drop_z(tc.z)
	var on_belt := Props.BELT_TOP + 0.01
	return PackedVector3Array([
		Vector3(tc.x, 0.95, tc.z), Vector3(tc.x, FEED_Y - 0.15, tc.z), Vector3(tc.x, FEED_Y - 0.15, drop),
		Vector3(BELT_X, FEED_Y - 0.15, drop), Vector3(BELT_X, on_belt, drop),
		Vector3(BELT_X, on_belt, rc.z), Vector3(rc.x, 0.2, rc.z)])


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
			var b := Props.carton(self, Vector3(0.4, 0.3, 0.4))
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
		var paddle := _visuals[id].find_child("Paddle", true, false) as Node3D
		if paddle == null:
			continue
		var rz := _footprint_center(grid.object_cells(id)).z
		var open := false
		for pkg: Dictionary in state.conveyor:
			if pkg["carrier_id"] != cid:
				continue
			var t := 1.0 - (float(pkg["arrive_at"]) - now) / dur
			var p := _along(_belt_path(cid), t)
			if absf(p.z - rz) < 1.2 and absf(p.x - BELT_X) < 0.6 and p.y < 1.0:
				open = true
		paddle.rotation.y = lerpf(paddle.rotation.y, deg_to_rad(-50.0) if open else 0.0, minf(1.0, dt * 8.0))


func _spawn_truck(cid: String) -> void:
	var rc := _footprint_center(grid.object_cells(state.ramp_objects[cid]))
	_drive_truck(Vector3(rc.x + 1.6, 0, rc.z - 1.0), CARRIER_COLORS.get(cid, Color.WHITE), str(data.carriers[cid]["name"]))


func _spawn_supply_truck() -> void:
	var rc := _footprint_center(grid.object_cells(state.receiving_object))
	_drive_truck(Vector3(rc.x - 3.4, 0, rc.z - 1.0), Color("#7F8C8D"), "Tedarik")


## Kamyon yoldan gelir, hedefin yanında bekler ve geri geri çıkar.
func _drive_truck(stop: Vector3, col: Color, title: String) -> void:
	var truck := Props.truck(col, title)
	truck.position = Vector3(stop.x, 0, -14)
	add_child(truck)
	var tw := create_tween()
	tw.tween_property(truck, "position:z", stop.z, 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.2)
	tw.tween_property(truck, "position:z", -16.0, 1.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(truck.queue_free)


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
	if _aisles_dirty:
		_aisles_dirty = false
		_rebuild_aisles()
	_update_packages()
	_update_hover()
	_ui_timer -= delta
	if _ui_timer <= 0.0:
		_ui_timer = 0.2
		_refresh_ui()
	if _message_timer > 0.0:
		_message_timer -= delta
		_message.modulate.a = clampf(_message_timer, 0.0, 1.0)
		if _message_timer <= 0.0:
			_message.visible = false
	_pump_info()
	_autosave_timer -= delta
	if _autosave_timer <= 0.0:
		_save_now()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if state != null and _settings != null:
			_save_now()


func _handle_events() -> void:
	var level_lines: PackedStringArray = []
	var top_level := 0
	for e: Dictionary in state.events:
		match e["type"]:
			"level_up":
				top_level = maxi(top_level, int(e["level"]))
				level_lines.append_array(Progression.unlocks_text(data, e["unlocks"]))
			"zone_bought":
				_rebuild_floor()
			"order_new":
				var o: Order = state.orders.get(e["order_id"])
				if o != null:
					_show_message("Yeni sipariş %s — %s, %s" % [o.display_code(), o.recipient, o.city], 2.5)
			"truck":
				_spawn_truck(e["carrier_id"])
				var cname: String = data.carriers[e["carrier_id"]]["name"]
				if int(e["count"]) > 0:
					_show_message("%s kamyonu %d paket yükledi: +₺%d" % [cname, e["count"], e["paid"]], 4.0)
				else:
					_show_message("%s kamyonu geldi, rampada paket yoktu" % cname, 3.0)
			"automation_bought":
				_refresh_ui()
			"robot_staged":
				var so: Order = state.orders.get(e["order_id"])
				if so != null and not Automation.PACKER in state.automation:
					_show_message("Toplayıcı robot %s sepetini bekleme alanına bıraktı" % so.display_code(), 3.0)
			"shelf_changed":
				_refresh_visual(e["shelf"])
			"supply_arrived":
				_spawn_supply_truck()
				_show_message("Tedarik tırı geldi: %d koli %s mal kabule indi" % [
					e["cartons"], data.products[e["product_id"]]["name"]], 4.0)
			"courier":
				var co: Order = state.orders.get(e["order_id"])
				_show_message("Acil kurye %s siparişini götürdü: +%d ₺, ücret %d ₺" % [co.display_code() if co != null else "", e["paid"], e["fee"]], 4.0)
			"auto_supply":
				_show_message("Otomatik tedarik: %d adet %s" % [e["units"], data.products[e["product_id"]]["name"]], 3.0)
			"day_over":
				_close_packing()
				_open_modal(true)
				_report.show_report()
				_save_now()
	state.events.clear()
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
	_cart_node.scale = Vector3.ONE * (1.0 + 0.08 * state.player.cart_units())
	_carton_node.visible = not state.player.carton.is_empty()



## Robotlar ve makineler: alınanlar sahnede görünür. Toplayıcı robot işinin ilerlemesine göre
## bekleme alanı → raflar → bekleme alanı arasında gider gelir; paketleme kolu masada döner.
func _sync_robots(delta: float) -> void:
	var tables := grid.objects_of_kind("table")
	var stagings := grid.objects_of_kind("staging")
	if tables.is_empty() or stagings.is_empty():
		return
	var table_pos := _object_center(tables[0])
	var stage_pos := _object_center(stagings[0])
	var want := {
		"tape": Automation.TAPE in state.automation, "label": Automation.LABEL in state.automation,
		"picker": Automation.PICKER in state.automation, "packer": Automation.PACKER in state.automation,
	}
	for k: String in want:
		if want[k] and not _robot_nodes.has(k):
			var n: Node3D
			match k:
				"tape": n = Props.tape_machine()
				"label": n = Props.label_machine()
				"picker": n = Props.picker_robot()
				_: n = Props.packer_robot()
			add_child(n)
			_robot_nodes[k] = n
			if k == "picker":
				n.position = stage_pos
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
		_robot_nodes["label"].position = table_pos + basis * Vector3(0.66, 0.86, 0.05)
		_robot_nodes["label"].rotation_degrees.y = trot
	if _robot_nodes.has("packer"):
		var arm_root := _robot_nodes["packer"]
		arm_root.position = table_pos + basis * Vector3(0, 0, -0.9)
		arm_root.rotation_degrees.y = trot
		var arm: Node3D = arm_root.get_node("Arm")
		var working := not (state.robots["packer"] as Dictionary).is_empty()
		var target_y := sin(_anim_time * 2.4) * 70.0 if working else 0.0
		arm.rotation_degrees.y = lerpf(arm.rotation_degrees.y, target_y, minf(1.0, delta * 6.0))
	if _robot_nodes.has("picker"):
		_move_picker(_robot_nodes["picker"], stage_pos, delta)
	_refresh_staging(stagings[0])


func _object_center(id: int) -> Vector3:
	return _footprint_center(grid.object_cells(id))


## Toplayıcı robotun yolu: iş yoksa bekleme alanında; toplarken siparişin raflarını sırayla dolaşıp
## döner; koli dizerken mal kabulden rafa gider.
func _move_picker(robot: Node3D, home: Vector3, delta: float) -> void:
	var j: Dictionary = state.robots["picker"]
	var target := home
	var carrying := 0
	if not j.is_empty():
		var stops: Array[Vector3] = [home]
		if str(j["type"]) == "pick":
			var cart: Dictionary = j["cart"]
			for pid: String in cart:
				var shelves := state.shelves_for(pid)
				if shelves.is_empty():
					shelves = state.shelves.keys().filter(func(sid: int) -> bool: return state.shelves[sid].product_id == pid)
				if not shelves.is_empty():
					stops.append(Vector3(Agent.center(grid.access_cell(shelves[0])).x, 0, Agent.center(grid.access_cell(shelves[0])).y))
		else:
			var rec := grid.objects_of_kind("receiving")
			if not rec.is_empty():
				stops.append(_object_center(rec[0]))
			var tgt := state.putaway_target(str(j["carton"]["product_id"]))
			if tgt >= 0:
				var ac := Agent.center(grid.access_cell(tgt))
				stops.append(Vector3(ac.x, 0, ac.y))
		stops.append(home)
		var t := clampf(Automation.progress(state, "picker"), 0.0, 1.0) * float(stops.size() - 1)
		var seg := mini(int(t), stops.size() - 2)
		target = stops[seg].lerp(stops[seg + 1], t - seg)
		carrying = clampi(int(t), 0, 3) if str(j["type"]) == "pick" else 1
	var dir := target - robot.position
	if dir.length() > 0.02:
		robot.rotation.y = lerp_angle(robot.rotation.y, atan2(-dir.x, -dir.z), minf(1.0, delta * 8.0))
	robot.position = robot.position.lerp(target, minf(1.0, delta * 5.0))
	var stack: Node3D = robot.get_node("Body/Stack")
	if stack.get_child_count() != carrying:
		for c in stack.get_children():
			c.queue_free()
		for i in carrying:
			Props.carton(stack, Vector3(0.24, 0.16, 0.22), Vector3(-0.13 + (i % 2) * 0.26, 0.08 + (i / 2) * 0.17, 0))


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
	if _modal.visible:
		return
	if event.is_action_pressed(&"toggle_build"):
		_set_build_mode(not _build_mode)
	elif event.is_action_pressed(&"cancel"):
		if _management.visible:
			_management.close_window()
		elif _settings.visible:
			_toggle_settings()
		else:
			_set_build_mode(false)
	elif event.is_action_pressed(&"rotate_piece") and _build_mode:
		_rotate_piece()
	elif event.is_action_pressed(&"cycle_piece") and _build_mode and _moving_id < 0:
		_cycle_piece()
	elif event.is_action_pressed(&"pause"):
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
			if _build_mode:
				_build_click(cell)
			else:
				_play_click(cell)


func _cell_at(screen_pos: Vector2) -> Vector2i:
	var hit: Variant = _cam.ground_point(screen_pos)
	if hit == null:
		return Vector2i(-1, -1)
	var p: Vector3 = hit
	var c := Vector2i(floori(p.x), floori(p.z))
	if not Rect2i(Vector2i.ZERO, grid.size).has_point(c):
		return Vector2i(-1, -1)
	return c


func _play_click(cell: Vector2i) -> void:
	var id := grid.object_at(cell)
	var target := cell
	_pending = {}
	if id >= 0:
		target = grid.access_cell(id)
		match grid.objects[id]["kind"]:
			"rack":
				_pending = {"type": "pick", "id": id}
			"table":
				_pending = {"type": "pack", "id": id}
			"receiving":
				_pending = {"type": "take", "id": id}
		if grid.objects[id]["kind"] == "rack" and not state.player.carton.is_empty():
			_pending = {"type": "store", "id": id}
	elif not grid.is_walkable(cell):
		_show_message("Kilitli bölge")
		return
	var path := grid.find_path(state.player.cell, target)
	if path.is_empty() and state.player.cell != target:
		_pending = {}
		_show_message("Oraya giden yol kapalı")
		return
	state.player.follow(path)
	if not state.player.is_moving():
		_on_player_arrived()


func _on_release_order() -> void:
	if state.release_order():
		_pending = {}
		_show_message("Sipariş bırakıldı — sepetteki ürünler rafına kondu", 3.0)
	_refresh_ui()


func _go_to_table() -> void:
	var tables := grid.objects_of_kind("table")
	if tables.is_empty():
		_show_message("Depoda paketleme masası yok — İnşa sekmesinden koy")
		return
	_play_click(grid.object_cells(tables[0])[0])


func _on_player_arrived() -> void:
	if _pending.is_empty():
		return
	var job := _pending
	_pending = {}
	match job["type"]:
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
	_visuals[tables[0]].add_child(_pack_view)
	_pack_view.sync(p)
	_cam.focus(_pack_view.focus_point(), 4.2)


func _free_pack_view() -> void:
	if _pack_view != null:
		_pack_view.queue_free()
		_pack_view = null


func _on_packing_changed() -> void:
	if _pack_view != null and is_instance_valid(_pack_view):
		_pack_view.sync(_packing.packing)


func _on_packing_finished(sent: bool) -> void:
	_open_modal(false)
	_modal.color.a = 0.35
	_cam.unfocus()
	if sent and _pack_view != null:
		# Kapanmış kutu bandın başına kayıp kaybolur; banttaki paket görseli devralır.
		var pv := _pack_view
		_pack_view = null
		var tw := pv.create_tween()
		tw.tween_interval(0.9)
		tw.tween_property(pv, "position:x", 1.2, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(pv.queue_free)
	else:
		_free_pack_view()
	if sent:
		_show_message("Paket banda kondu — rampaya gidiyor", 2.5)
	_refresh_ui()


func _on_select_order(id: int) -> void:
	if state.select_order(id):
		var o := state.orders[id]
		if state.waiting_for_stock(o):
			_show_message("%s için stok yetersiz — sipariş stok bekliyor" % o.display_code(), 4.0)
		else:
			_show_message("%s hazırlanıyor — sarı işaretli raflardan topla, sonra masaya git" % o.display_code(), 4.0)
	_refresh_ui()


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


func _on_zone_bought(_id: String) -> void:
	_handle_events()
	_refresh_ui()


# --- İnşa modu ------------------------------------------------------------------------------

## Depo yönetimi penceresi (Stok · Çalışanlar · İnşa · Depo ve seviye).
func _toggle_management() -> void:
	if _management.visible:
		_management.close_window()
	else:
		_open_management()


func _open_management(tab: int = -1) -> void:
	_settings.visible = false
	_set_build_mode(false)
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


## İnşa sekmesinden: pencere kapanır, inşa modu seçilen parçayla açılır (-1: yalnızca taşıma).
func _on_place_requested(i: int) -> void:
	_management.close_window()
	_set_build_mode(true)
	if i >= 0:
		_select_piece(i)
	else:
		_show_message("Taşımak istediğin nesneye tıkla", 3.0)


func _set_build_mode(on: bool) -> void:
	_moving_id = -1
	_build_mode = on
	_ghost.visible = false
	_build_bar.visible = on
	_refresh_ui()


func _select_piece(i: int) -> void:
	if not state.piece_unlocked(PIECES[i]):
		_show_message("%s seviye %d'de açılır" % [WarehouseGrid.KINDS[PIECES[i]]["name"], Progression.piece_level(data, PIECES[i])])
		return
	_moving_id = -1
	_piece = i
	_refresh_ui()


func _cycle_piece() -> void:
	for k in range(1, PIECES.size() + 1):
		var i := (_piece + k) % PIECES.size()
		if state.piece_unlocked(PIECES[i]):
			_select_piece(i)
			return


func _rotate_piece() -> void:
	_piece_rot = (_piece_rot + 1) % 4


func _current_piece_kind() -> String:
	if _moving_id >= 0 and grid.objects.has(_moving_id):
		return grid.objects[_moving_id]["kind"]
	return PIECES[_piece]


func _build_click(cell: Vector2i) -> void:
	if _moving_id < 0:
		var hit := grid.object_at(cell)
		if hit >= 0:
			if WarehouseGrid.is_fixed(grid.objects[hit]["kind"]):
				_show_message("%s taşınamaz" % WarehouseGrid.KINDS[grid.objects[hit]["kind"]]["name"])
				return
			_moving_id = hit
			_piece_rot = int(grid.objects[hit]["rot"])
			_show_message("Taşınıyor — yeni yere tıkla, Esc ile iptal")
			_refresh_ui()
			return
	var kind := _current_piece_kind()
	if state.player.cell in WarehouseGrid.footprint(kind, cell, _piece_rot):
		_show_message("Karakterin durduğu kareye konamaz")
		return
	var result: WarehouseGrid.PlaceResult
	var id := _moving_id
	if _moving_id >= 0:
		result = grid.move(_moving_id, cell, _piece_rot)
	else:
		result = grid.can_place(kind, cell, _piece_rot)
		if result == WarehouseGrid.PlaceResult.OK:
			id = grid.place(kind, cell, _piece_rot)
			if kind == "rack":
				state.shelves[id] = Shelf.new(data.bal_int("shelf_capacity"))
	match result:
		WarehouseGrid.PlaceResult.OK:
			_moving_id = -1
			_refresh_visual(id)
			_check_blocked_paths()
			_refresh_ui()
		WarehouseGrid.PlaceResult.OCCUPIED:
			_show_message("Kare dolu")
		WarehouseGrid.PlaceResult.LOCKED_ZONE:
			_show_message("Bu bölge henüz açılmadı")
		_:
			_show_message("Buraya konamaz")


func _check_blocked_paths() -> void:
	var blocked := grid.unreachable_objects(state.player.cell)
	if blocked.is_empty():
		_show_message("Yerleştirildi", 1.5)
	else:
		var names: PackedStringArray = []
		for bid in blocked:
			names.append(WarehouseGrid.KINDS[grid.objects[bid]["kind"]]["name"])
		_show_message("Uyarı: yolu kapalı → %s. Bu hedeflere giden görevler bekler." % ", ".join(names), 5.0)


# --- Fare üstü ------------------------------------------------------------------------------

func _update_hover() -> void:
	var mp := get_viewport().get_mouse_position()
	_tooltip.visible = false
	var over_ui := get_viewport().gui_get_hovered_control() != null
	var cell := Vector2i(-1, -1) if over_ui or _modal.visible else _cell_at(mp)
	if cell.x < 0:
		_hover.visible = false
		_ghost.visible = false
		_set_outline(-1)
		return
	if _build_mode:
		_hover.visible = false
		_set_outline(-1)
		var kind := _current_piece_kind()
		var fp := WarehouseGrid.footprint(kind, cell, _piece_rot)
		var ok := grid.can_place(kind, cell, _piece_rot, _moving_id) == WarehouseGrid.PlaceResult.OK \
			and not state.player.cell in fp
		var s: Vector2i = WarehouseGrid.KINDS[kind]["size"]
		var bm := BoxMesh.new()
		bm.size = Vector3(s.x - 0.05, 0.6, s.y - 0.05)
		bm.material = _mat(COLOR_OK if ok else COLOR_BAD, true)
		_ghost.mesh = bm
		_ghost.position = _footprint_center(fp) + Vector3(0, 0.3, 0)
		_ghost.rotation_degrees.y = -90.0 * _piece_rot
		_ghost.visible = true
		return
	_ghost.visible = false
	_hover.visible = true
	_hover.position = Vector3(cell.x + 0.5, 0.02, cell.y + 0.5)
	var id := grid.object_at(cell)
	_set_outline(id if id >= 0 and grid.objects[id]["kind"] != "conveyor" else -1)
	var tip := ""
	if id >= 0 and state.shelves.has(id):
		tip = _shelf_tooltip(state.shelves[id])
	elif id >= 0 and grid.objects[id]["kind"] == "ramp":
		var cid := state.carrier_of_ramp_object(id)
		var nxt := state.next_pickup(cid)
		tip = "%s rampası\nPaket: %d/%d\nSonraki alım: %s" % [data.carriers[cid]["name"], state.ramps[cid].size(),
			state.ramp_capacity(cid), UiStyle.clock_text(nxt) if nxt >= 0 else "yarın"]
	elif id >= 0 and grid.objects[id]["kind"] == "receiving":
		tip = "Mal kabul alanı: %d koli\nTıkla: koliyi alıp rafına taşı" % state.receiving.size()
		if state.unassigned_cartons() > 0:
			tip += "\n⚠ %d kolinin rafı yok" % state.unassigned_cartons()
	elif id >= 0 and grid.objects[id]["kind"] == "table":
		tip = "Paketleme masası\nSeçili siparişin ürünleri sepetteyse tıkla"
	if tip != "":
		_tooltip.text = tip
		_tooltip.visible = true
		_tooltip.position = mp + Vector2(16, 16)

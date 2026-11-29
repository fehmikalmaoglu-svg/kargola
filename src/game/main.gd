## Depo sahnesi: çekirdek sınıfları (WarehouseGrid, Shelf, Agent, GameClock) gösterir ve
## oyuncu girdisini onlara iletir. Oyun kuralı burada değil, src/core içindedir.
extends Node3D

const CATEGORY_COLORS := {
	"electronics": Color("#4f7cac"),
	"home": Color("#c9844f"),
	"stationery": Color("#6aa56a"),
}
const COLOR_FLOOR := Color("#b8b2a6")
const COLOR_FLOOR_LOCKED := Color("#5c5c62")
const COLOR_GRID := Color(0, 0, 0, 0.12)
const COLOR_OK := Color(0.3, 0.85, 0.4, 0.45)
const COLOR_BAD := Color(0.95, 0.3, 0.25, 0.45)
const PIECES: Array[String] = ["rack", "table", "taper"]

var data: GameData
var clock: GameClock
var grid: WarehouseGrid
var shelves: Dictionary[int, Shelf] = {}
var player: Agent

var _cam: IsoCamera
var _visuals: Dictionary[int, Node3D] = {}
var _floor_root: Node3D
var _player_node: Node3D
var _cart_node: MeshInstance3D
var _hover: MeshInstance3D
var _ghost: MeshInstance3D
var _hover_cell := Vector2i(-1, -1)

var _pending_pick := -1      # vardığında ürün alınacak raf
var _build_mode := false
var _piece := 0
var _piece_rot := 0
var _moving_id := -1         # inşa modunda taşınan nesne
var _moving_from: Dictionary = {}
var _speed_before_pause := 1

var _info: Label
var _message: Label
var _tooltip: Label
var _message_timer := 0.0


func _ready() -> void:
	InputSetup.ensure()
	data = GameData.load_default()
	clock = GameClock.new(data)
	grid = WarehouseGrid.create_default()
	player = Agent.new(Vector2i(10, 8))
	player.speed = data.bal_float("walk_cells_per_minute")
	player.capacity = data.bal_int("cart_capacity")
	_setup_starting_layout()

	_build_environment()
	_cam = IsoCamera.new()
	_cam.name = "IsoCamera"
	_cam.bounds = Rect2(Vector2.ZERO, Vector2(grid.size))
	_cam.position = Vector3(6, 0, 5)
	add_child(_cam)
	_floor_root = Node3D.new()
	add_child(_floor_root)
	_rebuild_floor()
	for id: int in grid.objects:
		_refresh_visual(id)
	_build_player()
	_build_markers()
	_build_hud()
	_show_message("Bir rafa tıkla: karakter yürüyüp ürünü alır. B: inşa modu")


# --- Kurulum -----------------------------------------------------------------

func _setup_starting_layout() -> void:
	var products := data.products_unlocked_at(1)
	var spots: Array[Vector2i] = [Vector2i(1, 1), Vector2i(4, 1), Vector2i(7, 1), Vector2i(1, 4), Vector2i(4, 4)]
	for i in spots.size():
		var id := grid.place("rack", spots[i], 0)
		var s := Shelf.new(data.bal_int("shelf_capacity"))
		s.assign(products[i % products.size()])
		s.add(10)
		shelves[id] = s
	grid.place("table", Vector2i(8, 6), 0)


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#2b2d33")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#c8ccd8")
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 30, 0)
	sun.light_energy = 0.75
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)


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
	for z: Dictionary in grid.zones:
		var r: Rect2i = z["rect"]
		var plane := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(r.size)
		pm.material = _mat(COLOR_FLOOR if z["unlocked"] else COLOR_FLOOR_LOCKED)
		plane.mesh = pm
		plane.position = Vector3(r.position.x + r.size.x * 0.5, 0, r.position.y + r.size.y * 0.5)
		_floor_root.add_child(plane)
		if not z["unlocked"]:
			var l := _label3d("Kilitli bölge", 64)
			l.position = plane.position + Vector3(0, 0.05, 0)
			l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
			l.rotation_degrees = Vector3(-90, 0, 0)
			l.modulate = Color(1, 1, 1, 0.5)
			_floor_root.add_child(l)
	# Açık bölgelerde kare çizgileri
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
	var body := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.25
	cm.height = 1.4
	cm.material = _mat(Color("#f28c28"))
	body.mesh = cm
	body.position.y = 0.7
	_player_node.add_child(body)
	_cart_node = _box(Vector3(0.45, 0.3, 0.6), Color("#8a8f99"))
	_cart_node.position = Vector3(0, 0.3, -0.45)
	_player_node.add_child(_cart_node)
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


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	layer.add_child(margin)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(box)
	_info = _hud_label(20)
	box.add_child(_info)
	var help := _hud_label(14)
	help.modulate = Color(1, 1, 1, 0.7)
	help.text = "Sol tık: yürü / raftan al · Sağ tık sürükle, WASD: kaydır · Tekerlek: yakınlaştır · Q/E: döndür\nB: inşa modu (T: parça, R: döndür, nesneye tık: taşı, Esc: iptal) · Boşluk: duraklat · 1/2/3: 1x/2x/4x"
	box.add_child(help)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(spacer)
	_message = _hud_label(18)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_message)
	_tooltip = _hud_label(15)
	_tooltip.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.1, 0.12, 0.85)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(6)
	_tooltip.add_theme_stylebox_override("normal", sb)
	layer.add_child(_tooltip)


func _hud_label(size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


# --- Nesne görselleri ----------------------------------------------------------

func _refresh_visual(id: int) -> void:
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
			# Açık raf: arka pano, iki yan dikme, üç kat
			var metal := Color("#5d6470")
			var back := _box(Vector3(1.9, 1.5, 0.06), metal)
			back.position = Vector3(0, 0.75, -0.37)
			root.add_child(back)
			for sx in [-0.93, 0.93]:
				var post := _box(Vector3(0.06, 1.5, 0.8), metal)
				post.position = Vector3(sx, 0.75, 0)
				root.add_child(post)
			for sy in [0.05, 0.75, 1.45]:
				var plank := _box(Vector3(1.86, 0.05, 0.78), Color("#8b929c"))
				plank.position = Vector3(0, sy, 0)
				root.add_child(plank)
			var shelf: Shelf = shelves.get(id)
			var col := Color("#b0b0b0")
			if shelf != null and shelf.is_assigned():
				col = CATEGORY_COLORS.get(data.products[shelf.product_id]["category"], col)
			var fill := 0.0 if shelf == null else float(shelf.count) / shelf.capacity
			# Doluluk: alt iki katta 5er koli yuvası
			var slots := 10
			var shown := ceili(fill * slots)
			for i in shown:
				var level := i / 5
				var x := -0.72 + (i % 5) * 0.36
				var carton := _box(Vector3(0.32, 0.5, 0.6), col)
				carton.position = Vector3(x, 0.08 + level * 0.7 + 0.25, 0.02)
				root.add_child(carton)
			var label := _label3d(_shelf_text(shelf))
			label.position.y = 2.0
			label.name = "Label"
			root.add_child(label)
		"table":
			var t := _box(Vector3(1.9, 0.9, 0.9), Color("#a0774f"))
			t.position.y = 0.45
			root.add_child(t)
			var l := _label3d("Paketleme")
			l.position.y = 1.4
			root.add_child(l)
		"taper":
			var m := _box(Vector3(0.9, 1.1, 0.9), Color("#4c5a6b"))
			m.position.y = 0.55
			root.add_child(m)
	return root


func _shelf_text(s: Shelf) -> String:
	if s == null or not s.is_assigned():
		return "Atanmamış raf"
	return "%s  %d/%d" % [data.products[s.product_id]["name"], s.count, s.capacity]


static func _footprint_center(fp: Array[Vector2i]) -> Vector3:
	var sum := Vector2.ZERO
	for c in fp:
		sum += Agent.center(c)
	sum /= fp.size()
	return Vector3(sum.x, 0, sum.y)


# --- Döngü ---------------------------------------------------------------------

func _process(delta: float) -> void:
	var running := clock.speed > 0 and not clock.day_over
	if running:
		var minutes := delta * clock.speed / clock.real_seconds_per_minute
		if player.advance(minutes):
			_on_player_arrived()
	clock.advance(delta)
	_sync_player(delta)
	_update_hover()
	_update_hud(delta)


func _sync_player(delta: float) -> void:
	var target := Vector3(player.pos.x, 0, player.pos.y)
	var dir := target - _player_node.position
	if dir.length() > 0.001 and delta > 0.0:
		_player_node.rotation.y = lerp_angle(_player_node.rotation.y, atan2(-dir.x, -dir.z), minf(1.0, delta * 12.0))
	_player_node.position = target
	_cart_node.scale = Vector3.ONE * (1.0 + 0.15 * player.cart_units())


func _update_hud(delta: float) -> void:
	var speed_txt := "Duraklatıldı" if clock.speed == 0 else "%dx" % clock.speed
	var cart := "boş"
	if player.cart_units() > 0:
		var parts: PackedStringArray = []
		for pid: String in player.cart:
			parts.append("%s ×%d" % [data.products[pid]["name"], player.cart[pid]])
		cart = ", ".join(parts)
	var mode := "İNŞA: %s" % WarehouseGrid.KINDS[_current_piece_kind()]["name"] if _build_mode else "Normal"
	_info.text = "Gün %d  %s  ·  %s  ·  Sepet (%d/%d): %s  ·  Mod: %s" % [
		clock.day(), clock.time_text(), speed_txt, player.cart_units(), player.capacity, cart, mode]
	if clock.day_over:
		_info.text += "\nGün sonu — Enter ile yeni gün"
	if _message_timer > 0.0:
		_message_timer -= delta
		_message.modulate.a = clampf(_message_timer, 0.0, 1.0)


func _show_message(text: String, seconds := 3.5) -> void:
	_message.text = text
	_message_timer = seconds
	_message.modulate.a = 1.0


# --- Girdi -----------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_build"):
		_set_build_mode(not _build_mode)
	elif event.is_action_pressed(&"cancel"):
		_cancel_move()
		_set_build_mode(false)
	elif event.is_action_pressed(&"rotate_piece") and _build_mode:
		_piece_rot = (_piece_rot + 1) % 4
	elif event.is_action_pressed(&"cycle_piece") and _build_mode and _moving_id < 0:
		_piece = (_piece + 1) % PIECES.size()
	elif event.is_action_pressed(&"pause"):
		if clock.speed == 0:
			clock.set_speed(_speed_before_pause)
		else:
			_speed_before_pause = clock.speed
			clock.set_speed(0)
	elif event.is_action_pressed(&"speed_1"):
		clock.set_speed(1)
	elif event.is_action_pressed(&"speed_2"):
		clock.set_speed(2)
	elif event.is_action_pressed(&"speed_4"):
		clock.set_speed(4)
	elif event.is_action_pressed(&"confirm") and clock.day_over:
		clock.start_next_day()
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
	_pending_pick = -1
	if id >= 0:
		target = grid.access_cell(id)
		if grid.objects[id]["kind"] == "rack":
			_pending_pick = id
	elif not grid.is_walkable(cell):
		_show_message("Kilitli bölge")
		return
	var path := grid.find_path(player.cell, target)
	if path.is_empty() and player.cell != target:
		_pending_pick = -1
		_show_message("Oraya giden yol kapalı")
		return
	player.follow(path)
	if not player.is_moving():
		_on_player_arrived()


func _on_player_arrived() -> void:
	if _pending_pick < 0:
		return
	var id := _pending_pick
	_pending_pick = -1
	var s: Shelf = shelves.get(id)
	if s == null or not s.is_assigned():
		_show_message("Bu rafa ürün atanmamış")
	elif player.cart_full():
		_show_message("El arabası dolu")
	elif not s.take():
		_show_message("Rafta stok yok")
	else:
		player.load_item(s.product_id)
		_show_message("+1 %s" % data.products[s.product_id]["name"], 1.5)
		_refresh_visual(id)


# --- İnşa modu -------------------------------------------------------------------

func _set_build_mode(on: bool) -> void:
	if not on:
		_cancel_move()
	_build_mode = on
	_ghost.visible = false


func _current_piece_kind() -> String:
	if _moving_id >= 0:
		return grid.objects[_moving_id]["kind"] if grid.objects.has(_moving_id) else _moving_from["kind"]
	return PIECES[_piece]


func _build_click(cell: Vector2i) -> void:
	if _moving_id < 0:
		var hit := grid.object_at(cell)
		if hit >= 0:
			# Taşımak için al: nesne yerinde kalır, yeni yere bırakılınca taşınır.
			_moving_id = hit
			_moving_from = grid.objects[hit].duplicate()
			_piece_rot = int(_moving_from["rot"])
			_show_message("Taşınıyor — yeni yere tıkla, Esc ile iptal")
			return
	var kind := _current_piece_kind()
	var origin := cell
	if player.cell in WarehouseGrid.footprint(kind, origin, _piece_rot):
		_show_message("Karakterin durduğu kareye konamaz")
		return
	var result: WarehouseGrid.PlaceResult
	var id := _moving_id
	if _moving_id >= 0:
		result = grid.move(_moving_id, origin, _piece_rot)
	else:
		result = grid.can_place(kind, origin, _piece_rot)
		if result == WarehouseGrid.PlaceResult.OK:
			id = grid.place(kind, origin, _piece_rot)
			if kind == "rack":
				shelves[id] = Shelf.new(data.bal_int("shelf_capacity"))
	match result:
		WarehouseGrid.PlaceResult.OK:
			_moving_id = -1
			_refresh_visual(id)
			_check_blocked_paths()
		WarehouseGrid.PlaceResult.OCCUPIED:
			_show_message("Kare dolu")
		WarehouseGrid.PlaceResult.LOCKED_ZONE:
			_show_message("Bu bölge henüz açılmadı")
		_:
			_show_message("Buraya konamaz")


func _cancel_move() -> void:
	_moving_id = -1
	_moving_from = {}


func _check_blocked_paths() -> void:
	var blocked := grid.unreachable_objects(player.cell)
	if blocked.is_empty():
		_show_message("Yerleştirildi", 1.5)
	else:
		var names: PackedStringArray = []
		for bid in blocked:
			names.append(WarehouseGrid.KINDS[grid.objects[bid]["kind"]]["name"])
		_show_message("Uyarı: yolu kapalı → %s. Bu hedeflere giden görevler bekler." % ", ".join(names), 5.0)


# --- Fare üstü -------------------------------------------------------------------

func _update_hover() -> void:
	var mp := get_viewport().get_mouse_position()
	var cell := _cell_at(mp)
	_hover_cell = cell
	_tooltip.visible = false
	if cell.x < 0:
		_hover.visible = false
		_ghost.visible = false
		return
	if _build_mode:
		_hover.visible = false
		var kind := _current_piece_kind()
		var origin := cell
		var fp := WarehouseGrid.footprint(kind, origin, _piece_rot)
		var ok := grid.can_place(kind, origin, _piece_rot, _moving_id) == WarehouseGrid.PlaceResult.OK \
			and not player.cell in fp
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
	if id >= 0 and shelves.has(id):
		var s: Shelf = shelves[id]
		if s.is_assigned():
			var p: Dictionary = data.products[s.product_id]
			_tooltip.text = "%s\nStok: %d/%d\nHacim: %.1f L · Fiyat: ₺%d" % [p["name"], s.count, s.capacity, float(p["volume"]), int(p["price"])]
		else:
			_tooltip.text = "Atanmamış raf"
		_tooltip.visible = true
		_tooltip.position = mp + Vector2(16, 16)

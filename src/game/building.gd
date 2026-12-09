## Sabit depo salonu ve çevresi: kalın duvarlar (kameraya bakanlar alçalır), doğu duvarında
## firma ve tedarik kapıları, kuzey duvarında pencereler ve KARGOLA tabelası, tavandan sarkan
## sıcak lambalar, salon içi süsler (palet yığınları, dolaplar, varil, transpalet), dışarıda koyu
## çimen, doğuda kamyon sahası, güneyde yol. Statik parçalar malzemeye göre birleştirilir.
class_name Building
extends Node3D

const WALL_H := 3.2
const WALL_T := 0.3
const WALL_LOW := 0.12        # kameraya bakan duvarın ölçeği
const WALL_COLOR := Color("#EDE6D6")
const WALL_BASE := Color("#8C929B")
const WALL_TRIM := Color("#3A4048")
const GRASS := Color("#3E6B3A")
const ASPHALT := Color("#3F444B")
const CONCRETE := Color("#B9B2A3")
const FLOOR := Color("#CDBFA5")
const CARRIER_COLORS := {"marti": Color("#2F6FD6"), "cinar": Color("#2E8B57"), "kargola": Color("#D08C2D"), "yeni": Color("#8E5CC4")}
## Doğudaki kamyon sahası ve güneydeki yol (dünya koordinatı, x/z). Yol, genişleme alanlarının
## (z 13–21) güneyinden geçer; kamyon sahası ve otopark yola birer bağlantıyla iner.
const TRUCK_LOT := Rect2(22.6, -3.0, 9.0, 18.0)
const ROAD := Rect2(-16.0, 23.4, 58.0, 3.0)
## Binanın arkasındaki (kuzey) tedarik sahası: kamyon sahasından dolanılır, tedarik kapısına yanaşılır.
const NORTH_APRON := Rect2(10.6, -7.6, 21.0, 6.4)
const SUPPLY_LANE_Z := -5.8   # tedarik kamyonunun arkada doğu-batı yönünde ilerlediği hat
## Personel otoparkı (binanın batısı) ve yola bağlanan giriş yolu.
const CAR_LOT := Rect2(-10.6, 3.6, 8.2, 9.6)
const CAR_DRIVE := Rect2(-7.9, 13.2, 2.8, 10.2)
## Tavan lambalarının yerleri (salon içinde).
const LAMP_X: Array[float] = [2.5, 7.0, 11.5, 16.0, 21.0]   # son sütun firma tabelalarının önünde kalmasın
const LAMP_Z: Array[float] = [2.6, 6.5, 10.4]

var grid: WarehouseGrid
var state: GameState
var data: GameData

var _sides: Array[Dictionary] = []
var _outside: Node3D
var _lots: Node3D                       # kaldırım ve kilitli genişleme arsaları (bölge açılınca yeniden kurulur)
var _walls: Node3D
var _night: Node3D                      # lambalar (birleştirilmez)
var _lights: Array[Light3D] = []
var _glow_mats: Array[StandardMaterial3D] = []
var _sign_main: Label3D                 # kuzey duvarı tabelası: depo adı
var _sign_sub: Label3D                  # altındaki küçük "DEPO" yazısı (yalnızca varsayılan adda)
var _decor: Node3D                      # prestij alımlarının süsleri (Investments; alınınca yeniden kurulur)
var _decor_lights: Array[Light3D] = []  # cephe aydınlatmasının lambaları (gece yanar)
var _bulb: StandardMaterial3D           # dış lambaların ampul malzemesi (gece parlar)
var _night_f := 0.0                     # son set_night değeri (yeni kurulan lambalar için)
const GOLD := Color("#C9A227")
const LOUNGE := Rect2(-8.6, -1.6, 5.4, 4.0)   # personel dinlenme köşesi (otoparkın kuzeyi)
const SIGN_TEXT_W := 3.1                # tabelada yazıya ayrılan genişlik (m)


func setup(game_state: GameState) -> void:
	state = game_state
	grid = game_state.grid
	data = game_state.data
	_outside = Node3D.new()
	add_child(_outside)
	_walls = Node3D.new()
	add_child(_walls)
	_lots = Node3D.new()
	_lots.name = "Lots"
	add_child(_lots)
	_decor = Node3D.new()
	_decor.name = "PrestigeDecor"
	add_child(_decor)
	_build_outside()
	_build_interior()
	_build_details()
	Props.bake(_outside)
	_night = Node3D.new()
	_night.name = "Lamps"
	add_child(_night)
	_build_lamps()
	rebuild()
	set_night(0.0)


func rebuild() -> void:
	# Önce ağaçtan çıkar: Props.bake aynı karede eski (silinmeyi bekleyen) ağları yenisine katmasın.
	for parent: Node3D in [_walls, _lots, _decor]:
		for c in parent.get_children():
			parent.remove_child(c)
			c.queue_free()
	_decor_lights.clear()
	_build_lots()
	_sides.clear()
	_build_walls()
	for side in _sides:
		Props.bake(side["node"])
	_build_prestige()


## Kameraya bakan duvarları alçaltır. yaw_deg: kameranın dönüşü.
func update_walls(yaw_deg: float, delta: float) -> void:
	var y := deg_to_rad(yaw_deg)
	var to_cam := Vector2(sin(y), cos(y))
	for s in _sides:
		var n: Node3D = s["node"]
		var near := (s["normal"] as Vector2).dot(to_cam) > 0.15
		var target := WALL_LOW if near else 1.0
		var k := 1.0 if delta <= 0.0 else minf(1.0, delta * 10.0)
		n.scale.y = lerpf(n.scale.y, target, k)
		for l in n.get_meta("labels", []):
			(l as Node3D).visible = n.scale.y > 0.6


## 0 = gündüz, 1 = gece. Tavan lambaları gündüz de yanar, akşam güçlenir; dış lambalar akşam yanar.
func set_night(f: float) -> void:
	_night_f = f
	for l in _lights + _decor_lights:
		var outdoor: bool = l.get_meta("outdoor", false)
		if outdoor:
			l.visible = f > 0.05
			l.light_energy = f * 2.2
		else:
			l.light_energy = lerpf(1.6, 3.4, f)
	for m in _glow_mats:
		m.emission_energy_multiplier = lerpf(1.2, 3.0, f)


func _unlocked(c: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO, grid.size).has_point(c) and grid.is_unlocked(c)


func _plane(parent: Node3D, rect: Rect2, c: Color, y: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = rect.size
	pm.material = Props.mat(c)
	mi.mesh = pm
	mi.position = Vector3(rect.get_center().x, y, rect.get_center().y)
	parent.add_child(mi)
	return mi


# --- Dış alan ------------------------------------------------------------------------

func _build_outside() -> void:
	var gw := float(grid.size.x)
	var gh := float(grid.size.y)
	_plane(_outside, Rect2(-40, -40, 110, 100), GRASS, -0.03)
	# Kaldırım ve genişleme arsaları _build_lots'ta (bölge açılınca değişir).
	# Kamyon sahası ve yola bağlantısı
	_plane(_outside, TRUCK_LOT, ASPHALT, -0.015)
	# Arkadaki tedarik sahası ve tedarik kapısının önünde park çizgileri, tamponlar
	_plane(_outside, NORTH_APRON, ASPHALT, -0.015)
	var sx := _supply_door_x()
	if sx > 0.0:
		for s in [-1.4, 1.4]:
			Props.box(_outside, Vector3(0.1, 0.01, 4.6), Color("#F4F2EC"), Vector3(sx + s, -0.008, -3.6))
		for s in [-1.7, 1.7]:
			_bumper(Vector3(sx + s, 0, -0.45), 0.0)   # kauçuk yüz kuzeye, gelen kamyona
		var tl := Props.label("TEDARİK", 90, false)
		tl.rotation_degrees.x = -90
		tl.position = Vector3(sx, -0.004, -4.4)
		tl.modulate = Color(0.95, 0.93, 0.88, 0.8)
		tl.outline_size = 0
		_outside.add_child(tl)
	for i in 6:   # sahanın kuzey kenarında ikaz çizgileri
		Props.box(_outside, Vector3(0.9, 0.01, 0.12), Props.HAZARD, Vector3(NORTH_APRON.position.x + 2.0 + i * 3.4, -0.008, NORTH_APRON.position.y + 0.6))
	_plane(_outside, Rect2(TRUCK_LOT.position.x, TRUCK_LOT.end.y, 4.0, ROAD.position.y - TRUCK_LOT.end.y), ASPHALT, -0.015)
	for i in 8:
		var z := TRUCK_LOT.position.y + 1.0 + i * 2.2
		Props.box(_outside, Vector3(0.9, 0.01, 0.12), Props.HAZARD, Vector3(TRUCK_LOT.end.x - 1.2, -0.008, z))
	# Kapı önlerinde park çizgileri ve tamponlar
	for z0: float in _door_centers():
		for s in [-1.4, 1.4]:
			Props.box(_outside, Vector3(5.0, 0.01, 0.1), Color("#F4F2EC"), Vector3(gw + 3.2, -0.008, z0 + s))
		for s in [-1.7, 1.7]:
			_bumper(Vector3(gw + 0.45, 0, z0 + s), -90.0)   # kauçuk yüz doğuya, geri yanaşan kamyona
	# Yol
	_plane(_outside, ROAD, Color("#4A4F57"), -0.012)
	for i in 26:
		Props.box(_outside, Vector3(1.0, 0.01, 0.12), Color("#F4F2EC"), Vector3(ROAD.position.x + 1.0 + i * 2.0, -0.006, ROAD.get_center().y))
	_build_road_tunnels()
	# Çöp konteynerleri (binanın kuzeyinde, tedarik sahasının batısında)
	for i in 2:
		var cx := 7.6 + i * 1.6
		var bin_col := Color("#2E6B4A") if i == 0 else Color("#2B4A6F")
		var dumpster := Props.design_raw("dumpster")
		if dumpster != null:
			Props.tint(dumpster, "govde", bin_col)
			dumpster.position = Vector3(cx, 0, -2.0)
			dumpster.rotation_degrees.y = 180.0 + (i * 2 - 1) * 4.0   # önü binaya, hafif dağınık
			_outside.add_child(dumpster)
			continue
		Props.box(_outside, Vector3(1.4, 1.0, 0.9), Color("#2E3A33") if i == 0 else Color("#22303F"), Vector3(cx, 0.5, -2.0))
		Props.box(_outside, Vector3(1.45, 0.06, 0.95), Props.RUBBER, Vector3(cx, 1.03, -2.0))
	_build_parking()
	# Kamyon sahasının doğusunda çit
	var fx := TRUCK_LOT.end.x + 0.3
	if _fence_run(_outside, "wire_fence", Vector3(fx, 0, TRUCK_LOT.position.y), Vector3(fx, 0, TRUCK_LOT.position.y + 18.0),
			Vector3(0.06, 1.3, 0.06), Props.METAL_DARK):
		pass
	else:
		_coded_truck_fence()
	# Ağaçlar: bina, saha ve yol dışında, sabit tohumla
	_build_trees()


## Kapı önü tampon direği (model; yoksa sarı-siyah kutu). rot: kauçuk yüzün (-z) döndürülmesi.
func _bumper(pos: Vector3, rot: float) -> void:
	var b := Props.design_raw("dock_bumper")
	if b != null:
		b.position = pos
		b.rotation_degrees.y = rot
		_outside.add_child(b)
		return
	Props.box(_outside, Vector3(0.3, 1.0, 0.3), Props.HAZARD, pos + Vector3(0, 0.5, 0))
	Props.box(_outside, Vector3(0.31, 0.12, 0.31), Props.HAZARD_DARK, pos + Vector3(0, 0.62, 0))


## a'dan b'ye düz çit: 2 m'lik model modülleri uç uca (uzunluğa göre esnetilir; direk modülün -z ucunda),
## sonda tek direk. Model yoksa false döner (çağıran kod çizimine düşer).
func _fence_run(parent: Node3D, model: String, a: Vector3, b: Vector3, post: Vector3, post_col: Color) -> bool:
	var probe := Props.design_raw(model)
	if probe == null:
		return false
	var mlen := maxf(ProductModels.aabb_of(probe).size.z, 0.1)
	probe.free()
	var length := a.distance_to(b)
	var dir := (b - a) / maxf(length, 0.001)
	var n := maxi(1, roundi(length / 2.0))
	var seg := length / n
	for i in n:
		var m := Props.design_raw(model)
		m.position = a + dir * seg * (i + 0.5)
		m.rotation.y = atan2(dir.x, dir.z)
		m.scale = Vector3(1, 1, seg / mlen)
		parent.add_child(m)
	Props.box(parent, post, post_col, b + Vector3(0, post.y * 0.5, 0))
	return true


func _coded_truck_fence() -> void:
	for i in 10:
		Props.box(_outside, Vector3(0.06, 1.3, 0.06), Props.METAL_DARK, Vector3(TRUCK_LOT.end.x + 0.3, 0.65, TRUCK_LOT.position.y + i * 2.0))
	var fence := Props.box(_outside, Vector3(0.02, 1.1, 18.0), Color(0.55, 0.6, 0.65, 0.4), Vector3(TRUCK_LOT.end.x + 0.3, 0.7, TRUCK_LOT.get_center().y))
	fence.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Ağaçlar (bina, saha ve yol dışında, sabit tohumla), yol boyu çalılar ve sokak lambaları.
func _build_trees() -> void:
	var gw := float(grid.size.x)
	var gh := float(grid.size.y)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var keep_out: Array[Rect2] = [Rect2(-2.5, -3.5, gw + 5.0, gh + 3.5), TRUCK_LOT.grow(1.2), ROAD.grow(0.8),
		Rect2(TRUCK_LOT.position.x, TRUCK_LOT.end.y, 4.0, ROAD.position.y - TRUCK_LOT.end.y), CAR_LOT.grow(1.0),
		CAR_DRIVE.grow(0.6), NORTH_APRON.grow(1.2), Rect2(6.5, -3.2, 4.0, 2.4)]
	var placed := 0
	var tries := 0
	while placed < 60 and tries < 900:
		tries += 1
		var p := Vector2(rng.randf_range(-22, 46), rng.randf_range(-22, 34))
		var bad := false
		for r in keep_out:
			if r.has_point(p):
				bad = true
				break
		if bad:
			continue
		var t := Props.tree(rng.randf())
		t.position = Vector3(p.x, 0, p.y)
		t.rotation.y = rng.randf() * TAU
		t.scale = Vector3.ONE * rng.randf_range(0.9, 1.4)
		_outside.add_child(t)
		placed += 1
	# Yol boyunca çalılar ve sokak lambaları (yolun kuzey kenarı, bağlantı yollarının dışında)
	for i in 30:
		var bx := ROAD.position.x + 1.0 + i * 1.9
		var bp := Vector2(bx, ROAD.position.y - 0.7)
		if CAR_DRIVE.grow(0.8).has_point(bp) or Rect2(TRUCK_LOT.position.x - 0.8, TRUCK_LOT.end.y, 5.6, 10.0).has_point(bp):
			continue
		Props.bush(_outside, Vector3(bx, 0, bp.y), rng.randf_range(0.7, 1.0))
	for i in 6:
		var lx := ROAD.position.x + 4.0 + i * 10.0
		var street := Props.design_raw("street_lamp")   # kolu -z'ye, yola uzanır
		if street != null:
			street.position = Vector3(lx, 0, ROAD.end.y + 0.4)
			_outside.add_child(street)
			continue
		Props.box(_outside, Vector3(0.12, 3.2, 0.12), Props.METAL_DARK, Vector3(lx, 1.6, ROAD.end.y + 0.4))
		Props.box(_outside, Vector3(0.12, 0.08, 0.9), Props.METAL_DARK, Vector3(lx, 3.2, ROAD.end.y - 0.05))
		Props.box(_outside, Vector3(0.3, 0.1, 0.4), Color("#F4F2EC"), Vector3(lx, 3.14, ROAD.end.y - 0.4))


## Batıdaki otopark: iki sıra park yeri (araçlar doğu-batı yönünde), ortada sürüş şeridi,
## güneyde yola bağlanan giriş. Arabalar yalnızca park yerlerinde durur.
func _build_parking() -> void:
	_plane(_outside, CAR_LOT, ASPHALT.lightened(0.06), -0.014)
	_plane(_outside, CAR_DRIVE, ASPHALT.lightened(0.06), -0.014)
	var white := Color("#F4F2EC")
	var spots := 5
	var step := (CAR_LOT.size.y - 1.2) / spots
	var rows: Array[float] = [CAR_LOT.position.x + 1.4, CAR_LOT.end.x - 1.4]   # sıra merkezleri (x)
	for rx in rows:
		for k in spots + 1:
			var z := CAR_LOT.position.y + 0.6 + k * step
			Props.box(_outside, Vector3(2.6, 0.01, 0.08), white, Vector3(rx, -0.008, z))
	# Kaldırım taşları ve sürüş şeridinde ok işaretleri
	for rx in [CAR_LOT.position.x + 0.15, CAR_LOT.end.x - 0.15]:
		Props.box(_outside, Vector3(0.25, 0.12, CAR_LOT.size.y), CONCRETE, Vector3(rx, 0.06, CAR_LOT.get_center().y))
	for k in 3:
		Props.box(_outside, Vector3(0.12, 0.01, 0.9), white, Vector3(CAR_LOT.get_center().x, -0.008, CAR_LOT.position.y + 2.0 + k * 3.0))
	# Park etmiş arabalar (bazı yerler boş)
	var taken := [[0, 0], [0, 2], [0, 3], [1, 1], [1, 2], [1, 4]]
	for i in taken.size():
		var row: int = taken[i][0]
		var spot: int = taken[i][1]
		var car := Props.car(i)
		car.position = Vector3(rows[row], 0, CAR_LOT.position.y + 0.6 + (spot + 0.5) * step)
		car.rotation_degrees.y = 90.0 if row == 0 else -90.0   # burnu sürüş şeridine bakar
		_outside.add_child(car)
	# Giriş tabelası
	var sign := Node3D.new()
	sign.position = Vector3(CAR_DRIVE.end.x + 0.5, 0, CAR_DRIVE.position.y + 0.6)
	Props.box(sign, Vector3(0.06, 1.6, 0.06), Props.METAL_DARK, Vector3(0, 0.8, 0))
	Props.box(sign, Vector3(0.6, 0.6, 0.05), Color("#2459B0"), Vector3(0, 1.75, 0))
	var l := Props.label("P", 120, false)
	l.outline_size = 0
	l.modulate = Color.WHITE
	l.position = Vector3(0, 1.75, 0.03)
	sign.add_child(l)
	_outside.add_child(sign)


## Yoldaki iki tünel ağzı kamyonların sağa/sola dönüşle sahneden çıkışını tamamlar.
func _build_road_tunnels() -> void:
	var road_z := ROAD.get_center().y
	var tunnel_len := 8.0
	var tunnel_color := Color("#343A42")
	for is_right in [false, true]:
		var edge_x := ROAD.end.x if is_right else ROAD.position.x
		var direction := 1.0 if is_right else -1.0
		var center_x := edge_x + direction * tunnel_len * 0.5
		var tunnel := Props.design_raw("tunnel")   # 8 m, ağzı -z; ağız yola bakacak şekilde çevrilir
		if tunnel != null:
			tunnel.position = Vector3(center_x, 0, road_z)
			tunnel.rotation_degrees.y = 90.0 if is_right else -90.0
			_outside.add_child(tunnel)
			continue
		_plane(_outside, Rect2(minf(edge_x, edge_x + direction * tunnel_len), road_z - 1.65, tunnel_len, 3.3), Color("#3E444C"), -0.01)
		for side in [-1.0, 1.0]:
			Props.box(_outside, Vector3(tunnel_len, 2.8, 0.16), tunnel_color, Vector3(center_x, 1.4, road_z + side * 1.57))
		Props.box(_outside, Vector3(tunnel_len, 0.2, 3.3), tunnel_color, Vector3(center_x, 2.8, road_z))
		for side in [-1.0, 1.0]:
			Props.box(_outside, Vector3(0.28, 2.9, 0.28), Props.METAL_DARK, Vector3(edge_x, 1.45, road_z + side * 1.55))
		Props.box(_outside, Vector3(0.28, 0.28, 3.4), Props.METAL_DARK, Vector3(edge_x, 2.9, road_z))


func _object_center(id: int) -> Vector3:
	var sum := Vector2.ZERO
	var cells := grid.object_cells(id)
	for c in cells:
		sum += Agent.center(c)
	sum /= float(maxi(1, cells.size()))
	return Vector3(sum.x, 0, sum.y)


## Doğu duvarındaki kapı gruplarının z merkezleri (firmalar ve tedarik).
func _door_centers() -> Array[float]:
	var out: Array[float] = []
	for cid: String in state.ramp_objects:
		out.append(_object_center(state.ramp_objects[cid]).z)
	if state.receiving_object >= 0 and _supply_door_x() < 0.0:
		out.append(_object_center(state.receiving_object).z)
	return out


# --- Salon içi süsler (ızgarayı işgal etmez: duvar dibi ve boş köşeler) -----------------

func _build_interior() -> void:
	# Batı duvarı: dolaplar, yangın tüpü, variller
	for i in 4:
		var locker := Props.design_fixed("locker", -90.0)   # önü salona (doğuya) bakar
		if locker != null:
			locker.position = Vector3(0.26, 0, 0.6 + i * 0.52)
			_outside.add_child(locker)
			continue
		Props.box(_outside, Vector3(0.45, 1.8, 0.5), Color("#3D5A80").darkened(i * 0.04), Vector3(0.26, 0.9, 0.6 + i * 0.52))
		Props.box(_outside, Vector3(0.02, 0.1, 0.06), Color("#C9CED6"), Vector3(0.5, 1.0, 0.6 + i * 0.52))
	# Yangın tüpleri (model): batı duvarında, dolapların ve el arabasının yanında
	for spot: Array in [[Vector3(0.2, 0, 3.0), 90.0], [Vector3(0.2, 0, 8.75), 90.0]]:
		var ext := ProductModels.load_fit("res://assets/models/design/fire_extinguisher.glb", 0.6)
		if ext != null:
			ext.position = spot[0]
			ext.rotation_degrees.y = spot[1]
			_outside.add_child(ext)
	# Malzeme rafı (model): batı duvarında, dolapların yanında
	var supplies := ProductModels.load_fit("res://assets/models/design/supply_shelf.glb", 2.0)
	if supplies != null:
		supplies.position = Vector3(0.28, 0, 5.0)
		supplies.rotation_degrees.y = -90.0   # önü (-z) salona, doğuya bakar
		_outside.add_child(supplies)
	var barrels: Array[Color] = [Color("#2F6FD6"), Color("#2E8B57"), Color("#2F6FD6")]
	for i in 3:
		var barrel := Props.design_raw("barrel")
		if barrel != null:
			Props.tint(barrel, "varil", barrels[i])
			barrel.position = Vector3(0.35, 0, 6.6 + i * 0.52)
			barrel.rotation.y = i * 1.3
			_outside.add_child(barrel)
			continue
		Props.cyl(_outside, 0.24, 0.8, barrels[i], Vector3(0.35, 0.4, 6.6 + i * 0.52), 12)
	# Palet yığınları ve koliler
	for spot: Vector3 in [Vector3(2.2, 0.72, 0.6)]:
		var boxes := ProductModels.load_fit("res://assets/models/design/carton_stack.glb", 1.15)
		if boxes != null:
			boxes.position = spot
			_outside.add_child(boxes)
	for spec: Array in [[Vector3(2.2, 0, 0.6), 5, 0], [Vector3(2.4, 0, 6.4), 7, 0]]:
		var base: Vector3 = spec[0]
		var n: int = spec[1]
		for k in n:
			var pal := Props.design_raw("pallet")   # 1,2 × 0,144 × 0,8 m; üst üste, hafif kaymalı
			if pal != null:
				pal.position = base + Vector3(sin(k * 2.3) * 0.03, k * 0.144, cos(k * 1.7) * 0.03)
				pal.rotation.y = sin(k * 3.1) * 0.04
				_outside.add_child(pal)
				continue
			Props.box(_outside, Vector3(1.2, 0.12, 0.9), Props.WOOD_DARK, base + Vector3(0, 0.06 + k * 0.14, 0))
		for k in int(spec[2]):
			Props.carton(_outside, Vector3(0.5, 0.4, 0.4), base + Vector3(-0.28 + (k % 2) * 0.56, 0.12 + n * 0.14 + (k / 2) * 0.4, 0))
	# Batı duvarında, varillerin yanında el arabası (model)
	var truck := ProductModels.load_fit("res://assets/models/design/hand_truck.glb", 1.25)
	if truck != null:
		truck.position = Vector3(0.4, 0, 8.2)
		truck.rotation_degrees.y = 70.0
		_outside.add_child(truck)
	# Yaya yolu: masanın önü boyunca sarı kesikli çizgi
	for i in 14:
		Props.box(_outside, Vector3(0.5, 0.006, 0.08), Props.HAZARD, Vector3(4.6 + i * 0.75, 0.006, 9.96))
	# Zemine "TEDARİK" yazısı
	if state.receiving_object >= 0:
		var rc := _object_center(state.receiving_object)
		var l := Props.label("TEDARİK", 64, false)
		l.rotation_degrees.x = -90
		l.position = Vector3(rc.x, 0.012, rc.z + (0.75 if rc.z < 1.0 else 0.65))
		l.modulate = Color(0.45, 0.36, 0.15, 0.65)
		l.outline_size = 0
		_outside.add_child(l)


# --- Lambalar --------------------------------------------------------------------------

## Bant üstünde barkod tarayıcı kapı, kamyon sahasında trafik konileri (assets/models/design).
func _build_details() -> void:
	var scan := Props.design("scanner_gate", 1.77, 90.0)
	scan.position = Vector3(11.5, 0, 11.5)
	_outside.add_child(scan)
	for spot: Vector3 in [Vector3(23.4, 0, 13.6), Vector3(24.2, 0, 13.6), Vector3(31.0, 0, -2.2), Vector3(31.0, 0, 14.2)]:
		var cone := Props.design("traffic_cone", 0.54)
		cone.position = spot
		_outside.add_child(cone)


func _build_lamps() -> void:
	var bulb := Props.mat(Color("#FFE7B8")).duplicate() as StandardMaterial3D
	bulb.emission_enabled = true
	bulb.emission = Color("#FFD48A")
	_glow_mats.append(bulb)
	_bulb = bulb
	for x in LAMP_X:
		for z in LAMP_Z:
			var lamp := Node3D.new()
			lamp.position = Vector3(x, 0, z)
			var hang := Props.design_raw("ceiling_lamp")   # orijin tavanda, lamba 1,3 m aşağı sarkar
			if hang != null:
				hang.position.y = 4.6
				Props.set_mat(hang, "ampul", bulb, false)
				lamp.add_child(hang)
			else:
				Props.cyl(lamp, 0.012, 1.0, Props.RUBBER, Vector3(0, 4.1, 0), 4)
				Props.cyl(lamp, 0.34, 0.26, Color("#2A2E33"), Vector3(0, 3.5, 0), 14, 0.08)
				var b := Props.ball(lamp, 0.13, Color.WHITE, Vector3(0, 3.36, 0), 8)
				b.material_override = bulb
				b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# Aşağı bakan spot: zeminde yumuşak kenarlı sıcak ışık havuzu bırakır.
			var l := SpotLight3D.new()
			l.position = Vector3(0, 3.3, 0)
			l.rotation_degrees.x = -90.0
			l.spot_range = 6.0
			l.spot_angle = 52.0
			l.spot_angle_attenuation = 1.6
			l.spot_attenuation = 0.8
			l.light_color = Color("#FFD9A0")
			l.shadow_enabled = false
			lamp.add_child(l)
			_lights.append(l)
			_night.add_child(lamp)
	# Kamyon sahasında iki direk lamba
	for z: float in [1.0, 10.0]:
		var pole := Node3D.new()
		pole.position = Vector3(TRUCK_LOT.end.x - 0.4, 0, z)
		var post := Props.design_raw("street_lamp")
		if post != null:
			post.rotation_degrees.y = 90.0   # kol -x'e, kamyon sahasına uzanır
			Props.set_mat(post, "ampul", bulb, false)
			pole.add_child(post)
		else:
			Props.cyl(pole, 0.07, 4.2, Props.METAL_DARK, Vector3(0, 2.1, 0), 6)
			Props.box(pole, Vector3(0.9, 0.06, 0.1), Props.METAL_DARK, Vector3(-0.4, 4.18, 0))
			var head := Props.box(pole, Vector3(0.4, 0.1, 0.26), Color.WHITE, Vector3(-0.8, 4.1, 0))
			head.material_override = bulb
		var l := OmniLight3D.new()
		l.position = Vector3(-0.8, 3.8, 0)
		l.omni_range = 9.0
		l.light_color = Color("#FFD9A0")
		l.set_meta("outdoor", true)
		pole.add_child(l)
		_lights.append(l)
		_night.add_child(pole)


# --- Prestij süsleri (Investments) --------------------------------------------------------

## Alınan prestij öğelerini binanın dışına yerleştirir (salonun içi raflara ve yürüme yoluna ayrılmış):
## yeşil depo: batı duvarı ve (bölge açılana dek) güney duvarı boyunca saksılar; dinlenme köşesi: otoparkın
## kuzeyinde şemsiyeli masalar, su sebili ve kahve tezgâhı; peyzaj: yol boyunca ve otoparkın batısında ağaçlar;
## ışıklandırma: kamyon sahasının doğusunda gece yanan direkler. Altın tabela _build_side'da.
func _build_prestige() -> void:
	if state == null:
		return
	if Investments.owned(state, "green_depot"):
		var z := 1.0
		while z < 12.5:
			_decor_model("potted_plant", 0.9, Vector3(-0.75, 0, z))
			z += 2.2
		for gx in range(1, grid.size.x, 2):
			if not _unlocked(Vector2i(gx, 13)):   # açılan bölgenin zeminine saksı konmaz
				_decor_model("potted_plant", 0.9, Vector3(gx, 0, 13.5))
	if Investments.owned(state, "staff_lounge"):
		_plane(_decor, LOUNGE, CONCRETE, -0.012)
		var c := LOUNGE.get_center()
		for dx: float in [-1.5, 1.1]:
			var at := Vector3(c.x + dx, 0, c.y + 0.5)
			Props.cyl(_decor, 0.5, 0.05, Props.WOOD, at + Vector3(0, 0.74, 0), 16)
			Props.cyl(_decor, 0.03, 2.2, Props.METAL_DARK, at + Vector3(0, 1.1, 0), 6)
			Props.cyl(_decor, 1.15, 0.4, Color("#D9653B"), at + Vector3(0, 2.2, 0), 8, 0.05)
			_decor_model("office_chair", 0.95, at + Vector3(-0.85, 0, 0), -90.0)
			_decor_model("office_chair", 0.95, at + Vector3(0.85, 0, 0), 90.0)
		Props.box(_decor, Vector3(1.2, 0.85, 0.5), Props.WOOD, Vector3(c.x - 0.2, 0.425, LOUNGE.position.y + 0.45))
		_decor_model("coffee_machine", 0.5, Vector3(c.x - 0.2, 0.85, LOUNGE.position.y + 0.45), 180.0)
		_decor_model("water_cooler", 1.3, Vector3(c.x + 1.0, 0, LOUNGE.position.y + 0.45), 180.0)
	if Investments.owned(state, "landscaping"):
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		var z2 := CAR_LOT.position.y
		while z2 <= CAR_LOT.end.y + 0.1:
			var tr := Props.tree(rng.randf())
			tr.position = Vector3(CAR_LOT.position.x - 1.6, 0, z2)
			tr.rotation.y = rng.randf() * TAU
			tr.scale = Vector3.ONE * rng.randf_range(1.0, 1.25)
			_decor.add_child(tr)
			z2 += 2.4
		# Yol boyu: küçük ağaçlar (depoyu kapatmasın) ve aralarında çalılar
		for k in 7:
			var t := Props.tree(rng.randf())
			t.position = Vector3(1.0 + k * 3.2, 0, ROAD.position.y - 0.9)
			t.rotation.y = rng.randf() * TAU
			t.scale = Vector3.ONE * rng.randf_range(0.6, 0.72)
			_decor.add_child(t)
			if k < 6:
				Props.bush(_decor, Vector3(2.6 + k * 3.2, 0, ROAD.position.y - 1.1), rng.randf_range(0.9, 1.15))
	if Investments.owned(state, "facade_lights"):
		for z3: float in [-1.0, 4.0, 9.0, 13.5]:
			var pole := Node3D.new()
			pole.position = Vector3(TRUCK_LOT.end.x + 0.9, 0, z3)
			var post := Props.design_raw("street_lamp")
			if post != null:
				post.rotation_degrees.y = 90.0   # kol -x'e, kamyon sahasına uzanır
				if _bulb != null:
					Props.set_mat(post, "ampul", _bulb, false)
				pole.add_child(post)
			else:
				Props.cyl(pole, 0.07, 4.2, Props.METAL_DARK, Vector3(0, 2.1, 0), 6)
			var l := OmniLight3D.new()
			l.position = Vector3(-0.8, 3.8, 0)
			l.omni_range = 8.0
			l.light_color = Color("#FFE2B0")
			l.set_meta("outdoor", true)
			pole.add_child(l)
			_decor_lights.append(l)
			_decor.add_child(pole)
		set_night(_night_f)


func _decor_model(name: String, size: float, pos: Vector3, rot := 0.0) -> void:
	var m := Props.design(name, size, rot)
	m.position = pos
	_decor.add_child(m)


# --- Duvarlar ve kapılar ----------------------------------------------------------------

## Doğu duvarında her firma alanının satırlarında kapı, mal kabulün satırlarında tedarik kapısı.
## Anahtar "x,y,yön" -> {"color", "title", "cid"}.
func _doors() -> Dictionary:
	var out := {}
	var east := grid.size.x - 1
	for cid: String in state.ramp_objects:
		var info := {"color": CARRIER_COLORS.get(cid, Color("#3d7fd1")), "title": state.carrier_name(cid), "cid": cid}
		for c in grid.object_cells(state.ramp_objects[cid]):
			out["%d,%d,E" % [east, c.y]] = info
	if state.receiving_object >= 0:
		var info := {"color": Color("#5F646B"), "title": "Tedarik", "cid": ""}
		for c in grid.object_cells(state.receiving_object):
			if c.y == 0:   # arka (kuzey) duvardaki tedarik kapısı
				out["%d,0,N" % c.x] = info
			else:          # eski kayıtta taşınamadıysa doğu duvarında
				out["%d,%d,E" % [east, c.y]] = info
	return out


## Tedarik kapısının x merkezi (mal kabul kuzey duvarındaysa), yoksa -1.
func _supply_door_x() -> float:
	if state.receiving_object < 0 or not grid.objects.has(state.receiving_object):
		return -1.0
	var rc := _object_center(state.receiving_object)
	return rc.x if rc.z < 1.0 else -1.0


# --- Kaldırım ve genişleme arsaları ---------------------------------------------------

## Açık bölgelerin çevresinde beton kaldırım; kilitli bölgeler çimenli arsa: alçak çit, köşelerde
## direk, ortada "GENİŞLEME ALANI" tabelası ve birkaç koni. Bölge alınınca rebuild() yeniden kurar.
func _build_lots() -> void:
	var hall := Rect2(0, 0, float(grid.size.x), 13.0)
	var open: Array[Rect2] = [hall]
	var locked: Array[Dictionary] = []
	for z: Dictionary in grid.zones:
		var r: Rect2i = z["rect"]
		var rect := Rect2(Vector2(r.position), Vector2(r.size))
		if str(z["id"]) == "hall":
			hall = rect
			open[0] = rect
		elif bool(z["unlocked"]):
			open.append(rect)
		else:
			locked.append({"id": str(z["id"]), "rect": rect})
	for r in open:
		_plane(_lots, r.grow(1.2), CONCRETE, -0.02)
	for z: Dictionary in locked:
		var r: Rect2 = z["rect"]
		var plot := r.grow_individual(-0.4, -0.8, -0.4, -0.4)
		_plane(_lots, plot, GRASS.lightened(0.08), -0.025)
		# Alçak çit: köşe ve ara direkler, üstte iki tel (model varsa 2 m'lik ahşap modüller)
		var c0 := Vector3(plot.position.x, 0, plot.position.y)
		var c1 := Vector3(plot.end.x, 0, plot.position.y)
		var c2 := Vector3(plot.end.x, 0, plot.end.y)
		var c3 := Vector3(plot.position.x, 0, plot.end.y)
		var wood_post := Vector3(0.08, 0.7, 0.08)
		if _fence_run(_lots, "wood_fence", c0, c1, wood_post, Color("#C9B48A")):
			_fence_run(_lots, "wood_fence", c1, c2, wood_post, Color("#C9B48A"))
			_fence_run(_lots, "wood_fence", c2, c3, wood_post, Color("#C9B48A"))
			_fence_run(_lots, "wood_fence", c3, c0, wood_post, Color("#C9B48A"))
			_lot_sign(z, plot)
			continue
		var posts := int(plot.size.x / 2.0)
		for k in posts + 1:
			var x := plot.position.x + k * plot.size.x / posts
			for zz in [plot.position.y, plot.end.y]:
				Props.box(_lots, Vector3(0.08, 0.7, 0.08), Color("#C9B48A"), Vector3(x, 0.35, zz))
		for zz in [plot.position.y, plot.end.y]:
			for h in [0.3, 0.6]:
				Props.box(_lots, Vector3(plot.size.x, 0.04, 0.03), Color("#B59E72"), Vector3(plot.get_center().x, h, zz))
		for xx in [plot.position.x, plot.end.x]:
			for h in [0.3, 0.6]:
				Props.box(_lots, Vector3(0.03, 0.04, plot.size.y), Color("#B59E72"), Vector3(xx, h, plot.get_center().y))
		_lot_sign(z, plot)
	Props.bake(_lots)



## Kilitli arsanın tabelası ve önündeki dubalar.
func _lot_sign(z: Dictionary, plot: Rect2) -> void:
	# Tabela: iki ayak üstünde levha
	var name := str(data.zones.get(z["id"], {}).get("name", "Genişleme alanı"))
	var sign := Node3D.new()
	sign.position = Vector3(plot.get_center().x, 0, plot.get_center().y)
	for sx in [-0.9, 0.9]:
		Props.box(sign, Vector3(0.08, 1.3, 0.08), Props.METAL_DARK, Vector3(sx, 0.65, 0))
	Props.box(sign, Vector3(2.4, 0.8, 0.06), Color("#F2C230"), Vector3(0, 1.45, 0))
	var l := Props.label("GENİŞLEME ALANI\n" + tr_upper(name), 44, false)
	l.outline_size = 0
	l.modulate = Color("#1F2328")
	l.position = Vector3(0, 1.45, 0.04)
	Props.fit_text(l, 2.2)
	sign.add_child(l)
	_lots.add_child(sign)
	for k in 3:
		var cone := Props.design("traffic_cone", 0.42)
		cone.position = Vector3(plot.position.x + 1.5 + k * 1.2, 0, plot.end.y - 0.8)
		_lots.add_child(cone)


func _build_walls() -> void:
	var doors := _doors()
	var dirs := {"N": Vector2i(0, -1), "S": Vector2i(0, 1), "W": Vector2i(-1, 0), "E": Vector2i(1, 0)}
	for d: String in dirs:
		var off: Vector2i = dirs[d]
		var lines := {}
		for x in grid.size.x:
			for y in grid.size.y:
				var c := Vector2i(x, y)
				if not _unlocked(c) or _unlocked(c + off):
					continue
				var key := (c.y if off.y != 0 else c.x)
				if not lines.has(key):
					lines[key] = []
				(lines[key] as Array).append(c)
		for key: int in lines:
			var cells: Array = lines[key]
			cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a.x + a.y) < (b.x + b.y))
			_build_side(d, off, cells, doors)


func _build_side(d: String, off: Vector2i, cells: Array, doors: Dictionary) -> void:
	var side := Node3D.new()
	_walls.add_child(side)
	var labels: Array = []
	var horizontal := off.y != 0     # kuzey/güney duvarı x boyunca uzanır
	var run_start := -1.0
	var run_end := -1.0
	var segs: Array[Vector2] = []
	for c: Vector2i in cells:
		var t := float(c.x if horizontal else c.y)
		var door: Dictionary = doors.get("%d,%d,%s" % [c.x, c.y, d], {})
		if not door.is_empty():
			if run_start >= 0.0:
				segs.append(Vector2(run_start, run_end))
				run_start = -1.0
			continue
		if run_start >= 0.0 and absf(t - run_end) < 0.01:
			run_end = t + 1.0
		else:
			if run_start >= 0.0:
				segs.append(Vector2(run_start, run_end))
			run_start = t
			run_end = t + 1.0
	if run_start >= 0.0:
		segs.append(Vector2(run_start, run_end))
	var first: Vector2i = cells[0]
	var fixed := float(first.y + (1 if off.y > 0 else 0)) if horizontal else float(first.x + (1 if off.x > 0 else 0))
	var nrm := Vector2(off.x, off.y)
	var outward := WALL_T * 0.5
	var sign_mid := float(grid.size.x) * 0.5
	for s in segs:
		var wlen := s.y - s.x + WALL_T
		var mid := (s.x + s.y) * 0.5
		var pos := Vector3(mid, 0, fixed + nrm.y * outward) if horizontal else Vector3(fixed + nrm.x * outward, 0, mid)
		var size := Vector3(wlen, WALL_H, WALL_T) if horizontal else Vector3(WALL_T, WALL_H, wlen)
		Props.box(side, size, WALL_COLOR, pos + Vector3(0, WALL_H * 0.5, 0))
		Props.box(side, Vector3(size.x + 0.02, 0.5, size.z + 0.02), WALL_BASE, pos + Vector3(0, 0.25, 0))
		Props.box(side, Vector3(size.x + 0.08, 0.16, size.z + 0.08), WALL_TRIM, pos + Vector3(0, WALL_H + 0.08, 0))
		# Yüksek pencereler (kuzey duvarı, tabelanın iki yanı)
		if d == "N":
			var n := int((s.y - s.x) / 3.6)
			for k in n:
				var wt := s.x + 1.8 + k * 3.6
				if absf(wt - sign_mid) < 2.6:
					continue
				var wpos := Vector3(wt, 2.45, pos.z)
				Props.box(side, Vector3(1.9, 0.7, WALL_T + 0.04), Color("#F7F4EC"), wpos)
				Props.box(side, Vector3(1.75, 0.58, WALL_T + 0.05), Color("#9FC6DE"), wpos)
	for c: Vector2i in cells:
		var door: Dictionary = doors.get("%d,%d,%s" % [c.x, c.y, d], {})
		if door.is_empty():
			continue
		var t := float(c.x if horizontal else c.y) + 0.5
		var base := Vector3(t, 0, fixed + nrm.y * outward) if horizontal else Vector3(fixed + nrm.x * outward, 0, t)
		# Aynı kapı grubunun komşu karelerinde kasa direği yok: grup tek geniş kapı gibi açılır.
		var step := Vector2i(1, 0) if horizontal else Vector2i(0, 1)
		var prev: Dictionary = doors.get("%d,%d,%s" % [c.x - step.x, c.y - step.y, d], {})
		var nxt: Dictionary = doors.get("%d,%d,%s" % [c.x + step.x, c.y + step.y, d], {})
		_door_cell(side, base, horizontal, prev.get("title", "") != door["title"], nxt.get("title", "") != door["title"])
	# Kapı grupları için tabela (içeriden okunur)
	var done := {}
	for c: Vector2i in cells:
		var door: Dictionary = doors.get("%d,%d,%s" % [c.x, c.y, d], {})
		if door.is_empty() or done.has(door["title"]):
			continue
		done[door["title"]] = true
		var span: Array[float] = []
		for c2: Vector2i in cells:
			var d2: Dictionary = doors.get("%d,%d,%s" % [c2.x, c2.y, d], {})
			if not d2.is_empty() and d2["title"] == door["title"]:
				span.append(float(c2.x if horizontal else c2.y) + 0.5)
		var t: float = (span.min() + span.max()) * 0.5
		var inner := -nrm * (outward + 0.02)
		var spos := Vector3(t, WALL_H - 0.25, fixed + inner.y) if horizontal else Vector3(fixed + inner.x, WALL_H - 0.25, t)
		var plate_len := float(span.size()) * 0.8
		var psize := Vector3(plate_len, 0.4, 0.06) if horizontal else Vector3(0.06, 0.4, plate_len)
		Props.box(side, psize, door["color"], spos)
		var l := Props.label(str(door["title"]).replace("i", "İ").to_upper(), 40, false)
		l.outline_size = 0
		l.modulate = Color.WHITE
		l.position = spos + Vector3(-nrm.x * 0.04, 0, -nrm.y * 0.04)
		l.rotation.y = atan2(-nrm.x, -nrm.y)
		Props.fit_text(l, plate_len - 0.2)
		side.add_child(l)
		labels.append(l)
	# KARGOLA DEPO tabelası: kuzey duvarının ortası, içe bakar
	if d == "N" and first.y == 0:
		var gold := state != null and Investments.owned(state, "gold_sign")
		if gold:   # altın çerçeve: levhanın arkasında biraz daha büyük altın plaka
			Props.box(side, Vector3(4.5, 1.3, 0.06), GOLD, Vector3(sign_mid, 2.3, fixed + 0.04))
		Props.box(side, Vector3(4.2, 1.0, 0.08), Color("#1F2328"), Vector3(sign_mid, 2.3, fixed + 0.06))
		Props.box(side, Vector3(0.6, 0.6, 0.1), GOLD if gold else Color("#D9A15B"), Vector3(sign_mid - 1.55, 2.3, fixed + 0.08))
		var l := Props.label("KARGOLA", 110, false)
		l.outline_size = 0
		l.modulate = Color.WHITE
		l.position = Vector3(sign_mid + 0.35, 2.4, fixed + 0.11)
		side.add_child(l)
		labels.append(l)
		var l2 := Props.label("DEPO", 44, false)
		l2.outline_size = 0
		l2.modulate = Color("#F2C94C") if gold else Color("#F2A33A")
		if gold:
			l.modulate = Color("#F6E27A")
		l2.position = Vector3(sign_mid + 1.5, 2.02, fixed + 0.11)
		side.add_child(l2)
		labels.append(l2)
		_sign_main = l
		_sign_sub = l2
		set_sign_name(state.profile.warehouse if state != null else "")
	side.set_meta("labels", labels)
	_sides.append({"node": side, "normal": nrm})


## Tek hücrelik kapı: ikaz çizgili kasa, yarı inik kaburgalı kepenk, yerde rampa sacı.
func _door_cell(side: Node3D, base: Vector3, horizontal: bool, jamb_lo := true, jamb_hi := true) -> void:
	var h := 2.7
	var frame := Vector3(0.1, h, WALL_T + 0.06) if horizontal else Vector3(WALL_T + 0.06, h, 0.1)
	for s in [-0.5, 0.5]:
		if (s < 0.0 and not jamb_lo) or (s > 0.0 and not jamb_hi):
			continue
		var p := base + (Vector3(s, h * 0.5, 0) if horizontal else Vector3(0, h * 0.5, s))
		Props.box(side, frame, Props.HAZARD, p)
		for k in 5:
			var stripe := Vector3(0.11, 0.12, WALL_T + 0.07) if horizontal else Vector3(WALL_T + 0.07, 0.12, 0.11)
			Props.box(side, stripe, Props.HAZARD_DARK, p + Vector3(0, -h * 0.5 + 0.2 + k * 0.52, 0))
	var lintel := Vector3(1.0 + WALL_T, WALL_H - h, WALL_T) if horizontal else Vector3(WALL_T, WALL_H - h, 1.0 + WALL_T)
	Props.box(side, lintel, WALL_COLOR, base + Vector3(0, h + (WALL_H - h) * 0.5, 0))
	Props.box(side, Vector3(lintel.x + 0.08, 0.16, lintel.z + 0.08), WALL_TRIM, base + Vector3(0, WALL_H + 0.08, 0))
	var shutter := Vector3(0.98, 1.0, 0.05) if horizontal else Vector3(0.05, 1.0, 0.98)
	Props.box(side, shutter, Color("#7D848D"), base + Vector3(0, h - 0.5, 0))
	for k in 6:
		var rib := Vector3(0.98, 0.025, 0.07) if horizontal else Vector3(0.07, 0.025, 0.98)
		Props.box(side, rib, Color("#5F666F"), base + Vector3(0, h - 0.95 + k * 0.17, 0))
	var plate := Vector3(1.0, 0.04, 0.6) if horizontal else Vector3(0.6, 0.04, 1.0)
	Props.box(side, plate, Color("#5B6068"), base + Vector3(0, 0.02, 0))


## Tabelaya deponun adını yazar (büyük harf, Türkçe i/ı doğru). Boş ya da varsayılan adda
## "KARGOLA / DEPO" kalır. Uzun adlar levhaya sığacak kadar küçülür ve ortalanır.
func set_sign_name(warehouse: String) -> void:
	if _sign_main == null:
		return
	var custom := not warehouse.is_empty() and warehouse != Profile.DEFAULT_WAREHOUSE
	_sign_main.text = tr_upper(warehouse) if custom else "KARGOLA"
	_sign_sub.text = "" if custom else "DEPO"   # duvar alçalınca yazılar yeniden görünür yapılıyor; gizlemek yetmez
	_sign_main.position.y = 2.3 if custom else 2.4   # alt yazı yoksa levhada ortalanır
	Props.fit_text(_sign_main, SIGN_TEXT_W if custom else 2.4)


static func tr_upper(s: String) -> String:
	return s.replace("i", "İ").replace("ı", "I").to_upper()

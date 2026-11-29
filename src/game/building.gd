## Depo binası ve çevresi: çim, yol, otopark, ağaçlar; açık bölgelerin çevresinde duvarlar,
## rampa ve mal kabul kapıları, KARGOLA tabelası; kilitli bölgeler çitli arsa.
## Kameraya bakan duvarlar alçalır, böylece içerisi her açıdan görünür.
class_name Building
extends Node3D

const WALL_H := 3.0
const WALL_T := 0.2
const WALL_LOW := 0.12        # kameraya bakan duvarın ölçeği
const WALL_COLOR := Color("#EFE9DC")
const WALL_BASE := Color("#8C929B")
const WALL_TRIM := Color("#2F6FD6")
const GRASS := Color("#8CBF68")
const ASPHALT := Color("#5B6068")
const GRAVEL := Color("#C4BBA3")
const FLOOR := Color("#D9D2C3")
const CARRIER_COLORS := {"marti": Color("#2F6FD6"), "cinar": Color("#2E8B57"), "yeni": Color("#8E5CC4")}

## Tır şeridi (doğu kanadı alınmadıysa bina dışında asfalt) ve tedarik şeridi.
const TRUCK_LANE := Rect2(12.0, -6.0, 3.0, 16.0)
const SUPPLY_LANE := Rect2(-2.7, -6.0, 2.6, 16.5)
const ROAD := Rect2(-10.0, -6.0, 46.0, 2.6)

var grid: WarehouseGrid
var state: GameState
var data: GameData
## Her duvar yüzü: {"node": Node3D, "normal": Vector2}
var _sides: Array[Dictionary] = []
var _outside: Node3D
var _walls: Node3D
var _plots: Node3D
var _night: Node3D                      # akşam yanan lambalar ve ofis (birleştirilmez)
var _lights: Array[OmniLight3D] = []
var _glow_mats: Array[StandardMaterial3D] = []
## Ofis eki: binanın batısında, tedarik yolunun güneyinde.
const OFFICE := Rect2(-7.2, 11.4, 6.4, 6.6)
const STAFF_LOT := Rect2(-12.5, -11.5, 9.0, 5.2)


func setup(game_state: GameState) -> void:
	state = game_state
	grid = game_state.grid
	data = game_state.data
	_outside = Node3D.new()
	add_child(_outside)
	_walls = Node3D.new()
	add_child(_walls)
	_build_outside()
	Props.bake(_outside)
	_night = Node3D.new()
	_night.name = "Night"
	add_child(_night)
	_build_office()
	_build_lamps()
	rebuild()
	set_night(0.0)


## Bölge satın alınınca duvarlar ve arsalar yeniden kurulur.
func rebuild() -> void:
	for c in _walls.get_children():
		c.queue_free()
	_sides.clear()
	_build_plots()
	Props.bake(_plots)
	_build_walls()
	for side in _sides:
		Props.bake(side["node"])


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


func _unlocked(c: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO, grid.size).has_point(c) and grid.is_unlocked(c)


func _zone_open(id: String) -> bool:
	for z: Dictionary in grid.zones:
		if z["id"] == id:
			return z["unlocked"]
	return false


# --- Dış alan ------------------------------------------------------------------------

func _plane(parent: Node3D, rect: Rect2, c: Color, y: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = rect.size
	pm.material = Props.mat(c)
	mi.mesh = pm
	mi.position = Vector3(rect.get_center().x, y, rect.get_center().y)
	parent.add_child(mi)
	return mi


func _build_outside() -> void:
	_plane(_outside, Rect2(-40, -40, 104, 100), GRASS, -0.02)
	_plane(_outside, ROAD, ASPHALT, -0.01)
	for i in 23:
		Props.box(_outside, Vector3(1.0, 0.01, 0.12), Color("#F4F2EC"), Vector3(ROAD.position.x + 1.0 + i * 2.0, -0.004, ROAD.get_center().y))
	_plane(_outside, SUPPLY_LANE, ASPHALT, -0.012)
	# Otopark (yolun kuzeyi)
	var lot := Rect2(1.0, -11.5, 9.0, 5.2)
	_plane(_outside, lot, ASPHALT.lightened(0.08), -0.012)
	for i in 7:
		Props.box(_outside, Vector3(0.08, 0.01, 2.2), Color("#F4F2EC"), Vector3(lot.position.x + 0.6 + i * 1.3, -0.004, lot.position.y + 1.3))
	var car_cols: Array[Color] = [Color("#C0392B"), Color("#2F6FD6"), Color("#ECECEC"), Color("#2E8B57")]
	for i in 4:
		var c := Props.car(car_cols[i])
		c.position = Vector3(lot.position.x + 1.25 + [0, 1, 3, 5][i] * 1.3, 0, lot.position.y + 1.3)
		c.rotation_degrees.y = 180.0 if i % 2 == 0 else 0.0
		_outside.add_child(c)
	# Personel otoparkı (batıda, yolun kuzeyi): iki sıra park yeri, arabalar, bisiklet parkı
	var lot2 := STAFF_LOT
	_plane(_outside, lot2, ASPHALT.lightened(0.08), -0.012)
	for i in 7:
		for zz in [lot2.position.y + 1.3, lot2.end.y - 1.3]:
			Props.box(_outside, Vector3(0.08, 0.01, 2.2), Color("#F4F2EC"), Vector3(lot2.position.x + 0.6 + i * 1.3, -0.004, zz))
	var car_cols2: Array[Color] = [Color("#F2C230"), Color("#5B6068"), Color("#ECECEC"), Color("#8E5CC4"), Color("#C0392B")]
	var spots := [[0, 0], [2, 0], [3, 1], [5, 0], [1, 1]]
	for i in spots.size():
		var c := Props.car(car_cols2[i])
		var row: int = spots[i][1]
		c.position = Vector3(lot2.position.x + 1.25 + int(spots[i][0]) * 1.3, 0, lot2.position.y + 1.3 if row == 0 else lot2.end.y - 1.3)
		c.rotation_degrees.y = 180.0 if row == 0 else 0.0
		_outside.add_child(c)
	for i in 4:
		Props.box(_outside, Vector3(0.05, 0.5, 0.6), Props.METAL_DARK, Vector3(lot2.end.x - 0.4, 0.25, lot2.position.y + 1.6 + i * 0.5))
	# Ofise giden yürüme yolu
	_plane(_outside, Rect2(OFFICE.get_center().x - 0.6, -3.4, 1.2, OFFICE.position.y + 3.4), GRAVEL.lightened(0.1), -0.011)
	# Ağaçlar: binanın ve yolların dışında, sabit tohumla
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var keep_out: Array[Rect2] = [Rect2(-3.5, -12.5, 32, 34), ROAD.grow(0.8), lot.grow(0.8), OFFICE.grow(2.5),
		STAFF_LOT.grow(0.8)]
	var placed := 0
	var tries := 0
	while placed < 70 and tries < 900:
		tries += 1
		var p := Vector2(rng.randf_range(-22, 46), rng.randf_range(-24, 40))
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
		t.scale = Vector3.ONE * rng.randf_range(0.85, 1.3)
		_outside.add_child(t)
		placed += 1
	for i in 26:
		var x := -3.4 + i * 1.2
		if x > SUPPLY_LANE.position.x - 0.3 and x < SUPPLY_LANE.end.x + 0.3:
			continue
		if x > TRUCK_LANE.position.x - 0.3 and x < TRUCK_LANE.end.x + 0.3:
			continue
		Props.bush(_outside, Vector3(x, 0, -2.9), rng.randf_range(0.8, 1.2))


# --- Ofis ve lambalar -----------------------------------------------------------------

## Camlı ofis eki: masalar, bilgisayarlar, sandalyeler, dolap, bitki, su sebili. Pencereler akşam yanar.
func _build_office() -> void:
	var o := Node3D.new()
	o.position = Vector3(OFFICE.get_center().x, 0, OFFICE.get_center().y)
	_night.add_child(o)
	var w := OFFICE.size.x
	var d := OFFICE.size.y
	Props.box(o, Vector3(w, 0.08, d), Color("#B8B1A2"), Vector3(0, 0.04, 0))
	Props.box(o, Vector3(w - 0.3, 0.02, d - 0.3), Color("#8FA8C0"), Vector3(0, 0.09, 0))
	var glass := Props.mat(Color("#BFE0F2", 0.35))
	var frame := Color("#3A4048")
	var h := 2.6
	# Kuzey ve batı duvarı dolu; güney ve doğu alçak cam, içi her açıdan görünsün.
	Props.box(o, Vector3(w, h, 0.15), WALL_COLOR, Vector3(0, h * 0.5, -d * 0.5))
	Props.box(o, Vector3(0.15, h, d), WALL_COLOR, Vector3(-w * 0.5, h * 0.5, 0))
	for side: Array in [[Vector3(w, 1.1, 0.06), Vector3(0, 0.55, d * 0.5)], [Vector3(0.06, 1.1, d), Vector3(w * 0.5, 0.55, 0)]]:
		var g := Props.box(o, side[0], Color.WHITE, side[1])
		g.material_override = glass
	for i in 5:
		Props.box(o, Vector3(0.08, 1.2, 0.08), frame, Vector3(-w * 0.5 + i * w / 4.0, 0.6, d * 0.5))
		Props.box(o, Vector3(0.08, 1.2, 0.08), frame, Vector3(w * 0.5, 0.6, -d * 0.5 + i * d / 4.0))
	Props.box(o, Vector3(w, 0.08, 0.1), frame, Vector3(0, 1.16, d * 0.5))
	Props.box(o, Vector3(0.1, 0.08, d), frame, Vector3(w * 0.5, 1.16, 0))
	var win := Props.mat(Color("#CFE6F5")).duplicate() as StandardMaterial3D
	_glow_mats.append(win)
	for i in 3:
		var wm := Props.box(o, Vector3(1.1, 0.8, 0.02), Color.WHITE, Vector3(-w * 0.3 + i * w * 0.3, 1.6, -d * 0.5 + 0.09))
		wm.material_override = win
	Props.box(o, Vector3(w + 0.1, 0.16, 0.2), WALL_TRIM, Vector3(0, h, -d * 0.5))
	var sign := Props.label("OFİS", 64, false)
	sign.position = Vector3(0, h + 0.3, -d * 0.5)
	sign.modulate = WALL_TRIM
	o.add_child(sign)
	for i in 3:
		var dx := -w * 0.3 + i * w * 0.3
		var dz := -d * 0.18
		Props.box(o, Vector3(1.3, 0.05, 0.7), Color("#E9E4DA"), Vector3(dx, 0.75, dz))
		for sx in [-0.6, 0.6]:
			Props.box(o, Vector3(0.05, 0.7, 0.6), frame, Vector3(dx + sx, 0.4, dz))
		Props.box(o, Vector3(0.5, 0.32, 0.04), Props.RUBBER, Vector3(dx, 1.0, dz - 0.2))
		var scr := Props.box(o, Vector3(0.44, 0.26, 0.01), Color("#8FD3FF"), Vector3(dx, 1.0, dz - 0.177))
		scr.material_override = Props.mat(Color("#8FD3FF"), false, 0.6)
		Props.box(o, Vector3(0.4, 0.02, 0.14), Color("#30343A"), Vector3(dx, 0.79, dz + 0.12))
		Props.box(o, Vector3(0.46, 0.06, 0.46), Color("#2F6FD6"), Vector3(dx, 0.48, dz + 0.6))
		Props.box(o, Vector3(0.46, 0.5, 0.06), Color("#2F6FD6"), Vector3(dx, 0.75, dz + 0.85))
		Props.cyl(o, 0.04, 0.4, frame, Vector3(dx, 0.26, dz + 0.6), 6)
	Props.cyl(o, 0.7, 0.05, Color("#E9E4DA"), Vector3(w * 0.15, 0.74, d * 0.22), 16)
	Props.cyl(o, 0.08, 0.7, frame, Vector3(w * 0.15, 0.37, d * 0.22), 8)
	for a in 4:
		var ang := a * TAU / 4.0 + 0.4
		Props.box(o, Vector3(0.4, 0.06, 0.4), Color("#2E8B57"), Vector3(w * 0.15 + cos(ang) * 1.0, 0.46, d * 0.22 + sin(ang) * 1.0))
	for i in 3:
		Props.box(o, Vector3(0.5, 1.4, 0.45), Color("#9AA3AD").darkened(i * 0.05), Vector3(-w * 0.5 + 0.4, 0.7, d * 0.05 + i * 0.52))
	Props.cyl(o, 0.2, 0.35, Color("#C9844F"), Vector3(-w * 0.5 + 0.45, 0.18, d * 0.38), 10)
	Props.ball(o, 0.38, Color("#4F8F3F"), Vector3(-w * 0.5 + 0.45, 0.65, d * 0.38), 7)
	Props.box(o, Vector3(0.32, 0.9, 0.32), Color("#ECECEC"), Vector3(w * 0.38, 0.45, -d * 0.4))
	Props.cyl(o, 0.14, 0.4, Color("#8FC6F0"), Vector3(w * 0.38, 1.1, -d * 0.4), 10)
	Props.box(o, Vector3(1.6, 0.9, 0.04), Color.WHITE, Vector3(-w * 0.12, 1.65, -d * 0.5 + 0.1))
	var l := OmniLight3D.new()
	l.position = Vector3(0, 2.3, 0)
	l.omni_range = 6.0
	l.light_color = Color("#FFE2B0")
	o.add_child(l)
	_lights.append(l)


## Sokak lambaları yolda ve otoparklarda; depo içinde her bölgenin üstünde bir tavan ışığı.
func _build_lamps() -> void:
	var bulb := Props.mat(Color("#FFF1C9")).duplicate() as StandardMaterial3D
	_glow_mats.append(bulb)
	var spots: Array[Vector2] = []
	for x: float in [-9.0, -2.0, 4.0, 10.0, 18.0, 26.0]:
		spots.append(Vector2(x, ROAD.position.y - 0.3))
	spots.append(Vector2(STAFF_LOT.position.x - 0.3, STAFF_LOT.get_center().y))
	spots.append(Vector2(10.3, -9.0))
	spots.append(Vector2(OFFICE.end.x + 0.5, OFFICE.position.y - 0.6))
	for p in spots:
		var lamp := Node3D.new()
		lamp.position = Vector3(p.x, 0, p.y)
		Props.cyl(lamp, 0.06, 3.4, Props.METAL_DARK, Vector3(0, 1.7, 0), 6)
		Props.box(lamp, Vector3(0.7, 0.06, 0.08), Props.METAL_DARK, Vector3(0.3, 3.38, 0))
		var head := Props.box(lamp, Vector3(0.34, 0.1, 0.22), Color.WHITE, Vector3(0.58, 3.3, 0))
		head.material_override = bulb
		var l := OmniLight3D.new()
		l.position = Vector3(0.58, 3.0, 0)
		l.omni_range = 7.5
		l.omni_attenuation = 1.4
		l.light_color = Color("#FFD9A0")
		lamp.add_child(l)
		_lights.append(l)
		_night.add_child(lamp)
	for z: Dictionary in grid.zones:
		var r := Rect2(z["rect"])
		var cl := OmniLight3D.new()
		cl.position = Vector3(r.get_center().x, 5.5, r.get_center().y)
		cl.omni_range = 11.0
		cl.omni_attenuation = 0.8
		cl.light_color = Color("#FFF3DC")
		cl.set_meta("zone", str(z["id"]))
		_night.add_child(cl)
		_lights.append(cl)


## 0 = gündüz, 1 = akşam karanlığı. Lambalar ve parlayan pencereler buna göre yanar.
func set_night(f: float) -> void:
	for l in _lights:
		var zone: String = l.get_meta("zone", "")
		l.visible = f > 0.02 and (zone == "" or _zone_open(zone))
		l.light_energy = f * (1.1 if zone == "" else 0.9)
	for m in _glow_mats:
		m.emission_enabled = f > 0.02
		m.emission = Color("#FFD27A")
		m.emission_energy_multiplier = f * 2.2

# --- Kilitli arsalar -------------------------------------------------------------------

func _build_plots() -> void:
	_plots = Node3D.new()
	_walls.add_child(_plots)
	if not _zone_open("east"):
		_plane(_plots, TRUCK_LANE, ASPHALT, 0.004)
		for i in 7:
			Props.box(_plots, Vector3(0.12, 0.01, 1.0), Color("#F4F2EC"), Vector3(TRUCK_LANE.get_center().x, 0.008, -5.0 + i * 2.4))
	for z: Dictionary in grid.zones:
		if z["unlocked"]:
			continue
		var r := Rect2(z["rect"])
		if z["id"] == "east":
			r = Rect2(r.position.x + TRUCK_LANE.size.x, r.position.y, r.size.x - TRUCK_LANE.size.x, r.size.y)
		_plane(_plots, r, GRAVEL, 0.003)
		_fence(r)
		var zd: Dictionary = data.zones.get(z["id"], {})
		if zd.is_empty():
			continue
		var sign := Node3D.new()
		sign.position = Vector3(r.get_center().x, 0, r.get_center().y)
		for sx in [-0.9, 0.9]:
			Props.box(sign, Vector3(0.08, 1.4, 0.08), Props.METAL_DARK, Vector3(sx, 0.7, 0))
		Props.box(sign, Vector3(2.2, 0.9, 0.06), Color.WHITE, Vector3(0, 1.55, 0))
		Props.box(sign, Vector3(2.2, 0.12, 0.07), Props.HAZARD, Vector3(0, 1.94, 0))
		var l := Props.label("%s\nSv %d · %s ₺" % [zd["name"], int(zd["level"]), TopBar._thousands(int(zd["price"]))], 44)
		l.modulate = Color("#1F2328")
		l.outline_modulate = Color.WHITE
		l.position = Vector3(0, 1.55, 0)
		sign.add_child(l)
		_plots.add_child(sign)


func _fence(r: Rect2) -> void:
	var pts := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in 4:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % 4]
		var mid := (a + b) * 0.5
		# Açık bir bölgeye bitişik kenarda çit yok (orada bina duvarı var).
		var probe := Vector2i((mid + (mid - r.get_center()).normalized() * 0.6).floor())
		if _unlocked(probe):
			continue
		var flen := a.distance_to(b)
		var along_x := absf(a.y - b.y) < 0.01
		var n := maxi(1, int(flen / 2.0))
		for k in n + 1:
			var p := a.lerp(b, float(k) / n)
			Props.box(_plots, Vector3(0.07, 1.1, 0.07), Props.METAL, Vector3(p.x, 0.55, p.y))
		for y in [0.45, 1.0]:
			Props.box(_plots, Vector3(flen if along_x else 0.04, 0.04, 0.04 if along_x else flen), Props.METAL, Vector3(mid.x, y, mid.y))
		var mesh := Props.box(_plots, Vector3(flen if along_x else 0.01, 0.9, 0.01 if along_x else flen), Color(0.55, 0.6, 0.65, 0.25), Vector3(mid.x, 0.6, mid.y))
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# --- Duvarlar -----------------------------------------------------------------------------

## Kapı açıklıkları: hücre kenarı -> {"color", "title"}. Kenar anahtarı "x,y,yön".
func _doors() -> Dictionary:
	var out := {}
	for cid: String in state.ramp_objects:
		var cells := grid.object_cells(state.ramp_objects[cid])
		for c in cells:
			out["%d,%d,E" % [c.x, c.y]] = {"color": CARRIER_COLORS.get(cid, Color("#3d7fd1")), "title": str(data.carriers[cid]["name"]), "cid": cid}
	# Mal kabulün satırlarında en yakın batı duvarına kapı (3 kareden yakınsa)
	if state.receiving_object >= 0:
		for c in grid.object_cells(state.receiving_object):
			var x := c.x
			while x > c.x - 3 and _unlocked(Vector2i(x - 1, c.y)):
				x -= 1
			if not _unlocked(Vector2i(x - 1, c.y)):
				out["%d,%d,W" % [x, c.y]] = {"color": Color("#5F646B"), "title": "Mal kabul", "cid": ""}
	return out


func _build_walls() -> void:
	var doors := _doors()
	# Dört yön: kenarın dış normali (x, z), komşu hücre farkı.
	var dirs := {"N": Vector2i(0, -1), "S": Vector2i(0, 1), "W": Vector2i(-1, 0), "E": Vector2i(1, 0)}
	for d: String in dirs:
		var off: Vector2i = dirs[d]
		# Kenar çizgilerine göre grupla: aynı çizgideki ardışık duvar parçaları tek yüz olur.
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
	var segs: Array[Vector2] = []    # duvar parçaları (başlangıç, bitiş), kenar ekseninde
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
	# Duvar çizgisinin sabit koordinatı
	var fixed := float(first.y + (1 if off.y > 0 else 0)) if horizontal else float(first.x + (1 if off.x > 0 else 0))
	var nrm := Vector2(off.x, off.y)
	var outward := WALL_T * 0.5
	for s in segs:
		var wlen := s.y - s.x + WALL_T
		var mid := (s.x + s.y) * 0.5
		var pos := Vector3(mid, 0, fixed + nrm.y * outward) if horizontal else Vector3(fixed + nrm.x * outward, 0, mid)
		var size := Vector3(wlen, WALL_H, WALL_T) if horizontal else Vector3(WALL_T, WALL_H, wlen)
		Props.box(side, size, WALL_COLOR, pos + Vector3(0, WALL_H * 0.5, 0))
		Props.box(side, Vector3(size.x + 0.02, 0.4, size.z + 0.02), WALL_BASE, pos + Vector3(0, 0.2, 0))
		Props.box(side, Vector3(size.x + 0.03, 0.14, size.z + 0.03), WALL_TRIM, pos + Vector3(0, WALL_H - 0.07, 0))
		# Pencereler
		var n := int((s.y - s.x) / 3.0)
		for k in n:
			var wt := s.x + 1.5 + k * 3.0
			var wpos := Vector3(wt, 1.95, pos.z) if horizontal else Vector3(pos.x, 1.95, wt)
			var wsize := Vector3(1.6, 0.7, WALL_T + 0.04) if horizontal else Vector3(WALL_T + 0.04, 0.7, 1.6)
			Props.box(side, wsize + Vector3(0.1, 0.1, 0.0) if horizontal else wsize + Vector3(0.0, 0.1, 0.1), Color("#F7F4EC"), wpos)
			Props.box(side, wsize + (Vector3(0, 0, 0.01) if horizontal else Vector3(0.01, 0, 0)), Color("#9FC6DE"), wpos)
	# Kapılar
	for c: Vector2i in cells:
		var door: Dictionary = doors.get("%d,%d,%s" % [c.x, c.y, d], {})
		if door.is_empty():
			continue
		var t := float(c.x if horizontal else c.y) + 0.5
		var base := Vector3(t, 0, fixed + nrm.y * outward) if horizontal else Vector3(fixed + nrm.x * outward, 0, t)
		_door_cell(side, base, horizontal, door)
	# Rampa grupları için tabela (iki hücrelik kapının ortasına bir kez)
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
		var spos := Vector3(t, WALL_H - 0.45, fixed + inner.y) if horizontal else Vector3(fixed + inner.x, WALL_H - 0.45, t)
		var plate_len := float(span.size()) * 0.9
		var psize := Vector3(plate_len, 0.5, 0.06) if horizontal else Vector3(0.06, 0.5, plate_len)
		Props.box(side, psize, door["color"], spos)
		var l := Props.label(str(door["title"]).replace("i", "İ").to_upper(), 40, false)
		l.outline_size = 0
		l.modulate = Color.WHITE
		l.position = spos + Vector3(-nrm.x * 0.04, 0, -nrm.y * 0.04)
		# Yazı içeriden okunur: +z yönü içeri baksın
		l.rotation.y = atan2(-nrm.x, -nrm.y)
		side.add_child(l)
		labels.append(l)
	# KARGOLA tabelası: kuzey duvarının en uzun parçasına, içe bakar
	if d == "N" and first.y == 0 and not segs.is_empty():
		var best := segs[0]
		for s in segs:
			if s.y - s.x > best.y - best.x:
				best = s
		var mid := (best.x + best.y) * 0.5
		Props.box(side, Vector3(3.6, 0.9, 0.08), Color("#22252A"), Vector3(mid, 2.15, fixed + 0.06))
		Props.box(side, Vector3(3.6, 0.08, 0.09), Props.HAZARD, Vector3(mid, 1.66, fixed + 0.06))
		var l := Props.label("KARGOLA", 110, false)
		l.outline_size = 0
		l.modulate = Props.HAZARD
		l.position = Vector3(mid, 2.15, fixed + 0.11)
		side.add_child(l)
		labels.append(l)
	side.set_meta("labels", labels)
	_sides.append({"node": side, "normal": nrm})


## Tek hücrelik kapı: ikaz çizgili kasa, yarı açık sarmal kepenk.
func _door_cell(side: Node3D, base: Vector3, horizontal: bool, door: Dictionary) -> void:
	var h := 2.4
	var frame := Vector3(0.12, h, WALL_T + 0.06) if horizontal else Vector3(WALL_T + 0.06, h, 0.12)
	for s in [-0.5, 0.5]:
		var p := base + (Vector3(s, h * 0.5, 0) if horizontal else Vector3(0, h * 0.5, s))
		Props.box(side, frame, Props.HAZARD, p)
		for k in 4:
			var stripe := Vector3(0.13, 0.12, WALL_T + 0.07) if horizontal else Vector3(WALL_T + 0.07, 0.12, 0.13)
			Props.box(side, stripe, Props.HAZARD_DARK, p + Vector3(0, -h * 0.5 + 0.2 + k * 0.6, 0))
	# Üst duvar
	var lintel := Vector3(1.0 + WALL_T, WALL_H - h, WALL_T) if horizontal else Vector3(WALL_T, WALL_H - h, 1.0 + WALL_T)
	Props.box(side, lintel, WALL_COLOR, base + Vector3(0, h + (WALL_H - h) * 0.5, 0))
	Props.box(side, lintel + Vector3(0.03, -lintel.y + 0.14, 0.03), WALL_TRIM, base + Vector3(0, WALL_H - 0.07, 0))
	# Kepenk (üstte toplanmış)
	var shutter := Vector3(0.98, 0.7, 0.05) if horizontal else Vector3(0.05, 0.7, 0.98)
	Props.box(side, shutter, Color("#A7ADB5"), base + Vector3(0, h - 0.35, 0))
	for k in 4:
		var rib := Vector3(0.98, 0.02, 0.07) if horizontal else Vector3(0.07, 0.02, 0.98)
		Props.box(side, rib, Color("#8C929B"), base + Vector3(0, h - 0.65 + k * 0.17, 0))

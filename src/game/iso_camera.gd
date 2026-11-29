## Eğik perspektif depo kamerası, yalnızca fare ve dokunmatikle kontrol edilir.
## Fare: sol sürükle = kaydır · sağ sürükle = döndür (bırakılan açıda kalır) ·
## orta sürükle = kaydır · tekerlek = yakınlaştır.
## Dokunmatik: tek parmak sürükle = kaydır · iki parmak = yakınlaştır.
## Kısa tıklama/dokunma oyuna bırakılır; sürüklemenin sonunu oyun consume_drag() ile ayırt eder.
class_name IsoCamera
extends Node3D

const PITCH_DEG := -42.0
const FOV_DEG := 36.0
const DRAG_THRESHOLD_PX := 8.0
const ROTATE_DEG_PER_PX := 0.35

@export var zoom_min := 6.0
@export var zoom_max := 32.0
@export var bounds := Rect2(0, 0, 24, 20)

var yaw_deg := 315.0
## Pivot noktasında görünen dikey dünya genişliği (eski ortografik "size" karşılığı).
var view_size := 16.0
var camera: Camera3D
var _pan_button := MOUSE_BUTTON_NONE   # kaydırma için basılı tutulan tuş
var _rotating := false
var _press_travel := 0.0
var _touches: Dictionary[int, Vector2] = {}
var _touch_travel := 0.0
var _pinch_start := 0.0
var _zoom_start := 0.0
var _dragged := false  # son tıklama/dokunma bir sürüklemenin sonu mu


func _ready() -> void:
	var arm := Node3D.new()
	arm.name = "Arm"
	arm.rotation_degrees = Vector3(PITCH_DEG, 0, 0)
	add_child(arm)
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = FOV_DEG
	camera.near = 0.3
	camera.far = 260.0
	arm.add_child(camera)
	_apply_view()
	camera.make_current()
	rotation_degrees.y = yaw_deg


## Oyun sol tık bırakmasını işlemeden önce sorar: bu bir sürüklemenin sonu muydu?
func consume_drag() -> bool:
	var d := _dragged
	_dragged = false
	return d


func zoom_by(factor: float) -> void:
	set_view_size(view_size * factor)


func set_view_size(v: float) -> void:
	view_size = clampf(v, zoom_min, zoom_max)
	_apply_view()


func _apply_view() -> void:
	if camera != null:
		camera.position = Vector3(0, 0, view_size * 0.5 / tan(deg_to_rad(FOV_DEG * 0.5)))


## Yakın plan (paketleme masası): konum, yakınlık, dönüş ve eğim yumuşakça hedefe gider.
## unfocus() kullanıcının bıraktığı konum, yakınlık ve açıya döner. Odaktayken fare kamerayı oynatmaz.
var focused := false
var _saved_pos := Vector3.ZERO
var _saved_size := 16.0
var _saved_yaw := 315.0
var _tween: Tween


## yaw < 0: açı değişmez. pitch: kameranın eğimi (derece, negatif aşağı bakar).
func focus(target: Vector3, size_v: float, dur := 0.6, yaw := -1.0, pitch := PITCH_DEG) -> void:
	if not focused:
		_saved_pos = position
		_saved_size = view_size
		_saved_yaw = yaw_deg
	focused = true
	var y := yaw if yaw >= 0.0 else yaw_deg
	# Alt panel ekranın alt kısmını kapattığı için hedef ekranın üst yarısında kalsın.
	var fwd := Vector3(-sin(deg_to_rad(y)), 0, -cos(deg_to_rad(y)))
	var pivot := target - fwd * size_v * 0.22 / sin(deg_to_rad(-pitch))
	pivot.y = target.y
	_animate(pivot, size_v, dur, y, pitch)


func unfocus(dur := 0.5) -> void:
	if not focused:
		return
	focused = false
	_animate(_saved_pos, _saved_size, dur, _saved_yaw, PITCH_DEG)


func _animate(pos: Vector3, size_v: float, dur: float, yaw := -1.0, pitch := PITCH_DEG) -> void:
	if _tween != null:
		_tween.kill()
	var arm: Node3D = get_node_or_null("Arm")
	var y0 := yaw_deg
	var y1 := yaw if yaw >= 0.0 else yaw_deg
	var p0 := arm.rotation_degrees.x if arm != null else PITCH_DEG
	if not is_inside_tree() or dur <= 0.0:
		position = pos
		view_size = size_v
		yaw_deg = y1
		rotation_degrees.y = y1
		if arm != null:
			arm.rotation_degrees.x = pitch
		_apply_view()
		return
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(self, "position", pos, dur)
	_tween.tween_method(func(v: float) -> void:
		view_size = v
		_apply_view(), view_size, size_v, dur)
	_tween.tween_method(func(t: float) -> void:
		yaw_deg = fposmod(rad_to_deg(lerp_angle(deg_to_rad(y0), deg_to_rad(y1), t)), 360.0)
		rotation_degrees.y = yaw_deg
		if arm != null:
			arm.rotation_degrees.x = lerpf(p0, pitch, t), 0.0, 1.0, dur)


## Ekran pikselini zemindeki dünya kaymasına çevirir (zemini tutup sürükleme hissi).
func pan_pixels(rel: Vector2) -> void:
	var vp_h := float(get_viewport().get_visible_rect().size.y)
	var per_px := view_size / vp_h
	var right := global_basis.x
	var fwd := -global_basis.z
	right.y = 0
	fwd.y = 0
	# Eğik bakışta dikey ekran hareketi zeminde yaklaşık 1/sin(eğim) kadar uzar.
	var v_scale := 1.0 / sin(deg_to_rad(-PITCH_DEG))
	position += -right.normalized() * rel.x * per_px + fwd.normalized() * rel.y * per_px * v_scale
	position.x = clampf(position.x, bounds.position.x, bounds.end.x)
	position.z = clampf(position.z, bounds.position.y, bounds.end.y)


func _rotate_by(deg: float) -> void:
	yaw_deg = fposmod(yaw_deg + deg, 360.0)
	rotation_degrees.y = yaw_deg


func _unhandled_input(event: InputEvent) -> void:
	if focused:
		return
	# Dokunmatikten türetilen fare olayları ayrıca dokunma olarak işleniyor; çift saymayalım.
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				if mb.pressed: zoom_by(0.9)
			MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed: zoom_by(1.0 / 0.9)
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE:
				if mb.pressed:
					_pan_button = mb.button_index
					_press_travel = 0.0
					_dragged = false
				elif mb.button_index == _pan_button:
					_pan_button = MOUSE_BUTTON_NONE
			MOUSE_BUTTON_RIGHT:
				if mb.pressed:
					_rotating = true
					_press_travel = 0.0
					_dragged = false
				else:
					_rotating = false
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _rotating:
			_rotate_by(-mm.relative.x * ROTATE_DEG_PER_PX)
			_press_travel += mm.relative.length()
			if _press_travel > DRAG_THRESHOLD_PX:
				_dragged = true   # sağ sürükleme döndürmedir, rafa geri bırakma tıklaması sayılmaz
		elif _pan_button != MOUSE_BUTTON_NONE:
			_press_travel += mm.relative.length()
			# Sol tuşta küçük titremeler tıklama sayılsın; eşik aşılınca kaydırma başlar.
			if _pan_button == MOUSE_BUTTON_MIDDLE or _press_travel > DRAG_THRESHOLD_PX:
				_dragged = true
				pan_pixels(mm.relative)
	elif event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			_touches[t.index] = t.position
			if _touches.size() == 1:
				_touch_travel = 0.0
				_dragged = false
			elif _touches.size() == 2:
				_pinch_start = _pinch_distance()
				_zoom_start = view_size
				_dragged = true
		else:
			_touches.erase(t.index)
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		_touches[d.index] = d.position
		if _touches.size() == 1:
			_touch_travel += d.relative.length()
			if _touch_travel > DRAG_THRESHOLD_PX:
				_dragged = true
				pan_pixels(d.relative)
		elif _touches.size() == 2 and _pinch_start > 0.0:
			set_view_size(_zoom_start * _pinch_start / maxf(_pinch_distance(), 1.0))


func _pinch_distance() -> float:
	var pts := _touches.values()
	return (pts[0] as Vector2).distance_to(pts[1])


## Ekran noktasından zemin düzlemine (y=0) ışın; isabet yoksa null.
func ground_point(screen_pos: Vector2) -> Variant:
	var from := camera.project_ray_origin(screen_pos)
	var dir := camera.project_ray_normal(screen_pos)
	return Plane(Vector3.UP, 0.0).intersects_ray(from, dir)

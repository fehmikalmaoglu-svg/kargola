## İzometrik ortografik kamera, yalnızca fare ve dokunmatikle kontrol edilir.
## Fare: sol sürükle = kaydır · sağ sürükle = döndür (bırakınca izometrik açıya oturur) ·
## orta sürükle = kaydır · tekerlek = yakınlaştır.
## Dokunmatik: tek parmak sürükle = kaydır · iki parmak = yakınlaştır.
## Kısa tıklama/dokunma oyuna bırakılır; sürüklemenin sonunu oyun consume_drag() ile ayırt eder.
class_name IsoCamera
extends Node3D

const PITCH_DEG := -35.264        # gerçek izometrik açı
const DRAG_THRESHOLD_PX := 8.0
const ROTATE_DEG_PER_PX := 0.35

@export var zoom_min := 6.0
@export var zoom_max := 32.0
@export var bounds := Rect2(0, 0, 24, 20)

var yaw_deg := 45.0
var camera: Camera3D
var _pan_button := MOUSE_BUTTON_NONE   # kaydırma için basılı tutulan tuş
var _rotating := false
var _press_travel := 0.0
var _touches: Dictionary[int, Vector2] = {}
var _touch_travel := 0.0
var _pinch_start := 0.0
var _zoom_start := 0.0
var _dragged := false  # son tıklama/dokunma bir sürüklemenin sonu mu
var _snap_tween: Tween


func _ready() -> void:
	var arm := Node3D.new()
	arm.name = "Arm"
	arm.rotation_degrees = Vector3(PITCH_DEG, 0, 0)
	add_child(arm)
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 16.0
	camera.near = 0.1
	camera.far = 200.0
	camera.position = Vector3(0, 0, 50)
	arm.add_child(camera)
	camera.make_current()
	rotation_degrees.y = yaw_deg


## Oyun sol tık bırakmasını işlemeden önce sorar: bu bir sürüklemenin sonu muydu?
func consume_drag() -> bool:
	var d := _dragged
	_dragged = false
	return d


func zoom_by(factor: float) -> void:
	camera.size = clampf(camera.size * factor, zoom_min, zoom_max)


## Ekran pikselini zemindeki dünya kaymasına çevirir (zemini tutup sürükleme hissi).
func pan_pixels(rel: Vector2) -> void:
	var vp_h := float(get_viewport().get_visible_rect().size.y)
	var per_px := camera.size / vp_h
	var right := global_basis.x
	var fwd := -global_basis.z
	right.y = 0
	fwd.y = 0
	# Ortografik izdüşümde dikey ekran hareketi zeminde 1/sin(eğim) kadar uzar.
	var v_scale := 1.0 / sin(deg_to_rad(-PITCH_DEG))
	position += -right.normalized() * rel.x * per_px + fwd.normalized() * rel.y * per_px * v_scale
	position.x = clampf(position.x, bounds.position.x, bounds.end.x)
	position.z = clampf(position.z, bounds.position.y, bounds.end.y)


func _rotate_by(deg: float) -> void:
	if _snap_tween and _snap_tween.is_valid():
		_snap_tween.kill()
	yaw_deg += deg
	rotation_degrees.y = yaw_deg


## Bırakınca en yakın izometrik açıya (45° + 90°k) yumuşakça oturur.
func _snap_rotation() -> void:
	var target := roundf((yaw_deg - 45.0) / 90.0) * 90.0 + 45.0
	yaw_deg = target
	_snap_tween = create_tween()
	_snap_tween.tween_property(self, "rotation_degrees:y", target, 0.2) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _unhandled_input(event: InputEvent) -> void:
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
				elif _rotating:
					_rotating = false
					_snap_rotation()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _rotating:
			_rotate_by(-mm.relative.x * ROTATE_DEG_PER_PX)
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
				_zoom_start = camera.size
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
			camera.size = clampf(_zoom_start * _pinch_start / maxf(_pinch_distance(), 1.0), zoom_min, zoom_max)


func _pinch_distance() -> float:
	var pts := _touches.values()
	return (pts[0] as Vector2).distance_to(pts[1])


## Ekran noktasından zemin düzlemine (y=0) ışın; isabet yoksa null.
func ground_point(screen_pos: Vector2) -> Variant:
	var from := camera.project_ray_origin(screen_pos)
	var dir := camera.project_ray_normal(screen_pos)
	return Plane(Vector3.UP, 0.0).intersects_ray(from, dir)

## İzometrik ortografik kamera.
## Q/E: 90° döndürme · WASD/oklar, sağ/orta tuşla sürükleme ya da tek parmak: kaydırma ·
## tekerlek ya da iki parmak: yakınlaştırma.
class_name IsoCamera
extends Node3D

const PITCH_DEG := -35.264   # gerçek izometrik açı
const DRAG_THRESHOLD_PX := 8.0

@export var zoom_min := 6.0
@export var zoom_max := 32.0
@export var pan_speed := 1.2   # ekran yüksekliği / saniye
@export var bounds := Rect2(0, 0, 24, 20)

var yaw_deg := 45.0
var camera: Camera3D
var _drag_button := false
var _touches: Dictionary[int, Vector2] = {}
var _touch_travel := 0.0
var _pinch_start := 0.0
var _zoom_start := 0.0
var _dragged := false  # son dokunuş/tıklama bir sürükleme miydi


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


## Oyun tıklamayı işlemeden önce sorar: bu bırakma bir sürüklemenin sonu muydu?
func consume_drag() -> bool:
	var d := _dragged
	_dragged = false
	return d


func rotate_step(dir: int) -> void:
	yaw_deg += 90.0 * dir
	create_tween().tween_property(self, "rotation_degrees:y", yaw_deg, 0.25) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func zoom_by(factor: float) -> void:
	camera.size = clampf(camera.size * factor, zoom_min, zoom_max)


## Ekran pikselini zemindeki dünya kaymasına çevirir.
func pan_pixels(rel: Vector2) -> void:
	var vp_h := float(get_viewport().get_visible_rect().size.y)
	var per_px := camera.size / vp_h
	var right := global_basis.x
	var fwd := -global_basis.z
	right.y = 0
	fwd.y = 0
	# Ortografik izdüşümde dikey ekran hareketi zeminde 1/sin(eğim) kadar uzar.
	var v_scale := 1.0 / sin(deg_to_rad(-PITCH_DEG))
	_move(-right.normalized() * rel.x * per_px + fwd.normalized() * rel.y * per_px * v_scale)


func _move(delta: Vector3) -> void:
	position += delta
	position.x = clampf(position.x, bounds.position.x, bounds.end.x)
	position.z = clampf(position.z, bounds.position.y, bounds.end.y)


func _process(delta: float) -> void:
	var dir := Vector2(
		Input.get_axis(&"cam_left", &"cam_right"),
		Input.get_axis(&"cam_up", &"cam_down"))
	if dir != Vector2.ZERO:
		var px := float(get_viewport().get_visible_rect().size.y) * pan_speed * delta
		pan_pixels(-dir * px)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"cam_rotate_left"):
		rotate_step(-1)
	elif event.is_action_pressed(&"cam_rotate_right"):
		rotate_step(1)

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				if mb.pressed: zoom_by(0.9)
			MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed: zoom_by(1.0 / 0.9)
			MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE:
				_drag_button = mb.pressed
	elif event is InputEventMouseMotion and _drag_button:
		pan_pixels((event as InputEventMouseMotion).relative)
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

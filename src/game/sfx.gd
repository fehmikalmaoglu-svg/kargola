## Ses efektleri, ortam sesi ve arka plan müziği. Sesler assets/sounds/ içinde (kodla sentezlendi).
## "SFX", "Ambience" ve "Music" veri yolları Master'a bağlanır; düzeyler user://settings.cfg [audio].
## Arayüzdeki her düğme basıldığında kendiliğinden tık sesi çıkarır.
class_name Sfx
extends Node

const NAMES := ["click", "pick", "box", "tape", "print", "send", "cash", "order", "levelup", "error",
	"truck_beep", "truck_engine", "door"]
const POOL := 10

static var master := 0.8
static var sfx := 0.8
static var ambience := 0.35
static var music := 0.45
static var _inst: Sfx

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _amb: AudioStreamPlayer
var _music: AudioStreamPlayer
var _next := 0


static func load_cfg() -> void:
	var cf := ConfigFile.new()
	if cf.load(GraphicsSettings.PATH) == OK:
		master = float(cf.get_value("audio", "master", master))
		sfx = float(cf.get_value("audio", "sfx", sfx))
		ambience = float(cf.get_value("audio", "ambience", ambience))
		music = float(cf.get_value("audio", "music", music))


static func save_cfg() -> void:
	var cf := ConfigFile.new()
	cf.load(GraphicsSettings.PATH)
	cf.set_value("audio", "master", master)
	cf.set_value("audio", "sfx", sfx)
	cf.set_value("audio", "ambience", ambience)
	cf.set_value("audio", "music", music)
	cf.save(GraphicsSettings.PATH)


static func level(key: String) -> float:
	match key:
		"master": return master
		"sfx": return sfx
		"music": return music
		_: return ambience


static func set_level(key: String, v: float) -> void:
	match key:
		"master": master = v
		"sfx": sfx = v
		"music": music = v
		_: ambience = v
	apply_levels()


## Düzeyleri veri yollarına uygular (0..1 → dB).
static func apply_levels() -> void:
	for spec: Array in [["Master", master], ["SFX", sfx], ["Ambience", ambience], ["Music", music]]:
		var i := AudioServer.get_bus_index(str(spec[0]))
		if i >= 0:
			var v: float = spec[1]
			AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))


## Bir efekt çalar (yoksa sessizce geçer). pitch_var: rastgele perde oynaması.
static func play(name: String, volume_db := 0.0, pitch_var := 0.05) -> void:
	if _inst != null:
		_inst._play(name, volume_db, pitch_var)


func _ready() -> void:
	_inst = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus: String in ["SFX", "Ambience", "Music"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, "Master")
	load_cfg()
	apply_levels()
	for n: String in NAMES:
		var path := "res://assets/sounds/%s.wav" % n
		if ResourceLoader.exists(path):
			_streams[n] = load(path)
	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX"
		add_child(p)
		_players.append(p)
	_amb = _looping("ambience", &"Ambience")
	_music = _looping("music", &"Music")
	get_tree().node_added.connect(_on_node_added)


## Döngüde çalan oynatıcı (ortam, müzik). Dosya yoksa null.
func _looping(name: String, bus: StringName) -> AudioStreamPlayer:
	var path := "res://assets/sounds/%s.wav" % name
	if not ResourceLoader.exists(path):
		return null
	var s := (load(path) as AudioStreamWAV).duplicate() as AudioStreamWAV
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = int(s.get_length() * s.mix_rate)
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.bus = bus
	add_child(p)
	p.play()
	return p


func _exit_tree() -> void:
	if _inst == self:
		_inst = null
	for p: AudioStreamPlayer in _players + [_amb, _music]:
		if p != null:
			p.stop()
			p.stream = null
	_streams.clear()
	if get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)


func _play(name: String, volume_db: float, pitch_var: float) -> void:
	if not _streams.has(name):
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[name]
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.play()


func _on_node_added(n: Node) -> void:
	if n is BaseButton and not n.has_meta("silent"):
		(n as BaseButton).pressed.connect(func() -> void: play("click", -4.0, 0.03))

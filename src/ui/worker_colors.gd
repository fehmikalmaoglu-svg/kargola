## Çalışanların sahnedeki ve arayüzdeki ortak renkleri.
class_name WorkerColors
extends RefCounted

const COLORS: Array[Color] = [Color("#3a86c8"), Color("#4caf7a"), Color("#c85a9e"), Color("#d9c23a"),
	Color("#7a5fd0"), Color("#d0743a"), Color("#3ab6b0"), Color("#9e9e9e")]


static func of(worker_id: int) -> Color:
	return COLORS[(worker_id - 1) % COLORS.size()]

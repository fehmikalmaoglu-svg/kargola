## Sürüm bilgisi: project.godot'taki sürüm ve yayın kanalı (Erken Erişim).
class_name BuildInfo
extends RefCounted

const CHANNEL := "Erken Erişim"


static func version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0"))


## "v0.1.0 · Erken Erişim"
static func text() -> String:
	return "v%s · %s" % [version(), CHANNEL]

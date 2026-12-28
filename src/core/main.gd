extends Node
## Точка входа. На этапе M0 только подтверждает, что проект запускается.


func _ready() -> void:
	print("THREE MONKEYS %s: started" % ProjectSettings.get_setting("application/config/version"))
	if "--smoke" in OS.get_cmdline_user_args():
		var voice: bool = ClassDB.class_exists(&"TwovoipOpusEncoder")
		var steam: bool = Engine.has_singleton(&"Steam")
		print("smoke: voice=%s steam=%s" % [voice, steam])
		get_tree().quit(0 if voice and steam else 1)

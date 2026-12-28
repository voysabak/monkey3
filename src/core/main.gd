extends Node
## Точка входа. На этапе M0 только подтверждает, что проект запускается.


func _ready() -> void:
	print("THREE MONKEYS %s: started" % ProjectSettings.get_setting("application/config/version"))
	if "--smoke" in OS.get_cmdline_user_args():
		get_tree().quit(0)

extends Node
## صحنه‌ی آغازین: به منوی اصلی می‌رود.

func _ready() -> void:
	App.goto.call_deferred("menu")

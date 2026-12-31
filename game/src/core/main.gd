extends Node
## Root scene: hands control to the Game autoload.

func _ready() -> void:
	Game.attach(self)
	Game.goto("menu")
	if not Save.data.get("tutorial_seen", false):
		Game.goto("tutorial")

class_name PetDef
extends Resource
## Data-only description of a collectible pet. Add a .tres file under
## res://resources/pets to add a new pet; no gameplay code changes needed.

@export var id: int = 0
@export var display_name: String = ""
@export var element: String = "fire"
@export var role: String = "striker"
@export var rarity: int = 0
@export var personality: String = ""
@export var description: String = ""
@export_group("Look")
@export var body_plan: String = "quad"
@export var ears: String = "none"
@export var horns: String = "none"
@export var tail: String = "none"
@export var back: String = "none"
@export var color_main: Color = Color.WHITE
@export var color_belly: Color = Color.WHITE
@export var color_accent: Color = Color.WHITE
@export var model_scale: float = 1.0
@export var model_seed: int = 0
@export_group("Stats")
@export var hp: int = 1000
@export var attack: int = 100
@export var defense: int = 100
@export var speed: float = 6.0
@export var energy_regen: float = 10.0
@export var move_style: String = "walk"
@export_group("Abilities")
## Keys: basic, special, special_alt, defense, move, ultimate
@export var abilities: Dictionary = {}

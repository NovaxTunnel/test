class_name Fighter
extends RefCounted
## Authoritative state of one combatant.

var id := 0
var pet: PetDef
var team := 0
var level := 1
var stage := 1
var alt_special := false
var pos := Vector2.ZERO
var vel := Vector2.ZERO
var facing := Vector2(0, 1)
var radius := 0.55
var hp := 1000.0
var max_hp := 1000.0
var atk := 100.0
var dfn := 100.0
var speed := 6.0
var energy := 100.0
var ult := 0.0
var shield := 0.0
var shield_t := 0.0
var cds := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var status := {}
var alive := true
var is_summon := false
var is_boss := false
var is_dummy := false
var ttl := 0.0
var dash_t := 0.0
var dash_vel := Vector2.ZERO
var dash_power := 0.0
var dash_hit := []
var leap_power := 0.0
var leap_radius := 0.0
var invuln := 0.0
var input := {"mv": Vector2.ZERO, "btn": 0, "aim": Vector2.ZERO, "target": -1}
var hits_taken := 0
var damage_done := 0.0
var ults_used := 0

func setup(p: PetDef, lvl: int, evo: int, alt := false) -> void:
	pet = p
	level = lvl
	stage = evo
	alt_special = alt
	var mult := (1.0 + 0.025 * (lvl - 1)) * (1.0 + 0.05 * (evo - 1))
	max_hp = p.hp * mult * 1.6
	hp = max_hp
	atk = p.attack * mult
	dfn = p.defense * mult
	speed = p.speed

func ability(slot: int) -> Dictionary:
	match slot:
		0: return pet.abilities["basic"]
		1: return pet.abilities["special_alt" if alt_special else "special"]
		2: return pet.abilities["defense"]
		3: return pet.abilities["move"]
		4: return pet.abilities["ultimate"]
	return {"kind": "dodge", "cd": 2.6, "cost": 0.0, "name": "جاخالی"}

func has(s: String) -> bool:
	return status.get(s, 0.0) > 0.0

func stunned() -> bool:
	return has("freeze") or has("shock")

func move_speed() -> float:
	var s := speed
	if has("slow"):
		s *= 0.62
	if has("wet"):
		s *= 0.9
	if has("haste"):
		s *= 1.45
	if stunned() or has("root"):
		s = 0.0
	return s

func accel() -> float:
	return {"fly": 30.0, "float": 18.0, "slither": 38.0, "hop": 48.0, "heavy": 24.0, "walk": 52.0, "run": 44.0}.get(pet.move_style, 40.0)

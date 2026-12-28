class_name Player
extends CharacterBody3D
## Third-person on-foot controller (camera relative, analog walk/run).

const WALK := 2.0
const RUN := 5.6

var model: Character
var input := Vector2.ZERO
var sprint := false
var camera_yaw := 0.0
var yaw := 0.0
var enabled := true
var _step := 0.0

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 4 | 8
	var cs := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.32
	shape.height = 1.75
	cs.shape = shape
	cs.position.y = 0.9
	add_child(cs)
	model = Character.create("m1")
	add_child(model)

func set_active(on: bool) -> void:
	visible = on
	enabled = on
	collision_layer = 2 if on else 0
	collision_mask = (1 | 4 | 8) if on else 0

func _physics_process(delta: float) -> void:
	if not visible:
		return
	var move := input if enabled else Vector2.ZERO
	var amount := minf(move.length(), 1.0)
	var target := Vector3.ZERO
	if amount > 0.12:
		var run := sprint or amount > 0.92
		var speed := RUN if run else WALK * clampf(amount / 0.7, 0.55, 1.2)
		# Screen up = away from the camera.
		var dir := Basis(Vector3.UP, camera_yaw) * Vector3(move.x, 0, move.y).normalized()
		target = dir * speed
		yaw = lerp_angle(yaw, atan2(dir.x, dir.z), 1.0 - exp(-12.0 * delta))
	velocity = velocity.move_toward(target, 18.0 * delta)
	var before := global_position
	move_and_slide()
	global_position.y = 0.0
	model.rotation.y = yaw
	model.position.y = City.ground_height(global_position)
	var v := Vector2(velocity.x, velocity.z).length()
	var travelled := Vector2(global_position.x - before.x, global_position.z - before.z).length()
	G.state.walked = float(G.state.walked) + travelled
	if float(G.state.walked) > 2000.0:
		G.unlock("A_WALK")
	if v > 3.2:
		model.play("run", v / 3.9)
	elif v > 0.25:
		model.play("walk", v / 1.35)
	elif not model.face.talking:
		model.play("idle")
	_step += travelled
	if _step > (1.5 if v > 3.2 else 0.75):
		_step = 0.0
		Audio.play("step", 0.35, randf_range(0.85, 1.15))

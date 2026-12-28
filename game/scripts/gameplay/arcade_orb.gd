class_name ArcadeOrb
extends Node3D
## Whimsical, non-damaging elemental orb. It only creates a visual effect on world/car surfaces.

var direction := Vector3.FORWARD
var speed := 18.0
var lifetime := 2.2
var tint := Color(1.0, 0.25, 0.04)
var radius := 0.16
var _age := 0.0

func setup(dir: Vector3, velocity: float, color: Color, size: float) -> void:
	direction = dir.normalized()
	speed = velocity
	tint = color
	radius = size

func _ready() -> void:
	var mesh := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.emission_enabled = true
	mat.emission = tint
	mat.emission_energy_multiplier = 2.8
	mat.metallic = 0.15
	mat.roughness = 0.18
	sphere.material = mat
	mesh.mesh = sphere
	add_child(mesh)
	var halo := OmniLight3D.new()
	halo.light_color = tint
	halo.light_energy = 0.8
	halo.omni_range = 2.2
	add_child(halo)

func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= lifetime:
		queue_free()
		return
	var next := global_position + direction * speed * delta
	var query := PhysicsRayQueryParameters3D.create(global_position, next, 1 | 4)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		global_position = hit.position
		_splash(hit.position)
		queue_free()
		return
	global_position = next

func _splash(at: Vector3) -> void:
	var flash := OmniLight3D.new()
	flash.light_color = tint
	flash.light_energy = 2.2
	flash.omni_range = 3.8 if radius > 0.2 else 2.4
	get_tree().current_scene.add_child(flash)
	flash.global_position = at
	var tween := create_tween()
	tween.tween_property(flash, "light_energy", 0.0, 0.22)
	tween.tween_callback(flash.queue_free)

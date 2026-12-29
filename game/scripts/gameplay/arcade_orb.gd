class_name ArcadeOrb
extends Node3D
## Whimsical, non-damaging elemental orb. It only creates a visual effect on world/car surfaces.

var direction := Vector3.FORWARD
var speed := 18.0
var lifetime := 2.2
var tint := Color(1.0, 0.25, 0.04)
var radius := 0.16
var _age := 0.0
var game_world: Variant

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
	var trail := GPUParticles3D.new()
	trail.amount = 18 if radius > 0.2 else 10
	trail.lifetime = 0.34 if radius > 0.2 else 0.22
	trail.explosiveness = 0.0
	trail.emitting = true
	var particle_mat := ParticleProcessMaterial.new()
	particle_mat.direction = Vector3(0, 0, 1)
	particle_mat.spread = 32.0
	particle_mat.initial_velocity_min = 0.35 if radius > 0.2 else 0.8
	particle_mat.initial_velocity_max = 1.6 if radius > 0.2 else 2.4
	particle_mat.gravity = Vector3.ZERO
	particle_mat.scale_min = 0.025
	particle_mat.scale_max = 0.07 if radius > 0.2 else 0.045
	particle_mat.color = tint
	trail.process_material = particle_mat
	var particle_mesh := SphereMesh.new()
	particle_mesh.radius = 0.035 if radius > 0.2 else 0.022
	particle_mesh.height = particle_mesh.radius * 2.0
	var particle_surface := StandardMaterial3D.new()
	particle_surface.albedo_color = tint
	particle_surface.emission_enabled = true
	particle_surface.emission = tint
	particle_surface.emission_energy_multiplier = 1.8
	particle_mesh.material = particle_surface
	trail.draw_pass_1 = particle_mesh
	add_child(trail)

func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= lifetime:
		queue_free()
		return
	var next := global_position + direction * speed * delta
	if game_world != null and is_instance_valid(game_world) and game_world.peds != null:
		var hit_kind: String = game_world.peds.hit_pedestrian(next)
		if hit_kind != "miss":
			game_world.on_arcade_orb_hit(hit_kind)
			global_position = next
			_splash(next)
			queue_free()
			return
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

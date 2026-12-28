class_name PlayerCar
extends CharacterBody3D
## Drivable vehicle with a grip-limited bicycle model, fuel, lights and audio.

const HERO_PAINTS := [Color(0.55, 0.01, 0.02), Color(0.01, 0.2, 0.34), Color(0.75, 0.76, 0.78), Color(0.02, 0.02, 0.025), Color(0.85, 0.45, 0.0)]
const WHEELBASE := 2.8

var throttle := 0.0
var brake := 0.0
var steer := 0.0
var handbrake := false
var active := false
var lights_forced := false
var speed := 0.0
var lateral := 0.0
var yaw := 0.0
var _steer_angle := 0.0
var _spin := 0.0
var _roll := 0.0
var _pitch := 0.0
var _last_bump := 0.0
var _suspension_y := 0.0
var visual := Node3D.new()
var model: Node3D
var wheels: Array = []
var head_lights: Array = []
var tail_glow: OmniLight3D
var paint_meshes: Array = []

func _ready() -> void:
	collision_layer = 4
	collision_mask = 1 | 8
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.0, 1.1, 4.5)
	cs.shape = shape
	cs.position = Vector3(0, 0.75, 0.05)
	add_child(cs)
	add_child(visual)
	var initial_paint := posmod(int(G.state.paint), HERO_PAINTS.size())
	model = CarModels.build(0, HERO_PAINTS[initial_paint], true, false)
	visual.add_child(model)
	var wheel_nodes: Array = model.get_meta("wheels")
	for i in wheel_nodes.size():
		var w: MeshInstance3D = wheel_nodes[i]
		wheels.append([w, w.transform.basis, i < 2, w.position])
	set_paint(int(G.state.paint))
	for z in [2.32, -1.99]:
		var plate := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.52, 0.13, 0.02)
		bm.material = Mats.flat("plate", Color(0.92, 0.93, 0.9), 0.4)
		plate.mesh = bm
		plate.position = Vector3(0, 0.45 if z > 0 else 0.62, z)
		visual.add_child(plate)
		ChunkBuilder.label(visual, "%s مهرآوا %s" % [G.fa(12), G.fa(365)], plate.position + Vector3(0, 0, 0.015 * signf(z)), 0.0 if z > 0 else PI, 0.09, Color(0.05, 0.05, 0.1), 30.0).outline_size = 0
	for x in [-0.68, 0.68]:
		var s := SpotLight3D.new()
		s.position = Vector3(x, 0.72, 2.3)
		s.rotation = Vector3(deg_to_rad(-8), PI, 0)
		s.spot_range = 45.0
		s.spot_angle = 34.0
		s.spot_attenuation = 0.6
		s.light_energy = 18.0
		s.light_color = Color(1.0, 0.95, 0.82)
		s.visible = false
		visual.add_child(s)
		head_lights.append(s)
	tail_glow = OmniLight3D.new()
	tail_glow.position = Vector3(0, 0.8, -2.5)
	tail_glow.light_color = Color(1, 0.05, 0.02)
	tail_glow.omni_range = 4.0
	tail_glow.light_energy = 0.0
	visual.add_child(tail_glow)

func configure_vehicle(vehicle_type: int, color: Color) -> void:
	if is_instance_valid(model):
		visual.remove_child(model)
		model.queue_free()
	model = CarModels.build(clampi(vehicle_type, 0, CarModels.TYPES.size() - 1), color, true, false)
	visual.add_child(model)
	wheels.clear()
	for w in model.get_meta("wheels"):
		wheels.append([w, w.transform.basis, wheels.size() < 2, w.position])

func set_paint(i: int) -> void:
	var material := CarModels.paint(HERO_PAINTS[posmod(i, HERO_PAINTS.size())])
	if not is_instance_valid(model):
		return
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var surface_material: Material = mi.mesh.surface_get_material(s)
			if surface_material and surface_material.resource_name == "carpaint":
				mi.set_surface_override_material(s, material)

func forward() -> Vector3:
	return Vector3(sin(yaw), 0, cos(yaw))

func kmh() -> float:
	return absf(speed) * 3.6

func gear() -> int:
	return 1 + int(clampf(absf(speed) / 9.0, 0, 4))

func place(pos: Vector3, new_yaw: float) -> void:
	global_position = pos
	yaw = new_yaw
	rotation.y = yaw
	speed = 0.0
	lateral = 0.0
	velocity = Vector3.ZERO

func _physics_process(delta: float) -> void:
	var t := throttle if active and float(G.state.fuel) > 0.0 else 0.0
	var b := brake if active else 0.0
	var hb := handbrake or not active
	var accel_before := speed
	var top := 52.0
	if t > 0.0:
		if speed < -0.5:
			speed += 16.0 * t * delta
		else:
			speed += t * 10.5 * maxf(0.0, 1.0 - pow(maxf(speed, 0.0) / top, 2.0)) * delta
	if b > 0.0:
		if speed > 0.5:
			speed -= 19.0 * b * delta
		else:
			speed = maxf(speed - 5.0 * b * delta, -11.0)
	var drag := 0.25 + 0.0016 * speed * speed + (7.0 if handbrake else 0.0) + (5.0 if not active else 0.0)
	speed = move_toward(speed, 0.0, drag * delta)
	# Speed sensitive steering with a lateral grip limit (understeer at speed).
	var wet := clampf(G_wet(), 0.0, 1.0)
	var max_angle := lerpf(0.58, 0.12, clampf(absf(speed) / 38.0, 0, 1))
	_steer_angle = move_toward(_steer_angle, -steer * max_angle if active else 0.0, (2.8 - absf(speed) * 0.018) * delta)
	var yaw_rate := speed / WHEELBASE * tan(_steer_angle)
	var limit := (24.0 if handbrake else 14.5) / maxf(absf(speed), 3.0)
	var grip := lerpf(1.0, 0.58, wet)
	yaw_rate = clampf(yaw_rate, -limit * grip, limit * grip)
	yaw += yaw_rate * delta
	lateral -= yaw_rate * speed * delta * (0.48 if hb else 0.075)
	lateral = move_toward(lateral, 0.0, (3.0 if hb else 11.5) * grip * delta + absf(lateral) * delta * 1.65)
	rotation.y = yaw
	var side := Vector3(cos(yaw), 0, -sin(yaw))
	velocity = forward() * speed + side * lateral
	move_and_slide()
	global_position.y = 0.0
	if get_slide_collision_count() > 0:
		var n := get_slide_collision(0).get_normal()
		var impact := absf(velocity.normalized().dot(n)) if velocity.length() > 0.1 else absf(forward().dot(n))
		var now := Time.get_ticks_msec() / 1000.0
		if absf(speed) > 4.0 and impact > 0.3 and now - _last_bump > 0.4:
			_last_bump = now
			Audio.play("bump", clampf(absf(speed) / 25.0, 0.2, 1.0))
		speed *= 1.0 - clampf(impact, 0.0, 1.0) * 0.6
		lateral *= 0.5
	# Four-corner ground sampling gives the body a small spring/damper response.
	var acc := (speed - accel_before) / maxf(delta, 0.001)
	var fwd := forward()
	var side_vec := Vector3(cos(yaw), 0, -sin(yaw))
	var front_h := City.ground_height(global_position + fwd * (WHEELBASE * 0.43))
	var rear_h := City.ground_height(global_position - fwd * (WHEELBASE * 0.43))
	var left_h := City.ground_height(global_position - side_vec * 0.78)
	var right_h := City.ground_height(global_position + side_vec * 0.78)
	var ground_h := (front_h + rear_h + left_h + right_h) * 0.25
	var spring_target := clampf(-acc * 0.0011, -0.045, 0.035)
	_suspension_y = lerpf(_suspension_y, spring_target, 1.0 - exp(-delta * 9.0))
	_roll = lerpf(_roll, clampf(atan2(right_h - left_h, 1.56) + yaw_rate * speed * 0.0018, -0.09, 0.09), delta * 5.5)
	_pitch = lerpf(_pitch, clampf(atan2(rear_h - front_h, WHEELBASE * 0.86) - acc * 0.0013, -0.075, 0.075), delta * 5.5)
	_spin = fposmod(_spin + speed / 0.38 * delta, TAU)
	for w in wheels:
		var basis: Basis = w[1]
		var steer_basis := Basis(Vector3(0, 0, 1), _steer_angle) if w[2] else Basis()
		w[0].transform.basis = steer_basis * Basis(Vector3.RIGHT, _spin) * basis
		var local_wheel: Vector3 = w[3]
		var wheel_world := global_position + Basis(Vector3.UP, yaw) * Vector3(local_wheel.x, 0, local_wheel.z)
		var wheel_ground := City.ground_height(wheel_world)
		w[0].position.y = local_wheel.y + clampf((wheel_ground - ground_h) * 0.45, -0.09, 0.09)
	visual.rotation = Vector3(_pitch, 0, _roll)
	visual.position.y = ground_h + _suspension_y
	if active:
		var use := (0.0004 + absf(t) * 0.0009) * delta * (1.0 if absf(speed) > 0.5 or t > 0 else 0.1)
		if float(G.state.fuel) > 0.0:
			G.state.fuel = maxf(0.0, float(G.state.fuel) - use)
			if float(G.state.fuel) == 0.0:
				G.say("N_NO_FUEL")
		var rpm := fposmod(absf(speed), 9.0) / 9.0 if absf(speed) < 45.0 else 1.0
		Audio.layer("engine", 0.35 + 0.35 * t, 0.7 + rpm * 0.8 + gear() * 0.12)
		if kmh() > 140.0:
			G.unlock("A_SPEED")
	var night := float(Mats.cache.get("night_value", 0.0)) if false else WeatherState.night
	for s in head_lights:
		s.visible = active and (night > 0.35 or lights_forced)
	tail_glow.light_energy = (1.8 if b > 0.0 and active else 0.0) + (0.5 if head_lights[0].visible else 0.0)

func G_wet() -> float:
	return WeatherState.wetness

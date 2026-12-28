class_name CameraRig
extends Camera3D
## Orbit camera with obstacle avoidance, chase mode and cinematic flyover.

var yaw := 0.0
var pitch := -0.18
var target: Node3D
var car_mode := false
var cinematic := false
var focus_override: Variant = null
var _idle := 0.0
var _dist := 4.0
var _pivot := Vector3.ZERO
var _t := 0.0

func _ready() -> void:
	fov = 68.0
	near = 0.15

func look(delta_pixels: Vector2) -> void:
	var s := 0.0045 * float(G.settings.sens)
	yaw -= delta_pixels.x * s
	pitch = clampf(pitch - delta_pixels.y * s * 0.8, -1.1, 0.45)
	_idle = 0.0

func snap() -> void:
	if target:
		_pivot = target.global_position + Vector3(0, 1.55, 0)

func _process(delta: float) -> void:
	_t += delta
	if cinematic:
		var a := _t * 0.035 + 0.55
		var c := Vector3(-30, 12, 40)
		global_position = c + Vector3(sin(a) * 75.0, 18.0 + sin(_t * 0.09) * 5.0, cos(a) * 75.0)
		look_at(c + Vector3(0, 4, 0))
		fov = 62.0
		return
	if target == null:
		return
	_idle += delta
	var want := target.global_position + Vector3(0, 1.55, 0)
	var length := 3.6
	var shoulder := 0.45
	if car_mode:
		var car := target as PlayerCar
		want.y = 1.5
		length = 7.0 + minf(absf(car.speed) * 0.04, 1.6)
		shoulder = 0.0
		if _idle > 1.4 and absf(car.speed) > 2.0:
			var behind: float = car.yaw + PI + (PI if car.speed < -1.0 else 0.0)
			yaw = lerp_angle(yaw, behind, 1.0 - exp(-2.6 * delta))
			pitch = lerpf(pitch, -0.2, 1.0 - exp(-2.0 * delta))
		fov = lerpf(fov, 68.0 + clampf(absf(car.speed) * 0.32, 0.0, 16.0), delta * 4.0)
	else:
		fov = lerpf(fov, 68.0, delta * 4.0)
	_pivot = _pivot.lerp(want, 1.0 - exp(-(30.0 if car_mode else 16.0) * delta))
	if _pivot.distance_to(want) > 6.0:
		_pivot = want
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	var side := basis.x * shoulder
	var from := _pivot + side
	var to := from + basis.z * length
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var free := length
	if hit:
		free = maxf(0.6, from.distance_to(hit.position) - 0.3)
	_dist = free if free < _dist else lerpf(_dist, free, 1.0 - exp(-4.0 * delta))
	var pos := from + basis.z * _dist
	pos.y = maxf(pos.y, 0.3)
	global_position = pos
	global_transform.basis = basis

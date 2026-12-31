class_name PetModel
extends Node3D
## Procedural 3D creature assembled from a PetDef, with procedural animation.
## Faces +Z, stands on y = 0, roughly 1.5 units tall.

const TOON := preload("res://shaders/toon.gdshader")
const OUTLINE := preload("res://shaders/outline.gdshader")

var def: PetDef
var stage := 1
var material: ShaderMaterial
var rig: Node3D
var body: Node3D
var head: Node3D
var tail_pivot: Node3D
var eyes: Array[Node3D] = []
var legs: Array[Node3D] = []
var wings: Array[Node3D] = []
var segments: Array[Node3D] = []
var tentacles: Array[Node3D] = []
var orbit: Node3D
var time := 0.0
var walk_phase := 0.0
var attack_t := 0.0
var cast_t := 0.0
var hit_t := 0.0
var roll_t := 0.0
var dead_t := -1.0
var victory := false
var _freq := 1.0
var _bounce := 1.0
var _blink := 2.0
var _head_base := Vector3.ZERO

var main_c: Color
var belly_c: Color
var acc_c: Color
var dark_c: Color

static func create(pet: PetDef, evolution := 1, cosmetic := {}) -> PetModel:
	var m := PetModel.new()
	m._build(pet, evolution, cosmetic)
	return m

func _build(pet: PetDef, evolution: int, cosmetic: Dictionary) -> void:
	def = pet
	stage = evolution
	var rng := RandomNumberGenerator.new()
	rng.seed = def.model_seed
	_freq = rng.randf_range(0.85, 1.25)
	_bounce = rng.randf_range(0.7, 1.35)
	if def.personality in ["خواب‌آلود", "آرام", "خجالتی"]:
		_freq *= 0.75
	elif def.personality in ["پرانرژی", "بازیگوش", "شیطون"]:
		_freq *= 1.3
	time = rng.randf() * 10.0

	main_c = def.color_main
	belly_c = def.color_belly
	acc_c = def.color_accent
	match int(cosmetic.get("skin", 0)):
		1: # Shiny: hue rotation
			main_c = Color.from_hsv(fposmod(main_c.h + 0.33, 1.0), main_c.s, main_c.v)
			belly_c = Color(1.0, 0.95, 0.9).lerp(main_c, 0.25)
		2: # Night
			main_c = main_c.darkened(0.5)
			belly_c = main_c.lightened(0.2)
			acc_c.a = 0.55
		3: # Golden
			main_c = Color(1.0, 0.75, 0.22)
			belly_c = Color(1.0, 0.93, 0.66)
			acc_c = Color(1.0, 0.97, 0.85, 0.7)
	dark_c = main_c.darkened(0.38)

	material = ShaderMaterial.new()
	material.shader = TOON
	var outline := ShaderMaterial.new()
	outline.shader = OUTLINE
	if int(Save.data.get("settings", {}).get("quality", 1)) > 0:
		material.next_pass = outline # skipped on low quality to halve pet draw cost

	rig = Node3D.new()
	add_child(rig)
	body = _pivot(rig, Vector3.ZERO)
	_build_plan(rng)
	_head_base = head.position
	_build_cosmetics(cosmetic)
	var s: float = def.model_scale * [1.0, 1.0, 1.12, 1.24][clampi(stage, 1, 3)]
	scale = Vector3.ONE * s

func _pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n

func _mesh(parent: Node3D, kit: MeshKit) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = kit.build()
	mi.material_override = material
	parent.add_child(mi)
	return mi

# --- body plans -------------------------------------------------------------

func _build_plan(rng: RandomNumberGenerator) -> void:
	var k := MeshKit.new()
	var fat := rng.randf_range(0.92, 1.1)
	match def.body_plan:
		"quad", "deer":
			var deer := def.body_plan == "deer"
			var h := 0.66 if deer else 0.52
			k.ellipsoid(Vector3(0, h, -0.05), Vector3(0.34 * fat, 0.3, 0.48), main_c, Basis.IDENTITY, 12, 18, belly_c)
			k.ellipsoid(Vector3(0, h + 0.05, 0.22), Vector3(0.28, 0.28, 0.24), main_c, Basis.IDENTITY, 10, 16, belly_c)
			_mesh(body, k)
			head = _pivot(body, Vector3(0, h + (0.42 if deer else 0.3), 0.42))
			_head(Vector3(0.34, 0.31, 0.31) * (0.9 if deer else 1.05), 0.2)
			if deer:
				var n := MeshKit.new()
				n.tube([Vector3(0, -0.4, -0.18), Vector3(0, -0.1, -0.05)], [0.15, 0.13], main_c)
				_mesh(head, n)
			for sx in [-1, 1]:
				for sz in [-1, 1]:
					_leg(Vector3(sx * 0.2, h - 0.14, sz * 0.27), h - 0.14, 0.075 if deer else 0.11)
			_tail(Vector3(0, h + 0.08, -0.5))
			_back(Vector3(0, h + 0.27, -0.08), 0.34)
		"biped", "hopper":
			var hop := def.body_plan == "hopper"
			k.ellipsoid(Vector3(0, 0.5, 0), Vector3(0.34 * fat, 0.38, 0.3), main_c, Basis.IDENTITY, 12, 18, belly_c)
			_mesh(body, k)
			head = _pivot(body, Vector3(0, 1.08, 0.05))
			_head(Vector3(0.42, 0.38, 0.36), 0.22)
			for sx in [-1, 1]:
				var arm := _pivot(body, Vector3(sx * 0.33, 0.66, 0.05))
				var a := MeshKit.new()
				a.tube([Vector3.ZERO, Vector3(sx * 0.1, -0.22, 0.06)], [0.09, 0.075], main_c)
				_mesh(arm, a)
				legs.append(arm)
				_leg(Vector3(sx * (0.24 if hop else 0.17), 0.24, 0.0), 0.24, 0.13 if hop else 0.11, hop)
			_tail(Vector3(0, 0.38, -0.28))
			_back(Vector3(0, 0.68, -0.27), 0.3)
		"dragon":
			k.ellipsoid(Vector3(0, 0.55, -0.02), Vector3(0.36 * fat, 0.4, 0.4), main_c, Basis.IDENTITY, 12, 18, belly_c)
			k.tube([Vector3(0, 0.75, 0.15), Vector3(0, 1.02, 0.28)], [0.19, 0.16], main_c)
			for i in 4:
				k.ellipsoid(Vector3(0, 0.35 + i * 0.13, 0.36 - absf(i - 1.5) * 0.03), Vector3(0.2, 0.065, 0.07), belly_c, Basis.IDENTITY, 6, 12)
			_mesh(body, k)
			head = _pivot(body, Vector3(0, 1.16, 0.36))
			_head(Vector3(0.32, 0.29, 0.31), 0.34)
			for sx in [-1, 1]:
				_leg(Vector3(sx * 0.27, 0.34, 0.05), 0.34, 0.15)
				var arm := MeshKit.new()
				arm.tube([Vector3(sx * 0.28, 0.66, 0.2), Vector3(sx * 0.33, 0.52, 0.4)], [0.08, 0.06], main_c)
				_mesh(body, arm)
			_tail(Vector3(0, 0.4, -0.36), 1.35)
			_back(Vector3(0, 0.84, -0.26), 0.36)
			if def.back != "wings":
				_wings(Vector3(0, 0.82, -0.2), 0.55, false)
		"bird":
			k.ellipsoid(Vector3(0, 0.75, 0), Vector3(0.33 * fat, 0.33, 0.42), main_c, Basis.from_euler(Vector3(-0.35, 0, 0)), 12, 18, belly_c)
			_mesh(body, k)
			head = _pivot(body, Vector3(0, 1.2, 0.27))
			_head(Vector3(0.29, 0.28, 0.27), 0.0)
			var beak := MeshKit.new()
			beak.cone(Vector3(0, -0.05, 0.23), Vector3(0, -0.1, 0.48), 0.11, Color(1.0, 0.66, 0.15))
			_mesh(head, beak)
			for sx in [-1, 1]:
				_leg(Vector3(sx * 0.13, 0.48, 0.02), 0.3, 0.04, false, Color(1.0, 0.62, 0.15))
			_wings(Vector3(0, 0.88, 0.0), 0.75, true)
			_tail(Vector3(0, 0.66, -0.36))
			_back(Vector3(0, 1.0, -0.18), 0.28)
		"serpent":
			var pts := [Vector3(0, 0.62, 0.32), Vector3(0, 0.34, 0.18), Vector3(0, 0.23, -0.1), Vector3(0, 0.22, -0.38), Vector3(0, 0.2, -0.64), Vector3(0, 0.18, -0.88)]
			var rad := [0.2, 0.24, 0.22, 0.19, 0.15, 0.11]
			for i in pts.size() - 1:
				var seg := _pivot(body, pts[i + 1])
				var s := MeshKit.new()
				s.tube([pts[i] - pts[i + 1], Vector3.ZERO], [rad[i], rad[i + 1]], main_c if i % 2 == 0 else main_c.darkened(0.08), 12)
				s.ellipsoid(Vector3(0, -rad[i + 1] * 0.45, 0), Vector3.ONE * rad[i + 1] * 0.75, belly_c, Basis.IDENTITY, 6, 10)
				_mesh(seg, s)
				segments.append(seg)
			head = _pivot(body, Vector3(0, 0.95, 0.42))
			_head(Vector3(0.32, 0.28, 0.32), 0.2)
			var neck := MeshKit.new()
			neck.tube([Vector3(0, -0.34, -0.1), Vector3(0, -0.1, -0.05)], [0.2, 0.17], main_c)
			_mesh(head, neck)
			_tail(Vector3(0, 0.2, -0.9), 0.65)
			_back(Vector3(0, 0.45, -0.12), 0.26)
		"blob":
			k.ellipsoid(Vector3(0, 0.55, 0), Vector3(0.52 * fat, 0.48, 0.48), main_c, Basis.IDENTITY, 16, 22, belly_c)
			k.ellipsoid(Vector3(0, 0.16, 0), Vector3(0.56, 0.16, 0.52), main_c, Basis.IDENTITY, 8, 20)
			_mesh(body, k)
			head = _pivot(body, Vector3(0, 0.66, 0.1))
			_face(Vector3(0.45, 0.4, 0.38), 0.0)
			_features(Vector3(0.45, 0.4, 0.4))
			_tail(Vector3(0, 0.4, -0.45))
			_back(Vector3(0, 0.82, -0.28), 0.4)
		"turtle":
			k.ellipsoid(Vector3(0, 0.38, 0), Vector3(0.42, 0.24, 0.5), belly_c, Basis.IDENTITY, 10, 18)
			k.ellipsoid(Vector3(0, 0.52, -0.05), Vector3(0.52 * fat, 0.38, 0.54), dark_c, Basis.IDENTITY, 12, 20)
			for i in 6:
				var a := TAU * i / 6
				k.ellipsoid(Vector3(cos(a) * 0.31, 0.78, sin(a) * 0.33 - 0.05), Vector3(0.14, 0.075, 0.14), main_c.lightened(0.1), Basis.IDENTITY, 6, 8)
			k.ellipsoid(Vector3(0, 0.9, -0.05), Vector3(0.17, 0.08, 0.17), acc_c, Basis.IDENTITY, 6, 8)
			_mesh(body, k)
			head = _pivot(body, Vector3(0, 0.66, 0.6))
			_head(Vector3(0.28, 0.27, 0.27), 0.0)
			for sx in [-1, 1]:
				for sz in [-1, 1]:
					_leg(Vector3(sx * 0.35, 0.3, sz * 0.3), 0.3, 0.14)
			_tail(Vector3(0, 0.36, -0.56), 0.8)
			if def.back != "shell":
				_back(Vector3(0, 0.88, -0.1), 0.36)
		"golem":
			k.ellipsoid(Vector3(0, 0.72, 0), Vector3(0.45 * fat, 0.4, 0.32), main_c, Basis.IDENTITY, 7, 9)
			k.ellipsoid(Vector3(0, 0.38, 0), Vector3(0.27, 0.2, 0.23), dark_c, Basis.IDENTITY, 6, 8)
			k.crystal(Vector3(0, 0.66, 0.26), Vector3(0, 0.66, 0.44), 0.11, Color(acc_c, 0.35), 6)
			_mesh(body, k)
			head = _pivot(body, Vector3(0, 1.22, 0.08))
			_head(Vector3(0.27, 0.24, 0.25), 0.0)
			for sx in [-1, 1]:
				var arm := _pivot(body, Vector3(sx * 0.5, 0.94, 0))
				var a := MeshKit.new()
				a.ellipsoid(Vector3(sx * 0.04, 0, 0), Vector3(0.21, 0.19, 0.2), dark_c, Basis.IDENTITY, 6, 8)
				a.tube([Vector3(sx * 0.07, -0.05, 0), Vector3(sx * 0.14, -0.4, 0.05)], [0.1, 0.11], main_c, 7)
				a.ellipsoid(Vector3(sx * 0.16, -0.52, 0.07), Vector3(0.18, 0.18, 0.18), main_c, Basis.IDENTITY, 6, 8)
				_mesh(arm, a)
				legs.append(arm)
				_leg(Vector3(sx * 0.2, 0.3, 0), 0.3, 0.14)
			_tail(Vector3(0, 0.38, -0.25))
			_back(Vector3(0, 0.95, -0.25), 0.4)
		"insect":
			k.ellipsoid(Vector3(0, 0.66, -0.3), Vector3(0.28 * fat, 0.27, 0.38), main_c, Basis.from_euler(Vector3(0.25, 0, 0)), 12, 18)
			for i in 2:
				k.ellipsoid(Vector3(0, 0.66 - i * 0.03, -0.25 - i * 0.2), Vector3(0.29 - i * 0.04, 0.28 - i * 0.04, 0.055), dark_c, Basis.from_euler(Vector3(0.25, 0, 0)), 8, 16)
			k.ellipsoid(Vector3(0, 0.75, 0.08), Vector3(0.21, 0.2, 0.2), dark_c)
			_mesh(body, k)
			head = _pivot(body, Vector3(0, 0.93, 0.34))
			_head(Vector3(0.31, 0.29, 0.27), 0.0)
			var an := MeshKit.new()
			for sx in [-1, 1]:
				an.tube([Vector3(sx * 0.1, 0.22, 0.05), Vector3(sx * 0.18, 0.46, 0.1), Vector3(sx * 0.28, 0.52, 0.2)], [0.022, 0.018, 0.016], dark_c, 6)
				an.ellipsoid(Vector3(sx * 0.28, 0.52, 0.2), Vector3.ONE * 0.05, Color(acc_c, 0.3))
			_mesh(head, an)
			for sx in [-1, 1]:
				for i in 3:
					var leg := _pivot(body, Vector3(sx * 0.16, 0.6, 0.12 - i * 0.2))
					var l := MeshKit.new()
					l.tube([Vector3.ZERO, Vector3(sx * 0.18, -0.08, 0), Vector3(sx * 0.25, -0.32, 0.04)], [0.035, 0.03, 0.025], dark_c, 6)
					_mesh(leg, l)
					legs.append(leg)
			_wings(Vector3(0, 0.9, -0.05), 0.65, false)
			_tail(Vector3(0, 0.58, -0.66), 0.55)
			if def.back != "wings":
				_back(Vector3(0, 0.9, -0.3), 0.26)
		"fish":
			k.ellipsoid(Vector3(0, 0.82, 0), Vector3(0.34 * fat, 0.42, 0.55), main_c, Basis.IDENTITY, 14, 20, belly_c)
			for sx in [-1, 1]:
				k.fan([Vector3(sx * 0.3, 0.72, 0.05), Vector3(sx * 0.68, 0.64, -0.05), Vector3(sx * 0.6, 0.5, -0.26), Vector3(sx * 0.3, 0.62, -0.14)], acc_c)
			_mesh(body, k)
			head = _pivot(body, Vector3(0, 0.9, 0.22))
			_face(Vector3(0.33, 0.32, 0.31), 0.0)
			_features(Vector3(0.3, 0.33, 0.28))
			_tail(Vector3(0, 0.82, -0.52))
			_back(Vector3(0, 1.2, -0.08), 0.3)
		"spider":
			k.ellipsoid(Vector3(0, 0.55, -0.28), Vector3(0.38 * fat, 0.33, 0.42), main_c)
			k.ellipsoid(Vector3(0, 0.45, 0.18), Vector3(0.27, 0.22, 0.27), dark_c)
			_mesh(body, k)
			head = _pivot(body, Vector3(0, 0.6, 0.45))
			_head(Vector3(0.28, 0.25, 0.23), 0.0)
			for sx in [-1, 1]:
				for i in 4:
					var leg := _pivot(body, Vector3(sx * 0.2, 0.46, 0.27 - i * 0.16))
					var l := MeshKit.new()
					var z := (1.5 - i) * 0.14
					l.tube([Vector3.ZERO, Vector3(sx * 0.3, 0.2, z), Vector3(sx * 0.5, -0.43, z * 1.7)], [0.06, 0.048, 0.022], dark_c, 6, main_c)
					_mesh(leg, l)
					legs.append(leg)
			_tail(Vector3(0, 0.66, -0.64), 0.7)
			_back(Vector3(0, 0.86, -0.3), 0.3)
		"jelly":
			k.ellipsoid(Vector3(0, 0.98, 0), Vector3(0.5 * fat, 0.42, 0.5), main_c, Basis.IDENTITY, 14, 22, belly_c)
			for i in 10:
				var a := TAU * i / 10
				k.ellipsoid(Vector3(cos(a) * 0.4, 0.74, sin(a) * 0.4), Vector3(0.11, 0.09, 0.11), acc_c, Basis.IDENTITY, 6, 8)
			_mesh(body, k)
			head = _pivot(body, Vector3(0, 0.98, 0.14))
			_face(Vector3(0.42, 0.37, 0.38), 0.0)
			_features(Vector3(0.42, 0.4, 0.4))
			for i in 7:
				var a := TAU * i / 7
				var t := _pivot(body, Vector3(cos(a) * 0.25, 0.72, sin(a) * 0.25 - 0.04))
				var m := MeshKit.new()
				m.tube([Vector3.ZERO, Vector3(cos(a) * 0.1, -0.24, sin(a) * 0.1), Vector3(cos(a) * 0.04, -0.48, sin(a) * 0.04)], [0.065, 0.045, 0.02], main_c, 6, Color(acc_c, 0.6))
				_mesh(t, m)
				tentacles.append(t)
			_back(Vector3(0, 1.3, -0.2), 0.3)
	_evolution_extras()

func _head(r: Vector3, muzzle: float) -> void:
	var k := MeshKit.new()
	k.ellipsoid(Vector3.ZERO, r, main_c, Basis.IDENTITY, 14, 20)
	if muzzle > 0.0:
		k.ellipsoid(Vector3(0, -r.y * 0.32, r.z * 0.75), Vector3(r.x * 0.55, r.y * 0.4, r.z * (0.35 + muzzle)), belly_c, Basis.IDENTITY, 8, 14)
		k.ellipsoid(Vector3(0, -r.y * 0.14, r.z * (1.1 + muzzle)), Vector3(0.05, 0.035, 0.03), Color(0.12, 0.07, 0.12), Basis.IDENTITY, 6, 8)
	_mesh(head, k)
	_face(r, muzzle)
	_features(r)

func _face(r: Vector3, muzzle: float) -> void:
	var white := Color(0.98, 0.98, 1.0)
	var iris := Color.from_hsv(fposmod(acc_c.h + 0.5, 1.0), 0.75, 0.55)
	for sx in [-1, 1]:
		var dir := Vector3(sx * 0.46, 0.14, 0.87).normalized()
		var pos := dir * r * 0.93
		var eye := _pivot(head, pos)
		var k := MeshKit.new()
		var s := r.x * 0.34
		var face := Basis.looking_at(-dir, Vector3.UP)
		k.ellipsoid(Vector3.ZERO, Vector3(s * 0.88, s, s * 0.45), white, face, 8, 14)
		k.ellipsoid(dir * s * 0.3, Vector3(s * 0.64, s * 0.74, s * 0.28), iris, face, 8, 12)
		k.ellipsoid(dir * s * 0.46, Vector3(s * 0.4, s * 0.48, s * 0.2), Color(0.06, 0.03, 0.1), face, 6, 10)
		k.ellipsoid(dir * s * 0.64 + Vector3(sx * -0.2, 0.3, 0) * s, Vector3.ONE * s * 0.17, Color(1, 1, 1, 0.5), face, 5, 8)
		var mi := MeshInstance3D.new()
		mi.mesh = k.build()
		mi.material_override = material
		eye.add_child(mi)
		eyes.append(eye)
	var m := MeshKit.new()
	var z := r.z * (0.98 + muzzle * 0.95)
	var y := -r.y * (0.42 if muzzle > 0.0 else 0.3)
	m.tube([Vector3(-r.x * 0.16, y, z - 0.015), Vector3(0, y - r.y * 0.09, z), Vector3(r.x * 0.16, y, z - 0.015)], [0.012, 0.018, 0.012], Color(0.2, 0.05, 0.1), 5)
	for sx in [-1, 1]:
		m.ellipsoid(Vector3(sx * r.x * 0.62, -r.y * 0.2, r.z * 0.73), Vector3(r.x * 0.14, r.y * 0.09, 0.03), Color(1.0, 0.5, 0.55), Basis.looking_at(-Vector3(sx * 0.62, -0.2, 0.75).normalized()), 5, 8)
	_mesh(head, m)

func _features(r: Vector3) -> void:
	var k := MeshKit.new()
	var horn_c := Color(1.0, 0.9, 0.7).lerp(acc_c, 0.45)
	for sx in [-1.0, 1.0]:
		match def.ears:
			"pointed":
				k.cone(Vector3(sx * r.x * 0.6, r.y * 0.65, -0.02), Vector3(sx * r.x * 0.95, r.y * 1.65, -0.08), r.x * 0.3, main_c, 8, dark_c)
				k.cone(Vector3(sx * r.x * 0.6, r.y * 0.75, 0.05), Vector3(sx * r.x * 0.86, r.y * 1.4, 0.0), r.x * 0.16, Color(1.0, 0.65, 0.7), 8)
			"long":
				k.tube([Vector3(sx * r.x * 0.4, r.y * 0.75, 0), Vector3(sx * r.x * 0.7, r.y * 1.6, -0.06), Vector3(sx * r.x * 0.95, r.y * 2.25, -0.18)], [0.07, 0.105, 0.035], main_c, 9, acc_c)
			"round":
				k.ellipsoid(Vector3(sx * r.x * 0.75, r.y * 0.82, -0.03), Vector3(r.x * 0.34, r.x * 0.34, 0.07), dark_c)
				k.ellipsoid(Vector3(sx * r.x * 0.75, r.y * 0.82, 0.02), Vector3(r.x * 0.2, r.x * 0.2, 0.06), Color(1.0, 0.7, 0.72))
			"fin":
				k.fan([Vector3(sx * r.x * 0.85, r.y * 0.2, -0.02), Vector3(sx * r.x * 1.75, r.y * 0.85, -0.14), Vector3(sx * r.x * 1.5, r.y * 0.25, -0.12), Vector3(sx * r.x * 1.65, -r.y * 0.2, -0.14), Vector3(sx * r.x * 0.85, -r.y * 0.3, -0.02)], main_c, acc_c)
		match def.horns:
			"pair":
				k.tube([Vector3(sx * r.x * 0.4, r.y * 0.8, 0.03), Vector3(sx * r.x * 0.56, r.y * 1.35, -0.02), Vector3(sx * r.x * 0.5, r.y * 1.75, -0.14)], [0.075, 0.048, 0.01], horn_c, 7)
			"ram":
				var pts := []
				var rad := []
				for i in 9:
					var a := -0.6 + i * 0.55
					var rr := r.y * (0.62 - i * 0.035)
					pts.append(Vector3(sx * (r.x * 0.85 + i * 0.022), r.y * 0.35 + cos(a) * rr, -0.04 - sin(a) * rr))
					rad.append(0.085 - i * 0.0075)
				k.tube(pts, rad, horn_c, 8)
			"antlers":
				var b := Vector3(sx * r.x * 0.45, r.y * 0.8, -0.03)
				var t := b + Vector3(sx * 0.2, 0.38, -0.08)
				k.tube([b, b.lerp(t, 0.5) + Vector3(sx * 0.06, 0, 0), t], [0.045, 0.035, 0.018], horn_c, 6)
				k.tube([b.lerp(t, 0.35), b.lerp(t, 0.35) + Vector3(sx * 0.2, 0.08, 0.04)], [0.028, 0.012], horn_c, 6)
				k.tube([b.lerp(t, 0.68), b.lerp(t, 0.68) + Vector3(sx * -0.04, 0.18, 0.04)], [0.025, 0.01], horn_c, 6)
	match def.horns:
		"single":
			k.cone(Vector3(0, r.y * 0.82, r.z * 0.35), Vector3(0, r.y * 1.85, r.z * 0.6), 0.085, horn_c, 8, Color(1, 1, 0.9, 0.55))
		"crest":
			for i in 5:
				var z := r.z * (0.45 - i * 0.25)
				var base := Vector3(0, r.y * sqrt(maxf(0.1, 1.0 - pow(z / r.z, 2.0))) * 0.93, z)
				k.fan([base + Vector3(0, -0.03, 0.07), base + Vector3(0, 0.27 - absf(i - 1.5) * 0.035, -0.09), base + Vector3(0, -0.04, -0.09)], acc_c, main_c)
	if def.body_plan == "golem" and def.ears != "none":
		k.box(Vector3(0, r.y * 0.62, r.z * 0.55), Vector3(r.x * 1.6, 0.08, 0.16), dark_c)
	_mesh(head, k)

func _leg(pos: Vector3, height: float, radius: float, big_foot := false, color := Color(0, 0, 0, 0)) -> void:
	var p := _pivot(body, pos)
	var k := MeshKit.new()
	var c := main_c if color.a == 0.0 else color
	var foot_c := dark_c if color.a == 0.0 else color
	k.tube([Vector3(0, 0.02, 0), Vector3(0, -height + radius * 0.7, 0)], [radius * 1.15, radius * 0.85], c, 9)
	k.ellipsoid(Vector3(0, -height + radius * 0.55, radius * (1.1 if big_foot else 0.45)), Vector3(radius * 1.15, radius * 0.65, radius * (2.3 if big_foot else 1.45)), foot_c, Basis.IDENTITY, 7, 12)
	_mesh(p, k)
	legs.append(p)

func _tail(pos: Vector3, size := 1.0) -> void:
	if def.tail == "none":
		return
	tail_pivot = _pivot(body, pos)
	tail_pivot.scale = Vector3.ONE * size
	var k := MeshKit.new()
	match def.tail:
		"bushy":
			k.tube([Vector3.ZERO, Vector3(0, 0.08, -0.22), Vector3(0, 0.3, -0.42), Vector3(0, 0.55, -0.44)], [0.07, 0.17, 0.2, 0.05], main_c, 12, belly_c)
		"thin":
			k.tube([Vector3.ZERO, Vector3(0, -0.02, -0.28), Vector3(0, 0.18, -0.48), Vector3(0, 0.38, -0.46)], [0.065, 0.05, 0.035, 0.025], main_c, 8)
			k.cone(Vector3(0, 0.36, -0.46), Vector3(0, 0.58, -0.4), 0.09, acc_c, 4)
		"club":
			k.tube([Vector3.ZERO, Vector3(0, 0.0, -0.28), Vector3(0, 0.12, -0.5)], [0.12, 0.08, 0.06], main_c)
			k.ellipsoid(Vector3(0, 0.16, -0.6), Vector3.ONE * 0.15, dark_c, Basis.IDENTITY, 7, 9)
			for d in [Vector3.UP, Vector3.LEFT, Vector3.RIGHT, Vector3.BACK]:
				k.cone(Vector3(0, 0.16, -0.6) + d * -0.0 + Vector3(0, 0, 0), Vector3(0, 0.16, -0.6) + Vector3(d.x, d.y, -absf(d.z)) * 0.27, 0.06, acc_c, 6)
		"fan":
			k.tube([Vector3.ZERO, Vector3(0, 0.04, -0.18)], [0.1, 0.06], main_c)
			for i in 5:
				var a := (i - 2) * 0.42
				var tip := Vector3(sin(a) * 0.55, cos(a) * 0.45, -0.5)
				var side := Vector3(cos(a), -sin(a), 0) * 0.13
				k.fan([Vector3(0, 0.04, -0.15), tip * 0.75 + side, tip, tip * 0.75 - side], main_c if i % 2 == 0 else dark_c, acc_c)
		"spikes":
			k.tube([Vector3.ZERO, Vector3(0, 0.02, -0.3), Vector3(0, 0.16, -0.55), Vector3(0, 0.3, -0.7)], [0.12, 0.09, 0.055, 0.015], main_c)
			for i in 4:
				var p := Vector3(0, 0.09 + i * 0.05, -0.1 - i * 0.16)
				k.cone(p, p + Vector3(0, 0.19 - i * 0.025, -0.08), 0.055, acc_c, 6)
		"flame":
			k.tube([Vector3.ZERO, Vector3(0, 0.02, -0.26), Vector3(0, 0.18, -0.45)], [0.085, 0.06, 0.045], main_c)
			var glow := Color(Elements.color(def.element), 0.15)
			var core := Color(Elements.color2(def.element), 0.0)
			k.ellipsoid(Vector3(0, 0.27, -0.5), Vector3(0.14, 0.16, 0.14), glow)
			k.cone(Vector3(0, 0.3, -0.5), Vector3(0, 0.64, -0.57), 0.13, glow, 8, core)
			k.cone(Vector3(0.05, 0.28, -0.46), Vector3(0.17, 0.5, -0.46), 0.08, core, 6, glow)
	_mesh(tail_pivot, k)

func _back(pos: Vector3, width: float) -> void:
	var k := MeshKit.new()
	match def.back:
		"spikes":
			for i in 5:
				var p := pos + Vector3(0, -absf(i - 2) * 0.035, 0.24 - i * 0.14)
				k.cone(p + Vector3(0, -0.06, 0), p + Vector3(0, 0.22 - absf(i - 2) * 0.035, -0.09), 0.075, acc_c, 7)
		"crystals":
			for i in 7:
				var sx := (i % 3 - 1) * width * 0.6
				var p := pos + Vector3(sx, -0.1 - absf(sx) * 0.3, 0.16 - i * 0.055)
				var c := Color(acc_c if i % 2 == 0 else Elements.color2(def.element), 0.6)
				k.crystal(p, p + Vector3(sx * 0.7, 0.42 - (i % 3) * 0.07, -0.12), 0.085, c)
		"wings":
			_wings(pos, 0.7, def.body_plan != "dragon")
		"shell":
			k.ellipsoid(pos + Vector3(0, -0.04, -0.02), Vector3(width * 1.05, width * 0.62, width * 1.1), acc_c.darkened(0.2), Basis.IDENTITY, 10, 16)
			for i in 5:
				var a := TAU * i / 5
				k.ellipsoid(pos + Vector3(cos(a) * width * 0.55, width * 0.42, sin(a) * width * 0.58), Vector3(0.075, 0.05, 0.075), main_c.lightened(0.25), Basis.IDENTITY, 5, 8)
		"leaves":
			var leaf := Color(0.3, 0.72, 0.25)
			for i in 7:
				var a := TAU * i / 7
				var d := Vector3(cos(a), 0, sin(a))
				var s := Vector3(-d.z, 0, d.x) * 0.11
				k.fan([pos + Vector3(0, -0.02, 0), pos + d * 0.2 + s + Vector3(0, 0.14, 0), pos + d * 0.45 + Vector3(0, 0.1, 0), pos + d * 0.2 - s + Vector3(0, 0.14, 0)], leaf, leaf.lightened(0.3))
			k.ellipsoid(pos + Vector3(0, 0.1, 0), Vector3.ONE * 0.09, Color(Elements.color2(def.element), 0.8))
		"fins":
			k.fan([pos + Vector3(0, -0.1, 0.28), pos + Vector3(0, 0.3, 0.02), pos + Vector3(0, 0.34, -0.26), pos + Vector3(0, -0.12, -0.3)], main_c, acc_c)
		"mane":
			for i in 12:
				var a := TAU * i / 12
				var c := pos + Vector3(cos(a) * width * 0.75, sin(a) * width * 0.55 - 0.12, 0.28)
				k.ellipsoid(c, Vector3.ONE * 0.13, acc_c if i % 2 == 0 else acc_c.lightened(0.2), Basis.IDENTITY, 6, 8)
	if not k.verts.is_empty():
		_mesh(body, k)

func _wings(pos: Vector3, size: float, feathered: bool) -> void:
	if wings.size() > 0:
		return
	var insect := def.body_plan == "insect"
	for sx in [-1.0, 1.0]:
		var p := _pivot(body, pos + Vector3(sx * 0.2, 0, 0))
		var k := MeshKit.new()
		var s := size * (1.0 + 0.18 * (stage - 1))
		if insect:
			var c := acc_c.lightened(0.4)
			c.a = 0.75
			k.fan([Vector3.ZERO, Vector3(sx * 0.45, 0.42, 0.05) * s, Vector3(sx * 0.95, 0.38, -0.12) * s, Vector3(sx * 0.8, 0.12, -0.25) * s], c, Color(1, 1, 1, 0.85))
			k.fan([Vector3.ZERO, Vector3(sx * 0.6, 0.02, -0.28) * s, Vector3(sx * 0.55, -0.18, -0.55) * s, Vector3(sx * 0.2, -0.16, -0.4) * s], c, main_c)
		elif feathered:
			for i in 5:
				var tip := Vector3(sx * (0.95 - i * 0.12), 0.3 - i * 0.13, -0.08 - i * 0.09) * s
				k.fan([Vector3.ZERO, tip * 0.7 + Vector3(0, 0.1 * s, 0), tip, tip * 0.7 - Vector3(0, 0.08 * s, 0)], main_c if i % 2 == 0 else main_c.lightened(0.18), acc_c)
		else:
			var a := Vector3(sx * 0.4, 0.42, -0.05) * s
			var b := Vector3(sx * 1.0, 0.28, -0.14) * s
			k.fan([Vector3.ZERO, a, b, Vector3(sx * 0.82, 0.0, -0.16) * s, Vector3(sx * 0.6, 0.07, -0.13) * s, Vector3(sx * 0.42, -0.14, -0.1) * s, Vector3(sx * 0.2, -0.02, -0.05) * s], acc_c.darkened(0.15), acc_c)
			k.tube([Vector3.ZERO, a, b], [0.05, 0.035, 0.012], dark_c, 6)
		_mesh(p, k)
		wings.append(p)

func _evolution_extras() -> void:
	if stage >= 2:
		var k := MeshKit.new()
		var gem := Color(Elements.color2(def.element), 0.35)
		var h := head.position
		for i in 5:
			var a := -1.0 + i * 0.5
			var p := Vector3(sin(a) * 0.27, h.y - 0.34, h.z + cos(a) * 0.17 - 0.06)
			k.crystal(p, p + Vector3(sin(a) * 0.05, -0.13 if i != 2 else -0.19, 0.05), 0.05, gem)
		_mesh(body, k)
	if stage >= 3:
		orbit = _pivot(rig, Vector3(0, 0.85, 0))
		var o := MeshKit.new()
		var c := Color(Elements.color(def.element).lightened(0.2), 0.2)
		for i in 3:
			var a := TAU * i / 3
			var p := Vector3(cos(a), sin(a * 2.0) * 0.12, sin(a)) * 0.82
			o.crystal(p + Vector3(0, -0.08, 0), p + Vector3(0, 0.14, 0), 0.075, c)
		_mesh(orbit, o)

func _build_cosmetics(cos_d: Dictionary) -> void:
	var hat: String = cos_d.get("hat", "none")
	if hat == "none":
		return
	var top := 0.34 if def.body_plan != "golem" else 0.27
	var k := MeshKit.new()
	var gold := Color(1.0, 0.8, 0.2, 0.85)
	match hat:
		"crown":
			for i in 6:
				var a := TAU * i / 6
				var p := Vector3(cos(a) * 0.17, top, sin(a) * 0.17)
				k.cone(p, p + Vector3(0, 0.19, 0), 0.055, gold, 6)
			k.tube([Vector3(0, top - 0.04, 0), Vector3(0, top + 0.04, 0)], [0.19, 0.19], gold, 14)
		"cap":
			var red := Color(0.9, 0.2, 0.25)
			k.ellipsoid(Vector3(0, top - 0.04, -0.01), Vector3(0.23, 0.17, 0.23), red)
			k.ellipsoid(Vector3(0, top - 0.02, 0.23), Vector3(0.17, 0.03, 0.15), red.darkened(0.2))
		"flower":
			for i in 6:
				var a := TAU * i / 6
				k.ellipsoid(Vector3(0.17 + cos(a) * 0.1, top + sin(a) * 0.1, 0.1), Vector3(0.075, 0.075, 0.035), Color(1.0, 0.55, 0.75))
			k.ellipsoid(Vector3(0.17, top, 0.13), Vector3.ONE * 0.06, gold)
		"halo":
			var pts := []
			var rad := []
			for i in 25:
				var a := TAU * i / 24
				pts.append(Vector3(cos(a) * 0.26, top + 0.28, sin(a) * 0.26))
				rad.append(0.032)
			k.tube(pts, rad, Color(1.0, 0.95, 0.5, 0.1), 6)
		"scarf":
			var c := Color(0.95, 0.3, 0.3)
			var pts := []
			var rad := []
			for i in 17:
				var a := TAU * i / 16
				pts.append(Vector3(cos(a) * 0.24, -0.27, sin(a) * 0.22))
				rad.append(0.065)
			k.tube(pts, rad, c, 8)
			k.tube([Vector3(0.13, -0.28, 0.2), Vector3(0.2, -0.52, 0.27)], [0.07, 0.055], c.darkened(0.15), 8)
		"glasses":
			for sx in [-1, 1]:
				var pts := []
				var rad := []
				for i in 13:
					var a := TAU * i / 12
					pts.append(Vector3(sx * 0.16 + cos(a) * 0.12, 0.04 + sin(a) * 0.12, 0.37))
					rad.append(0.018)
				k.tube(pts, rad, Color(0.12, 0.1, 0.18), 6)
			k.tube([Vector3(-0.05, 0.06, 0.38), Vector3(0.05, 0.06, 0.38)], [0.015, 0.015], Color(0.12, 0.1, 0.18), 6)
	_mesh(head, k)

# --- animation ----------------------------------------------------------------

func attack() -> void:
	attack_t = 0.28

func cast(duration := 0.45) -> void:
	cast_t = duration

func hit() -> void:
	hit_t = 0.22

func roll() -> void:
	roll_t = 0.34

func set_dead(d: bool) -> void:
	if d and dead_t < 0.0:
		dead_t = 0.0
	elif not d:
		dead_t = -1.0

func animate(delta: float, speed01: float, tint := Color.WHITE) -> void:
	time += delta
	var style := def.move_style
	var moving := speed01 > 0.08
	walk_phase += delta * (4.0 + 9.0 * speed01) * _freq
	var breathe := sin(time * 2.2 * _freq)
	var y := 0.0
	var pitch := 0.0
	var roll_z := 0.0
	var squash := 1.0 + breathe * 0.018 * _bounce
	match style:
		"fly":
			y = 0.34 + sin(time * 3.0 * _freq) * 0.09
			pitch = 0.2 * speed01
		"float":
			y = 0.18 + sin(time * 1.9 * _freq) * 0.11
			roll_z = sin(time * 1.3) * 0.06
			pitch = 0.15 * speed01
		"hop":
			if moving:
				var h := absf(sin(walk_phase * 0.8))
				y = h * 0.4 * _bounce
				squash = 0.85 + h * 0.25
		"slither":
			pitch = 0.04 * speed01
		"heavy":
			if moving:
				y = absf(sin(walk_phase * 0.6)) * 0.07
				roll_z = sin(walk_phase * 0.6) * 0.09
		"walk":
			if moving:
				y = absf(sin(walk_phase)) * 0.08 * _bounce
				roll_z = sin(walk_phase) * 0.07
		"run":
			if moving:
				y = absf(sin(walk_phase)) * 0.1 * _bounce
				pitch = sin(walk_phase * 2.0) * 0.05 + 0.08 * speed01

	var head_off := Vector3(0, breathe * 0.012, 0)
	var head_rot := Vector3(sin(time * 0.9 * _freq) * 0.05, sin(time * 0.6 * _freq) * 0.14 * (1.0 - speed01), 0)
	if attack_t > 0.0:
		attack_t -= delta
		var a := sin(clampf(1.0 - attack_t / 0.28, 0.0, 1.0) * PI)
		pitch += a * 0.35
		rig.position.z = a * 0.25
		head_off.z += a * 0.12
	else:
		rig.position.z = 0.0
	if cast_t > 0.0:
		cast_t -= delta
		var a := clampf(cast_t / 0.45, 0.0, 1.0)
		pitch -= sin(a * PI) * 0.4
		y += sin(a * PI) * 0.18
		squash += sin(a * PI) * 0.12
		head_rot.x -= sin(a * PI) * 0.3
	if hit_t > 0.0:
		hit_t -= delta
		squash -= hit_t * 0.8
		roll_z += sin(time * 60.0) * hit_t * 0.6
	material.set_shader_parameter("flash", clampf(hit_t * 3.5, 0.0, 0.75))
	material.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	var spin := 0.0
	if roll_t > 0.0:
		roll_t -= delta
		spin = (1.0 - maxf(roll_t, 0.0) / 0.34) * TAU
	if victory:
		y += absf(sin(time * 6.0)) * 0.4
		rig.rotation.y = sin(time * 3.0) * 0.8
	if dead_t >= 0.0:
		dead_t = minf(dead_t + delta * 2.2, 1.0)
		roll_z = dead_t * 1.45
		y = sin(dead_t * PI) * 0.4
		squash = 1.0 - dead_t * 0.15

	rig.position.y = y
	rig.rotation.x = pitch
	rig.rotation.z = roll_z
	# Roll around the body centre rather than the feet.
	body.position = Vector3(0, 0.6, 0) - Basis(Vector3.RIGHT, spin) * Vector3(0, 0.6, 0)
	body.rotation.x = spin
	rig.scale = Vector3(1.0 / sqrt(maxf(squash, 0.5)), squash, 1.0 / sqrt(maxf(squash, 0.5)))
	head.position = _head_base + head_off
	head.rotation = head_rot

	_blink -= delta
	if _blink < 0.0:
		var closed := _blink > -0.12
		for e in eyes:
			e.scale.y = 0.12 if closed else 1.0
		if not closed:
			_blink = 1.5 + fposmod(time * 1.37, 3.0)
	if dead_t >= 0.0:
		for e in eyes:
			e.scale.y = 0.1

	var swing := speed01 if style not in ["fly", "float"] else 0.15
	for i in legs.size():
		var l := legs[i]
		var phase := walk_phase + (PI if (i % 2 == 0) == ((i / 2) % 2 == 0) else 0.0)
		if def.body_plan in ["spider", "insect"]:
			l.rotation.y = sin(walk_phase * 1.6 + i * 2.1) * 0.35 * swing
			l.rotation.z = maxf(0.0, cos(walk_phase * 1.6 + i * 2.1)) * 0.2 * swing
		else:
			l.rotation.x = sin(phase) * 0.7 * swing
			if attack_t > 0.0 and i < 2:
				l.rotation.x = -sin(attack_t / 0.28 * PI) * 1.2
	for i in wings.size():
		var side := -1.0 if i == 0 else 1.0
		var rate := 26.0 if def.body_plan == "insect" else (9.0 if style == "fly" else 3.0)
		var amp := 0.55 if style == "fly" else 0.22
		wings[i].rotation.z = side * (sin(time * rate * _freq) * amp + (0.5 if cast_t > 0.0 else 0.0))
		wings[i].rotation.y = side * speed01 * 0.25
	if tail_pivot:
		tail_pivot.rotation.y = sin(time * (3.0 + speed01 * 5.0) * _freq) * (0.3 if style != "slither" else 0.55)
		tail_pivot.rotation.x = sin(time * 1.7) * 0.08
	for i in segments.size():
		var amp := (0.03 + speed01 * 0.13) * (0.4 + i * 0.2)
		segments[i].position.x = sin(time * (3.0 + speed01 * 8.0) * _freq - i * 1.1) * amp
	for i in tentacles.size():
		tentacles[i].rotation.x = sin(time * 3.0 + i) * 0.22 - speed01 * 0.5
		tentacles[i].rotation.z = cos(time * 2.4 + i * 1.7) * 0.22
	if orbit:
		orbit.rotation.y += delta * 1.8
		orbit.position.y = 0.85 + sin(time * 2.0) * 0.08

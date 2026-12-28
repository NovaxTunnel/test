class_name CarModels
extends RefCounted
## Original lofted vehicle meshes (smooth curved bodies, wheel arches, glazing, lamps).

const PAINTS := [Color(0.62, 0.02, 0.03), Color(0.85, 0.86, 0.88), Color(0.03, 0.04, 0.05), Color(0.02, 0.18, 0.42),
	Color(0.35, 0.37, 0.4), Color(0.0, 0.32, 0.3), Color(0.85, 0.55, 0.02), Color(0.3, 0.02, 0.1)]
const TYPES := [
	{"name": "CAR_SEDAN", "len": 4.5, "w": 0.92, "belt": 0.92, "roof": 1.45, "cab": [-1.35, -0.7, 0.35, 1.05], "nose": 0.72, "tail": 0.92, "r": 0.34},
	{"name": "CAR_HATCH", "len": 3.9, "w": 0.88, "belt": 0.95, "roof": 1.52, "cab": [-1.9, -1.55, 0.2, 0.95], "nose": 0.76, "tail": 0.95, "r": 0.32},
	{"name": "CAR_SUV", "len": 4.7, "w": 0.98, "belt": 1.12, "roof": 1.85, "cab": [-2.28, -2.0, 0.45, 1.05], "nose": 0.98, "tail": 1.12, "r": 0.4},
	{"name": "CAR_PICKUP", "len": 5.0, "w": 0.95, "belt": 1.02, "roof": 1.75, "cab": [-0.55, -0.35, 0.65, 1.3], "nose": 0.9, "tail": 0.98, "r": 0.39},
]
static var cache := {}

static func paint(color: Color) -> StandardMaterial3D:
	var key := "paint%d" % color.to_rgba32()
	if not cache.has(key):
		var m := StandardMaterial3D.new()
		m.resource_name = "carpaint"
		m.albedo_color = color
		m.metallic = 0.55
		m.roughness = 0.24
		m.clearcoat_enabled = true
		m.clearcoat = 0.8
		m.clearcoat_roughness = 0.08
		cache[key] = m
	return cache[key]

static func _loft(mb: MeshBuilder, mat: Material, rows: Array, flip := false) -> void:
	# rows[s][k] : grid of points; produces smooth-shaded quads.
	var g := mb._group(mat)
	var base: int = g[0].size()
	var ns := rows.size()
	var nk: int = rows[0].size()
	for s in ns:
		for k in nk:
			var du: Vector3 = rows[mini(s + 1, ns - 1)][k] - rows[maxi(s - 1, 0)][k]
			var dv: Vector3 = rows[s][mini(k + 1, nk - 1)] - rows[s][maxi(k - 1, 0)]
			var n := dv.cross(du).normalized()
			if flip:
				n = -n
			g[0].append(rows[s][k])
			g[1].append(n)
			g[2].append(Vector2(s, k))
			g[3].append(Color.WHITE)
			g[4].append_array([0.0, 0.0, 1.0, 1.0])
	for s in ns - 1:
		for k in nk - 1:
			var a := base + s * nk + k
			var b := a + nk
			if flip:
				g[5].append_array([a, b + 1, b, a, a + 1, b + 1])
			else:
				g[5].append_array([a, b, b + 1, a, b + 1, a + 1])

static func body_mesh(t: int, color: Color) -> ArrayMesh:
	var key := "body%d_%d" % [t, color.to_rgba32()]
	if cache.has(key):
		return cache[key]
	var d: Dictionary = TYPES[t]
	var half: float = d.len * 0.5
	var w: float = d.w
	var r: float = d.r
	var axle: float = half - 0.85
	var mb := MeshBuilder.new()
	var pm := paint(color)
	var glass := Mats.flat("carglass", Color(0.015, 0.025, 0.035), 0.03, 0.85)
	var black := Mats.flat("carblack", Color(0.025, 0.025, 0.03), 0.55, 0.1)
	var rows: Array = []
	var count := 44
	for s in count + 1:
		var z := lerpf(-half, half, float(s) / count)
		var e := absf(z) / half
		var taper := 1.0 - 0.2 * pow(e, 5.0)
		var deck: float = d.belt
		if z > 0.7:
			deck = lerpf(d.belt, d.nose, clampf((z - 0.7) / (half - 0.7), 0, 1))
		elif z < -1.2:
			deck = lerpf(d.belt, d.tail, clampf((-z - 1.2) / (half - 1.2), 0, 1))
		deck -= 0.14 * pow(e, 8.0)
		var low := 0.28 + 0.14 * pow(e, 4.0)
		for az in [-axle, axle]:
			var dz := absf(z - az)
			var ar := r + 0.1
			if dz < ar:
				low = maxf(low, r + sqrt(ar * ar - dz * dz) - 0.02)
		var hw := w * taper
		var row: Array = []
		for p in [Vector2(hw * 0.7, low), Vector2(hw * 0.97, low + 0.02), Vector2(hw, lerpf(low, deck, 0.45)),
				Vector2(hw * 0.99, deck - 0.13), Vector2(hw * 0.93, deck - 0.02), Vector2(hw * 0.7, deck + 0.035), Vector2(0, deck + 0.065)]:
			row.append(Vector3(p.x, p.y, z))
		rows.append(row)
	var mirrored: Array = []
	for row in rows:
		var m: Array = []
		for p in row:
			m.append(Vector3(-p.x, p.y, p.z))
		mirrored.append(m)
	_loft(mb, pm, rows, false)
	_loft(mb, pm, mirrored, true)
	# End caps and underside.
	for idx in [0, count]:
		var row: Array = rows[idx]
		for k in row.size() - 1:
			var a: Vector3 = row[k]
			var b: Vector3 = row[k + 1]
			if idx == count:
				mb.quad(pm, Vector3(-a.x, a.y, a.z), a, b, Vector3(-b.x, b.y, b.z))
			else:
				mb.quad(pm, a, Vector3(-a.x, a.y, a.z), Vector3(-b.x, b.y, b.z), b)
	mb.box(black, Vector3(0, 0.45, 0), Vector3(w * 1.3, 0.3, d.len - 0.5))
	# Greenhouse: glass loft with painted roof and pillars.
	var cab: Array = d.cab
	var zs := [cab[0], cab[1], lerpf(cab[1], cab[2], 0.5), cab[2], lerpf(cab[2], cab[3], 0.55), cab[3]]
	var hs := [0.02, 0.9, 1.0, 0.96, 0.45, 0.0]
	var g_rows: Array = []
	var roof_rows: Array = []
	for s in zs.size():
		var z: float = zs[s]
		var h: float = hs[s]
		var deck: float = d.belt
		var y := lerpf(deck, d.roof, h)
		var tw := lerpf(w * 0.93, w * 0.7, h)
		g_rows.append([Vector3(w * 0.93, deck - 0.02, z), Vector3(lerpf(w * 0.93, tw, 0.6), lerpf(deck, y, 0.65), z), Vector3(tw, y - 0.05, z), Vector3(tw * 0.75, y, z), Vector3(0, y + 0.03, z)])
		roof_rows.append([Vector3(tw * 0.86, y + 0.004, z), Vector3(tw * 0.6, y + 0.025, z), Vector3(0, y + 0.045, z)])
	var g_m: Array = []
	for row in g_rows:
		g_m.append(row.map(func(p): return Vector3(-p.x, p.y, p.z)))
	_loft(mb, glass, g_rows, false)
	_loft(mb, glass, g_m, true)
	var roof := roof_rows.slice(1, 4)
	_loft(mb, pm, roof, false)
	_loft(mb, pm, roof.map(func(row): return row.map(func(p): return Vector3(-p.x, p.y, p.z))), true)
	for side in [-1.0, 1.0]:
		for s in [1, 2, 3]:
			var lo: Vector3 = g_rows[s][0]
			var hi: Vector3 = g_rows[s][2]
			var a := Vector3(side * (lo.x + 0.008), lo.y, lo.z)
			var b := Vector3(side * (hi.x + 0.012), hi.y + 0.02, hi.z)
			var dz := Vector3(0, 0, 0.05)
			if side > 0:
				mb.quad(pm, a + dz, a - dz, b - dz, b + dz)
			else:
				mb.quad(pm, a - dz, a + dz, b + dz, b - dz)
		# Mirrors and door handles.
		mb.box(pm, Vector3(side * (w + 0.09), d.belt + 0.1, cab[3] - 0.22), Vector3(0.2, 0.14, 0.12))
		for hz in [0.15, -0.8]:
			mb.box(Mats.chrome(), Vector3(side * (w + 0.005), d.belt - 0.14, hz), Vector3(0.03, 0.035, 0.18))
	if d.name == "CAR_PICKUP":
		for side in [-1.0, 1.0]:
			mb.box(pm, Vector3(side * w * 0.9, d.belt + 0.18, (-half + cab[0]) * 0.5), Vector3(0.1, 0.36, cab[0] + half - 0.1))
		mb.box(pm, Vector3(0, d.belt + 0.18, -half + 0.12), Vector3(w * 1.75, 0.36, 0.1))
	# Grille, bumpers, lamps, plates.
	mb.box(black, Vector3(0, 0.55, half - 0.02), Vector3(w * 0.9, 0.22, 0.08))
	mb.box(black, Vector3(0, 0.38, half - 0.05), Vector3(w * 1.45, 0.14, 0.14))
	mb.box(black, Vector3(0, 0.4, -half + 0.05), Vector3(w * 1.45, 0.16, 0.14))
	for k in 3:
		mb.box(Mats.chrome(), Vector3(0, 0.49 + k * 0.065, half + 0.025), Vector3(w * 0.84, 0.012, 0.015))
	var head := Mats.lamp("headlamp", Color(1.0, 0.96, 0.85), 5.0)
	for side in [-1.0, 1.0]:
		mb.box(head, Vector3(side * w * 0.58, d.nose - 0.17, half - 0.03), Vector3(0.34, 0.11, 0.08))
	for z in [half + 0.05, -half - 0.035]:
		mb.box(Mats.flat("plate", Color(0.92, 0.93, 0.9), 0.4), Vector3(0, 0.55 if z < 0 else 0.4, z), Vector3(0.52, 0.12, 0.015))
	cache[key] = mb.build()
	return cache[key]

static func wheel_mesh(r: float) -> ArrayMesh:
	var key := "wheel%d" % int(r * 100)
	if cache.has(key):
		return cache[key]
	var mb := MeshBuilder.new()
	var rubber := Mats.flat("rubber", Color(0.025, 0.025, 0.028), 0.85)
	var profile := [Vector2(-0.12, r * 0.66), Vector2(-0.125, r * 0.9), Vector2(-0.09, r), Vector2(0.09, r), Vector2(0.125, r * 0.9), Vector2(0.12, r * 0.66)]
	var rows: Array = []
	for i in 25:
		var a := TAU * i / 24.0
		rows.append(profile.map(func(p): return Vector3(p.x, cos(a) * p.y, sin(a) * p.y)))
	_loft(mb, rubber, rows, true)
	var rim := Mats.chrome()
	for side in [-1.0, 1.0]:
		var ring: Array = []
		var disc: Array = []
		for i in 25:
			var a := TAU * i / 24.0
			var dir := Vector3(0, cos(a), sin(a))
			ring.append([Vector3(side * 0.12, 0, 0) + dir * r * 0.66, Vector3(side * 0.1, 0, 0) + dir * r * 0.56])
			disc.append([Vector3(side * 0.05, 0, 0) + dir * r * 0.57, Vector3(side * 0.06, 0, 0) + dir * 0.02])
		_loft(mb, rim, ring, side < 0)
		_loft(mb, Mats.dark_metal(), disc, side < 0)
		for k in 6:
			var a := TAU * k / 6.0
			var dir := Vector3(0, cos(a), sin(a))
			var t := Vector3(0, -sin(a), cos(a)) * 0.028
			var x: float = side * 0.108
			var p0 := Vector3(x, 0, 0) + dir * 0.04
			var p1 := Vector3(x, 0, 0) + dir * r * 0.6
			if side > 0:
				mb.quad(rim, p0 + t, p1 + t, p1 - t, p0 - t)
			else:
				mb.quad(rim, p0 - t, p1 - t, p1 + t, p0 + t)
		mb.box(rim, Vector3(side * 0.1, 0, 0), Vector3(0.05, 0.11, 0.11))
	cache[key] = mb.build()
	return cache[key]

## Returns a car root (front = +Z) with "Body" and four wheel nodes stored in metadata.
static func build(t: int, color: Color, unique_tail := true, taxi := false) -> Node3D:
	var d: Dictionary = TYPES[t]
	var root := Node3D.new()
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	var mi := MeshInstance3D.new()
	mi.mesh = body_mesh(t, color)
	body.add_child(mi)
	var half: float = d.len * 0.5
	var tail: StandardMaterial3D
	if unique_tail:
		tail = StandardMaterial3D.new()
		tail.albedo_color = Color(0.5, 0.01, 0.01)
		tail.emission_enabled = true
		tail.emission = Color(1, 0.02, 0.0)
		tail.emission_energy_multiplier = 0.3
		tail.roughness = 0.1
	else:
		tail = Mats.flat("tailstatic", Color(0.55, 0.02, 0.02), 0.15)
	for side in [-1.0, 1.0]:
		var lamp := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.36, 0.12, 0.06)
		bm.material = tail
		lamp.mesh = bm
		lamp.position = Vector3(side * d.w * 0.6, d.tail - 0.22, -half + 0.01)
		body.add_child(lamp)
	var wheels: Array = []
	var axle: float = half - 0.85
	for p in [Vector3(d.w - 0.13, d.r, axle), Vector3(-d.w + 0.13, d.r, axle), Vector3(d.w - 0.13, d.r, -axle), Vector3(-d.w + 0.13, d.r, -axle)]:
		var wheel := MeshInstance3D.new()
		wheel.mesh = wheel_mesh(d.r)
		wheel.position = p
		wheel.visibility_range_end = 150.0
		root.add_child(wheel)
		wheels.append(wheel)
	if taxi:
		var sign := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.7, 0.2, 0.3)
		bm.material = Mats.lamp("taxisign", Color(1.0, 0.85, 0.2), 2.0)
		sign.mesh = bm
		sign.position = Vector3(0, d.roof + 0.14, -0.3)
		body.add_child(sign)
	root.set_meta("wheels", wheels)
	root.set_meta("tail", tail)
	root.set_meta("radius", d.r)
	root.set_meta("length", d.len)
	return root

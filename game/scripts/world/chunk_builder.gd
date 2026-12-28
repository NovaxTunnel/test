class_name ChunkBuilder
extends RefCounted
## Builds one streamed 72 m city chunk: roads, sidewalks, buildings and district dressing.

var node := Node3D.new()
var big := MeshBuilder.new()     # ground + architecture
var detail := MeshBuilder.new()  # small items, culled at distance
var colliders: Array = []
var occluders: Array = []
var trees: Array = []
var palms: Array = []
var bushes: Array = []
var lamps: Array = []
var pools: Array = []
var tlights: Array = []
var benches: Array = []
var cans: Array = []
var hydrants: Array = []
var barriers: Array = []
var umbrellas: Array = []
var rng := RandomNumberGenerator.new()
var o := Vector3.ZERO
var ci := 0
var cj := 0

static var font: Font

static func xf(p: Vector3, yaw := 0.0, scale := 1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale), p)

static func label(parent: Node3D, text: String, pos: Vector3, yaw: float, height := 0.5, color := Color.WHITE, range_end := 90.0) -> Label3D:
	if font == null:
		font = load("res://assets/fonts/Vazirmatn-Bold.ttf")
	var l := Label3D.new()
	l.text = text
	l.font = font
	l.font_size = 64
	l.outline_size = 8
	l.pixel_size = height / 80.0
	l.modulate = color
	l.position = pos
	l.rotation.y = yaw
	l.double_sided = false
	l.visibility_range_end = range_end
	parent.add_child(l)
	return l

func build(i: int, j: int) -> Node3D:
	for job in jobs(i, j):
		job.call()
	return node

## The chunk as a list of small steps so streaming can spread them over frames.
func jobs(i: int, j: int) -> Array[Callable]:
	ci = i
	cj = j
	o = City.origin(i, j)
	rng.seed = i * 3571 + j * 7001 + 3
	node.name = "chunk_%d_%d" % [i, j]
	var d := City.district(i, j)
	var out: Array[Callable] = []
	if d == "B":
		out.append(_beach)
		out.append(_coast_road)
	else:
		out.append(_road_north)
		out.append(_road_west)
		out.append(func():
			_intersection()
			_sidewalks(d))
		for bd in City.plan(i, j):
			out.append(_building.bind(bd))
		var dressing := {"P": _park, "G": _gas_station, "K": _parking, "I": _industrial_yard,
			"M": _garage_yard, "R": _residential_yard, "D": _plaza, "C": _commercial_yard}
		out.append(dressing[d])
		out.append(_street_furniture)
	if i == City.N - 1:
		out.append(_road_east_edge)
	out.append(_commit_meshes)
	out.append(_finish)
	return out

func _coast_road() -> void:
	_road_north()
	_flat(Mats.asphalt(), o.x - City.ROAD, o.z - City.ROAD, o.x + City.ROAD, o.z + City.ROAD)
	if ci == City.N - 1:
		_flat(Mats.asphalt(), o.x + City.CS - City.ROAD, o.z - City.ROAD, o.x + City.CS + City.ROAD, o.z + City.ROAD)

# ------------------------------------------------------------------ roads
func _flat(mat: Material, x0: float, z0: float, x1: float, z1: float, y := -0.1, c := Color.WHITE) -> void:
	big.floor_rect(mat, x0, z0, x1, z1, y, c)

func _paint(mat: Material, x0: float, z0: float, x1: float, z1: float) -> void:
	detail.floor_rect(mat, x0, z0, x1, z1, -0.088)

func _road_north() -> void:
	var z := o.z
	var a := o.x + City.ROAD
	var b := o.x + City.CS - City.ROAD
	_flat(Mats.asphalt(), a, z - City.ROAD, b, z + City.ROAD)
	var white := Mats.white_paint()
	var yellow := Mats.yellow_paint()
	var high := City.is_highway(cj)
	_paint(yellow, a + 5, z - 0.22, b - 5, z - 0.08)
	_paint(yellow, a + 5, z + 0.08, b - 5, z + 0.22)
	for side in [-1.0, 1.0]:
		_paint(white, a + 5, z + side * 6.5 - 0.07, b - 5, z + side * 6.5 + 0.07)
	var x := a + 6.0
	while x < b - 8.0:
		for side in [-1.0, 1.0]:
			_paint(white, x, z + side * 3.5 - 0.07, x + (5.0 if high else 3.0), z + side * 3.5 + 0.07)
		x += 7.0
	for end in [a + 0.8, b - 3.8]:
		var s := -6.4
		while s < 6.0:
			_paint(white, end, z + s, end + 3.0, z + s + 0.55)
			s += 1.15
	_paint(white, a + 4.3, z + 0.3, a + 4.7, z + 6.4)
	_paint(white, b - 4.7, z - 6.4, b - 4.3, z - 0.3)
	for k in 2:
		var p := Vector3(o.x + 22.0 + k * 28.0, -0.085, z + (1.8 if k == 0 else -1.8))
		detail.cylinder(Mats.dark_metal(), p, 0.45, 0.45, 0.008, 14, Color(1.4, 1.4, 1.4))

func _road_west() -> void:
	var x := o.x
	var a := o.z + City.ROAD
	var b := o.z + City.CS - City.ROAD
	if cj == City.N - 1:
		return
	_flat(Mats.asphalt(), x - City.ROAD, a, x + City.ROAD, b)
	var white := Mats.white_paint()
	var yellow := Mats.yellow_paint()
	_paint(yellow, x - 0.22, a + 5, x - 0.08, b - 5)
	_paint(yellow, x + 0.08, a + 5, x + 0.22, b - 5)
	for side in [-1.0, 1.0]:
		_paint(white, x + side * 6.5 - 0.07, a + 5, x + side * 6.5 + 0.07, b - 5)
	var z := a + 6.0
	while z < b - 8.0:
		for side in [-1.0, 1.0]:
			_paint(white, x + side * 3.5 - 0.07, z, x + side * 3.5 + 0.07, z + (5.0 if City.is_highway(ci) else 3.0))
		z += 7.0
	for end in [a + 0.8, b - 3.8]:
		var s := -6.4
		while s < 6.0:
			_paint(white, x + s, end, x + s + 0.55, end + 3.0)
			s += 1.15
	_paint(white, x - 6.4, a + 4.3, x - 0.3, a + 4.7)
	_paint(white, x + 0.3, b - 4.7, x + 6.4, b - 4.3)

func _road_east_edge() -> void:
	var x := o.x + City.CS
	if cj == City.N - 1:
		return
	_flat(Mats.asphalt(), x - City.ROAD, o.z - City.ROAD, x + City.ROAD, o.z + City.CS + City.ROAD)

func _intersection() -> void:
	_flat(Mats.asphalt(), o.x - City.ROAD, o.z - City.ROAD, o.x + City.ROAD, o.z + City.ROAD)
	# Traffic lights on two corners and street name signs.
	tlights.append(xf(Vector3(o.x + 7.6, 0, o.z + 7.6), -PI / 2.0))
	tlights.append(xf(Vector3(o.x - 7.6, 0, o.z - 7.6), PI / 2.0))
	var post := Vector3(o.x + 7.8, 0, o.z - 7.8)
	detail.cylinder(Mats.dark_metal(), post, 0.05, 0.05, 3.0, 6)
	var names := ["ST_1", "ST_2", "ST_3", "ST_4", "ST_6", "ST_7", "ST_8", "ST_9", "ST_11", "ST_12", "ST_13", "ST_14"]
	var zkey: String = "ST_10" if City.is_highway(cj) else ("ST_15" if cj == City.COAST_K else names[cj % names.size()])
	var xkey: String = "ST_10" if City.is_highway(ci) else names[(ci + 5) % names.size()]
	for item in [[zkey, 2.85, 0.0], [xkey, 2.45, PI / 2.0]]:
		var yaw: float = item[2]
		var y: float = item[1]
		detail.box(Mats.gloss(), post + Vector3(0, y, 0), Vector3(1.7, 0.36, 0.05) if yaw == 0.0 else Vector3(0.05, 0.36, 1.7), Color(0.04, 0.22, 0.45))
		var nrm := Vector3(sin(yaw), 0, cos(yaw))
		for s in [1.0, -1.0]:
			label(node, tr_key(item[0]), post + Vector3(0, y, 0) + nrm * s * 0.035, yaw + (0.0 if s > 0 else PI), 0.24, Color.WHITE, 45.0)

static func tr_key(k: String) -> String:
	return TranslationServer.translate(k)

func _sidewalks(d: String) -> void:
	var a := o.x + City.ROAD
	var b := o.x + City.CS - City.ROAD
	var c := o.z + City.ROAD
	var e := o.z + City.CS - City.ROAD
	var w := City.INSET - City.ROAD
	var m := Mats.sidewalk()
	_flat(m, a, c, b, c + w, 0.0)
	_flat(m, a, e - w, b, e, 0.0)
	_flat(m, a, c + w, a + w, e - w, 0.0)
	_flat(m, b - w, c + w, b, e - w, 0.0)
	var curb := Mats.concrete()
	var shade := Color(1.25, 1.22, 1.18)
	big.box(curb, Vector3((a + b) * 0.5, -0.045, c + 0.1), Vector3(b - a, 0.12, 0.2), shade)
	big.box(curb, Vector3((a + b) * 0.5, -0.045, e - 0.1), Vector3(b - a, 0.12, 0.2), shade)
	big.box(curb, Vector3(a + 0.1, -0.045, (c + e) * 0.5), Vector3(0.2, 0.12, e - c - 0.4), shade)
	big.box(curb, Vector3(b - 0.1, -0.045, (c + e) * 0.5), Vector3(0.2, 0.12, e - c - 0.4), shade)
	var inner: Material = {"R": Mats.grass(), "P": Mats.grass(), "D": Mats.plaza(), "C": Mats.plaza(), "I": Mats.sidewalk(),
		"G": Mats.asphalt(), "K": Mats.asphalt(), "M": Mats.sidewalk()}[d]
	_flat(inner, a + w, c + w, b - w, e - w, 0.0)

# ------------------------------------------------------------------ buildings
func _building(bd: Dictionary) -> void:
	var rect: Rect2 = bd.rect
	var floors: int = bd.floors
	var height := 8.0
	match bd.kind:
		"apartment":
			Buildings.apartment(big, rect, floors, bd.style, rng)
			height = floors * 3.2
		"tower":
			Buildings.tower(big, rect, floors, bd.style, rng)
			height = 6.0 + floors * 3.6
		"shops":
			var s := Buildings.shops(big, rect, floors, bd.style, bd.side, rng)
			height = 4.2 + (floors - 1) * 3.2
			label(node, tr_key("SHOP_%d" % bd.shop), s[0], s[1], 0.55, Color(1.0, 0.95, 0.8))
		"warehouse":
			Buildings.warehouse(big, rect, bd.style, rng)
		"cafe":
			var s := Buildings.cafe(big, rect, colliders)
			for off in [Vector3(-4.0, 3.0, 4.5), Vector3(3.5, 3.0, 9.0)]:
				var lamp := OmniLight3D.new()
				lamp.position = Vector3(rect.get_center().x, 0, rect.position.y) + off
				lamp.omni_range = 9.0
				lamp.light_energy = 1.6
				lamp.light_color = Color(1.0, 0.8, 0.55)
				lamp.distance_fade_enabled = true
				lamp.distance_fade_begin = 40.0
				node.add_child(lamp)
			label(node, tr_key("P_CAFE"), s[0], s[1], 0.7, Color(1.0, 0.86, 0.5), 160.0)
			return
		"kiosk":
			var s := Buildings.shops(big, rect, 1, 2, 0, rng)
			height = 4.5
			label(node, tr_key("P_SHOP"), s[0], s[1], 0.6)
		"garage":
			Buildings.warehouse(big, rect, 1, rng)
			label(node, tr_key("P_GARAGE"), Vector3(rect.get_center().x, 6.2, rect.position.y - 0.2), PI, 1.1, Color(1.0, 0.8, 0.3), 160.0)
	colliders.append(AABB(Vector3(rect.position.x, 0, rect.position.y), Vector3(rect.size.x, height, rect.size.y)))
	occluders.append(AABB(Vector3(rect.position.x + 0.8, 0, rect.position.y + 0.8), Vector3(rect.size.x - 1.6, height - 0.5, rect.size.y - 1.6)))

# ------------------------------------------------------------------ dressing
func _p(x: float, z: float, y := 0.0) -> Vector3:
	return Vector3(o.x + x, y, o.z + z)

func _solid(center: Vector3, size: Vector3) -> void:
	colliders.append(AABB(center - Vector3(size.x * 0.5, 0, size.z * 0.5), size))

func _billboard(pos: Vector3, yaw: float) -> void:
	var basis := Basis(Vector3.UP, yaw)
	for sx in [-2.2, 2.2]:
		big.cylinder(Mats.dark_metal(), pos + basis * Vector3(sx, 0, 0), 0.14, 0.14, 4.0, 8)
	var size := Vector3(6.4, 2.6, 0.2)
	big.box(Mats.dark_metal(), pos + Vector3(0, 5.0, 0), size if absf(cos(yaw)) > 0.5 else Vector3(0.2, 2.6, 6.4))
	var col: Color = [Color(0.02, 0.35, 0.45), Color(0.75, 0.3, 0.08), Color(0.3, 0.08, 0.35), Color(0.05, 0.25, 0.14)][rng.randi_range(0, 3)]
	var face := Mats.lamp("board%d" % col.to_rgba32(), col, 0.6)
	var n := basis.z
	var r := basis.x
	var c := pos + Vector3(0, 5.0, 0) + n * 0.12
	big.quad(face, c - r * 3.05 - Vector3(0, 1.15, 0), c + r * 3.05 - Vector3(0, 1.15, 0), c + r * 3.05 + Vector3(0, 1.15, 0), c - r * 3.05 + Vector3(0, 1.15, 0))
	var text := tr_key("AD_%d" % rng.randi_range(1, 5))
	var l := label(node, text, c + n * 0.03, yaw, 0.62, Color(1, 0.96, 0.85), 130.0)
	l.width = 480
	l.autowrap_mode = TextServer.AUTOWRAP_WORD

func _residential_yard() -> void:
	for k in 7:
		trees.append(xf(_p(36 + rng.randf_range(-3, 3), 13 + k * 7.5), rng.randf() * TAU, rng.randf_range(0.8, 1.15)))
		trees.append(xf(_p(13 + k * 7.5, 36 + rng.randf_range(-2, 2)), rng.randf() * TAU, rng.randf_range(0.7, 1.0)))
	for k in 14:
		bushes.append(xf(_p(rng.randf_range(12, 60), rng.randf_range(32, 40)), rng.randf() * TAU, rng.randf_range(0.7, 1.3)))
	benches.append(xf(_p(32, 30), 0.3))
	benches.append(xf(_p(41, 43), PI))
	if ci == 3 and cj == 9:
		label(node, tr_key("P_HOME"), _p(36, 9.6, 3.6), PI, 0.7, Color(0.6, 1.0, 0.9))

func _commercial_yard() -> void:
	for k in 6:
		trees.append(xf(_p(14 + k * 9.0, 36), k, 0.85))
		benches.append(xf(_p(18.5 + k * 9.0, 33), 0.0))
		cans.append(xf(_p(18.5 + k * 9.0, 39.5), 0.0))
	if rng.randf() < 0.55 or (ci == 7 and cj == 8):
		_billboard(_p(36, 30), 0.0)
	if ci == 7 and cj == 8:
		# Taxi stand.
		big.box(Mats.gloss(), _p(48, 8.6, 2.9), Vector3(4.0, 0.16, 1.6), Color(0.95, 0.7, 0.05))
		for sx in [-1.8, 1.8]:
			big.cylinder(Mats.dark_metal(), _p(48 + sx, 9.2), 0.06, 0.06, 2.9, 8)
		label(node, tr_key("P_TAXI"), _p(48, 7.75, 3.25), PI, 0.45, Color(1.0, 0.85, 0.2))

func _plaza() -> void:
	for k in 5:
		for side in [11.5, 60.5]:
			trees.append(xf(_p(14 + k * 11.0, side), k * 1.7, 0.75))
			detail.box(Mats.stone(), _p(14 + k * 11.0, side, 0.2), Vector3(1.8, 0.4, 1.8))
	for k in 4:
		benches.append(xf(_p(19.5 + k * 11.0, 11.5), PI))
		cans.append(xf(_p(19.5 + k * 11.0, 60.5), 0.0))
	if rng.randf() < 0.4:
		_billboard(_p(12, 52), PI / 2.0)

func _park() -> void:
	# Cross paths, pond with fountain, lawns, many trees.
	for r in [[10.0, 33.5, 62.0, 38.5], [33.5, 10.0, 38.5, 62.0]]:
		_flat(Mats.plaza(), o.x + r[0], o.z + r[1], o.x + r[2], o.z + r[3], 0.012)
	var c := _p(36, 36)
	big.cylinder(Mats.stone(), c, 8.0, 7.8, 0.55, 40)
	big.cylinder(Mats.flat("pondwater", Color(0.05, 0.3, 0.35), 0.05, 0.4), c + Vector3(0, 0.5, 0), 7.3, 7.3, 0.07, 40)
	big.cylinder(Mats.stone(), c, 1.3, 0.8, 1.8, 16)
	big.cylinder(Mats.stone(), c + Vector3(0, 1.8, 0), 1.9, 2.1, 0.3, 24)
	big.cylinder(Mats.flat("turq", Color(0.05, 0.55, 0.6), 0.15, 0.3), c + Vector3(0, 2.1, 0), 0.35, 0.05, 1.6, 12)
	_solid(c, Vector3(12, 1.0, 12))
	for k in 30:
		var p := Vector3(rng.randf_range(12, 60), 0, rng.randf_range(12, 60))
		if Vector2(p.x - 36, p.z - 36).length() < 12 or absf(p.x - 36) < 4 or absf(p.z - 36) < 4:
			continue
		var pos := o + p
		trees.append(xf(pos, rng.randf() * TAU, rng.randf_range(0.85, 1.35)))
		_solid(pos, Vector3(0.45, 3.0, 0.45))
	for k in 34:
		bushes.append(xf(_p(rng.randf_range(11, 61), rng.randf_range(11, 61)), rng.randf() * TAU, rng.randf_range(0.6, 1.4)))
	for k in 4:
		var a := k * PI / 2.0 + PI / 4.0
		benches.append(xf(c + Vector3(cos(a), 0, sin(a)) * 10.5, -a - PI / 2.0))
		lamps.append(xf(c + Vector3(cos(a + 0.25), 0, sin(a + 0.25)) * 12.5, -a - PI / 2.0 - 0.25, 0.7))
		pools.append(xf(c + Vector3(cos(a + 0.25), 0, sin(a + 0.25)) * 11.5 + Vector3(0, 0.04, 0)))
	label(node, tr_key("D_PARK") + " " + tr_key("ST_11").replace("خیابان ", ""), _p(36, 10.4, 2.6), PI, 0.7, Color(0.75, 1.0, 0.7))
	big.box(Mats.wood(), _p(36, 10.6, 2.6), Vector3(5.0, 0.9, 0.12), Color(0.5, 0.35, 0.2))
	for sx in [33.7, 38.3]:
		big.box(Mats.wood(), _p(sx, 10.6, 1.1), Vector3(0.2, 2.2, 0.2))

func _gas_station() -> void:
	var red := Color(0.8, 0.12, 0.1)
	big.box(Mats.gloss(), _p(36, 24, 5.3), Vector3(30, 0.7, 14), Color(0.92, 0.92, 0.94), 1.0, true, true)
	big.box(Mats.gloss(), _p(36, 16.9, 5.3), Vector3(30.1, 0.5, 0.15), red)
	big.box(Mats.gloss(), _p(36, 31.1, 5.3), Vector3(30.1, 0.5, 0.15), red)
	for x in [24.0, 48.0]:
		big.cylinder(Mats.chrome(), _p(x, 24), 0.3, 0.3, 5.0, 12)
		_solid(_p(x, 24), Vector3(0.7, 5, 0.7))
	var bulb := Mats.lamp("canopy", Color(0.95, 0.97, 1.0), 3.0)
	for k in 6:
		big.box(bulb, _p(24 + k * 5.0, 24, 4.93), Vector3(1.6, 0.05, 0.8))
		pools.append(xf(_p(24 + k * 5.0, 24, 0.05), 0, 1.0))
	for x in [30.0, 36.0, 42.0]:
		big.box(Mats.concrete(), _p(x, 24, 0.1), Vector3(1.4, 0.2, 3.4), Color(1.3, 1.3, 1.3))
		big.box(Mats.gloss(), _p(x, 24, 1.1), Vector3(0.7, 1.8, 1.1), red)
		big.box(Mats.lamp("pumpscreen", Color(0.3, 0.8, 0.9), 1.0), _p(x + 0.36, 24, 1.45), Vector3(0.02, 0.45, 0.7))
		big.cylinder(Mats.dark_metal(), _p(x - 0.45, 24.6, 0.7), 0.04, 0.04, 0.8, 6)
		_solid(_p(x, 24), Vector3(1.4, 2.0, 3.4))
	big.box(Mats.gloss(), _p(14, 13, 3.4), Vector3(3.4, 2.4, 0.4), red)
	big.cylinder(Mats.chrome(), _p(14, 13), 0.2, 0.2, 2.3, 8)
	label(node, tr_key("SIGN_GAS"), _p(14, 12.75, 3.4), PI, 0.55, Color.WHITE, 160.0)
	label(node, tr_key("SIGN_GAS"), _p(36, 16.7, 5.32), PI, 0.55, Color(1, 0.95, 0.85), 160.0)
	for k in 5:
		barriers.append(xf(_p(18 + k * 9.0, 55), 0.0))

func _parking() -> void:
	var white := Mats.white_paint()
	var cars: Array = []
	for row in 3:
		var z := 16.0 + row * 17.0
		for k in 14:
			var x := 14.0 + k * 3.2
			_flat(white, o.x + x - 0.05, o.z + z - 2.6, o.x + x + 0.05, o.z + z + 2.6, 0.012)
			if k < 13 and rng.randf() < 0.45:
				var p := _p(x + 1.6, z)
				cars.append([p, rng.randi_range(0, 3), rng.randi_range(0, 7)])
	for c in cars:
		var car := CarModels.build(c[1], CarModels.PAINTS[c[2]], false)
		car.position = c[0]
		car.rotation.y = PI if rng.randf() < 0.5 else 0.0
		node.add_child(car)
		_solid(c[0], Vector3(2.0, 1.6, 4.4))
	big.box(Mats.gloss(), _p(14, 10.6, 2.6), Vector3(3.0, 1.0, 0.15), Color(0.05, 0.3, 0.7))
	big.cylinder(Mats.dark_metal(), _p(14, 10.6), 0.08, 0.08, 2.2, 8)
	label(node, tr_key("SIGN_PARKING"), _p(14, 10.5, 2.6), PI, 0.6)

func _industrial_yard() -> void:
	var colors := [Color(0.65, 0.18, 0.12), Color(0.1, 0.35, 0.55), Color(0.75, 0.55, 0.1), Color(0.2, 0.4, 0.25)]
	for k in 3:
		for lvl in rng.randi_range(1, 3):
			var p := _p(43 + k * 6.0, 46, 1.3 + lvl * 2.6)
			big.box(Mats.corrugated(), p, Vector3(2.5, 2.55, 9.0), colors[rng.randi_range(0, 3)])
		_solid(_p(43 + k * 6.0, 46), Vector3(2.6, 8, 9.2))
	if rng.randf() < 0.6:
		big.cylinder(Mats.chrome(), _p(48, 34), 3.2, 3.2, 8.0, 24)
		big.cylinder(Mats.chrome(), _p(48, 34, 8), 3.2, 0.4, 1.2, 24)
		big.cylinder(Mats.dark_metal(), _p(56, 34), 0.5, 0.5, 6.0, 10)
		_solid(_p(48, 34), Vector3(6.4, 9, 6.4))
	else:
		big.cylinder(Mats.brick(), _p(50, 34), 1.6, 1.0, 22.0, 18)
		big.cylinder(Mats.colored(), _p(50, 34, 20), 1.15, 1.08, 1.2, 18, Color(0.9, 0.15, 0.1))
		_solid(_p(50, 34), Vector3(3.2, 22, 3.2))
	for k in 6:
		barriers.append(xf(_p(12 + k * 4.0, 58), 0.0))
	if rng.randf() < 0.3:
		label(node, tr_key("SIGN_FACTORY"), _p(36, 33.2, 6.0), 0.0, 1.0, Color(1, 0.9, 0.6), 120.0)

func _garage_yard() -> void:
	for k in 3:
		big.box(Mats.colored(), _p(14, 16 + k * 2.2, 0.6), Vector3(1.6, 1.2, 1.4), Color(0.75, 0.15, 0.1))
		big.cylinder(Mats.dark_metal(), _p(58, 14 + k * 1.3), 0.5, 0.5, 0.35 + 0.35 * (k % 2), 14, Color(0.6, 0.6, 0.6))
	for k in 4:
		barriers.append(xf(_p(60, 24 + k * 4.0), PI / 2.0))
	lamps.append(xf(_p(36, 34), PI))
	pools.append(xf(_p(36, 30, 0.05)))

func _street_furniture() -> void:
	# Lamps with light pools on every block edge, plus trash cans and hydrants.
	for k in [20.0, 52.0]:
		var list := [
			[_p(k, 7.7), PI, Vector3(0, -0.04, -2.0)],
			[_p(k, City.CS - 7.7), 0.0, Vector3(0, -0.04, 2.0)],
			[_p(7.7, k), -PI / 2.0, Vector3(-2.0, -0.04, 0)],
			[_p(City.CS - 7.7, k), PI / 2.0, Vector3(2.0, -0.04, 0)],
		]
		for e in list:
			lamps.append(xf(e[0], e[1]))
			pools.append(xf(e[0] + e[2] + Vector3(0, 0.012, 0)))
			_solid(e[0], Vector3(0.3, 5.0, 0.3))
	cans.append(xf(_p(9.0, 24.0), 0.0))
	cans.append(xf(_p(46.0, City.CS - 8.8), 0.0))
	hydrants.append(xf(_p(City.CS - 8.0, 30.0), 0.0))
	var d := City.district(ci, cj)
	if d in ["R", "C", "M", "K"]:
		for k in [13.0, 29.0, 43.0, 59.0]:
			var p := _p(k, City.CS - 8.4)
			trees.append(xf(p, k, 0.8))
			var p2 := _p(City.CS - 8.4, k)
			trees.append(xf(p2, k * 0.7, 0.8))
	if City.is_highway(cj):
		for k in 8:
			barriers.append(xf(_p(10 + k * 7.4, 8.0), 0.0))

func _beach() -> void:
	var x0 := o.x
	var x1 := o.x + City.CS
	var z := o.z
	# Promenade, sand and boardwalk into the sea.
	_flat(Mats.plaza(), x0, z + City.ROAD, x1, z + 16.0, 0.0)
	_flat(Mats.sand(), x0, z + 16.0, x1, z + City.CS, 0.0)
	big.quad(Mats.sand(), Vector3(x0, -3.0, z + City.CS + 18.0), Vector3(x1, -3.0, z + City.CS + 18.0), Vector3(x1, 0, z + City.CS), Vector3(x0, 0, z + City.CS), Color(0.75, 0.72, 0.65))
	big.box(Mats.concrete(), Vector3((x0 + x1) * 0.5, -0.045, z + City.ROAD + 0.1), Vector3(City.CS, 0.12, 0.2), Color(1.25, 1.22, 1.18))
	for k in 6:
		palms.append(xf(Vector3(x0 + 6 + k * 12.0, 0, z + 12.5), rng.randf() * TAU, rng.randf_range(0.9, 1.15)))
		_solid(Vector3(x0 + 6 + k * 12.0, 0, z + 12.5), Vector3(0.5, 5, 0.5))
	for k in 3:
		lamps.append(xf(Vector3(x0 + 12 + k * 24.0, 0, z + 8.2), PI))
		pools.append(xf(Vector3(x0 + 12 + k * 24.0, 0.02, z + 9.5)))
		benches.append(xf(Vector3(x0 + 24 + k * 24.0 - 12.0 + 6.0, 0, z + 14.5), PI))
	for k in rng.randi_range(3, 7):
		var p := Vector3(rng.randf_range(x0 + 4, x1 - 4), 0, rng.randf_range(z + 28, z + 60))
		if p.distance_to(City.KAVEH_POS) > 6 and p.distance_to(City.PLACES.P_LIGHTHOUSE) > 16:
			umbrellas.append(xf(p, rng.randf() * TAU))
	for k in 5:
		palms.append(xf(Vector3(rng.randf_range(x0 + 4, x1 - 4), 0, rng.randf_range(z + 20, z + 34)), rng.randf() * TAU, rng.randf_range(0.7, 1.0)))
	if ci == 12:
		_lighthouse(City.PLACES.P_LIGHTHOUSE + Vector3(0, 0, 9))
	if ci == 7:
		# Fishing boat and nets beside the captain.
		var b := City.KAVEH_POS + Vector3(5, 0, 6)
		big.box(Mats.colored(), b + Vector3(0, 0.55, 0), Vector3(2.4, 0.9, 6.0), Color(0.08, 0.35, 0.5))
		big.cylinder(Mats.colored(), b + Vector3(0, 0.1, 3.0), 1.2, 1.2, 0.9, 3, Color(0.08, 0.35, 0.5))
		big.box(Mats.wood(), b + Vector3(0, 1.05, 0), Vector3(2.5, 0.12, 6.1))
		big.box(Mats.colored(), b + Vector3(0, 1.7, -1.2), Vector3(1.6, 1.2, 1.8), Color(0.92, 0.9, 0.84))
		big.cylinder(Mats.wood(), b + Vector3(0, 1.1, 0.8), 0.07, 0.05, 3.2, 8)
		_solid(b, Vector3(2.6, 2.0, 6.4))
		label(node, tr_key("D_BEACH"), City.PLACES.P_RACE + Vector3(-12, 3.0, 19), PI, 1.0, Color(0.7, 0.95, 1.0), 140.0)

func _lighthouse(p: Vector3) -> void:
	big.cylinder(Mats.stone(), p, 5.5, 5.0, 1.2, 24)
	for k in 6:
		var col := Color(0.95, 0.94, 0.9) if k % 2 == 0 else Color(0.75, 0.12, 0.1)
		big.cylinder(Mats.colored(), p + Vector3(0, 1.2 + k * 3.4, 0), 3.4 - k * 0.27, 3.4 - (k + 1) * 0.27, 3.4, 24, col, false)
	big.cylinder(Mats.dark_metal(), p + Vector3(0, 21.6, 0), 2.6, 2.6, 0.35, 24)
	for k in 10:
		var a := k * TAU / 10.0
		big.cylinder(Mats.dark_metal(), p + Vector3(cos(a) * 1.5, 21.9, sin(a) * 1.5), 0.07, 0.07, 2.0, 6)
	big.cylinder(Mats.colored(), p + Vector3(0, 23.9, 0), 2.0, 0.1, 1.6, 24, Color(0.75, 0.12, 0.1))
	big.box(Mats.wood(), p + Vector3(0, 1.6, -4.3), Vector3(1.4, 2.4, 0.5))
	_solid(p, Vector3(8, 22, 8))
	label(node, tr_key("P_LIGHTHOUSE"), p + Vector3(0, 4.4, -3.9), PI, 0.7, Color(0.1, 0.1, 0.2), 120.0)

func _commit_meshes() -> void:
	big.instance(node, true)
	if not detail.is_empty():
		detail.instance(node, false, 190.0)

func _finish() -> void:
	Props.multimesh(node, Props.tree(), trees, 230.0)
	Props.multimesh(node, Props.palm(), palms, 320.0)
	Props.multimesh(node, Props.bush(), bushes, 90.0, false)
	Props.multimesh(node, Props.street_lamp(), lamps, 220.0)
	Props.multimesh(node, Props.light_quad(11), pools, 200.0, false)
	Props.multimesh(node, Props.traffic_light(), tlights, 170.0)
	Props.multimesh(node, Props.umbrella(), umbrellas, 200.0)
	Props.multimesh(node, Props.model("painted_wooden_bench"), benches, 70.0)
	Props.multimesh(node, Props.model("metal_trash_can"), cans, 60.0)
	Props.multimesh(node, Props.model("fire_hydrant"), hydrants, 55.0, false)
	Props.multimesh(node, Props.model("concrete_road_barrier_02"), barriers, 110.0)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	for box in colliders:
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = box.size
		cs.shape = shape
		cs.position = box.get_center()
		body.add_child(cs)
	node.add_child(body)
	for box in occluders:
		var occ := OccluderInstance3D.new()
		var b := BoxOccluder3D.new()
		b.size = box.size
		occ.occluder = b
		occ.position = box.get_center()
		node.add_child(occ)

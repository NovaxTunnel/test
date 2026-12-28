class_name Buildings
extends RefCounted
## Procedural architecture: recessed windows, balconies, cornices, storefronts, curtain walls.

const WALL_TINTS := [Color(1.0, 0.95, 0.86), Color(1.0, 1.0, 1.0), Color(0.93, 0.78, 0.66), Color(0.82, 0.88, 0.92)]
const AWNING := [Color(0.75, 0.14, 0.12), Color(0.05, 0.45, 0.45), Color(0.9, 0.62, 0.08), Color(0.14, 0.25, 0.55), Color(0.18, 0.45, 0.2)]
const UP := Vector3.UP

static func _p(o: Vector3, r: Vector3, n: Vector3, u: float, v: float, d := 0.0) -> Vector3:
	return o + r * u + UP * v + n * d

static func wall(mb: MeshBuilder, mat: Material, o: Vector3, r: Vector3, n: Vector3, u0: float, u1: float, v0: float, v1: float, d := 0.0, color := Color.WHITE, ao := 1.0) -> void:
	if u1 - u0 < 0.01 or v1 - v0 < 0.01:
		return
	mb.quad(mat, _p(o, r, n, u0, v0, d), _p(o, r, n, u1, v0, d), _p(o, r, n, u1, v1, d), _p(o, r, n, u0, v1, d), color, ao)

## Oriented box in facade space.
static func fbox(mb: MeshBuilder, mat: Material, o: Vector3, r: Vector3, n: Vector3, u0: float, u1: float, v0: float, v1: float, d0: float, d1: float, color := Color.WHITE) -> void:
	var a := _p(o, r, n, u0, v0, d0)
	var b := _p(o, r, n, u1, v1, d1)
	mb.box(mat, (a + b) * 0.5, (b - a).abs(), color, 1.0, true, true)

## Opening with real depth: wall around, four reveals, glass, frame and sill.
static func window(mb: MeshBuilder, wm: Material, gm: Material, o: Vector3, r: Vector3, n: Vector3, u0: float, u1: float, v0: float, v1: float, wl: float, wr: float, wb: float, wt: float, color: Color, ao := 1.0) -> void:
	var dp := -0.24
	wall(mb, wm, o, r, n, u0, wl, v0, v1, 0.0, color, ao)
	wall(mb, wm, o, r, n, wr, u1, v0, v1, 0.0, color, ao)
	wall(mb, wm, o, r, n, wl, wr, v0, wb, 0.0, color, ao)
	wall(mb, wm, o, r, n, wl, wr, wt, v1, 0.0, color)
	var shade := color.darkened(0.25)
	mb.quad(wm, _p(o, r, n, wl, wb, 0), _p(o, r, n, wl, wb, dp), _p(o, r, n, wl, wt, dp), _p(o, r, n, wl, wt, 0), shade)
	mb.quad(wm, _p(o, r, n, wr, wb, dp), _p(o, r, n, wr, wb, 0), _p(o, r, n, wr, wt, 0), _p(o, r, n, wr, wt, dp), shade)
	mb.quad(wm, _p(o, r, n, wl, wt, dp), _p(o, r, n, wr, wt, dp), _p(o, r, n, wr, wt, 0), _p(o, r, n, wl, wt, 0), color.darkened(0.45))
	wall(mb, gm, o, r, n, wl, wr, wb, wt, dp)
	var fm := Mats.trim()
	var mid := (wl + wr) * 0.5
	wall(mb, fm, o, r, n, mid - 0.035, mid + 0.035, wb, wt, dp + 0.03)
	wall(mb, fm, o, r, n, wl, wr, wt - 0.09, wt, dp + 0.03)
	wall(mb, fm, o, r, n, wl, wl + 0.08, wb, wt, dp + 0.03)
	wall(mb, fm, o, r, n, wr - 0.08, wr, wb, wt, dp + 0.03)
	fbox(mb, fm, o, r, n, wl - 0.1, wr + 0.1, wb - 0.1, wb, dp, 0.12)

static func balcony(mb: MeshBuilder, o: Vector3, r: Vector3, n: Vector3, u0: float, u1: float, v: float) -> void:
	var concrete := Mats.concrete()
	var metal := Mats.dark_metal()
	fbox(mb, concrete, o, r, n, u0, u1, v - 0.16, v + 0.02, 0.0, 1.1)
	fbox(mb, metal, o, r, n, u0, u1, v + 1.0, v + 1.07, 1.02, 1.1)
	fbox(mb, metal, o, r, n, u0, u0 + 0.06, v + 1.0, v + 1.07, 0.0, 1.08)
	fbox(mb, metal, o, r, n, u1 - 0.06, u1, v + 1.0, v + 1.07, 0.0, 1.08)
	var u := u0 + 0.05
	while u < u1:
		wall(mb, metal, o, r, n, u, u + 0.04, v, v + 1.0, 1.07)
		u += 0.34

static func sides(rect: Rect2) -> Array:
	# [origin, right, normal, width] for north, south, west, east facades.
	var x0 := rect.position.x
	var z0 := rect.position.y
	var x1 := rect.end.x
	var z1 := rect.end.y
	return [
		[Vector3(x1, 0, z0), Vector3(-1, 0, 0), Vector3(0, 0, -1), rect.size.x],
		[Vector3(x0, 0, z1), Vector3(1, 0, 0), Vector3(0, 0, 1), rect.size.x],
		[Vector3(x0, 0, z0), Vector3(0, 0, 1), Vector3(-1, 0, 0), rect.size.y],
		[Vector3(x1, 0, z1), Vector3(0, 0, -1), Vector3(1, 0, 0), rect.size.y],
	]

static func roof(mb: MeshBuilder, rect: Rect2, h: float, rng: RandomNumberGenerator, parapet := true) -> void:
	mb.floor_rect(Mats.roof(), rect.position.x, rect.position.y, rect.end.x, rect.end.y, h)
	if parapet:
		var cx := rect.get_center().x
		var cz := rect.get_center().y
		var t := Mats.trim()
		mb.box(t, Vector3(cx, h + 0.35, rect.position.y + 0.15), Vector3(rect.size.x + 0.3, 0.7, 0.45))
		mb.box(t, Vector3(cx, h + 0.35, rect.end.y - 0.15), Vector3(rect.size.x + 0.3, 0.7, 0.45))
		mb.box(t, Vector3(rect.position.x + 0.15, h + 0.35, cz), Vector3(0.45, 0.7, rect.size.y - 0.3))
		mb.box(t, Vector3(rect.end.x - 0.15, h + 0.35, cz), Vector3(0.45, 0.7, rect.size.y - 0.3))
	for i in rng.randi_range(2, 4):
		var p := Vector3(rng.randf_range(rect.position.x + 2, rect.end.x - 2), h, rng.randf_range(rect.position.y + 2, rect.end.y - 2))
		if rng.randf() < 0.6:
			mb.box(Mats.chrome(), p + Vector3(0, 0.45, 0), Vector3(1.4, 0.9, 1.0), Color(0.8, 0.8, 0.8))
			mb.cylinder(Mats.dark_metal(), p + Vector3(0, 0.9, 0), 0.38, 0.38, 0.08, 10)
		else:
			mb.cylinder(Mats.colored(), p + Vector3(0, 0.5, 0), 0.85, 0.85, 1.5, 12, Color(0.25, 0.45, 0.6))
			mb.box(Mats.dark_metal(), p + Vector3(0, 0.25, 0), Vector3(1.4, 0.5, 1.4))

static func apartment(mb: MeshBuilder, rect: Rect2, floors: int, style: int, rng: RandomNumberGenerator) -> void:
	var fh := 3.2
	var wm: Material = [Mats.plaster(), Mats.brick(), Mats.plaster(), Mats.stone()][style]
	var tint: Color = [WALL_TINTS[0], Color.WHITE, WALL_TINTS[2], Color.WHITE][style]
	var gm := Mats.glass("glass_home", Vector2(3.4, 3.2), 0.25, 0.45)
	var h := floors * fh + 0.6
	for s in sides(rect):
		var o: Vector3 = s[0]
		var r: Vector3 = s[1]
		var n: Vector3 = s[2]
		var width: float = s[3]
		wall(mb, Mats.stone(), o, r, n, 0, width, 0, 0.6, 0.02, Color(0.7, 0.68, 0.66), 0.6)
		var bays := maxi(1, int(width / 3.4))
		var bw := width / bays
		var has_balcony := rng.randf() < 0.75
		for f in floors:
			var v0 := 0.6 + f * fh
			for b in bays:
				var u0 := b * bw
				var mid := u0 + bw * 0.5
				var door := f > 0 and has_balcony and b % 2 == 1
				window(mb, wm, gm, o, r, n, u0, u0 + bw, v0, v0 + fh, mid - 0.8, mid + 0.8, v0 + (0.05 if door else 0.9), v0 + 2.55, tint, 0.55 if f == 0 else 1.0)
				if door:
					balcony(mb, o, r, n, mid - 1.35, mid + 1.35, v0)
			fbox(mb, Mats.trim(), o, r, n, 0, width, v0 + fh - 0.12, v0 + fh + 0.04, -0.05, 0.08)
		fbox(mb, Mats.trim(), o, r, n, -0.15, width + 0.15, h - 0.25, h, -0.05, 0.3)
		# Drain pipe and entrance.
		fbox(mb, Mats.dark_metal(), o, r, n, 0.12, 0.24, 0.0, h - 0.3, 0.02, 0.14)
	var f0: Array = sides(rect)[0]
	fbox(mb, Mats.wood(), f0[0], f0[1], f0[2], f0[3] * 0.5 - 0.8, f0[3] * 0.5 + 0.8, 0.0, 2.6, 0.02, 0.1, Color(0.75, 0.55, 0.4))
	fbox(mb, Mats.concrete(), f0[0], f0[1], f0[2], f0[3] * 0.5 - 1.3, f0[3] * 0.5 + 1.3, 2.75, 2.92, 0.0, 1.0)
	roof(mb, rect, h, rng)

static func tower(mb: MeshBuilder, rect: Rect2, floors: int, style: int, rng: RandomNumberGenerator) -> void:
	var fh := 3.6
	var podium := 6.0
	var h := podium + floors * fh
	var gm: Material = [Mats.glass("tw_blue", Vector2(3.0, 3.6), 0.85, 0.35), Mats.glass("tw_dark", Vector2(3.0, 3.6), 0.65, 0.45), Mats.glass("tw_clear", Vector2(3.0, 3.6), 0.45, 0.5)][style]
	var band: Material = [Mats.chrome(), Mats.dark_metal(), Mats.trim()][style]
	var lobby := Mats.glass("lobby", Vector2(5.0, 5.0), 0.3, 0.9)
	for s in sides(rect):
		var o: Vector3 = s[0]
		var r: Vector3 = s[1]
		var n: Vector3 = s[2]
		var width: float = s[3]
		wall(mb, lobby, o, r, n, 0, width, 0.0, podium - 1.0, -0.3)
		fbox(mb, Mats.stone(), o, r, n, -0.2, width + 0.2, podium - 1.0, podium, -0.4, 0.5)
		var cols := maxi(2, int(width / 4.0))
		for c in cols + 1:
			var u := c * width / cols
			fbox(mb, Mats.stone(), o, r, n, u - 0.3, u + 0.3, 0.0, podium - 1.0, -0.35, 0.05)
		wall(mb, gm, o, r, n, 0, width, podium, h, 0.0)
		for f in floors + 1:
			var v := podium + f * fh
			fbox(mb, band, o, r, n, 0, width, v - 0.18, v + 0.1, -0.02, 0.09)
		var fins := maxi(2, int(width / 2.0))
		for c in fins + 1:
			var u := c * width / fins
			fbox(mb, band, o, r, n, u - 0.05, u + 0.05, podium, h, 0.0, 0.22 if c % 3 == 0 else 0.1)
	roof(mb, rect, h, rng)
	var c := Vector3(rect.get_center().x, h, rect.get_center().y)
	mb.box(Mats.concrete(), c + Vector3(0, 1.8, 0), Vector3(rect.size.x * 0.45, 3.6, rect.size.y * 0.45))
	mb.cylinder(Mats.chrome(), c + Vector3(0, 3.6, 0), 0.18, 0.05, 9.0, 8)
	mb.box(Mats.lamp("beacon", Color(1, 0.15, 0.1), 3.0), c + Vector3(0, 12.6, 0), Vector3(0.35, 0.35, 0.35))

static func shops(mb: MeshBuilder, rect: Rect2, floors: int, style: int, side: int, rng: RandomNumberGenerator) -> Array:
	## Returns [sign_position, yaw] for the Persian shop sign.
	var fh := 3.2
	var gf := 4.2
	var h := gf + (floors - 1) * fh + 0.3
	var wm: Material = [Mats.brick(), Mats.plaster(), Mats.plaster(), Mats.stone()][style]
	var tint: Color = [Color.WHITE, WALL_TINTS[0], WALL_TINTS[3], Color.WHITE][style]
	var gm := Mats.glass("glass_home", Vector2(3.4, 3.2), 0.25, 0.45)
	var sg := Mats.glass("shopfront", Vector2(5.2, 4.2), 0.05, 1.0, true)
	var all := sides(rect)
	var sign_info := []
	for idx in 4:
		var s: Array = all[idx]
		var o: Vector3 = s[0]
		var r: Vector3 = s[1]
		var n: Vector3 = s[2]
		var width: float = s[3]
		var front := idx == side
		if front:
			wall(mb, sg, o, r, n, 0.4, width - 0.4, 0.35, 3.0, -0.3)
			wall(mb, Mats.stone(), o, r, n, 0.0, width, 0.0, 0.35, 0.02, Color(0.6, 0.6, 0.6))
			wall(mb, wm, o, r, n, 0, width, 3.0, gf, 0.0, tint)
			for k in 5:
				var u := 0.4 + k * (width - 0.8) / 4.0
				fbox(mb, Mats.dark_metal(), o, r, n, u - 0.07, u + 0.07, 0.3, 3.05, -0.3, -0.1)
			fbox(mb, wm, o, r, n, 0.0, 0.42, 0.0, 3.05, -0.3, 0.06, tint)
			fbox(mb, wm, o, r, n, width - 0.42, width, 0.0, 3.05, -0.3, 0.06, tint)
			# Striped awning.
			var col: Color = AWNING[rng.randi_range(0, AWNING.size() - 1)]
			var u := 0.6
			var k := 0
			while u < width - 1.0:
				var c: Color = col if k % 2 == 0 else Color(0.94, 0.92, 0.86)
				mb.quad(Mats.colored(), _p(o, r, n, u, 2.75, 1.5), _p(o, r, n, u + 0.6, 2.75, 1.5), _p(o, r, n, u + 0.6, 3.15, 0.0), _p(o, r, n, u, 3.15, 0.0), c)
				mb.quad(Mats.colored(), _p(o, r, n, u + 0.6, 2.75, 1.5), _p(o, r, n, u, 2.75, 1.5), _p(o, r, n, u, 3.15, 0.0), _p(o, r, n, u + 0.6, 3.15, 0.0), c.darkened(0.3))
				wall(mb, Mats.colored(), o, r, n, u, u + 0.6, 2.55, 2.75, 1.5, c)
				u += 0.6
				k += 1
			fbox(mb, Mats.gloss(), o, r, n, 1.5, width - 1.5, 3.3, 4.1, 0.0, 0.14, col.darkened(0.35))
			sign_info = [_p(o, r, n, width * 0.5, 3.7, 0.18), atan2(n.x, n.z)]
		else:
			wall(mb, wm, o, r, n, 0, width, 0.0, gf, 0.0, tint, 0.6)
		var bays := maxi(1, int(width / 3.4))
		var bw := width / bays
		for f in floors - 1:
			var v0 := gf + f * fh
			for b in bays:
				var u0 := b * bw
				var mid := u0 + bw * 0.5
				window(mb, wm, gm, o, r, n, u0, u0 + bw, v0, v0 + fh, mid - 0.75, mid + 0.75, v0 + 0.85, v0 + 2.55, tint)
		wall(mb, wm, o, r, n, 0, width, gf + (floors - 1) * fh, h, 0.0, tint)
		fbox(mb, Mats.trim(), o, r, n, -0.12, width + 0.12, h - 0.22, h, -0.05, 0.24)
		fbox(mb, Mats.trim(), o, r, n, 0, width, gf - 0.1, gf + 0.08, -0.05, 0.1)
	roof(mb, rect, h, rng)
	return sign_info

static func warehouse(mb: MeshBuilder, rect: Rect2, style: int, rng: RandomNumberGenerator) -> void:
	var h := 7.5 + style
	var tint: Color = [Color(0.75, 0.82, 0.9), Color(0.95, 0.85, 0.7), Color(0.72, 0.8, 0.72)][style]
	var gm := Mats.glass("glass_factory", Vector2(4.0, 3.0), 0.5, 0.2)
	for s in sides(rect):
		var o: Vector3 = s[0]
		var r: Vector3 = s[1]
		var n: Vector3 = s[2]
		var width: float = s[3]
		wall(mb, Mats.concrete(), o, r, n, 0, width, 0, 1.4, 0.05, Color.WHITE, 0.6)
		wall(mb, Mats.corrugated(), o, r, n, 0, width, 1.4, h - 2.2, 0.0, tint)
		var k := 0.0
		while k + 4.0 <= width:
			window(mb, Mats.corrugated(), gm, o, r, n, k, k + 4.0, h - 2.2, h, k + 0.6, k + 3.4, h - 1.8, h - 0.6, tint)
			k += 4.0
		wall(mb, Mats.corrugated(), o, r, n, k, width, h - 2.2, h, 0.0, tint)
	var f0: Array = sides(rect)[1]
	for k in 2:
		var u: float = f0[3] * (0.3 + 0.4 * k)
		fbox(mb, Mats.corrugated(), f0[0], f0[1], f0[2], u - 2.2, u + 2.2, 0.0, 4.2, 0.0, 0.08, Color(0.45, 0.48, 0.52))
		fbox(mb, Mats.colored(), f0[0], f0[1], f0[2], u - 2.4, u + 2.4, 4.2, 4.5, 0.0, 0.2, Color(0.9, 0.7, 0.1))
	# Gabled roof.
	var x0 := rect.position.x
	var x1 := rect.end.x
	var z0 := rect.position.y
	var z1 := rect.end.y
	var zm := (z0 + z1) * 0.5
	var rm := Mats.corrugated()
	mb.quad(rm, Vector3(x0, h, z1), Vector3(x1, h, z1), Vector3(x1, h + 2.4, zm), Vector3(x0, h + 2.4, zm), Color(0.7, 0.45, 0.4))
	mb.quad(rm, Vector3(x1, h, z0), Vector3(x0, h, z0), Vector3(x0, h + 2.4, zm), Vector3(x1, h + 2.4, zm), Color(0.7, 0.45, 0.4))
	for x in [x0, x1]:
		var a := Vector3(x, h, z1 if x == x1 else z0)
		var b := Vector3(x, h, z0 if x == x1 else z1)
		var t := Vector3(x, h + 2.4, zm)
		mb.quad(rm, a, b, t, t, tint)
	for i in 3:
		mb.cylinder(Mats.chrome(), Vector3(lerpf(x0 + 4, x1 - 4, i / 2.0), h + 2.2, zm), 0.6, 0.6, 1.0, 10)

## Walk-in café with real furnished interior. Front faces north (-Z).
static func cafe(mb: MeshBuilder, rect: Rect2, colliders: Array) -> Array:
	var x0 := rect.position.x
	var x1 := rect.end.x
	var z0 := rect.position.y
	var z1 := rect.end.y
	var cx := rect.get_center().x
	var h := 4.2
	var t := 0.3
	var brick := Mats.brick()
	var wall_boxes := [
		[Vector3(x0 + t * 0.5, h * 0.5, (z0 + z1) * 0.5), Vector3(t, h, rect.size.y)],
		[Vector3(x1 - t * 0.5, h * 0.5, (z0 + z1) * 0.5), Vector3(t, h, rect.size.y)],
		[Vector3(cx, h * 0.5, z1 - t * 0.5), Vector3(rect.size.x, h, t)],
		[Vector3(x0 + 2.4, h * 0.5, z0 + t * 0.5), Vector3(4.8, h, t)],
		[Vector3(x1 - 2.4, h * 0.5, z0 + t * 0.5), Vector3(4.8, h, t)],
	]
	for w in wall_boxes:
		mb.box(brick, w[0], w[1], Color(1.0, 0.95, 0.9))
		colliders.append(AABB(w[0] - w[1] * 0.5, w[1]))
	mb.box(Mats.plaster(), Vector3(cx, h + 0.6, (z0 + z1) * 0.5), Vector3(rect.size.x + 0.2, 1.2, rect.size.y + 0.2), Color(1, 0.9, 0.75), 1.0, true, true)
	mb.floor_rect(Mats.wood(), x0 + t, z0, x1 - t, z1 - t, 0.02, Color(0.85, 0.7, 0.55))
	# Counter, shelves with cups, tables, chairs, warm lamps.
	mb.box(Mats.wood(), Vector3(cx + 2.5, 0.55, z1 - 2.6), Vector3(7.0, 1.1, 0.9), Color(0.7, 0.45, 0.3))
	mb.box(Mats.stone(), Vector3(cx + 2.5, 1.14, z1 - 2.6), Vector3(7.2, 0.08, 1.05))
	colliders.append(AABB(Vector3(cx - 1.0, 0, z1 - 3.1), Vector3(7.0, 1.2, 1.0)))
	mb.cylinder(Mats.chrome(), Vector3(cx + 1.0, 1.18, z1 - 2.6), 0.22, 0.18, 0.55, 14)
	for s in 3:
		var y := 1.5 + s * 0.6
		mb.box(Mats.wood(), Vector3(cx + 2.5, y, z1 - 0.55), Vector3(7.0, 0.06, 0.4))
		for k in 16:
			var col: Color = [Color(0.9, 0.9, 0.85), Color(0.1, 0.45, 0.5), Color(0.75, 0.3, 0.15)][(k + s) % 3]
			mb.cylinder(Mats.gloss(), Vector3(cx - 0.8 + k * 0.43, y + 0.03, z1 - 0.55), 0.09, 0.11, 0.2 + 0.08 * ((k * 7 + s) % 3), 8, col)
	for tx in [x0 + 2.8, cx - 3.0, x0 + 3.0]:
		var tz: float = z0 + (3.0 if tx != x0 + 3.0 else 8.0)
		var p := Vector3(tx, 0, tz)
		mb.cylinder(Mats.dark_metal(), p, 0.28, 0.05, 0.74, 10)
		mb.cylinder(Mats.wood(), p + Vector3(0, 0.74, 0), 0.62, 0.62, 0.05, 18)
		mb.cylinder(Mats.gloss(), p + Vector3(0.15, 0.79, 0.1), 0.05, 0.065, 0.1, 10, Color(0.95, 0.9, 0.85))
		for sx in [-1.0, 1.0]:
			var c: Vector3 = p + Vector3(sx * 0.95, 0, 0)
			mb.box(Mats.wood(), c + Vector3(0, 0.46, 0), Vector3(0.45, 0.06, 0.45))
			mb.box(Mats.wood(), c + Vector3(sx * 0.21, 0.75, 0), Vector3(0.05, 0.55, 0.45))
			for lx in [-0.18, 0.18]:
				for lz in [-0.18, 0.18]:
					mb.box(Mats.dark_metal(), c + Vector3(lx, 0.23, lz), Vector3(0.04, 0.46, 0.04))
	var bulb := Mats.lamp("warmbulb", Color(1.0, 0.78, 0.45), 2.5)
	for k in 4:
		var p := Vector3(x0 + 2.5 + k * 3.8, 3.2, z0 + 4.0)
		mb.box(Mats.dark_metal(), p + Vector3(0, 0.5, 0), Vector3(0.02, 1.0, 0.02))
		mb.cylinder(Mats.colored(), p, 0.32, 0.08, 0.24, 14, Color(0.05, 0.35, 0.38))
		mb.box(bulb, p + Vector3(0, -0.03, 0), Vector3(0.14, 0.1, 0.14))
	# Framed Persian-blue tile panel on the back wall.
	for a in 9:
		for b in 5:
			var col := Color(0.05, 0.42, 0.55) if (a + b) % 2 == 0 else Color(0.9, 0.86, 0.75)
			mb.box(Mats.gloss(), Vector3(x0 + 1.2 + a * 0.32, 1.4 + b * 0.32, z1 - 0.32), Vector3(0.3, 0.3, 0.03), col)
	mb.box(Mats.gloss(), Vector3(cx, 3.75, z0 - 0.05), Vector3(8.0, 0.8, 0.12), Color(0.05, 0.3, 0.33))
	return [Vector3(cx, 3.75, z0 - 0.14), PI]

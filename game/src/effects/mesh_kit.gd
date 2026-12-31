class_name MeshKit
extends RefCounted
## Builds smooth, vertex-coloured meshes from primitives and merges them into
## one surface, keeping draw calls low.

var verts := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()

func _v(p: Vector3, n: Vector3, c: Color) -> int:
	verts.append(p)
	normals.append(n)
	colors.append(c)
	return verts.size() - 1

func _tri(a: int, b: int, c: int) -> void:
	# Godot front faces are clockwise: flip if the winding disagrees with the normals.
	var face := (verts[b] - verts[a]).cross(verts[c] - verts[a])
	if face.length_squared() < 0.000000001:
		return
	if face.dot(normals[a] + normals[b] + normals[c]) > 0.0:
		indices.append_array(PackedInt32Array([a, c, b]))
	else:
		indices.append_array(PackedInt32Array([a, b, c]))

func ellipsoid(center: Vector3, r: Vector3, color: Color, rot := Basis.IDENTITY, rings := 10, segs := 16, belly: Variant = null) -> MeshKit:
	var start := verts.size()
	for i in rings + 1:
		var th := PI * i / rings
		for j in segs + 1:
			var ph := TAU * j / segs
			var u := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
			var c := color
			if belly != null:
				var f := smoothstep(0.15, 0.75, u.z * 0.75 - u.y * 0.65)
				c = color.lerp(belly, f)
			_v(center + rot * (u * r), (rot * Vector3(u.x / r.x, u.y / r.y, u.z / r.z)).normalized(), c)
	for i in rings:
		for j in segs:
			var a := start + i * (segs + 1) + j
			var b := a + segs + 1
			_tri(a, b, a + 1)
			_tri(a + 1, b, b + 1)
	return self

## Tube along a path with a radius per point; ends are rounded.
func tube(points: Array, radii: Array, color: Color, segs := 9, end_color: Variant = null) -> MeshKit:
	var start := verts.size()
	var n := points.size()
	var side := Vector3.RIGHT
	for i in n:
		var dir: Vector3 = (points[mini(i + 1, n - 1)] - points[maxi(i - 1, 0)]).normalized()
		if absf(dir.dot(side)) > 0.95:
			side = Vector3.UP
		var x := dir.cross(side).normalized()
		var y := dir.cross(x).normalized()
		var c := color
		if end_color != null:
			c = color.lerp(end_color, float(i) / (n - 1))
		for j in segs + 1:
			var a := TAU * j / segs
			var nrm := x * cos(a) + y * sin(a)
			_v(points[i] + nrm * radii[i], nrm, c)
	for i in n - 1:
		for j in segs:
			var a := start + i * (segs + 1) + j
			var b := a + segs + 1
			_tri(a, b, a + 1)
			_tri(a + 1, b, b + 1)
	ellipsoid(points[0], Vector3.ONE * radii[0], color, Basis.IDENTITY, 5, segs)
	ellipsoid(points[n - 1], Vector3.ONE * radii[n - 1], color if end_color == null else end_color, Basis.IDENTITY, 5, segs)
	return self

func cone(base: Vector3, tip: Vector3, radius: float, color: Color, segs := 10, tip_color: Variant = null) -> MeshKit:
	var dir := (tip - base).normalized()
	var x := dir.cross(Vector3.RIGHT if absf(dir.x) < 0.9 else Vector3.UP).normalized()
	var y := dir.cross(x).normalized()
	var length := base.distance_to(tip)
	var tc: Color = color if tip_color == null else tip_color
	for j in segs:
		var a0 := TAU * j / segs
		var a1 := TAU * (j + 1) / segs
		var r0 := x * cos(a0) + y * sin(a0)
		var r1 := x * cos(a1) + y * sin(a1)
		var n0 := (r0 * length + dir * radius).normalized()
		var n1 := (r1 * length + dir * radius).normalized()
		var i0 := _v(base + r0 * radius, n0, color)
		var i1 := _v(base + r1 * radius, n1, color)
		var i2 := _v(tip, (n0 + n1).normalized(), tc)
		_tri(i0, i1, i2)
		var c0 := _v(base + r0 * radius, -dir, color)
		var c1 := _v(base + r1 * radius, -dir, color)
		var c2 := _v(base, -dir, color)
		_tri(c0, c1, c2)
	return self

## Flat-shaded faceted gem.
func crystal(base: Vector3, tip: Vector3, radius: float, color: Color, sides := 5) -> MeshKit:
	var dir := (tip - base).normalized()
	var x := dir.cross(Vector3.RIGHT if absf(dir.x) < 0.9 else Vector3.UP).normalized()
	var y := dir.cross(x).normalized()
	var mid := base.lerp(tip, 0.62)
	for j in sides:
		var a0 := TAU * j / sides
		var a1 := TAU * (j + 1) / sides
		var p0 := (x * cos(a0) + y * sin(a0)) * radius
		var p1 := (x * cos(a1) + y * sin(a1)) * radius
		facet(base + p0 * 0.7, base + p1 * 0.7, mid + p1, color.darkened(0.12), (p0 + p1) * 0.5)
		facet(base + p0 * 0.7, mid + p1, mid + p0, color, (p0 + p1) * 0.5)
		facet(mid + p0, mid + p1, tip, color.lightened(0.28), (p0 + p1) * 0.5 + dir * radius)
	return self

func facet(a: Vector3, b: Vector3, c: Vector3, color: Color, out: Vector3) -> MeshKit:
	var n := (b - a).cross(c - a).normalized()
	if n.dot(out) < 0.0:
		n = -n
	_tri(_v(a, n, color), _v(b, n, color), _v(c, n, color))
	return self

## Double-sided convex polygon (wings, fins, leaves).
func fan(points: Array, color: Color, edge: Variant = null) -> MeshKit:
	var n: Vector3 = (points[1] - points[0]).cross(points[2] - points[0]).normalized()
	var ec: Color = color if edge == null else edge
	for s in [1.0, -1.0]:
		var nn: Vector3 = n * s
		var off: Vector3 = nn * 0.012
		var root := _v(points[0] + off, nn, color)
		var prev := _v(points[1] + off, nn, ec)
		for i in range(2, points.size()):
			var cur := _v(points[i] + off, nn, ec)
			_tri(root, prev, cur)
			prev = cur
	return self

func box(center: Vector3, size: Vector3, color: Color, rot := Basis.IDENTITY) -> MeshKit:
	var h := size * 0.5
	for axis in 3:
		for s in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = s
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			var v := Vector3.ZERO
			v[(axis + 2) % 3] = 1.0
			var q := []
			for p in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				q.append(_v(center + rot * ((n + u * p[0] + v * p[1]) * h), rot * n, color))
			_tri(q[0], q[1], q[2])
			_tri(q[0], q[2], q[3])
	return self

func build() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if verts.is_empty():
		return mesh
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = normals
	arr[Mesh.ARRAY_COLOR] = colors
	arr[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh

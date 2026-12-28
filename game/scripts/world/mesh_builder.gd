class_name MeshBuilder
extends RefCounted
## Accumulates geometry per material and bakes one ArrayMesh (efficient batching).

var groups := {}

func _group(mat: Material) -> Array:
	if not groups.has(mat):
		groups[mat] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedColorArray(), PackedFloat32Array(), PackedInt32Array()]
	return groups[mat]

## Quad given counter-clockwise (as seen from the front): bottom-left, bottom-right, top-right, top-left.
func quad(mat: Material, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color := Color.WHITE, ao := 1.0, uv_offset := Vector2.ZERO) -> void:
	var g := _group(mat)
	var v: PackedVector3Array = g[0]
	var base := v.size()
	var normal := (b - a).cross(d - a).normalized()
	var tangent := (b - a).normalized()
	var up := normal.cross(tangent)
	for p in [a, b, c, d]:
		v.append(p)
		g[1].append(normal)
		g[2].append(uv_offset + Vector2((p - a).dot(tangent), -(p - a).dot(up)))
		g[4].append_array([tangent.x, tangent.y, tangent.z, 1.0])
	var low := Color(color.r * ao, color.g * ao, color.b * ao, color.a)
	g[3].append_array([low, low, color, color])
	g[5].append_array([base, base + 2, base + 1, base, base + 3, base + 2])
	g[0] = v

## Horizontal rectangle facing up, UVs in world metres.
func floor_rect(mat: Material, x0: float, z0: float, x1: float, z1: float, y: float, color := Color.WHITE) -> void:
	quad(mat, Vector3(x0, y, z1), Vector3(x1, y, z1), Vector3(x1, y, z0), Vector3(x0, y, z0), color, 1.0, Vector2(x0, z1))

func box(mat: Material, center: Vector3, size: Vector3, color := Color.WHITE, ao := 1.0, top := true, bottom := false) -> void:
	var h := size * 0.5
	var x0 := center.x - h.x
	var x1 := center.x + h.x
	var y0 := center.y - h.y
	var y1 := center.y + h.y
	var z0 := center.z - h.z
	var z1 := center.z + h.z
	quad(mat, Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1), color, ao)
	quad(mat, Vector3(x1, y0, z0), Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x1, y1, z0), color, ao)
	quad(mat, Vector3(x1, y0, z1), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), color, ao)
	quad(mat, Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x0, y1, z0), color, ao)
	if top:
		quad(mat, Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x0, y1, z0), color)
	if bottom:
		quad(mat, Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x0, y0, z1), color)

## Tapered cylinder / cone with smooth normals.
func cylinder(mat: Material, base_pos: Vector3, r0: float, r1: float, height: float, sides := 10, color := Color.WHITE, cap := true) -> void:
	var g := _group(mat)
	var base: int = g[0].size()
	for i in sides + 1:
		var ang := TAU * i / sides
		var n := Vector3(cos(ang), 0, sin(ang))
		for k in 2:
			var r := r0 if k == 0 else r1
			g[0].append(base_pos + n * r + Vector3(0, height * k, 0))
			g[1].append(n)
			g[2].append(Vector2(float(i) / sides * TAU * maxf(r0, 0.3), -height * k))
			g[3].append(color)
			g[4].append_array([-n.z, 0.0, n.x, 1.0])
	for i in sides:
		var a := base + i * 2
		g[5].append_array([a, a + 2, a + 3, a, a + 3, a + 1])
	if cap and r1 > 0.01:
		var c: int = g[0].size()
		var top := base_pos + Vector3(0, height, 0)
		g[0].append(top)
		g[1].append(Vector3.UP)
		g[2].append(Vector2.ZERO)
		g[3].append(color)
		g[4].append_array([1.0, 0.0, 0.0, 1.0])
		for i in sides + 1:
			var ang := TAU * i / sides
			g[0].append(top + Vector3(cos(ang), 0, sin(ang)) * r1)
			g[1].append(Vector3.UP)
			g[2].append(Vector2(cos(ang), sin(ang)) * r1)
			g[3].append(color)
			g[4].append_array([1.0, 0.0, 0.0, 1.0])
		for i in sides:
			g[5].append_array([c, c + 1 + i, c + 2 + i])

## Double-sided vertical card (foliage).
func card(mat: Material, center: Vector3, width: float, height: float, yaw: float, tilt := 0.0, color := Color.WHITE) -> void:
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt)
	var r := basis.x * width * 0.5
	var u := basis.y * height * 0.5
	var g := _group(mat)
	var base: int = g[0].size()
	var pts := [center - r - u, center + r - u, center + r + u, center - r + u]
	var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
	for i in 4:
		g[0].append(pts[i])
		g[1].append((basis.z + Vector3.UP).normalized())
		g[2].append(uvs[i])
		g[3].append(color)
		g[4].append_array([basis.x.x, basis.x.y, basis.x.z, 1.0])
	g[5].append_array([base, base + 2, base + 1, base, base + 3, base + 2])

func is_empty() -> bool:
	return groups.is_empty()

func build() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for mat in groups.keys():
		var g: Array = groups[mat]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = g[0]
		arrays[Mesh.ARRAY_NORMAL] = g[1]
		arrays[Mesh.ARRAY_TEX_UV] = g[2]
		arrays[Mesh.ARRAY_COLOR] = g[3]
		arrays[Mesh.ARRAY_TANGENT] = g[4]
		arrays[Mesh.ARRAY_INDEX] = g[5]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
	return mesh

func instance(parent: Node3D, shadows := true, range_end := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = build()
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if range_end > 0.0:
		mi.visibility_range_end = range_end
		mi.visibility_range_end_margin = 10.0
	parent.add_child(mi)
	return mi

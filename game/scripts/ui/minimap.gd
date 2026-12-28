class_name Minimap
extends Control
## Rotating mini-map (HUD) and full north-up city map (phone).

var world: GameWorld
var full := false

const COLORS := {"R": Color(0.36, 0.4, 0.3), "D": Color(0.33, 0.38, 0.5), "C": Color(0.5, 0.4, 0.3), "I": Color(0.34, 0.33, 0.33),
	"P": Color(0.16, 0.45, 0.22), "G": Color(0.55, 0.2, 0.18), "K": Color(0.3, 0.3, 0.36), "B": Color(0.75, 0.64, 0.42), "M": Color(0.55, 0.42, 0.14)}

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout_direction = Control.LAYOUT_DIRECTION_LTR

func _process(_d: float) -> void:
	if is_visible_in_tree():
		queue_redraw()

func _draw() -> void:
	if world == null:
		return
	var me := world.focus_position()
	var scale_ := (size.y / (City.HALF * 2.0 + 40.0)) if full else size.x / 190.0
	var rot := 0.0 if full else world.camera.yaw
	var center := size * 0.5
	var origin := Vector3.ZERO if full else me
	var to_map := func(p: Vector3) -> Vector2:
		return center + Vector2(p.x - origin.x, p.z - origin.z).rotated(rot) * scale_
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.09, 0.14, 0.92))
	draw_set_transform_matrix(Transform2D(rot, center) * Transform2D(0.0, -Vector2(origin.x, origin.z) * scale_).scaled(Vector2.ONE))
	var s := scale_
	draw_rect(Rect2(Vector2(-City.HALF - 7, -City.HALF - 7) * s, Vector2(City.HALF * 2 + 14, City.COAST_Z + City.HALF + 14) * s), Color(0.62, 0.65, 0.7))
	draw_rect(Rect2(Vector2(-900, City.HALF) * s, Vector2(1800, 400) * s), Color(0.05, 0.3, 0.45))
	for j in City.N:
		for i in City.N:
			var o := City.origin(i, j)
			if not full and Vector2(o.x + 36 - me.x, o.z + 36 - me.z).length() > 200.0:
				continue
			var d := City.district(i, j)
			var inset := 7.0
			draw_rect(Rect2(Vector2(o.x + inset, o.z + inset) * s, Vector2.ONE * (City.CS - inset * 2.0) * s), COLORS[d])
	draw_set_transform_matrix(Transform2D.IDENTITY)
	var font := UI.font("Bold")
	if full:
		var labels := {"D_DOWNTOWN": Vector3(-20, 0, -130), "D_RESIDENTIAL": Vector3(-360, 0, -360), "D_INDUSTRIAL": Vector3(300, 0, -400),
			"D_COMMERCIAL": Vector3(-380, 0, -110), "D_PARK": Vector3(0, 0, 290), "D_BEACH": Vector3(-200, 0, 470)}
		for k in labels:
			draw_string_outline(font, to_map.call(labels[k]) - Vector2(100, 0), tr(k), HORIZONTAL_ALIGNMENT_CENTER, 200, 17, 6, Color(0, 0, 0, 0.8))
			draw_string(font, to_map.call(labels[k]) - Vector2(100, 0), tr(k), HORIZONTAL_ALIGNMENT_CENTER, 200, 17, Color.WHITE)
	for k in City.PLACES:
		var p: Vector2 = to_map.call(City.PLACES[k])
		draw_circle(p, 5.0, UI.ACCENT)
		if full:
			draw_string_outline(font, p + Vector2(-80, 18 if k == "P_SHOP" else -8), tr(k), HORIZONTAL_ALIGNMENT_CENTER, 160, 14, 5, Color(0, 0, 0, 0.85))
			draw_string(font, p + Vector2(-80, 18 if k == "P_SHOP" else -8), tr(k), HORIZONTAL_ALIGNMENT_CENTER, 160, 14, Color(0.8, 1, 1))
	for g in City.gas_points():
		draw_rect(Rect2(to_map.call(g) - Vector2(4, 4), Vector2(8, 8)), Color(1.0, 0.3, 0.25))
	for t in world.missions.targets():
		var p: Vector2 = to_map.call(t)
		if not full:
			p = p.clamp(Vector2(10, 10), size - Vector2(10, 10))
		draw_circle(p, 9.0, Color.BLACK)
		draw_circle(p, 7.0, UI.GOLD)
	var car_p: Vector2 = to_map.call(world.car.global_position)
	if not world.in_car:
		draw_circle(car_p, 6.0, Color(1.0, 0.25, 0.2))
	var heading: float = world.car.yaw if world.in_car else world.player.yaw
	var fwd := Vector2(sin(heading), cos(heading)).rotated(rot)
	var side := Vector2(-fwd.y, fwd.x)
	var mp: Vector2 = to_map.call(me)
	draw_colored_polygon(PackedVector2Array([mp + fwd * 13, mp - fwd * 8 + side * 8, mp - fwd * 3, mp - fwd * 8 - side * 8]), Color.WHITE)
	if not full:
		var north := center + Vector2(0, -1).rotated(rot) * (size.x * 0.42)
		draw_circle(north, 12, UI.INK)
		draw_string(font, north + Vector2(-12, 6), "ش", HORIZONTAL_ALIGNMENT_CENTER, 24, 16, UI.GOLD)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.4, 0.9, 0.9, 0.5), false, 3.0)

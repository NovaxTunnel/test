class_name MapPreview
extends Control
## Illustrated arena thumbnail. Draws recognizable scenery instead of abstract marker dots.

var arena_id := "forest"

func _ready() -> void:
	custom_minimum_size = Vector2(260, 170)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	queue_redraw()

func _draw() -> void:
	var a := ArenaDefs.get_def(arena_id)
	var w := size.x
	var h := size.y
	var ground_y := h * 0.68
	draw_rect(Rect2(Vector2.ZERO, size), a.sky)
	# Distant atmospheric layers.
	draw_rect(Rect2(0, ground_y - 22, w, h - ground_y + 22), a.horizon.darkened(0.18))
	var far := PackedVector2Array([Vector2(0, ground_y + 5), Vector2(w * 0.18, ground_y - 20), Vector2(w * 0.38, ground_y + 2), Vector2(w * 0.62, ground_y - 25), Vector2(w * 0.82, ground_y - 3), Vector2(w, ground_y - 18), Vector2(w, h), Vector2(0, h)])
	draw_colored_polygon(far, a.a.darkened(0.12))
	# Arena platform and foreground.
	draw_ellipse(Rect2(w * 0.08, h * 0.56, w * 0.84, h * 0.37), a.b)
	draw_arc(Vector2(w * 0.5, h * 0.745), w * 0.42, PI, TAU, 48, a.c.lightened(0.15), 3.0, true)
	var center := Vector2(w * 0.5, h * 0.73)
	match arena_id:
		"forest":
			_tree(Vector2(w * 0.18, ground_y + 8), 0.78, Color(0.15, 0.38, 0.16))
			_tree(Vector2(w * 0.82, ground_y + 2), 0.95, Color(0.18, 0.44, 0.18))
			_mushroom(Vector2(w * 0.36, h * 0.72), 0.7)
			_mushroom(Vector2(w * 0.68, h * 0.7), 0.55)
		"frozen":
			_pine(Vector2(w * 0.2, ground_y + 8), 0.85)
			_pine(Vector2(w * 0.8, ground_y + 6), 1.0)
			_crystal(Vector2(w * 0.5, h * 0.68), 0.9, Color(0.68, 0.9, 1.0))
		"volcano":
			_mountain(Vector2(w * 0.5, ground_y + 5), 0.9, Color(0.25, 0.12, 0.13))
			draw_arc(Vector2(w * 0.5, h * 0.54), 17, PI, TAU, 24, Color(1.0, 0.45, 0.05), 5.0)
		"temple":
			_pillar(Vector2(w * 0.22, ground_y + 12), 0.8)
			_pillar(Vector2(w * 0.78, ground_y + 12), 0.9)
			draw_rect(Rect2(w * 0.36, h * 0.42, w * 0.28, 10), a.c)
		"crystal":
			_crystal(Vector2(w * 0.25, h * 0.7), 0.8, Color(0.45, 0.9, 1.0))
			_crystal(Vector2(w * 0.5, h * 0.65), 1.25, Color(0.8, 0.55, 1.0))
			_crystal(Vector2(w * 0.76, h * 0.7), 0.9, Color(0.4, 0.8, 1.0))
		"sky":
			_cloud(Vector2(w * 0.2, h * 0.35))
			_cloud(Vector2(w * 0.78, h * 0.28))
			var island := PackedVector2Array([Vector2(w*0.34,h*0.55),Vector2(w*0.66,h*0.55),Vector2(w*0.57,h*0.67),Vector2(w*0.43,h*0.67)])
			draw_colored_polygon(island, Color(0.36,0.52,0.3))
			_tree(Vector2(w*0.5,h*0.55),0.45,Color(0.18,0.42,0.2))
		"underwater":
			for x in [0.2, 0.5, 0.8]:
				_coral(Vector2(w*x, h*0.75), 0.8)
			for i in 5:
				draw_circle(Vector2(w*(0.25+i*0.12), h*(0.28+(i%2)*0.12)), 4+i%3, Color(0.7,0.95,1.0,0.65))
		"shadow":
			_tree(Vector2(w * 0.2, ground_y + 8), 0.95, Color(0.13, 0.09, 0.2), true)
			_tree(Vector2(w * 0.8, ground_y + 8), 0.85, Color(0.13, 0.09, 0.2), true)
			draw_circle(Vector2(w * 0.76, h * 0.2), 16, Color(0.75, 0.55, 0.95))
		"gardens":
			_tree(Vector2(w * 0.2, ground_y + 8), 0.85, Color(0.25, 0.5, 0.24))
			_tree(Vector2(w * 0.8, ground_y + 8), 0.85, Color(0.25, 0.5, 0.24))
			for i in 7:
				draw_circle(Vector2(w*(0.3+i*0.055), h*(0.35+(i%3)*0.07)), 5, Color(1.0,0.65,0.82))
		"desert":
			_cactus(Vector2(w * 0.22, ground_y + 5))
			_pillar(Vector2(w * 0.78, ground_y + 8), 0.75)
		"castle":
			_castle(Vector2(w * 0.5, h * 0.58))
		"cosmic":
			for i in 18:
				var p := Vector2(fposmod(float(i)*47.0,w), fposmod(float(i)*29.0,h*0.58))
				draw_circle(p, 1.5 + float(i%3), Color(0.9,0.88,1.0))
			draw_circle(Vector2(w*0.72,h*0.3), 19, Color(0.55,0.4,0.9))
			draw_arc(Vector2(w*0.72,h*0.3), 28, -0.3, PI+0.3, 40, Color(0.95,0.75,0.55), 4.0)
	# Small center platform highlight.
	draw_circle(center, 4.0, a.c.lightened(0.25))

func _tree(p: Vector2, s: float, leaf: Color, dead := false) -> void:
	draw_rect(Rect2(p.x-4*s,p.y-28*s,8*s,30*s), Color(0.32,0.2,0.14))
	if dead:
		draw_line(p+Vector2(0,-18*s),p+Vector2(-16*s,-36*s),leaf,4*s)
		draw_line(p+Vector2(0,-23*s),p+Vector2(15*s,-42*s),leaf,4*s)
	else:
		draw_circle(p+Vector2(0,-39*s),19*s,leaf)
		draw_circle(p+Vector2(-12*s,-31*s),12*s,leaf.lightened(0.12))
		draw_circle(p+Vector2(12*s,-31*s),12*s,leaf.darkened(0.08))

func _pine(p: Vector2, s: float) -> void:
	for i in 3:
		var y := p.y - float(i)*13*s
		var poly := PackedVector2Array([Vector2(p.x,y-27*s),Vector2(p.x-18*s,y+5*s),Vector2(p.x+18*s,y+5*s)])
		draw_colored_polygon(poly,Color(0.25,0.48,0.62))
	draw_rect(Rect2(p.x-3*s,p.y-5*s,6*s,10*s),Color(0.35,0.25,0.2))

func _mushroom(p: Vector2, s: float) -> void:
	draw_rect(Rect2(p.x-3*s,p.y-15*s,6*s,15*s),Color(0.95,0.88,0.72))
	_oval(Rect2(p.x-15*s,p.y-26*s,30*s,17*s),Color(0.88,0.25,0.35))

func _crystal(p: Vector2, s: float, c: Color) -> void:
	var poly := PackedVector2Array([p+Vector2(0,-42*s),p+Vector2(13*s,-18*s),p+Vector2(9*s,0),p+Vector2(-10*s,0),p+Vector2(-14*s,-18*s)])
	draw_colored_polygon(poly,c)
	draw_line(p+Vector2(0,-37*s),p+Vector2(-5*s,-5*s),Color(1,1,1,0.7),2.0)

func _pillar(p: Vector2, s: float) -> void:
	draw_rect(Rect2(p.x-9*s,p.y-42*s,18*s,42*s),Color(0.62,0.57,0.47))
	draw_rect(Rect2(p.x-13*s,p.y-46*s,26*s,7*s),Color(0.78,0.7,0.55))
	draw_rect(Rect2(p.x-13*s,p.y-5*s,26*s,7*s),Color(0.5,0.45,0.38))

func _mountain(p: Vector2, s: float, c: Color) -> void:
	var poly := PackedVector2Array([p+Vector2(-65*s,30*s),p+Vector2(0,-65*s),p+Vector2(65*s,30*s)])
	draw_colored_polygon(poly,c)
	draw_colored_polygon(PackedVector2Array([p+Vector2(0,-65*s),p+Vector2(-17*s,-40*s),p+Vector2(12*s,-42*s)]),Color(1.0,0.45,0.12))

func _cloud(p: Vector2) -> void:
	_oval(Rect2(p.x-30,p.y-8,60,20),Color(0.95,0.98,1.0,0.85))
	draw_circle(p+Vector2(-12,-5),12,Color(0.95,0.98,1.0,0.9))
	draw_circle(p+Vector2(8,-9),15,Color(0.95,0.98,1.0,0.9))

func _coral(p: Vector2, s: float) -> void:
	var c := Color(1.0,0.42,0.55)
	draw_line(p,p+Vector2(-8*s,-30*s),c,5*s)
	draw_line(p+Vector2(-5*s,-16*s),p+Vector2(-22*s,-28*s),c,4*s)
	draw_line(p+Vector2(0,-12*s),p+Vector2(16*s,-34*s),c,5*s)

func _cactus(p: Vector2) -> void:
	var c := Color(0.22,0.55,0.3)
	draw_rect(Rect2(p.x-6,p.y-39,12,39),c)
	draw_rect(Rect2(p.x-17,p.y-29,11,7),c)
	draw_rect(Rect2(p.x-17,p.y-29,7,17),c)
	draw_rect(Rect2(p.x+6,p.y-23,12,7),c)
	draw_rect(Rect2(p.x+11,p.y-34,7,18),c)

func _castle(p: Vector2) -> void:
	var c := Color(0.43,0.44,0.58)
	draw_rect(Rect2(p.x-47,p.y-38,94,42),c)
	for x in [-39,-13,13,39]:
		draw_rect(Rect2(p.x+float(x)-9,p.y-58,18,25),c.lightened(0.12))
		draw_colored_polygon(PackedVector2Array([Vector2(p.x+float(x)-11,p.y-58),Vector2(p.x+float(x),p.y-72),Vector2(p.x+float(x)+11,p.y-58)]),Color(0.68,0.3,0.35))

func _oval(rect: Rect2, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 20:
		var angle := TAU * float(i) / 20.0
		points.append(rect.position + rect.size * 0.5 + Vector2(cos(angle) * rect.size.x * 0.5, sin(angle) * rect.size.y * 0.5))
	draw_colored_polygon(points, color)

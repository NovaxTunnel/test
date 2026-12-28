class_name MissionSystem
extends Node3D
## Runs the story, markers, collectibles and repeatable arcade jobs.

var world: Node3D
var npcs := {}
var markers: Array = []
var tiles: Array = []
var photos_found: Array = []
var point_index := 0
var timer := 0.0
var job := ""          # "", "taxi", "race"
var job_stage := 0
var job_target := Vector3.ZERO
var job_time := 0.0
var passenger: Character
var rng := RandomNumberGenerator.new()

static func tile_positions() -> Array:
	var out: Array = []
	var r := RandomNumberGenerator.new()
	r.seed = 2024
	while out.size() < 30:
		var i := r.randi_range(0, City.N - 1)
		var j := r.randi_range(0, City.N - 2)
		var o := City.origin(i, j)
		var u := r.randf_range(24.0, 48.0)
		var p: Vector3 = o + [Vector3(u, 0, 9.0), Vector3(u, 0, City.CS - 9.0), Vector3(9.0, 0, u), Vector3(City.CS - 9.0, 0, u)][r.randi_range(0, 3)]
		if not out.any(func(q): return q.distance_to(p) < 40.0):
			out.append(p)
	return out

func _ready() -> void:
	for id in Story.NPCS:
		var d: Dictionary = Story.NPCS[id]
		var c := Character.create(d.avatar)
		c.position = d.pos
		c.rotation.y = d.yaw
		add_child(c)
		npcs[id] = c
		ChunkBuilder.label(c, tr(d.name), Vector3(0, 2.05, 0), 0.0, 0.17, Color(1.0, 0.85, 0.45), 25.0).billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	var positions := tile_positions()
	for i in positions.size():
		var n := _gem(Color(0.05, 0.75, 0.8), Vector3(0.45, 0.45, 0.08))
		n.position = positions[i] + Vector3(0, 0.9, 0)
		n.visible = not (i in G.state.tiles)
		add_child(n)
		tiles.append(n)
	restart_step()

func _gem(color: Color, size: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = Mats.flat("gem%d" % color.to_rgba32(), color, 0.15, 0.4, 1.2)
	m.mesh = bm
	m.visibility_range_end = 120.0
	return m

func _beam(pos: Vector3, color: Color) -> Node3D:
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.7
	cm.bottom_radius = 0.7
	cm.height = 14.0
	cm.cap_top = false
	cm.cap_bottom = false
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var grad := Gradient.new()
	grad.set_color(0, Color(color.r, color.g, color.b, 0.0))
	grad.set_color(1, Color(color.r, color.g, color.b, 0.22))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 0.5)
	gt.width = 4
	gt.height = 64
	m.albedo_texture = gt
	cm.material = m
	mi.mesh = cm
	mi.position.y = 7.0
	root.add_child(mi)
	var gem := _gem(color, Vector3(0.5, 0.5, 0.5))
	gem.rotation = Vector3(PI / 4.0, 0, PI / 4.0)
	gem.position.y = 2.7
	root.add_child(gem)
	root.position = pos
	add_child(root)
	return root

func mission() -> Dictionary:
	var i := int(G.state.mission)
	return Story.MISSIONS[i] if i < Story.MISSIONS.size() else {}

func step() -> Dictionary:
	var m := mission()
	if m.is_empty():
		return {}
	return m.steps[clampi(int(G.state.step), 0, m.steps.size() - 1)]

## Marker positions for the HUD / map.
func targets() -> Array:
	var out: Array = []
	if job != "":
		out.append(job_target)
		return out
	var s := step()
	if s.is_empty():
		return out
	match s.type:
		"talk": out.append(Story.NPCS[s.npc].pos)
		"goto": out.append(s.pos)
		"enter_car": out.append(world.car.global_position)
		"deliver", "race": out.append(s.points[clampi(point_index, 0, s.points.size() - 1)])
		"collect":
			for i in s.points.size():
				if not i in photos_found:
					out.append(s.points[i])
	return out

func objective_text() -> String:
	if job == "taxi":
		return tr("N_TAXI_PICK" if job_stage == 0 else "N_TAXI_DROP")
	if job == "race":
		return tr("M5_O2")
	var s := step()
	if s.is_empty():
		return tr("STORY_DONE")
	var text: String = tr(s.obj)
	if s.type in ["deliver", "race"]:
		text += "  (%s/%s)" % [G.fa(point_index), G.fa(s.points.size())]
	elif s.type == "collect":
		text += "  (%s/%s)" % [G.fa(photos_found.size()), G.fa(s.points.size())]
	return text

func title_text() -> String:
	if job == "taxi":
		return tr("P_TAXI")
	if job == "race":
		return tr("M5_NAME")
	var m := mission()
	return tr(m.id + "_NAME") if not m.is_empty() else tr("GAME_TITLE")

func time_left() -> float:
	if job == "race":
		return job_time
	var s := step()
	if job == "" and not s.is_empty() and s.type in ["deliver", "race"]:
		return timer
	return -1.0

func restart_step() -> void:
	for m in markers:
		m.queue_free()
	markers.clear()
	point_index = 0
	photos_found.clear()
	var s := step()
	if not s.is_empty():
		timer = s.get("time", 0.0)
	_refresh_markers()

func _refresh_markers() -> void:
	for m in markers:
		m.queue_free()
	markers.clear()
	var color := Color(1.0, 0.72, 0.15) if job == "" else Color(0.2, 0.9, 1.0)
	var s := step()
	for p in targets():
		if job == "" and not s.is_empty() and s.type == "enter_car":
			continue
		markers.append(_beam(p, color))

func advance() -> void:
	var m := mission()
	if m.is_empty():
		return
	G.state.step = int(G.state.step) + 1
	if int(G.state.step) >= m.steps.size():
		G.state.step = 0
		G.state.mission = int(G.state.mission) + 1
		G.add_money(m.reward)
		G.say("N_MISSION_DONE", [G.money_text(m.reward)])
		Audio.play("collect")
		G.state.messages.append(m.id + "_DESC")
		var next := mission()
		if next.is_empty():
			G.unlock("A_STORY")
			G.say("STORY_DONE")
		else:
			G.say("N_NEW_MISSION", [tr(next.id + "_NAME")])
			if next.id == "M6":
				world.sky.time = 19.6
		world.autosave()
	restart_step()

## Returns the NPC id the player can currently talk to, or "".
func talk_target(pos: Vector3) -> String:
	var s := step()
	if job == "" and not s.is_empty() and s.type == "talk" and pos.distance_to(Story.NPCS[s.npc].pos) < 3.2:
		return s.npc
	return ""

func talk() -> void:
	var s := step()
	var npc: Character = npcs[s.npc]
	var d: Vector3 = world.player.global_position - npc.position
	npc.rotation.y = atan2(d.x, d.z)
	world.start_dialog(s.lines, npc, advance)

func start_taxi() -> void:
	job = "taxi"
	job_stage = 0
	var car_pos: Vector3 = world.car.global_position
	var c := City.chunk_of(car_pos)
	var i := clampi(c.x + rng.randi_range(-2, 2), 1, City.N - 2)
	var j := clampi(c.y + rng.randi_range(-2, 2), 1, City.N - 3)
	job_target = City.origin(i, j) + Vector3(30.0, 0, 8.0)
	passenger = Character.create(Character.AVATARS[rng.randi_range(1, 5)])
	passenger.position = job_target
	passenger.rotation.y = PI
	add_child(passenger)
	G.say("N_TAXI_PICK")
	_refresh_markers()

func start_race() -> void:
	job = "race"
	job_stage = 0
	job_time = 170.0
	job_target = Story.RACE[0]
	_refresh_markers()

func cancel_job() -> void:
	job = ""
	if passenger:
		passenger.queue_free()
		passenger = null
	_refresh_markers()

func _near(a: Vector3, b: Vector3, r: float) -> bool:
	return Vector2(a.x - b.x, a.z - b.z).length() < r

func update(delta: float, pos: Vector3, in_car: bool) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for i in tiles.size():
		var n: MeshInstance3D = tiles[i]
		if not n.visible:
			continue
		n.rotation.y = t * 1.8
		if _near(pos, n.position, 1.6 if not in_car else 2.6):
			n.visible = false
			G.state.tiles.append(i)
			G.add_money(20000)
			Audio.play("collect")
			G.say("N_TILE")
			if G.state.tiles.size() >= 10:
				G.unlock("A_TILES_10")
			if G.state.tiles.size() >= tiles.size():
				G.unlock("A_TILES_ALL")
	for m in markers:
		m.get_child(1).rotate_y(delta * 2.0)
		# The light column fades away up close so it never hides people or objects.
		m.get_child(0).visible = not _near(pos, m.position, 9.0)
	if job == "taxi":
		_update_taxi(pos, in_car)
		return
	if job == "race":
		job_time -= delta
		if job_time <= 0.0:
			G.say("N_MISSION_FAIL")
			cancel_job()
		elif in_car and _near(pos, job_target, 9.0):
			job_stage += 1
			Audio.play("collect", 0.6, 1.3)
			if job_stage >= Story.RACE.size():
				G.say("N_RACE_DONE", [G.fa("%.1f" % (170.0 - job_time))])
				G.add_money(150000)
				cancel_job()
			else:
				job_target = Story.RACE[job_stage]
				G.say("N_CHECKPOINT", [G.fa(job_stage), G.fa(Story.RACE.size())])
				_refresh_markers()
		return
	var s := step()
	if s.is_empty():
		return
	match s.type:
		"goto":
			if _near(pos, s.pos, s.radius) and (in_car or not s.get("car", false)) and world.dialog_idle():
				if s.has("lines"):
					world.start_dialog(s.lines, null, advance)
				else:
					advance()
		"enter_car":
			if in_car:
				advance()
		"deliver", "race":
			timer -= delta
			if timer <= 0.0:
				G.say("N_MISSION_FAIL")
				restart_step()
				return
			if _near(pos, s.points[point_index], 9.0) and (in_car or s.type == "deliver"):
				point_index += 1
				Audio.play("collect", 0.7, 1.2)
				G.say("N_DELIVERED" if s.type == "deliver" else "N_CHECKPOINT", [G.fa(point_index), G.fa(s.points.size())])
				if point_index >= s.points.size():
					advance()
				else:
					_refresh_markers()
		"collect":
			for i in s.points.size():
				if not i in photos_found and _near(pos, s.points[i], 2.2):
					photos_found.append(i)
					Audio.play("collect")
					G.say("N_PHOTO", [G.fa(photos_found.size())])
					if photos_found.size() >= s.points.size():
						advance()
					else:
						_refresh_markers()
					return

func _update_taxi(pos: Vector3, in_car: bool) -> void:
	if not in_car or not _near(pos, job_target, 9.0) or absf(world.car.speed) > 1.0:
		return
	if job_stage == 0:
		job_stage = 1
		passenger.visible = false
		Audio.play("door")
		var i := rng.randi_range(2, City.N - 3)
		var j := rng.randi_range(2, City.N - 4)
		job_target = City.origin(i, j) + Vector3(40.0, 0, 8.0)
		if job_target.distance_to(pos) < 100.0:
			job_target.x = -job_target.x
		G.say("N_TAXI_DROP")
		_refresh_markers()
	else:
		var fare := 80000 + int(pos.length()) * 200
		G.add_money(fare)
		G.say("N_TAXI_DONE", [G.money_text(fare)])
		Audio.play("collect")
		G.state.taxi_count = int(G.state.taxi_count) + 1
		if int(G.state.taxi_count) >= 3:
			G.unlock("A_TAXI")
		cancel_job()

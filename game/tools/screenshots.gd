extends Node
## Captures real frames of the running game.
## xvfb-run godot --path game res://tools/screenshots.tscn -- <out_dir> [shots...]

var out := ""

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out.path_join(name + ".png"))
	print("saved ", name)

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	var wanted := a.slice(1)
	Save.path = "user://shots_save.json"
	Save.data = Save.defaults()
	Save.data.tutorial_seen = true
	Save.data.settings.music = 0.0
	Save.data.settings.sfx = 0.0
	Game.attach(self)
	for s in wanted:
		if s == "gallery":
			await gallery()
		elif s == "icon":
			await icon()
		elif s.begins_with("battle"):
			var arena := s.get_slice(":", 1)
			Game.setup.mode = "boss" if s.ends_with(":boss") else "ai"
			Game.setup.difficulty = 2
			Game.setup.arena = arena
			Game.start_battle(Save.data.owned[abs(arena.hash()) % Save.data.owned.size()])
			var b := Game.screen
			b.view.intro = 0.0
			b.sim.state_t = 0.05
			var me: Fighter = b.sim.get_fighter(b.local_id)
			b.ais[me.id] = AIController.new(3, 5)
			await frames(5)
			for f in b.sim.fighters:
				f.pos *= 0.45
				f.ult = 100.0
			var t := 0
			while b.sim.zones.is_empty() and t < 400:
				await get_tree().physics_frame
				t += 1
			await frames(12)
			await shot("battle_" + arena + ("_boss" if s.ends_with(":boss") else ""))
			print("draw calls ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " primitives ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " video MB ", Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, " static MB ", Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0)
		elif s == "lobby":
			Net.host(Net.profile(0))
			Net.lobby.players[1] = Net.profile(61)
			Net.lobby.players[1].ready = true
			Game.goto("lobby")
			await frames(40)
			await shot(s)
			Net.leave()
		elif s == "results":
			Game.goto(s, {"mode": "ai", "won": true, "pet": 0, "foe": 30, "damage": 4210, "ultimates": 2, "wave": 0, "score": [2, 1], "team": 0, "coins": 150, "xp": 100, "tround": 0, "achievements": []})
			await frames(30)
			await shot(s)
		else:
			Game.goto(s, {"pet": 27})
			await frames(150 if s == "collection" else 30)
			await shot(s)
	get_tree().quit()

func gallery() -> void:
	var page := 0
	for start in [0, 54]:
		Game.goto("tutorial")
		for c in get_children():
			c.queue_free()
		Game.screen = null
		var bg := ColorRect.new()
		bg.color = Color(0.2, 0.17, 0.38)
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		var layer := CanvasLayer.new()
		add_child(layer)
		layer.add_child(bg)
		var vp := SubViewport.new()
		vp.size = Vector2i(1600, 900)
		vp.own_world_3d = true
		vp.transparent_bg = true
		vp.msaa_3d = Viewport.MSAA_2X
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(vp)
		var holder := PetPreview.studio(vp, false)
		var cam: Camera3D = vp.find_children("*", "Camera3D", true, false)[0]
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 15.0
		cam.position = Vector3(0, 8, 24)
		cam.look_at(Vector3(0, 0.8, 0))
		for i in 54:
			var m := PetModel.create(PetDB.get_pet(start + i), 1 + i % 3)
			m.position = Vector3((i % 9 - 4) * 2.75, 0, 0) + Vector3(0, (2.5 - i / 9) * 2.35, 0)
			m.rotation.y = 0.55
			holder.add_child(m)
			m.animate(0.01, 0.0)
		await frames(6)
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		var back := Image.create(img.get_width(), img.get_height(), false, img.get_format())
		back.fill(Color(0.17, 0.14, 0.34))
		back.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)
		back.save_png(out.path_join("gallery_%d.png" % page))
		page += 1
		vp.queue_free()
		layer.queue_free()

func icon() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1024, 1024)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var holder := PetPreview.studio(vp, false)
	var cam: Camera3D = vp.find_children("*", "Camera3D", true, false)[0]
	cam.position = Vector3(0, 1.65, 3.35)
	cam.look_at(Vector3(0, 0.95, 0))
	var m := PetModel.create(PetDB.get_pet(2), 1)
	holder.add_child(m)
	holder.rotation.y = 0.4
	m.animate(0.01, 0.0)
	await frames(8)
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	var bg := Image.create(1024, 1024, false, img.get_format())
	for y in 1024:
		for x in 1024:
			var d := Vector2(x - 512, y - 460).length() / 680.0
			bg.set_pixel(x, y, Color(0.98, 0.5, 0.45).lerp(Color(0.2, 0.1, 0.45), clampf(d, 0.0, 1.0)))
	bg.blend_rect(img, Rect2i(0, 0, 1024, 1024), Vector2i.ZERO)
	bg.save_png("res://assets/icon.png")
	print("icon saved")

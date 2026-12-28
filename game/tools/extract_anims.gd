extends SceneTree
## Converts the Rocketbox FBX motion clips into one compact AnimationLibrary.
## Usage: copy the clips into res://tmp_anim/ then run `godot --headless -s tools/extract_anims.gd`.

func _init() -> void:
	var lib := AnimationLibrary.new()
	for clip in ["m_idle", "m_walk", "m_run", "m_talk", "f_idle", "f_walk", "f_run", "f_talk"]:
		var scene: Node = load("res://tmp_anim/%s.fbx" % clip).instantiate()
		var player: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
		var src: Animation = player.get_animation(player.get_animation_list()[0])
		var out := Animation.new()
		out.length = minf(src.length, 6.0)
		out.loop_mode = Animation.LOOP_LINEAR
		for t in src.get_track_count():
			var path := src.track_get_path(t)
			if path.get_subname_count() == 0:
				continue
			var bone := String(path.get_subname(0))
			if bone.contains("Footsteps") or bone.contains("Finger") and bone.length() > 14:
				continue
			var type := src.track_get_type(t)
			var keep := type == Animation.TYPE_ROTATION_3D or (type == Animation.TYPE_POSITION_3D and bone == "Bip01")
			if not keep:
				continue
			var n := out.add_track(type)
			out.track_set_path(n, path)
			var last_time := -1.0
			for k in src.track_get_key_count(t):
				var time := src.track_get_key_time(t, k)
				if time > out.length or time - last_time < 0.04:
					continue
				last_time = time
				var v = src.track_get_key_value(t, k)
				if type == Animation.TYPE_POSITION_3D:
					out.position_track_insert_key(n, time, Vector3(0, v.y, 0))
				else:
					out.rotation_track_insert_key(n, time, v)
		lib.add_animation(clip, out)
		print(clip, " length ", out.length, " tracks ", out.get_track_count())
		scene.free()
	ResourceSaver.save(lib, "res://assets/characters/anims.res", ResourceSaver.FLAG_COMPRESS)
	quit()

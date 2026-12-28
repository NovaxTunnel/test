class_name Character
extends Node3D
## Rocketbox avatar with motion-captured locomotion and simple facial animation.

const AVATARS := ["m1", "f1", "m2", "f2", "m3", "f3"]
const PREFIX := {"m1": "m002", "f1": "f001", "m2": "m004", "f2": "f002", "m3": "m006", "f3": "f003"}

static var lib: AnimationLibrary
static var mat_cache := {}

var key := "m1"
var player: AnimationPlayer
var face: FaceModifier
var skeleton: Skeleton3D
var hand_attachment: BoneAttachment3D
var current := ""

static func create(k: String) -> Character:
	var c := Character.new()
	c.key = k
	c._setup()
	return c

static func _materials(k: String) -> Array:
	if not mat_cache.has(k):
		var out: Array = []
		var base := "res://assets/characters/%s/" % k
		for part in ["body", "head", "opacity"]:
			var m := StandardMaterial3D.new()
			var color: String = base + part + "_color" + (".png" if part == "opacity" else ".jpg")
			if not ResourceLoader.exists(color):
				color = base + "body_color.jpg"
			m.albedo_texture = load(color)
			m.roughness = 0.72
			m.metallic_specular = 0.3
			if part == "opacity":
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				m.alpha_scissor_threshold = 0.35
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
			elif ResourceLoader.exists(base + part + "_normal.png"):
				m.normal_enabled = true
				m.normal_texture = load(base + part + "_normal.png")
			out.append(m)
		mat_cache[k] = out
	return mat_cache[k]

func _setup() -> void:
	var model: Node3D = load("res://assets/characters/%s/%s.fbx" % [key, key]).instantiate()
	add_child(model)
	for old in model.find_children("*", "AnimationPlayer", true, false):
		old.free()
	var mats := _materials(key)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var mm: Material = mi.mesh.surface_get_material(s)
			var n := mm.resource_name if mm else ""
			var idx := 1 if n.ends_with("head") else (2 if n.ends_with("opacity") else 0)
			mi.set_surface_override_material(s, mats[idx])
		mi.visibility_range_end = 95.0
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	player = AnimationPlayer.new()
	model.add_child(player)
	player.root_node = player.get_path_to(model)
	if lib == null:
		lib = load("res://assets/characters/anims.res")
	player.add_animation_library("a", lib)
	face = FaceModifier.new()
	skeleton.add_child(face)
	play("idle")

func attach_to_right_hand(prop: Node3D) -> bool:
	if skeleton == null:
		return false
	if hand_attachment == null:
		for candidate in ["mixamorig:RightHand", "RightHand", "hand.R", "mixamorig:RightHandIndex1"]:
			if skeleton.find_bone(candidate) >= 0:
				hand_attachment = BoneAttachment3D.new()
				hand_attachment.name = "RightHandAttachment"
				hand_attachment.bone_name = candidate
				skeleton.add_child(hand_attachment)
				break
	if hand_attachment == null:
		return false
	hand_attachment.add_child(prop)
	prop.position = Vector3(0.0, 0.035, 0.055)
	prop.rotation = Vector3(deg_to_rad(82.0), deg_to_rad(8.0), deg_to_rad(-8.0))
	return true

func play(anim: String, speed := 1.0) -> void:
	if current != anim:
		current = anim
		player.play("a/%s_%s" % [key[0], anim], 0.25)
	player.speed_scale = speed

func talking(on: bool) -> void:
	face.talking = on
	if on:
		play("talk")
	elif current == "talk":
		play("idle")

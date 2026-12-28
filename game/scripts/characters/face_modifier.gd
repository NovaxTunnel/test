class_name FaceModifier
extends SkeletonModifier3D
## Layers blinking and jaw motion (while talking) on top of body animation.

var talking := false
var _t := randf() * 4.0
var _ids := {}

func _process(delta: float) -> void:
	_t += delta

func _offset(sk: Skeleton3D, bone: String, move: Vector3) -> void:
	if not _ids.has(bone):
		_ids[bone] = sk.find_bone(bone)
	var id: int = _ids[bone]
	if id >= 0:
		var parent := sk.get_bone_parent(id)
		var basis := sk.get_bone_global_rest(parent).basis.inverse()
		sk.set_bone_pose_position(id, sk.get_bone_rest(id).origin + basis * move)

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	var blink := 1.0 if fmod(_t, 3.7) < 0.13 else 0.0
	_offset(sk, "Bip01 REyeBlinkTop", Vector3(0, -0.008 * blink, 0))
	_offset(sk, "Bip01 LEyeBlinkTop", Vector3(0, -0.008 * blink, 0))
	var open := absf(sin(_t * 9.0)) * absf(sin(_t * 2.3)) if talking else 0.0
	_offset(sk, "Bip01 MJaw", Vector3(0, -0.009 * open, 0))
	_offset(sk, "Bip01 MBottomLip", Vector3(0, -0.006 * open, 0))

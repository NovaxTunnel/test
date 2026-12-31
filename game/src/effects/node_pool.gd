class_name NodePool
extends RefCounted
## Re-uses effect nodes so combat never allocates in a steady state.

var parent: Node
var _free := {}
var created := 0

func _init(p: Node) -> void:
	parent = p

func take(key: String, factory: Callable) -> Node3D:
	var list: Array = _free.get(key, [])
	var n: Node3D
	if list.is_empty():
		n = factory.call()
		n.set_meta("pool_key", key)
		parent.add_child(n)
		created += 1
	else:
		n = list.pop_back()
	n.visible = true
	return n

func give(n: Node3D) -> void:
	n.visible = false
	var key: String = n.get_meta("pool_key")
	if not _free.has(key):
		_free[key] = []
	_free[key].append(n)

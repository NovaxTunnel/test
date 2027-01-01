class_name PetPreview
extends SubViewportContainer
## Rotating 3D showcase of a pet. Drag to spin it.

var viewport: SubViewport
var holder: Node3D
var model: PetModel
var spin := 0.45
var _pending: Array = []
var _demo_t := 3.0

func _init() -> void:
	stretch = true
	custom_minimum_size = Vector2(280, 280)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_DISABLED if Game.is_tv_build() else Viewport.MSAA_2X
	if Game.is_tv_build():
		viewport.size = Vector2i(128, 128)
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport)
	holder = studio(viewport)

## Lights, camera and pedestal shared with the thumbnail renderer.
static func studio(vp: SubViewport, pedestal := true) -> Node3D:
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.7, 0.95)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 32, 0)
	sun.light_energy = 1.1
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 34
	vp.add_child(cam)
	cam.position = Vector3(0, 2.05, 5.9)
	cam.look_at_from_position(cam.position, Vector3(0, 0.95, 0), Vector3.UP)
	var h := Node3D.new()
	vp.add_child(h)
	if pedestal:
		var k := MeshKit.new()
		k.ellipsoid(Vector3(0, -0.12, 0), Vector3(1.35, 0.12, 1.35), Color(0.42, 0.34, 0.74), Basis.IDENTITY, 8, 32)
		k.ellipsoid(Vector3(0, -0.05, 0), Vector3(1.05, 0.07, 1.05), Color(0.62, 0.55, 0.95, 0.8), Basis.IDENTITY, 6, 32)
		var mi := MeshInstance3D.new()
		mi.mesh = k.build()
		var m := ShaderMaterial.new()
		m.shader = PetModel.TOON
		mi.material_override = m
		vp.add_child(mi)
	return h

func set_active(active: bool) -> void:
	visible = active
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED

func show_pet(def: PetDef, stage := 1, cosmetic := {}) -> void:
	set_active(true)
	if model:
		model.queue_free()
	model = PetModel.create(def, stage, cosmetic)
	holder.add_child(model)
	holder.rotation.y = 0.45
	if not Game.is_tv_build():
		model.cast()
	else:
		model.animate(0.0, 0.0)

func _process(delta: float) -> void:
	if Game.is_tv_build() or model == null:
		return
	holder.rotation.y += delta * spin
	_demo_t -= delta
	if _demo_t <= 0.0:
		_demo_t = 4.0
		if randf() < 0.5:
			model.attack()
		else:
			model.cast()
	model.animate(delta, 0.0)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		holder.rotation.y += event.relative.x * 0.012

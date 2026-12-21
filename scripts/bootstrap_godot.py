from pathlib import Path


def write(path: str, content: str) -> None:
    target = Path(path)
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(content, encoding='utf-8')


write('project.godot', '''config_version=5

[application]
config/name="Pro Procedural World"
run/main_scene="res://main.tscn"

[display]
window/size/viewport_width=1280
window/size/viewport_height=720
window/stretch/mode="canvas_items"
window/stretch/aspect="expand"

[rendering]
renderer/rendering_method="mobile"
textures/vram_compression/import_etc2_astc=true

[layer_names]
3d/layers/1="World"
''')

write('main.tscn', '''[gd_scene load_steps=6 format=3]

[ext_resource type="PackedScene" path="res://world.glb" id="1_world"]
[ext_resource type="Script" path="res://player.gd" id="2_player"]
[ext_resource type="PackedScene" path="res://environment.tscn" id="3_env"]

[sub_resource type="CapsuleShape3D" id="CapsuleShape_player"]
radius = 0.4
height = 1.8

[sub_resource type="BoxShape3D" id="BoxShape_ground"]
size = Vector3(60, 0.4, 60)

[node name="Main" type="Node3D"]

[node name="World" parent="." instance=ExtResource("1_world")]

[node name="Environment" parent="." instance=ExtResource("3_env")]

[node name="GroundCollision" type="StaticBody3D" parent="."]
position = Vector3(0, -2.2, 0)

[node name="CollisionShape3D" type="CollisionShape3D" parent="GroundCollision"]
shape = SubResource("BoxShape_ground")

[node name="Player" type="CharacterBody3D" parent="."]
position = Vector3(0, 3, 0)
script = ExtResource("2_player")

[node name="CollisionShape3D" type="CollisionShape3D" parent="Player"]
shape = SubResource("CapsuleShape_player")

[node name="Camera3D" type="Camera3D" parent="Player"]
position = Vector3(0, 0.55, 0)
current = true
''')

write('player.gd', '''extends CharacterBody3D

const SPEED := 7.0
const JUMP_VELOCITY := 4.5
const MOUSE_SENSITIVITY := 0.0025
const TOUCH_SENSITIVITY := 0.004

@onready var camera: Camera3D = $Camera3D
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var move_touch_id := -1
var look_touch_id := -1
var move_origin := Vector2.ZERO
var move_vector := Vector2.ZERO
var jump_requested := false

func _ready() -> void:
    if not OS.has_feature("mobile"):
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        _rotate_view(event.relative, MOUSE_SENSITIVITY)
    elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
        if not OS.has_feature("mobile"):
            Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    elif event is InputEventScreenTouch:
        _handle_touch(event)
    elif event is InputEventScreenDrag:
        _handle_drag(event)
    elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _handle_touch(event: InputEventScreenTouch) -> void:
    var screen_width := get_viewport().get_visible_rect().size.x
    if event.pressed:
        if event.position.x < screen_width * 0.5 and move_touch_id == -1:
            move_touch_id = event.index
            move_origin = event.position
            move_vector = Vector2.ZERO
        elif event.position.y > get_viewport().get_visible_rect().size.y * 0.78:
            jump_requested = true
        elif look_touch_id == -1:
            look_touch_id = event.index
    else:
        if event.index == move_touch_id:
            move_touch_id = -1
            move_vector = Vector2.ZERO
        if event.index == look_touch_id:
            look_touch_id = -1

func _handle_drag(event: InputEventScreenDrag) -> void:
    if event.index == move_touch_id:
        move_vector = (event.position - move_origin).limit_length(90.0) / 90.0
    elif event.index == look_touch_id:
        _rotate_view(event.relative, TOUCH_SENSITIVITY)

func _rotate_view(relative: Vector2, sensitivity: float) -> void:
    rotate_y(-relative.x * sensitivity)
    camera.rotate_x(-relative.y * sensitivity)
    camera.rotation.x = clamp(camera.rotation.x, deg_to_rad(-75), deg_to_rad(75))

func _physics_process(delta: float) -> void:
    if not is_on_floor():
        velocity.y -= gravity * delta

    if (Input.is_action_just_pressed("ui_accept") or jump_requested) and is_on_floor():
        velocity.y = JUMP_VELOCITY
    jump_requested = false

    var input_dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
    input_dir.x += float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A))
    input_dir.y += float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W))
    input_dir = input_dir.limit_length(1.0)
    if Input.is_key_pressed(KEY_SPACE) and is_on_floor():
        velocity.y = JUMP_VELOCITY
    if move_touch_id != -1:
        input_dir = move_vector
    var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
    if direction.length_squared() > 0.001:
        velocity.x = direction.x * SPEED
        velocity.z = direction.z * SPEED
    else:
        velocity.x = move_toward(velocity.x, 0.0, SPEED)
        velocity.z = move_toward(velocity.z, 0.0, SPEED)
    move_and_slide()
''')

print('Godot project files generated.')

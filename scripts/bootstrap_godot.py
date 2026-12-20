import os

def create_file(path, content):
    directory = os.path.dirname(path)
    if directory and not os.path.exists(directory):
        os.makedirs(directory, exist_ok=True)
    with open(path, 'w') as f:
        f.write(content)

# 1. project.godot
create_file("project.godot", """
config_version=5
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
[layer_names]
2d/layers/1="Ground"
3d/layers/1="World"
""")

# 2. main.tscn
create_file("main.tscn", """
[gd_scene load_steps=5 format=3]

[ext_resource type="PackedScene" path="res://world.glb" id="1_world"]
[ext_resource type="Script" path="res://player.gd" id="2_player"]
[ext_resource type="PackedScene" path="res://environment.tscn" id="3_env"]

[node name="Main" type="Node3D"]
instance: world_glb = ExtResource("1_world")

[node name="Environment" type="Node3D" parent="."]
instance: env_scene = ExtResource("3_env")

[node name="Player" type="CharacterBody3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 1, 0)
script = ExtResource("2_player")

[node name="Camera3D" type="Camera3D" parent="Player"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 3, 5)
current = true
""")

# 3. player.gd
create_file("player.gd", """
extends CharacterBody3D

const SPEED = 10.0
const SENSITIVITY = 0.003

@onready var camera = $Camera3D

func _ready():
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event):
    if event is InputEventMouseMotion:
        rotate_y(-event.relative.x * SENSITIVITY)
        camera.rotate_x(-event.relative.y * SENSITIVITY)
        camera.rotation.x = clamp(camera.rotation.x, -deg_to_rad(70), deg_to_rad(70))

func _physics_process(delta):
    var input_dir = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
    var direction = (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
    if direction:
        velocity.x = direction.x * SPEED
        velocity.z = direction.z * SPEED
    else:
        velocity.x = move_toward(velocity.x, 0, SPEED)
        velocity.z = move_toward(velocity.z, 0, SPEED)
    move_and_slide()
""")

# 4. environment.tscn (WorldEnvironment setup)
create_file("environment.tscn", """
[gd_scene load_steps=2 format=3]

[ext_resource type="Environment" path="res://env_data.tres" id="1_env"]

[node name="Environment" type="Node3D"]

[node name="WorldEnvironment" type="WorldEnvironment" parent="."]
environment = ExtResource("1_env")
""")

# 5. env_data.tres
create_file("env_data.tres", """
[resource]
background_mode=3
glow_enabled=true
glow_bloom=0.5
glow_strength=1.0
tonemap_mode=2
""")

print("Godot Project Upgraded Successfully.")
""")

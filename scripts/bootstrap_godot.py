import os

def create_file(path, content):
    # Get the directory part of the path
    directory = os.path.dirname(path)
    # Only attempt to create directory if it's not an empty string
    if directory and not os.path.exists(directory):
        os.makedirs(directory, exist_ok=True)
    
    with open(path, 'w') as f:
        f.write(content)

create_file("project.godot", """
config_version=5
[application]
config/name="Professional House Game"
run/main_scene="res://main.tscn"
[display]
window/size/viewport_width=1280
window/size/viewport_height=720
""")

create_file("main.tscn", """
[gd_scene load_steps=4 format=3]
[ext_resource type="PackedScene" path="res://house.glb" id="1_house"]
[ext_resource type="Script" path="res://player.gd" id="2_player"]

[node name="Main" type="Node3D"]
instance: house_glb = ExtResource("1_house")

[node name="Player" type="CharacterBody3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 1, 0)
script = ExtResource("2_player")

[node name="Camera3D" type="Camera3D" parent="Player"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 2, 5)
""")

create_file("player.gd", """
extends CharacterBody3D
const SPEED = 5.0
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

print("Godot Project Bootstrapped Successfully.")

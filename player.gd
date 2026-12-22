extends CharacterBody3D

const SPEED := 8.0
const ACCEL := 15.0
const FRICTION := 10.0
const JUMP_VELOCITY := 5.0
const MOUSE_SENSITIVITY := 0.002
const TOUCH_SENSITIVITY := 0.004

@onready var camera: Camera3D = $Camera3D
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var move_touch_id := -1
var look_touch_id := -1
var move_origin := Vector2.ZERO
var move_vector := Vector2.ZERO
var jump_requested := false
var camera_target_rot := Vector3.ZERO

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
    var screen_size := get_viewport().get_visible_rect().size
    if event.pressed:
        if event.position.x < screen_size.x * 0.4 and move_touch_id == -1:
            move_touch_id = event.index
            move_origin = event.position
        elif event.position.y > screen_size.y * 0.8 and look_touch_id == -1:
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
        move_vector = (event.position - move_origin).limit_length(100.0) / 100.0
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
    if Input.is_key_pressed(KEY_D): input_dir.x += 1.0
    if Input.is_key_pressed(KEY_A): input_dir.x -= 1.0
    if Input.is_key_pressed(KEY_S): input_dir.y += 1.0
    if Input.is_key_pressed(KEY_W): input_dir.y -= 1.0
    
    if move_touch_id != -1:
        input_dir = move_vector

    input_dir = input_dir.limit_length(1.0)
    var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
    
    var target_vel = direction * SPEED
    if direction.length() > 0:
        velocity.x = lerp(velocity.x, target_vel.x, ACCEL * delta)
        velocity.z = lerp(velocity.z, target_vel.z, ACCEL * delta)
    else:
        velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta * SPEED)
        velocity.z = move_toward(velocity.z, 0.0, FRICTION * delta * SPEED)
    
    move_and_slide()

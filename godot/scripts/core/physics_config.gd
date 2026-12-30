class_name PhysicsConfig
extends Resource
## همه‌ی پارامترهای حرکتی در یک جا (قابل ویرایش در Inspector از فایل data/player_physics.tres).

@export_group("Run")
@export var run_speed := 330.0
@export var ground_accel := 2600.0
@export var ground_decel := 3000.0
@export var turn_multiplier := 1.6
@export var ice_grip := 0.22
@export_group("Air")
@export var air_accel := 2000.0
@export var air_decel := 1100.0
@export var gravity := 2100.0
@export var fall_gravity_multiplier := 1.22
@export var max_fall_speed := 880.0
@export_group("Jump")
@export var jump_velocity := 720.0
@export var double_jump_velocity := 660.0
@export var jump_release_velocity := 220.0
@export var coyote_time := 0.1
@export var jump_buffer := 0.12
@export var corner_correction := 11.0
@export var ledge_assist := 16.0
@export_group("Wall")
@export var wall_slide_speed := 140.0
@export var wall_jump_x := 340.0
@export var wall_jump_y := 700.0
@export var wall_jump_lock := 0.13
@export_group("Dash")
@export var dash_speed := 740.0
@export var dash_time := 0.17
@export var dash_cooldown := 0.55
@export_group("Slide / Climb / World")
@export var slide_speed := 450.0
@export var slide_time := 0.42
@export var crawl_speed := 170.0
@export var climb_speed := 210.0
@export var bounce_velocity := 1060.0
@export var wind_accel := 3800.0
@export var wind_max_rise := 420.0
@export_group("Body")
@export var body_width := 26.0
@export var stand_height := 64.0
@export var slide_height := 34.0

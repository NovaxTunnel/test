class_name MotorState
extends RefCounted
## وضعیت کامل بدن بازیکن. کپی‌پذیر تا حل‌کننده بتواند شاخه‌سازی کند.

var x := 0.0
var y := 0.0 # پایین پا
var vx := 0.0
var vy := 0.0
var t := 0.0
var facing := 1
var on_ground := false
var wall := 0
var coyote := 0.0
var buffer := 0.0
var air_jumps := 1
var jumping := false
var dash_t := 0.0
var dash_cd := 0.0
var air_dash := false
var slide_t := 0.0
var crouched := false
var climbing := false
var lock_t := 0.0
var ride := -1
var keys := 0
var levers := 0
var crumbles := {}
var events := 0
var dead := false

func clone() -> MotorState:
	var s := MotorState.new()
	s.x = x; s.y = y; s.vx = vx; s.vy = vy; s.t = t; s.facing = facing
	s.on_ground = on_ground; s.wall = wall; s.coyote = coyote; s.buffer = buffer
	s.air_jumps = air_jumps; s.jumping = jumping; s.dash_t = dash_t; s.dash_cd = dash_cd
	s.air_dash = air_dash; s.slide_t = slide_t; s.crouched = crouched; s.climbing = climbing
	s.lock_t = lock_t; s.ride = ride; s.keys = keys; s.levers = levers
	s.crumbles = crumbles.duplicate(); s.dead = dead
	return s

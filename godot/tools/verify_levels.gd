extends SceneTree
## اثبات‌کننده‌ی قابل‌بازی‌بودن: با A* و «همان فیزیک بازی» از شروع تا خروج هر مرحله را طی می‌کند.
## اجرا: godot --headless --path godot -s tools/verify_levels.gd -- [shard] [shards] [ids...]
## توجه: دشمنان در جستجو نادیده گرفته می‌شوند (قابل شکست‌دادن هستند)؛ تله‌ها و زمان‌بندی کامل لحاظ می‌شود.

const ACTIONS := [
	[2, false], [2 | 16, true], [2 | 16, false], [0, false], [1, false], [1 | 16, true], [1 | 16, false],
	[16, true], [2 | 64, false], [2 | 8, false], [1 | 64, false], [1 | 8, false], [16, false],
]
const HOLD := 7

var solved_time := 0.0
## ورودی فریم‌به‌فریم آخرین راه‌حل (برای بازپخش در خود بازی).
var tape := PackedInt32Array()

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var shard := int(args[0]) if args.size() > 0 else 0
	var shards := int(args[1]) if args.size() > 1 else 1
	var ids: Array = []
	if args.size() > 2:
		ids = Array(args.slice(2))
	else:
		var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels_index.json"))
		for i in index.levels.size():
			if i % shards == shard:
				ids.append(index.levels[i].id)
	var failed: Array = []
	var worst := 0.0
	var times := {}
	var slow_challenge: Array = []
	var done := 0
	var t0 := Time.get_ticks_msec()
	for id: String in ids:
		var level := LevelData.load_file("res://levels/%s.json" % id)
		var res := solve(level)
		if res < 0:
			times[id] = snappedf(solved_time, 0.01)
			var ratio := solved_time / float(level.info.par)
			worst = maxf(worst, ratio)
			if ratio > 1.0:
				slow_challenge.append("%s:%.2f" % [id, ratio])
		done += 1
		if res >= 0:
			failed.append(id)
			printerr("FAIL %s at waypoint %d/%d %s seq=%s" % [id, res, level.waypoints.size(), level.waypoints[res] / 48.0, level.info.sequence])
		if done % 10 == 0:
			print("shard %d: %d/%d verified, %d failed, %ds" % [shard, done, ids.size(), failed.size(), (Time.get_ticks_msec() - t0) / 1000])
	if args.size() <= 2:
		FileAccess.open("res://tools/solver_times_%d.json" % shard, FileAccess.WRITE).store_string(JSON.stringify(times))
	print("TIMES shard=%d worst solver_time/par=%.2f over_par=%s" % [shard, worst, slow_challenge])
	print("RESULT shard=%d total=%d failed=%d ids=%s" % [shard, done, failed.size(), ",".join(failed)])
	quit(0 if failed.is_empty() else 1)

## برمی‌گرداند -1 اگر کامل شد، وگرنه شماره‌ی نقطه‌ی مسیری که نرسید.
func solve(level: LevelData) -> int:
	var motor := Motor.new(level)
	var state := motor.spawn(level.start)
	solved_time = 0.0
	tape.clear()
	for w in level.waypoints.size():
		var goal: Vector2 = level.waypoints[w]
		var found: MotorState = null
		for attempt in 3:
			found = _search(motor, state, goal, attempt)
			if found:
				break
		if found == null:
			return w
		state = found
	solved_time = state.t
	return -1

func _reached(s: MotorState, goal: Vector2) -> bool:
	return s.on_ground and absf(s.x - goal.x) < 40.0 and absf(s.y - goal.y) < 8.0

func _search(motor: Motor, origin: MotorState, goal: Vector2, attempt: int) -> MotorState:
	var cell: float = [20.0, 12.0, 8.0][attempt]
	var limit: int = [3500, 14000, 45000][attempt]
	var tstep: float = [0.5, 0.35, 0.25][attempt]
	var heap: Array = []
	var seen := {}
	_push(heap, [0.0, origin, 0, null])
	var expanded := 0
	while not heap.is_empty() and expanded < limit:
		var node: Array = _pop(heap)
		var s: MotorState = node[1]
		expanded += 1
		for a: Array in ACTIONS:
			var bits: int = a[0]
			if bits & 16 and not a[1] and not s.jumping and not s.climbing:
				continue
			if bits & 64 and (s.dash_cd > 0.0 or (s.air_dash and not s.on_ground)):
				continue
			if bits & 8 and not s.on_ground:
				continue
			var n := s.clone()
			var hit := false
			var frames := PackedInt32Array()
			for f in HOLD:
				var inp := bits
				if f == 0:
					if a[1]:
						inp |= 32
					if bits & 64:
						inp |= 64
				else:
					inp &= ~64
				motor.step(n, inp)
				frames.append(inp)
				if n.dead:
					break
				if _reached(n, goal):
					hit = true
					break
			if hit:
				var chain: Array = [frames]
				var link: Variant = node[3]
				while link != null:
					chain.append(link[1])
					link = link[0]
				for i in range(chain.size() - 1, -1, -1):
					tape.append_array(chain[i])
				return n
			if n.dead:
				continue
			var key := "%d,%d,%d,%d,%d,%d%d%d%d,%d,%d,%d" % [
				int(n.x / cell), int(n.y / cell), int(n.vx / 180.0), int(n.vy / 240.0), int(n.t / tstep) % 64,
				n.air_jumps, int(n.air_dash), int(n.on_ground), int(n.climbing), n.wall, n.keys + n.levers * 64, int(n.crouched)]
			if seen.has(key):
				continue
			seen[key] = true
			var cost: int = node[2] + 1
			var h := (absf(n.x - goal.x) + absf(n.y - goal.y) * 1.2) / 36.0
			_push(heap, [cost * 0.35 + h, n, cost, [node[3], frames]])
	return null

func _push(h: Array, item: Array) -> void:
	h.append(item)
	var i := h.size() - 1
	while i > 0:
		var p := (i - 1) >> 1
		if h[p][0] <= item[0]:
			break
		h[i] = h[p]
		i = p
	h[i] = item

func _pop(h: Array) -> Array:
	var top: Array = h[0]
	var last: Array = h.pop_back()
	var n := h.size()
	if n > 0:
		var i := 0
		while true:
			var c := i * 2 + 1
			if c >= n:
				break
			if c + 1 < n and h[c + 1][0] < h[c][0]:
				c += 1
			if h[c][0] >= last[0]:
				break
			h[i] = h[c]
			i = c
		h[i] = last
	return top

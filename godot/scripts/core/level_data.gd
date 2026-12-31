class_name LevelData
extends RefCounted
## داده‌ی یک مرحله: شبکه‌ی کاشی + موجودیت‌ها. توابع متحرک‌ها تابع خالص زمان هستند
## تا بازی و حل‌کننده‌ی خودکار دقیقاً یک دنیا ببینند.

const T := 48.0
enum { EMPTY, SOLID, ONEWAY, SPIKE, SPIKE_DOWN, VINE, CRUMBLE, PHASE_A, PHASE_B, BOUNCE, ICE, WIND, LAVA, DOOR, GATE, FAKE }
const CHARS := {".": EMPTY, "#": SOLID, "=": ONEWAY, "^": SPIKE, "v": SPIKE_DOWN, "H": VINE, "C": CRUMBLE,
	"P": PHASE_A, "Q": PHASE_B, "B": BOUNCE, "I": ICE, "W": WIND, "F": LAVA, "D": DOOR, "G": GATE, "X": FAKE}
const PHASE_PERIOD := 3.2
const PHASE_ON := 1.8
const CRUMBLE_DELAY := 0.5
const CRUMBLE_RESPAWN := 3.2

var width := 0
var height := 0
var grid := PackedByteArray()
var info := {}
var movers: Array = []
var saws: Array = []
var beams: Array = []
var jets: Array = []
var pendulums: Array = []
var crushers: Array = []
var keys: Array = []
var levers: Array = []
var coins: Array = []
var checkpoints: Array = []
var enemies: Array = []
var scrolls: Array = []
var relics: Array = []
var npcs: Array = []
var decos: Array = []
var link_ids := {}
var start := Vector2.ZERO
var exit_pos := Vector2.ZERO
var waypoints: Array = []
var boss: Dictionary = {}

static func from_dict(d: Dictionary) -> LevelData:
	var l := LevelData.new()
	l.info = d
	var rows: Array = d.tiles
	l.height = rows.size()
	l.width = (rows[0] as String).length()
	l.grid.resize(l.width * l.height)
	for y in l.height:
		var row: String = rows[y]
		for x in l.width:
			l.grid[y * l.width + x] = CHARS.get(row[x], EMPTY)
	for e: Dictionary in d.ents:
		var x: float = e.get("x", 0.0) * T
		var y: float = e.get("y", 0.0) * T
		match e.t:
			"start": l.start = Vector2(x, y)
			"exit": l.exit_pos = Vector2(x, y)
			"mover": l.movers.append({"x": x, "y": y, "w": e.w * T, "dx": e.dx * T, "dy": e.dy * T, "p": float(e.p), "ph": float(e.ph)})
			"saw": l.saws.append({"x": x, "y": y, "dx": e.dx * T, "dy": e.dy * T, "p": float(e.p), "ph": float(e.ph), "r": float(e.get("r", 20))})
			"beam": l.beams.append({"x": x, "y0": e.y0 * T, "y1": e.y1 * T, "p": float(e.p), "on": float(e.on), "ph": float(e.ph)})
			"jet": l.jets.append({"x": x, "y": y, "h": e.h * T, "p": float(e.p), "on": float(e.on), "ph": float(e.ph)})
			"pendulum": l.pendulums.append({"x": x, "y": y, "len": e.len * T, "amp": float(e.amp), "p": float(e.p), "ph": float(e.ph)})
			"crusher": l.crushers.append({"x": x, "y": y, "drop": e.drop * T, "p": float(e.p), "ph": float(e.ph)})
			"key": l.keys.append({"pos": Vector2(x, y), "id": int(e.id)})
			"lever": l.levers.append({"pos": Vector2(x, y), "id": int(e.id)})
			"link": 
				for ty in range(int(e.y0), int(e.y1) + 1):
					l.link_ids[ty * l.width + int(e.x)] = int(e.id)
			"coin": l.coins.append(Vector2(x, y))
			"checkpoint": l.checkpoints.append(Vector2(x, y))
			"enemy": l.enemies.append({"kind": e.kind, "pos": Vector2(x, y)})
			"scroll": l.scrolls.append(Vector2(x, y))
			"relic": l.relics.append(Vector2(x, y))
			"npc": l.npcs.append({"pos": Vector2(x, y), "line": e.line})
			"deco": l.decos.append({"pos": Vector2(x, y), "kind": e.kind})
			"boss": l.boss = {"pos": Vector2(x, y), "world": int(d.world)}
	for w: Array in d.get("waypoints", []):
		l.waypoints.append(Vector2(w[0] * T, w[1] * T))
	return l

static func load_file(path: String) -> LevelData:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Level missing: " + path)
		return null
	var d: Variant = JSON.parse_string(f.get_as_text())
	return from_dict(d) if d is Dictionary else null

func tile(tx: int, ty: int) -> int:
	if tx < 0 or tx >= width:
		return SOLID
	if ty < 0 or ty >= height:
		return EMPTY
	return grid[ty * width + tx]

static func osc(t: float, p: float, ph: float) -> float:
	return 0.5 - 0.5 * cos(TAU * (t / p + ph))

func mover_pos(m: Dictionary, t: float) -> Vector2:
	var k := osc(t, m.p, m.ph)
	return Vector2(m.x + m.dx * k, m.y + m.dy * k)

func saw_pos(s: Dictionary, t: float) -> Vector2:
	var k := osc(t, s.p, s.ph)
	return Vector2(s.x + s.dx * k, s.y + s.dy * k)

static func cycle_on(e: Dictionary, t: float) -> bool:
	return fmod(t + e.ph * e.p, e.p) < e.on

func pendulum_pos(q: Dictionary, t: float) -> Vector2:
	var a: float = q.amp * sin(TAU * (t / q.p + q.ph))
	return Vector2(q.x + sin(a) * q.len, q.y + cos(a) * q.len)

## بلوک کوبنده: بالا مکث می‌کند، سریع پایین می‌آید و آرام برمی‌گردد. خروجی: گوشه‌ی بالا-چپ.
func crusher_pos(c: Dictionary, t: float) -> Vector2:
	var u := fmod(t / c.p + c.ph, 1.0)
	var k := 0.0
	if u > 0.5 and u <= 0.62:
		k = (u - 0.5) / 0.12
	elif u > 0.62 and u <= 0.74:
		k = 1.0
	elif u > 0.74:
		k = 1.0 - (u - 0.74) / 0.26
	return Vector2(c.x, c.y + c.drop * k)

static func phase_solid(code: int, t: float) -> bool:
	var off := 0.0 if code == PHASE_A else PHASE_PERIOD * 0.5
	return fmod(t + off, PHASE_PERIOD) < PHASE_ON

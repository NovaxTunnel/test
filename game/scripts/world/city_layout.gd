class_name City
extends RefCounted
## Static description of the fictional coastal city of Mehrava (about 1 x 1 km).

const N := 14
const CS := 72.0
const HALF := 504.0
const ROAD := 7.0
const INSET := 10.0
const COAST_K := 13
const COAST_Z := -HALF + COAST_K * CS

const MAP := [
	"RRRRCCRRIIIIII",
	"RRPRRCRRIIGIII",
	"RRRRCCCCIIIIKI",
	"RPRGCDDDCCIIII",
	"RRRCDDDDDCRRII",
	"CCCCDDPDDCCCCC",
	"RRKCDDDDKCRRPR",
	"RPRCCDDDCCRRRR",
	"RRRRGCCCCRRPRR",
	"RRRRRCCCCMKRRR",
	"PPRRCCPPCCRRGR",
	"RRRRRCPPCRRRRR",
	"CCKCCCCCCCGCCC",
	"BBBBBBBBBBBBBB",
]

## Important places (world coordinates).
const PLACES := {
	"P_CAFE": Vector3(-36, 0, 80),
	"P_GARAGE": Vector3(172, 0, 158),
	"P_HOME": Vector3(-252, 0, 152),
	"P_LIGHTHOUSE": Vector3(396, 0, 482),
	"P_RACE": Vector3(36, 0, 423),
	"P_TAXI": Vector3(48, 0, 80),
	"P_SHOP": Vector3(-108, 0, 80),
}
const SARA_POS := Vector3(-36, 0, -135.5)
const KAVEH_POS := Vector3(20, 0, 452)
const CAR_GARAGE_POS := Vector3(186, 0, 160)
const HOME_PARK := Vector3(-244, 0, 147.5)
const START_POS := Vector3(-27, 0, 80.5)

static func district(i: int, j: int) -> String:
	if i < 0 or j < 0 or i >= N or j >= N:
		return "X"
	return MAP[j][i]

static func origin(i: int, j: int) -> Vector3:
	return Vector3(-HALF + i * CS, 0, -HALF + j * CS)

static func chunk_of(p: Vector3) -> Vector2i:
	return Vector2i(clampi(int(floor((p.x + HALF) / CS)), 0, N - 1), clampi(int(floor((p.z + HALF) / CS)), 0, N - 1))

static func district_name(p: Vector3) -> String:
	var c := chunk_of(p)
	return {"R": "D_RESIDENTIAL", "D": "D_DOWNTOWN", "C": "D_COMMERCIAL", "I": "D_INDUSTRIAL", "P": "D_PARK",
		"G": "D_GAS", "K": "D_PARKING", "B": "D_BEACH", "M": "D_RESIDENTIAL", "X": "D_BEACH"}[district(c.x, c.y)]

static func gas_points() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for j in N:
		for i in N:
			if MAP[j][i] == "G":
				out.append(origin(i, j) + Vector3(36, 0, 24))
	return out

## Signed distance helpers for road surfaces.
static func road_offset(v: float) -> float:
	return absf(fposmod(v + HALF + CS * 0.5, CS) - CS * 0.5)

static func on_road(p: Vector3) -> bool:
	if p.z > COAST_Z + ROAD:
		return false
	return road_offset(p.x) < ROAD or road_offset(p.z) < ROAD

static func ground_height(p: Vector3) -> float:
	return -0.1 if on_road(p) else 0.0

static func line_pos(i: int, k: int) -> Vector3:
	return Vector3(-HALF + i * CS, 0, -HALF + k * CS)

static func is_highway(line: int) -> bool:
	return line == 2 or line == 12

## Deterministic building footprints for a chunk (used by detail and far LOD).
static func plan(i: int, j: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = i * 7919 + j * 104729 + 11
	var o := origin(i, j)
	var a := o.x + INSET
	var b := o.z + INSET
	var w := CS - INSET * 2.0
	var out: Array = []
	var d := district(i, j)
	var cafe := i == 6 and j == 8
	match d:
		"R":
			for gx in 2:
				for gz in 2:
					var fl := rng.randi_range(3, 6)
					var sx := rng.randf_range(19.0, 22.0)
					var sz := rng.randf_range(18.0, 22.0)
					var x := a + (0.5 if gx == 0 else w - sx - 0.5)
					var z := b + (0.5 if gz == 0 else w - sz - 0.5)
					out.append({"kind": "apartment", "rect": Rect2(x, z, sx, sz), "floors": fl, "style": rng.randi_range(0, 3)})
		"D":
			if rng.randf() < 0.55:
				out.append({"kind": "tower", "rect": Rect2(a + 9, b + 9, w - 18, w - 18), "floors": rng.randi_range(16, 30), "style": rng.randi_range(0, 2)})
			else:
				out.append({"kind": "tower", "rect": Rect2(a + 3, b + 4, 20, 22), "floors": rng.randi_range(12, 26), "style": rng.randi_range(0, 2)})
				out.append({"kind": "tower", "rect": Rect2(a + 29, b + 24, 20, 22), "floors": rng.randi_range(10, 20), "style": rng.randi_range(0, 2)})
		"C":
			for k in 3:
				# North and south rows of shops; side = direction the storefront faces.
				var north := Rect2(a + 0.5 + k * 17.0, b + 0.2, 16.6, 14.0)
				if cafe and k == 1:
					out.append({"kind": "cafe", "rect": north, "floors": 2, "style": 1})
				else:
					out.append({"kind": "shops", "rect": north, "floors": rng.randi_range(2, 4), "style": rng.randi_range(0, 3), "side": 0, "shop": rng.randi_range(1, 12)})
				out.append({"kind": "shops", "rect": Rect2(a + 0.5 + k * 17.0, b + w - 14.2, 16.6, 14.0), "floors": rng.randi_range(2, 4), "style": rng.randi_range(0, 3), "side": 1, "shop": rng.randi_range(1, 12)})
		"I":
			out.append({"kind": "warehouse", "rect": Rect2(a + 2, b + 3, w - 4, 20), "floors": 2, "style": rng.randi_range(0, 2)})
			out.append({"kind": "warehouse", "rect": Rect2(a + 2, b + 30, 26, 19), "floors": 2, "style": rng.randi_range(0, 2)})
		"G":
			out.append({"kind": "kiosk", "rect": Rect2(a + 14, b + 38, 24, 11), "floors": 1, "style": 0})
		"M":
			out.append({"kind": "garage", "rect": Rect2(a + 4, b + 26, w - 8, 22), "floors": 2, "style": 0})
	return out

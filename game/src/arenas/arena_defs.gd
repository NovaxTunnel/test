class_name ArenaDefs
## Data for the twelve arenas.

const LIST := [
	{"id": "forest", "name": "جنگل جادویی", "desc": "درختان کهن، قارچ‌های درخشان و کرم‌های شب‌تاب.", "unlock": 1,
		"sky": Color(0.35, 0.65, 0.95), "horizon": Color(0.82, 0.95, 0.85), "sun": Color(1.0, 0.95, 0.8), "angle": Vector3(-52, -35, 0), "energy": 1.15,
		"fog": Color(0.6, 0.82, 0.7), "density": 0.006, "a": Color(0.3, 0.56, 0.2), "b": Color(0.44, 0.68, 0.24), "c": Color(0.86, 0.82, 0.45), "pattern": 0,
		"liquid": [Color(0.08, 0.34, 0.5), Color(0.18, 0.62, 0.65), Color(0.85, 1.0, 0.95), 0.0], "props": ["tree", "mushroom", "bush"], "obstacle": "mushroom", "particles": "fireflies", "grass": Color(0.36, 0.68, 0.22)},
	{"id": "frozen", "name": "پادشاهی یخ‌زده", "desc": "کاج‌های برفی و ستون‌های یخ زیر آسمانی سرد.", "unlock": 1,
		"sky": Color(0.38, 0.55, 0.85), "horizon": Color(0.85, 0.92, 1.0), "sun": Color(0.85, 0.92, 1.0), "angle": Vector3(-42, 30, 0), "energy": 0.95,
		"fog": Color(0.75, 0.85, 0.98), "density": 0.008, "a": Color(0.66, 0.8, 0.92), "b": Color(0.83, 0.9, 0.98), "c": Color(0.35, 0.65, 0.9), "pattern": 1,
		"liquid": [Color(0.1, 0.24, 0.48), Color(0.3, 0.55, 0.78), Color(1.0, 1.0, 1.0), 0.0], "props": ["pine", "icespike", "rock"], "obstacle": "icespike", "particles": "snow", "grass": null},
	{"id": "volcano", "name": "میدان آتشفشان", "desc": "صخره‌های داغ در دل دریای گدازه.", "unlock": 1,
		"sky": Color(0.2, 0.06, 0.1), "horizon": Color(0.95, 0.4, 0.18), "sun": Color(1.0, 0.72, 0.52), "angle": Vector3(-55, 50, 0), "energy": 0.95,
		"fog": Color(0.45, 0.14, 0.1), "density": 0.01, "a": Color(0.2, 0.13, 0.14), "b": Color(0.32, 0.2, 0.18), "c": Color(1.0, 0.42, 0.08), "pattern": 2,
		"liquid": [Color(0.7, 0.08, 0.0), Color(1.0, 0.45, 0.02), Color(1.0, 0.85, 0.3), 1.1], "props": ["volcano", "rock", "deadtree"], "obstacle": "rock", "particles": "embers", "grass": null},
	{"id": "temple", "name": "معبد باستانی", "desc": "ستون‌های شکسته و مشعل‌هایی که هنوز روشن‌اند.", "unlock": 1,
		"sky": Color(0.3, 0.5, 0.82), "horizon": Color(1.0, 0.82, 0.6), "sun": Color(1.0, 0.86, 0.62), "angle": Vector3(-38, -55, 0), "energy": 1.15,
		"fog": Color(0.78, 0.68, 0.52), "density": 0.006, "a": Color(0.58, 0.52, 0.42), "b": Color(0.66, 0.6, 0.48), "c": Color(0.3, 0.42, 0.32), "pattern": 3,
		"liquid": [Color(0.06, 0.28, 0.26), Color(0.16, 0.5, 0.42), Color(0.75, 0.95, 0.8), 0.0], "props": ["pillar", "tree", "torch"], "obstacle": "pillar", "particles": "leaves", "grass": Color(0.45, 0.62, 0.28)},
	{"id": "crystal", "name": "دره‌ی بلور", "desc": "بلورهای غول‌پیکری که آرام می‌تپند.", "unlock": 2,
		"sky": Color(0.16, 0.1, 0.36), "horizon": Color(0.72, 0.45, 0.9), "sun": Color(0.92, 0.82, 1.0), "angle": Vector3(-58, 20, 0), "energy": 0.9,
		"fog": Color(0.38, 0.22, 0.58), "density": 0.009, "a": Color(0.26, 0.2, 0.42), "b": Color(0.34, 0.27, 0.54), "c": Color(0.45, 0.85, 0.95), "pattern": 4,
		"liquid": [Color(0.12, 0.06, 0.3), Color(0.38, 0.22, 0.65), Color(0.6, 0.95, 1.0), 0.25], "props": ["crystal", "crystal", "rock"], "obstacle": "crystal", "particles": "sparkles", "grass": null},
	{"id": "sky", "name": "جزیره‌های آسمانی", "desc": "نبرد بالای ابرها، کنار جزیره‌های شناور.", "unlock": 3,
		"sky": Color(0.18, 0.46, 0.92), "horizon": Color(0.78, 0.9, 1.0), "sun": Color(1.0, 0.97, 0.88), "angle": Vector3(-50, -15, 0), "energy": 1.2,
		"fog": Color(0.75, 0.86, 1.0), "density": 0.004, "a": Color(0.45, 0.72, 0.3), "b": Color(0.6, 0.8, 0.38), "c": Color(0.95, 0.92, 0.75), "pattern": 0,
		"liquid": [Color(0.62, 0.74, 0.95), Color(0.95, 0.97, 1.0), Color(1.0, 1.0, 1.0), 0.12], "props": ["island", "tree", "bush"], "obstacle": "rock", "particles": "petals", "grass": Color(0.55, 0.8, 0.32)},
	{"id": "underwater", "name": "قلمرو زیر آب", "desc": "مرجان‌ها، جلبک‌های رقصان و حباب‌های سرگردان.", "unlock": 4,
		"sky": Color(0.01, 0.12, 0.24), "horizon": Color(0.05, 0.45, 0.58), "sun": Color(0.6, 0.9, 1.0), "angle": Vector3(-68, 10, 0), "energy": 0.95,
		"fog": Color(0.03, 0.34, 0.48), "density": 0.016, "a": Color(0.6, 0.62, 0.46), "b": Color(0.42, 0.55, 0.46), "c": Color(0.75, 0.9, 0.7), "pattern": 5,
		"liquid": null, "props": ["coral", "kelp", "rock"], "obstacle": "coral", "particles": "bubbles", "grass": Color(0.12, 0.55, 0.42)},
	{"id": "shadow", "name": "سرزمین سایه", "desc": "درختان خشکیده زیر ماهی بنفش.", "unlock": 5,
		"sky": Color(0.04, 0.02, 0.1), "horizon": Color(0.32, 0.1, 0.38), "sun": Color(0.7, 0.6, 1.0), "angle": Vector3(-48, 60, 0), "energy": 0.75,
		"fog": Color(0.16, 0.06, 0.24), "density": 0.014, "a": Color(0.17, 0.13, 0.24), "b": Color(0.24, 0.17, 0.32), "c": Color(0.75, 0.2, 0.75), "pattern": 2,
		"liquid": [Color(0.04, 0.01, 0.08), Color(0.2, 0.06, 0.3), Color(0.8, 0.3, 0.9), 0.3], "props": ["deadtree", "rock", "lantern"], "obstacle": "deadtree", "particles": "wisps", "grass": Color(0.28, 0.14, 0.38)},
	{"id": "gardens", "name": "باغ‌های معلق", "desc": "شکوفه‌های صورتی، فانوس‌ها و گلبرگ‌های رقصان.", "unlock": 6,
		"sky": Color(0.45, 0.6, 0.95), "horizon": Color(1.0, 0.82, 0.88), "sun": Color(1.0, 0.92, 0.9), "angle": Vector3(-46, -30, 0), "energy": 1.1,
		"fog": Color(0.95, 0.8, 0.9), "density": 0.006, "a": Color(0.42, 0.66, 0.34), "b": Color(0.55, 0.74, 0.4), "c": Color(0.98, 0.7, 0.82), "pattern": 0,
		"liquid": [Color(0.25, 0.45, 0.72), Color(0.55, 0.75, 0.92), Color(1.0, 0.9, 0.95), 0.05], "props": ["blossom", "lantern", "island"], "obstacle": "blossom", "particles": "petals", "grass": Color(0.5, 0.76, 0.36)},
	{"id": "desert", "name": "ویرانه‌های کویر", "desc": "کاکتوس‌ها و ستون‌های فرورفته در شن.", "unlock": 7,
		"sky": Color(0.28, 0.58, 0.9), "horizon": Color(1.0, 0.85, 0.55), "sun": Color(1.0, 0.9, 0.66), "angle": Vector3(-62, 25, 0), "energy": 1.25,
		"fog": Color(0.95, 0.78, 0.52), "density": 0.005, "a": Color(0.84, 0.64, 0.36), "b": Color(0.92, 0.74, 0.44), "c": Color(0.98, 0.86, 0.6), "pattern": 5,
		"liquid": null, "props": ["cactus", "pillar", "rock"], "obstacle": "pillar", "particles": "sand", "grass": null},
	{"id": "castle", "name": "دژ رازها", "desc": "برج‌های بلند، پرچم‌ها و مشعل‌های آبی.", "unlock": 8,
		"sky": Color(0.06, 0.1, 0.28), "horizon": Color(0.28, 0.35, 0.65), "sun": Color(0.72, 0.8, 1.0), "angle": Vector3(-50, -45, 0), "energy": 0.9,
		"fog": Color(0.16, 0.2, 0.42), "density": 0.008, "a": Color(0.34, 0.34, 0.46), "b": Color(0.42, 0.4, 0.54), "c": Color(0.85, 0.7, 0.35), "pattern": 3,
		"liquid": [Color(0.02, 0.05, 0.18), Color(0.1, 0.22, 0.45), Color(0.5, 0.7, 1.0), 0.1], "props": ["tower", "torch", "pine"], "obstacle": "pillar", "particles": "wisps", "grass": null},
	{"id": "cosmic", "name": "میدان کیهانی", "desc": "سکویی میان ستاره‌ها و سیاره‌ها.", "unlock": 9,
		"sky": Color(0.01, 0.01, 0.05), "horizon": Color(0.12, 0.06, 0.28), "sun": Color(0.82, 0.78, 1.0), "angle": Vector3(-55, 40, 0), "energy": 0.95,
		"fog": Color(0.05, 0.03, 0.14), "density": 0.003, "a": Color(0.1, 0.09, 0.24), "b": Color(0.15, 0.12, 0.34), "c": Color(0.45, 0.4, 0.95), "pattern": 6,
		"liquid": null, "props": ["planet", "crystal", "asteroid"], "obstacle": "asteroid", "particles": "stars", "grass": null},
]

static func get_def(id: String) -> Dictionary:
	for a in LIST:
		if a.id == id:
			return a
	return LIST[0]

const RADIUS := 13.0

## Obstacle circles; layouts are mirrored so neither side has an advantage.
static func obstacles(id: String) -> Array:
	var i := 0
	for k in LIST.size():
		if LIST[k].id == id:
			i = k
	var out := []
	var r := 1.0 + (i % 3) * 0.12
	match i % 4:
		0: out = [[Vector2(5.5, 0), r], [Vector2(-5.5, 0), r]]
		1: out = [[Vector2(4.6, 4.2), r * 0.9], [Vector2(-4.6, -4.2), r * 0.9], [Vector2(-5.8, 3.6), r * 0.75], [Vector2(5.8, -3.6), r * 0.75]]
		2: out = [[Vector2(0, 0), r * 1.3], [Vector2(8, 0), r * 0.8], [Vector2(-8, 0), r * 0.8]]
		3: out = [[Vector2(3.2, 0), r * 0.8], [Vector2(-3.2, 0), r * 0.8], [Vector2(0, 0), 0.0]]
	return out.filter(func(o): return o[1] > 0.0)

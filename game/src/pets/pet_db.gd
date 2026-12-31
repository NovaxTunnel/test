class_name PetDB
## Cached access to every PetDef resource.

static var _pets: Array = []

static func all() -> Array:
	if _pets.is_empty():
		var files := []
		for f in DirAccess.get_files_at("res://resources/pets"):
			var n := f.trim_suffix(".remap")
			if n.ends_with(".tres") or n.ends_with(".res"):
				files.append(n)
		files.sort()
		for f in files:
			_pets.append(load("res://resources/pets/" + f))
	return _pets

static func get_pet(id: int) -> PetDef:
	var a := all()
	return a[clampi(id, 0, a.size() - 1)]

static func count() -> int:
	return all().size()

const RARITY_NAMES := ["معمولی", "کمیاب", "حماسی", "افسانه‌ای"]
const RARITY_COLORS := [Color(0.72, 0.76, 0.85), Color(0.3, 0.65, 1.0), Color(0.76, 0.4, 1.0), Color(1.0, 0.72, 0.2)]
const ROLE_NAMES := {"striker": "مهاجم", "tank": "مدافع", "speedster": "چابک", "support": "پشتیبان", "controller": "کنترل‌گر", "artillery": "دورزن"}
const STYLE_NAMES := {"fly": "پرواز", "float": "شناور", "slither": "خزیدن", "hop": "جهیدن", "heavy": "سنگین‌قدم", "walk": "راه‌رفتن", "run": "دویدن"}
const PRICES := [250, 500, 900, 1600]

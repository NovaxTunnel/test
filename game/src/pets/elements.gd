class_name Elements
## Element identity, colours and interaction chart.

const ORDER := ["fire", "ice", "lightning", "nature", "earth", "water", "wind", "shadow", "light", "crystal", "cosmic", "mystic"]

const INFO := {
	"fire": {"name": "آتش", "color": Color(1.0, 0.42, 0.14), "color2": Color(1.0, 0.82, 0.3), "status": "burn"},
	"ice": {"name": "یخ", "color": Color(0.55, 0.85, 1.0), "color2": Color(0.93, 0.98, 1.0), "status": "freeze"},
	"lightning": {"name": "صاعقه", "color": Color(1.0, 0.87, 0.15), "color2": Color(0.55, 0.75, 1.0), "status": "shock"},
	"nature": {"name": "طبیعت", "color": Color(0.35, 0.75, 0.28), "color2": Color(1.0, 0.6, 0.75), "status": "root"},
	"earth": {"name": "خاک", "color": Color(0.68, 0.48, 0.28), "color2": Color(0.9, 0.74, 0.45), "status": "break"},
	"water": {"name": "آب", "color": Color(0.16, 0.52, 0.95), "color2": Color(0.45, 0.92, 0.95), "status": "wet"},
	"wind": {"name": "باد", "color": Color(0.45, 0.9, 0.72), "color2": Color(0.88, 1.0, 0.95), "status": "slow"},
	"shadow": {"name": "سایه", "color": Color(0.38, 0.2, 0.55), "color2": Color(0.9, 0.25, 0.65), "status": "weaken"},
	"light": {"name": "نور", "color": Color(1.0, 0.93, 0.66), "color2": Color(1.0, 0.72, 0.3), "status": "blind"},
	"crystal": {"name": "بلور", "color": Color(0.88, 0.45, 0.92), "color2": Color(0.55, 0.95, 1.0), "status": "break"},
	"cosmic": {"name": "کیهان", "color": Color(0.3, 0.27, 0.72), "color2": Color(0.75, 0.6, 1.0), "status": "slow"},
	"mystic": {"name": "راز", "color": Color(0.1, 0.7, 0.68), "color2": Color(0.98, 0.55, 0.9), "status": "weaken"},
}

const STRONG := {
	"fire": ["ice", "nature"], "ice": ["wind", "nature"], "lightning": ["water", "wind"],
	"nature": ["water", "earth"], "earth": ["lightning", "fire"], "water": ["fire", "earth"],
	"wind": ["earth", "crystal"], "shadow": ["mystic", "cosmic"], "light": ["shadow", "crystal"],
	"crystal": ["ice", "lightning"], "cosmic": ["mystic", "light"], "mystic": ["light", "shadow"],
}

const STATUS_NAMES := {
	"burn": "سوختگی", "freeze": "انجماد", "shock": "برق‌گرفتگی", "root": "ریشه‌بند", "break": "زره‌شکنی",
	"wet": "خیس", "slow": "کندی", "weaken": "ضعف", "blind": "خیرگی", "haste": "شتاب", "regen": "ترمیم",
}

static func multiplier(attacker: String, defender: String) -> float:
	if STRONG.get(attacker, []).has(defender):
		return 1.25
	if STRONG.get(defender, []).has(attacker):
		return 0.85
	return 1.0

static func title(e: String) -> String:
	return INFO[e]["name"]

static func color(e: String) -> Color:
	return INFO[e]["color"]

static func color2(e: String) -> Color:
	return INFO[e]["color2"]

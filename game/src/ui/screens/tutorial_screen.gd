extends Control

const PAGES := [
	["به میدان خوش آمدی", "سال‌هاست که دوازده تیره‌ی پت‌ها در جشنواره‌ی «میدان افسانه‌ها» زور خود را می‌آزمایند. امسال نوبت همراه توست. تو خودِ پت را کنترل می‌کنی؛ پس چشم از میدان برندار!"],
	["حرکت و ضربه", "سمت چپ صفحه را بگیر و بکش تا پت حرکت کند. دکمه‌ی بزرگ «ضربه» را نگه دار تا پشت‌سرهم حمله کنی. هدف‌گیری خودکار است؛ برای قفل کردن روی یک دشمن، روی او بزن."],
	["توانایی‌ها", "«ویژه» و «دفاع» انرژی می‌خواهند. «حرکت» توانایی جابه‌جایی پت توست و «جاخالی» لحظه‌ای تو را آسیب‌ناپذیر می‌کند. حلقه‌ی طلایی که پر شد، ضربه‌ی «نهایی» آماده است."],
	["واکنش عنصرها", "هر تیره بر دو تیره برتری دارد. ترکیب‌ها را امتحان کن: صاعقه روی حریفِ خیس، آتش روی حریف منجمد، باد روی حریف سوخته. دایره‌های سرخ روی زمین یعنی خطر؛ از آن‌ها بیرون برو."],
	["پیشرفت", "با هر مبارزه سکه و تجربه می‌گیری. پت‌های تازه بخر، ارتقا بده و در سطح هفت و چهارده تکاملشان بده. در بازی دونفره سطح همه برابر است تا مهارت برنده را مشخص کند."],
]

var page := 0
var title: Label
var text: Label
var next: Button
var counter: Label

func _ready() -> void:
	var v := UI.page(self, "آموزش", on_back)
	var row := UI.hbox(24)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(row)
	var preview := PetPreview.new()
	row.add_child(preview)
	preview.show_pet(PetDB.get_pet(Save.data.selected), 2)
	var p := UI.panel()
	p.custom_minimum_size.x = 860
	row.add_child(p)
	var box := UI.vbox(20)
	p.add_child(box)
	title = UI.label("", 46, UI.GOLD)
	box.add_child(title)
	text = UI.paragraph("", 32, Color.WHITE)
	box.add_child(text)
	box.add_child(UI.spacer())
	counter = UI.label("", 24, UI.MUTED)
	box.add_child(counter)
	next = UI.button("بعدی", func():
		page += 1
		if page >= PAGES.size():
			on_back()
		else:
			_show(), UI.PINK, 34)
	box.add_child(next)
	_show()

func _show() -> void:
	title.text = PAGES[page][0]
	text.text = PAGES[page][1]
	counter.text = "صفحه‌ی %s از %s" % [Fa.num(page + 1), Fa.num(PAGES.size())]
	next.text = "بزن بریم" if page == PAGES.size() - 1 else "بعدی"

func on_back() -> void:
	Save.data.tutorial_seen = true
	Save.save_game()
	Game.goto("menu")

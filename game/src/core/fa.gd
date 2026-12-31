class_name Fa
## Persian formatting helpers.

const DIGITS := ["۰", "۱", "۲", "۳", "۴", "۵", "۶", "۷", "۸", "۹"]

static func num(value: Variant) -> String:
	var s := str(value)
	var out := ""
	for c in s:
		if c >= "0" and c <= "9":
			out += DIGITS[c.unicode_at(0) - 48]
		elif c == ".":
			out += "٫"
		else:
			out += c
	return out

static func clock(seconds: float) -> String:
	var t := maxi(0, int(ceil(seconds)))
	return num("%d:%02d" % [t / 60, t % 60])

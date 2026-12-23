class_name UiText
extends RefCounted
## Small helpers for words and numbers on screen.

static func money(v: float) -> String:
	var n := roundi(absf(v)); var s := str(n); var o := ""
	if n >= 10000000: o = "%.1fM" % (n / 1000000.0)
	else:
		while s.length() > 3: o = "," + s.right(3) + o; s = s.left(-3)
		o = s + o
	return ("-$" if v <= -0.5 else "$") + o
static func price(v: float) -> String: return "Free" if v <= 0.0 else ("$%d" % int(v) if is_equal_approx(v, roundf(v)) else "$%.2f" % v)
static func time(s: float) -> String:
	var n := maxi(0, ceili(s))
	if n < 60: return "%ds" % n
	if n < 3600: return "%dm %02ds" % [n / 60, n % 60] if n < 600 else "%dm" % (n / 60)
	return "%dh %02dm" % [n / 3600, (n % 3600) / 60] if n < 86400 else "%dd %dh" % [n / 86400, (n % 86400) / 3600]
## Names come from people, sometimes from another computer: keep them short and plain.
static func clean(s: String, most := 24) -> String:
	var o := ""
	for c in s.strip_edges():
		var u := c.unicode_at(0)
		if (u >= 32 and u < 127) and c != "<" and c != ">" and c != "[" and c != "]": o += c
	return o.left(most).strip_edges()
static func plural(n: int, one: String, many := "") -> String: return "%d %s" % [n, one if n == 1 else (many if many != "" else one + "s")]

extends SceneTree
## Closes, runs and rates the ready-made tracks in designs.txt. When all are good it writes src/rides/designs.gd. ./t.sh designs 110
## A track is not good when it does not run, does not fit together, or carries a warning. "-- write" writes the good ones anyway, "-- only=comet" looks at one kind and writes nothing.
func _init() -> void:
	var only := ""
	var force := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="): only = a.substr(5)
		if a == "write": force = true
	Track.piece("st")
	var out := []
	var bad := 0
	for row in FileAccess.get_file_as_string("res://tests/designs.txt").split("\n", false):
		var c := row.split("|")
		var key := c[0].strip_edges()
		if only != "" and key != only: continue
		var line_ := _made(key, c[1].strip_edges(), c[2].strip_edges())
		if line_ == "": bad += 1
		else: out.append(line_)
	if only == "" and (bad == 0 or force):
		var f := FileAccess.open("res://src/rides/designs.gd", FileAccess.WRITE)
		f.store_string(HEAD + "\n".join(out) + TAIL)
	print(bad, " bad")
	quit()
func _made(key: String, title: String, short: String) -> String:
	var words := PackedStringArray()
	for w in short.split(" ", false):
		var q := w.split("*")
		for i in (int(q[1]) if q.size() > 1 else 1): words.append(q[0])
	var type: Dictionary = Catalog.TRACKS[key]
	var under := type.has("under")
	var h := Track.Head.on(Vector2i(100, 100), 40 + (7 if under else 2), 0)
	var ln := Track.line(h, words)
	var used := {}
	for e in Track.cells(ln, words, under):
		var k := Vector2i(e[0], e[1])
		used[k] = used.get(k, []) + [e]
	var taken := func(cs: Array) -> bool:
		for e in cs:
			if e[2] < h.y - (9 if under else 2): return true
			for o in used.get(Vector2i(e[0], e[1]), []): if e[2] < o[3] and e[3] > o[2]: return true
		return false
	var home := 0
	if not ln.closed: # the way home, as the wand in the game would lay it
		var speed: float = Physics.run(type, words, ln, true).get("end", 0.0)
		var search := Track.Homing.new(type, ln.heads[-1], ln.heads[0], taken, 30000, speed)
		search.go(1 << 40)
		var way := search.out if not search.out.is_empty() else Track.finish(type, ln.heads[-1], ln.heads[0], taken, 20000)
		home = way.size()
		var kind := Planner.Comfort.new(type, h, words + way, words.size())
		kind.go(1 << 40)
		words = kind.list
		ln = Track.line(h, words)
	var r := Physics.run(type, words, ln)
	var why := str(r.why)
	for w in words: if not Track.allowed(type, w): why += " %s is not for this kind of track." % w
	if not ln.closed: why += " It does not join up."
	var cells := Track.cells(ln, words, under)
	var kn := Track.knot(words, cells)
	if not kn.is_empty(): why += " Piece %d runs into piece %d." % [kn[0], kn[1]]
	var lo := Vector2i(999, 999)
	var hi := Vector2i.ZERO
	for e in cells:
		lo = Vector2i(mini(lo.x, e[0]), mini(lo.y, e[1]))
		hi = Vector2i(maxi(hi.x, e[0]), maxi(hi.y, e[1]))
	if why == "" and r.warn != "": why = "Warning: " + r.warn
	print("%s %-7s %-21s size %dx%d, home %d | %.0fs %.0fm %.0fkm/h drop %.0fm g %.1f/%.1f side %.1f | fun %.1f thrill %.1f queasy %.1f | $%d, %.0fs | %s" % ["ok " if why == "" else "BAD", key, title, hi.x - lo.x + 1, hi.y - lo.y + 1, home,
		r.get("time", 0), r.get("metres", 0), r.get("kmh", 0), r.get("fall", 0), r.get("gmax", 0), r.get("gmin", 0), r.get("lat", 0), r.get("buzz", 0), r.get("thrill", 0), r.get("queasy", 0), Track.cost(type, words), Track.time(type, words), why])
	if why != "": print("      ", " ".join(words))
	return "" if why != "" else "\t{ key = \"%s\", name = \"%s\", list = \"%s\" }," % [key, title, " ".join(words)]
const HEAD := "class_name Designs
extends RefCounted
## Ready-made tracks. Written by tests/designs.gd, which has run every one of them. Change tests/designs.txt instead of this.

const LIST := [
"
const TAIL := "
]
static func of(key: String) -> Array: return LIST.filter(func(d: Dictionary) -> bool: return d.key == key)
"

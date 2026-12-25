extends SceneTree
## Queue lines. The ones laid by the game for every kind of ride in many places, and those a player changes. ./t.sh lines 110. Options: -- show draws them, -- park only the sample park,
## -- hand only the changes by hand and trenches, -- corners only small full parks, -- luck=5000 other random changes, and -- secs=90 more of them
var bad := 0
var parts := 0
var show := false
func ok(what: String, v: bool, more := "") -> void:
	if not v: bad += 1; print("  FAIL ", what, "  ", more)
var _kept := {}
func fresh(sd := 7) -> Park: # flat, empty land behind the gate, with a street
	if not _kept.has(sd): _kept[sd] = var_to_bytes(_make(sd).co.pack())
	var c := Company.new(); c.unpack(bytes_to_var(_kept[sd])); return c.park()
func _make(sd: int) -> Park:
	var co := Company.new(); co.begin("Lines", true, sd); var p := co.park(); var g := p.land.gate
	for y in range(g.y / 16 - 4, g.y / 16 + 1): for x in range(g.x / 16 - 3, g.x / 16 + 4): p.act({ a = "land", p = y * Land.PN + x })
	var lv := p.land.h[(g.y - 3) * Land.N + g.x]
	for y in range(g.y - 70, g.y - 1): for x in range(g.x - 48, g.x + 48): p.land.h[y * Land.N + x] = lv; p.land.water[y * Land.N + x] = 0; p.land.tree[y * Land.N + x] = 0
	p.act({ a = "path", c = Planner.slopes(p, Planner.corner(Vector2i(g.x, g.y - 6), Vector2i(g.x, g.y - 40)), lv), s = 0 })
	p.act({ a = "path", c = Planner.slopes(p, Planner.corner(Vector2i(g.x - 20, g.y - 20), Vector2i(g.x + 20, g.y - 20)), lv), s = 0 })
	return p
func draw(p: Park, box: Rect2i) -> void:
	for y in range(box.position.y, box.end.y):
		var t := ""
		for x in range(box.position.x, box.end.x):
			var c := "."
			if p.at(x, y) > 0: c = "#"
			for l in p.net.columns.get(Vector2i(x, y), []):
				var i: int = p.net.at[Vector3i(x, y, l)]; c = "+"
				if p.net.queue[i] == 1: c = ["o", "|", "-", "L", "|", "|", "F", "x", "-", "J", "-", "x", "7", "x", "x", "x"][p.net.mask(i)]
			for r: Ride in p.rides.values():
				if r.sort != "shop" and r.door.x == x and r.door.y == y: c = "D" if c != "." else "d"
				elif r.sort != "shop" and r.out.x == x and r.out.y == y: c = "E" if c != "." else "e"
			t += c + " "
		print("    ", t)
func _init() -> void:
	var args := OS.get_cmdline_user_args(); show = "show" in args
	var luck := 1; for a in args: if a.begins_with("luck="): luck = int(a.get_slice("=", 1))
	for a in args: if a.begins_with("secs="): _long = int(a.get_slice("=", 1)) * 1000
	var all := not ("park" in args or "hand" in args or "corners" in args or show); var due := 0
	if all or show: due += 1; _every_ride()
	if all or "hand" in args: due += 7; _by_hand(); _side_by_side(); _waiting(); _moving(); _old_parks(); _trenches(luck); _at_random(luck)
	if all or "corners" in args: due += 1; _in_corners(luck, "corners" in args)
	if all or "park" in args: due += 1; _demo()
	ok("every part came to its end", parts == due, "%d of %d" % [parts, due])
	print("BAD " if bad else "ALL GOOD ", bad); quit()

## What does not fit together in the paths of a park, or "".
func wrong(p: Park) -> String:
	var net := p.net; var whose := {}
	for r: Ride in p.rides.values():
		if r.sort == "shop": continue
		var l := p.line_of(r)
		for k in l.size():
			if whose.has(l[k]): return "%s and %s share a piece" % [r.title, whose[l[k]]]
			whose[l[k]] = r.title; var out := 0
			for d in 4:
				var o := net.link[l[k] * 4 + d]
				if o < 0 or (k > 0 and o == l[k - 1]) or (k < l.size() - 1 and o == l[k + 1]): continue
				if k == l.size() - 1 and net.queue[o] == 0: out += 1; continue
				return "piece %d of the line of %s leads to %s, %s" % [k, r.title, net.cell[o], "another line" if net.queue[o] == 1 else "a path"]
			if out > 1: return "the line of %s ends at %d paths" % [r.title, out]
	for i in net.cell.size():
		if net.cell[i].x < 0: continue
		if net.at.get(net.cell[i], -1) != i: return "piece %d is lost" % i
		if not p.busy.has(Vector2i(net.cell[i].x, net.cell[i].y)): return "nothing keeps the room of %s" % net.cell[i]
		for d in 4: var o := net.link[i * 4 + d]; if o >= 0 and net.link[o * 4 + (d + 2) % 4] != i: return "a link that goes one way only"
	for r: Ride in p.rides.values():
		for g: Guest in r.queue: if g.mode != Guest.LINE or g.ride != r: return "somebody waits for %s and does not know" % r.title
	for c in net.cell: if c.x >= 0 and p.land.height(c.x, c.y) > c.z: return "the path at %s runs inside the earth" % c
	return "" if way_in(p) else "nobody can come in"
static func way_in(p: Park) -> bool: var a := p.entrance(); var b := p.inside_gate(); return a >= 0 and b >= 0 and p.net.field(b).far[a] < 1 << 20
static func in_the_air(p: Park) -> Array: return p.decor.values().filter(func(e: Array) -> bool: return e[6] != p.land.height(e[1], e[2]))
func same_again(p: Park) -> bool: # does it come back from a save as it is?
	var c := Company.new(); c.unpack(bytes_to_var(var_to_bytes(p.co.pack()))); return c.park().mark() == p.mark()
func put(p: Park, k: String, x: int, back: int, side := 1) -> Ride: # beside the street that runs from left to right. side: 1 behind it, -1 before it
	var y: int = p.land.gate.y - 20 - int(Catalog.RIDES[k].d) - back if side == 1 else p.land.gate.y - 19 + back
	var no := p.act({ a = "build", k = k, x = x, y = y, r = 1 if side == 1 else 3 })
	if no != "": ok("%s can stand there" % k, false, no); return null
	return p.rides.values()[-1]
func line(p: Park, r: Ride) -> Array:
	var o := []
	for i in p.line_of(r): o.append(p.net.cell[i])
	return o
func reaches(p: Park, r: Ride) -> bool: var l := p.line_of(r); return not l.is_empty() and p.net.joined(l[0])
func ends_at(p: Park, r: Ride) -> Vector3i:
	var l := p.line_of(r)
	for d in 4: var o := p.net.link[l[-1] * 4 + d]; if o >= 0 and p.net.queue[o] == 0: return p.net.cell[o]
	return Vector3i(-1, -1, -1)
func cells(way: Array, goal := Vector3i(-1, -1, -1)) -> Array:
	var o := []; for q: Vector3i in way: o.append_array([q.x, q.y, q.z, 255])
	if goal.x >= 0: o.append_array([goal.x, goal.y, goal.z, 255])
	return o

func _by_hand() -> void:
	var p := fresh(); var g := p.land.gate; var r := put(p, "cups", g.x - 14, 3); var other := put(p, "wheel", g.x + 6, 3)
	ok("lines laid", Approach.plan(p, r).lay(p.act) == "" and Approach.plan(p, other).lay(p.act) == ""); var l0 := line(p, r); var o0 := line(p, other)
	# longer, again and again
	var n := l0.size(); var grew := 0; var t0 := Time.get_ticks_usec()
	for i in 60:
		var c := Approach.longer(p, r)
		if c.is_empty(): break
		var no := p.act({ a = "queue", id = r.id, c = c }); var l := line(p, r)
		if no != "" or l.size() <= n or not reaches(p, r) or wrong(p) != "": ok("longer", false, "step %d: %s %d after %d, %s" % [i, no, l.size(), n, wrong(p)]); break
		n = l.size(); grew += 1
	print("longer: %d steps, from %d to %d pieces, %.1f ms a step" % [grew, l0.size(), n, (Time.get_ticks_usec() - t0) / 1000.0 / maxi(1, grew)])
	ok("a line can grow a lot", n >= 60, str(n)); ok("the other line is as it was", line(p, other) == o0)
	# and shorter
	var cash := p.co.cash; var steps := 0
	for i in 80:
		var c := Approach.shorter(p, r)
		if c.is_empty(): break
		var no := p.act({ a = "queue", id = r.id, c = c }); var l := line(p, r)
		if no != "" or l.size() >= n or not reaches(p, r) or wrong(p) != "": ok("shorter", false, "step %d: %s %d after %d, %s" % [i, no, l.size(), n, wrong(p)]); break
		n = l.size(); steps += 1
	print("shorter: %d steps, down to %d pieces" % [steps, n]); ok("a line can shrink to a few pieces", n <= 4, str(n)); if n > 4: draw(p, Rect2i(r.x - 6, r.y - 2, 22, 13)); ok("pieces taken out give money back", p.co.cash > cash or p.co.free)
	ok("the other line is still as it was", line(p, other) == o0 and same_again(p))
	# the game's own again
	ok("folded again", Approach.plan(p, r).lay(p.act) == "" and reaches(p, r) and line(p, r).size() >= Approach.pieces(Approach.crowd(r)) - 1, str(line(p, r).size()))
	ok("nothing of the old one is left", _loose(p) == 0, str(_loose(p)))
	# a piece taken out ends the line there. The rest does not lie about
	var l := line(p, r); var cut: Vector3i = l[l.size() / 2]
	ok("cut", p.act({ a = "unpath", x = cut.x, y = cut.y, z = cut.z, t = 1 }) == "" and line(p, r) == l.slice(0, l.size() / 2), str(line(p, r).size())); ok("nothing hangs about after the cut", _loose(p) == 0 and wrong(p) == "", wrong(p))
	# drawn anew: straight to the street
	var door := r.door; var way := []; for y in range(door.y, g.y - 20): way.append(Vector3i(door.x, y, door.z))
	ok("drawn straight", p.act({ a = "queue", id = r.id, c = cells(way, Vector3i(door.x, g.y - 20, door.z)) }) == "" and line(p, r) == way and ends_at(p, r) == Vector3i(door.x, g.y - 20, door.z), str(line(p, r)))
	# what is refused, and then nothing at all has changed
	var before := p.mark(); var spare: Vector3i = way[-1]
	var no_ := {
		"starts elsewhere": cells(way.slice(1), Vector3i(door.x, g.y - 20, door.z)), "has a gap": cells([way[0], Vector3i(way[0].x + 2, way[0].y, way[0].z)]),
		"runs into itself": cells([door, door + Vector3i(1, 0, 0), door + Vector3i(1, 1, 0), door + Vector3i(0, 1, 0), door]),
		"goes through the ride": cells([door, door + Vector3i(0, -1, 0)]), "through another line": cells(_reach(door, o0[2])), "into another door": cells(_reach(door, other.door)), "over the way out": cells(_reach(door, other.out)) }
	for k: String in no_: var said := p.act({ a = "queue", id = r.id, c = no_[k] }); ok("refused: " + k, said != "" and p.mark() == before, said)
	ok("no such ride", p.act({ a = "queue", id = 99999, c = [] }) != ""); ok("spare is there", spare.x > 0)
	# a path never cuts through a line, and a street does not become one when that would cut the park in two
	ok("a path stops at a line", p.act({ a = "path", c = cells(way), s = 0, k = 1 }) != "" and line(p, r) == way)
	var street := []; for x in range(door.x, g.x + 1): street.append(Vector3i(x, g.y - 20, door.z))
	ok("the street stays a street", p.act({ a = "queue", id = r.id, c = cells(way + street) }) != "" and line(p, r) == way)
	# across the street and back onto it: that piece belongs to the line by then
	var x0 := door.x; var s0 := g.y - 20
	ok("a line does not end in itself", p.act({ a = "queue", id = r.id, c = cells(way + [Vector3i(x0, s0, door.z), Vector3i(x0, s0 + 1, door.z), Vector3i(x0 + 1, s0 + 1, door.z), Vector3i(x0 + 1, s0, door.z), Vector3i(x0, s0, door.z)]) }) == "The queue line runs into itself." and line(p, r) == way, wrong(p))
	# no line at all, and one again
	ok("taken away", p.act({ a = "queue", id = r.id, c = [] }) == "" and line(p, r).is_empty() and _loose(p) == 0); ok("another one", Approach.plan(p, r).lay(p.act) == "" and reaches(p, r) and wrong(p) == "", wrong(p))
	# the ride goes, and its line with it. In older versions the line stays, and whoever builds there may take it over
	var had := line(p, r); ok("away with its line", p.act({ a = "scrap", id = r.id, l = 1 }) == "" and _loose(p) == 0 and had.all(func(q: Vector3i) -> bool: return not p.net.has(q)))
	r = put(p, "cups", g.x - 14, 3); Approach.plan(p, r).lay(p.act); had = line(p, r); p.act({ a = "scrap", id = r.id }); ok("older versions leave it there", _loose(p) == had.size(), "%d of %d" % [_loose(p), had.size()])
	r = put(p, "cups", g.x - 14, 3); ok("a new ride takes it over", line(p, r).size() == had.size() and wrong(p) == "", wrong(p))
	p.act({ a = "scrap", id = r.id }); var q0: Vector3i = had[3]; ok("one tap clears what belongs to nobody", p.act({ a = "unpath", x = q0.x, y = q0.y, z = q0.z, t = 1 }) == "" and _loose(p) == 0, str(_loose(p)))
	ok("comes back from a save", same_again(p)); parts += 1
func _loose(p: Park) -> int: # pieces of queue line that belong to no ride
	var o := {}; for i in p.net.cell.size(): if p.net.cell[i].x >= 0 and p.net.queue[i] == 1: o[i] = true
	for r: Ride in p.rides.values(): if r.sort != "shop": for i in p.line_of(r): o.erase(i)
	return o.size()
func _reach(a: Vector3i, b: Vector3i) -> Array: # out in front, across, and up to it
	var o := [a]; var y := a.y + 1
	o.append(Vector3i(a.x, y, a.z))
	while o[-1].x != b.x: o.append(o[-1] + Vector3i(signi(b.x - o[-1].x), 0, 0))
	while o[-1].y != b.y: o.append(o[-1] + Vector3i(0, signi(b.y - o[-1].y), 0))
	return o

func _side_by_side() -> void: # lines that lie right beside each other never join
	var p := fresh(); var g := p.land.gate; var a := put(p, "castle", g.x - 18, 5); var b := put(p, "castle", g.x - 18 + a.w, 5); var lv := a.door.z; var y := a.door.y
	var x := mini(a.door.x, b.door.x); var A := a if a.door.x < b.door.x else b; var B := b if A == a else a; var wa := []; var wb := []; var m := (A.door.x + B.door.x) / 2
	for q in range(A.door.x, m + 1): wa.append(Vector3i(q, y, lv))
	for q in range(y + 1, y + 4): wa.append(Vector3i(m, q, lv))
	for q in range(B.door.x, m, -1): wb.append(Vector3i(q, y, lv))
	for q in range(y + 1, y + 4): wb.append(Vector3i(m + 1, q, lv))
	if wa.has(Vector3i(a.out.x, a.out.y, lv)) or wb.has(Vector3i(b.out.x, b.out.y, lv)) or wa.has(Vector3i(b.out.x, b.out.y, lv)) or wb.has(Vector3i(a.out.x, a.out.y, lv)): wa = _down(A.door, 4); wb = _down(B.door, 4)
	ok("two lines", p.act({ a = "queue", id = A.id, c = cells(wa) }) == "" and p.act({ a = "queue", id = B.id, c = cells(wb) }) == "", str(x))
	ok("each has its own", line(p, A) == wa and line(p, B) == wb and wrong(p) == "", wrong(p)); ok("still so after loading", same_again(p))
	# a path laid along both of them only joins their open ends
	var along := []; for q in range(wa[-1].x - 3, wb[-1].x + 4): along.append(Vector3i(q, wa[-1].y + 1, lv))
	ok("a path along the ends", p.act({ a = "path", c = cells(along), s = 1, k = 1 }) == "" and reaches(p, A) == reaches(p, B), "%s %s" % [reaches(p, A), reaches(p, B)]); ok("joined at the end only", wrong(p) == "", wrong(p))
	var up := []
	for q in range(wa[-1].y, wa[1].y - 1, -1): if p.can_path(Vector3i(wa[-1].x - 1, q, lv), 255) == "": up.append(Vector3i(wa[-1].x - 1, q, lv))
	p.act({ a = "path", c = cells(up), s = 1, k = 1 }); ok("a path beside a line leaves it alone", line(p, A) == wa and wrong(p) == "", wrong(p))
	# the longest lines beside each other
	for i in 80:
		var r: Ride = [A, B][i % 2]; var c := Approach.longer(p, r)
		if not c.is_empty(): ok("grows", p.act({ a = "queue", id = r.id, c = c }) == "")
		if wrong(p) != "": ok("grown beside each other", false, wrong(p)); return
	print("side by side: %d and %d pieces" % [line(p, A).size(), line(p, B).size()]); parts += 1
func _down(a: Vector3i, n: int) -> Array:
	var o := []
	for i in n: o.append(a + Vector3i(0, i, 0))
	return o

func _waiting() -> void: # whoever waits stays in line when the line is changed
	var co := Company.new(); co.begin("Demo", true, 7); seed(4); Demo.run(co); var p := co.park(); p.crowd.R.seed = 4; var tried := 0
	for i in 2600: p.step(0.1)
	for r: Ride in p.rides.values():
		if r.sort == "shop" or r.queue.size() < 5 or tried > 5: continue
		tried += 1
		for how in ["longer", "shorter", "folded"]:
			var was: Array = r.queue.duplicate(); var c: Array = Approach.longer(p, r) if how == "longer" else (Approach.shorter(p, r) if how == "shorter" else Approach.plan(p, r).cells())
			if c.is_empty(): continue
			var no := p.act({ a = "queue", id = r.id, c = c }); p.crowd._new_paths(); var left := was.filter(func(g: Guest) -> bool: return not r.queue.has(g)).size(); var out := maxi(0, was.size() - r.cap)
			ok("%s %s: they stay" % [r.title, how], no == "" and left <= out, "%s %d of %d left, room for %d" % [no, left, was.size(), r.cap])
			var last := -1.0; for g: Guest in r.queue: if g.qd < last - 0.6: ok("%s: in order" % r.title, false, "%.2f after %.2f" % [g.qd, last]); break; last = g.qd
			ok("on their line", r.queue.all(func(g: Guest) -> bool: return r.lane.has(g.cell)), r.title); if wrong(p) != "": ok("whole", false, wrong(p))
			for i in 30: p.step(0.1)
	var rode := 0; for r: Ride in p.rides.values(): rode -= r.riders
	for i in 900: p.step(0.1)
	for r: Ride in p.rides.values(): rode += r.riders
	print("waiting: %d rides tried, %d rides taken in the 90 seconds after" % [tried, rode]); ok("enough people waited", tried >= 3, str(tried)); ok("rides go on", rode > 60, str(rode)); parts += 1

func _moving() -> void:
	var p := fresh(); var g := p.land.gate; p.co.free = false; p.co.cash = 90000.0; p.co.unlocked.cups = 1; var r := put(p, "cups", g.x - 14, 0); p.co.hammers = 99; p.act({ a = "hurry", id = r.id }); p.act({ a = "price", id = r.id, v = 3 }); p.act({ a = "name", id = r.id, n = "Pots" })
	r.riders = 321; r.earned = 77.0; r.worn = 0.4; var cash := p.co.cash; var value := r.value()
	ok("door right on the street", Approach.plan(p, r).tight); var s := Approach.step_back(p, r); ok("there is room behind", not s.is_empty())
	var was := Vector2i(r.x, r.y); ok("steps back", p.act({ a = "move", id = r.id, x = s.x, y = s.y, r = s.r }) == "" and Vector2i(r.x, r.y) == Vector2i(s.x, s.y)); ok("for nothing", is_equal_approx(p.co.cash, cash), "%s %s" % [cash, p.co.cash])
	ok("still the same ride", r.riders == 321 and r.earned == 77.0 and r.title == "Pots" and r.price == 3.0 and is_equal_approx(r.value(), value) and r.built, "%s" % [r.title])
	ok("line there now", Approach.plan(p, r).lay(p.act) == "" and line(p, r).size() >= 5 and reaches(p, r) and wrong(p) == "", wrong(p)); ok("nothing keeps the old place", p.can_place("castle", was.x, g.y - 19, 1).why == "", p.can_place("castle", was.x, g.y - 19, 1).why)
	var had := line(p, r); ok("moved across the street", p.act({ a = "move", id = r.id, x = g.x + 8, y = g.y - 16, r = 3 }) == "" and _loose(p) == 0 and had.all(func(q: Vector3i) -> bool: return not p.net.has(q)))
	ok("and connected", Approach.plan(p, r).lay(p.act) == "" and reaches(p, r)); var mark := p.mark()
	for q: Array in [["onto the street", g.x - 3, g.y - 21], ["off the land", 3, 3]]: ok("not " + q[0], p.act({ a = "move", id = r.id, x = q[1], y = q[2], r = 0 }) != "" and p.mark() == mark)
	ok("a step to the side, over its own line", p.act({ a = "move", id = r.id, x = r.x + 1, y = r.y + 1, r = 3 }) == "" and wrong(p) == "", wrong(p)); ok("saved so", same_again(p))
	p.co.unlocked.popcorn = 1; ok("a stall", p.act({ a = "build", k = "popcorn", x = g.x - 6, y = g.y - 19, r = 3 }) == ""); var shop: Ride = p.rides.values()[-1]; p.co.hammers = 99
	ok("not while it is being built", p.act({ a = "move", id = shop.id, x = g.x - 8, y = g.y - 19, r = 3 }) != ""); p.act({ a = "hurry", id = shop.id }); ok("a stall too", p.act({ a = "move", id = shop.id, x = g.x - 8, y = g.y - 19, r = 3 }) == "" and shop.x == g.x - 8); parts += 1

func _old_parks() -> void: # links that older versions made are kept, and older players in a shared park mean the same as ever
	var p := fresh(); var g := p.land.gate; var a := put(p, "castle", g.x - 18, 4); var b := put(p, "castle", g.x - 18 + a.w + 2, 4); var lv := a.door.z
	var wa := _down(a.door, 4); var wb := _down(b.door, 4); var full := func(w: Array) -> Array: return cells(w)
	ok("laid as before", p.act({ a = "path", c = full.call(wa), s = 0, q = true }) == "" and p.act({ a = "path", c = full.call(wb), s = 0, q = true }) == "" and line(p, a) == wa and reaches(p, a), "%s" % reaches(p, a)); ok("loads as it was", same_again(p))
	# one line that runs from door to door and leads nowhere, as it used to happen
	p = fresh(); a = put(p, "castle", g.x - 18, 6); b = put(p, "castle", g.x - 18 + a.w + 2, 6); var A := a if a.door.x < b.door.x else b; var B := b if A == a else a; var way := [A.door, A.door + Vector3i(0, 1, 0)]
	for x in range(A.door.x + 1, B.door.x + 1): way.append(Vector3i(x, A.door.y + 1, lv))
	way.append(B.door); p.act({ a = "path", c = cells(way), s = 0, q = true }); var before := p.net.line_from(p.net.find(A.door.x, A.door.y, lv, 1)).size()
	var c := Company.new(); c.unpack(bytes_to_var(var_to_bytes(p.co.pack()))); var p2 := c.park(); var a2: Ride = p2.rides[A.id]; var b2: Ride = p2.rides[B.id]
	print("one line for two: %d pieces, then %d and %d" % [before, line(p2, a2).size(), line(p2, b2).size()]); ok("each gets its half", before == way.size() and line(p2, a2).size() + line(p2, b2).size() == way.size() and line(p2, a2).size() > 1 and line(p2, b2).size() > 1); ok("whole", wrong(p2) == "", wrong(p2))
	parts += 1

## Paths dug into the ground: through flower beds, and right below the gate.
func dug(a: Vector2i, d: int, lv: int, n := 11) -> Array: # three levels down, along, and up again
	var c := []; var z := lv
	for j in n:
		var q := a + Vector2i(Land.DX[d], Land.DY[d]) * j
		if j < 3: z -= 1; c.append_array([q.x, q.y, z, (d + 2) % 4])
		elif j < n - 3: c.append_array([q.x, q.y, z, 255])
		else: c.append_array([q.x, q.y, z, d]); z += 1
	return c
func _trenches(luck: int) -> void:
	var rnd := RandomNumberGenerator.new(); rnd.seed = luck; var p := fresh(); var g := p.land.gate; var lv := p.street; var made := 0
	for i in 500: p.act({ a = "decor", k = ["oak", "tulips", "birch", "hedge", "fountain"][i % 5], x = g.x + rnd.randi_range(-46, 46), y = g.y - rnd.randi_range(0, 60), q = rnd.randi() % 4, r = 0 })
	var beds := p.decor.size(); ok("a garden to dig in", beds > 200 and in_the_air(p).is_empty(), str(beds))
	for i in 150:
		if p.act({ a = "path", c = dug(Vector2i(g.x + rnd.randi_range(-46, 40), g.y - rnd.randi_range(0, 58)), rnd.randi() % 4, lv), s = 0, k = 1, up = true }) == "": made += 1
	var left := p.decor.size(); ok("no plants in the air", made > 80 and in_the_air(p).is_empty() and p.decor.size() < beds, "%d trenches, %s" % [made, in_the_air(p).slice(0, 3)])
	ok("trenches fit", wrong(p) == "", wrong(p)); ok("they load as they are", same_again(p))
	var open := []; for c in p.net.cell: if c.x >= 0 and c.z < lv: open.append(c)
	for c: Vector3i in open: p.act({ a = "unpath", x = c.x, y = c.y, z = c.z })
	var holes := 0; for c: Vector3i in open: if p.land.height(c.x, c.y) != lv: holes += 1
	ok("the lawn closes over all of them", open.size() > 300 and holes == 0 and in_the_air(p).is_empty() and same_again(p), "%d of %d stay open" % [holes, open.size()])
	p = fresh(); var under := dug(Vector2i(g.x - 5, g.y), 0, lv); var hole := Vector3i(g.x, g.y, lv - 3)
	ok("nobody digs below the gate", p.act({ a = "path", c = under.slice(16, 28), s = 0, k = 1, up = true }) == "The gate is in the way." and p.may_path(hole, 255) != "" and not p.net.has(hole))
	p.act({ a = "path", c = under, s = 0, k = 1, up = true }); ok("only beside it", not p.net.has(hole) and p.net.has(Vector3i(g.x - 2, g.y, lv - 3)) and wrong(p) == "", wrong(p))
	ok("the street stays level", p.act({ a = "path", c = [g.x, g.y - 1, lv, 0], s = 1, k = 1 }) == "Guests need the way in." and p.act({ a = "path", c = [g.x, g.y - 1, lv, 255], s = 1, k = 1 }) == "" and way_in(p))
	# older versions let it happen, and then nobody came any more
	p = fresh(); var r := put(p, "castle", g.x - 12, 4); p.finish_jobs(); Planner.connect_ride(p, r); ok("an old tunnel below the gate", p.act({ a = "path", c = under, s = 0, up = true }) == "" and p.net.has(hole) and p.land.height(g.x, g.y) == lv - 3)
	ok("the way in is still there", p.street == lv and way_in(p)); ok("and after loading", same_again(p)); var c := Company.new(); c.unpack(bytes_to_var(var_to_bytes(p.co.pack()))); var q := c.park()
	ok("at its old height", q.street == lv and way_in(q) and q.busy[Vector2i(g.x + 1, g.y)].any(func(e: Array) -> bool: return e == [lv * 2, lv * 2 + 8, -3]), str(q.busy[Vector2i(g.x + 1, g.y)]))
	for i in 1200: q.step(0.1)
	ok("people come in", q.crowd.count > 5 and r.id in q.rides and (q.rides[r.id] as Ride).riders > 0, "%d there, %d rode" % [q.crowd.count, (q.rides[r.id] as Ride).riders]); ok("the tunnel can go again", q.act({ a = "unpath", x = g.x, y = g.y, z = lv - 3 }) == "" and way_in(q) and q.land.height(g.x, g.y) == lv, str(q.land.height(g.x, g.y)))
	print("trenches: %d dug, %d of %d plants left, %d people came in over the tunnel" % [made, left, beds, q.crowd.count]); parts += 1

## Many changes in any order. After each one everything has to fit together.
var R := RandomNumberGenerator.new()
var said := {}
const KINDS := ["castle", "cups", "wheel", "bumper", "galleon", "carousel"]
var _long := 14000
func _at_random(luck: int) -> void:
	R.seed = luck; var p := fresh(); var g := p.land.gate; var did := {}; var t0 := Time.get_ticks_msec(); var n := 0
	while Time.get_ticks_msec() - t0 < _long and n < 20000:
		n += 1
		var rides: Array = p.rides.values().filter(func(q: Ride) -> bool: return q.sort != "shop")
		var r: Ride = rides[R.randi() % rides.size()] if not rides.is_empty() else null
		var roll := R.randi() % 100; var others := {}; var what: String = "scrap"
		for q: Array in [[9, "build"], [24, "longer"], [38, "shorter"], [52, "drawn"], [62, "cut"], [72, "path"], [78, "unpath"], [88, "folded"], [95, "move"]]:
			if roll < q[0]: what = q[1]; break
		if r == null or (what == "scrap" and rides.size() < 6): what = "build"
		if what == "build" and rides.size() > 13: what = "scrap"
		for q: Ride in rides: if q != r or what == "build": others[q] = line(p, q)
		var no := _luck(p, what, r)
		if no == "": did[what] = did.get(what, 0) + 1
		elif what == "move": said[no] = said.get(no, 0) + 1
		var w := wrong(p)
		for q: Ride in others: if w == "" and p.rides.has(q.id) and line(p, q) != others[q]: w = "the line of %s has changed" % q.title
		if w != "": ok("change %d (%s, luck %d)" % [n, what, luck], false, w); break
		if n % 40 == 0:
			p.step(0.1)
			if not same_again(p): ok("change %d comes back from a save" % n, false); break
	print("at random: %d changes, done %s. No move because: %s" % [n, did, said]); ok("each kind happened", did.size() == 10, str(did)); parts += 1
func _luck(p: Park, what: String, r: Ride) -> String: # one of them. "-" when there was nothing to do
	var g := p.land.gate; var lv := p.land.h[(g.y - 8) * Land.N + g.x]
	match what:
		"build":
			var k: String = KINDS[R.randi() % KINDS.size()]; var f := Planner.fit(p, k, Vector2i(g.x + R.randi_range(-20, 20), g.y - 20), R) if R.randf() < 0.5 else { x = g.x + R.randi_range(-30, 26), y = g.y + R.randi_range(-44, -8), r = R.randi() % 4 }
			if f.is_empty(): return "-"
			var no := p.act({ a = "build", k = k, x = f.x, y = f.y, r = f.r })
			if no == "": Planner.connect_ride(p, p.rides.values()[-1]); p.finish_jobs()
			return no
		"longer", "shorter":
			var c := Approach.longer(p, r) if what == "longer" else Approach.shorter(p, r)
			if c.is_empty(): return "-"
			var no := p.act({ a = "queue", id = r.id, c = c }); ok("what %s says can be laid" % what, no == "", no); return no
		"drawn": # by a hand that is not careful
			var c := [r.door]; var d := R.randi() % 4
			for i in R.randi_range(1, 24):
				if R.randf() < 0.3: d = (d + [1, 3][R.randi() % 2]) % 4
				c.append(c[-1] + Vector3i(Land.DX[d], Land.DY[d], 0))
			return p.act({ a = "queue", id = r.id, c = cells(c) })
		"cut":
			var l := line(p, r)
			if l.is_empty(): return "-"
			var q: Vector3i = l[R.randi() % l.size()]; return p.act({ a = "unpath", x = q.x, y = q.y, z = q.z, t = 1 })
		"path":
			var a := Vector2i(g.x + R.randi_range(-30, 30), g.y + R.randi_range(-44, -6))
			return p.act({ a = "path", c = Planner.slopes(p, Planner.corner(a, a + Vector2i(R.randi_range(-9, 9), R.randi_range(-9, 9))), lv), s = R.randi() % 4, k = 1 })
		"unpath":
			var i := R.randi() % p.net.cell.size(); var q := p.net.cell[i]
			if q.x < 0 or p.net.queue[i] == 1: return "-"
			return p.act({ a = "unpath", x = q.x, y = q.y, z = q.z, t = 1 })
		"folded":
			var w := Approach.plan(p, r)
			if w.why != "" or w.tight: return "-"
			var no := w.lay(p.act); ok("what is planned can be laid", no == "" or w.why_out != "", no); return no
		"move": return p.act({ a = "move", id = r.id, x = r.x + R.randi_range(-14, 14), y = r.y + R.randi_range(-9, 9), r = R.randi() % 4 })
	return p.act({ a = "scrap", id = r.id, l = 1 })
func _every_ride() -> void:
	for back in [1, 2, 3, 4]:
		for k: String in (["castle", "cups", "wheel", "wavepool", "slingshot"] if show else Catalog.RIDES.keys()):
			if Catalog.RIDES[k].has("lake"): continue
			var p := fresh(); var g := p.land.gate; var d: Dictionary = Catalog.RIDES[k]
			var y: int = g.y - 20 - int(d.d) - back; var no := p.act({ a = "build", k = k, x = g.x - 12, y = y, r = 1 })
			if no != "": print(k, " ", no); continue
			var r: Ride = p.rides.values()[-1]; var t0 := Time.get_ticks_usec(); var a := Approach.plan(p, r); var ms := (Time.get_ticks_usec() - t0) / 1000.0
			no = a.lay(p.act)
			p.crowd._new_paths()
			print("%-11s %d back: wants %d (%d pieces), room %d in %d pieces, exit %d, %s, $%d, %.1f ms, score %.1f %s" % [k, back, Approach.crowd(r), a.want, r.cap, r.lane.size(), a.exit.size() - 1, "ok" if no == "" else no, a.price(), ms, a.score, "" if r.cap >= Approach.crowd(r) else "SHORT"])
			if show: draw(p, Rect2i(g.x - 24, g.y - 34 + (3 - back), 26, 15))
	parts += 1
func _demo() -> void: # the sample park: what the lines are worth
	var co := Company.new(); co.begin("Demo", true, 7); seed(4); var t0 := Time.get_ticks_msec(); Demo.run(co); var p := co.park(); p.crowd.R.seed = 4; print("sample park made in ", Time.get_ticks_msec() - t0, " ms")
	var none := 0; var full := 0.0; var steps := 0
	for r: Ride in p.rides.values(): if r.sort != "shop" and p.line_of(r).is_empty(): none += 1
	for i in int(420.0 / 0.1):
		p.step(0.1)
		if i % 20 == 0 and i > 1200:
			steps += 1; for r: Ride in p.rides.values(): if r.sort != "shop" and r.queue.size() >= r.cap: full += 1.0
	var rode := 0; var n := 0
	for r: Ride in p.rides.values(): if r.sort != "shop": rode += r.riders; n += 1; print("  %-22s %d riders, queue %d of %d, rows %d" % [r.title, r.riders, r.queue.size(), r.cap, Planner.rows(p, r)])
	parts += 1
	print("%d rides, %d without a line. %d guests rode %d times in 7 minutes. Mood %.1f. %.1f lines full at a time. Said %s" % [n, none, p.crowd.count, rode, p.crowd.mood(), full / maxi(1, steps), p.crowd.said])

## Small parks that are nearly full, with rides in corners and along the edge of the land. Where plain paths could lead in and out, the game has to find a way in and a way out.
func _in_corners(luck: int, more: bool) -> void:
	var R := RandomNumberGenerator.new(); R.seed = 900 + luck; var n := 0; var lines := 0; var plain := 0; var hopeless := 0; var bad_ := 0; var slow := 0.0; var pieces := 0
	for go in 16 if more else 8:
		var co := Company.new(); co.begin("Corners", true, 40 + go + luck); var p := co.park(); var g := p.land.gate; var mine := []
		for y in range(g.y - 48, g.y - 2): for x in range(g.x - 48, g.x + 48): if p.ours(x, y) == "": mine.append(Vector2i(x, y))
		p.act({ a = "path", c = Planner.slopes(p, Planner.corner(Vector2i(g.x, g.y - 4), Vector2i(g.x, g.y - 14)), p.land.height(g.x, g.y - 4)), s = 0, k = 1 })
		for i in 12:
			var r := _anywhere(p, R, mine)
			if r == null: continue
			var can := not Planner.footpath(p, r).is_empty(); var t0 := Time.get_ticks_usec(); Approach.plan(p, r); slow = maxf(slow, (Time.get_ticks_usec() - t0) / 1000.0); var no := Planner.connect_ride(p, r)
			var l := p.line_of(r); var way_in := reaches(p, r); var d := p.net.find(r.door.x, r.door.y, r.door.z, 1); var o := p.net.find(r.out.x, r.out.y, r.out.z, 1)
			if not way_in and d >= 0 and p.net.queue[d] == 0 and p.net.joined(d): way_in = true; plain += 1
			elif way_in: lines += 1; pieces += l.size()
			var way_out := o >= 0 and p.net.queue[o] == 0 and p.net.joined(o); n += 1
			if wrong(p) != "": ok("nothing gets mixed up", false, wrong(p)); return
			if way_in and way_out: continue
			if not can: hopeless += 1; continue
			bad_ += 1
			if bad_ <= 3: print("  no way %s for %s in park %d: %s" % ["in" if not way_in else "out", r.title, go, no]); draw(p, Rect2i(r.door.x - 14, r.door.y - 12, 28, 24))
	print("corners: %d rides, %d with a line of %.1f pieces on average, %d with a plain path, %d in hopeless places, %d left without a way. Slowest plan %.0f ms" % [n, lines, pieces / float(maxi(1, lines)), plain, hopeless, bad_, slow])
	ok("whoever could walk in and out can do so", bad_ == 0, "%d of %d" % [bad_, n]); parts += 1
func _anywhere(p: Park, R: RandomNumberGenerator, mine: Array) -> Ride:
	var track := R.randf() < 0.5; var d: Dictionary = Designs.LIST[R.randi() % Designs.LIST.size()]; var w := Track.words(d.list); var under: bool = Catalog.TRACKS[d.key].has("under"); var k: String = Catalog.RIDES.keys()[R.randi() % Catalog.RIDES.size()]
	var shapes := []
	if track: for t in 4: shapes.append(Planner.Shape.new(d.key, w, t))
	for i in 400:
		var q: Vector2i = mine[R.randi() % mine.size()]; var lv := p.land.height(q.x, q.y); var turn := R.randi() % 4; var flip := R.randf() < 0.5
		if track:
			if not shapes[turn].fits(p, q, lv): continue
			var h := Track.Head.on(q, lv * 2 + (7 if under else 2), turn)
			if p.may_track(d.key, h, w, flip).why == "" and p.act({ a = "build", k = d.key, s = [h.x2, h.z2, h.y, h.way], l = d.list, flip = flip, n = d.name }) == "": return p.rides.values()[-1]
		elif p.may_place(k, q.x, q.y, turn).why == "" and p.act({ a = "build", k = k, x = q.x, y = q.y, r = turn }) == "": return p.rides.values()[-1]
	return null

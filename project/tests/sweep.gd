extends SceneTree
## Do the sweepers spread out over the park and keep it clean? The sample park with few and with many of them. ./t.sh sweep 100
## With "-- plain" only the numbers, to compare with another version of the game.
var bad := 0
func ok(yes: bool, what: String) -> void:
	if yes: return
	bad += 1
	if bad < 25: print("  WRONG ", what)

func _init() -> void:
	var plain := "plain" in OS.get_cmdline_user_args()
	for many: int in [2, 8, 20]:
		if "8" in OS.get_cmdline_user_args() and many != 8: continue
		var co := Company.new()
		co.begin("Sweep", true, 7)
		Demo.run(co, false)
		var p := co.park()
		var c := p.crowd
		c.R.seed = 5
		for i in many - 2: p.act({ a = "hire", k = "sweeper" })
		for i in 30 * 240: p.step(1.0 / 30.0)
		var spots := 0.0 # dirty path cells
		var near := 0.0  # sweepers with another one beside them
		var n := 0
		var cost := 0
		for i in 30 * 300:
			var u := Time.get_ticks_usec()
			p.step(1.0 / 30.0)
			cost += Time.get_ticks_usec() - u
			if i % 30: continue
			n += 1
			spots += c.dirty.size()
			var at: Array = c.people.filter(func(g: Guest) -> bool: return g.kind == "sweeper").map(func(g: Guest) -> Vector3: return g.to)
			for a: Vector3 in at: if at.any(func(b: Vector3) -> bool: return a != b and a.distance_to(b) < 2.5): near += 1.0 / at.size()
		print("  %d sweepers, %d guests, %d path cells: %.1f dirty at a time, %d%% of the sweepers beside another one, mess %.3f, %.3f ms a step" % [many, c.count, p.net.at.size(), spots / n, roundi(near / n * 100.0), c.mess(), cost / 9000000.0])
		if not plain: check(p, many)
		if not plain and many == 8: changes(p)
	print("BAD " if bad else "ALL GOOD ", bad)
	quit()
## Sweepers come and go, paths are cut and laid while they work.
func changes(p: Park) -> void:
	var c := p.crowd
	var R := RandomNumberGenerator.new()
	R.seed = 3
	var many := 8
	for round in 12:
		if R.randf() < 0.5 and many > 1:
			var s: Dictionary = p.staff.filter(func(q: Dictionary) -> bool: return q.kind == "sweeper")[R.randi() % many]
			ok(p.act({ a = "fire", id = s.id }) == "", "nobody leaves")
			many -= 1
		else:
			ok(p.act({ a = "hire", k = "sweeper" }) == "", "nobody comes")
			many += 1
		for i in 6:
			var q: Vector3i = p.net.cell[R.randi() % p.net.cell.size()]
			if q.x < 0 or q.y > p.land.gate.y - 6: continue
			if R.randf() < 0.5: p.act({ a = "unpath", x = q.x, y = q.y, z = q.z })
			else: p.act({ a = "path", c = [q.x + 1, q.y, q.z, 255, q.x + 2, q.y, q.z, 255], s = 1, q = false })
		for i in 30 * 25: p.step(1.0 / 30.0)
		var had := bad
		check(p, many, false)
		if bad > had: print("  round %d: left %d, own %d, again in %.1f s, posts %s, orders %s, net version %d" % [round, c.brooms._left, c.brooms._own.size(), c.brooms._again - p.clock, c.brooms.post, c.brooms._order.map(func(l: PackedInt32Array) -> int: return l.size()), p.net.version])
	for s in p.staff.duplicate(): p.act({ a = "fire", id = s.id })
	for i in 30 * 20: p.step(1.0 / 30.0)
	# a crowd of them where there is hardly a path
	var g := p.land.gate
	for q: Vector3i in p.net.at.keys(): if q.y < g.y - 5: p.act({ a = "unpath", x = q.x, y = q.y, z = q.z })
	for i in 30: p.act({ a = "hire", k = "sweeper" })
	for i in 30 * 10: p.step(1.0 / 30.0)
	var made := c.brooms.made
	for i in 30 * 20: p.step(1.0 / 30.0)
	ok(c.brooms.ready and c.brooms.who.size() == 30 and not c.brooms.post.has(-1), "30 sweepers and hardly a path: %s" % str(c.brooms.post))
	ok(c.brooms._left == 0 and c.brooms.made - made <= 1, "the pieces are made again and again: %d times in 20 s" % (c.brooms.made - made))
	for s in p.staff.duplicate(): p.act({ a = "fire", id = s.id })
	for i in 30: p.step(1.0 / 30.0)
	ok(c.brooms.who.is_empty() and c.brooms.taken.is_empty() and c.brooms.post.is_empty(), "somebody who has left still sweeps")
	print("    and that holds while sweepers come and go and paths change")
func check(p: Park, many: int, tell := true) -> void:
	var c := p.crowd
	var b := c.brooms
	var net := p.net
	ok(b.ready and b.who.size() == many and b.post.size() == many and b._left == 0, "%d sweepers: %d pieces" % [many, b.post.size()])
	for q in b.taken: ok(b.taken[q].goal == q and b.taken[q] in b.who, "%d sweepers: a place is kept for nobody" % many)
	# every path belongs to one piece, and every piece hangs together
	var far: PackedInt32Array = net.field(p.inside_gate()).far
	var size := {}
	var work := {}
	for i in net.cell.size():
		if net.cell[i].x < 0 or far[i] >= 1 << 20: continue
		var s := b.piece(i)
		ok(s >= 0 and s < many, "%d sweepers: nobody looks after %s" % [many, net.cell[i]])
		size[s] = int(size.get(s, 0)) + 1
		work[s] = float(work.get(s, 0.0)) + b._work(i)
	for s in many:
		ok(b.piece(b.post[s]) == s, "%d sweepers: number %d waits outside its piece" % [many, s])
		var seen := { b.post[s]: 1 }
		var todo := [b.post[s]]
		while not todo.is_empty():
			var i: int = todo.pop_back()
			for d in 4:
				var o := net.link[i * 4 + d]
				if o >= 0 and b.piece(o) == s and not seen.has(o):
					seen[o] = 1
					todo.append(o)
		ok(seen.size() == size.get(s, 0), "%d sweepers: piece %d is in parts, %d of %d" % [many, s, seen.size(), size.get(s, 0)])
	# nobody is on the way to what somebody else is on the way to
	var goals := b.who.filter(func(g: Guest) -> bool: return g.goal >= 0).map(func(g: Guest) -> int: return g.goal)
	for q in goals: ok(goals.count(q) == 1, "%d sweepers: two go to one place" % many)
	if tell: print("    pieces of %s path cells, work %s, rubbish waits %.1f s, %d away from their piece" % [size.values(), work.values().map(func(w: float) -> int: return roundi(w)), b.waits, b.who.filter(func(g: Guest) -> bool: return b.piece(g.cell) != b.who.find(g)).size()])

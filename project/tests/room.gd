extends SceneTree
## Where the game puts a ready-made track by itself: near, with a whole queue line and short ways for guests, not in among other rides, and soon found. In a new park and in the busy sample park, as on a phone and as on a computer.
var bad := 0
func ok(yes: bool, what: String) -> void:
	if yes: return
	bad += 1
	print("  WRONG ", what)
func _init() -> void:
	var parts := 0
	for busy: bool in [false, true]:
		var co := Company.new()
		if busy: co.unpack(Save.from_bytes(FileAccess.get_file_as_bytes("res://art/title.park")))
		else: co.begin("Room", true, 7)
		var p := co.park(); var g := p.land.gate
		for reach: int in [40, 9]:
			var asked := 0; var none := []; var shut := []; var short := 0; var amid := 0; var extra := []; var off := []; var times := []
			for d: Dictionary in Designs.LIST:
				var w := Track.words(d.list)
				for i in (12 if busy else 3):
					var m := Vector2i(g.x + (i % 4) * 14 - 21, g.y - 6 - (i / 4) * 14) if busy else Vector2i(g.x - 8 + i * 8, g.y - 9)
					asked += 1; var t := Time.get_ticks_usec(); var f := Planner.fit_track(p, d.key, w, m, d.get("flip", false), reach); times.append((Time.get_ticks_usec() - t) / 1000)
					if f.is_empty(): none.append(d.name); continue
					var o := p.may_track(d.key, Track.Head.new(int(f.s[0]), int(f.s[1]), int(f.s[2]), int(f.s[3])), w, f.flip); ok(o.why == "", "%s was put where it cannot stand: %s" % [d.name, o.why])
					ok(is_equal_approx(float(o.cost), float(f.cost)), "%s costs %s and not %s" % [d.name, o.cost, f.cost]); var a := Approach.plan(p, o.ride, Planner.ground_of(o.ride)); ok(a.fails() == 0 or f.has("lost"), "nobody gets to %s, and it does not say so" % d.name)
					if a.fails() > 0: shut.append(d.name); continue
					var h := Track.Head.new(int(f.s[0]), int(f.s[1]), int(f.s[2]), int(f.s[3])); amid += int((Planner._last[1][h.way] as Planner.Shape).amid(p, h.tile()) > 3)
					short += int(a.line.size() < a.want - 1); extra.append(a.extra()); off.append(roundi(Vector2(o.ride.door.x - m.x, o.ride.door.y - m.y).length()))
			for l: Array in [extra, off, times]: l.sort()
			var n := extra.size(); var most := func(l: Array) -> String: return "half %d, nine of ten %d, most %d" % [l[l.size() / 2], l[l.size() * 9 / 10], l[-1]]
			print("%s park, as far as %d steps: %d asked, %d without a place%s, %d where nobody gets in, %d with a short line, %d in among other rides" % ["busy" if busy else "new", reach, asked, none.size(), " (" + ", ".join(names(none)) + ")" if not none.is_empty() and none.size() < 20 else "", shut.size(), short, amid])
			print("  pieces of path more than the line needs: %s. Steps from where one looks: %s. Thousandths of a second: %s" % [most.call(extra), most.call(off), most.call(times)])
			if reach == 40: # on a phone it looks on until there is a good place
				ok(n >= asked * 9 / 10 and shut.is_empty(), "too many without a place"); ok(short <= n / 20, "%d of %d have a short line" % [short, n]); ok(amid <= n / 5, "%d of %d lie in among other rides" % [amid, n])
				ok(extra[n * 9 / 10] <= (22 if busy else 8) and extra[-1] <= (40 if busy else 20), "the ways are too long"); ok(off[n * 9 / 10] <= 30, "too far from where one looks")
			parts += 1
	ok(parts == 4, "only %d of 4 parts came to the end" % parts); print("BAD " if bad else "ALL GOOD ", bad); quit()
func names(l: Array) -> Array:
	var o := []
	for q in l: if not o.has(q): o.append(q)
	return o

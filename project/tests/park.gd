extends SceneTree
## A small park from nothing: paths, rides, stalls, land, crews, guests, breakdowns, saving. Real time is skipped by moving the company clock.
var bad := 0
func ok(what: String, v: bool, more := "") -> void:
	if not v: bad += 1
	if not v or more != "": print("  ok   " if v else "  FAIL ", what, "  ", more)
func run(p: Park, secs: float, dt := 0.1) -> void:
	for i in int(secs / dt): p.step(dt)
func _init() -> void:
	seed(5); var t := Time.get_ticks_msec(); var co := Company.new(); co.begin("Test Park", false, 7); var p := co.park(); print("begin ", Time.get_ticks_msec() - t, " ms")
	p.crowd.R.seed = 3; p.news.connect(func(a: String, k: String, _w: Vector3) -> void: print("  news [", k, "] ", a))
	var g := p.land.gate; var lv := p.land.height(g.x, g.y); print("gate ", g, " level ", lv, " cells ", p.net.at.size(), " owned ", p.plots())
	ok("entrance", p.entrance() >= 0); ok("inside", p.inside_gate() >= 0)
	# a street from the gate, then a cross path
	var c := []; for i in 12: c.append_array([g.x, g.y - 6 - i, lv, 255])
	ok("path", p.act({ a = "path", c = c, s = 0 }) == "", p.act({ a = "path", c = c, s = 0 }))
	c = []; for i in 9: c.append_array([g.x - 4 + i, g.y - 12, lv, 255])
	ok("path 2", p.act({ a = "path", c = c, s = 1 }) == "")
	var before := co.cash
	ok("carousel", p.act({ a = "build", k = "carousel", x = g.x + 1, y = g.y - 10, r = 2 }) == "", p.act({ a = "build", k = "carousel", x = g.x + 1, y = g.y - 10, r = 2 }))
	var r: Ride = p.rides.values()[0]; print("  carousel door ", r.door, " out ", r.out, " cost ", before - co.cash, " left ", r.left(p.now()))
	ok("not open yet", not r.working()); ok("locked", p.act({ a = "build", k = "looper", s = [0, 0, 0, 0], l = "stn" }) != "")
	ok("drink", p.act({ a = "build", k = "drink", x = g.x - 1, y = g.y - 8, r = 0 }) == "", p.act({ a = "build", k = "drink", x = g.x - 1, y = g.y - 8, r = 0 }))
	ok("crews full", p.act({ a = "build", k = "burger", x = g.x - 1, y = g.y - 9, r = 0 }).contains("busy"))
	co.skew += 90.0; run(p, 2.0); ok("finished", r.working(), "built %s open %s" % [r.built, r.open])
	ok("burger", p.act({ a = "build", k = "burger", x = g.x - 1, y = g.y - 9, r = 0 }) == ""); ok("loo", p.act({ a = "build", k = "loo", x = g.x - 1, y = g.y - 10, r = 0 }) == "")
	co.skew += 90.0; t = Time.get_ticks_msec(); run(p, 120.0); print("two minutes: ", Time.get_ticks_msec() - t, " ms. guests ", p.crowd.count, " pull ", snappedf(p.pull(), 0.1), " cash ", roundf(co.cash), " riders ", r.riders, " queue ", r.queue.size(), "/", r.cap, " gate ", r.gate)
	ok("guests came", p.crowd.count > 4); ok("somebody rode", r.riders > 0)
	# a queue line, more rides
	ok("swings", p.act({ a = "build", k = "swings", x = g.x + 1, y = g.y - 16, r = 1 }) == "", p.act({ a = "build", k = "swings", x = g.x + 1, y = g.y - 16, r = 1 })); ok("castle", p.act({ a = "build", k = "castle", x = g.x - 4, y = g.y - 15, r = 1 }) == "")
	co.skew += 90.0; run(p, 200.0)
	for q: Ride in p.rides.values(): print("  ", q.title, " riders ", q.riders, " earned ", q.earned, " queue ", q.queue.size(), "/", q.cap, " likes ", snappedf(q.likes, 0.1), " worn ", snappedf(q.worn, 0.001), " gate ", q.gate)
	print("guests ", p.crowd.count, " mood ", snappedf(p.crowd.mood(), 0.1), " stars ", snappedf(p.stars, 0.01), " cash ", roundf(co.cash), " flow ", snappedf(p.flow, 0.1), "/min mess ", snappedf(p.crowd.mess(), 0.001)); print("  said ", p.crowd.said)
	# saving
	t = Time.get_ticks_msec(); var o := co.pack(); var raw := var_to_bytes(o); var z := raw.compress(FileAccess.COMPRESSION_DEFLATE); print("save ", raw.size(), " -> ", z.size(), " bytes in ", Time.get_ticks_msec() - t, " ms")
	var c2 := Company.new(); t = Time.get_ticks_msec(); var rep := c2.unpack(bytes_to_var(z.decompress_dynamic(-1, FileAccess.COMPRESSION_DEFLATE))); print("load ", Time.get_ticks_msec() - t, " ms ", rep); var p2 := c2.park()
	ok("same cash", absf(c2.cash - co.cash) < 1.0); ok("same rides", p2.rides.size() == p.rides.size()); ok("same paths", p2.net.at.size() == p.net.at.size()); ok("same guests", p2.crowd.count == p.crowd.count, "%d %d" % [p2.crowd.count, p.crowd.count]); ok("same land", p2.land.h == p.land.h and p2.land.water == p.land.water and p2.land.own == p.land.own)
	run(p2, 60.0); ok("runs on", p2.crowd.count > 3, "guests %d" % p2.crowd.count)
	# breakdown and repair
	p.crowd.break_down(r); ok("broken", not r.working()); ok("hire", p.act({ a = "hire", k = "mechanic" }) == ""); run(p, 90.0); ok("mended", not r.broken); ok("sweeper", p.act({ a = "hire", k = "sweeper" }) == ""); run(p, 60.0); print("  mess after a sweeper ", snappedf(p.crowd.mess(), 0.001), " dirty ", p.crowd.dirty.size())
	# land and shaping
	var plot := Land.plot_of(g.x, g.y - 40); co.cash = 50000.0; ok("land", p.act({ a = "land", p = plot }) == "", p.act({ a = "land", p = plot })); ok("raise", p.act({ a = "shape", x = g.x - 10, y = g.y - 20, d = 1, n = 3 }) == "", p.act({ a = "shape", x = g.x - 10, y = g.y - 20, d = 1, n = 3 }))
	ok("scenery", p.act({ a = "decor", k = "fountain", x = g.x + 5, y = g.y - 20 }) == ""); ok("no double", p.act({ a = "decor", k = "fountain", x = g.x + 5, y = g.y - 20 }) != ""); ok("bench", p.act({ a = "extra", k = "bench", x = g.x, y = g.y - 7, z = lv, r = 0 }) == "")
	# taking things away
	ok("unpath", p.act({ a = "unpath", x = g.x, y = g.y - 9, z = lv }) == ""); run(p, 20.0); ok("scrap", p.act({ a = "scrap", id = r.id }) == ""); run(p, 30.0); print("  after the cut: guests ", p.crowd.count, " modes ", _modes(p))
	# goals: a lake and a hill stand beside the three, so that nobody who wants neither is held up
	var three := co.goals().map(func(q: Dictionary) -> String: return q.id); ok("three goals", three.size() == 3 and not three.has("lake") and not three.has("hill"), str(three)); ok("two extras", co.extras().map(func(q: Dictionary) -> String: return q.id) == ["lake", "hill"])
	ok("no lake yet", p.act({ a = "co", do = "goal", id = "lake" }) != ""); co.did("dig", "lake"); var purse := co.cash; ok("collected", p.act({ a = "co", do = "goal", id = "lake" }) == "" and co.cash == purse + 1500.0 and co.extras().size() == 1)
	print("BAD " if bad else "ALL GOOD ", bad); quit()
func _modes(p: Park) -> Dictionary:
	var m := {}
	for g in p.crowd.people: m[g.mode] = int(m.get(g.mode, 0)) + 1
	return m

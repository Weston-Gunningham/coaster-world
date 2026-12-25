extends SceneTree
## Every piece joins smoothly, and trains behave. ./g.sh --headless --path project -s res://tests/track.gd
var bad := 0
func ok(c: bool, m: String) -> void:
	if not c: bad += 1; print("  FAIL ", m)
func _init() -> void:
	Track.piece("st"); var n := 0
	for w in Track.P: # ends exactly where it says, level sideways, and points the right way
		var p: Dictionary = Track.P[w]; var a: PackedVector3Array = p.pos; var h := Track.Head.new(0, 0, 0, 0, p.si).after(w); n += 1
		ok(a[a.size() - 1].distance_to(h.spot()) < 0.01, "%s ends at %s, wanted %s" % [w, a[a.size() - 1], h.spot()])
		var want := h.turn() * Track._dir(p.so); ok((p.tan[a.size() - 1] as Vector3).distance_to(want) < 0.03, "%s leaves towards %s, wanted %s" % [w, p.tan[a.size() - 1], want])
		var gap := 0.0; var kink := 0.0; var twist := 0.0
		for i in range(1, a.size()): gap = maxf(gap, a[i].distance_to(a[i - 1])); kink = maxf(kink, (p.tan[i] as Vector3).angle_to(p.tan[i - 1])); twist = maxf(twist, (p.up[i] as Vector3).angle_to(p.up[i - 1]))
		ok(gap < 0.2, "%s has a gap %.2f" % [w, gap]); ok(kink < 0.35, "%s has a kink %.2f" % [w, kink]); ok(twist < 0.5, "%s twists too fast %.2f" % [w, twist])
		ok(absf((p.up[0] as Vector3).dot(p.tan[0])) < 0.01, w + " starts crooked")
	print(n, " pieces checked")
	for way in 4: # four quarter turns come home, from any direction
		for c in ["l1", "l2", "l3", "r1", "r2", "r3"]: var l := Track.line(Track.Head.new(1, 0, 8, way), PackedStringArray([c, c, c, c])); ok(l.closed, "%s ring, facing %d" % [c, way])
	for key: String in Catalog.TRACKS: # the keys for steeper and flatter lead to a piece from every slope, on every kind of track
		var steep: int = Catalog.TRACKS[key].steep; var most := mini(steep + 1, 3)
		for from in range(-most, most + 1):
			for by in [-1, 0, 1]:
				var to := TrackTool.next_slope(from, by, steep); var step := "%d>%d" % [from, from + signi(to - from)]
				ok(Track.STEPS.has(step) and absi(to) <= most, "%s: no piece for %s" % [key, step])
				if Track.STEPS.has(step): var w: String = Track.STEPS[step]; ok(Track.P.has(w) and Track.P[w].si == from, "%s: %s does not begin with slope %d" % [key, w, from])
	var t0 := Time.get_ticks_msec()
	var oval := Track.words("stn stn stn u01+ u11+ u11+ u11+ u11+ u11+ u11+ u11+ u10+ l2 d01 d11 d11 d10 u01 u11 u10 l2")
	var type: Dictionary = Catalog.TRACKS.junior; var ln := Track.line(Track.Head.new(1, 0, 8, 0), oval); var home := Track.finish(type, ln.heads[-1], ln.heads[0], func(_c): return false)
	ok(not home.is_empty(), "finds its way back"); var full := oval + home; ln = Track.line(Track.Head.new(1, 0, 8, 0), full); ok(ln.closed, "joins up")
	var r := Physics.run(type, full, ln); ok(r.ok, "small coaster runs: " + str(r.why)); print("junior ", " ".join(home), " | ", _tell(r), " in ", Time.get_ticks_msec() - t0, " ms")
	var stuck := Physics.run(type, Track.words("stn stn stn u01 u11 u10 l2 l2 st st d01 d11 d10 st st l2 l2"), Track.line(Track.Head.new(1, 0, 8, 0), Track.words("stn stn stn u01 u11 u10 l2 l2 st st d01 d11 d10 st st l2 l2"))); ok(not stuck.ok, "a hill without a chain stops the train")
	# a proper steel coaster with one of everything that turns over
	var wild := Track.words("stn stn stn stn u01+ u12+ u22+ u22+ u22+ u21+ u10+ st r2~ r2~ d01 d12 d22 d22 d21 d10 st lpl st r3~ r3~ zgr st ckr st brl brk l2~"); type = Catalog.TRACKS.looper; ln = Track.line(Track.Head.new(1, 0, 8, 0), wild)
	home = Track.finish(type, ln.heads[-1], ln.heads[0], func(_c): return false); ok(not home.is_empty(), "steel coaster finds its way back"); full = wild + home; r = Physics.run(type, full, Track.line(Track.Head.new(1, 0, 8, 0), full)); ok(r.ok, "steel coaster runs: " + str(r.why)); print("looper ", " ".join(home), " | ", _tell(r), " cost ", Track.cost(type, full), " time ", Track.time(type, full))
	print("done, ", bad, " failed"); quit(1 if bad else 0)
func _tell(r: Dictionary) -> String: return "%.0fs %.0fm %.0fkm/h drop %.0fm g %.1f/%.1f lat %.1f air %.1f | buzz %.1f thrill %.1f queasy %.1f %s" % [r.time, r.metres, r.kmh, r.fall, r.gmax, r.gmin, r.lat, r.air, r.buzz, r.thrill, r.queasy, r.warn] if r.ok else "FAILED " + str(r.why)

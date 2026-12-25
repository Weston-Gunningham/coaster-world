extends SceneTree
## Who is heard, and does our own ride sound as fast as it goes? ./t.sh sound 150, or some rides only: ./t.sh sound 60 -- looper
var g: Game
var bad := 0
var at := ""
func ok(yes: bool, what: String) -> void:
	if yes: return
	bad += 1
	if bad < 40: print("  WRONG ", at, ": ", what)
func nap(n: int) -> void: for i in n: await process_frame
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var dir := "user://test_sound_%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(dir)
	Save.DIR = dir
	Save.OPTIONS = dir + "/options.json"
	g = Game.new().setup({ server = "http://127.0.0.1:9", phone = "0", real = 1 })
	root.add_child(g)
	root.size = Vector2i(960, 540)
	while not g.is_node_ready(): await process_frame
	var co := Company.new()
	co.unpack(Save.from_bytes(FileAccess.get_file_as_bytes("res://art/title.park")))
	co.free = true
	g.co = co
	g.slot = "sound"
	g._go()
	while g.world.ready_ < 1.0: await process_frame
	g.hud.shut_modal()
	Real.prepare(INF)
	voices()
	var only := OS.get_cmdline_user_args()
	for k: String in only if only else PackedStringArray(["looper", "timber", "flume", "carousel"]):
		var v: RideView = null
		for q: RideView in g.world.rides.values(): if q.r.key == k: v = q
		ok(v != null, "there is no %s" % k)
		if v: await lap(v)
	g.queue_free()
	await nap(3)
	for q in DirAccess.get_files_at(dir): DirAccess.remove_absolute(dir + "/" + q)
	DirAccess.remove_absolute(dir)
	print("BAD " if bad else "ALL GOOD ", bad)
	OS.kill(OS.get_process_id())

# ---- six voices for a whole park
func keys() -> Array: return g.sound._voice.filter(func(q: Dictionary) -> bool: return q.want > 0.0).map(func(q: Dictionary) -> String: return q.key)
func settle(l: Array, turns := 12) -> void:
	for i in turns:
		g.sound._share_out(l.map(func(q: Array) -> Array: return q.duplicate()), 1.0)
		for q: Dictionary in g.sound._voice:
			q.vol = q.want
			if q.want <= 0.0: q.key = ""
func voices() -> void:
	at = "voices"
	g.sound.set_process(false)
	var p := Vector3(256, 4, 256)
	var l := []
	for i in 8: l.append(["empty%d" % i, "steel", 0.50, p, 1.0, true])
	settle(l)
	ok(keys().size() == Sound.VOICES, "%d voices for eight trains" % keys().size())
	for i in 3: l.append(["full%d" % i, "steel", 0.30, p, 1.0, false])
	settle(l)
	for i in 3: ok("full%d" % i in keys(), "a train with people in it is not heard beside empty ones: %s" % str(keys()))
	l = []
	for i in 9: l.append(["t%d" % i, "steel", 0.40, p, 1.0, false])
	var turns := 0
	var was := []
	for i in 60: # nine that are nearly alike, now one a little louder and now another
		for q in l: q[2] = randf_range(0.38, 0.42)
		settle(l, 1)
		var now := keys()
		now.sort()
		if i > 2 and now != was: turns += 1
		was = now
	ok(turns == 0, "voices change hands %d times for nothing" % turns)
	g.sound._in = 1.0
	settle(l)
	ok(keys().size() == Sound.BESIDE, "%d others while we ride" % keys().size())
	g.sound._in = 0.0
	settle([])
	ok(keys().is_empty(), "somebody goes on for ever")
	g.sound.set_process(true)

# ---- a lap in our seat
func lap(v: RideView) -> void:
	var s := g.sound
	var a := s._ride
	at = v.r.key
	g.view.focus = v.r.middle()
	await nap(3)
	var place := v.r.middle() + Vector3(1, 0, 1)
	var before := s.hear(place)
	var spot := s._spot(place)
	ok(spot.distance_to(g.view.to_screen(place)) < 4.0, "a sound comes from %s and not from %s" % [spot, g.view.to_screen(place)])
	g.ride_along(v)
	var quiet := true
	while g.view.real == null or g.view.real.shut >= 1.0:
		await process_frame
		if g.view.real == null or g.view.real.shut >= 1.0: quiet = quiet and a.levels().values().max() == 0.0 and is_equal_approx(s.hear(place), before)
	ok(quiet, "one hears the seat before one sees it")
	var R := g.view.real
	while R.shut > 0.0: await process_frame
	Engine.time_scale = 4.0
	var by := {}                      # speed -> the sums of each layer
	var chain := [0, 0, 0]            # pictures on the chain, with its sound, and its sound elsewhere
	var most := 0.0
	var own := 0
	var fast := 0.0
	var job := 0
	var dark := [0, 0.0, 0.0]         # pictures in a tunnel, how loud it echoes there, and outside. Without a window nobody knows where a seat is, so the test makes it dark by hand
	var pic := 0
	var out := 0
	var until := Time.get_ticks_msec() + (16000 if v.cars else 7000)
	while Time.get_ticks_msec() < until:
		pic += 1
		if v.cars and pic % 200 < 70: R._cabin = 1.0
		await process_frame
		if not is_instance_valid(R): break
		var l := a.levels()
		var u := int(R._pace)
		fast = maxf(fast, R._pace)
		if not by.has(u): by[u] = [0, 0.0, 0.0, 0.0]
		by[u][0] += 1
		by[u][1] += l.roll + l.roar
		by[u][2] += l.wind + l.rush
		by[u][3] += a._p.roll.p.pitch_scale
		out = out + 1 if R._cabin == 0.0 else 0
		if v.cars and pic % 200 in range(30, 70):
			dark[0] += 1
			dark[1] += l.boom
		elif out > 20: dark[2] = maxf(dark[2], l.boom)
		most = maxf(most, l.values().reduce(func(x: float, y: float) -> float: return x + y))
		if v.cars:
			var j := v.cars.job(R.no)
			if j == 1 and job == 1 and R._pace > 0.3:
				chain[0] += 1
				if l.lift > 0.1: chain[1] += 1
			elif j != 1 and job != 1 and l.lift > 0.35: chain[2] += 1
			job = j
			var me := "%d.%d" % [v.r.id, v.cars._train(R.no)]
			for q: Dictionary in s._voice: if q.key in [me, me + "u"] and q.want > 0.0: own += 1
	Engine.time_scale = 1.0
	var say := []
	var steps := by.keys()
	steps.sort()
	for u: int in steps: say.append("%d: %.2f %.2f %.2f" % [u, by[u][1] / by[u][0], by[u][2] / by[u][0], by[u][3] / by[u][0]])
	print("  %s up to %.1f. Speed: wheels, wind, pitch   %s   chain %s, together at most %.2f, in the dark %d, echo %.2f, outside %.2f" % [at, fast, "   ".join(say), str(chain), most, dark[0], dark[1] / maxf(1, dark[0]), dark[2]])
	ok(own == 0, "our own train takes a voice from the others")
	ok(most <= Aboard.MOST + 0.05, "all together %.2f" % most)
	if v.cars and fast > 3.0:
		var lo: Array = by[1]
		var hi: Array = by[int(fast) - 1]
		ok(hi[1] / hi[0] > lo[1] / lo[0] * 1.6, "the wheels are no louder at speed")
		ok(hi[2] / hi[0] > lo[2] / lo[0] + 0.12, "there is no more wind at speed")
		ok(hi[3] / hi[0] > lo[3] / lo[0] + 0.1, "the wheels do not get higher")
	if v.cars: ok(dark[0] > 20 and dark[1] / dark[0] > 0.1, "no echo in the tunnel: %s" % str(dark))
	ok(dark[2] < 0.05, "an echo in the open: %s" % str(dark))
	if v.cars and chain[0] > 20: ok(chain[1] > chain[0] * 0.9 and chain[2] < 12, "the chain is heard in the wrong places: %s" % str(chain))
	g.set_speed(0)
	for i in 90: await process_frame
	ok(a.levels().values().max() < 0.02, "it goes on while time stands still: %s" % str(a.levels()))
	g.set_speed(1)
	await nap(20)
	g.get_off()
	var from := Time.get_ticks_msec()
	while (g.riding or a.levels().values().max() > 0.0 or a._p.values().any(func(q: Dictionary) -> bool: return q.p.playing)) and Time.get_ticks_msec() - from < 4000: await process_frame
	ok(not g.riding and Time.get_ticks_msec() - from < 3900, "it goes on after we got off: %s" % str(a.levels()))
	ok(s._in == 0.0 and absf(s.hear(place) - before) < 0.01, "the park does not sound as it did")
	await nap(20)

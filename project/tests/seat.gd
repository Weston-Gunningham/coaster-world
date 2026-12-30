extends SceneTree
## Sits down on rides and gets off again. Is everything as it was, and does nothing pile up? While one sits, the park changes, the picture gets plainer and finer, and questions wait.
## ./t.sh seat 100 -- rides (or changes, or alone), only=looper sits on that one alone
var g: Game
var bad := 0
var at := ""
const SUN := ["visible", "shadow_enabled", "directional_shadow_mode", "directional_shadow_max_distance", "directional_shadow_fade_start", "directional_shadow_split_1", "directional_shadow_blend_splits", "shadow_blur", "shadow_bias", "shadow_normal_bias"]
const AIR := ["tonemap_mode", "tonemap_exposure", "background_mode", "fog_enabled", "ambient_light_source"]
const EYE := ["projection", "size", "fov", "near", "far", "position", "rotation"]
func ok(yes: bool, what: String) -> void:
	if yes: return
	bad += 1
	if bad < 40: print("  WRONG ", at, ": ", what)
func nap(n: int) -> void: for i in n: await process_frame
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var dir := "user://test_seat_%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(dir)
	Save.DIR = dir
	Save.OPTIONS = dir + "/options.json"
	g = Game.new().setup({ server = "http://127.0.0.1:9", phone = "0" })
	root.add_child(g)
	root.size = Vector2i(960, 540)
	while not g.is_node_ready(): await process_frame
	var co := Company.new()
	co.unpack(Save.from_bytes(FileAccess.get_file_as_bytes("res://art/title.park")))
	co.free = true
	g.co = co
	g.slot = "seat"
	g._go()
	while g.world.ready_ < 1.0: await process_frame
	await nap(20)
	g.hud.shut_modal()
	var args := OS.get_cmdline_user_args()
	var only := ""
	for a in args: if a.begins_with("only="): only = a.substr(5)
	var n := await first()
	if "alone" in args or "rides" in args or args.is_empty(): n += await alone()
	if not "changes" in args and not "alone" in args: n += await rides(only)
	if not "rides" in args and not "alone" in args and only == "": n += await changes()
	g.queue_free()
	await nap(3)
	for q in DirAccess.get_files_at(dir): DirAccess.remove_absolute(dir + "/" + q)
	DirAccess.remove_absolute(dir)
	print(n, " things tried")
	print("BAD " if bad else "ALL GOOD ", bad)
	OS.kill(OS.get_process_id()) # Godot 4.7.2 crashes when it takes this script apart at the end. The game itself quits as it should

# ---- what there is to compare
func many(m: Mesh) -> int:
	var n := 0
	if m is ArrayMesh: for i in m.get_surface_count(): n += m.surface_get_array_len(i)
	return n
func shapes(n: Node, o := []) -> Array:
	if n is MeshInstance3D: o.append(many(n.mesh))
	elif n is MultiMeshInstance3D: o.append([n.multimesh.instance_count, many(n.multimesh.mesh)])
	for q in n.get_children(): shapes(q, o)
	return o
func state() -> Dictionary:
	var w := g.world
	var v := g.view
	var o := { edges = v.edge.visible, screen = v.screen.material, soft = v.screen.texture_filter, size = v.vp.size, msaa = v.vp.msaa_3d, scale = v.scale, marks = w.marks.visible, doors = w.doors.visible,
		smoke = w.fx.mm.mesh, smoke_paint = w.fx.mi.material_override, folk_paint = w.folk.mat.shader.resource_path, folk = w.folk.folk.multimesh.mesh, folk_shade = w.folk.folk.cast_shadow }
	for k: String in w.mats: if w.mats[k] is ShaderMaterial: o["paint of " + k] = w.mats[k].shader.resource_path
	for p: String in SUN: o["sun: " + p] = v.sun.get(p)
	for p: String in AIR: o["air: " + p] = v.env.get(p)
	for p: String in EYE: o["eye: " + p] = v.cam.get(p)
	for k: Vector2i in w.chunks:
		var c: Chunk = w.chunks[k]
		if not c.dirty_ground and not c.dirty_decor: o["land %s" % k] = [c.get_child_count(), many(c.ground.mesh), many(c.decor.mesh), c.decor.visible, c.fine == null, c.holes.size(), c.plants.size()]
	for id: int in w.rides: o["ride %d %s" % [id, w.rides[id].r.key]] = shapes(w.rides[id])
	return o
func same(was: Dictionary, now: Dictionary, what: String) -> void:
	for k: String in was:
		if now.has(k) and str(now[k]) != str(was[k]): ok(false, "%s: %s was %s, now it is %s" % [what, k, str(was[k]).left(90), str(now[k]).left(90)])
		elif not now.has(k) and not k.begins_with("land"): ok(false, "%s: %s is gone" % [what, k])
var patchy := 0                      # so many pictures with patches
func ready_now(what: String) -> void:
	var from := Time.get_ticks_msec()
	var patches := 0
	while (g.view.real == null or not g.view.real.ready_ or g.view.cam.cull_mask == Real.PATCH) and Time.get_ticks_msec() - from < 20000:
		await process_frame
		var R := g.view.real
		if R == null or g.view.cam.cull_mask != Real.PATCH: continue
		patches += 1
		R._waits = 99.0 # as on a computer that needs half a minute for them
		ok(R.shut >= 1.0, what + ": one sees the patches")
	patchy = maxi(patchy, patches)
	ok(g.view.real != null and g.view.real.ready_, what + " is not ready after 20 seconds")
	ok(g.still.held or g.view.real.shut <= 0.0, what + ": nothing covers what is not ready")
func nodes() -> int: return int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
func things() -> int: return int(Performance.get_monitor(Performance.OBJECT_COUNT))

# ---- the very first ride: what all of them need is made while the park goes on
func first() -> int:
	at = "the first ride"
	var v: RideView = g.world.rides.values()[0]
	for q: RideView in g.world.rides.values(): if q.r.key == "looper": v = q
	var was := state()
	g.ride_along(v)
	ok(g.riding and g.view.real == null and not Real.on, "all of it was made at once")
	await nap(1)
	ok(g.view.real == null and not g.still.held and g.view.screen.material == was.screen, "the park has gone before there is anything else to see")
	g.stop_riding()
	await nap(2)
	ok(not g.riding and g.view.real == null and g.hud.seat_bar == null, "one cannot get off yet")
	same(was, state(), "after getting off at once")
	g.ride_along(v)
	var most := 0
	var pictures := 0
	while g.riding and g.view.real == null and pictures < 500:
		var t := Time.get_ticks_msec()
		await process_frame
		most = maxi(most, Time.get_ticks_msec() - t)
		pictures += 1
	print("  the first ride took %d pictures to get ready, the longest %d ms" % [pictures, most])
	ok(g.view.real != null and g.view.real.seat == v and Real.prepared() == 1.0, "it never begins")
	ok(Real.sheets().stuff.get_layers() == Real.PATTERNS and Real.sheets().bumps.get_layers() == Real.PATTERNS and Real.sheets().size() == 4, "surfaces are missing: %s" % str(Real.sheets().keys()))
	await ready_now("the picture")
	ok(patchy > 5, "only %d pictures with patches" % patchy)
	g.stop_riding()
	await nap(6)
	return 3

# ---- nobody else wants to ride: it waits until we sit, and then it goes with us alone
func alone() -> int:
	var n := 0
	var p := g.park
	var moves := func(r: Ride) -> bool: return r.phase == Ride.GO or r.cars.any(func(q: Dictionary) -> bool: return q.s == "go")
	var seen := {}
	for v: RideView in g.world.rides.values():
		var r := v.r
		if r.sort == "shop" or seen.has(r.key) or not r.key in ["looper", "junior", "cups", "manor"]: continue
		seen[r.key] = 1
		at = r.key + ", closed"
		ok(p.act({ a = "open", id = r.id, v = false }) == "", "it does not close")
		for i in 4000:
			p.step(0.1)
			if not moves.call(r) and r.aboard.is_empty() and r.cars.is_empty(): break
		ok(not moves.call(r) and r.cars.is_empty(), "it does not come to rest")
		g.set_speed(0 if n % 2 == 0 else 4)
		var fast := g.speed
		g.ride_along(v)
		ok(g.speed == 1, "time goes at speed %d while we ride" % g.speed)
		var early := false
		var from := Time.get_ticks_msec()
		while (g.view.real == null or g.view.real.shut > 0.5) and Time.get_ticks_msec() - from < 25000:
			await process_frame
			early = early or moves.call(r)
		ok(not early, "it leaves while we sit down")
		var waited := 0.0
		while not moves.call(r) and waited < 30.0:
			p.step(0.1)
			waited += 0.1
			await process_frame
		ok(waited < 6.0 and waited > 1.0, "it leaves %.1f s after we sat down" % waited)
		ok(r.aboard.is_empty() and r.cars.all(func(q: Dictionary) -> bool: return q.on.is_empty()), "somebody got into a closed ride")
		var lap: float = r.result.time if r.sort == "track" else r.def.run
		var there := false
		for i in int(lap * 14.0):
			p.step(0.1)
			there = there or not moves.call(r)
		ok(there, "it never comes back")
		ok(moves.call(r) or r.sort == "track", "there is no second round")
		g.stop_riding()
		ok(g.speed == fast, "time went at speed %d before, now at %d" % [fast, g.speed])
		ok(r.mine == -1 and not r.hold, "it still waits for us")
		g.set_speed(1)
		for i in 4000:
			p.step(0.1)
			if not moves.call(r) and r.cars.is_empty(): break
		ok(not moves.call(r) and r.cars.is_empty(), "it goes round for ever")
		ok(p.act({ a = "open", id = r.id, v = true }) == "", "it does not open")
		await nap(4)
		n += 1
	at = "a full train"
	var v: RideView = null
	for q: RideView in g.world.rides.values(): if q.r.key == "looper": v = q
	for i in 1200: p.step(0.1)
	g.ride_along(v)
	await ready_now("the picture")
	while g.view.real.shut > 0.5: await process_frame
	var best := 0
	for i in 2400:
		p.step(0.1)
		if v.cars._ours < v.r.cars.size(): best = maxi(best, v.r.cars[v.cars._ours].on.size())
	ok(best > 3, "nobody rides along with us: %d" % best)
	g.stop_riding()
	await nap(6)
	return n + 1

# ---- every kind of ride once, some twice
func rides(only: String) -> int:
	var n := 0
	var seen := {}
	for v: RideView in g.world.rides.values():
		if v.r.sort == "shop" or seen.has(v.r.key) or only != "" and v.r.key != only: continue
		seen[v.r.key] = 1
		at = v.r.key
		var was := state()
		var count := []
		for turn in (3 if n % 5 == 0 or only != "" else 1): # what is made once and kept does not count
			g.ride_along(v)
			ok(g.riding and g.view.real == null, "the park is gone before its last picture was kept")
			for i in 6: if g.view.real == null: await process_frame
			ok(g.view.real != null and g.still.held, "nobody sits")
			await ready_now("the picture")
			await nap(12)
			ok(v.sharp, "our ride still looks like a toy")
			ok(g.view.real.numbers().size() > 0, "nothing on the dial")
			ok(g.view.real.shut < 1.0, "the picture of the park stays for ever")
			while g.view.real.shut > 0.0: await process_frame
			g.next_seat()
			await nap(4)
			ok(not g.still.held and g.still._copy.size.x < 9, "the old picture is still in memory")
			if turn % 2 == 0: g.get_off()
			else: g.stop_riding()
			for i in 6: if g.riding: await process_frame
			ok(not g.riding and g.still.held == (turn % 2 == 0), "getting off is not soft")
			for i in 200: if g.still.held: await process_frame
			ok(not g.still.held, "the picture from the seat stays")
			await nap(6)
			ok(not Real.on and g.view.real == null and g.world.real == null, "we have not got off")
			ok(not v.sharp and v.inside == null and v._plain.is_empty(), "the ride has not turned back into a toy")
			count.append([nodes(), things()])
		same(was, state(), "after the ride")
		if count.size() == 3:
			ok(count[2][0] <= count[1][0], "nodes pile up: %s" % str(count))
			ok(count[2][1] <= count[1][1] + 60, "things pile up: %s" % str(count))
			print("  %s: nodes and things after each of three rides %s" % [at, str(count)])
		n += 1
	return n

# ---- the world goes on while we sit
func changes() -> int:
	var n := 0
	var p := g.park
	var find := func(k: String) -> RideView:
		for v: RideView in g.world.rides.values(): if v.r.key == k: return v
		return null
	var v: RideView = find.call("looper")
	at = "levels"
	var was := state()
	g.ride_along(v)
	await ready_now("the picture")
	for to: int in [0, 1, 2, 3, 4, 2, 0, 3]:
		g.view.real._step(to)
		await nap(8)
		ok(g.view.sun.visible == (to > 0), "level %d: the sun throws shadows %s" % [to, g.view.sun.visible])
		n += 1
	at = "questions"
	var asked := [0]
	g.hud.ask("Well?", UI.text("A question during a ride."), [["Yes", "green", func() -> void: asked[0] += 1]])
	await nap(4)
	ok(g.hud.modal == null, "a question covers the ride")
	g.stop_riding()
	await nap(6)
	ok(g.hud.modal != null, "the question never came")
	g.hud.shut_modal()
	same(was, state(), "after levels and a question")
	n += 2

	at = "neighbours"
	g.ride_along(v)
	await ready_now("the picture")
	var id := v.r.id
	var near := Vector2i(v.r.x, v.r.y)
	var f := Planner.fit(p, "burger", near)
	ok(not f.is_empty() and p.act({ a = "build", k = "burger", x = f.x, y = f.y, r = f.r }) == "", "no burgers near the ride")
	await nap(30)
	var shop: Ride = p.rides.values()[-1]
	ok(g.riding and g.world.rides.has(shop.id), "a new neighbour throws us off")
	f = Planner.fit(p, "bumper", near)
	ok(not f.is_empty() and p.act({ a = "build", k = "bumper", x = f.x, y = f.y, r = f.r }) == "", "no bumper cars near the ride")
	var cars: Ride = p.rides.values()[-1]
	await nap(30)
	ok(p.act({ a = "scrap", id = shop.id }) == "" and p.act({ a = "scrap", id = cars.id }) == "", "the neighbours stay")
	await nap(30)
	ok(g.riding, "a neighbour that goes away throws us off")
	n += 3
	at = "our own ride"
	for what: String in ["made again", "painted", "closed", "broken", "one more train"]:
		match what:
			"made again": g.world._make(p.rides[id])
			"painted": ok(p.act({ a = "paint", id = id, c = [Color("#aa3344").to_html(false), Color("#33aa66").to_html(false), Color("#3355cc").to_html(false)] }) == "", "it takes no paint")
			"closed": ok(p.act({ a = "open", id = id, v = false }) == "", "it does not close")
			"broken": p.rides[id].broken = true
			"one more train": ok(p.act({ a = "trains", id = id, v = 1 if p.rides[id].trains > 1 else 2 }) == "", "no other number of trains")
		await nap(3)
		ok(g.riding and g.view.real.seat == g.world.rides[id] and g._seat == g.world.rides[id], what + ": we sit in the air")
		var from := Time.get_ticks_msec()
		while not g.world.rides[id].sharp and Time.get_ticks_msec() - from < 8000: await process_frame
		ok(g.world.rides[id].sharp, what + ": it looks like a toy from then on")
		var car: Vector3 = g.view.real.seat.chair(g.view.real.no).origin
		ok(g.view.cam.global_transform.is_finite() and g.view.cam.global_position.distance_to(car) < 1.0, "%s: our eyes are %.1f from our seat" % [what, g.view.cam.global_position.distance_to(car)])
		n += 1
	p.rides[id].broken = false
	p.act({ a = "open", id = id, v = true })
	at = "a lake"
	var dug := ""
	for i in 60:
		dug = p.act(Dig.order("pond", 7, 0, near + Vector2i(i % 8 * 4 - 14, i / 8 * 4 - 14)))
		if dug == "": break
	ok(dug == "", "no lake near the ride: " + dug)
	await nap(40)
	ok(g.riding, "a lake throws us off")
	for q: Dig in p.digs.values(): if q.job != "": q.done_t = p.now()
	p.finish_jobs()
	await nap(60)
	ok(g.riding, "a lake that is full throws us off")
	n += 2
	at = "another ride"
	v = find.call("manor")
	var house := v.r.id
	g.ride_along(v)
	await ready_now("the picture")
	ok(g.riding and g.view.real.seat == v and v.inside != null and not g.world.rides[id].sharp or g.world.rides[id].sharp, "we do not change places")
	g.world._make(v.r)
	var from := Time.get_ticks_msec()
	while g.view.real.seat.inside == null and Time.get_ticks_msec() - from < 60000: await process_frame # a slow computer needs its time for it
	print("  the inside of the haunted house was there again after %.1f s" % ((Time.get_ticks_msec() - from) / 1000.0))
	ok(g.view.real.seat.inside != null and g.view.real.seat != v, "the haunted house has lost its inside")
	n += 2
	at = "our ride goes away"
	was = {}
	ok(p.act({ a = "scrap", id = house, l = 1 }) == "", "it stays")
	await nap(4)
	ok(not g.riding and g.view.real == null and not Real.on, "we still sit on it")
	n += 1

	at = "a tunnel"
	var words := Track.words(DevSee._mole("comet"))
	var g_ := p.land.gate
	co_trust(true)
	var spot := {}
	for flip: bool in [false, true]: if spot.is_empty(): spot = Planner.fit_track(p, "comet", words, g_ + Vector2i(0, -14), flip, 60)
	ok(not spot.is_empty(), "no room for a tunnel")
	was = state()
	if not spot.is_empty():
		v = find.call("carousel")
		g.ride_along(v)
		await ready_now("the picture")
		ok(p.act({ a = "build", k = "comet", s = spot.s, l = DevSee._mole("comet"), flip = spot.flip, n = "Mole" }) == "", "it is not built")
		var r: Ride = p.rides.values()[-1]
		await nap(6)
		ok(not g.view.real._asked.has(r.id) or r.job != "new", "a building site has a tunnel")
		r.done_t = p.now()
		p.finish_jobs()
		await nap(200)
		var cut := 0
		for c: Chunk in g.world.chunks.values(): cut += c.holes.size()
		ok(cut > 0 and not g.view.real._cuts.is_empty(), "no way into the ground: %d pieces of land, %s" % [g.view.real._cuts.size(), r.job])
		ok(p.act({ a = "scrap", id = r.id, l = 1 }) == "", "it stays")
		await nap(200)
		cut = 0
		for c: Chunk in g.world.chunks.values(): cut += c.holes.size()
		ok(cut == 0 and g.view.real._cuts.is_empty(), "the hole of a track that is gone: %d" % cut)
		g.stop_riding()
		await nap(30)
		n += 2
	co_trust(false)
	at = "the park is fetched again"
	g.ride_along(find.call("carousel"))
	await ready_now("the picture")
	g.enter()
	await nap(30)
	ok(not g.riding and not Real.on, "we ride in a park that is gone")
	ok(g.world.mats.solid.shader.resource_path == "res://shaders/solid.gdshader", "the park keeps the paint of the ride")
	at = "to the first screen"
	g.ride_along(find.call("carousel"))
	await nap(5) # not even ready
	g.to_title()
	await nap(30)
	ok(not g.riding and not Real.on and g.world.mats.solid.shader.resource_path == "res://shaders/solid.gdshader", "the first screen has the paint of the ride")
	n += 2
	return n
func co_trust(yes: bool) -> void: g.co.trust = yes

extends SceneTree
## Do rides show what goes on in them? Every part gets its place, everybody a seat, a new train turns up at once, a slow phone sees the same as a fast one, and what you are about to build shows itself at work. ./t.sh rides
class Spy extends RideView:
	var places := {}
	var taken := {}
	func put(part: int, i: int, t: Transform3D) -> void: places[Vector2i(part, i)] = t
	func seat(i: int, t: Transform3D, _up: bool) -> void: taken[i] = t
	func carry(x: Transform3D, at: Array[Transform3D], _up: bool) -> void: for i in at.size(): taken[i] = x * at[i]
var bad := 0
func ok(yes: bool, what: String) -> void:
	if yes: return
	bad += 1
	if bad < 20: print("  WRONG ", what)
func track(key: String, trains: int) -> Ride:
	var r := Ride.new().setup(key); r.lay(Track.Head.new(500, 501, 2, 0), Track.words(Designs.of(key)[0].list), false); r.built = true; r.job = ""; r.id = 1; r.trains = trains; return r
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var mats := WorldView.materials("meadow"); var copies := 0; var seats := 0
	# a part that is never put anywhere shows wherever the graphics chip likes
	for key: String in Catalog.RIDES:
		var r := Ride.new().setup(key); r.place(256, 256, 0, 1); r.built = true; r.job = ""; var v := Spy.new(); v.fake = true; get_root().add_child(v); v.setup(r, mats)
		for t: float in [0.0, 0.31, 0.77]:
			v.places.clear(); v.taken.clear(); v.frame(t * float(r.def.run) + 0.01, 0.0)
			for i in v.parts.size():
				for j in v.parts[i].instance_count: copies += 1; ok(v.places.has(Vector2i(i, j)), "%s: copy %d of part %d has no place" % [key, j, i])
			for q: Vector2i in v.places: ok(q.x < v.parts.size() and q.y < v.parts[q.x].instance_count, "%s: a place for part %d, copy %d, which it does not have" % [key, q.x, q.y])
			for i in (v.riders.instance_count if v.riders else 0): seats += 1; ok(v.taken.has(i), "%s: seat %d has no place" % [key, i])
			# some hide things at -90 on purpose
			for q in v.places.values() + v.taken.values(): ok((q as Transform3D).is_finite() and (q.origin.length() < 40.0 or q.origin.y == -90.0), "%s: a part is lost at %s" % [key, q.origin])
		v.free()
	print("  rides: %d places of moving parts, %d seats" % [copies, seats])
	# trains
	for key: String in ["junior", "timber", "flume"]:
		var r := track(key, 1); var v := RideView.new(); get_root().add_child(v); v.setup(r, mats); ok(v.cars.where.size() == 1, key + ": one train"); r.trains = 2; v.refresh(); ok(v.cars.where.size() == 2, key + ": a second train does not show"); v.free()
		var fast: Array[PackedFloat32Array] = []
		for each: int in [60, 15]:
			var w := RideView.new(); w.fake = true; get_root().add_child(w); w.setup(track(key, 1), mats); var seen := PackedFloat32Array()
			for k in 40 * each + 1:
				w.frame(5.0 + float(k) / each, 0.0)
				if k % each == 0 and k: seen.append(w.cars.speed[0])
			fast.append(seen); w.free()
		var off := 0.0; var top := 0.0
		for k in fast[0].size(): off += absf(fast[0][k] - fast[1][k]) / fast[0].size(); top = maxf(top, fast[0][k])
		print("  %s: %.1f tiles a second at most, off by %.3f at 15 pictures a second" % [key, top, off]); ok(top > 1.0 and off < top * 0.01, key + ": the speed depends on the pictures a second")
	# a park with people in it
	var co := Company.new(); co.begin("Demo", true, 7); co.park().crowd.R.seed = 5; Demo.run(co); var p := co.park(); var all: Array[RideView] = []; var looks := 0; var empty := 0;
	for r: Ride in p.rides.values(): if r.sort != "shop": var v := RideView.new(); get_root().add_child(v); v.setup(r, mats); all.append(v)
	for k in 150 * 20:
		p.step(0.05)
		for v in all:
			v.frame(p.clock, 0.0); var r := v.r; var n := 0; var last := 0
			if v.cars:
				for i in v.cars.where.size():
					var q: Dictionary = r.cars[i] if i < r.cars.size() else {}
					if q.is_empty() or q.s == "shed": continue
					for g: int in q.on.size(): if (q.on[g] as Guest).mode == Guest.RIDE: n += 1; last = (i * v.cars._cars + v.cars._spare) * v.cars._seats.size() + g + 1
				ok(v.cars.riders.visible_instance_count == last, "%s: %d places drawn, the last guest sits in %d" % [r.key, v.cars.riders.visible_instance_count, last])
			elif v.riders and v._clock == p.clock:
				for g: Guest in r.aboard: if g.mode == Guest.RIDE: n += 1
				ok(v.riders.visible_instance_count == n, "%s: %d drawn, %d sit in it" % [r.key, v.riders.visible_instance_count, n])
			looks += n; empty += 1 if n == 0 else 0
	ok(looks > 5000 and empty > 500, "nothing much went on: %d guests, %d empty rides" % [looks, empty])
	print("  park: %d looks at guests in rides, %d at empty ones" % [looks, empty])
	# litter comes and goes, only as much is drawn as there is
	var folk := PeopleView.new(mats.solid); get_root().add_child(folk); folk.attach(p); var R := RandomNumberGenerator.new(); R.seed = 3; var there := {}; var most := 0
	for c in p.net.litter.size(): p.net.litter[c] = 0; folk.litter(c)
	for k in 900:
		var c := R.randi() % mini(60, p.net.size()); var on := R.randf() < (0.7 if k < 400 else 0.3) and k < 800; p.net.litter[c] = 1 + R.randi() % 3 if on else 0; folk.litter(c)
		if on: there[c] = 1
		else: there.erase(c)
		var top := -1; var m := folk.bits.multimesh; for q in folk._bit: top = maxi(top, folk._bit[q])
		most = maxi(most, there.size()); ok(folk._bit.size() == there.size() and m.visible_instance_count == top + 1 and folk.bits.visible == not there.is_empty(), "litter: %d pieces, %d drawn, the last in place %d" % [there.size(), m.visible_instance_count, top])
	ok(most > 30, "hardly any litter"); print("  litter: %d pieces at most" % most)
	changes(mats)
	await plans()
	print("BAD " if bad else "ALL GOOD ", bad); quit()

## Whatever happens to a ride, it has to look as it does when the park is opened again. One that was finished with hammers once stayed pressed flat to the ground, like a drawing.
func changes(mats: Dictionary) -> void:
	var n := 0
	for key: String in Catalog.RIDES.keys() + Catalog.SHOPS.keys() + Catalog.TRACKS.keys():
		var r: Ride
		if Catalog.TRACKS.has(key): r = track(key, 1)
		else: r = Ride.new().setup(key); r.place(256, 256, 0, 1); r.id = 1
		r.built = false; r.job = "new"; r.from_t = 0.0; r.done_t = 1000.0; var v := RideView.new(); get_root().add_child(v); v.setup(r, mats); v.frame(0.0, 50.0)
		for what: String in ["finished early", "in for an upgrade", "upgraded early", "painted", "with a second train"]:
			match what:
				"finished early": r.job = ""; r.built = true; r.open = true
				"in for an upgrade": r.job = "up"; r.from_t = 0.0; r.done_t = 1000.0
				"upgraded early": r.job = ""; r.level = 2
				"painted": r.cols[0] = Color("#123456")
				"with a second train": if r.sort == "track": r.trains = 2
			v.refresh(); v.frame(1.0, 60.0); var w := RideView.new(); get_root().add_child(w); w.setup(r, mats); w.frame(1.0, 60.0); var a := seen(v, mats); var b := seen(w, mats)
			ok(a == b, "%s, %s: %s instead of %s" % [key, what, a.filter(func(q: String) -> bool: return not q in b), b.filter(func(q: String) -> bool: return not q in a)]); ok(b.size() > 0, key + ": nothing to see"); w.free(); n += 1
		v.free()
	print("  changes: %d, each compared with a ride that was just loaded" % n)
func seen(n: Node, mats: Dictionary) -> Array[String]: # every shape, whether it shows, and its paint
	var o: Array[String] = []
	if n is MeshInstance3D or n is MultiMeshInstance3D:
		var m: Mesh = n.mesh if n is MeshInstance3D else n.multimesh.mesh; var p: Material = n.material_override; var name_: Variant = mats.find_key(p)
		o.append("%s %s %s %d %s %s" % [n.get_class(), "shows" if n.visible else "hidden", "x%d" % n.multimesh.instance_count if n is MultiMeshInstance3D else "", hash(m.surface_get_arrays(0)) if m and m.get_surface_count() else 0, m.get_aabb().size.snappedf(0.01) if m else "", name_ if name_ else "building site"])
	for c in n.get_children(): o.append_array(seen(c, mats))
	return o

## The legs of a track reach the ground, also when that is dug away below them, or closes again.
func legs(g: Game) -> void:
	var p := g.park
	var W := g.world
	var tried := 0
	var lower := 0
	for i in 400: if not W._queue.is_empty(): await process_frame
	for r: Ride in p.rides.values():
		if r.sort != "track" or not W.rides.has(r.id): continue
		var was := hash((W.rides[r.id] as RideView).cars.still.surface_get_arrays(0))
		var dug: Array[Vector3i] = []
		for q: Vector4i in (W.rides[r.id] as RideView).cars._feet:
			var z := p.land.height(q.x, q.y) - 3
			if p.act({ a = "path", c = [q.x, q.y, z, 255], s = 0, k = 1 }) == "": dug.append(Vector3i(q.x, q.y, z))
			if dug.size() > 3: break
		if dug.is_empty(): continue
		tried += 1
		for back in 2:
			if back: for q in dug: p.act({ a = "unpath", x = q.x, y = q.y, z = q.z })
			for i in 60: if i < 2 or not W._queue.is_empty(): await process_frame
			var fresh := RideView.new()
			fresh.land = p.land
			W.add_child(fresh)
			fresh.setup(r, W.mats)
			var now := hash((W.rides[r.id] as RideView).cars.still.surface_get_arrays(0))
			ok(now == hash(fresh.cars.still.surface_get_arrays(0)), "%s: its legs %s" % [r.title, "do not come up with the ground" if back else "hang in the air over a trench"])
			fresh.free()
			if not back and now != was: lower += 1
	ok(tried > 3 and lower > 3, "legs: hardly any tried: %d, %d of them longer" % [tried, lower])
	print("  legs: %d tracks with a trench below them, %d got longer legs" % [tried, lower])

## What the hand holds before it is built.
func plans() -> void:
	var dir := "user://test_rides"; DirAccess.make_dir_recursive_absolute(dir); Save.DIR = dir; Save.OPTIONS = dir + "/options.json"; var rides := 0; var tracks := 0
	var g := Game.new().setup({ server = "http://127.0.0.1:9", phone = "0" }); get_root().add_child(g)
	while not g.is_node_ready(): await process_frame
	var co := Company.new(); co.unpack(Save.from_bytes(FileAccess.get_file_as_bytes("res://art/title.park"))); co.free = true; g.co = co; g.slot = "rides"; g._go()
	for i in 20: await process_frame
	for key: String in Catalog.RIDES:
		g.take_tool(func() -> Tool: return PlaceTool.new(key)); var v := (g.tool as PlaceTool)._view; await process_frame; var was := v._clock; await process_frame; rides += 1
		ok(v.parts.is_empty() or v._clock > was and is_finite(was), key + ": its plan stands still"); ok(v.riders == null, key + ": people sit in a plan")
		var at := v.position; (g.tool as PlaceTool)._to((g.tool as PlaceTool).at + Vector2i(9, 4)); await process_frame; ok(v.position != at and v.r == (g.tool as PlaceTool)._ride, key + ": its plan stays behind")
	for d: Dictionary in Designs.LIST:
		g.take_tool(func() -> Tool: return PlaceTool.new(d.key, d)); var v := (g.tool as PlaceTool)._view; await process_frame; var was: Transform3D = v.cars.where[0]
		for i in 8: g.tool.tick(0.5)
		ok(v.cars.where[0].origin.distance_to(was.origin) > 0.05, d.name + ": the train of its plan stands still"); ok(v.cars.riders.visible_instance_count == 0, d.name + ": people sit in a plan"); tracks += 1
	g.drop_tool(); print("  plans: %d rides, %d tracks" % [rides, tracks]); await legs(g); g.queue_free(); await process_frame
	for q in DirAccess.get_files_at(dir): DirAccess.remove_absolute(dir + "/" + q)
	DirAccess.remove_absolute(dir)

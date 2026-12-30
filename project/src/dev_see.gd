class_name DevSee
extends Node
## Photographs the menus and tools: ./shot.sh name see=<what> [phone=1] [big=0]. what: a list of steps with + between them, see _step.

# tracks that go under flat ground, for pictures of tunnels
const MOLES := {
	mine = "stn*4 u01+ u11+*4 u10+ st*3 l2~ l2~ d01 d11*7 d10 u01 u11*2 u10 l2~ l2~",
	looper = "stn*4 u01+ u12+ u22+ u21+ u10+ st*4 l2~ l2~ d01 d12 d22*2 d21 d10 u01 u11*3 u10 st*2 l2~ l2~",
	comet = "stn*4 bst*5 u03 u33*3 u32 u21 u10 d01 d12 d23 d33*5 d30 st u01 u11*3 u10 brk l3~ l3~ u01 u11*2 u10 d01 d11*2 d10 st*20 brk*2 l3~ l3~",
}
static func _mole(key: String) -> String:
	var o := PackedStringArray()
	for w in String(MOLES[key]).split(" "):
		var q := w.split("*")
		for i in int(q[1]) if q.size() > 1 else 1: o.append(q[0])
	return " ".join(o)

var opts := {}
var g: Game
var _n := 0
var _in := 0.0
var _had := {}                       # the last track of have:, see bored:
func setup(o: Dictionary) -> DevSee:
	opts = o
	return self
func _ready() -> void:
	opts.quiet = "1"
	g = Game.new().setup(opts)
	add_child(g)
	if opts.has("big"): g.set_.big = int(opts.big)
	g.set_.hints = Game.HINTS.keys()
	_run()
func _run() -> void: # pictures are parted by /, and put side by side in one sheet (across=, default 2)
	var shots: Array[Image] = []
	for part in str(opts.see).split("/"):
		for s in part.split("+"):
			if s == "weigh":
				_weigh()
				continue
			if s.begins_with("frames"): # frames:3 measures for three seconds how long a picture takes
				await _frames(float(s.get_slice(":", 1)))
				continue
			if s.begins_with("board:"): # board:looper, board:looper:look, board:looper::6, see dev_board.gd
				await DevBoard.run(g, s.get_slice(":", 1), s.get_slice(":", 2) if s.get_slice_count(":") > 2 else "", float(s.get_slice(":", 3)) if s.get_slice_count(":") > 3 else 2.0)
				continue
			if s.begins_with("lap:"): # lap:looper:40:name, the sound of a lap. lap:mine:20:name:in:-0.02 begins there, see at:
				await DevBoard.lap(g, s.get_slice(":", 1), float(s.get_slice(":", 2)), s.get_slice(":", 3), _step.bind("at:" + ":".join(s.split(":").slice(4))) if s.get_slice_count(":") > 4 else Callable())
				continue
			if s.begins_with("hear:"):
				await _hear(s.get_slice(":", 1), float(s.get_slice(":", 2)))
				continue
			_step(s)
			for i in 3: await get_tree().process_frame
			while s.begins_with("demo") and g.world.ready_ < 1.0: await get_tree().process_frame
		while g.world.ready_ < 1.0: await get_tree().process_frame
		var from := Time.get_ticks_msec()
		while g.riding and (g.view.real == null or g.view.real.shut > 0.0 or not g.view.real.ready_) and Time.get_ticks_msec() - from < 20000: await get_tree().process_frame
		if g.view.real: print("[seat] all there after %.1f s: %s" % [(Time.get_ticks_msec() - from) / 1000.0, g.view.real.ready_])
		for i in int(opts.get("frames", "14")): await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		shots.append(im)
	var n := mini(shots.size(), int(opts.get("across", "2")))
	var s := shots[0].get_size() + Vector2i(4, 4)
	var sheet := Image.create(s.x * n - 4, s.y * ceili(shots.size() / float(n)) - 4, false, Image.FORMAT_RGB8)
	for i in shots.size(): sheet.blit_rect(shots[i], Rect2i(Vector2i.ZERO, s), Vector2i(i % n, i / n) * s)
	if opts.has("x2"): sheet.resize(sheet.get_width() * 2, sheet.get_height() * 2, Image.INTERPOLATE_NEAREST)
	sheet.save_png("res://../shots/%s.png" % opts.get("shot", "see"))
	get_tree().quit()
## Which things have how many triangles: the heaviest first.
func _weigh() -> void:
	var sum := {}
	var all: Array[Node] = [g.view.world]
	while not all.is_empty():
		var o: Node = all.pop_back()
		if o is Node3D and not o.visible: continue
		all.append_array(o.get_children())
		var m: Mesh = null
		var n := 1
		if o is MeshInstance3D: m = o.mesh
		elif o is MultiMeshInstance3D and o.multimesh:
			m = o.multimesh.mesh
			n = o.multimesh.visible_instance_count if o.multimesh.visible_instance_count >= 0 else o.multimesh.instance_count
		if m == null: continue
		var t := 0
		for i in m.get_surface_count():
			var a := m.surface_get_arrays(i)
			t += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] else a[Mesh.ARRAY_VERTEX].size()) / 3
		var p := o
		while p.get_parent() and p.get_script() == null: p = p.get_parent()
		var k: String = (p.get_script().get_global_name() if p.get_script() else p.name) + ("*" if n > 1 else "") + (" shade" if o.cast_shadow else "")
		if p is RideView: k += " " + p.r.key
		if not sum.has(k): sum[k] = [0, 0, 0]
		sum[k][0] += t * n
		sum[k][1] += 1
		sum[k][2] = maxi(sum[k][2], t)
	var l := sum.keys()
	l.sort_custom(func(a: String, b: String) -> bool: return sum[a][0] > sum[b][0])
	for q: String in l.slice(0, 26): print("[weigh] %7d triangles in %d nodes, one has up to %d: %s" % [sum[q][0], sum[q][1], sum[q][2], q])
func _frames(secs: float) -> void:
	while g.riding and (g.view.real == null or g.view.real.shut > 0.0 or not g.view.real.ready_): await get_tree().process_frame
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(g.view.vp.get_viewport_rid(), true)
	for i in 20: await get_tree().process_frame
	var l := PackedFloat32Array()
	var from := Time.get_ticks_usec()
	var was := from
	var gpu := 0.0
	var cpu := 0.0
	while was - from < secs * 1000000.0:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		l.append((now - was) / 1000.0)
		was = now
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(g.view.vp.get_viewport_rid())
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(g.view.vp.get_viewport_rid())
	var n := l.size()
	l.sort()
	print("[frames] %d pictures, half of them under %.1f ms, 95 of 100 under %.1f, worst %.1f; graphics chip %.1f, engine %.1f; %d calls, %d thousand triangles" % [n, l[n / 2], l[n * 95 / 100], l[n - 1], gpu / n, cpu / n, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
## Writes down what comes out of the speakers: hear:name:seconds -> shots/name.wav (look at it with tools/hear.mjs)
func _hear(name_: String, secs: float) -> void:
	var rec := AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, rec)
	rec.set_recording_active(true)
	var t := 0.0
	var said := {}
	while t < secs:
		await get_tree().process_frame
		t += get_process_delta_time()
		for q in g.sound._voice: if q.key != "" and q.vol > 0.01: said[q.key + " " + str(q.p.stream.resource_path).get_file()] = snappedf(q.vol, 0.01)
	rec.set_recording_active(false)
	rec.get_recording().save_to_wav("res://../shots/%s.wav" % name_)
	print("[heard] %s: song %s, %d people near, %s" % [name_, g.sound._song, g.sound._near, said])
func _place_at(at: Vector2) -> Array:
	var p := g.world.ground_at(at * g.hud.k)
	return [p.x, p.y, p.z]
func _hand_at(id: int, at: Vector2, more: Dictionary) -> void:
	more.p = _place_at(at).map(func(v: float) -> int: return roundi(v * 10.0))
	g.others.heard(id, more)
static func _oval(t: Vector2i) -> Dictionary:
	var o := {}
	for j in range(-3, 4): for i in range(-5, 6): if i * i / 25.0 + j * j / 9.0 <= 1.1: o[Dig.number(t.x + i, t.y + j)] = true
	return o
func _step(s: String) -> void:
	var a := s.split(":")
	var x := a[1] if a.size() > 1 else ""
	match a[0]:
		"title": pass
		"drop": g.title_._drop({ id = "none", title = x.replace("_", " "), code = "BCDFGHJK" }) # the question before a shared park is deleted
		"new":
			Land.new().make(7, "meadow")
			g.begin("Willow Bay", x == "free", 7)
		"demo":
			var co := Company.new()
			if x == "": co.unpack(Save.from_bytes(FileAccess.get_file_as_bytes("res://art/title.park")))
			else: # demo:coast or demo:coast:12, a sample park on other land. demo:meadow:12:hills is one from before there was flat land
				co.begin("Willow Bay", true, 7)
				if x != "meadow" or a.size() > 2:
					co.parks.clear()
					co.open_site(x, int(a[2]) if a.size() > 2 else 77, Biome.ALL[x].name, Land.HILLY if a.size() > 3 else Land.FLAT_LAND)
				Demo.run(co, true)
				for i in 60 * 20: co.park().step(0.05)
				print("[%s] guests %d, stars %.1f, rides %d" % [x, co.park().crowd.count, co.park().stars, co.park().rides.size()])
			co.title = "Willow Bay"
			co.free = opts.has("free")
			co.cash = 48210
			co.rank = 2
			for k in ["cups", "wheel", "timber", "looper", "flume", "tubes", "t_candy", "popcorn", "bumper", "galleon"]: co.unlocked[k] = 1
			for i in int(float(opts.get("run", "4")) * 30): co.park().step(1.0 / 30.0)
			g.co = co
			g.slot = "see"
			g._go()
		"page": g.hud.open({ rides = func() -> Page: return Pages.Shelf.new("rides"), coasters = func() -> Page: return Pages.Shelf.new("coasters"), water = func() -> Page: return Pages.Shelf.new("water"), shops = func() -> Page: return Pages.Shelf.new("shops"), scenery = func() -> Page: return Pages.Scenery.new(), lab = func() -> Page: return Office.Lab.new(), park = func() -> Page: return Pages.ParkInfo.new(), money = func() -> Page: return Pages.Money.new(), goals = func() -> Page: return Office.Goals.new(), crews = func() -> Page: return Office.Crews.new(), map = func() -> Page: return Office.MapPage.new(), share = func() -> Page: return Office.Share.new(), menu = func() -> Page: return Office.Menu.new(), company = func() -> Page: return Office.CompanyPage.new(), folk = func() -> Page: return Pages.Folk.new() }[x])
		"tab":
			Pages.ParkInfo.tab = int(x)
			g.hud.page.rebuild()
		"track": g.hud.open(func() -> Page: return Pages.TrackKind.new(x))
		"ride":
			for r: Ride in g.park.rides.values():
				if r.key == x or r.title == x:
					g.hud.open(func() -> Page: return Pages.RideInfo.new(r))
					break
		"rtab":
			g.hud.page.tab = int(x)
			g.hud.page.rebuild()
		"guest": g.hud.open(func() -> Page: return Pages.GuestInfo.new(g.park.crowd.people[int(x)]))
		"sweepers": # sweepers:12, who sweeps where
			while g.park.crowd.brooms.who.size() < int(x): g.park.act({ a = "hire", k = "sweeper" })
			for i in 30 * 90: g.park.step(1.0 / 30.0)
			Pages.ParkInfo.tab = 1
			Pages.ParkInfo.pieces = true
			g.hud.open(func() -> Page: return Pages.ParkInfo.new())
		"friend": # friend:Robin:120:90, somebody else in the park, whose hand is at this place of the picture. More steps below
			g.net.state = "on"
			g.net._me = 0
			var l: Array = g.net.people if not g.net.people.is_empty() else [{ id = 0, name = "You", me = true, keeper = true, look = false, away = false }]
			l.append({ id = l.size(), name = x.replace("_", " "), me = false, keeper = false, look = false, away = false })
			g.net.people = l
			g.others.who(l)
			_hand_at(l.size() - 1, Vector2(float(a[2]), float(a[3])) if a.size() > 3 else Vector2(120, 90), { a = ["look"] })
		"fhand": _hand_at(int(x), Vector2(float(a[2]), float(a[3])), {})
		"fdoes": g.others.heard(int(x), { a = Array(a.slice(2)) })                                    # fdoes:1:page:Lab
		"fsay": g.others.hailed({ f = int(x), k = "say", w = "", s = a[2].replace("_", " ") })
		"fsign": g.others.hailed({ f = int(x), k = a[2] })
		"fpin": g.others.hailed({ f = int(x), k = "look", p = _place_at(Vector2(float(a[2]), float(a[3]))) })
		"fride", "fcall": # fride:1:timber sits in it, fcall:1:timber asks us to come along
			for r: Ride in g.park.rides.values():
				if r.key != a[2]: continue
				if a[0] == "fcall": g.others.hailed({ f = int(x), k = "ride", r = r.id })
				else: g.others.heard(int(x), { a = ["ride", r.id], s = [r.id, int(a[3]) if a.size() > 3 else 0], p = null, t = null })
				break
		"fhold": # fhold:1:comet:120:90, holds this ride, track, stall, scenery, lake or path there
			var p := _place_at(Vector2(float(a[3]), float(a[4])))
			var t := Vector2i(int(p[0]), int(p[2]))
			var o := {}
			if Catalog.TRACKS.has(a[2]):
				var d: Dictionary = Designs.of(a[2])[0]
				o = { a = ["tool", "track", a[2], Track.words(d.list).size()], w = " ".join(Track.words(d.list)), t = { k = "track", r = a[2], h = [t.x * 2 + 1, t.y * 2, Land.GROUND * 2 + (7 if Catalog.TRACKS[a[2]].has("under") else 2), 1], c = d.get("cols", []), l = false, o = a.size() < 6 } }
			elif Catalog.SCENERY.has(a[2]): o = { a = ["tool", "decor", a[2]], t = { k = "decor", r = a[2], x = t.x, y = t.y, z = Land.GROUND, q = 0, s = 0, c = "" } }
			elif a[2] == "lake": o = { a = ["tool", "dig", "lake"], t = { k = "dig", d = "lake", o = true, r = Dig.rows(Dig.sorted(_oval(t))) } }
			elif a[2] == "path":
				var c := []
				for i in 9: c.append_array([t.x + mini(i, 5), t.y + maxi(0, i - 5), Land.GROUND])
				o = { a = ["tool", "path"], t = { k = "path", c = c, o = true } }
			elif a[2] == "plot": o = { a = ["tool", "land", "buy"], t = { k = "plot", p = t.y / Land.PLOT * Land.PN + t.x / Land.PLOT } }
			else: o = { a = ["tool", "place", a[2]], t = { k = "ride", r = a[2], x = t.x, y = t.y, z = Land.GROUND, q = 0, o = a.size() < 6 } }
			_hand_at(int(x), Vector2(float(a[3]), float(a[4])), o)
		"signs": g.hud.friends._signs(true)
		"together": g.hud.open(Friends.page)
		"watch": g.others.watch(g.others.friend(int(x)))
		"shut": g.hud.shut_modal()
		"slow": Engine.time_scale = float(x) # slow:0.1 ten times slower, to catch what is over in a moment
		"sweeper": g.hud.open(func() -> Page: return Pages.GuestInfo.new(g.park.crowd.brooms.who[int(x)]))
		"place": g.take_tool(func() -> Tool: return PlaceTool.new(x))
		"line": # line:key, changes the queue line of the first ride of that kind
			for r: Ride in g.park.rides.values():
				if r.key == x or r.title == x:
					g.take_tool(func() -> Tool: return QueueTool.new(r))
					break
			g.view.focus = g._goal if g._goal != Vector3.INF else g.view.focus
		"longer": (g.tool as QueueTool).longer()
		"shorter": (g.tool as QueueTool).shorter()
		"fold": (g.tool as QueueTool).fold()
		"move":
			for r: Ride in g.park.rides.values():
				if r.key == x:
					g.take_tool(func() -> Tool: return PlaceTool.new(x, {}, r))
					break
		"design": g.take_tool(func() -> Tool: return TrackTool.new(x))
		"designd":
			var d: Dictionary = Designs.of(x)[0]
			g.take_tool(func() -> Tool: return TrackTool.new(x, d))
		"placed":
			var d: Dictionary = Designs.of(x)[0]
			g.take_tool(func() -> Tool: return PlaceTool.new(x, d))
		"settle": (g.tool as TrackTool).settle()
		"add": for w in x.split(","): (g.tool as TrackTool).add(w)
		"slope": for w in x.split(","): (g.tool as TrackTool).slope(int(w))
		"bend": for w in x.split(","): (g.tool as TrackTool).bend(w)
		"finish":
			var tt := g.tool as TrackTool
			tt.finish()
			while tt._job: if tt._job.go(100000): tt._home()
		"looking": # the wand at work, held still for the picture
			var tt := g.tool as TrackTool
			tt.finish()
			tt._job = Endless.new(g.park, tt.key, tt.head, tt.list.duplicate(), tt.flip)
			g.hud.tool_bar()
		"long": # the longest names a player can give
			for r: Ride in g.park.rides.values(): r.title = "Wonderful Wobbling Whale"
			g.park.title = "Wonderful Wobbling Whale"
			g.co.title = "Wonderful Wobbling Whale"
			for p: Dictionary in g.co.prints: p.name = "Wonderful Wobbling Whale"
		"walled":
			(g.tool as TrackTool)._walled = true
			g.hud.tool_bar()
		"build": g.tool.build()
		"toast": g.hud.toast(x.replace("_", " "), "i_star", "chip_light", 60.0)
		"land": g.take_tool(func() -> Tool: return LandTool.new(x))
		"paths": g.take_tool(func() -> Tool: return PathTool.new())
		"decor": g.take_tool(func() -> Tool: return DecorTool.new(x))
		"clear": g.take_tool(func() -> Tool: return ClearTool.new())
		"point": # point:fx,fy, the mouse without a tool
			g.mouse = true
			g.pointed_at = g.view.win * Vector2(float(x.split(",")[0]), float(x.split(",")[1]))
			g._point_old = true
		"hover": g.tool.hover(g.view.win * Vector2(float(x.split(",")[0]), float(x.split(",")[1])))
		"zoom": g.view.zoom = int(x)
		"rain": g.park.rain = 60.0
		"own": # buys the plots around the first field, so many rings of them
			var at := g.park.land.gate / Land.PLOT
			for i in int(x) * 2:
				for py in range(at.y - 1 - int(x), at.y + 1):
					for px in range(at.x - 1 - int(x), at.x + 1 + int(x)): g.park.act({ a = "land", p = py * Land.PN + px })
		"have" when Catalog.RIDES.has(x) and not Catalog.RIDES[x].get("sort", "") == "track": # have:tray, a ride that is no track
			g.co.trust = true
			var f := Planner.fit(g.park, x, g.park.land.gate + Vector2i(0, -14))
			var no := "no room" if f.is_empty() else g.park.act({ a = "build", k = x, x = f.x, y = f.y, r = f.r })
			g.park.finish_jobs()
			var r: Ride = g.park.rides.values()[-1]
			r.done_t = g.park.now()
			g.park.finish_jobs()
			print("[have] %s: %s %s, %s" % [x, no, r.title, Planner.connect_ride(g.park, r)])
			for i in 30 * 100: g.park.step(1.0 / 30.0)
			g.co.trust = false
		"have": # have:mine or have:mine:1, builds a ready-made track of this kind, joins it to the paths and lets guests come. have:mine:mole takes one that dives into the ground, have:mine:mole:60 puts it so far to the right
			var d: Dictionary = { list = _mole(x), name = "Mole" } if a.size() > 2 and a[2] == "mole" else Designs.of(x)[int(a[2]) if a.size() > 2 else 0]
			var w := Track.words(d.list)
			var f := {}
			g.co.trust = true
			for flip in [false, true]: if f.is_empty(): f = Planner.fit_track(g.park, x, w, g.park.land.gate + Vector2i(int(a[3]) if a.size() > 3 else 0, -14), flip, 60)
			if f.is_empty(): print("[have] no room for ", x)
			else:
				_had = { a = "build", k = x, s = f.s, l = d.list, flip = f.flip, n = d.name }
				var no := g.park.act(_had.duplicate(true))
				g.park.finish_jobs()
				var r: Ride = g.park.rides.values()[-1]
				r.done_t = g.park.now()
				g.park.finish_jobs()
				print("[have] %s: %s %s, %s" % [x, no, r.title, Planner.connect_ride(g.park, r)])
				for i in 30 * 100: g.park.step(1.0 / 30.0)
			g.co.trust = false
		"bored": # bored:mesa:7 after have: takes that track away, piles a hill up where it runs low, and builds it again. Now it goes through
			var r: Ride = g.park.rides.values().filter(func(q: Ride) -> bool: return q.key == _had.k)[-1]
			var wide := int(a[2]) if a.size() > 2 else 7
			var p := Vector3.ZERO
			var best := INF
			for i in range(0, r.line.pos.size(), 6):
				var q: Vector3 = r.line.pos[i]
				if Vector2(q.x - r.line.pos[0].x, q.z - r.line.pos[0].z).length() < wide * 0.5 + 5.0: continue
				var tall := 0.0
				for o: Vector3 in r.line.pos: if Vector2(q.x - o.x, q.z - o.z).length() < wide * 0.5 + 0.7: tall = maxf(tall, o.y)
				if tall < best:
					best = tall
					p = q
			g.co.trust = true
			var no := [g.park.act({ a = "scrap", id = r.id, l = 1 })]
			var o := Dig.order(x if x != "" else "mesa", wide, 1, Vector2i(int(p.x), int(p.z)))
			o.top = maxi(o.top, ceili((best - g.park.land.ground(p.x, p.z) + 1.6) / Land.STEP)) # high enough to go over it
			no.append(g.park.act(o))
			for q: Dig in g.park.digs.values(): q.done_t = g.park.now()
			g.park.finish_jobs()
			no.append(g.park.act(_had.duplicate(true)))
			r = g.park.rides.values()[-1]
			r.done_t = g.park.now()
			g.park.finish_jobs()
			Planner.connect_ride(g.park, r)
			for q in 30 * 60: g.park.step(1.0 / 30.0)
			g.co.trust = false
			var in_ := 0.0 # where on its way it goes in
			for i in r.line.pos.size(): if in_ == 0.0 and g.park.land.ground(r.line.pos[i].x, r.line.pos[i].z) > r.line.pos[i].y + 0.9: in_ = r.line.dist[i] / r.line.dist[-1]
			_in = in_
			print("[bored] ", no, " ", r.key, " at ", p, " high ", best, " goes in at ", in_)
		"wait": # lets the park run for so many seconds
			for i in int(x) * 30: g.park.step(1.0 / 30.0)
		"dig": # dig:pond:13:1:0.5:-8:-10, a shape so wide, turned so far, so much of the work done, so far from the gate
			var way: Dictionary = Dig.SHAPES[x]
			var c := g.park.land.gate + Vector2i(int(a[5]) if a.size() > 5 else -9, int(a[6]) if a.size() > 6 else -12)
			g.co.trust = true
			print("[dig] ", g.park.act(Dig.order(x, int(a[2]) if a.size() > 2 else way.size, int(a[3]) if a.size() > 3 else 1, c)))
			g.co.trust = false
			if not g.park.digs.is_empty():
				var d: Dig = g.park.digs.values()[-1]
				var much := float(a[4]) if a.size() > 4 else 1.0
				if much >= 1.0: d.done_t = g.park.now()
				else:
					d.from_t = g.park.now() - 1000.0 * much
					d.done_t = d.from_t + 1000.0
				g.park.finish_jobs()
				if not opts.has("stay"): g.view.focus = d.middle()
		"askflat": g._ask_flat(0.0)
		"digpage": g.hud.open(func() -> Page: return Earth.Shapes.new(x)) # digpage:lake
		"digs": g.hud.open(func() -> Page: return Earth.Info.new(g.park.digs.values()[int(x)])) # the page of one of them
		"digtool": # digtool:lake:kidney or digtool:hill, the tool with a shape or with the brush
			g.view.zoom = mini(g.view.zoom, 2)
			g.take_tool(func() -> Tool: return DigTool.new(x, a[2] if a.size() > 2 else ""))
		"redig": g.take_tool(func() -> Tool: return DigTool.new((g.park.digs.values()[int(x)] as Dig).kind, "", g.park.digs.values()[int(x)]))
		"byhand": (g.tool as DigTool).by_hand()
		"bigger": (g.tool as DigTool).bigger(int(x))
		"away": (g.tool as DigTool)._brush(false)
		"lake": # digs one behind the gate and puts the swans on it
			var c := g.park.land.gate + Vector2i(-7, -9)
			var say := []
			say.append(g.park.act(Dig.order("pond", 13, 0, c)))
			for d: Dig in g.park.digs.values(): d.done_t = g.park.now()
			g.park.finish_jobs()
			var f := Planner.fit(g.park, "paddle", c + Vector2i(8, 0))
			say.append(f)
			if not f.is_empty():
				say.append(g.park.act({ a = "build", k = "paddle", x = f.x, y = f.y, r = f.r }))
				g.park.finish_jobs()
				say.append(Planner.connect_ride(g.park, g.park.rides.values()[-1]))
				for i in 60 * 30: g.park.step(1.0 / 30.0)
			print("[lake] ", say)
		"time": g.park.clock = floorf(g.park.clock / Park.DAY) * Park.DAY + Park.DAY * float(x) # 0 to 1
		"go": g.go_to(Vector3(g.view.focus.x + float(x.split(",")[0]), g.view.focus.y, g.view.focus.z + float(x.split(",")[1])))
		"to": # to:looper, looks at the last ride of this kind. to:looper:0.6 at this part of its track
			for r: Ride in g.park.rides.values():
				if r.key != x: continue
				var p: Vector3 = r.line.pos[int((r.line.pos.size() - 1) * (float(a[2]) if a.size() > 2 else 0.0))] if r.line else Vector3(r.x + r.w * 0.5, 0.0, r.y + r.d * 0.5)
				g.go_to(Vector3(p.x, g.view.focus.y, p.z))
				g.view.focus = g._goal if g._goal != Vector3.INF else g.view.focus
		"hud": g.hud.hide_all(x == "off")
		"turn": g.rotate_view(int(x))
		"scroll": g.hud._body.scroll_vertical = int(x)
		"rank": g._ranked(int(x))
		"site": # opens a park somewhere else, with money enough for it
			g.co.cash += 1000000.0
			g.co.rank = 4
			g.travel(x, true, "Far Away")
		"poster": # the picture that goes with a link: RES=1200x630 ./see.sh share title+poster
			var t := g.title_
			var m := 3.0 / g.hud.k
			t.box.visible = false
			t.logo.scale = Vector2.ONE * m
			t.logo.position.x = roundf((g.hud.W - t.logo.texture.get_width() * m) * 0.5)
			t._logo_y = 14.0
		"gate": # gate:rank:Name_of_park
			g.co.rank = int(x)
			g.park.title = a[2].replace("_", " ")
			g.hud.visible = false
			g.view.focus = Vector3(g.park.land.gate.x + 0.5, g.view.focus.y, g.park.land.gate.y - 0.5)
		"rideon":
			if a.size() < 3: Real.prepare(INF) # rideon:looper:slow gets ready as in the game
			for v: RideView in g.world.rides.values(): if v.r.title == x or v.r.key == x: g.ride_along(v)
			if not g.riding: print("[seat] here are ", g.world.rides.values().map(func(v: RideView) -> String: return v.r.key))
		"stop": g.set_speed(0)
		"fault": g.park.crowd.break_down(g.view.real.seat.r) # the ride we sit on breaks down
		"look": # look:x:y turns our head on a ride, in degrees to the left and up
			g.view.real.held = true
			g.view.real._turn = Vector2(deg_to_rad(float(x)), deg_to_rad(float(a[2]) if a.size() > 2 else 0.0))
		"stand": # stand:dx:dy:turn:tilt:high stands beside the gate instead, dx to the right and dy into the park, on top of a ride along
			var q := g.park.land.gate
			var f := func(i: int, d: float) -> float: return float(a[i]) if a.size() > i else d
			var p := Vector3(q.x + 0.5 + float(x), 0, q.y + 0.5 - f.call(2, 0.0))
			p.y = g.park.land.ground(p.x, p.z) + f.call(5, 0.55)
			g.view.real.stand = Transform3D(Basis(Vector3.UP, deg_to_rad(f.call(3, 0.0))) * Basis(Vector3.RIGHT, deg_to_rad(f.call(4, 0.0))), p)
		"way": # way:shade:0 changes one number of the picture's level, way:hide:leaves leaves something out
			var R := g.view.real
			if x == "hide":
				if a[2] == "lens": g.view.screen.material = null
				else:
					for n: Node in { leaves = [R.green], folk = [R.folk, g.world.folk], sky = [R.sky], land = g.world.chunks.values(), rides = g.world.rides.values(), us = [R.us], drops = [R.drops], all = [g.view.world] }[a[2]]:
						if n is VisualInstance3D: n.layers = 0
						for m: VisualInstance3D in n.find_children("*", "VisualInstance3D", true, false): m.layers = 0
			elif x == "atlas": RenderingServer.directional_shadow_atlas_set_size(int(a[2]), true)
			else:
				R.way = R.way.duplicate()
				R.way[x] = float(a[2])
				R._able()
		"duck": # duck:20 looks at the first duck, so many degrees round it
			for v: DigView in g.world.digs.values():
				if v._ducks.is_empty(): continue
				var q: Vector2 = v._ducks[0].at
				var to := Basis(Vector3.UP, deg_to_rad(float(x)) + v._ducks[0].yaw) * Vector3(0, 0, 1)
				g.view.real.stand = Transform3D(Basis.looking_at(-to - Vector3(0, 0.05, 0)), Vector3(q.x, DigView.WATER + 0.28, q.y) + to * 1.6)
				break
		"garden": # beds and hedges beside the way in, and all that stands along paths
			var q := g.park.land.gate
			g.co.trust = true
			var n := 0
			for e: Array in [["tulips", 0, 0, ""], ["tulips", 1, 0, "#f2c14e"], ["tulips", 0, 1, "#e8679a"], ["topiary", 1, 1, ""], ["bamboo", 2, 0, ""], ["pumpkin", 2, 1, ""]]:
				g.park.act({ a = "decor", k = e[0], x = q.x + 3 + int(e[1]), y = q.y - 4 - int(e[2]), q = 0, r = 0, c = e[3], i = g.park.free_id(1) })
			for i in 4:
				g.park.act({ a = "decor", k = ["hedge", "rosebush", "fence", "hedge"][i], x = q.x + 3 + i, y = q.y - 6, q = 0, r = 3, c = "", i = g.park.free_id(1) })
				g.park.act({ a = "decor", k = ["rosebush", "hedge", "ropes", "brick"][i], x = q.x + 3 + i, y = q.y - 7, q = 0, r = 3, c = ["#f2c14e", "", "", ""][i], i = g.park.free_id(1) })
			print("[garden] ", g.park.decor.size())
		"at": # at:0.4 lets time go by until our train is there on its way round. at:in:0.01 so far behind the mouth of the tunnel of bored:
			if x == "in": x = str(_in + float(a[2]))
			var v: RideView = g.view.real.seat
			for i in 4000 if v.cars == null else 0:
				g.park.step(0.1)
				if v.r.phase == Ride.GO and (g.park.clock - v.r.t) * v.r.fast() / float(v.r.def.run) >= float(x): break
			for i in 4000 if v.cars else 0:
				g.park.step(0.1)
				var q: Dictionary = v.r.cars[v.cars._ours] if v.cars._ours < v.r.cars.size() else {}
				if q.get("s", "") == "go" and absf(v.cars.along(q.t) / v.cars._total - float(x)) < 0.008: break
				if i == 3999: print("[at] never came to ", x)
		"splash": # lets time go by until our boat hits the water half a second later. slow:0.2 and frames:2.75 after it show how it splashes
			var v: RideView = g.view.real.seat
			for i in 9000:
				g.park.step(0.05)
				var q: Dictionary = v.r.cars[v.cars._ours] if v.cars._ours < v.r.cars.size() else {}
				if q.get("s", "") != "go": continue
				var there := false
				for p in v.cars.splashes: if v.cars.along(q.t) < p and v.cars.along(q.t + 0.5) >= p: there = true
				if there: break
		"drag": # screen fractions: x0,y0,x1,y1
			var q := x.split(",")
			g.tool.press(g.view.win * Vector2(float(q[0]), float(q[1])))
			for i in 9: g.tool.drag(g.view.win * Vector2(lerpf(float(q[0]), float(q[2]), i / 8.0), lerpf(float(q[1]), float(q[3]), i / 8.0)))
			if g.tool is DigTool: g.tool.release(g.view.win * Vector2(float(q[2]), float(q[3])), false)
		"name": g.hud.type_in("Name your park", "Willow Bay", func(_t: String) -> void: pass)
		"key": pass

class Endless extends Planner.WayHome: # never finds anything
	func go(_usec: int) -> bool: return false

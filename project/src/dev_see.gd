class_name DevSee
extends Node
## Photographs the menus and tools: ./shot.sh name see=<what> [phone=1] [big=0]. what: a list of steps with + between them, see _step.

var opts := {}
var g: Game
var _n := 0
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
			if s.begins_with("hear:"):
				await _hear(s.get_slice(":", 1), float(s.get_slice(":", 2)))
				continue
			_step(s)
			for i in 3: await get_tree().process_frame
			while s.begins_with("demo") and g.world.ready_ < 1.0: await get_tree().process_frame
		while g.world.ready_ < 1.0: await get_tree().process_frame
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
			else: # demo:coast or demo:coast:12, a sample park on other land
				co.begin("Willow Bay", true, 7)
				if x != "meadow" or a.size() > 2:
					co.parks.clear()
					co.open_site(x, int(a[2]) if a.size() > 2 else 77, Biome.ALL[x].name)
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
		"place": g.take_tool(func() -> Tool: return PlaceTool.new(x))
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
		"wait": # lets the park run for so many seconds
			for i in int(x) * 30: g.park.step(1.0 / 30.0)
		"lake": # digs one behind the gate and puts the swans on it
			var c := g.park.land.gate + Vector2i(-7, -9)
			var say := []
			for i in 2: say.append(g.park.act({ a = "shape", x = c.x, y = c.y, n = 11 - i * 4, d = -1 }))
			for i in 2: say.append(g.park.act({ a = "water", x = c.x, y = c.y, v = true }))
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
			for v: RideView in g.world.rides.values(): if v.r.title == x or v.r.key == x: g.ride_along(v)
		"drag": # screen fractions: x0,y0,x1,y1
			var q := x.split(",")
			g.tool.press(g.view.win * Vector2(float(q[0]), float(q[1])))
			for i in 9: g.tool.drag(g.view.win * Vector2(lerpf(float(q[0]), float(q[2]), i / 8.0), lerpf(float(q[1]), float(q[3]), i / 8.0)))
		"name": g.hud.type_in("Name your park", "Willow Bay", func(_t: String) -> void: pass)
		"key": pass

class Endless extends Planner.WayHome: # never finds anything
	func go(_usec: int) -> bool: return false

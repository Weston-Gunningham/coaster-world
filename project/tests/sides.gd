extends SceneTree
## A track in the hand: guests get to it on the better side of its station, what one sees is what gets built, and a side that the player has picked stays. ./t.sh sides 110
var g: Game
var bad := 0
var at := ""
func ok(yes: bool, what: String) -> void:
	if yes: return
	bad += 1
	print("  WRONG ", at, ": ", what)
func nap(frames: int) -> void: for i in frames: await process_frame
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var dir := "user://test_sides"; DirAccess.make_dir_recursive_absolute(dir); Save.DIR = dir; Save.OPTIONS = dir + "/options.json"
	var parts := 0; var moved := 0; var turned := 0; var built := 0; var most := 0
	g = Game.new().setup({ server = "http://127.0.0.1:9", phone = "1" }); root.add_child(g)
	while not g.is_node_ready(): await process_frame
	root.size = Vector2i(375, 812)
	for park: String in ["new", "busy"]:
		var n := 0
		for d: Dictionary in Designs.LIST:
			n += 1
			if park == "busy" and n % 3 != 0: continue
			if park == "new" or n == 3: # the busy park takes them all
				var co := Company.new()
				if park == "new": co.begin("Sides", true, 7)
				else: co.unpack(Save.from_bytes(FileAccess.get_file_as_bytes("res://art/title.park"))); co.free = true
				g.co = co; g.slot = "sides"; g._go(); await nap(3)
			g.park.finish_jobs()
			at = "%s, %s park" % [d.name, park]
			g.take_tool(func() -> Tool: return PlaceTool.new(d.key, d)); var t := g.tool as PlaceTool; await still(t)
			if not t.fits: print("  no room for ", at); g.drop_tool(); continue
			good(t); most = maxi(most, t.way.extra() if park == "new" else 0)
			ok(park != "new" or t.way.extra() <= 12, "%d pieces of path more than the line needs" % t.way.extra())
			var home := t.at
			for i in 8: # a finger that drags it about, and turns it now and then
				if i % 4 == 3: t.turn()
				var side: bool = t.design.get("flip", false); t._to(home + Vector2i(i % 4 * 5 - 8, i / 4 * 8 - 6)); await still(t)
				if t.fits: good(t); moved += 1; turned += int(side != t.design.get("flip", false))
			t.turn(); t.turn()
			t._to(home); await still(t); ok(t.fits, "it does not fit any more where it was"); good(t); var plan := t.way; var way: bool = t.design.get("flip", false)
			t.build(); var r: Ride = g.park.rides.values()[-1]; ok(r.sort == "track" and r.title.begins_with(d.name), "it was not built")
			ok(r.flip == way, "it was built with the platform on the other side"); same(r, plan); built += 1
			await nap(2); ok(g.tool == null and g.world.holder.find_children("*", "RideView", false, false).filter(func(v: RideView) -> bool: return v.fake).is_empty(), "the see-through copy stays")
	parts += 1; print("  part ", parts, " after ", Time.get_ticks_msec() / 1000, " s")
	for key: String in Catalog.TRACKS: # the designer: a new station looks to a path, and follows until somebody picks a side
		at = "designer, " + key; var co := Company.new(); co.begin("Sides", true, 7); g.co = co; g.slot = "sides"; g._go(); await nap(4)
		g.take_tool(func() -> Tool: return TrackTool.new(key)); var t := g.tool as TrackTool; await nap(2)
		ok(t._why == "", "the station starts where it cannot stand: " + t._why); ok(t._ways(t.head, t.flip) <= t._ways(t.head, not t.flip), "it starts on the far side"); ok(t._ways(t.head, t.flip) < 16.0, "it starts %.0f pieces from a path" % t._ways(t.head, t.flip))
		var home := t.head.tile()
		for i in 12:
			t._to(home + Vector2i(i % 4 * 4 - 6, i / 4 * 4 - 4)); if i % 3 == 2: t.turn()
			if t._why == "" and t._ways(t.head, t.flip) > t._ways(t.head, not t.flip) + 1.6:
				t.flip = not t.flip; ok(t._site(t.head) != "", "the doors look away from the path"); t.flip = not t.flip # unless there is no room for them on the other side
		for i in 12: # wherever one looks, the track can go on from where the station starts
			g.drop_tool(); g.drafts = {}; g.view.focus = Vector3(g.park.land.gate.x + i % 4 * 6 - 9, 0, g.park.land.gate.y - 5 - i / 4 * 6); await nap(2)
			g.take_tool(func() -> Tool: return TrackTool.new(key)); t = g.tool as TrackTool; ok(t._why == "", "the station starts where it cannot stand: " + t._why); t.settle(); var n := t.list.size()
			for word in ["st", "l1", "r1"]: t.bend(word)
			ok(not t.placing and t.list.size() > n, "nothing can be laid after the station at %s from the gate" % (t.head.tile() - g.park.land.gate)); t.list = t.list.slice(0, n)
		g.drop_tool(); g.drafts = {}; g.take_tool(func() -> Tool: return TrackTool.new(key)); t = g.tool as TrackTool; await nap(1); home = t.head.tile()
		press(t, "Side"); var side := t.flip
		for i in 8:
			t._to(home + Vector2i(i % 4 * 4 - 6, i / 4 * 4 - 4)); t.turn(); ok(t.flip == side, "the side that was picked does not stay")
		g.drop_tool(); await nap(1)
	parts += 1; print("  part ", parts, " after ", Time.get_ticks_msec() / 1000, " s")
	for d: Dictionary in Designs.LIST: # a finished track that is opened again: the side is looked at once more at the end, unless it was picked
		if Designs.LIST.find(d) % 2 == 1: continue
		for picked: bool in [false, true]:
			at = "%s opened again%s" % [d.name, ", side picked" if picked else ""]; var co := Company.new(); co.begin("Sides", true, 7); g.co = co; g.slot = "sides"; g._go(); await nap(3)
			g.take_tool(func() -> Tool: return TrackTool.new(d.key, d)); var t := g.tool as TrackTool; await nap(2)
			if t._why != "": g.drop_tool(); continue
			if picked: press(t, "Side")
			var side := t.flip; t.settle(); await nap(2)
			if t._why != "": g.drop_tool(); continue
			var r: Ride = g.park.may_track(t.key, t.head, t.list, t.flip).ride; var o := r.turned(); ok(not picked or t.flip == side or not Planner.walks_in(g.park, o, Planner.room_of(o)), "the side that was picked does not stay"); var now := Approach.plan(g.park, r, Planner.ground_of(r))
			ok(picked or Approach.other_side(g.park, r, now) == null, "the other side would be much better"); ok(t._show_ != null, "no test train"); g.drop_tool(); await nap(1)
	parts += 1; print("  part ", parts, " after ", Time.get_ticks_msec() / 1000, " s")
	var laid := 0
	for park: String in ["new", "busy"]: # flat rides: built, and then moved
		var co := Company.new()
		if park == "new": co.begin("Sides", true, 7)
		else: co.unpack(Save.from_bytes(FileAccess.get_file_as_bytes("res://art/title.park")))
		co.free = true; g.co = co; g.slot = "sides"; g._go(); await nap(4); var n := 0
		for key: String in Catalog.RIDES:
			n += 1; if (n % 3 != 0 if park == "new" else n % 2 != 0) or Catalog.RIDES[key].has("lake"): continue
			at = "%s, %s park" % [key, park]; g.take_tool(func() -> Tool: return PlaceTool.new(key, {})); var t := g.tool as PlaceTool; await still(t)
			if not t.fits: g.drop_tool(); continue
			var plan := t.way; t.build(); var r: Ride = g.park.rides.values()[-1]; ok(r.key == key and plan != null, "it was not built"); same(r, plan); laid += 1; g.park.finish_jobs()
			at += ", moved"; g.take_tool(func() -> Tool: return PlaceTool.new(key, {}, r)); t = g.tool as PlaceTool; await nap(2); var from := Vector2i(r.x, r.y)
			for o: Vector2i in [Vector2i(6, 0), Vector2i(-7, 3), Vector2i(3, -8)]:
				t._to(from + o); await still(t)
				if t.fits: break
			if not t.fits or t.at == from: g.drop_tool(); continue
			plan = t.way; t.build(); ok(Vector2i(r.x, r.y) != from and plan != null, "it was not moved"); same(r, plan); laid += 1
	ok(laid > 20, "only %d lines were laid and compared" % laid); parts += 1; print("  part ", parts, " after ", Time.get_ticks_msec() / 1000, " s")
	var quick := 0; var asked := 0; var rng := RandomNumberGenerator.new(); rng.seed = 5
	for park: String in ["busy", "hilly"]: # a flat ride: the quick look before the rules are asked never says no where they would say yes
		var co := Company.new()
		if park == "busy": co.unpack(Save.from_bytes(FileAccess.get_file_as_bytes("res://art/title.park")))
		else: co.begin("Sides", true, 7); co.parks.clear(); co.open_site("alpine", 77, "Sides", Land.HILLY)
		co.free = true; g.co = co; g.slot = "sides"; g._go(); await nap(3)
		for key: String in Catalog.RIDES:
			at = "quick look at %s, %s park" % [key, park]; g.take_tool(func() -> Tool: return PlaceTool.new(key, {})); var t := g.tool as PlaceTool; await nap(1); var r := Ride.new().setup(key)
			for i in 200:
				var c := g.park.land.gate + Vector2i(rng.randi_range(-30, 30), rng.randi_range(-50, 6)); var q := rng.randi() % 4; r.place(c.x, c.y, g.park.land.height(c.x, c.y), q); asked += 1
				if t._barred(r): quick += 1; ok(t._can(c, q).why != "", "nothing is in the way at %s, turned %d" % [c, q])
			g.drop_tool()
	parts += 1; print("  part ", parts, " after ", Time.get_ticks_msec() / 1000, " s")
	for q in DirAccess.get_files_at(dir): DirAccess.remove_absolute(dir + "/" + q)
	DirAccess.remove_absolute(dir)
	ok(parts == 5, "only %d of 5 parts came to the end" % parts); at = "all"; ok(quick > asked / 10, "the quick look hardly ever says no: %d of %d" % [quick, asked]); ok(turned > 0 and turned < moved / 2, "%d of %d steps changed the side" % [turned, moved])
	print("%d tracks built, %d steps with a finger, the side changed at %d of them. In a new park at most %d pieces of path more than the line needs. %d lines of flat rides came out as shown. A quick look was enough at %d of %d places" % [built, moved, turned, most, laid, quick, asked]); print("BAD " if bad else "ALL GOOD ", bad)
	OS.kill(OS.get_process_id()) # Godot 4.7.2 crashes when it takes this script apart at the end. The game itself quits as it should

## Until the ways are worked out and nothing changes any more.
func still(t: PlaceTool) -> void:
	var same := 0; var side: bool = t.design.get("flip", false); var flips := 0
	for i in 90:
		await process_frame
		if t.design.get("flip", false) != side: side = not side; flips += 1; same = 0
		same = same + 1 if t._way_in <= 0.0 else 0
		if same > 3: break
	ok(flips < 2, "the platform jumps to and fro (%d times)" % flips); ok(same > 3, "it does not come to rest")
## Is the queue line that was laid the one that was shown? And did the way out come out?
func same(r: Ride, plan: Approach) -> void:
	if plan == null: return
	var l := Array(g.park.line_of(r)).map(func(i: int) -> Vector2i: return Vector2i(g.park.net.cell[i].x, g.park.net.cell[i].y))
	ok(l == Array(plan.line), "the line lies at %s and not at %s" % [l, plan.line])
	for q in plan.exit: ok(not g.park.net.columns.get(q, []).is_empty(), "a piece of the way out is missing at %s" % q)
func good(t: PlaceTool) -> void:
	ok(t.way != null, "the ways were not worked out")
	if t.way == null: return
	var side: bool = t.design.get("flip", false); ok(t._ride.flip == side and t._flip == side, "what one sees has its platform on the other side"); ok(Approach.other_side(g.park, t._ride, t.way) == null, "the other side would be much better")
func press(t: TrackTool, word: String) -> void:
	for b: Button in g.hud.low.find_children("*", "Button", true, false): if b.is_visible_in_tree() and b.text == word: b.pressed.emit(); return
	ok(false, "no button " + word)

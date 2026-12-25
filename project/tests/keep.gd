extends SceneTree
## Is anything ever lost? What a park holds is saved seconds after every change, the last moment of a page counts, a deleted park stays deleted, and a track that is not built yet
## is still there after the designer was closed, however that happened. ./t.sh keep 100 -- saves   ./t.sh keep 100 -- tracks   ./t.sh keep 60 -- hills (they may run side by side)
var bad := 0
var parts := 0 # that came to their end: a mistake in a script stops one without a word
var g: Game
var dir := "user://test_keep"
var R := RandomNumberGenerator.new()
func ok(yes: bool, what: String) -> void:
	if yes: return
	bad += 1
	if bad < 25: print("  WRONG ", what)
func _initialize() -> void: run.call_deferred()
func wait(n := 2) -> void:
	for i in n: await process_frame
func wipe() -> void:
	for q in DirAccess.get_files_at(dir): DirAccess.remove_absolute(dir + "/" + q)

func run() -> void:
	R.seed = 11
	var all: Array = ["saves", "tracks", "hills"].filter(func(w: String) -> bool: return OS.get_cmdline_user_args().is_empty() or w in OS.get_cmdline_user_args())
	dir += "_" + "_".join(all)
	DirAccess.make_dir_recursive_absolute(dir)
	Save.DIR = dir
	Save.OPTIONS = dir + "/options.json"
	wipe()
	if "saves" in all:
		land()
		last_words()
		old_page()
	g = Game.new().setup({ server = "http://127.0.0.1:9", phone = "0" })
	get_root().add_child(g)
	while not g.is_node_ready(): await process_frame
	while g.title_ == null or g.park == null: await process_frame
	if "saves" in all:
		await soon()
		await line()
	if "tracks" in all: await tracks()
	if "hills" in all: await hills()
	g.queue_free()
	await wait()
	wipe()
	DirAccess.remove_absolute(dir)
	var want := (5 if "saves" in all else 0) + (1 if "tracks" in all else 0) + (1 if "hills" in all else 0)
	ok(parts == want and want > 0, "%d of %d parts came to their end" % [parts, want])
	print("BAD " if bad else "ALL GOOD ", bad)
	quit()

## The quick way to pack the land has to give what the slow way gives, wherever it was changed.
func land() -> void:
	var n := 0
	for s: int in [77, 5, 4711]:
		var l := Land.new()
		l.make(s, "meadow")
		for round in 6:
			var most: int = [0, 1, 7, 300, 4000, 60][round]
			for k: String in ["h", "kind", "water", "tree"]:
				var now: PackedByteArray = l.get(k)
				for i in most: now[[0, Land.N - 1, Land.N, Land.N * Land.N - 1][i] if i < 4 and round > 1 else R.randi() % (Land.N * Land.N)] = R.randi() % 4
				l.set(k, now)
			var a := l.pack()
			for k: String in ["h", "kind", "water", "tree"]:
				var at := PackedInt32Array()
				var val := PackedByteArray()
				var now: PackedByteArray = l.get(k)
				var was: PackedByteArray = l._base[k]
				for i in Land.N * Land.N:
					if now[i] != was[i]:
						at.append(i)
						val.append(now[i])
				ok(a[k][0] == at and a[k][1] == val, "land %d, round %d: %s is packed wrongly" % [s, round, k])
				n += at.size()
			var m := Land.new()
			m.unpack(a)
			ok(m.h == l.h and m.kind == l.kind and m.water == l.water and m.tree == l.tree, "land %d, round %d comes back changed" % [s, round])
	print("  land: %d changed squares packed" % n)
	parts += 1

## The copy that a page leaves in its last moment counts only when it is newer than the files, and when it can be read.
func last_words() -> void:
	var co := Company.new()
	co.begin("Keep", false, 77)
	var words := func(id: String, turn: int, saved: float, cash: float) -> Dictionary:
		co.cash = cash
		var text := JSON.stringify({ id = id, info = Save.about(co, { turn = turn, saved = saved, drafts = { junior = { n = 9 } } }), data = Marshalls.raw_to_base64(Save.to_bytes(co)) })
		return JSON.parse_string(text)
	co.cash = 100.0
	Save.put("one", Save.to_bytes(co), Save.about(co, { turn = 5, saved = 1000.5, code = "ABCDEFGH" }))
	ok(not Save.pick_up(words.call("one", 5, 1000.5, 200.0)) and Save.read("one").cash == 100.0, "the same save counts as newer")
	ok(not Save.pick_up(words.call("one", 4, 5000.0, 200.0)) and Save.read("one").cash == 100.0, "an older copy goes over a newer one, because the clock was set back in between")
	ok(Save.pick_up(words.call("one", 6, 903.25, 300.0)) and Save.read("one").cash == 300.0, "a newer copy is not taken, because the clock was set back")
	ok(is_equal_approx(float(Save.info("one").saved), 903.25) and Save.info("one").code == "ABCDEFGH" and int(Save.info("one").drafts.junior.n) == 9, "what belongs to the park is lost: %s" % Save.info("one"))
	ok(not Save.pick_up(words.call("one", 6, 1003.25, 400.0)), "it is taken twice")
	ok(Save.pick_up(words.call("two", 1, 5.0, 500.0)) and Save.read("two").cash == 500.0, "a park whose files are gone does not come back")
	var broken: Dictionary = words.call("one", 7, 2000.0, 1.0)
	broken.data = str(broken.data).left(40)
	ok(not Save.pick_up(broken), "half a copy is taken")
	for q: Dictionary in [{}, { id = "one" }, { id = "one", info = 5 }, { info = {} }, { id = "../x", info = { turn = 9e9 }, data = "" }, { id = "one", info = { turn = 9e9 } }]: ok(not Save.pick_up(q), "nonsense is taken: %s" % q)
	ok(Save.read("one").cash == 300.0 and Save.list().size() == 2, "nonsense has changed a park")
	co.cash = 100.0
	Save.put("three", Save.to_bytes(co), Save.about(co, { saved = 1000.0 })) # from a version whose saves had no number
	var next: Dictionary = words.call("three", 1, 999.0, 200.0)
	next.info.first = 1000.0
	ok(Save.pick_up(next) and Save.read("three").cash == 200.0 and Save.both.is_empty() and Save.list().size() == 3, "the first save after a park from an earlier version is not taken")
	# the list of parks gets damaged
	var whole := FileAccess.get_file_as_string(dir + "/index.json")
	for how in ["", whole.left(whole.length() / 2), "[1, 2]", "none"]:
		if how == "none": DirAccess.remove_absolute(dir + "/index.json")
		else: write("index.json", how)
		var l := Save.list()
		ok(l.size() == 3 and l.all(func(q: Dictionary) -> bool: return q.title == "Keep" and int(q.cash) in [200, 300, 500]), "the list is damaged and parks are gone: %s" % str(l).left(200))
		ok(FileAccess.get_file_as_string(dir + "/index.json").length() > 100, "the list is not written again")
	write("index.json", whole)
	# somebody else holds a file while it is saved: Windows does not let it go then
	for q in ["one.park", "index.json"]:
		var held := FileAccess.open(dir + "/" + q, FileAccess.READ)
		co.cash += 1000.0
		ok(Save.put("one", Save.to_bytes(co), Save.about(co, { turn = 50 + roundi(co.cash) })) and Save.read("one").cash == co.cash and roundi(float(Save.info("one").cash)) == roundi(co.cash), "%s is held, and the older one counts" % q)
		ok(Save.list().size() == 3 and Save.info("one").code == "ABCDEFGH", "%s is held, and the list suffers" % q)
		held.close()
		co.cash += 1000.0
		ok(Save.put("one", Save.to_bytes(co), Save.about(co)) and Save.read("one").cash == co.cash and Array(DirAccess.get_files_at(dir)).all(func(f: String) -> bool: return not f.ends_with(".new")), "%s was held, and that lasts" % q)
	write("one.new", "CWLD half a park") # the disk is full, or the game died while it wrote
	ok(Save.read("one").cash == co.cash, "half a file counts")
	DirAccess.remove_absolute(dir + "/one.new")
	DirAccess.make_dir_absolute(dir + "/one.new") # nothing can be written
	ok(not Save.put("one", Save.to_bytes(co), { cash = 1 }) and Save.read("one").cash == co.cash and int(Save.info("one").cash) != 1, "a park that was not written counts")
	DirAccess.remove_absolute(dir + "/one.new")
	write("index.json", whole.left(30)) # stopped between the new list and the old one
	write("index.new", whole)
	ok(Save.info("one").get("code", "") == "ABCDEFGH", "the new list is not used")
	for q in ["one", "two", "three"]: Save.drop(q)
	ok(Save.list().is_empty() and not FileAccess.file_exists(dir + "/index.new"), "a deleted park is still listed")
	print("  copies, lists and held files")
	parts += 1
## A page from before the saves had numbers is still open, goes on from an older park, and writes that over a newer one. Nothing of either is gone then, and "Continue" opens the one that was played longer.
func old_page() -> void:
	var co := Company.new()
	co.begin("Keep", false, 77)
	var pack := func(cash: float, played: float) -> PackedByteArray:
		co.cash = cash
		co.played = played
		return Save.to_bytes(co)
	var ours := func(turn: int, first: float, saved: float, cash: float, played: float) -> Dictionary: # what a newer page has left in its last moment
		var b: PackedByteArray = pack.call(cash, played)
		return JSON.parse_string(JSON.stringify({ id = "one", info = Save.about(co, { turn = turn, saved = saved, first = first }), data = Marshalls.raw_to_base64(b) }))
	var theirs := func(saved: float, cash: float, played: float) -> void: # the old page also takes away every file that it does not know
		wipe()
		var b: PackedByteArray = pack.call(cash, played)
		Save.put("one", b, Save.about(co, { saved = saved, code = "ABCDEFGH" }))
	# it was only looked at for a moment
	for again in 2:
		theirs.call(5000.0 + again, 120.0 + again, 130.0)
		Save.both = PackedStringArray()
		ok(Save.pick_up(ours.call(40 + again, 1000.0, 4000.0, 900.0, 3700.0)), "an old page has saved last, and what was done before is not taken")
		var l := Save.list()
		ok(l.size() == 2 and l[0].id == "one" and Save.read("one").cash == 900.0 and l[0].code == "ABCDEFGH", "the park does not come back: %s" % str(l).left(300))
		ok(l.size() == 2 and l[1].title == "Keep (other tab)" and ", ".join(Save.both) == "Keep (other tab)" and Save.read(l[1].id).cash == 120.0 + again and not l[1].has("code"), "what the old page had is gone: %s" % str(l).left(300))
		Save.both = PackedStringArray()
		ok(not Save.pick_up(ours.call(40 + again, 1000.0, 4000.0, 900.0, 3700.0)) and Save.both.is_empty() and Save.list().size() == 2, "the same copy counts twice")
	# somebody goes on with the second one, and then the old page does it again without taking files away
	Save.note("oneb", { turn = 3 })
	pack.call(130.0, 131.0)
	var l0 := Save._index()
	for k in ["turn", "first"]: l0.one.erase(k)
	l0.one.saved = 6000.0
	Save._keep(l0)
	ok(Save.pick_up(ours.call(50, 1000.0, 5500.0, 950.0, 3800.0)) and Save.list().size() == 3 and ", ".join(Save.both) == "Keep (other tab 2)" and Save.read("oneb").cash == 121.0, "a second version that somebody plays is written over: %s" % str(Save.list()).left(300))
	# somebody has played there all the time, and here only for a moment
	theirs.call(9000.0, 5000.0, 7300.0)
	Save.both = PackedStringArray()
	ok(Save.pick_up(ours.call(3, 1000.0, 1100.0, 150.0, 140.0)), "nothing is said of the second version")
	var l2 := Save.list()
	ok(l2.size() == 2 and l2[0].id == "one" and Save.read("one").cash == 5000.0 and Save.read(l2[1].id).cash == 150.0 and ", ".join(Save.both) == "Keep (other tab)", "the longer one does not stay: %s" % str(l2).left(300))
	ok(not Save.pick_up(ours.call(3, 1000.0, 1100.0, 150.0, 140.0)) and Save.list().size() == 2, "the same copy counts twice, beside a longer one")
	ok(Save.pick_up(ours.call(5, 9000.0, 9100.0, 5200.0, 7400.0)) and Save.read("one").cash == 5200.0 and Save.list().size() == 2, "it does not go on from there")
	# no room for a second one: then nothing is touched
	theirs.call(5000.0, 120.0, 130.0)
	DirAccess.make_dir_absolute(dir + "/oneb.new")
	Save.both = PackedStringArray()
	ok(not Save.pick_up(ours.call(40, 1000.0, 4000.0, 900.0, 3700.0)) and Save.both.is_empty() and Save.read("one").cash == 120.0 and not Save.info("one").has("turn"), "there is no room, and still something is written")
	DirAccess.remove_absolute(dir + "/oneb.new")
	wipe()
	print("  an old page that writes over a newer park")
	parts += 1
func write(n: String, t: String) -> void:
	var f := FileAccess.open(dir + "/" + n, FileAccess.WRITE)
	f.store_string(t)
	f.close()

## Every change is on the disk seconds later.
func soon() -> void:
	await g.begin("Keep", false, 77)
	await wait()
	for q: Array in [["build", 1.6], ["path", 6.1], ["co", 1.6], ["hurry", 1.6]]:
		g.save()
		var was := int(Save.info(g.slot).turn)
		var before := FileAccess.get_file_as_bytes("%s/%s.park" % [dir, g.slot])
		match q[0]:
			"build":
				var f := free_place("castle")
				ok(g.act({ a = "build", k = "castle", x = f.x, y = f.y, r = 0, n = "Keep" }), "the castle cannot be built")
			"path":
				var c := g.park.land.gate
				var done := false
				for i in range(2, 12):
					if not done: done = g.act_why({ a = "path", c = [c.x, c.y - i, g.park.land.height(c.x, c.y - i), 0], s = 0, q = false }) == ""
				ok(done, "no path can be laid")
			"co": ok(g.act({ a = "co", do = "title", n = "Kept" }), "the company does nothing")
			"hurry": ok(g.act({ a = "hurry", id = g.park.rides.keys()[0] }), "the hammer does nothing")
		var secs := 0.0
		while int(Save.info(g.slot).turn) == was and secs < 9.0: secs += await process()
		ok(secs <= float(q[1]) + 0.3 and FileAccess.get_file_as_bytes("%s/%s.park" % [dir, g.slot]) != before, "%s: saved after %.1f s" % [q[0], secs])
	DirAccess.make_dir_absolute("%s/%s.new" % [dir, g.slot]) # the disk takes nothing for a while
	var turn := int(Save.info(g.slot).turn)
	var said := func() -> bool: return g.hud.find_children("*", "Label", true, false).any(func(q: Label) -> bool: return q.text.begins_with("The disk does not take"))
	g.act({ a = "co", do = "title", n = "Kept again" })
	var secs := 0.0
	while not said.call() and secs < 12.0: secs += await process()
	ok(secs < 9.0 and int(Save.info(g.slot).turn) == turn, "nobody says that the disk is full, after %.1f s" % secs)
	DirAccess.remove_absolute("%s/%s.new" % [dir, g.slot])
	secs = 0.0
	while int(Save.info(g.slot).turn) == turn and secs < 9.0: secs += await process()
	ok(secs <= 3.3 and Save.read(g.slot).title == "Kept again" and g._refused == 0, "it does not try again: %.1f s" % secs)
	print("  changes are saved in time")
	parts += 1
func process() -> float:
	await process_frame
	return minf(root.get_process_delta_time(), 0.1)
func free_place(k: String) -> Vector2i:
	var c := g.park.land.gate
	for y in range(3, 14):
		for x in range(-8, 9):
			var p := Vector2i(c.x + x, c.y - y)
			if g.park.can_place(k, p.x, p.y, 0).why == "": return p
	return c

## Tracks that were begun: closed with the cross, by another tool, by another player's copy, by the first screen, by a page that was loaded again.
func tracks() -> void:
	var n := 0
	var ways := 0
	var first_way := 0
	for key: String in Catalog.TRACKS:
		first_way += 1
		g.co = Company.new()
		g.co.begin("Keep", true, 77)
		g.slot = Save.fresh()
		g.drafts = {}
		g._go()
		await wait()
		for w in 3: # each way with eight kinds or so
			var how: String = ["cross", "other tool", "refresh", "first screen", "page"][(first_way + w * 2) % 5]
			var t := draw(key, 3 + R.randi() % 8)
			if t == null:
				ok(false, "%s: no place for a station" % key)
				break
			var was := look(t)
			ok(t.list.size() > t.stations, "%s: nothing can be laid" % key)
			match how:
				"cross":
					t._leave()
					ok(g.tool == null and not g.drafts[key].open, "%s, %s: not closed" % [key, how])
					g.draw_on(key)
				"other tool":
					g.take_tool(func() -> Tool: return PathTool.new())
					g.draw_on(key)
				"refresh": g.refresh(Save.from_bytes(Save.to_bytes(g.co)))
				"first screen", "page":
					var id := g.slot
					if how == "page": g.save(true) # and the page is gone
					else: g.to_title()
					g.drafts = {}
					g.tool = null if how == "page" else g.tool
					g.playing = false
					g.resume(Save.read(id), id)
					await wait(3)
					ok(g.hud.modal != null, "%s, %s: nobody asks" % [key, how])
					g.hud.shut_modal()
					g.save()
					g.resume(Save.read(id), id)
					await wait(3)
					ok(g.hud.modal == null, "%s, %s: it asks at every start" % [key, how])
					g.draw_on(key)
			await wait()
			var u := g.tool as TrackTool
			ok(u != null and look(u) == was and not u.placing, "%s, %s:\n    %s\n    %s" % [key, how, was, look(u) if u else "nothing"])
			if u == null: break
			ways += 1
			# and on it goes, as if nothing had happened
			var many := u.list.size()
			u.undo()
			ok(u.list.size() == many - 1, "%s, %s: undo does nothing" % [key, how])
			if u.list.size() <= u.stations: continue
			if R.randf() < 0.5: # nothing is left of it: nothing is kept
				while u.list.size() > u.stations: u.undo()
				u._leave()
				ok(not g.drafts.has(key), "%s: an empty track is kept" % key)
			n += 1
		g.drop_tool()
	# finished: built, or a blueprint, and then it is no longer unfinished
	for what: String in ["built", "blueprint", "blocked", "another park"]:
		g.drafts = {}
		var d: Dictionary = Designs.of("junior")[0]
		g.take_tool(func() -> Tool: return TrackTool.new("junior", d))
		var t := g.tool as TrackTool
		t.settle()
		ok(t.closed() and t._why == "", "%s: the design does not fit: %s" % [what, t._why])
		t.undo()
		t.finish()
		while t._job: await process_frame
		ok(t.closed() and t._why == "", "%s: no way home: %s" % [what, t._why])
		t.paint(0, Color("#123456"))
		var was := look(t)
		match what:
			"built":
				t.build()
				ok(g.tool == null and g.drafts.is_empty(), "a track that is built is still unfinished")
				var r: Ride = g.park.rides.values()[-1]
				ok(" ".join(r.list) in was, "another track was built")
			"blueprint":
				t.keep()
				ok(g.drafts.is_empty(), "a blueprint is still unfinished")
				t._leave()
				ok(g.drafts.is_empty(), "a blueprint is still unfinished after leaving")
				g.take_tool(func() -> Tool: return TrackTool.new("junior", g.co.prints[-1]))
				ok((g.tool as TrackTool).cols[0].to_html(false) == "123456", "a blueprint has lost its colours")
			"blocked":
				t._leave()
				var at: Array = g.drafts.junior.s
				ok(g.act({ a = "build", k = "junior", s = at, l = d.list, flip = d.get("flip", false), n = "Other", c = ["112233", "445566", "778899"] }) or true, "")
				g.draw_on("junior")
				var u := g.tool as TrackTool
				ok(u.placing and u._mine and look(u).get_slice("|", 0) == was.get_slice("|", 0), "a track whose place is taken is not put down again")
				u._leave()
				ok(g.drafts.has("junior"), "a track whose place is taken is lost")
			"another park":
				t._leave()
				g.drafts.junior.here = "desert"
				g.draw_on("junior")
				ok((g.tool as TrackTool).placing and (g.tool as TrackTool)._why == "", "a track from another park does not find a place")
		g.drop_tool()
		for id: int in g.park.rides.keys(): g.act({ a = "scrap", id = id }) # room for the next one
	# a second one of the same kind is begun, or a blueprint is changed: the first one stays until the new one has a piece
	var kind := Catalog.TRACKS.keys().find("junior")
	var first := draw("junior", 6)
	first._leave()
	var kept: Dictionary = g.drafts.junior.duplicate(true)
	for how: String in ["undo", "back", "leave", "look", "refused"]:
		var from := {}
		if how in ["look", "refused"]: from = Designs.of("junior")[0]
		g.take_tool(func() -> Tool: return TrackTool.new("junior", from))
		var t := g.tool as TrackTool
		t.settle()
		if how == "undo": for i in 3: t.undo()
		if how == "back": while t.back(): pass
		if how == "refused":
			var full := g.co.prints
			t.g.co.visit = true # looking on: nothing may be changed
			t.keep()
			t.g.co.visit = false
			ok(g.co.prints == full and t._mine == false, "a blueprint that nobody took counts as kept")
		t.remember(true) # as a save does
		t._leave()
		ok(g.drafts.get("junior", {}).get("list") == kept.list and g.drafts.junior.s == kept.s, "%s: the unfinished track is gone" % how)
	g.take_tool(func() -> Tool: return TrackTool.new("junior", Designs.of("junior")[0]))
	(g.tool as TrackTool).settle()
	(g.tool as TrackTool).build()
	ok(g.drafts.get("junior", {}).get("list") == kept.list, "a design is built, and an unfinished track of the same kind is gone")
	g.drop_tool()
	ok(kind >= 0, "")
	# words of a track that this version does not know
	g.drafts = { junior = { list = "stn stn stn st nonsense st", n = 6, s = [500, 501, 2, 0], flip = false, name = "Odd", cols = [], chain = true, bank = false, left = false, here = g.co.here, open = true } }
	g.draw_on("junior")
	ok((g.tool as TrackTool).list.size() == 4, "nonsense in a track")
	g.drop_tool()
	print("  tracks: %d of %d kinds came back in %d ways, %d went on" % [Catalog.TRACKS.size(), Catalog.TRACKS.size(), ways, n])
	parts += 1
## A park from before there was flat land: the game asks once, keeps a copy as it was, and changes nothing but the ground.
func hills() -> void:
	var old := Company.new()
	old.begin("Hilly", true, 77)
	old.parks.clear()
	old.open_site("meadow", 77, "Hilly", Land.HILLY)
	Demo.run(old, true)
	for i in 200: old.park().step(0.05)
	var id := Save.fresh()
	Save.put(id, Save.to_bytes(old), Save.about(old))
	var was := Save.read(id)
	var early := float(Save.info(id).saved)
	var rides: Array = old.park().rides.keys()
	var many := Save.list().size()
	g.resume(Save.read(id), id)
	ok(await _asked("Flat land for your park?") and g.park.land.recipe == Land.HILLY, "nobody asks about the hills")
	await _press("Keep the hills")
	for i in 2:
		g.save()
		ok(int(Save.info(id).turn) > i and absf(float(Save.info(id).get("first", 0)) - early) < 0.01, "a park from before does not say which save it began with: %s" % Save.info(id))
	for how in ["at once", "at the next start"]:
		if how == "at the next start": g.resume(Save.read(id), id)
		ok(not await _asked("Flat land for your park?"), "it asks about the hills again, " + how)
	ok(g.park.land.recipe == Land.HILLY and Save.list().size() == many, "the hills are gone, or there is a copy nobody wanted")
	# no room for a copy: nothing happens
	var here := Save.DIR
	write("blocked", "no folder")
	Save.DIR = dir + "/blocked/parks"
	await g.flatten()
	Save.DIR = here
	ok(g.park.land.recipe == Land.HILLY and g.act_why({ a = "co", do = "title", n = "Hilly" }) == "", "made flat without a copy")
	# a track that is not finished lies on the new ground afterwards
	var t: TrackTool = null
	for i in 30:
		t = draw("looper", 5)
		if t and g.park.land.height(t.head.tile().x, t.head.tile().y) != Land.GROUND: break
	ok(t != null, "no place for a station")
	var drawn := " ".join(t.list)
	t._leave()
	# from the page of the park
	g.hud.open(func() -> Page: return Pages.ParkInfo.new())
	await wait(3)
	g._goal = Vector3.INF
	g.stop_drift()
	g.view.focus = Vector3(g.park.land.gate.x - 12, 0, g.park.land.gate.y - 30)
	await create_timer(0.5).timeout
	var at := g.view.focus
	var before := g.park.mark()
	await _press("Make it flat")
	var secs := 0.0
	while g.park.land.recipe == Land.HILLY and secs < 20.0: secs += await process()
	await wait(3)
	ok(g.park.land.recipe == Land.FLAT_LAND and g._shown == g.park and g.world.park == g.park, "the button does nothing")
	ok(g.park.rides.keys() == rides and g.hud.page == null and g.playing and g.speed == 1, "something is missing on flat land")
	ok(Vector2(g.view.focus.x, g.view.focus.z).distance_to(Vector2(at.x, at.z)) < 0.1, "it looks somewhere else now: %s, was %s" % [g.view.focus, at])
	ok(Save.read(id).parks[g.co.here].land.recipe == Land.FLAT_LAND, "the flat park is not saved")
	var copies := Save.list().filter(func(q: Dictionary) -> bool: return q.title == "Hilly (hills)")
	ok(copies.size() == 1 and Save.list().size() == many + 1, "there is no copy with the hills")
	if copies.size() == 1:
		var c := Company.new()
		c.unpack(Save.read(copies[0].id))
		ok(c.park().mark() == before and c.park().land.recipe == Land.HILLY and not copies[0].has("code"), "the copy is not what the park was")
	g.draw_on("looper")
	var u := g.tool as TrackTool
	ok(u != null and " ".join(u.list) == drawn and not u.placing and (u.head.y - u._deck()) / 2 == g.park.land.height(u.head.tile().x, u.head.tile().y), "the unfinished track is not on the ground")
	g.drop_tool()
	ok(not await _asked("Flat land for your park?"), "it asks although the park is flat")
	ok(not was.is_empty(), "")
	print("  a hilly park asks once, and leaves a copy")
	parts += 1
func _asked(head: String) -> bool: # does this question come up?
	var secs := 0.0
	while secs < 2.6:
		secs += await process()
		if g.hud.modal and g.hud.modal.find_children("*", "Label", true, false).any(func(q: Label) -> bool: return q.text == head): return true
	return false
func _press(t: String) -> void:
	var from := Time.get_ticks_msec() # a question takes no answer at first
	while Time.get_ticks_msec() - from < 420: await process_frame
	for q: Button in g.hud.find_children("*", "Button", true, false):
		if not q.is_visible_in_tree() or not (q.text == t or q.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == t)): continue
		q.pressed.emit()
		await wait()
		return
	ok(false, "there is no button %s" % t)

func draw(key: String, most: int) -> TrackTool: # a station, and some pieces after it
	g.drafts = {}
	var t: TrackTool = null
	for i in 80: # somewhere it fits
		g.view.focus = Vector3(g.park.land.gate.x + R.randi_range(-9, 9), 0, g.park.land.gate.y - R.randi_range(4, 20))
		g.take_tool(func() -> Tool: return TrackTool.new(key))
		t = g.tool as TrackTool
		if R.randf() < 0.5: t.turn()
		if t._spot() == "": t.settle()
		if not t.placing: break
	if t.placing: return null
	if R.randf() < 0.3: t.chain = not t.chain
	if R.randf() < 0.3: t.bank = not t.bank
	if R.randf() < 0.5 and not t.cols.is_empty(): t.cols[0] = Color("#%06x" % (R.randi() % 0xffffff))
	for i in 60:
		if t.list.size() >= t.stations + most or t.closed(): break
		match R.randi() % 4:
			0: t.bend(["l1", "l2", "r1", "r2", "st"][R.randi() % 5])
			1: t.slope(R.randi_range(-1, 1))
			_: t.bend("st")
	return t
func look(t: TrackTool) -> String: return "%s|%s %s|%s|%s|%s|%s %s %s" % [" ".join(t.list), t.head.x2, t.head.z2, t.head.y, t.head.way, t.flip, t.cols.map(func(c: Color) -> String: return c.to_html(false)), t.name_, t.stations]

## While the line is down somebody else may go on with the park: what is saved says until when our copy was the newest.
func line() -> void:
	g.net.state = "on"
	g.net.people = [{ id = 0, name = "A", keeper = true }, { id = 1, name = "B", keeper = false }]
	g.net._ws = null
	g.net._cut()
	ok(g.net.state == "lost", "the line is not lost")
	var then := g.net._down
	ok(absf(then - g.co.now() - 3.1) < 0.5, "it was the newest until %f" % (then - g.co.now()))
	g.co.skew += 50.0
	ok(is_equal_approx(float(Save.about(g.co, g.net.about()).until), then), "a copy from while the line was down counts as new")
	g.net._reset()
	# who did how much, and what we did ourselves: that is on the disk beside the park
	ok(g.net.hand().length() == 8 and g.net.hand() == g.net.hand() and str(g.set_.hand) == g.net.hand(), "this device has no name")
	var before := int(g.co.hands.get(g.net.hand(), 0))
	ok(g.act({ a = "co", do = "title", n = "Counted" }) and int(g.co.hands[g.net.hand()]) == before + 1, "what is done is not counted")
	ok(not g.act({ a = "co", do = "crew", nonsense = 1 }) or true, "")
	ok(Company.new().unpack(g.co.pack()) is Dictionary and Save.from_bytes(Save.to_bytes(g.co)).hands == g.co.hands, "the counts are not saved")
	g.net._shared = true
	for i in 3: ok(g.act({ a = "co", do = "title", n = "Deed %d" % i }), "")
	g.save()
	var did := Save.deeds(g.slot)
	ok(did.size() == 3 and did[2].d.n == "Deed 2" and int(did[2].i) == int(g.co.hands[g.net.hand()]), "what we did is not on the disk: %s" % str(did).left(200))
	g.net._shared = false
	# a second version of a park stands beside the first, under a name of its own
	var many := Save.list().size()
	var o := Save.read(g.slot)
	var names := [Save.aside(o.duplicate(true)), Save.aside(o.duplicate(true)), Save.aside(o.duplicate(true))]
	ok(names == ["Deed 2 (copy)", "Deed 2 (copy 2)", "Deed 2 (copy 3)"] and Save.list().size() == many + 3, "versions are called %s" % [names])
	o.title = "A park with a name so long"
	ok(Save.aside(o).ends_with("(copy)") and Save.read(g.slot).title == "Deed 2", "the first version has changed")
	Save.drop(g.slot)
	ok(Save.deeds(g.slot).is_empty(), "what we did in a park that is deleted is still there")
	parts += 1

extends SceneTree
## A whole game without a window that does what a file tells it, line by line. tests/online.test.mjs runs several of them against a real server.
## Commands: begin name | hills name | share | join code | again | reopen | do {action} | state | wait seconds | pace n | drop seconds | line | bend | break id | away 1/0 | slept seconds | leave | quit
var g: Game
var f := ""
var line := 0
var hold := 0.0
var last := 0
func _init() -> void:
	var o := {}
	for a in OS.get_cmdline_user_args(): o[a.get_slice("=", 0)] = a.substr(a.find("=") + 1)
	Engine.max_fps = 40
	f = o.file
	Save.DIR = "user://test_%s/%s" % [o.run, o.role]
	Save.OPTIONS = "user://test_%s/%s.json" % [o.run, o.role]
	DirAccess.make_dir_recursive_absolute(Save.DIR)
	var how := { server = o.server }
	if o.has("join"): how.join = o.join # the code in the address of the page
	g = Game.new().setup(how)
	root.add_child.call_deferred(g)
	_ready_.call_deferred(str(o.role))
func _ready_(role: String) -> void:
	g.set_.name = { a = "Ann", b = "Bo", c = "Cy" }.get(role, role)
	g.set_.hints = Game.HINTS.keys()
	print("> ready")
func _process(dt: float) -> bool:
	if g == null or not g.is_node_ready(): return false
	hold -= dt
	if hold > 0.0 or Time.get_ticks_msec() - last < 40: return false
	last = Time.get_ticks_msec()
	var l := FileAccess.get_file_as_string(f).split("\n", false)
	if line >= l.size(): return false
	var c := l[line].strip_edges()
	line += 1
	var x := c.substr(c.find(" ") + 1) if " " in c else ""
	match c.get_slice(" ", 0):
		"begin":
			g.begin(x, false, 7)
			_say("ok")
		"hills": # a park from before there was flat land
			var co := Company.new()
			co.begin(x, false, 7)
			co.parks.clear()
			co.open_site("meadow", 77, x, Land.HILLY)
			g.co = co
			g.slot = Save.fresh()
			g._go()
			g.save()
			_say("ok")
		"share":
			g.net.share()
			_say("ok")
		"join":
			g.net.join(x)
			_say("ok")
		"again": # like Try again on the title screen
			g.net.join(g.net.missed)
			_say("ok")
		"reopen": # like Continue on the title screen
			g.title_._load(Save.list()[0].id)
			_say("ok")
		"do": _say(JSON.stringify(g.act_why(JSON.parse_string(x))))
		"rich":
			g.co.cash += 100000.0
			_say("ok")
		"break":
			g.park.crowd.break_down(g.park.rides[int(x)])
			_say("ok")
		"state": _say(JSON.stringify(_state()))
		"wait":
			hold = float(x)
			_say("ok")
		"drop": # the line goes dead without a word
			g.net._ws.close(1000)
			g.net._cut()
			g.net._again = float(x) if x != "" else 0.4
			_say("ok")
		"line": # and is there again
			g.net._again = 0.0
			_say("ok")
		"bend": # makes this copy wrong on purpose
			g.park.land.h[1000] += 1
			_say("ok")
		"away": # what the page says when it is hidden and shown again
			g.net._hidden(x == "1")
			_say("ok")
		"slept":
			g._real -= float(x)
			_say("ok")
		"pace":
			g.set_speed(int(x))
			_say("ok")
		"leave":
			g.to_title()
			_say("ok")
		"hold": # takes a tool: hold track comet, hold ride wheel, hold path, hold lake
			var q := x.split(" ")
			g.take_tool(func() -> Tool:
				match q[0]:
					"track": return TrackTool.new(q[1])
					"made": return PlaceTool.new(q[1], Designs.of(q[1])[0])
					"ride": return PlaceTool.new(q[1])
					"decor": return DecorTool.new(q[1])
					"lake": return DigTool.new("lake", "pond")
				return PathTool.new())
			_say("ok")
		"add":
			(g.tool as TrackTool).settle()
			for w in x.split(","): (g.tool as TrackTool).add(w)
			_say("ok")
		"drag": # a finger that draws from here to there, in parts of the screen
			var q := x.split_floats(" ")
			g.tool.press(g.view.win * Vector2(q[0], q[1]))
			g.tool.drag(g.view.win * Vector2(q[2], q[3]))
			_say("ok")
		"down":
			g.drop_tool()
			_say("ok")
		"open":
			g.hud.open(func() -> Page: return Office.Lab.new() if x == "lab" else Friends.page())
			_say("ok")
		"shut":
			g.hud.close()
			_say("ok")
		"hail":
			g.others._hailed = 0
			if x == "look": g.others.show_place(g.view.focus)
			elif x == "ride": g.others.call_to(g.park.rides.values()[0])
			else: g.others.hail(x)
			_say("ok")
		"tell":
			g.others._hailed = 0
			g.others.say(x)
			_say("ok")
		"ride":
			g.ride_along(g.world.rides.values()[0])
			_say("ok")
		"look": # moves the view so many tiles
			var q := x.split_floats(" ")
			g.others._last_hand = Vector3.INF
			g.pan(Vector2(1, 0))
			g.view.focus += Vector3(q[0], 0, q[1])
			_say("ok")
		"watch":
			g.others.watch(g.others.friends[0])
			_say("ok")
		"off":
			g.stop_riding()
			_say("ok")
		"wild": # somebody whose game sends rubbish
			g.net._say(JSON.parse_string(x))
			_say("ok")
		"others": _say(JSON.stringify(_others()))
		"quit":
			g.queue_free()
			_say("ok")
			quit()
			return true
		_: _say("?")
	return false
func _say(t: String) -> void: print("> ", t)
## What we see of the others.
func _others() -> Dictionary:
	var o := g.others
	return { focus = [g.view.focus.x, g.view.focus.z], talk = o.talk.map(func(m: Dictionary) -> Array: return [m.w, m.s]), pins = o.pins.size(), deeds = o.deeds.map(func(d: Dictionary) -> Array: return [d.w, d.t, d.n]), invite = o.invite.get("r", 0), plans = o.root.get_child_count(), aboard = _aboard(),
		chips = g.hud.friends._chips.size(), watching = o.watching.name if o.watching else "", friends = o.friends.map(func(f: Others.Friend) -> Dictionary: return { name = f.name, words = o.words(f), plan = f.plan.what(), seat = f.seat, away = f.away, says = f.says if f.says_left > 0.0 else "",
			sign = f.sign if f.sign_age < 5.0 else "", at = [f.at.x, f.at.y, f.at.z] if f.at != Vector3.INF else [], with_us = _aboard() }) }
func _aboard() -> bool: return g.world.rides.values().any(func(v: RideView) -> bool: return not v._with.is_empty() or (v.cars and not v.cars._with.is_empty()))
func _state() -> Dictionary:
	var n := g.net
	var o := { state = n.state, code = n.code, look = n.look, error = n.error, missed = n.missed, playing = g.playing, people = n.people.map(func(p: Dictionary) -> String: return p.name), me = n._me, keeper = n._keeper, seeing = n.seeing, sent = n._sent.size(), speed = g.speed, visit = g.co.visit, puppet = g.co.puppet, saves = Save.list().size(), names = Save.list().map(func(q: Dictionary) -> String: return q.title), asked = g.hud.modal != null, hands = g.co.hands if g.co else {} }
	if g.park: o.merge({ recipe = g.park.land.recipe, digs = g.park.digs.values().map(func(d: Dig) -> Array: return [d.id, d.title, d.job, d.size()]), mark = g.park.mark(), cash = g.co.cash, hammers = g.co.hammers, rides = g.park.rides.values().map(func(r: Ride) -> Array: return [r.id, r.title, r.built, r.broken, r.trains]), guests = g.park.crowd.count, clock = g.park.clock, title = g.co.title, park = g.park.id, paths = g.park.net.at.size(), decor = g.park.decor.size(), staff = g.park.staff.map(func(s: Dictionary) -> Array: return [s.id, s.name]), stars = g.park.stars, asked = n._syncing > 0.0, odd = n._odd })
	return o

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
		"quit":
			g.queue_free()
			_say("ok")
			quit()
			return true
		_: _say("?")
	return false
func _say(t: String) -> void: print("> ", t)
func _state() -> Dictionary:
	var n := g.net
	var o := { state = n.state, code = n.code, look = n.look, error = n.error, missed = n.missed, playing = g.playing, people = n.people.map(func(p: Dictionary) -> String: return p.name), me = n._me, keeper = n._keeper, seeing = n.seeing, sent = n._sent.size(), speed = g.speed, visit = g.co.visit, puppet = g.co.puppet, saves = Save.list().size(), names = Save.list().map(func(q: Dictionary) -> String: return q.title), asked = g.hud.modal != null, hands = g.co.hands if g.co else {} }
	if g.park: o.merge({ recipe = g.park.land.recipe, digs = g.park.digs.values().map(func(d: Dig) -> Array: return [d.id, d.title, d.job, d.size()]), mark = g.park.mark(), cash = g.co.cash, hammers = g.co.hammers, rides = g.park.rides.values().map(func(r: Ride) -> Array: return [r.id, r.title, r.built, r.broken, r.trains]), guests = g.park.crowd.count, clock = g.park.clock, title = g.co.title, park = g.park.id, paths = g.park.net.at.size(), decor = g.park.decor.size(), staff = g.park.staff.map(func(s: Dictionary) -> Array: return [s.id, s.name]), stars = g.park.stars, asked = n._syncing > 0.0, odd = n._odd })
	return o

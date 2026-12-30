class_name Office
extends RefCounted
## The pages about the whole company: goals, crews, the Idea Lab, your parks, the map, sharing and settings.

class Goals extends Page:
	func _init() -> void:
		super()
		title = "Goals"
	func make() -> void:
		var h := UI.row(5)
		UI.put(h, [UI.icon("i_hammer"), UI.text("You have %s. One hammer finishes ten minutes of building at once." % UiText.plural(g.co.hammers, "golden hammer"), "text", UI.SOFT, true)])
		add(h)
		var l := g.co.goals()
		var more := g.co.extras()
		if l.is_empty() and more.is_empty(): say("You have done every goal. The rest is up to you.", UI.GREEN)
		for q in l: _goal(q)
		if not more.is_empty(): say("Only if you like:")
		for q in more: _goal(q)
		say("%d of %d goals done." % [g.co.goals_done.size(), Company.GOALS.size()])
	func _goal(q: Dictionary) -> void:
		var v := UI.col(3)
		v.add_child(UI.text(q.text, "bold", UI.INK, true))
		var m := UI.Meter.new("", 0, "gold", q.n)
		live(func() -> void: m.set_to(mini(g.co.progress(q), q.n), "%d/%d" % [mini(g.co.progress(q), q.n), q.n]))
		v.add_child(m)
		var w := UI.row(4)
		UI.put(w, [UI.icon("i_cash"), UI.text(UiText.money(q.cash), "text")])
		if q.has("hammers"): UI.put(w, [UI.gap(2), UI.icon("i_hammer"), UI.text(str(q.hammers), "text")])
		w.add_child(UI.spring())
		var b := UI.button("Collect", "green", func() -> void: if g.act({ a = "co", do = "goal", id = q.id }): rebuild())
		live(func() -> void: b.visible = g.co.progress(q) >= q.n)
		w.add_child(b)
		v.add_child(w)
		add(UI.inside("card", v, 7, 5, 7, 6))

class Crews extends Page:
	func _init() -> void:
		super()
		title = "Building crews"
	func make() -> void:
		var jobs := g.park.jobs()
		var n := jobs.size()
		lives.append(func() -> void: if g.park.jobs().size() != n: rebuild.call_deferred())
		say("Each crew builds one thing at a time. You have %s." % UiText.plural(g.co.crews, "crew"))
		for r: Variant in jobs: # rides, lakes and hills
			var v := UI.col(2)
			v.add_child(UI.text(r.title, "bold"))
			var m := UI.Meter.new("", 0, "gold", 1.0)
			v.add_child(m)
			var w := UI.row(3)
			var b := UI.button("", "gold", func() -> void: g.act({ a = "hurry", id = r.id }), "i_hammer", "text")
			live(func() -> void:
				m.set_to(r.progress(g.park.now()), UiText.time(r.left(g.park.now())))
				b.text = "Finish: %d" % g.park.hammers(r.left(g.park.now())))
			UI.put(w, [b, UI.button("", "paper", func() -> void: g.go_to(r.middle()), "i_eye")])
			v.add_child(w)
			add(UI.inside("card", v, 7, 5, 7, 6))
		if jobs.is_empty(): say("Everyone is having tea. Build something!")
		if g.co.free: return
		if g.co.crews >= 6:
			say("Six crews is all the canteen can feed.")
			return
		add(UI.wide(UI.button("Hire crew number %d: %s" % [g.co.crews + 1, UiText.money(g.co.crew_cost())], "green", _hire, "i_crew")))
	func _hire() -> void:
		if not g.act({ a = "co", do = "crew" }): return
		if g.sound: g.sound.play("hire")
		rebuild()

class Lab extends Page:
	func _init() -> void:
		super()
		title = "Idea Lab"
	func make() -> void:
		var busy := not g.co.lab.is_empty()
		var was := str(g.co.lab) + str(g.co.unlocked.size())
		lives.append(func() -> void: if str(g.co.lab) + str(g.co.unlocked.size()) != was: rebuild.call_deferred())
		if busy:
			var k := str(g.co.lab.key)
			var v := UI.col(3)
			v.add_child(UI.text("Inventing %s" % Catalog.title(k), "bold", UI.INK, true))
			var m := UI.Meter.new("", 0, "plum", 1.0)
			v.add_child(m)
			var b := UI.button("", "gold", func() -> void: g.act({ a = "co", do = "idea_hurry" }), "i_hammer", "text")
			live(func() -> void:
				var l: Dictionary = g.co.lab
				if l.is_empty(): return
				var left := maxf(0.0, float(l.done) - g.co.now())
				m.set_to(clampf(1.0 - left / maxf(1.0, float(l.done) - float(l.from)), 0, 1), UiText.time(left))
				b.text = "Finish now: %s" % UiText.plural(maxi(1, ceili(left / 600.0)), "hammer"))
			v.add_child(b)
			add(UI.inside("card_on", v, 8, 6, 8, 7))
		else: say("Pick what to invent next. It keeps going while you are away.")
		for line in Catalog.IDEAS:
			var d: Dictionary = Catalog.IDEAS[line]
			var q := g.co.idea(line)
			var got: int = d.list.filter(func(e: Array) -> bool: return g.co.known(e[0])).size()
			var h := UI.row(4)
			UI.put(h, [UI.text(d.name, "bold", UI.GOLD), UI.spring(), UI.text("%d of %d" % [got, d.list.size()], "text", UI.SOFT)])
			add(h)
			if q.is_empty():
				say("All done.")
				continue
			var k := str(q[0])
			var v := UI.col(1)
			v.add_child(UI.text(Catalog.title(k), "bold"))
			v.add_child(UI.text(Catalog.find(k).get("say", "New things for your gardens."), "text", UI.SOFT, true))
			v.add_child(Pages.cost_row(g, q[1], q[2]))
			var pic: String = k if not Catalog.THEMES.has(k) else { t_candy = "lolly", t_pirate = "mast", t_spooky = "pumpkin", t_jungle = "totem", t_space = "rocket" }.get(k, "lolly")
			add(Pages.card(pic, v, _invent.bind(line), 60, "card" if not busy else "card_off"))
	func _invent(line: String) -> void:
		if not g.act({ a = "co", do = "idea", line = line }): return
		if g.sound: g.sound.play("idea")
		rebuild()

class CompanyPage extends Page:
	func _init() -> void:
		super()
		title = "Company"
	func make() -> void:
		var c := g.co
		var h := UI.row(4)
		UI.put(h, [UI.text(c.title, "bold", UI.INK, true), UI.button("", "paper", func() -> void: g.hud.type_in("Name your company", c.title, func(t: String) -> void:
			g.act({ a = "co", do = "title", n = t })
			rebuild()), "i_pen")])
		add(h)
		var v := UI.col(3)
		UI.put(v, [UI.text(Company.RANKS[c.rank].name, "big" if room > 230 else "bold", UI.RED), UI.text(Company.RANKS[c.rank].say, "text", UI.SOFT, true)])
		add(UI.inside("card_on", v, 8, 6, 8, 7))
		if c.rank + 1 < Company.RANKS.size():
			var q: Dictionary = Company.RANKS[c.rank + 1]
			add(UI.head("Next: %s" % q.name))
			if q.has("guests"):
				_need("Guests at once", func() -> float: return maxi(g.park.best, g.park.crowd.count), q.guests)
				_need("Stars", func() -> float: return g.park.stars, q.stars, true)
			else:
				_need("Parks with %.1f stars" % q.each, func() -> float: return c.parks.keys().filter(func(k: String) -> bool: return c.stars_of(k) >= q.each).size(), q.parks)
				_need("Guests in all parks", func() -> float: return c.guests_all(), q.all)
			var w := UI.row(4)
			UI.put(w, [UI.text("Reward", "text", UI.SOFT), UI.icon("i_cash"), UI.text(UiText.money(q.cash), "text"), UI.icon("i_hammer"), UI.text(str(q.hammers), "text")])
			add(w)
		add(UI.head("Your parks"))
		for k in c.parks:
			var here: bool = k == c.here
			var w := UI.row(4)
			var u := UI.col(1)
			u.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var name_: String = c.parks[k].title
			UI.put(u, [UI.text(name_, "bold"), UI.text("%s, %s" % [Biome.ALL[k].name, UiText.plural(c.guests_of(k), "guest")], "text", UI.SOFT), UI.Stars.new(c.stars_of(k))])
			w.add_child(u)
			w.add_child(UI.text("You are here", "text", UI.GREEN) if here else UI.button("Go", "green", g.travel.bind(k)))
			add(UI.inside("card", w, 7, 5, 7, 6))
		if c.parks.size() < Company.SITES.size(): add(UI.head("Places for a new park"))
		for k in Company.SITES:
			if c.parks.has(k): continue
			var s: Dictionary = Company.SITES[k]
			var can: bool = c.rank >= s.rank or c.free
			var u := UI.col(1)
			UI.put(u, [UI.text(Biome.ALL[k].name, "bold", UI.INK if can else UI.SOFT), UI.text(s.say, "text", UI.SOFT, true)])
			u.add_child(Pages.cost_row(g, s.cost, 0.0) if can else UI.text("Opens at: %s" % Company.RANKS[s.rank].name, "text", UI.GOLD))
			var b := Pages.card("", u, _site.bind(k), 52, "card" if can else "card_off")
			var pic := View_.new(k)
			b.get_child(0).add_child(pic)
			b.get_child(0).move_child(pic, 0)
			add(b)
		if c.rank < 5 and not c.free: return
		add(UI.head("Franchise partners"))
		say("Others pay to put your name over their gate.")
		for q in c.partners:
			var p: Array = Company.PARTNERS[q[0]]
			var l := UI.text("", "text", UI.GREEN)
			add(UI.pair(p[0], l))
			live(func() -> void: l.text = "opens in %s" % UiText.time(q[1] - c.now()) if q[1] > c.now() else "+%s a minute" % UiText.money(p[3]))
		if c.partners.size() < Company.PARTNERS.size():
			var p: Array = Company.PARTNERS[c.partners.size()]
			add(UI.wide(UI.button("Sign %s: %s" % [p[0], UiText.money(p[1])] if not c.free else "Sign %s" % p[0], "green", func() -> void: if g.act({ a = "co", do = "partner" }): rebuild(), "i_pen", "text")))
	func _need(t: String, f: Callable, n: float, parts := false) -> void:
		var m := UI.Meter.new("", 0, "gold", n)
		add(UI.text(t, "text", UI.SOFT))
		add(m)
		live(func() -> void: m.set_to(f.call(), ("%.1f/%.1f" if parts else "%d/%d") % [f.call(), n]))
	func _site(k: String) -> void:
		var s: Dictionary = Company.SITES[k]
		if g.co.rank < s.rank and not g.co.free:
			g.no("Become a %s first." % Company.RANKS[s.rank].name)
			return
		g.hud.type_in("Name the park at %s" % Biome.ALL[k].name, "%s Park" % Biome.ALL[k].name.split(" ")[0], func(t: String) -> void: g.travel(k, true, t))

## A small landscape in the colours of a place.
class View_ extends Control:
	var b := {}
	var _key := ""
	func _init(k: String) -> void:
		b = Biome.ALL[k]
		_key = k
		custom_minimum_size = Vector2(56, 44)
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		draw_rect(Rect2(0, 0, 56, 44), Color(b.sky))
		draw_rect(Rect2(0, 13, 56, 6), Color(b.haze))
		for i in 56: # woods far away
			var a := roundf(18 - absf(sin(i * 0.9)) * 3 - absf(sin(i * 0.37 + 1.0)) * 2)
			draw_rect(Rect2(i, a, 1, 20 - a), Color(b.lush).lerp(Color(b.haze), 0.35))
		var all: Array[Color] = Biome.ground_colors(_key)
		draw_rect(Rect2(0, 20, 56, 24), all[b.ground])
		var R := RandomNumberGenerator.new()
		R.seed = hash(_key)
		for q: Array in b.soils: # its other soils, as long patches
			for j in 3:
				var at := Vector2(R.randi_range(-6, 50), R.randi_range(21, 38))
				for r in 4: draw_rect(Rect2((at + Vector2(-absi(r * 2 - 3) + 3, r)).round(), Vector2(R.randi_range(9, 16), 1)), all[int(q[4])])
		for j in 9: # what grows there, the nearest ones last
			var y := 22 + j * 2
			var h := 5.0 + j * 0.55
			_tree(Vector2(R.randi_range(0, 7) * 7 + j % 3 * 2 + 2, y), h, b.trees[R.randi() % b.trees.size()])
		draw_rect(Rect2(0, 0, 56, 44), UI.INK, false, 1.0)
	func _tree(p: Vector2, h: float, sort: int) -> void:
		var green := Color(b.lush).darkened(0.28)
		match sort:
			Biome.PINE, Biome.SPRUCE, Biome.SNOWPINE:
				for i in int(h): draw_rect(Rect2(p.x - i / 3, p.y - h + i, 1 + i / 3 * 2, 1), Color("#eef3fb") if sort == Biome.SNOWPINE and i % 3 == 0 else green)
				draw_rect(Rect2(p.x, p.y, 1, 1), Color("#6b4a3c"))
			Biome.PALM:
				draw_rect(Rect2(p.x, p.y - h + 1, 1, h), Color("#a9805a"))
				draw_rect(Rect2(p.x - 2, p.y - h, 5, 1), green)
				draw_rect(Rect2(p.x - 3, p.y - h + 1, 2, 1), green)
				draw_rect(Rect2(p.x + 2, p.y - h + 1, 2, 1), green)
			Biome.CACTUS:
				draw_rect(Rect2(p.x, p.y - h * 0.8, 2, h * 0.8), Color("#4f8a56"))
				draw_rect(Rect2(p.x - 2, p.y - h * 0.5, 2, 1), Color("#4f8a56"))
				draw_rect(Rect2(p.x + 2, p.y - h * 0.6, 2, 1), Color("#4f8a56"))
			Biome.BOULDER: draw_rect(Rect2(p.x - 1, p.y - 1, 4, 2), Color(b.rock_c))
			Biome.DEAD:
				draw_rect(Rect2(p.x, p.y - h * 0.7, 1, h * 0.7), Color("#4f3f4a"))
				draw_rect(Rect2(p.x + 1, p.y - h * 0.6, 2, 1), Color("#4f3f4a"))
			Biome.SHRUB, Biome.FERN, Biome.REED: draw_rect(Rect2(p.x - 1, p.y - 2, 4, 2), green)
			_:
				var top := Color({ Biome.MAPLE: "#c8562f", Biome.BIRCH: "#9aa84a", Biome.JACARANDA: "#a06cc0" }.get(sort, "#" + green.to_html(false)))
				draw_rect(Rect2(p.x, p.y - h * 0.4, 1, h * 0.4), Color("#6b4a3c"))
				draw_rect(Rect2(p.x - 2, p.y - h + 1, 5, h * 0.5), top)
				draw_rect(Rect2(p.x - 1, p.y - h, 3, 1), top.lightened(0.15))

# ================================================================ the map
class MapPage extends Page:
	func _init() -> void:
		super()
		title = "Map"
	func make() -> void:
		var m := MapView.new(g, room)
		add(m)
		lives.append(m.queue_redraw)
		say("Tap the map to look there. Bright land is yours. All the rest can be yours too.")
		fact("Your land", func() -> String: return "%d of %d plots" % [g.park.plots(), Land.PN * Land.PN])
		add(UI.wide(UI.button("Buy land", "green", g.take_tool.bind(func() -> Tool: return LandTool.new("buy")), "i_cash")))
		add(UI.wide(UI.button("Go to the gate", "paper", func() -> void: g.home(), "i_flag", "text")))
class MapView extends Control:
	var g: Game
	var pic: ImageTexture
	var key := -1
	func _init(game: Game, wide: float) -> void:
		g = game
		var s := minf(wide - 4, 250)
		custom_minimum_size = Vector2(s, s)
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	func _make() -> void:
		var L := g.park.land
		var n := 128
		var im := Image.create(n, n, false, Image.FORMAT_RGB8)
		var cols := Biome.ground_colors(L.biome)
		var water := Color(str(Biome.ALL[L.biome].water))
		for y in n:
			for x in n:
				var i := (y * 4 + 2) * Land.N + x * 4 + 2
				var h := L.h[i]
				var c: Color = water.darkened(clampf((L.water[i] - h) * 0.04, 0, 0.4)) if L.water[i] > h else cols[L.kind[i]]
				if L.water[i] <= h and L.tree[i]: c = c.darkened(0.22)
				var up := h - L.h[mini(Land.N * Land.N - 1, i + 4)]
				c = c.lightened(clampf(up * 0.04, 0, 0.2)) if up > 0 else c.darkened(clampf(-up * 0.05, 0, 0.25))
				if L.own[(y / 4) * Land.PN + x / 4] != 1: c = c.lerp(Color("#5b5a78"), 0.52)
				im.set_pixel(x, y, c)
		for p: Vector3i in g.park.net.at: im.set_pixel(p.x / 4, p.y / 4, Color("#f4e3bd"))
		for r: Ride in g.park.rides.values():
			var c := r.cols[0] if not r.cols.is_empty() else Color.WHITE
			if r.sort == "track":
				for p: Vector3 in r.line.pos: im.set_pixel(clampi(int(p.x / 4), 0, n - 1), clampi(int(p.z / 4), 0, n - 1), c)
			else: im.fill_rect(Rect2i(r.x / 4, r.y / 4, maxi(1, r.w / 4), maxi(1, r.d / 4)), c)
		pic = ImageTexture.create_from_image(im)
	func _draw() -> void:
		var k := g.park.plots() * 1000 + g.park.rides.size() * 50 + g.park.net.size()
		if k != key:
			key = k
			_make()
		draw_texture_rect(pic, Rect2(Vector2.ZERO, size), false)
		var s := size.x / Land.N
		var w := g.view.win
		var c := []
		for q in [Vector2(0, 0), Vector2(w.x, 0), w, Vector2(0, w.y)]:
			var p := g.world.plane_at(q, g.view.focus.y)
			c.append(Vector2(p.x, p.z) * s)
		for i in 4: draw_line(c[i], c[(i + 1) % 4], Color("#fff6e2"), 1.0)
		for f in g.others.friends: # the other players
			if f.at == Vector3.INF or f.away: continue
			var p := (Vector2(f.at.x, f.at.z) * s).clamp(Vector2(3, 3), size - Vector2(4, 4)).round()
			draw_rect(Rect2(p - Vector2(3, 3), Vector2(7, 7)), UI.INK)
			draw_rect(Rect2(p - Vector2(2, 2), Vector2(5, 5)), f.col)
			var t: Font = UI.fonts.bold
			var wide := t.get_string_size(f.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
			var at := Vector2(p.x + 6 if p.x + 8 + wide < size.x else p.x - 6 - wide, p.y + 4)
			for d: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]: draw_string(t, at + d, f.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, UI.INK)
			draw_string(t, at, f.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, UI.CREAM)
		draw_rect(Rect2(Vector2.ZERO, size), UI.INK, false, 1.0)
	func _gui_input(e: InputEvent) -> void:
		if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventMouseMotion and e.button_mask & 1):
			var p: Vector2 = e.position / size.x * Land.N
			g.view.focus = Vector3(clampf(p.x, 0, Land.N - 1), 0, clampf(p.y, 0, Land.N - 1))
			g.view.focus.y = g.park.land.ground(g.view.focus.x, g.view.focus.z)
			g.stop_drift()
			queue_redraw()
			accept_event()

# ================================================================ sharing
class Share extends Page:
	func _init() -> void:
		super()
		title = "Share your park"
	static func name_me(p: Page) -> void: # from any page that shows the name
		var g_ := p.g
		g_.hud.type_in("Your name", str(g_.set_.get("name", "")), func(t: String) -> void:
			g_.set_.name = t
			g_.keep_options()
			g_.net.rename()
			if is_instance_valid(p) and g_.hud.page == p: p.rebuild(), 16)
	func make() -> void:
		var n := g.net
		var was := n.key()
		lives.append(func() -> void: if n.key() != was: rebuild.call_deferred())
		if n.state == "busy":
			say("Talking to the server. It may need a minute to wake up.")
			return
		if n.code == "":
			var h := UI.row(6)
			UI.put(h, [UI.icon("tb_park"), UI.text("Put your park online and get a link. Whoever opens it carries on exactly where you left off: same rides, same money, same guests.", "text", UI.INK, true)])
			add(h)
			say("Open it at the same time and you build together, live.")
			if n.error != "": say(n.error, UI.RED)
			add(UI.wide(UI.button("Make a link", "green", n.share, "i_link", "bold")))
		else:
			add(UI.head("Your park is online"))
			var c := UI.mid(UI.text(n.code, "big", UI.RED))
			add(UI.inside("inset", c, 8, 6, 8, 6))
			var h := UI.row(3)
			UI.put(h, [UI.wide(UI.button("Send the link", "green", n.send_link.bind(false), "i_link")), UI.button("Copy", "paper", n.copy_link.bind(false), "", "text")])
			add(h)
			say("Anyone with this link can play and change this park. Only send it to people you trust.")
			if n.look != "":
				var w := UI.row(3)
				UI.put(w, [UI.text("Link for just looking", "text", UI.INK, true), UI.button("Copy", "paper", n.copy_link.bind(true), "", "text")])
				add(w)
			if n.error != "": say(n.error, UI.RED)
			var l := say("")
			live(func() -> void: l.text = n.status())
			if n.people.size() > 0:
				add(UI.head("Here now"))
				for p in n.people: add(UI.pair(str(p.name) + (" (you)" if p.me else ""), UI.text("away just now" if p.away else ("keeps the clock" if p.keeper else ""), "text", UI.SOFT)))
				if n.people.size() > 1: add(UI.wide(UI.button("What are they doing?", "gold", g.hud.open.bind(Friends.page, false), "i_eye")))
			add(UI.pair("Your name", UI.button(str(g.set_.get("name", "Guest")), "paper", Share.name_me.bind(self), "i_pen", "text")))
		add(UI.head("Without the internet"))
		var h := UI.row(3)
		UI.put(h, [UI.wide(UI.button("Save to a file", "paper", g.export_file, "i_save", "text")), UI.wide(UI.button("Open a file", "paper", g.import_file, "", "text"))])
		add(h)

# ================================================================ settings
class Menu extends Page:
	func _init() -> void:
		super()
		title = "Settings"
	func make() -> void:
		if g.playing:
			var h := UI.row(3)
			UI.put(h, [UI.wide(UI.button("Save now", "green", func() -> void:
				g.save()
				g.hud.toast("Saved.", "i_save"), "i_save", "text")), UI.wide(UI.button("Title screen", "paper", g.to_title, "", "text"))])
			add(h)
		if g.playing and g.co.free == false: say("Your park saves itself as you play.")
		_dial("Music", "music", 0.6)
		_dial("Sounds", "sfx", 0.8)
		add(UI.pair("Menu size", stepper(func() -> String: return ["Smaller", "Small", "Normal", "Large", "Larger"][clampi(int(g.set_.get("big", 0)) + 2, 0, 4)], _size.bind("big", -1), _size.bind("big", 1))))
		add(UI.pair("Pixel size", stepper(func() -> String: return ["Finer", "Fine", "Normal", "Chunky", "Chunkier"][clampi(int(g.set_.get("px", 0)) + 2, 0, 4)], _size.bind("px", -1), _size.bind("px", 1))))
		var seats := ["Automatic", "Simplest", "Simple", "Good", "Fine", "Finest"]
		add(UI.pair("Ride it picture", stepper(func() -> String: return seats[clampi(int(g.set_.get("real", -1)) + 1, 0, 5)], _seat.bind(-1), _seat.bind(1))))
		_switch("Nights", "nights", "It gets dark in the evening")
		_switch("Goals in the corner", "goals", "")
		_switch("Paths to new rides", "auto_path", "Laid by themselves")
		if g.can_full(): add(UI.wide(UI.button("Full screen", "paper", g.full_screen, "", "text")))
		add(UI.head("Controls"))
		if g.phone:
			for t in ["One finger moves the view. While you draw paths, land or scenery it draws instead.", "Two fingers move, pinch to zoom, twist to turn.", "Tap anything to see how it is doing."]: say(t)
		else:
			for q in [["Drag", "move the view"], ["Wheel", "zoom"], ["Q and E", "turn the view"], ["W A S D", "move the view"], ["R", "turn what you hold"], ["Right click, Esc", "put it away"], ["Space", "pause"], ["T", "say something to the others"], ["1 to 0", "the building buttons"]]: add(UI.pair(q[0], UI.text(q[1], "text")))
		say("Coaster World. Made with Godot.")
	func _dial(t: String, k: String, usual: float) -> void:
		add(UI.pair(t, stepper(func() -> String: return "%d%%" % roundi(float(g.set_.get(k, usual)) * 100), _turn.bind(k, -0.1, usual), _turn.bind(k, 0.1, usual))))
	func _turn(k: String, d: float, usual: float) -> void:
		g.set_[k] = clampf(snappedf(float(g.set_.get(k, usual)) + d, 0.1), 0.0, 1.0)
		g.keep_options()
	func _size(k: String, d: int) -> void:
		g.set_[k] = clampi(int(g.set_.get(k, 0)) + d, -2, 2)
		g.keep_options()
		g.fit.call_deferred()
	func _seat(d: int) -> void:
		g.set_.real = clampi(int(g.set_.get("real", -1)) + d, -1, Real.LEVELS.size() - 1)
		g.keep_options()
	func _switch(t: String, k: String, tip: String) -> void:
		var on: bool = g.set_.get(k, true)
		add(UI.pair(t, UI.button("On" if on else "Off", "green" if on else "paper", func() -> void:
			g.set_[k] = not on
			g.keep_options()
			rebuild(), "", "text")))
		if tip != "" and false: say(tip)

class_name Pages
extends RefCounted
## Every page of the menus about building and running a park. Company, sharing and settings are in office.gd.

const HUES := ["#e2574f", "#c23f45", "#f29b4a", "#f2bc52", "#ffeb9c", "#fff6e2", "#a5eedb", "#6cac4c", "#3b7f3a", "#3cb8b4", "#1f9aa3", "#3f86c9", "#3d3f6b", "#7a4a9c", "#d1568e", "#ffbfd2", "#b0573f", "#80563f", "#8d8a9c", "#3a3550"]

## A wide button with a picture on the left and anything on the right.
static func card(pic: String, inside: Control, cb: Callable, tall := 60, style := "card", pic_wide := 62) -> Button:
	var b := UI.button("", style, cb)
	b.custom_minimum_size.y = tall
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_contents = true
	var h := UI.row(4)
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 4
	h.offset_right = -6
	h.offset_top = 2
	h.offset_bottom = -3
	if pic != "":
		var i := UI.icon(pic, true)
		i.custom_minimum_size.x = pic_wide
		h.add_child(i)
	inside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inside.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(inside)
	b.add_child(h)
	return b
static func palette(now: Color, pick: Callable) -> Control:
	var f := UI.flow(3)
	f.alignment = FlowContainer.ALIGNMENT_CENTER
	for c in HUES: f.add_child(swatch(Color(c), now.is_equal_approx(Color(c)), pick.bind(Color(c)), 24, 22))
	return f
static func swatch(c: Color, on: bool, cb: Callable, w := 18, h := 18) -> Button:
	var b := UI.button(" ", "card_on" if on else "card", cb)
	b.custom_minimum_size = Vector2(w, h)
	var r := ColorRect.new()
	r.color = c
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	b.add_child(r)
	return b
static func cost_row(g: Game, cost: float, secs: float) -> HBoxContainer:
	var h := UI.row(3)
	var poor: bool = g.co.cash < cost and not g.co.free
	UI.put(h, [UI.icon("i_cash"), UI.text(UiText.money(cost) if not g.co.free else "Free", "bold", UI.RED if poor else UI.INK)])
	if secs > 0.0 and not g.co.free: UI.put(h, [UI.gap(3), UI.icon("i_clock"), UI.text(UiText.time(secs), "text")])
	return h

# ================================================================ things to build
## Rides, coasters, water rides or stalls, best to build first. Locked ones at the end lead to the Idea Lab.
class Shelf extends Page:
	var kind := "rides"
	func _init(k: String) -> void:
		super()
		kind = k
		title = { rides = "Rides", coasters = "Coasters", water = "Water rides", shops = "Stalls" }[k]
	func make() -> void:
		var keys := []
		if kind == "shops": keys = Catalog.SHOPS.keys()
		else:
			for k in Catalog.TRACKS:
				var t: String = Catalog.TRACKS[k].kind
				if t == { rides = "x", coasters = "coaster", water = "water" }[kind] or (kind == "rides" and t in ["gentle", "thrill"]): keys.append(k)
			var flat := []
			for k in Catalog.RIDES:
				var t: String = Catalog.RIDES[k].kind
				if (kind == "water" and t == "water") or (kind == "rides" and t != "water"): flat.append(k)
			keys = flat + keys if kind == "rides" else keys + flat
		var open_ := keys.filter(func(k: String) -> bool: return g.co.known(k))
		var shut := keys.filter(func(k: String) -> bool: return not g.co.known(k))
		if kind == "water": add(Earth.door(g, "lake"))
		if kind in ["coasters", "water"]: say("Pick a kind of track, then draw your own or start from a finished design.")
		for k in open_: add(_card(k))
		if not shut.is_empty(): add(UI.head("Not invented yet"))
		for k in shut: add(_locked(k))
	func _card(k: String) -> Button:
		var d := Catalog.find(k)
		var v := UI.col(1)
		v.add_child(UI.text(d.name, "bold"))
		if Catalog.TRACKS.has(k):
			var l := UI.text(d.say, "text", UI.SOFT, true)
			v.add_child(l)
			var h := UI.row(3)
			UI.put(h, [UI.icon("i_cash"), UI.text("from " + UiText.money(float(d.base) + float(d.piece) * 14) if not g.co.free else "Free", "text")])
			v.add_child(h)
			return Pages.card(k, v, func() -> void: g.hud.open(func() -> Page: return TrackKind.new(k), false), 60)
		v.add_child(Pages.cost_row(g, d.cost, d.time))
		if Catalog.RIDES.has(k):
			for q in [["Fun", "buzz", "green"], ["Thrill", "thrill", "coral"], ["Queasy", "queasy", "plum"]]:
				var m := UI.Meter.new(q[0], d[q[1]], q[2])
				m.lead = 36
				v.add_child(m)
			v.get_child(1).add_child(UI.spring())
			v.get_child(1).add_child(UI.text("%dx%d" % [d.w, d.d], "text", UI.SOFT))
			return Pages.card(k, v, g.take_tool.bind(func() -> Tool: return PlaceTool.new(k)), 66)
		v.add_child(UI.text(d.say, "text", UI.SOFT, true))
		return Pages.card(k, v, g.take_tool.bind(func() -> Tool: return PlaceTool.new(k)), 60)
	func _locked(k: String) -> Button:
		var d := Catalog.find(k)
		var v := UI.col(1)
		var h := UI.row(3)
		UI.put(h, [UI.icon("i_lock"), UI.text(d.name, "bold", UI.SOFT)])
		v.add_child(h)
		v.add_child(UI.text(d.say, "text", UI.SOFT, true))
		var b := Pages.card(k, v, func() -> void: g.hud.open(func() -> Page: return Office.Lab.new(), false), 56, "card_off")
		b.modulate = Color(1, 1, 1, 0.8)
		return b

## One kind of track: draw your own, or pick a design.
class TrackKind extends Page:
	var key := ""
	func _init(k: String) -> void:
		super()
		key = k
		title = Catalog.TRACKS[k].name
	func make() -> void:
		var d: Dictionary = Catalog.TRACKS[key]
		var h := UI.row(6)
		UI.put(h, [UI.icon(key, true), UI.text(d.say, "text", UI.SOFT, true)])
		add(h)
		var f := UI.flow(3)
		var tags := ["up to %d m high" % (int(d.high) * 2)]
		if not g.co.free: tags.push_front("%s a piece" % UiText.money(d.piece))
		if d.loops: tags.append("loops")
		if int(d.steep) > 0: tags.append(["", "steep", "very steep", "straight down"][int(d.steep)])
		if d.has("under"): tags.append("hangs under the rail")
		if d.has("boost"): tags.append("launches")
		for t in tags: f.add_child(UI.inside("chip_light", UI.text(t, "text"), 5, 2, 5, 2))
		add(f)
		var begun: Dictionary = g.drafts.get(key, {})
		var fresh := g.take_tool.bind(func() -> Tool: return TrackTool.new(key))
		if begun.is_empty(): add(UI.wide(UI.button("Design your own", "green", fresh, "i_pen", "big" if room > 230 else "bold")))
		else:
			add(UI.wide(UI.button("Go on with your track", "green", g.draw_on.bind(key), "i_pen", "big" if room > 230 else "bold")))
			add(UI.wide(UI.button("Start a new one", "paper", func() -> void: g.hud.sure("Start a new track?", "Your track with %d pieces is not built yet. It is gone as soon as you lay the first piece of a new one." % int(begun.n), "Start new", fresh), "", "text")))
		var mine := g.co.prints.filter(func(p: Dictionary) -> bool: return p.key == key)
		if not mine.is_empty(): add(UI.head("Your blueprints"))
		for p in mine: add(_design(p, true))
		add(UI.head("Finished designs"))
		for p in Designs.of(key): add(_design(p, false))
	func _design(p: Dictionary, own: bool) -> Control:
		var words := Track.words(p.list)
		var d: Dictionary = Catalog.TRACKS[key]
		var ln := Track.line(Track.Head.new(1, 1, 2, 1), words)
		var r := Physics.run(d, words, ln)
		var v := UI.col(1)
		v.add_child(UI.text(p.name, "bold"))
		v.add_child(Pages.cost_row(g, Track.cost(d, words), Track.time(d, words)))
		var m := UI.Meter.new("Fun", r.buzz, "green", 10.0, "%.1f" % r.buzz)
		m.lead = 34
		var t := UI.Meter.new("Thrill", r.thrill, "coral", 10.0, "%.1f" % r.thrill)
		t.lead = 34
		UI.put(v, [m, t])
		var b := Pages.card("", v, g.take_tool.bind(func() -> Tool: return PlaceTool.new(key, p)), 50)
		var plan := Plan.new(ln, words)
		b.get_child(0).add_child(plan)
		b.get_child(0).move_child(plan, 0)
		if not own: return b
		var h := UI.row(2)
		var w := UI.col(2)
		var change := g.take_tool.bind(func() -> Tool: return TrackTool.new(key, p))
		var begun: Dictionary = g.drafts.get(key, {})
		w.add_child(UI.button("", "paper", change if begun.is_empty() else func() -> void: g.hud.sure("Change %s?" % p.name, "You also have a track with %d pieces that is not built yet. It is gone as soon as you change this one." % int(begun.n), "Change this", change), "i_pen"))
		w.add_child(UI.button("", "paper", func() -> void: g.hud.sure("Throw away %s?" % p.name, "The blueprint will be gone.", "Throw away", func() -> void:
			g.act({ a = "co", do = "unprint", i = g.co.prints.find(p) })
			rebuild()), "i_bin"))
		return UI.put(h, [b, w])

## A little drawing of a track from above, brighter where it is high.
class Plan extends Control:
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	func _init(ln: Dictionary, _words: PackedStringArray) -> void:
		custom_minimum_size = Vector2(54, 44)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lo := Vector2.INF
		var hi := -Vector2.INF
		var top := 0.5
		for p: Vector3 in ln.pos:
			var q := Vector2(p.x - p.z, (p.x + p.z) * 0.5 - p.y * 0.8)
			lo = lo.min(q)
			hi = hi.max(q)
			top = maxf(top, p.y)
		var s := minf(48.0 / maxf(1.0, hi.x - lo.x), 38.0 / maxf(1.0, hi.y - lo.y))
		var off := (Vector2(54, 44) - (hi - lo) * s) * 0.5
		var i := 0
		for p: Vector3 in ln.pos:
			i += 1
			if i % 3 and i != ln.pos.size(): continue
			pts.append(((Vector2(p.x - p.z, (p.x + p.z) * 0.5 - p.y * 0.8) - lo) * s + off).round())
			cols.append(Color("#3d3f6b").lerp(Color("#e2574f"), clampf(p.y / top, 0, 1)))
	func _draw() -> void:
		draw_style_box(UI.box("inset", 0, 0, 0, 0), Rect2(Vector2.ZERO, size))
		if pts.size() > 1:
			for i in range(1, pts.size()): draw_line(pts[i - 1], pts[i], cols[i], 2.0)

class Scenery extends Page:
	static var last_set := "plants"
	func _init() -> void:
		super()
		title = "Scenery"
	func make() -> void:
		var f := UI.flow(2)
		for s in Catalog.SETS:
			f.add_child(UI.button(Catalog.SETS[s], "gold" if s == last_set else "paper", func() -> void:
				last_set = s
				rebuild(), "", "text"))
		add(f)
		var need := ""
		var grid := GridContainer.new()
		grid.columns = maxi(3, int(room / 58.0))
		for q in ["h_separation", "v_separation"]: grid.add_theme_constant_override(q, 3)
		for k in Catalog.SCENERY:
			var d: Dictionary = Catalog.SCENERY[k]
			if d.set != last_set: continue
			if d.has("need") and not g.co.known(d.need): need = d.need
			var on: bool = g.tool is DecorTool and g.tool.key == k
			var b := UI.button("", "card_on" if on else "card", _take.bind(k, need != ""))
			b.custom_minimum_size = Vector2(floorf((room - 3 * (grid.columns - 1)) / grid.columns), 62)
			b.tooltip_text = d.name
			var v := UI.col(0)
			v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 3)
			var i := UI.icon(k, true)
			i.custom_minimum_size.y = 42
			UI.put(v, [i, UI.mid(UI.text(UiText.money(d.cost) if not g.co.free else "Free", "text", UI.SOFT))])
			b.add_child(v)
			if need != "": b.modulate = Color(1, 1, 1, 0.55)
			grid.add_child(b)
		add(grid)
		if need != "": add(UI.wide(UI.button("Invent this in the Idea Lab", "plum", func() -> void: g.hud.open(func() -> Page: return Office.Lab.new(), false), "i_idea")))
	func _take(k: String, locked: bool) -> void:
		if locked:
			g.no("Invent this theme first.")
			return
		if g.tool is DecorTool:
			g.tool.take(k)
			g.hud.tool_bar()
			if g.hud.tall_: g.hud.close()
			else: rebuild()
		else: g.take_tool(func() -> Tool: return DecorTool.new(k), not g.hud.tall_)

# ================================================================ one ride or stall
class RideInfo extends Page:
	var r: Ride
	var tab := 0
	func _init(ride: Ride) -> void:
		super()
		r = ride
		title = r.title
	func make() -> void:
		if not g.park.rides.has(r.id):
			say("It is gone.")
			return
		if r.job != "":
			_job()
			return
		var key_ := "%s %s %d" % [str(r.broken), r.job, r.level]
		lives.append(func() -> void: if "%s %s %d" % [str(r.broken), r.job, r.level] != key_: rebuild.call_deferred())
		var h := UI.row(6)
		var v := UI.col(2)
		v.add_child(live_text(UI.text("", "bold"), _state))
		var stars := UI.row(1)
		for i in 5: stars.add_child(UI.icon("i_star" if i < r.level else "i_empty"))
		if r.sort != "shop": v.add_child(stars)
		var b := UI.row(2)
		UI.put(b, [UI.button("", "paper", func() -> void: g.hud.type_in("New name", r.title, func(t: String) -> void:
			g.act({ a = "name", id = r.id, n = t })
			title = r.title
			if not is_inside_tree(): rebuild()
			g.hud.retitle()), "i_pen"), UI.button("", "paper", func() -> void: g.go_to(r.middle()), "i_eye")])
		if r.sort != "shop": b.add_child(UI.button("Ride it", "blue", func() -> void: g.ride_along(g.world.rides.get(r.id)), "t_seat", "text"))
		v.add_child(b)
		UI.put(h, [UI.icon(r.key, true), v])
		add(h)
		if r.broken:
			var w := UI.row(4)
			UI.put(w, [UI.icon("i_wrench"), UI.text("Broken down. A mechanic will fix it, or call the van.", "text", UI.RED, true)])
			add(w)
			add(UI.wide(UI.button("Call the repair van: %s" % UiText.money(g.park.van(r)), "coral", func() -> void: if g.act({ a = "van", id = r.id }): rebuild())))
		if r.built and not _reached():
			var w := UI.row(4)
			UI.put(w, [UI.icon("i_warn"), UI.text("No path reaches the way in." if g.park.line_of(r).is_empty() else "Its queue line does not reach a path.", "text", UI.RED, true)])
			add(w)
			add(UI.wide(UI.button("Connect it for me", "gold", func() -> void:
				var no := g.link_paths(r)
				if no != "": g.no(no)
				rebuild(), "t_pathy")))
		tabs(["Main", "Numbers", "Colours"] if r.sort != "shop" else ["Main", "Numbers", "Colours"], tab, func(i: int) -> void:
			tab = i
			rebuild())
		match tab:
			0: _main()
			1: _numbers()
			2: _colours()
	func _reached() -> bool: # can anybody walk to it?
		var net := g.park.net
		var i := net.find(r.door.x, r.door.y, r.door.z, 1)
		return i >= 0 and (net.queue[i] == 0 or net.joined(i))
	func _state() -> String:
		if r.job != "": return "Being built"
		if r.broken: return "Broken down"
		if not r.open: return "Closed"
		return "Open, %d waiting" % r.queue.size() if r.sort != "shop" else "Open"
	func _job() -> void: # the crew is here
		lives.append(func() -> void: if r.job == "": rebuild.call_deferred())
		var h := UI.row(6)
		UI.put(h, [UI.icon(r.key, true), UI.text("Your crew is building it." if r.job == "new" else "Your crew is making it better.", "text", UI.SOFT, true)])
		add(h)
		var m := UI.Meter.new("", 0.0, "gold", 1.0)
		add(m)
		var b := UI.wide(UI.button("", "gold", func() -> void: if g.act({ a = "hurry", id = r.id }): g.sound.play("hammer") if g.sound else null, "i_hammer"))
		live(func() -> void:
			var left := r.left(g.park.now())
			m.set_to(r.progress(g.park.now()), UiText.time(left))
			b.text = "Finish now: %s" % UiText.plural(g.park.hammers(left), "hammer"))
		add(b)
		say("You have %s. Goals pay out more." % UiText.plural(g.co.hammers, "golden hammer"))
		if r.job == "new": add(UI.wide(UI.button("Stop building", "paper", ClearTool.remove.bind(g, r), "i_bin", "text")))
	func _main() -> void:
		var on := UI.button("Open" if r.open else "Closed", "green" if r.open else "coral", func() -> void:
			g.act({ a = "open", id = r.id, v = not r.open })
			rebuild())
		add(UI.pair("Doors", on))
		var fair := r.fair() * 0.9
		var step := 1.0 if r.price >= 1.0 else 0.5
		add(UI.pair("Ticket" if r.sort != "shop" else "Price", stepper(func() -> String: return UiText.price(r.price), func() -> void: g.act({ a = "price", id = r.id, v = r.price - (1.0 if r.price > 1.0 else 0.5) }), func() -> void: g.act({ a = "price", id = r.id, v = r.price + step }))))
		var l := say("")
		live(func() -> void:
			var top := fair * (clampf(1.0 - g.park.fee / 110.0, 0.25, 1.0) if r.sort != "shop" else 1.0)
			var t := "Guests find about %s fair." % UiText.price(roundf(top)) if r.price <= top * 1.08 else "Guests think this is dear. About %s is fair." % UiText.price(roundf(top))
			if l.text != t: l.text = t
			l.add_theme_color_override("font_color", UI.SOFT if r.price <= top * 1.08 else UI.RED))
		if r.sort == "shop":
			fact("Sold today", func() -> String: return str(r.today))
			fact("Earned in all", func() -> String: return UiText.money(r.earned))
			_upgrade()
			_away()
			return
		for q in [["Fun", r.fun(), "green"], ["Thrill", r.thrill, "coral"], ["Queasy", r.queasy, "plum"]]: add(UI.Meter.new(q[0], q[1], q[2], 10.0, "%.1f" % q[1]))
		fact("Queue", func() -> String: return "%d of %d, %s wait" % [r.queue.size(), r.cap, UiText.time(r.wait())])
		_line()
		if r.sort == "track":
			var most := g.park.max_trains(r)
			if most > 1: add(UI.pair("Trains", stepper(func() -> String: return "%d of %d" % [r.trains, most], func() -> void: g.act({ a = "trains", id = r.id, v = r.trains - 1 }), func() -> void: g.act({ a = "trains", id = r.id, v = r.trains + 1 }))))
		_upgrade()
		_away()
	func _upgrade() -> void:
		if r.level >= 5:
			say("Level 5. It does not get better than this.", UI.GREEN)
			return
		var b := UI.wide(UI.button("Upgrade to level %d: %s, %s" % [r.level + 1, UiText.money(r.up_cost()), UiText.time(r.up_time())] if not g.co.free else "Upgrade to level %d" % (r.level + 1), "teal", func() -> void: if g.act({ a = "upgrade", id = r.id }): rebuild(), "i_up", "text"))
		add(b)
	func _line() -> void: # the queue line, and what would be better
		if not _reached(): return
		var l := g.park.line_of(r)
		var good := Approach.crowd(r)
		if l.is_empty():
			var tight := Approach.plan(g.park, r).tight
			say("No queue line: the way in lies right on a path." if tight else "No queue line yet. Guests stand about at the door.")
			var b := UI.button("Step back and make one" if tight and r.sort == "ride" else "Make a queue line", "teal", func() -> void:
				var no := g.give_line(r)
				if no != "": g.no(no)
				elif g.sound: g.sound.play("path")
				rebuild(), "t_pathy")
			add(UI.wide(b))
			return
		say("Too short: a full load is %d." % r.seats() if r.cap < mini(r.seats(), good) * 0.8 else ("Longer than it needs to be. Many will not like the wait." if r.cap > good * 1.8 + 6 else "The right length for this ride."))
		add(UI.wide(UI.button("Change the queue line", "paper", g.take_tool.bind(func() -> Tool: return QueueTool.new(r)), "t_pathy", "text")))
	func _away() -> void:
		var h := UI.row(3)
		if r.sort != "track": h.add_child(UI.wide(UI.button("Move it", "paper", g.take_tool.bind(func() -> Tool: return PlaceTool.new(r.key, {}, r)), "", "text")))
		h.add_child(UI.wide(UI.button("Remove", "paper", ClearTool.remove.bind(g, r), "i_bin", "text")))
		add(h)
	func _numbers() -> void:
		fact("Guests today", func() -> String: return str(r.today))
		fact("Guests ever", func() -> String: return str(r.riders))
		fact("Money taken", func() -> String: return UiText.money(r.earned))
		fact("Running cost", func() -> String: return UiText.money(r.keep()) + " a minute")
		fact("Spent on it", func() -> String: return UiText.money(r.spent))
		if r.sort == "shop": return
		add(UI.pair("Guests like it", UI.Stars.new(r.likes)))
		add(UI.Meter.new("Wear", r.worn * 10.0, "coral"))
		if r.sort != "track": return
		add(UI.head("Test results"))
		var t: Dictionary = r.result
		for q in [["Top speed", "%d km/h" % roundi(t.kmh)], ["Average", "%d km/h" % roundi(t.avg)], ["Length", "%d m" % roundi(t.metres)], ["Ride time", UiText.time(t.time)], ["Drops", str(t.drops)], ["Biggest drop", "%d m" % roundi(t.fall)], ["Upside-downs", str(t.inv)], ["Floating", "%.1f s" % t.air], ["Most g", "%.1f" % t.gmax], ["Least g", "%.1f" % t.gmin], ["Sideways g", "%.1f" % t.lat]]: add(UI.pair(q[0], UI.text(q[1], "text")))
		if t.warn != "": say(t.warn, UI.RED)
		add(UI.wide(UI.button("Keep as a blueprint", "paper", func() -> void:
			g.act({ a = "co", do = "print", p = { name = r.title, key = r.key, list = " ".join(r.list), flip = r.flip, cols = r.cols.map(func(c: Color) -> String: return c.to_html(false)), buzz = r.buzz, thrill = r.thrill, queasy = r.queasy, cost = r.value() } })
			g.hud.toast("Saved to your blueprints.", "i_save"), "i_save", "text")))
	func _colours() -> void:
		for i in r.cols.size():
			var h := UI.flow(2)
			for c in HUES: h.add_child(Pages.swatch(Color(c), r.cols[i].is_equal_approx(Color(c)), _paint.bind(i, Color(c)), 19, 17))
			add(UI.text(["Main colour", "Second colour", "Third colour", "Fourth colour"][mini(i, 3)], "text", UI.SOFT))
			add(h)
	func _paint(i: int, c: Color) -> void:
		var l := r.cols.map(func(q: Color) -> String: return q.to_html(false))
		l[i] = c.to_html(false)
		g.act({ a = "paint", id = r.id, c = l })
		rebuild()

# ================================================================ guests
class GuestInfo extends Page:
	var p: Guest
	var follow := false
	func _init(who: Guest) -> void:
		super()
		p = who
		title = who.name
	func make() -> void:
		var h := UI.row(8)
		var v := UI.col(2)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(live_text(UI.text("", "bold", UI.INK, true), _doing))
		if p.kind == "": v.add_child(live_text(UI.text("", "text", UI.SOFT), func() -> String: return "%s left, spent %s" % [UiText.money(p.cash), UiText.money(p.spent)]))
		else: v.add_child(UI.text(Catalog.STAFF[p.kind].say, "text", UI.SOFT, true))
		UI.put(h, [UI.Face.new(p.look), v])
		add(h)
		var b := UI.row(3)
		UI.put(b, [UI.button("Follow", "gold" if follow else "paper", func() -> void:
			follow = not follow
			g.following = p if follow else null
			rebuild(), "i_eye", "text")])
		if p.kind != "": b.add_child(UI.button("Let go", "paper", _fire, "", "text"))
		add(b)
		if p.kind == "sweeper":
			fact("Looks after", func() -> String: return "%d m of path" % g.park.crowd.brooms.metres(p))
			say("The coloured paths are theirs. When it is clean there, they help next door.")
			live(show_pieces.bind(p))
		if p.kind != "": return
		add(UI.head("Thinking"))
		var box := UI.col(2)
		add(box)
		var said := [""]
		live(func() -> void:
			var l := p.mind.slice(-4)
			if str(l) == said[0]: return
			said[0] = str(l)
			for c in box.get_children(): c.queue_free()
			for i in range(l.size() - 1, -1, -1):
				var q: Array = l[i]
				box.add_child(UI.inside("chip_light", UI.text(Thoughts.line(q), "text", [UI.RED, UI.GOLD, UI.INK, UI.INK, UI.GREEN][Thoughts.face(q)], true), 6, 3, 6, 3)))
		add(UI.head("Feeling"))
		for q in [["Happy", "joy", "green"], ["Energy", "energy", "teal"], ["Food", "hunger", "gold"], ["Drink", "thirst", "blue"], ["Toilet", "loo", "plum"], ["Queasy", "sick", "coral"]]:
			var m := UI.Meter.new(q[0], 0, q[2], 100.0)
			live(func() -> void: m.set_to(p.get(q[1])))
			add(m)
		fact("Rides so far", func() -> String: return str(p.rode))
		say("Likes %s rides." % ("very wild" if p.brave > 7.5 else ("wild" if p.brave > 5.5 else ("lively" if p.brave > 3.5 else "gentle"))))
	func _fire() -> void:
		for s in g.park.staff:
			if s.g != p: continue
			g.hud.sure("Let %s go?" % s.name, "They will hand back the uniform.", "Let go", func() -> void:
				if g.act({ a = "fire", id = s.id }): g.hud.close())
			return
	func _doing() -> String:
		if p.mode == Guest.RIDE: return "On %s" % (p.ride.title if p.ride else "a ride")
		if p.kind == "sweeper": return "Sweeper. %s." % g.park.crowd.brooms.doing(p)
		if p.kind != "": return Catalog.STAFF[p.kind].name
		if p.mode == Guest.LINE: return "Waiting for %s" % (p.ride.title if p.ride else "a ride")
		return "Heading for %s" % p.ride.title if p.ride else "Looking around"
	func gone() -> void:
		g.following = null
		hide_pieces()

class Folk extends Page:
	func _init() -> void:
		super()
		title = "Guests"
	func make() -> void:
		fact("In the park now", func() -> String: return str(g.park.crowd.count), UI.INK)
		fact("Most at once", func() -> String: return str(maxi(g.park.best, g.park.crowd.count)))
		fact("Visitors ever", func() -> String: return UiText.money(g.park.visitors).trim_prefix("$"))
		var m := UI.Meter.new("Mood", 0, "green", 100.0)
		live(func() -> void: m.set_to(g.park.crowd.mood()))
		add(m)
		add(UI.head("What they are saying"))
		var l := []
		for k in g.park.crowd.said: l.append([g.park.crowd.said[k], k])
		l.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		if l.is_empty(): say("Nobody has said a word yet.")
		for q in l.slice(0, 14):
			var s: PackedStringArray = str(q[1]).split("|")
			var w := [s[0], s[1] if s.size() > 1 else "", 0]
			var h := UI.row(4)
			UI.put(h, [UI.text(str(maxi(1, roundi(q[0]))), "bold", [UI.RED, UI.GOLD, UI.SOFT, UI.GREEN, UI.GREEN][Thoughts.face(w)]), UI.text(Thoughts.line(w), "text", UI.INK, true)])
			(h.get_child(0) as Label).custom_minimum_size.x = 20
			add(h)

# ================================================================ the park as a whole
class ParkInfo extends Page:
	static var tab := 0
	func _init() -> void:
		super()
		title = "Park"
	func make() -> void:
		hide_pieces()
		tabs(["Park", "Staff", "Adverts", "Company"], tab, func(i: int) -> void:
			if i == 3:
				g.hud.open(func() -> Page: return Office.CompanyPage.new(), false)
				return
			tab = i
			rebuild())
		match tab:
			0: _park()
			1: _staff()
			2: _ads()
	func _park() -> void:
		var h := UI.row(4)
		UI.put(h, [UI.text(g.park.title, "bold", UI.INK, true), UI.button("", "paper", func() -> void: g.hud.type_in("Name your park", g.park.title, func(t: String) -> void:
			g.act({ a = "name", n = t })
			rebuild()), "i_pen")])
		add(h)
		var s := UI.Stars.new(g.park.stars)
		live(func() -> void: s.set_to(g.park.stars))
		add(UI.pair("Rating", s))
		fact("Day", func() -> String: return str(g.park.day()))
		fact("Guests", func() -> String: return str(g.park.crowd.count))
		fact("Park value", func() -> String: return UiText.money(g.park.value()))
		add(UI.pair("Gate ticket", stepper(func() -> String: return UiText.price(g.park.fee), func() -> void: g.act({ a = "fee", v = g.park.fee - 1.0 }), func() -> void: g.act({ a = "fee", v = g.park.fee + 1.0 }))))
		say("Free entry brings more people. A dear gate means they will pay less for each ride.")
		_bare()
		_hilly()
		add(UI.head("What makes your rating"))
		for q in _why(): add(UI.Meter.new(q[0], q[1], "green" if q[1] > 0.6 else ("gold" if q[1] > 0.3 else "coral"), 1.0))
		say(_tip(), UI.INK)
	func _bare() -> void: # rides without a queue line
		var l := g.park.rides.values().filter(func(r: Ride) -> bool: return r.sort != "shop" and r.built and r.job == "" and g.park.line_of(r).is_empty())
		if l.is_empty(): return
		var v := UI.col(3)
		v.add_child(UI.text("%s no queue line. Guests stand about at the door and go away again when it is full." % ("%d rides have" % l.size() if l.size() > 1 else "%s has" % (l[0] as Ride).title), "text", UI.INK, true))
		var about := 0.0
		for r: Ride in l: about += Approach.pieces(Approach.crowd(r)) * float(Catalog.QUEUE.cost)
		v.add_child(UI.wide(UI.button("Make queue lines", "teal", func() -> void:
			g.hud.sure("Make queue lines?", "Rides that stand right on a path step back a little. %s" % ("It is free." if g.co.free else "It costs about %s." % UiText.money(about)), "Make them", func() -> void:
				var made := 0
				var left := ""
				for r: Ride in l:
					if not g.park.rides.has(r.id): continue
					var no := g.give_line(r)
					if no == "": made += 1
					else: left = no if l.size() == 1 else r.title
				if made > 0 and g.sound: g.sound.play("path")
				g.hud.toast(("%s made." % UiText.plural(made, "queue line") if made > 0 else "") + ("" if left == "" else (" " + left if l.size() == 1 else " No room at %s." % left)), "t_pathy")
				if is_inside_tree(): rebuild()), "t_pathy")))
		add(UI.inside("card", v, 6, 5, 6, 6))
	func _hilly() -> void: # a park from before there was flat land
		if g.park.land.recipe == Land.FLAT_LAND or g.co.visit: return
		var v := UI.col(3)
		v.add_child(UI.text("Hills and rivers in the way? Your crews can make all of this land flat and dry, for free. Everything you built stays, and so does a copy of the park as it is now.", "text", UI.INK, true))
		v.add_child(UI.wide(UI.button("Make it flat", "teal", g.flatten, "t_level")))
		add(UI.inside("card", v, 6, 5, 6, 6))
	func _why() -> Array:
		var p := g.park
		var kinds := {}
		var top := 0.0
		var shops := 0
		for r: Ride in p.rides.values():
			if not r.built or not r.open: continue
			if r.sort == "shop": shops += 1
			else:
				kinds[r.key] = 1
				top = maxf(top, r.fun())
		return [["Happy", clampf((p.crowd.mood() - 35.0) / 50.0, 0, 1)], ["Variety", clampf(kinds.size() / 14.0, 0, 1)], ["Best ride", clampf(top / 9.0, 0, 1)], ["Tidy", clampf(1.0 - p.crowd.mess() * 5.0, 0, 1)], ["Stalls", clampf(shops / 8.0, 0, 1)], ["Scenery", clampf(p.crowd.charm() / 90.0, 0, 1)]]
	func _tip() -> String:
		var l := _why()
		var low: Array = l[0]
		for q in l: if q[1] < low[1]: low = q
		return { "Happy": "Tip: read what guests are saying, and fix what they moan about.", "Variety": "Tip: build kinds of rides you do not have yet.", "Best ride": "Tip: a big coaster would put you on the map.", "Tidy": "Tip: hire sweepers and put bins near food.", "Stalls": "Tip: hungry guests go home. Open more stalls.", "Scenery": "Tip: trees and flowers beside paths make guests happy." }[low[0]]
	static var pieces := false # who sweeps where, in colours
	func gone() -> void: hide_pieces()
	func _staff() -> void:
		if pieces and not g.park.crowd.brooms.who.is_empty(): live(show_pieces)
		for k in Catalog.STAFF:
			var d: Dictionary = Catalog.STAFF[k]
			var n := g.park.staff.filter(func(s: Dictionary) -> bool: return s.kind == k).size()
			var v := UI.col(1)
			var h := UI.row(4)
			UI.put(h, [UI.text("%s" % d.name, "bold"), UI.spring(), UI.text(str(n), "bold", UI.GOLD)])
			v.add_child(h)
			v.add_child(UI.text(d.say, "text", UI.SOFT, true))
			if not g.co.free: v.add_child(UI.text("%s to hire, %s a minute" % [UiText.money(d.hire), UiText.money(d.wage)], "text", UI.SOFT))
			if k == "sweeper" and n > 0:
				v.add_child(live_text(UI.text("", "text", UI.SOFT, true), g.park.crowd.brooms.advice))
				v.add_child(UI.button("Hide who sweeps where" if pieces else "Show who sweeps where", "gold" if pieces else "paper", func() -> void:
					pieces = not pieces
					rebuild(), "i_eye", "text"))
			var w := UI.row(6)
			v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var look := Guest.dress(RandomNumberGenerator.new(), k)
			UI.put(w, [UI.Face.new(look, 0, 4), v, UI.button("Hire", "green", _hire.bind(k))])
			add(UI.inside("card", w, 6, 4, 6, 5))
		if g.park.staff.is_empty(): return
		add(UI.head("On your team"))
		var f := UI.flow(2)
		for s in g.park.staff: f.add_child(UI.button("%s" % s.name, "paper", func() -> void: g.hud.open(func() -> Page: return GuestInfo.new(s.g), false), "", "text"))
		add(f)
	func _hire(k: String) -> void:
		if not g.act({ a = "hire", k = k }): return
		if g.sound: g.sound.play("hire")
		rebuild()
	func _ads() -> void:
		say("Adverts bring more guests to the gate for a few park days.")
		for k in Park.ADS:
			var d: Dictionary = Park.ADS[k]
			var on := maxf(0.0, float(g.park.ads.get(k, 0.0)) - g.park.clock)
			var h := UI.row(4)
			var v := UI.col(1)
			v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			UI.put(v, [UI.text(d.name, "bold"), UI.text("%d%% more guests for %d days" % [roundi(d.pull * 100), int(d.days)], "text", UI.SOFT)])
			h.add_child(v)
			if on > 0.0: h.add_child(UI.text("%.1f days left" % (on / Park.DAY), "text", UI.GREEN))
			else: h.add_child(UI.button(UiText.money(d.cost) if not g.co.free else "Free", "green", func() -> void: if g.act({ a = "ad", k = k }): rebuild(), "i_cash", "text"))
			add(UI.inside("card", h, 7, 5, 6, 6))

class Money extends Page:
	func _init() -> void:
		super()
		title = "Money"
	func make() -> void:
		fact("In the bank", func() -> String: return UiText.money(g.co.cash))
		var l := UI.text("", "text")
		add(UI.pair("Every minute", l))
		live(func() -> void:
			l.text = "%s%s" % ["+" if g.park.flow >= 0 else "", UiText.money(g.park.flow)]
			l.add_theme_color_override("font_color", UI.GREEN if g.park.flow >= 0 else UI.RED))
		var c := UI.Chart.new(50)
		add(c)
		var days := g.park.books
		var took := []
		var gave := []
		for b in days:
			took.append(b.gate + b.rides + b.stalls + b.other)
			gave.append(b.wages + b.running + b.ads)
		if took.size() == 1:
			took.append(took[0])
			gave.append(gave[0])
		c.show_lines([[UI.GREEN, took], [UI.RED, gave]])
		say("Green: taken each day. Red: wages, running costs and adverts.")
		add(UI.head("Today and yesterday"))
		var now: Dictionary = days[-1]
		var was: Dictionary = days[-2] if days.size() > 1 else {}
		for q in [["Gate tickets", "gate", 1], ["Rides", "rides", 1], ["Stalls", "stalls", 1], ["Other", "other", 1], ["Wages", "wages", -1], ["Running costs", "running", -1], ["Adverts", "ads", -1], ["Building", "build", -1], ["Land", "land", -1]]:
			var h := UI.row(4)
			var a := UI.text("", "text", UI.GREEN if q[2] > 0 else UI.RED)
			var b := UI.text(UiText.money(was.get(q[1], 0.0) * q[2]) if not was.is_empty() else "-", "text", UI.SOFT)
			for w in [a, b]:
				w.custom_minimum_size.x = 50
				w.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			UI.put(h, [UI.text(q[0], "text", UI.SOFT), UI.spring(), a, b])
			add(h)
			live(func() -> void: a.text = UiText.money(now[q[1]] * q[2]))
		add(UI.head("The bank"))
		if g.co.free:
			say("In the playground everything is free.")
			return
		fact("You owe", func() -> String: return "%s of %s" % [UiText.money(g.co.loan), UiText.money(g.co.limit())])
		var h := UI.row(4)
		UI.put(h, [UI.wide(UI.button("Borrow $5,000", "paper", func() -> void: g.act({ a = "co", do = "loan", v = 5000 }), "", "text")), UI.wide(UI.button("Pay back $5,000", "paper", func() -> void: g.act({ a = "co", do = "loan", v = -5000 }), "", "text"))])
		add(h)
		fact("Interest", func() -> String: return UiText.money(g.co.loan * 0.0024) + " a minute")

class_name Others
extends Node
## The other people in a shared park: what each of them is doing just now, and what we tell them about ourselves. None of this belongs to the park:
## it goes through no command, is never saved, and a game that hears nothing of it plays on all the same. The words on the line are in ONLINE.md.

const SHIRTS := [1, 8, 7, 5, 4, 2, 12, 0] # what whoever has this place in the park wears. Their hand, their name and their plans have the same colour
const EVERY := 0.12           # seconds between two looks at what we are doing
const OLD := 12.0             # who has shown nothing for so long has a page from before there was all this
const TALK := 30              # the last words that are kept, as on the server
const DEEDS := 24
const PHRASES := ["Nice one!", "Come over here", "Shall we ride?", "Wait for me", "What next?", "Thank you!"]
const PAGES := { Shelf = "choosing what to build", TrackKind = "choosing a track", Scenery = "choosing scenery", RideInfo = "looking after %s", GuestInfo = "watching a guest", Folk = "looking at the guests", ParkInfo = "looking after the park",
	Money = "counting the money", Goals = "looking at the goals", Crews = "talking to the crews", Lab = "in the Idea Lab", CompanyPage = "in the office", MapPage = "reading the map", Share = "at the link", Menu = "in the settings",
	Shapes = "choosing a shape", Info = "looking at a lake", Together = "seeing who is here" }

class Friend:
	extends RefCounted
	var id := 0
	var name := ""
	var col := Color.WHITE
	var seeing := false       # only looks round
	var away := false         # their page is in the background
	var heard := false        # they have shown something
	var known := 0.0          # so long we have known them
	var does: Array = []      # what they are doing, as it came
	var look := 0
	var at := Vector3.INF     # where their hand is. It glides
	var to := Vector3.INF     # and where it goes
	var seat: Array = []      # [ride, which seat] while they sit in one
	var holds := {}           # what they hold, as it came
	var track := ""           # and the pieces of it, when it is a track
	var plan: PlanView = null
	var says := ""
	var says_left := 0.0
	var sign := ""            # a wave, a heart
	var sign_age := 99.0

var g: Game
var friends: Array[Friend] = []
var watching: Friend = null   # our view goes where they go
var talk: Array = []          # [{ f, w = who, s = what }], the newest last
var deeds: Array = []         # [{ f, w, t = what they did, p = where, n = how often }], the newest last
var pins: Array = []          # places that somebody shows: { p, w, col, left }
var invite := {}              # somebody would like to ride with us: { f, r, left }
var pinning := false          # the next tap shows the others a place
var news := 0                 # one more whenever a page about them is out of date
var root := Node3D.new()      # their plans
var _told := {}               # what they know of us
var _in := 0.0
var _seat_in := 0.0
var _hailed := 0
var _said_ride := false
var _shown := 0               # when something of what they did was last written on the screen

func setup(game: Game) -> Others:
	g = game
	g.world.add_child(root)
	return self

static func colour(id: int) -> Color: return Guest.SHIRTS[SHIRTS[posmod(id, SHIRTS.size())]]
## Everybody wears the colour of their place here, whatever they wear elsewhere.
static func dress(look: int, id: int) -> int: return (look & 0x5FFFF & ~(31 << 6)) | (SHIRTS[posmod(id, SHIRTS.size())] << 6)
## What we look like ourselves.
func mine() -> int:
	var l := int(g.set_.get("me", 0b0_0_000_000_0001_011_001))
	return dress(l, g.net._me) if g.net.state != "off" and g.net._me >= 0 else l
func change_look() -> void:
	g.set_.me = Guest.dress(RandomNumberGenerator.new()) & 0x5FFFF
	g.keep_options()
func friend(id: int) -> Friend:
	for f in friends: if f.id == id: return f
	return null
func some() -> bool: return not friends.is_empty()

# ================================================================ who is here
func who(people: Array) -> void:
	for f in friends.duplicate():
		if not people.any(func(p: Dictionary) -> bool: return p.id == f.id and not p.me): _gone(f)
	for p in people:
		if p.me: continue
		var f := friend(p.id)
		if f == null:
			f = Friend.new()
			f.id = p.id
			f.col = colour(p.id)
			f.look = dress(int(p.id) * 9173 + 1201, p.id)
			f.plan = PlanView.new().setup(g.world, f.col)
			root.add_child(f.plan)
			friends.append(f)
			_told = {} # they are new here and know nothing of us
		f.name = p.name
		f.seeing = p.look
		f.away = p.away
	news += 1
func _gone(f: Friend) -> void:
	friends.erase(f)
	f.plan.queue_free()
	if watching == f: watching = null
	if invite.get("f") == f: invite = {}
	pins = pins.filter(func(q: Dictionary) -> bool: return q.f != f.id)
	news += 1
func clear() -> void:
	for f in friends.duplicate(): _gone(f)
	talk = []
	deeds = []
	pins = []
	invite = {}
	pinning = false
	again()
	_seats()
## The others have to be told everything once more: the line is a new one.
func again() -> void:
	_told = {}
	_in = 0.0
## Another park: nothing that anybody held or showed is here.
func moved() -> void:
	watching = null
	pinning = false
	pins = []
	invite = {}
	_last_hand = Vector3.INF
	for f in friends:
		f.at = Vector3.INF
		f.to = Vector3.INF
		f.plan.show_({})

# ================================================================ what we tell
func tell(dt: float) -> void:
	_in -= dt
	if _in > 0.0 or friends.is_empty(): return
	_in = EVERY
	var now := doing()
	var d := {}
	for k: String in now: if not _told.has(k) or _told[k] != now[k]: d[k] = now[k]
	for k: String in _told: if not now.has(k): d[k] = null
	if d.is_empty(): return
	_told = now
	g.net._say({ t = "here", d = d })
## a: what we do, p: where our hand is, in tenths of a tile, t: what we hold, w: the pieces of a track, s: where we sit, l: what we look like. Whole numbers are short on the line.
func doing() -> Dictionary:
	var o := { a = _activity(), l = mine() }
	if g.riding and is_instance_valid(g._seat): o.s = [g._seat.r.id, g.view.real.no if g.view.real else 0]
	elif g.tool:
		var t := g.tool.held()
		if t.has("w"): # the pieces of a track are long, and stay the same while it is carried about
			o.w = t.w
			t.erase("w")
		if not t.is_empty() and JSON.stringify(t).length() < 4500: o.t = t
	var p := _hand()
	if p != Vector3.INF: o.p = [roundi(p.x * 10.0), roundi(p.y * 10.0), roundi(p.z * 10.0)]
	return o
func _activity() -> Array:
	if g.riding: return ["ride", g._seat.r.id if is_instance_valid(g._seat) else 0]
	if g.tool: return ["tool"] + g.tool.work()
	if g.hud.page:
		var at := page_name(g.hud.page)
		return ["page", at, (g.hud.page as Pages.RideInfo).r.id] if g.hud.page is Pages.RideInfo else ["page", at]
	return ["look"]
static func page_name(p: Page) -> String:
	for s: GDScript in [Pages, Office, Earth, Friends]:
		var all := s.get_script_constant_map()
		for k: String in all: if all[k] is Script and all[k] == p.get_script(): return k
	return ""
func _hand() -> Vector3:
	if g.riding: return Vector3.INF
	var p := g.tool.where() if g.tool else Vector3.INF
	if p != Vector3.INF: return p
	if g.hud.page is Pages.RideInfo: return (g.hud.page as Pages.RideInfo).r.middle()
	var spot := Vector2(-1, -1)
	if g.mouse:
		if g.pointed_at.x >= 0.0 and get_viewport().gui_get_hovered_control() == null: spot = g.pointed_at
		elif _last_hand != Vector3.INF: return _last_hand # over a button it stays where it was
	elif g._down or Time.get_ticks_msec() - g._since < 4000: spot = g._now
	p = g.world.ground_at(spot) if spot.x >= 0.0 else Vector3.INF
	if p == Vector3.INF: p = Vector3(g.view.focus.x, g.world._land_at(g.view.focus.x, g.view.focus.z), g.view.focus.z)
	_last_hand = p
	return p
var _last_hand := Vector3.INF

# ================================================================ what we hear. It comes from somebody else's computer: whatever makes no sense is left out
static func whole(v: Variant, lo: int, hi: int) -> int: return clampi(int(clampf(v, -1e9, 1e9)), lo, hi) if (v is float or v is int) and is_finite(v) else lo
static func numbers(v: Variant, most: int, lo := -99999, hi := 99999) -> PackedInt32Array:
	var o := PackedInt32Array()
	if v is Array: for q in (v as Array).slice(0, most): o.append(whole(q, lo, hi))
	return o
static func part(a: Array, i: int) -> String: return str(a[i]).left(24) if i < a.size() else ""
static func spot_of(v: Variant) -> Vector3: # a place in the park, in tenths of a tile
	var l := numbers(v, 3, -500, Land.N * 10 + 500)
	return Vector3(l[0], l[1], l[2]) * 0.1 if l.size() == 3 else Vector3.INF
func heard(id: int, d: Variant) -> void:
	var f := friend(id)
	if f == null or not d is Dictionary: return
	f.heard = true
	if d.has("a"):
		var was := part(f.does, 0)
		f.does = d.a if d.a is Array else []
		if part(f.does, 0) == "ride" and was != "ride" and not _said_ride and not g.riding:
			_said_ride = true
			g.hud.toast("%s is taking a ride. Tap their name at the top to ride along." % f.name, "t_seat", "chip_light", 5.0)
	if d.has("l"): f.look = dress(whole(d.l, 0, 0x7FFFFFFF), id)
	if d.has("p"):
		f.to = spot_of(d.p)
		if f.at == Vector3.INF or f.to == Vector3.INF or f.at.distance_to(f.to) > 60.0: f.at = f.to
	if d.has("s"):
		var was: int = f.seat[0] if not f.seat.is_empty() else -1
		f.seat = Array(numbers(d.s, 2, 0))
		if f.seat.size() < 2: f.seat = []
		elif f.seat[0] != was and g.riding and is_instance_valid(g._seat) and g._seat.r.id == f.seat[0]:
			g.hud.friends.tell(f, "sits down with you", "ride")
			_sound("hi")
		_seat_in = 0.0
		news += 1
	if d.has("t"): f.holds = (d.t as Dictionary).duplicate() if d.t is Dictionary else {}
	if d.has("w"): f.track = str(d.w) if d.w is String else ""
	if d.has("t") or d.has("w"):
		if not f.holds.is_empty(): f.holds.w = f.track
		f.plan.show_(f.holds)
	g.hud.friends.fresh = true
func hailed(m: Dictionary) -> void:
	var f := friend(whole(m.get("f"), -1, 99))
	if f == null: return
	match str(m.get("k", "")):
		"wave", "heart", "wow":
			f.sign = str(m.k)
			f.sign_age = 0.0
			_sound("hi")
			if not g.hud.friends.in_sight(f): g.hud.friends.tell(f, { wave = "waves to you", heart = "sends a heart", wow = "is amazed" }[f.sign], f.sign)
		"look":
			var p := _place(m.get("p"))
			if p == Vector3.INF: return
			pins = pins.filter(func(q: Dictionary) -> bool: return q.f != f.id)
			pins.append({ f = f.id, p = p, w = f.name, col = f.col, left = 14.0 })
			_sound("bell")
			g.hud.friends.tell(f, "wants to show you something", "look")
		"ride":
			var r: Ride = g.park.rides.get(whole(m.get("r"), 0, 0x7FFFFFFF))
			if r == null or not r.built or (g.riding and is_instance_valid(g._seat) and g._seat.r == r): return
			invite = { f = f, r = r.id, left = 20.0 }
			_sound("hi")
			if g.riding: g.hud.friends.tell(f, "would like to ride %s with you" % r.title, "ride")
		"say": said(m)
	news += 1
static func _place(v: Variant) -> Vector3: # sent as it is, with fractions
	if not v is Array or v.size() != 3: return Vector3.INF
	for q in v: if not (q is float or q is int) or not is_finite(q): return Vector3.INF
	return Vector3(clampf(v[0], 0, Land.N), clampf(v[1], -50, 200), clampf(v[2], 0, Land.N))
func _sound(n: String) -> void: if g.sound: g.sound.play(n)
## Somebody has said something. Our own words come back from the server as well, so that everybody has them in the same order.
func said(m: Dictionary) -> void:
	var id := whole(m.get("f"), -1, 99)
	var f := friend(id)
	var t := UiText.clean(str(m.get("s", "")), 80)
	if t == "": return
	talk.append({ f = id, w = UiText.clean(str(m.get("w", "")), 16), s = t })
	if talk.size() > TALK: talk.pop_front()
	news += 1
	if f == null: return
	f.says = t
	f.says_left = clampf(3.5 + t.length() * 0.08, 4.0, 10.0)
	_sound("pop")
	if not g.hud.friends.in_sight(f): g.hud.friends.tell(f, t, "say")
## What was said before we came.
func talked(l: Variant) -> void:
	if not l is Array: return
	talk = []
	for m in (l as Array).slice(-TALK): if m is Dictionary: talk.append({ f = whole(m.get("f"), -1, 99), w = UiText.clean(str(m.get("w", "")), 16), s = UiText.clean(str(m.get("s", "")), 80) })
	news += 1

# ================================================================ a wave, a heart, a few words
func hail(k: String, more := {}) -> void:
	if friends.is_empty() or g.net.state != "on":
		g.no("Nobody else is here just now.")
		return
	if g.net.seeing and not k in ["wave", "heart", "wow"]:
		g.no("You are only looking round.")
		return
	if Time.get_ticks_msec() - _hailed < 350: return
	_hailed = Time.get_ticks_msec()
	var m := { t = "hi", k = k }
	m.merge(more)
	g.net._say(m)
	if k == "say": return
	_sound("hi" if k != "look" else "bell")
	g.hud.friends.ours(k)
func say(t: String) -> void:
	t = UiText.clean(t, 80)
	if t != "": hail("say", { s = t })
func write() -> void: g.hud.type_in("Say something", "", say, 80)
## Shows everybody a place: the one that is tapped next, or the one where our tool is.
func point() -> void:
	if g.tool:
		var p := g.tool.where()
		show_place(p if p != Vector3.INF else g.view.focus)
		return
	pinning = not pinning
	if pinning: g.hud.toast("Tap the place you want to show.", "i_pin")
func show_place(p: Vector3) -> void:
	pinning = false
	hail("look", { p = [snappedf(p.x, 0.1), snappedf(p.y, 0.1), snappedf(p.z, 0.1)] })
	pins = pins.filter(func(q: Dictionary) -> bool: return q.f != g.net._me)
	pins.append({ f = g.net._me, p = p, w = "", col = colour(g.net._me), left = 6.0 })
## Asks the others to come along on the ride that we sit in, or on this one.
func call_to(r: Ride) -> void:
	hail("ride", { r = r.id })

# ================================================================ going there
func go(f: Friend) -> void:
	if f.at == Vector3.INF: return
	g.view.zoom = maxi(g.view.zoom, 3)
	g.go_to(f.at)
func watch(f: Friend) -> void:
	var on := watching != f
	if on:
		g.following = null
		go(f)
		g.hud.toast("Your view stays with %s until you move it." % f.name, "i_eye")
	watching = f if on else null
	news += 1
## Where the view has to go to keep them in sight, or INF while they are.
func lead() -> Vector3:
	if watching == null or watching.at == Vector3.INF: return Vector3.INF
	var w := g.view.win
	return Vector3.INF if Rect2(w * 0.32, w * Vector2(0.36, 0.3)).has_point(g.view.to_screen(watching.at)) else watching.at
## The ride they sit in, when we could sit down there too.
func ride_of(f: Friend) -> RideView:
	if f.seat.is_empty(): return null
	var v: RideView = g.world.rides.get(f.seat[0])
	return v if v and v.r.built and v.r.job == "" and v.r.sort != "shop" else null
func ride_with(v: RideView) -> void:
	invite = {}
	if v == null: return
	if g.riding: g.stop_riding()
	if g.tool: g.drop_tool()
	g.hud.close()
	g.ride_along(v)

# ================================================================ every frame
func frame(dt: float) -> void:
	if friends.is_empty():
		if not _full.is_empty(): _seats() # the last one has gone, and does not stay behind in a train
		return
	root.visible = not g.riding
	for f in friends:
		f.known += dt
		f.says_left -= dt
		f.sign_age += dt
		var v := ride_of(f)
		if v: f.at = v.friend_at(f.id)
		elif f.to != Vector3.INF: f.at = f.at.lerp(f.to, 1.0 - exp(-dt * 11.0)) if f.at.distance_to(f.to) > 0.02 else f.to
		if f.away: f.plan.visible = false
		else:
			f.plan.visible = true
			if not g.riding: f.plan.frame(dt)
	for q: Dictionary in pins: q.left -= dt
	pins = pins.filter(func(q: Dictionary) -> bool: return q.left > 0.0)
	if not invite.is_empty():
		if not g.riding: invite.left -= dt # whoever sits in a ride can still come afterwards
		if invite.left <= 0.0 or not g.park.rides.has(invite.r): invite = {}
	_seat_in -= dt
	if _seat_in <= 0.0: _seats()
## Puts those who ride along into the trains and gondolas that we see. Everybody's own game drives them, so nobody sits exactly where they sit in their own.
func _seats() -> void:
	_seat_in = 0.25
	if g.park == null: return
	var by := {}
	for f in friends: if ride_of(f) and not f.away: by.get_or_add(f.seat[0], []).append([f.id, f.seat[1], f.look])
	for id: int in _full: if not by.has(id) and g.world.rides.has(id): (g.world.rides[id] as RideView).take_along([])
	for id: int in by: (g.world.rides[id] as RideView).take_along(by[id])
	_full = by.keys()
var _full: Array = []

# ================================================================ in words
func words(f: Friend) -> String:
	if f.away: return "looking at something else"
	if not f.heard: return "has the page from before the update" if f.known > OLD else "coming in"
	var a := f.does
	var n := whole(a[2], 0, 0x7FFFFFFF) if a.size() > 2 else 0
	match part(a, 0):
		"ride": return "riding %s" % _title(whole(a[1], 0, 0x7FFFFFFF) if a.size() > 1 else 0)
		"page":
			var t: String = PAGES.get(part(a, 1), "looking something up")
			return t % _title(n) if "%s" in t else t
		"tool":
			var k := part(a, 2)
			match part(a, 1):
				"track": return "drawing a %s" % Catalog.title(k) if a.size() < 4 else "drawing %s, %s" % [Catalog.title(k), UiText.plural(whole(a[3], 0, 9999), "piece")]
				"place": return "finding a place for %s" % Catalog.title(k)
				"move": return "moving %s" % Catalog.title(k)
				"path": return "laying a path"
				"rub": return "taking up a path"
				"queue": return "drawing a queue line"
				"decor": return "placing %s" % str((Catalog.SCENERY.get(k, {}) as Dictionary).get("name", "scenery")).to_lower()
				"dig": return "drawing a lake" if k == "lake" else "drawing a hill"
				"land": return { buy = "looking for land", shape = "shaping the land", soil = "painting the ground", water = "filling a pond" }.get(k, "shaping the land")
				"clear": return "clearing up"
			return "building something"
	return "looking round" if not f.seeing else "visiting"
func _title(id: int) -> String:
	var r: Ride = g.park.rides.get(id)
	return r.title if r else "a ride"

# ---- what somebody has just done, for a line on the page and a word on the screen
## The name of what an action is about. It has to be asked before, because afterwards it may be gone.
func about(d: Dictionary) -> String:
	var id: Variant = d.get("id")
	if not (id is int or id is float): return ""
	if g.park.rides.has(int(id)): return g.park.rides[int(id)].title
	if g.park.digs.has(int(id)): return g.park.digs[int(id)].title
	return ""
func did(d: Dictionary, from: int, name_: String, what: String, p: Vector3) -> void:
	var t := deed(d, what)
	if t == "": return
	if str(d.a) in ["build", "move"]: _built[from] = Time.get_ticks_msec()
	elif str(d.a) in ["queue", "path", "open"] and Time.get_ticks_msec() - int(_built.get(from, -99999)) < 3000: return # its queue line and paths come with it
	var last: Dictionary = deeds[-1] if not deeds.is_empty() else {}
	if last.get("f") == from and last.get("t") == t:
		last.n += 1
		last.p = p
	else:
		deeds.append({ f = from, w = name_, t = t, p = p, n = 1 })
		if deeds.size() > DEEDS: deeds.pop_front()
	news += 1
	if str(d.a) in ["build", "scrap", "move", "dig", "land", "upgrade", "hire"] or (str(d.a) == "co" and str(d.get("do")) in ["idea", "crew"]):
		if last.get("t") == t and Time.get_ticks_msec() - _shown < 6000: return # five plots in a row
		_shown = Time.get_ticks_msec()
		g.hud.toast("%s %s." % [name_, t], "i_hammer")
var _built := {}              # who of them -> when they last built a ride
func deed(d: Dictionary, what: String) -> String:
	var k := str(d.get("k", ""))
	match str(d.a):
		"build": return ("is building %s" if not g.co.free else "has built %s") % str(d.get("n", Catalog.title(k)))
		"scrap": return "took %s away" % what if what != "" else ""
		"move": return "moved %s" % what if what != "" else ""
		"dig": return "is digging a lake" if k == "lake" else ("is heaping up a hill" if k == "hill" else "changed the shape of %s" % what)
		"land": return "bought land"
		"path": return "laid a path"
		"unpath": return "took up a path"
		"queue": return "changed a queue line"
		"extra", "decor": return "put up some scenery"
		"clear": return "cleared up"
		"shape", "soil", "water": return "changed the ground"
		"open": return "opened or closed %s" % what if what != "" else "opened or closed the gate"
		"price": return "changed the price of %s" % what if what != "" else ""
		"name": return "found a new name for %s" % what if what != "" else "found a new name for the park"
		"paint": return "painted %s" % what if what != "" else ""
		"trains": return "changed the trains of %s" % what if what != "" else ""
		"upgrade": return "is making %s better" % what if what != "" else ""
		"hurry": return "used a hammer on %s" % what if what != "" else "used a hammer"
		"fee": return "changed the entrance fee"
		"hire": return "hired a %s" % str((Catalog.STAFF.get(k, {}) as Dictionary).get("name", "helper")).to_lower()
		"fire": return "let somebody go"
		"ad": return "started a campaign"
		"co":
			match str(d.get("do")):
				"idea": return "is inventing %s" % Catalog.title(k)
				"crew": return "found another building crew"
				"title": return "found a new name for the company"
	return ""

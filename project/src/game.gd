class_name Game
extends Node
## The running game: joins the park, the picture, the menus, the tools, the sound and the network, and turns fingers, mouse and keys into actions.

var co := Company.new()
var park: Park:
	get: return co.park()
var view := View.new()
var world := WorldView.new()
var hud: Hud
var sound: Sound
var net: Net
var others := Others.new()        # who else is in the park, and what they are doing
var tool: Tool = null
var set_ := {}                    # the player's settings
var slot := ""                    # which saved park this is
var speed := 1
var mouse := true                 # the last thing that pointed was a mouse
var phone := false
var safe := Vector4.ZERO          # screen edges to stay away from: left, top, right, bottom
var playing := false              # false while the title is up
var riding := false               # sitting on a ride
var following: Guest = null
var opts := {}
var _shown: Park = null
var still := Still.new()           # the last picture, while the next one is made
var _rain := ColorRect.new()
var _rain_mat := ShaderMaterial.new()
var _second := 0.0
var _save_in := 30.0
var _refused := 0                # how often in a row the disk did not take the park
var drafts := {}                 # tracks that were begun and are not built yet, one of each kind. TrackTool.remember() fills it, and it is saved beside the park
var _dirty := false
var _win := Vector2i.ZERO
var _seat: RideView = null
var title_: TitleScreen = null
var last_path := 0

func setup(options: Dictionary) -> Game:
	opts = options
	return self
func _ready() -> void:
	UI.boot()
	set_ = Save.options()
	Save.pick_up_all()
	phone = _is_phone()
	mouse = not phone
	var back := CanvasLayer.new()
	back.layer = 0
	add_child(view)
	add_child(back)
	back.add_child(view.screen)
	back.add_child(still.setup(view))
	_rain_mat.shader = Paints.of("rain")
	_rain.material = _rain_mat
	_rain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rain.visible = false
	back.add_child(_rain)
	view.world.add_child(world)
	world.setup(view)
	add_child(others)
	others.setup(self)
	hud = Hud.new()
	add_child(hud)
	hud.setup(self)
	sound = Sound.new()
	add_child(sound)
	sound.setup(self)
	UI.on_click = func() -> void: sound.play("click")
	net = Net.new()
	add_child(net)
	net.setup(self)
	get_window().size_changed.connect(fit)
	get_window().focus_exited.connect(func() -> void: if playing: save())
	fit()
	view.zoom = 3
	hud.hide_all(true)
	net.boot()                       # a shared link in the address opens straight away
	if not net.opening: to_title()

func _is_phone() -> bool:
	if opts.has("phone"): return opts.phone == "1"
	if OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios"): return true
	if OS.has_feature("web"): return bool(JavaScriptBridge.eval("matchMedia('(pointer: coarse)').matches && !matchMedia('(pointer: fine)').matches", true))
	return false
func fit() -> void:
	var s := Vector2(get_window().size)
	if s.x < 8 or s.y < 8: return
	_win = get_window().size
	if OS.has_feature("web"):
		var q: Variant = JavaScriptBridge.eval("window.cwSafe ? window.cwSafe() : ''", true)
		var a := str(q).split_floats(",")
		safe = Vector4(a[0], a[1], a[2], a[3]) if a.size() == 4 else Vector4.ZERO
	var px := maxi(1, roundi(minf(s.x, s.y) / 430.0) + int(set_.get("px", 0)))
	if minf(s.x, s.y) / px < 150: px = maxi(1, int(minf(s.x, s.y) / 150))
	view.resize(s, px)
	_rain.size = s
	_rain_mat.set_shader_parameter("small", s / px)
	hud.fit(s)
	if title_: title_.fit()
func can_full() -> bool: return not OS.has_feature("web_ios")
func full_screen() -> void:
	var on := DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if on else DisplayServer.WINDOW_MODE_FULLSCREEN)
func keep_options() -> void: Save.keep_options(set_)

# ================================================================ starting and stopping
func to_title() -> void:
	if playing: save(true)
	if riding: stop_riding()
	net.leave()
	drop_tool(false)
	_let_go()
	hud.close()
	playing = false
	speed = 1
	hud.hide_all(true)
	if title_ == null:
		title_ = TitleScreen.new()
		hud.root.add_child(title_)
		title_.setup(self)
	title_.open()
	if not Save.both.is_empty() and not net.opening:
		hud.ask("Two versions of a park", UI.text("Another tab still had the game from before the update, and saved as well. Nothing is lost: look for %s under Your parks. Please close that tab, or load it again." % " and ".join(Save.both), "text", UI.INK, true), [["All right", "green"]])
		Save.both = PackedStringArray()
## A brand new company.
func begin(name_: String, free: bool, seed_no := 0) -> void:
	if seed_no == 0: seed_no = randi() % 90000 + 7
	await ground(seed_no, "meadow")
	co = Company.new()
	co.begin(name_, free, seed_no)
	slot = Save.fresh()
	drafts = {}
	_go()
	save()
	hint("welcome")
## Makes the ground of a park ahead of time, a little every frame, so that nothing stands still.
func ground(s: int, b: String, recipe := Land.FLAT_LAND) -> void:
	if Land.known(s, b, recipe): return
	var m := Land.Maker.new(s, b, recipe)
	while not m.step(12.0):
		hud.busy("Shaping the land...", m.part())
		await get_tree().process_frame
	hud.busy("")
func ground_of(o: Dictionary) -> void: # of a saved company
	var all: Variant = o.get("parks")
	if not all is Dictionary: return
	var q: Variant = all.get(str(o.get("here", "")))
	if q is Dictionary and q.get("land") is Dictionary: await ground(int(q.land.seed), str(q.land.biome), int(q.land.get("recipe", Land.HILLY)))
func ground_for(d: Dictionary) -> void: # of the park somebody is about to go to
	if d.get("do") == "flat":
		await ground(park.land.seed_no, park.land.biome)
		return
	var k := str(d.get("k", ""))
	if not Biome.ALL.has(k): return
	if d.get("do") == "site": await ground(int(d.get("seed", 77)), k, int(d.get("land", Land.HILLY)))
	elif co.parks.get(k) is Dictionary: await ground(int(co.parks[k].land.seed), str(co.parks[k].land.biome), int(co.parks[k].land.get("recipe", Land.HILLY)))
## The park behind the title.
func backdrop(o: Dictionary) -> void:
	await ground_of(o)
	if playing or title_ == null or net.opening: return
	co = Company.new()
	co.unpack(o)
	enter()
	view.zoom = 3
	view.focus += Vector3(-2, 0, -8)
	view.quarter = 0
## A company that was saved, here or on the server. (Whoever calls this has made the ground ready.)
func resume(o: Dictionary, id: String, look := false) -> void:
	co = Company.new()
	co.skew = net.skew if net.state == "on" else 0.0
	var r := co.unpack(o)
	co.visit = look
	slot = id
	var begun: Variant = Save.info(id).get("drafts")
	drafts = begun if begun is Dictionary else {}
	_go()
	if look: return
	welcome(r)
	_go_on()
## A track was being drawn when the park was left: offers it once, as soon as nothing else is on the screen.
func _go_on() -> void:
	var was := co
	for k: String in drafts:
		if not drafts[k].get("open", false) or str(drafts[k].here) != co.here or not Catalog.TRACKS.has(k): continue
		while hud.modal and co == was: await get_tree().process_frame
		if co != was or not playing or tool or hud.page: return
		drafts[k].open = false
		save_soon()
		hud.ask("Your track is still here", UI.mid(UI.text("You were drawing a %s. It has %d pieces so far." % [Catalog.TRACKS[k].name, int(drafts[k].n)], "text", UI.INK, true)), [["Later", "paper", kept.bind(k)], ["Go on", "green", draw_on.bind(k)]])
		return
	_ask_flat()
## Parks from before have hills and rivers. Asks once whether they shall go.
func _ask_flat(t := 2.0) -> void:
	var was := co
	while t > 0.0: # not in the middle of something
		if co != was or not playing or co.visit or park.land.recipe == Land.FLAT_LAND or co.here in (Save.info(slot).get("hills", []) as Array): return
		await get_tree().process_frame
		t = t - get_process_delta_time() if not hud.modal and hud.page == null and tool == null else 2.0
	hud.ask("Flat land for your park?", UI.text("New parks lie on flat land without rivers now. Your crews can do the same here, for free. Every ride, path, guest and dollar stays. This park as it is now stays too, as a copy on the first screen.", "text", UI.INK, true),
		[["Keep the hills", "paper", keep_hills], ["Make it flat", "green", flatten]], false)
func keep_hills() -> void:
	var l: Array = Save.info(slot).get("hills", [])
	Save.note(slot, { hills = l + [co.here] })
	hud.toast("The hills stay. You find the button on the Park page.", "i_flag")
## Takes the hills and rivers out of this park, and keeps a copy of it as it is.
func flatten() -> void:
	if co.visit or park.land.recipe == Land.FLAT_LAND: return
	if net.blocked() != "":
		no(net.blocked())
		return
	hud.close()
	drop_tool()
	var was := park
	var copy := Save.aside(co.pack(), "hills") if not opts.has("quiet") else "a copy"
	if copy == "":
		no("This device has no room for a copy of the park, so nothing was changed.")
		return
	await ground(park.land.seed_no, park.land.biome)
	hud.busy("Rolling out the lawn...", 0.9)
	for i in 3: await get_tree().process_frame
	if playing and park == was and act({ a = "co", do = "flat" }):
		_stay()
		save()
		if sound: sound.play("land")
		hud.toast("All flat and dry. The park with its hills is on the first screen, under %s." % copy, "t_level", "chip_light", 7.0)
	hud.busy("")
## The same park is another one now, with other ground: look at the same place.
func _stay() -> void:
	var f := view.focus
	enter()
	view.focus = Vector3(f.x, park.land.ground(f.x, f.z), f.z)
func kept(k: String) -> void: hud.toast("Your track is kept. Open %s to go on with it." % Catalog.TRACKS[k].name, "i_pen")
## Opens the designer with a track that was begun earlier.
func draw_on(k: String) -> void: if drafts.has(k): take_tool(func() -> Tool: return TrackTool.new(k, drafts[k]))
## Somebody else's copy of this same park is right: take it, and stay where we were looking.
func refresh(o: Dictionary) -> Dictionary:
	var f := view.focus
	var was := park.id
	co = Company.new()
	co.skew = net.skew
	var r := co.unpack(o)
	co.visit = net.seeing
	hud.close()
	var drawn: String = tool.key if tool is TrackTool and not co.visit else ""
	enter()
	if park.id == was:
		view.focus = f
		draw_on(drawn)
	return r
## Another player did something: say who, where it happened.
func told(d: Dictionary, who: String, from := -1, what := "") -> void:
	_dirty = true
	var p := _where(d)
	others.did(d, from, who, what, p)
	if d.a == "co":
		if str(d.get("do", "")) in ["go", "site"]: hud.toast("%s took you to %s." % [who, park.title], "i_flag")
		elif str(d.get("do", "")) == "flat": hud.toast("%s had the hills and rivers taken away." % who, "i_flag")
		return
	if p == Vector3.INF: return
	if Time.get_ticks_msec() - int(_waves.get(who, -9999)) > 1500 or d.a == "build": hud.floats.pop(p, who, others.colour(from).lightened(0.35) if from >= 0 else Color("#ffe08a"))
	_waves[who] = Time.get_ticks_msec()
	sound.at("put", p, -12.0)
## The place that an action is about, or INF.
func _where(d: Dictionary) -> Vector3:
	var p := Vector3.INF
	if d.a == "co": return p
	if d.has("id") and park.rides.has(int(d.id)): p = (park.rides[int(d.id)] as Ride).middle() + Vector3.UP * 2.0
	elif d.a == "dig" or (d.has("id") and park.digs.has(int(d.id))):
		var q: Dig = park.digs.get(int(d.get("id", d.get("i", 0))))
		if q == null: return p
		p = q.middle() + Vector3.UP * 1.5
	elif d.a == "land" and d.has("p"): p = Vector3((int(d.p) % Land.PN + 0.5) * Land.PLOT, 0.0, (int(d.p) / Land.PN + 0.5) * Land.PLOT)
	elif d.has("x") and d.has("y"): p = Vector3(float(d.x) + 0.5, 0.0, float(d.y) + 0.5)
	elif d.has("c") and d.c.size() > 1 and d.a == "path": p = Vector3(float(d.c[0]) + 0.5, 0.0, float(d.c[1]) + 0.5)
	elif d.has("s") and d.s is Array: p = Vector3(float(d.s[0]) * 0.5, 0.0, float(d.s[1]) * 0.5)
	if p != Vector3.INF and p.y == 0.0: p.y = park.land.ground(p.x, p.z) + 1.2
	return p
var _waves := {}
func _go() -> void:
	if title_:
		title_.shut()
		title_ = null
	net.error = "" # what went wrong on the way to another park is over
	net.missed = ""
	playing = true
	speed = 1
	_dirty = false
	_save_in = 20.0
	hud.hide_all(false)
	hud.toolbar()
	hud._goal_key = ""
	hud.shut_modal() # a question from the first screen
	enter()
	_tell()
func welcome(r: Dictionary) -> void:
	if r.away < 120.0 or (r.paid <= 0.0 and r.done.is_empty()): return
	var v := UI.col(4)
	v.add_child(UI.mid(UI.text("You were away for %s." % UiText.time(r.away), "text", UI.INK, true)))
	if r.paid > 0.0: v.add_child(UI.mid(UI.text("Your parks earned %s." % UiText.money(r.paid), "bold", UI.GREEN, true)))
	for t in r.done.slice(0, 5): v.add_child(UI.mid(UI.text("%s is finished!" % t, "text", UI.INK, true)))
	hud.ask("Welcome back", v, [["Lovely", "green"]])
## Shows the park the company is in now.
func enter() -> void:
	if riding: stop_riding()
	drop_tool()
	_let_go()
	following = null
	others.moved()
	if _shown and is_instance_valid(_shown):
		if _shown.news.is_connected(_news): _shown.news.disconnect(_news)
		if _shown.spent.is_connected(_spent): _shown.spent.disconnect(_spent)
	_shown = park
	world.attach(park)
	world.fx.splashed.connect(func(p: Vector3, power: float) -> void: sound.at("splash", p, -8.0 + minf(6.0, power * 2.0)))
	park.news.connect(_news)
	park.spent.connect(_spent)
	if not co.news.is_connected(_co_news):
		co.news.connect(_co_news)
		co.ranked.connect(_ranked)
		co.goal_done.connect(_goal_done)
	home(true)
func home(now := false) -> void:
	var e := park.land.gate
	var p := Vector3(e.x + 0.5, park.street * Land.STEP, e.y - (7.5 if view.win.x > view.win.y else 3.0)) # a tall phone sees less to the sides
	if now:
		view.focus = p
		_goal = Vector3.INF
		stop_drift()
	else: go_to(p)
func travel(k: String, fresh := false, name_ := "") -> void:
	hud.close()
	drop_tool()
	var m := { a = "co", do = "site", k = k, n = name_, seed = randi() % 90000 + 7, land = Land.FLAT_LAND } if fresh else { a = "co", do = "go", k = k }
	if not fresh or co.free or (co.cash >= Company.SITES[k].cost and co.rank >= Company.SITES[k].rank): await ground_for(m)
	if not playing or not act(m): return
	enter()
	sound.play("fanfare" if fresh else "open")
	hud.toast("Welcome to %s." % park.title, "i_flag")
	save()
	_ask_flat()
## Loads the page again, for a newer game.
func reload() -> void:
	save(true)
	JavaScriptBridge.eval("location.reload()", true)
## The park on this device. Leaving: there may be no time for another word.
func save(leaving := false) -> void:
	if slot == "" or not playing or opts.has("quiet"): return
	_save_in = 30.0
	_dirty = false
	if co.visit or not Save.mine(): return
	co.saved = co.now()
	if tool is TrackTool: tool.remember(true)
	var b := Save.to_bytes(co)
	var about := Save.about(co, net.about())
	about.drafts = drafts
	var was := Save.info(slot)
	about.turn = int(was.get("turn", 0)) + 1
	if was.has("first") or (was.has("saved") and not was.has("turn")): about.first = was.get("first", was.get("saved", 0)) # the save from before the numbers that this one goes on from, see Save.pick_up()
	if Save.put(slot, b, about): _refused = 0
	else:
		save_soon(3.0)
		_refused += 1
		if _refused == 3: no("The disk does not take this park. Is it full? The game keeps trying.")
	var did := net.deeds()
	if not did.is_empty(): Save.keep_deeds(slot, did)
	if leaving: Save.leave(slot, b, about, did)
	net.saved(b, leaving)
## Something has changed that nobody wants to lose.
func save_soon(secs := 6.0) -> void: _save_in = minf(_save_in, secs)

# ================================================================ changing the park
func act(m: Dictionary, quiet := false) -> bool:
	var why := act_why(m)
	if why != "" and not quiet: no(why)
	return why == ""
func act_why(m: Dictionary) -> String:
	if co.visit: return "You are only looking round. Ask for the other link to join in."
	if net.blocked() != "": return net.blocked()
	m.t = co.now()
	net.stamp(m)
	var why := park.act(m)
	if why == "":
		_dirty = true
		save_soon(1.5 if m.a in ["build", "scrap", "move", "upgrade", "hurry", "land", "co", "dig"] else 6.0)
		net.acted(m)
		if m.a == "path" and not m.get("q", false): last_path = int(m.get("s", 0))
	return why
func no(why: String) -> void:
	hud.toast(why, "i_warn", "chip_light", 2.8)
	sound.play("no")
func fresh_name(n: String) -> String: return park._fresh_name(UiText.clean(n, 22))
func park_size(k: String, rot: int) -> Vector2i:
	var d := Catalog.find(k)
	var w := int(d.get("w", 1))
	var e := int(d.get("d", 1))
	return Vector2i(w, e) if rot % 2 else Vector2i(e, w)
func link_paths(r: Ride, shown: Approach = null) -> String: return Planner.connect_ride(park, r, last_path, act_why, shown)
func fold_line(r: Ride) -> String: # the best queue line the game can think of, in place of what is there
	var a := Approach.plan(park, r)
	if a.tight: return "The way in lies right on a path. A step back, there would be room for a line."
	if a.why != "": return a.why
	var i := park.net.find(r.door.x, r.door.y, r.door.z, 1)
	if a.plain and i >= 0 and park.net.joined(i): return "There is no room for a queue line here."
	return a.lay(act_why, last_path)
## Gives a ride a queue line, and steps it back when its door lies right on a path. Answers "" or why not.
func give_line(r: Ride) -> String:
	if not Approach.plan(park, r).tight: return fold_line(r)
	if r.sort == "track": return "Its way in lies right on a path, and a track stays where it is. Lay the path a step farther off."
	var s := Approach.step_back(park, r)
	if s.is_empty(): return "Its way in lies right on a path, and there is no room to step back. Move it somewhere else."
	var no := act_why({ a = "move", id = r.id, x = s.x, y = s.y, r = s.r })
	return no if no != "" else fold_line(r)
func set_speed(n: int) -> void:
	speed = n
	net.pace(n)

func _news(t: String, kind: String, _where: Vector3) -> void:
	if not playing: return
	match kind:
		"built":
			hud.toast(t, "i_hammer")
			sound.play("fanfare")
		"good": hud.toast(t, "i_star")
		"bad", "broken":
			hud.toast(t, "i_wrench")
			sound.play("break")
		"rain": hud.toast(t, "i_rain")
		_: hud.toast(t)
func _co_news(t: String, _kind: String) -> void:
	hud.toast(t, "i_idea", "chip_light", 5.0)
	sound.play("idea")
func _spent(v: float, where: Vector3) -> void:
	if not playing or absf(v) < 0.5: return
	hud.floats.pop(where, ("+" if v > 0.0 else "") + UiText.money(v), Color("#a5e08a") if v > 0.0 else Color("#ff9d8a"))
func _goal_done(q: Dictionary) -> void:
	hud.toast("Goal done: %s. %s%s" % [q.text, UiText.money(q.cash), " and " + UiText.plural(q.hammers, "hammer") if q.has("hammers") else ""], "i_star")
	sound.play("cash")
	hud._goal_key = ""
	_dirty = true
func _ranked(n: int) -> void:
	if not playing: return
	var q: Dictionary = Company.RANKS[n]
	var v := UI.col(5)
	UI.put(v, [UI.mid(UI.text(q.name, "big", UI.RED, true)), UI.mid(UI.text(q.say, "text", UI.INK, true))])
	var h := UI.row(4)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	UI.put(h, [UI.icon("i_cash"), UI.text(UiText.money(q.cash), "bold"), UI.gap(4), UI.icon("i_hammer"), UI.text(str(q.hammers), "bold")])
	v.add_child(h)
	hud.ask("You are now a", v, [["Wonderful", "green"], ["See what is next", "paper", func() -> void: hud.open(func() -> Page: return Office.CompanyPage.new())]])
	sound.play("rank")
	var e := park.land.gate
	for i in 4: world.fx.party(Vector3(e.x + randf_range(-5, 5), park.street * Land.STEP + 2.5, e.y + randf_range(-6, 1)), 2.0)
	_dirty = true

const HINTS := {
	welcome = "Welcome! Start with a path, then build a ride beside it. The goals in the corner show you how.",
	path = "Press where the path should start, drag, and let go. It climbs hills by itself.",
	designer = "Now add pieces. Go up with the chain on, then drop. When you are ready to come home, press Finish it for me.",
	decor = "Tap for one, or drag to place many.",
	land = "Tap or drag to change the ground. Keep pressing to go on.",
	clear = "Tap a ride or a path to remove it. Drag to sweep away trees.",
	queue = "Hold the blue line where you like and draw where it should go. It only joins the path where you let go.",
	dig = "Put it anywhere. It goes round your rides, and a path across a lake becomes a bridge.",
	brush = "Draw the shape as you like it. Take away what is too much with the other brush.",
}
func hint(k: String) -> void:
	var l: Array = set_.get("hints", [])
	if k in l or not HINTS.has(k) or opts.has("quiet"): return
	l.append(k)
	set_.hints = l
	keep_options()
	hud.toast(HINTS[k], "i_idea", "chip_light", 7.0)
	if phone and k in ["path", "decor", "land", "brush"]: hud.toast("One finger draws. Use two fingers to move the view.", "i_idea", "chip_light", 7.0)

# ================================================================ tools
func pick_tool(k: String) -> void:
	if k in ["rides", "coasters", "water", "shops"]:
		hud.open(func() -> Page: return Pages.Shelf.new(k))
		return
	match k:
		"paths": take_tool(func() -> Tool: return PathTool.new())
		"scenery": hud.open(func() -> Page: return Pages.Scenery.new())
		"land": take_tool(func() -> Tool: return LandTool.new("buy"))
		"clear": take_tool(func() -> Tool: return ClearTool.new())
		"lab": hud.open(func() -> Page: return Office.Lab.new())
		"park": hud.open(func() -> Page: return Pages.ParkInfo.new())
func take_tool(make: Callable, keep_sheet := false) -> void:
	if co.visit:
		no("You are only looking round.")
		return
	drop_tool(false)
	others.watching = null
	if not keep_sheet: hud.close()
	tool = make.call()
	tool.start(self)
	tool.begun()
	hud.tool_bar()
func drop_tool(show := true) -> void:
	if tool:
		tool.stop()
		tool = null
	if show and playing: hud.toolbar()
	hud.floats.notes = []
	hud._goal_key = ""
func cancel() -> void: # Esc, or the right button
	if riding: get_off()
	elif hud.modal: hud.shut_modal()
	elif tool:
		if not tool.back(): drop_tool()
	elif others.pinning: others.pinning = false
	elif hud.page: hud.back()
	else: others.watching = null

# ================================================================ riding along
var _time_was := -1               # how fast time went before we sat down
func ride_along(v: RideView) -> void:
	if v == null: return
	if is_instance_valid(_seat): _seat.r.hold = false
	_let_go()
	_seat = v
	riding = true
	_leaves = false
	still.drop()
	if view.real: _give_back()
	v.r.hold = true
	if speed != 1 and (speed == 0 or net.alone()): # nobody rides while time stands still, or four times as fast
		_time_was = speed
		set_speed(1)
	_sit()
	hud.riding_bar(true)
	sound.play("open")
func _sit() -> void: # before the first ride of a visit some things have to be made, a little in every picture, and the park goes on meanwhile. Then its last picture stays until there is something to see from the seat
	if not Real.prepare(40.0) or not still.take(): return
	view.real = Real.new().setup(self)
	world.real = view.real
	view.world.add_child(view.real)
	view.real.sit(_seat)
func sits(v: RideView) -> void: _seat = v
var _leaves := false              # we get off as soon as the last picture from the seat is kept
func get_off() -> void:
	if riding and view.real and view.real.shut <= 0.0: _leaves = true
	else: stop_riding()
func stop_riding() -> void:
	_let_go()
	riding = false
	_leaves = false
	still.melt()
	if is_instance_valid(_seat): _seat.r.hold = false
	_seat = null
	if _time_was >= 0 and speed == 1: set_speed(_time_was)
	_time_was = -1
	if view.real: _give_back()
	view.step(0.0) # the labels come back at once, and need the camera of the park
	hud.riding_bar(false)
func _give_back() -> void: # the toy looks like a toy again
	view.real.leave()
	view.real.queue_free()
	view.real = null
	world.real = null
	world._lit = -INF
func next_seat() -> void: if view.real: view.real.other()

# ================================================================ the camera
var _goal := Vector3.INF
var _drift := Vector2.ZERO        # how fast the view still slides after a flick, in pixels a second
var _hold := []                   # while zooming: the screen spot and the place that should stay under it
func go_to(p: Vector3) -> void:
	_goal = p
	others.watching = null
	stop_drift()
func stop_drift() -> void:
	_drift = Vector2.ZERO
	_hold = []
func pan(by: Vector2) -> void:
	_goal = Vector3.INF
	_hold = []
	following = null
	others.watching = null
	view.pan(by)
func zoom(d: int, at: Vector2) -> void:
	var z := clampi(view.zoom + d, 0, View.ZOOMS.size() - 1)
	if z == view.zoom: return
	_drift = Vector2.ZERO
	var p := world.plane_at(at, view.focus.y)
	view.zoom = z
	_hold = [at, p]
func rotate_view(d: int) -> void:
	settle()
	view.quarter = (view.quarter + d + 4) % 4
	sound.play("tick")
## Puts the middle of the view on the land itself, so turning and zooming happen about what you are looking at.
func settle() -> void:
	var p := world.ground_at(view.win * 0.5)
	if p != Vector3.INF: view.focus = p
func _camera(dt: float) -> void:
	if following and is_instance_valid(following): _goal = world.place_of(following)
	var on := others.lead()
	if on != Vector3.INF: _goal = on
	if _goal != Vector3.INF:
		var want := _goal
		if hud.sheet.visible: # keep it in the part of the screen that is free
			var ppu := view.tile / sqrt(2.0) * view.px
			var b := view.basis_now()
			if hud.tall_: want += Vector3(b.z.x, 0, b.z.z).normalized() * (hud.sheet.size.y * hud.k * 0.5 / ppu / 0.5)
			else: want += b.x * (hud.sheet.size.x * hud.k * 0.5 / ppu)
		view.focus = view.focus.lerp(want, minf(1.0, dt * 7.0))
		if view.focus.distance_to(want) < 0.05 and following == null: _goal = Vector3.INF
	if _drift.length() > 12.0 and not _down and _touch.is_empty():
		view.pan(_drift * dt)
		_drift *= exp(-dt * 5.5)
	var k := Vector2.ZERO
	if playing and not _typing():
		if Input.is_key_pressed(KEY_A) or (Input.is_key_pressed(KEY_LEFT) and not tool is TrackTool): k.x += 1
		if Input.is_key_pressed(KEY_D) or (Input.is_key_pressed(KEY_RIGHT) and not tool is TrackTool): k.x -= 1
		if Input.is_key_pressed(KEY_W) or (Input.is_key_pressed(KEY_UP) and not tool is TrackTool): k.y += 1
		if Input.is_key_pressed(KEY_S) or (Input.is_key_pressed(KEY_DOWN) and not tool is TrackTool): k.y -= 1
	if k != Vector2.ZERO: pan(k.normalized() * dt * minf(view.win.x, view.win.y) * 0.9)
	if riding and not (_seat and is_instance_valid(_seat)): stop_riding()
	if riding and view.real == null: _sit()
	elif _leaves and still.take(): stop_riding()
func _typing() -> bool: return get_viewport().gui_get_focus_owner() is LineEdit

# ================================================================ fingers, mouse, keys
var _down := false                # one finger or the left button is down on the park
var _start := Vector2.ZERO
var _now := Vector2.ZERO
var _moved := false
var _wait := -1.0                 # a finger waits a moment, in case a second one follows
var _since := 0                   # when the first finger came down
var _held := false                # the tool knows about this press
var _touch := {}                  # fingers on the park, and where they are
var _felt := {}                   # all fingers, and when they last gave a sign
var _two := []                    # two fingers: middle, distance, angle
var _drag2 := false               # right or middle button
var _drag2_far := 0.0
var _wheel := 0.0
var _when := 0

## A finger that went up without a word would count for ever: every single tap after it would be the second of two.
## One that the phone broke off, for a swipe home or a call, looks like a tap in a browser. The page notes it in cwOff while the engine passes it on.
var _page: Variant = JavaScriptBridge.get_interface("window") if OS.has_feature("web") else null
func _input(e: InputEvent) -> void:
	if _page and (e is InputEventScreenTouch or e is InputEventMouseButton) and not e.pressed and _page.cwOff: e.canceled = true
	if e is InputEventScreenDrag and _felt.has(e.index): _felt[e.index] = Time.get_ticks_msec()
	elif e is InputEventScreenTouch:
		_felt.erase(e.index)
		if e.pressed:
			_call_off(Time.get_ticks_msec() - 15000)
			_felt[e.index] = Time.get_ticks_msec()
## Forgets fingers that gave no sign since then, and tells the engine. A button under such a finger is not pressed by that.
func _call_off(since: int) -> void:
	for i: int in _felt.keys():
		if _felt[i] > since: continue
		_felt.erase(i)
		if _touch.has(i): _let_go()
		var e := InputEventScreenTouch.new()
		e.index = i
		e.canceled = true
		Input.parse_input_event(e)
func _let_go() -> void: # nothing is held any more, and that was no tap
	if tool and _held: tool.let_go(_now)
	_touch.clear()
	_two = []
	_down = false
	_held = false
	_drag2 = false
	_wait = -1.0
	_drift = Vector2.ZERO
	if view.real: view.real.held = false
## On a ride a finger or the mouse turns our head.
func _look_round(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		mouse = false
		if e.pressed: _touch[e.index] = e.position
		else: _touch.erase(e.index)
		view.real.held = not _touch.is_empty()
	elif e is InputEventScreenDrag:
		if _touch.has(e.index): view.real.turn_head(e.relative)
	elif e is InputEventMouse and e.device == InputEvent.DEVICE_ID_EMULATION: return
	elif e is InputEventMouseButton:
		mouse = true
		if e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]: view.real.held = e.pressed
	elif e is InputEventMouseMotion:
		if view.real.held: view.real.turn_head(e.relative)
	elif e is InputEventKey and e.pressed: _key(e)
	if hud.seat_bar: hud.seat_bar.touched()
func _unhandled_input(e: InputEvent) -> void:
	if not playing: return
	if riding:
		if view.real: _look_round(e)
		elif e is InputEventKey and e.pressed: _key(e)
		return
	if e is InputEventScreenTouch: _finger(e)
	elif e is InputEventScreenDrag:
		if _touch.has(e.index):
			_touch[e.index] = e.position
			if _touch.size() == 1: _slide(e.position, e.relative)
			else: _pinch()
	elif e is InputEventMouse and e.device == InputEvent.DEVICE_ID_EMULATION: return
	elif e is InputEventMouseButton: _button(e)
	elif e is InputEventMouseMotion:
		mouse = true
		if _drag2:
			_drag2_far += e.relative.length()
			if _drag2_far > 6.0: pan(e.relative)
		elif _down: _slide(e.position, e.relative)
		elif tool and not riding: tool.hover(e.position)
		pointed_at = e.position
		_point_old = true
		_now = e.position
	elif e is InputEventMagnifyGesture:
		_wheel += e.factor - 1.0
		if absf(_wheel) > 0.18:
			zoom(1 if _wheel > 0 else -1, e.position)
			_wheel = 0.0
	elif e is InputEventPanGesture: pan(-e.delta * 12.0)
	elif e is InputEventKey and e.pressed: _key(e)

func _finger(e: InputEventScreenTouch) -> void:
	mouse = false
	if e.pressed:
		_touch[e.index] = e.position
		if _touch.size() == 1: _begin(e.position)
		elif _touch.size() == 2:
			if _held and tool:
				if Time.get_ticks_msec() - _since < 300: tool.let_go(_now) # they want to zoom
				else: tool.release(_now, false) # a long path goes on outside the screen: what is drawn stays
			_down = false
			_held = false
			_wait = -1.0
			_two = []
			_pinch()
	elif _touch.has(e.index):
		_touch.erase(e.index)
		_two = []
		if e.canceled: _let_go()
		elif _down: _end(e.position)
func _pinch() -> void:
	var l := _touch.values()
	if l.size() < 2: return
	var a: Vector2 = l[0]
	var b: Vector2 = l[1]
	var m := (a + b) * 0.5
	var d := a.distance_to(b)
	var w := (b - a).angle()
	if _two.is_empty():
		_two = [m, d, w]
		return
	pan(m - _two[0])
	_two[0] = m
	if d > _two[1] * 1.3:
		zoom(1, m)
		_two[1] = d
	elif d < _two[1] * 0.77:
		zoom(-1, m)
		_two[1] = d
	if absf(wrapf(w - _two[2], -PI, PI)) > 0.65:
		rotate_view(-1 if wrapf(w - _two[2], -PI, PI) > 0 else 1)
		_two[2] = w
func _button(e: InputEventMouseButton) -> void:
	mouse = true
	_now = e.position
	match e.button_index:
		MOUSE_BUTTON_LEFT:
			if e.pressed: _begin(e.position)
			elif _down: _end(e.position)
		MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE:
			if e.pressed:
				_drag2 = true
				_drag2_far = 0.0
			else:
				_drag2 = false
				if _drag2_far <= 6.0 and e.button_index == MOUSE_BUTTON_RIGHT: cancel()
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			if not e.pressed or Time.get_ticks_msec() - _when < 90: return
			_when = Time.get_ticks_msec()
			zoom(1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -1, e.position)
func _begin(p: Vector2) -> void:
	_goal = Vector3.INF # a view that glides somewhere stops under a finger, or a tap would miss what one saw
	_down = true
	_since = Time.get_ticks_msec()
	_start = p
	_now = p
	_moved = false
	_held = false
	_drift = Vector2.ZERO
	if tool == null: return
	if mouse: _press_tool()
	else: _wait = 0.11
func _press_tool() -> void:
	_wait = -1.0
	_held = true
	tool.press(_start)
func _slide(p: Vector2, by: Vector2) -> void:
	if not _down: return
	_now = p
	if not _moved:
		if p.distance_to(_start) < (9.0 if mouse else 7.0 * hud.k): return
		_moved = true
		by = p - _start
		if _wait >= 0.0: _press_tool()
	if tool and _held and tool.grabs: tool.drag(p)
	else:
		pan(by)
		var dt := maxf(0.004, (Time.get_ticks_usec() - _slid) / 1000000.0)
		_drift = _drift.lerp(by / dt, 0.35) if dt < 0.2 else Vector2.ZERO
	_slid = Time.get_ticks_usec()
var _slid := 0
func _end(p: Vector2) -> void:
	_down = false
	if _wait >= 0.0: _press_tool()
	if Time.get_ticks_usec() - _slid > 90000: _drift = Vector2.ZERO
	if tool and _held:
		_held = false
		if tool.grabs: _drift = Vector2.ZERO
		tool.release(p, not _moved)
	elif not _moved: _tap(p)
## The ride or the person under the mouse, for a small sign with the name.
var pointed := {}
var pointed_at := Vector2(-1, -1)
var _point_old := false
var _point_in := 0.0
var _point_still := 0
func _point(dt: float) -> void:
	_point_in -= dt
	if _point_in > 0.0: return
	_point_in = 0.1
	_point_still += 1
	if not mouse or pointed_at.x < 0.0 or tool or riding or _down or _drag2 or hud.modal or hud.hidden_ or get_viewport().gui_get_hovered_control() != null: pointed = {}
	elif _point_old or _point_still > 6: # people walk on even when the mouse lies still
		_point_old = false
		_point_still = 0
		pointed = world.pick(pointed_at)
func _tap(p: Vector2) -> void:
	if others.pinning:
		var spot := world.ground_at(p)
		if spot != Vector3.INF: others.show_place(spot)
		return
	var q := world.pick(p)
	if q.has("guest"): hud.open(func() -> Page: return Pages.GuestInfo.new(q.guest))
	elif q.has("ride"): hud.open(func() -> Page: return Pages.RideInfo.new(q.ride))
	elif q.has("tile") and not q.has("path") and park.dig_at(q.tile): hud.open(func() -> Page: return Earth.Info.new(park.dig_at(q.tile)))
	else:
		if hud.page: hud.close()
		return
	sound.play("tick")
func _key(e: InputEventKey) -> void:
	if _typing(): return
	if tool and tool.keyed(e): return
	if e.echo or (riding and not e.keycode in [KEY_ESCAPE, KEY_SPACE, KEY_F11]): return # nothing to build with in a seat
	match e.keycode:
		KEY_Q: rotate_view(1)
		KEY_E: rotate_view(-1)
		KEY_R: if tool: tool.turn()
		KEY_ESCAPE: cancel()
		KEY_SPACE: set_speed(1 if speed == 0 else 0)
		KEY_EQUAL, KEY_PLUS, KEY_KP_ADD: zoom(1, view.win * 0.5)
		KEY_MINUS, KEY_KP_SUBTRACT: zoom(-1, view.win * 0.5)
		KEY_F11: full_screen()
		KEY_H: hud.hide_all(not hud.hidden_)
		KEY_T: if others.some(): others.write()
		KEY_ENTER, KEY_KP_ENTER: if tool is PlaceTool or tool is DigTool: tool.build()
		_:
			var n := e.keycode - KEY_1 if e.keycode >= KEY_1 and e.keycode <= KEY_9 else (9 if e.keycode == KEY_0 else -1)
			if n >= 0: pick_tool(Hud.BUTTONS[n][0])

# ================================================================ every frame
func _process(delta: float) -> void:
	Prof.start()
	var dt := minf(delta, 0.1)
	if get_window().size != _win: fit()
	if _wait >= 0.0:
		_wait -= delta
		if _wait < 0.0 and _down and tool:
			_press_tool()
	if park:
		if park != _shown:
			if _shown and is_instance_valid(_shown) and _shown.id == park.id: _stay()
			else: enter()
		var real := co.now()
		if playing and _real > 0.0 and real - _real > 60.0: # this page, or the whole computer, was asleep
			if net.state in ["on", "lost"]: net.woke(real - _real)
			elif speed > 0: welcome(co.woke(real - _real))
		_real = real
		var left := dt * (speed if playing else 1) * net.nudge()
		while left > 0.0:
			var d := minf(left, 0.1)
			park.step(d)
			left -= d
		Prof.lap("park")
		_second += delta
		if _second >= 1.0:
			_second = 0.0
			_tell()
			if playing:
				co.tick()
				co.played += 1.0
		_camera(dt)
		if not set_.get("nights", true): world.nights = false
		else: world.nights = true
		world.frame(dt)
	view.step(dt)
	still.frame(dt)
	Prof.lap("camera")
	if not _hold.is_empty():
		view.pan((_hold[0] as Vector2) - view.to_screen(_hold[1]))
		view.step(0.0)
		if is_equal_approx(view.tile, View.ZOOMS[view.zoom]): _hold = []
	if tool: tool.tick(dt)
	_wet(dt)
	if playing: _point(delta)
	others.frame(dt)
	hud.frame(dt)
	if title_: title_.frame(dt)
	Prof.lap("menus")
	if playing:
		_save_in -= delta
		if _save_in <= 0.0: save()
## Tells the page what is going on, for the one line it sends when the game breaks down. No names and no codes.
func _tell() -> void: if OS.has_feature("web"): JavaScriptBridge.eval("window.cwWas=" + JSON.stringify(doing()), true)
func doing() -> String:
	if not playing: return "first screen"
	var at := Others.page_name(hud.page) if hud.page else "none"
	return "park of %d, %d people, %d rides, page %s, tool %s, speed %d, %s, %d x %d" % [co.parks.size(), park.crowd.count, park.rides.size(), at, tool.get_script().get_global_name() if tool else "none", speed, "alone" if net.state == "off" else net.state, _win.x, _win.y]
func _wet(dt: float) -> void:
	var want := clampf(park.rain * 0.1, 0.0, 1.0) if park else 0.0
	_wetness = move_toward(_wetness, want, dt * 0.4)
	var over := 1.0 if view.real == null else (still.modulate.a if still.held else 0.0) # a seat has its own rain
	_rain.visible = _wetness * over > 0.01
	if _rain.visible:
		_rain_mat.set_shader_parameter("amount", _wetness * over)
		_rain_mat.set_shader_parameter("t", fmod(Time.get_ticks_msec() / 1000.0, 1000.0))
var _wetness := 0.0
var _real := 0.0
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT: pointed_at = Vector2(-1, -1)
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]: # something else came to the front
		_call_off(Time.get_ticks_msec())
		_let_go()
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_GO_BACK_REQUEST]:
		if playing: save(true)
		if net: net.flush()

# ================================================================ files
func export_file() -> void:
	var name_ := "%s.coasterworld" % UiText.clean(co.title, 30).replace(" ", "-").to_lower()
	var b := Save.to_bytes(co)
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(b, name_, "application/octet-stream")
		return
	DisplayServer.file_dialog_show("Save your park", OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS), name_, false, DisplayServer.FILE_DIALOG_MODE_SAVE_FILE, ["*.coasterworld"], func(ok: bool, paths: PackedStringArray, _i: int) -> void:
		if not ok or paths.is_empty(): return
		var f := FileAccess.open(paths[0], FileAccess.WRITE)
		if f:
			f.store_buffer(b)
			hud.toast("Saved to %s." % paths[0].get_file(), "i_save"))
var _picked: JavaScriptObject = null
func import_file() -> void:
	if OS.has_feature("web"):
		_picked = JavaScriptBridge.create_callback(func(a: Array) -> void: take_file(Marshalls.base64_to_raw(str(a[0]))))
		JavaScriptBridge.get_interface("window").cwPicked = _picked
		JavaScriptBridge.eval("(function(){var i=document.createElement('input');i.type='file';i.onchange=function(){var r=new FileReader();r.onload=function(){window.cwPicked(String(r.result).split(',')[1]||'')};r.readAsDataURL(i.files[0])};i.click()})()", true)
		return
	DisplayServer.file_dialog_show("Open a park", OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS), "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE, ["*.coasterworld"], func(ok: bool, paths: PackedStringArray, _i: int) -> void:
		if ok and not paths.is_empty(): take_file(FileAccess.get_file_as_bytes(paths[0])))
func take_file(b: PackedByteArray) -> void:
	var o := Save.from_bytes(b)
	if o.is_empty():
		no("That file is not a Coaster World park.")
		return
	if playing: save()
	net.leave()
	await ground_of(o)
	resume(o, Save.fresh())
	save()

extends SceneTree
## A tap counts and a push does not, with a finger and with a mouse, on a tall and on a wide screen. Also when a page goes away in the middle of it.
var g: Game
var bad := 0
var finger := false
var at := ""
func ok(yes: bool, what: String) -> void:
	if yes: return
	bad += 1
	print("  WRONG ", at, ": ", what)
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var dir := "user://test_fingers"; DirAccess.make_dir_recursive_absolute(dir); Save.DIR = dir; Save.OPTIONS = dir + "/options.json"; var n := 0
	for how: String in ["finger", "mouse"]:
		finger = how == "finger"; g = Game.new().setup({ server = "http://127.0.0.1:9", phone = "1" if finger else "0" }); root.add_child(g)
		while not g.is_node_ready(): await process_frame
		var co := Company.new(); co.unpack(Save.from_bytes(FileAccess.get_file_as_bytes("res://art/title.park"))); co.free = true; g.co = co; g.slot = "fingers"; g._go(); await nap(10)
		for size: Vector2i in [Vector2i(375, 812), Vector2i(812, 375), Vector2i(1280, 720)]:
			root.size = size; await nap(6); at = "%s, %d x %d" % [how, size.x, size.y]
			for word: String in ["Rides", "Coasters", "Water", "Stalls", "Paths", "Scenery", "Land", "Clear", "Ideas", "Park"]: # every button of the bar does something at the first tap
				await tap(button(word)); ok(g.hud.page != null or g.tool != null, "a tap on %s does nothing" % word); await put_down(); n += 1
			# a list that is pushed: it moves, and nothing in it is picked
			await tap(button("Rides")); ok(shelf(), "the rides do not open"); var list := g.hud._body; var top := list.scroll_vertical
			await push(list, true); ok(list.scroll_vertical > top + 20, "the list does not move"); ok(shelf() and g.tool == null, "a push picks something")
			await tap(card(list)); ok(g.tool is PlaceTool, "a tap on a card after a push picks nothing"); await put_down()
			# the page goes away after a push, or in the middle of one: somebody pressed Esc, or a shared park was fetched again
			await tap(button("Rides")); await push(g.hud._body, true); await key(KEY_ESCAPE); ok(g.hud.page == null, "Esc does not close the page")
			await tap(button("Rides")); ok(shelf(), "after a push and Esc the buttons are dead"); g.hud.close(); await nap(2)
			await tap(button("Rides")); await push(g.hud._body, false); g.hud.close(); await nap(2); press(root.size * 0.4, false); await nap(2)
			await tap(button("Rides")); ok(shelf(), "after a page that closed under a push the buttons are dead"); await put_down()
			# a finger that slips off a button did not mean it
			var p := middle(button("Rides")); point(p); press(p, true); move(p - Vector2(0, 160), Vector2(0, -160)); await nap(1); press(p - Vector2(0, 160), false); await nap(2); ok(g.hud.page == null, "a finger that slipped off counts as a tap"); await put_down(); n += 7
			await gliding(); await boxes(); await lost(); await broken_off(); await twice(); await strays(); await queues(); await digs(); n += 51 if finger else 33
		g.queue_free(); await nap(3)
	for q in DirAccess.get_files_at(dir): DirAccess.remove_absolute(dir + "/" + q)
	DirAccess.remove_absolute(dir)
	print(n, " things tried"); print("BAD " if bad else "ALL GOOD ", bad)
	OS.kill(OS.get_process_id()) # Godot 4.7.2 crashes when it takes this script apart at the end. The game itself quits as it should

## The view is on its way to somewhere, for example to a ride that has just been ordered: it stops under a finger, and what one saw there is what one gets.
func gliding() -> void:
	var there := in_sight(); g.hud.shut_modal(); point(there); await nap(1); g.go_to(g.view.focus + Vector3(9, 0, 4)); await nap(1); var was := g.view.focus
	press(there, true); was = g.view.focus; await nap(8); ok(g.view.focus == was, "the view glides on under a finger"); press(there, false); await nap(3); await put_down()
	there = in_sight(); g.go_to(g.view.focus + Vector3(9, 0, 4)); press(there, true); await nap(4); press(there, false); await nap(3); ok(g.hud.page != null, "a tap on a ride misses while the view glides"); await put_down()
## A question in the middle of the screen: a tap beside it closes it and does nothing else. One that was on its way when the question came does not even do that.
func boxes() -> void:
	var there := in_sight(); ok(there != Vector2.ZERO, "no ride in sight")
	question(); await nap(3); point(there + Vector2(3, 0)); await tap_at(there); ok(g.hud.modal != null, "a tap in the first moment closes a question"); await read(750)
	point(there + Vector2(3, 0)); await nap(2); await tap_at(there); ok(g.hud.modal == null, "a tap beside a question does not close it"); ok(g.hud.page == null, "a tap beside a question goes on into the park"); await put_down()
	await tap_at(there); ok(g.hud.page != null, "a tap on a ride does nothing"); await put_down()
	var laid := false # the same with something in the hand
	for i in 60:
		var p := Vector2(0.3 + 0.07 * (i % 6), 0.2 + 0.015 * (i / 6)) * Vector2(root.size); g.take_tool(func() -> Tool: return PathTool.new()); await nap(1); var had := g.park.net.at.size()
		question(); g.hud._asked -= 1000; await nap(2); await tap_at(p); ok(g.park.net.at.size() == had, "a tap beside a question lays a path"); g.hud.shut_modal(); await tap_at(p); laid = g.park.net.at.size() > had; await put_down()
		if laid: break
	ok(laid, "no place for a path in sight")
## A finger that went up without a word: another app came to the front, the park was fetched again, or the phone just did not say.
func lost() -> void:
	if not finger: return
	var no := 100
	for how: String in ["another app", "the park again", "nothing said"]:
		var there := in_sight(); no += 1; g.hud.shut_modal(); await nap(1); press(there, true, no); await nap(1) # (the park has just reached a new rank)
		match how:
			"another app": g.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
			"the park again": g.enter(); await nap(3); there = in_sight()
			"nothing said": for k: int in g._felt: g._felt[k] -= 20000
		no += 1; press(there, true, no); press(there, false, no); await nap(3); ok(g.hud.page != null, "a tap does nothing after a finger got lost: " + how); await put_down(); g._touch.clear()
## A touch that the phone itself breaks off, for a swipe home or a call, is no tap. A browser says so beside the event only.
func broken_off() -> void:
	if not finger: return
	for how: String in ["in the event", "beside it"]:
		for park: bool in [false, true]:
			var p := in_sight() if park else middle(button("Rides")); press(p, true); await nap(1); if how == "beside it": g._page = { cwOff = true }
			press(p, false, 0, how == "in the event"); g._page = null; await nap(3); ok(g.hud.page == null, "a touch that was broken off counts %s, told %s" % ["in the park" if park else "on a button", how]); await put_down()
	var there := in_sight(); await tap_at(there); ok(g.hud.page != null, "a tap does nothing after a touch that was broken off"); await put_down()
	press(there, true); move(there + Vector2(60, 0), Vector2(60, 0)); await nap(1); move(there + Vector2(120, 0), Vector2(60, 0)); press(there + Vector2(120, 0), false, 0, true); var was := g.view.focus; await nap(5); ok(g.view.focus.distance_to(was) < 0.01, "the view slides on after a touch that was broken off"); await put_down()
## With the clearing tool a double tap on a ride hits the question that the first tap brought up. Nobody has read it yet.
func twice() -> void:
	question(); await nap(3); var spot := middle(g.hud.modal.find_children("*", "Button", true, false)[1]); g.hud.shut_modal() # "Remove" stands at the same place, or near it
	g.take_tool(func() -> Tool: return ClearTool.new()); await nap(2); var many := g.park.rides.size(); var under := false
	for r: Ride in g.park.rides.values(): # brings a ride under that place
		for i in 60: g.view.focus = r.middle() + Vector3(i % 10 - 5, 0, i / 10 - 3); g.view.step(0.0); under = g.world.pick(spot).has("ride"); if under: break
		if under: break
	ok(under, "no ride comes under the button"); await tap_at(spot); ok(g.hud.modal != null, "the clearing tool asks nothing"); await tap_at(spot); ok(g.park.rides.size() == many and g.hud.modal != null, "a double tap removes a ride")
	await read(); await tap(g.hud.modal.find_children("*", "Button", true, false)[1], false); ok(g.park.rides.size() == many - 1, "Remove does nothing"); await put_down()
## With the path tool: a touch that is broken off lays nothing, nor does the first finger of two that want to zoom. What somebody has drawn for a while stays when a second finger moves the view.
func strays() -> void:
	if not finger: return
	var laid := false
	for i in 60:
		var p := Vector2(0.3 + 0.07 * (i % 6), 0.2 + 0.015 * (i / 6)) * Vector2(root.size); var by := Vector2(0, 40 * g.hud.k); g.take_tool(func() -> Tool: return PathTool.new()); await nap(1); var had := g.park.net.at.size()
		press(p, true); move(p + by, by); await nap(1); press(p + by, false, 0, true); await nap(1); ok(g.park.net.at.size() == had, "a touch that was broken off lays a path")
		press(p, true); move(p + by, by); await nap(1); press(p + by * 2, true, 1); await nap(1); press(p + by * 2, false, 1); press(p + by, false); await nap(1); ok(g.park.net.at.size() == had, "two fingers that zoom lay a path")
		press(p, true); move(p + by, by); await create_timer(0.45).timeout; press(p + by * 2, true, 1); await nap(1); press(p + by * 2, false, 1); press(p + by, false); await nap(1); laid = g.park.net.at.size() > had; await put_down()
		if laid: break
	ok(laid, "what somebody drew is lost when a second finger comes")
## The queue line tool: hold the line anywhere, or the teal door, and draw. Nothing changes before the finger goes up.
var _pots: Ride = null
func queues() -> void:
	if _pots == null or not g.park.rides.has(_pots.id): # a ride with a line
		var spot := Planner.fit(g.park, "cups", Vector2i(g.park.land.gate.x, g.park.land.gate.y - 14)); ok(g.park.act({ a = "build", k = "cups", x = spot.x, y = spot.y, r = spot.r }) == "", "no place for a ride"); _pots = g.park.rides.values()[-1]; g.park.finish_jobs()
	Approach.plan(g.park, _pots).lay(g.park.act); var l := lying(); ok(l.size() > 5, "no line to begin with: %d" % l.size()); g.take_tool(func() -> Tool: return QueueTool.new(_pots)); await nap(2); ok(lying() == l, "to take the tool changes the line")
	g._goal = Vector3.INF; g.view.focus = Vector3(l[2].x + 0.5, l[2].z * Land.STEP, l[2].y + 0.5); await nap(12)
	await draw(l.slice(2, l.size()), true); ok(lying() == l.slice(0, 3), "going back over the line does not shorten it: %d of %d" % [lying().size(), l.size()])
	await draw([l[2], l[3], l[4]], false); ok(lying() == l.slice(0, 5), "drawing on from the end does nothing: %d" % lying().size())
	if finger: await draw([l[4], l[3], l[2]], false, true); ok(lying() == l.slice(0, 5), "a touch that was broken off changes the line")
	var side := Vector3i(l[1].x - l[0].x, l[1].y - l[0].y, 0); var out: Array = [l[0]] # another way altogether, from the door on
	for d: Vector3i in [side, Vector3i(side.y, side.x, 0), Vector3i(-side.y, -side.x, 0), -side]: if out.size() == 1 and l[0] + d != l[1] and g.park.can_path(l[0] + d, 255) == "" and not g.park.net.at.has(l[0] + d) and not (g.tool as QueueTool)._kept_free(l[0] + d): out.append(l[0] + d)
	if out.size() > 1: await draw(out, false); ok(lying() == out, "drawn from the door, but the old line stays: %s, wanted %s" % [lying(), out])
	await tap(word_in(g.hud, "Fold it for me")); var good: bool = lying().size() >= 5 and g.park.net.joined(g.park.line_of(_pots)[0]); ok(good, "folding does nothing: %d" % lying().size())
	var many := lying().size(); await tap(word_in(g.hud, "Longer")); ok(lying().size() > many, "Longer does nothing"); await tap(word_in(g.hud, "Shorter")); ok(lying().size() <= many, "Shorter does nothing"); await put_down()
	g.take_tool(func() -> Tool: return QueueTool.new(_pots)); await nap(2); var there := in_sight(); await nap(8); there = in_sight(); var who: Ride = g.world.pick(there).get("ride"); await tap_at(there); ok((g.tool as QueueTool).ride == who, "a tap on another ride does not choose it"); await put_down(); g._goal = Vector3.INF; await nap(20)
## The lake tool: a ready-made shape goes where one drags or taps it, the brush draws, and nothing is built before one says so.
func digs() -> void:
	var spot := Vector2i(-1, -1); var gate := g.park.land.gate; var many := g.park.digs.size()
	for y in range(gate.y - 8, gate.y - 60, -3): # an open lawn, ten tiles wide
		for x in range(gate.x - 40, gate.x + 44, 3): if spot.x < 0 and Dig.draw(g.park, "lake", Dig.cells(Dig.order("pond", 11, 0, Vector2i(x, y)).r)).out.is_empty(): spot = Vector2i(x, y)
	ok(spot.x >= 0, "no open lawn"); if spot.x < 0: return
	var see := func(t: Vector2i) -> Vector2: return g.view.to_screen(Vector3(t.x + 0.5, Land.GROUND * Land.STEP + 0.02, t.y + 0.5))
	var look := func() -> void: g._goal = Vector3.INF; g.view.focus = Vector3(spot.x + 3.5, Land.GROUND * Land.STEP, spot.y + 3.5); g.view.step(0.0)
	g.take_tool(func() -> Tool: return DigTool.new("lake", "pond")); await nap(3); look.call(); await nap(2); var t: DigTool = g.tool; t.wide = 7
	var p: Vector2 = see.call(spot + Vector2i(1, 0)); point(p); if finger: await tap_at(p)
	ok(t.at == spot + Vector2i(1, 0), "the shape does not come: %s, wanted %s" % [t.at, spot + Vector2i(1, 0)]); ok(g.park.digs.size() == many, "it is built at once")
	if finger:
		var to: Vector2 = see.call(spot); press(p + Vector2(3, 0), true); move(to.lerp(p, 0.5), (to - p) * 0.5); await nap(1); move(to + Vector2(3, 0), (to - p) * 0.5); await nap(1); press(to + Vector2(3, 0), false); await nap(2); ok(t.at == spot, "a finger does not drag the shape along: %s, wanted %s" % [t.at, spot])
		await tap(word_in(g.hud, "Build"))
	else: p = see.call(spot); point(p); await nap(1); await tap_at(p)
	ok(g.park.digs.size() == many + 1 and g.tool == null, "it is not built: " + t.why); if g.park.digs.size() == many: await put_down(); return
	var d: Dig = g.park.digs.values()[-1]; var size := d.size(); ok(d.job == "" and g.park.land.wet(spot.x, spot.y), "without waiting there is water at once"); ok(size > 25, "too small: %d" % size); await nap(2)
	look.call(); await nap(1); g.hud.shut_modal(); p = see.call(spot); point(p); await tap_at(p); ok(g.hud.page is Earth.Info, "a tap on a lake opens nothing")
	await tap(word_in(g.hud, "Change its shape")); ok(g.tool is DigTool and (g.tool as DigTool).old == d, "it cannot be changed"); if not g.tool is DigTool: return
	t = g.tool; await nap(2); look.call(); await nap(2); ok(t.cells.size() == size, "the brush does not begin with the lake")
	if finger:
		press(see.call(spot + Vector2i(7, 0)), true); await nap(1); press(see.call(spot + Vector2i(7, 0)), false, 0, true); await nap(1); ok(t.cells.size() == size, "a touch that was broken off draws")
		press(see.call(spot + Vector2i(7, 0)), true); await nap(1); press(see.call(spot + Vector2i(4, 4)), true, 1); await nap(1); press(see.call(spot + Vector2i(4, 4)), false, 1); press(see.call(spot + Vector2i(7, 0)), false); await nap(1); ok(t.cells.size() == size, "two fingers that zoom draw")
	await line(see, spot + Vector2i(4, 0), spot + Vector2i(8, 0)); ok(t.cells.size() > size, "the brush draws nothing"); var more := t.cells.size()
	await tap(word_in(g.hud, "Undo")); ok(t.cells.size() == size, "Undo does nothing"); look.call(); await nap(1)
	await tap(word_in(g.hud, "Take away")); await line(see, spot + Vector2i(-3, -2), spot + Vector2i(-3, 2)); ok(t.cells.size() < size, "nothing is taken away"); var less := t.cells.size()
	await tap(word_in(g.hud, "Draw")); await line(see, spot + Vector2i(4, 0), spot + Vector2i(8, 0)); ok(t.cells.size() > less, "it cannot draw again")
	ok(d.size() == size, "it changes before one says so"); await tap(word_in(g.hud, "Change it")); ok(d.size() != size and d.job == "" and more > 0, "Change it does nothing: " + t.why)
	look.call(); g.hud.shut_modal(); g.take_tool(func() -> Tool: return ClearTool.new()); await nap(2); p = see.call(spot + Vector2i(1, 0)); point(p); await tap_at(p); ok(g.hud.modal != null, "the clearing tool does not ask about a lake")
	if g.hud.modal: await read(); await tap(g.hud.modal.find_children("*", "Button", true, false)[1], false)
	ok(not g.park.digs.has(d.id) and not g.park.land.wet(spot.x, spot.y), "a lake cannot be filled in"); await put_down()
	g.take_tool(func() -> Tool: return DigTool.new("hill")); await nap(2); look.call(); await nap(1); await line(see, spot, spot + Vector2i(4, 0)); await put_down() # put away unfinished, and taken up again
	g.take_tool(func() -> Tool: return DigTool.new("hill")); await nap(2); ok((g.tool as DigTool).cells.size() > 20, "a drawing is lost when one puts it away"); await tap(word_in(g.hud, "Start again")); ok((g.tool as DigTool).cells.is_empty(), "Start again does nothing"); await put_down()
func read(ms := 450) -> void: # until a question listens. By the same clock: a timer of the engine may be early when a picture takes long
	while Time.get_ticks_msec() - g.hud._asked < ms: await process_frame
func line(see: Callable, a: Vector2i, b: Vector2i) -> void: # one stroke on the ground
	var p: Vector2 = see.call(a); point(p); press(p, true); await nap(1)
	for i in 4:
		var q: Vector2 = see.call(a).lerp(see.call(b), (i + 1) / 4.0); move(q, q - p); p = q
		await nap(1)
	press(p, false); await nap(2)
func lying() -> Array:
	var o := []
	for i in g.park.line_of(_pots): o.append(g.park.net.cell[i])
	return o
func draw(way: Array, back: bool, off := false) -> void: # with the finger from tile to tile
	var w := way.duplicate()
	if back: w.reverse()
	var at_ := func(q: Vector3i) -> Vector2: return g.view.to_screen(Vector3(q.x + 0.5, q.z * Land.STEP + 0.05, q.y + 0.5))
	var p: Vector2 = at_.call(w[0]); point(p); press(p, true); await nap(1)
	for k in range(1, w.size()):
		for t in [0.5, 1.0]:
			var to: Vector2 = at_.call(Vector3i(w[k - 1])).lerp(at_.call(w[k]), t)
			move(to, to - p)
			p = to
			await nap(1)
	press(p, false, 0, off); await nap(2)
func word_in(c: Node, word: String) -> BaseButton:
	for b: Button in c.find_children("*", "Button", true, false): if b.is_visible_in_tree() and (b.text == word or b.find_children("*", "Label", true, false).any(func(q: Label) -> bool: return q.text == word)): return b
	ok(false, "no button " + word); return null
func question() -> void: g.hud.ask("Really?", UI.mid(UI.text("Yes or no", "text")), [["No", "paper", Callable()], ["Yes, do", "coral", Callable()]])
func in_sight() -> Vector2: # where a ride can be tapped, well away from the middle
	for r: Ride in g.park.rides.values():
		if r.sort == "shop": continue
		g.view.focus = r.middle(); g._goal = Vector3.INF; g.view.step(0.0)
		for i in 80: var p := Vector2(0.35 + 0.04 * (i % 8), 0.2 + 0.015 * (i / 8)) * Vector2(root.size); var q: Ride = g.world.pick(p).get("ride"); if q and q.sort != "shop": return p
	return Vector2.ZERO
func tap_at(p: Vector2) -> void: press(p, true); press(p, false); await nap(3)
func nap(frames: int) -> void: for i in frames: await process_frame
func shelf() -> bool: return g.hud.page != null and g.hud.page.title == "Rides"
func put_down() -> void:
	g.drop_tool(); g.hud.shut_modal(); g.hud.close(); await nap(2)
func button(word: String) -> BaseButton:
	for b: Button in g.hud.low.find_children("*", "Button", true, false): if b.is_visible_in_tree() and (b.text == word or b.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == word)): return b
	ok(false, "no button " + word); return null
func card(list: Control) -> BaseButton: # one that can be seen whole
	for b: Button in list.find_children("*", "Button", true, false): if not b.disabled and b.size.y > 40 and list.get_global_rect().encloses(b.get_global_rect()): return b
	ok(false, "no card in sight"); return null
func middle(b: BaseButton) -> Vector2: return b.get_global_transform_with_canvas() * (b.size * 0.5) if b else Vector2.ZERO
func tap(b: BaseButton, news := true) -> void:
	if news: g.hud.shut_modal() # a park has some now and then
	var p := middle(b); point(p); press(p, true); press(p, false); await nap(3)
func push(c: Control, let_go: bool) -> void:
	g.hud.shut_modal()
	var p := c.get_global_transform_with_canvas() * (c.size * Vector2(0.4, 0.8)); point(p); press(p, true); await nap(1)
	for i in 8: p.y -= 9.0 * g.hud.k; move(p, Vector2(0, -9.0 * g.hud.k)); await nap(1)
	if let_go: press(p, false); await nap(2)
func key(k: Key) -> void:
	for on in [true, false]: var e := InputEventKey.new(); e.keycode = k; e.physical_keycode = k; e.pressed = on; send(e)
	await nap(2)

# ---- the road that a real finger takes: the engine makes the mouse of a phone by itself
func send(e: InputEvent) -> void: Input.parse_input_event(e); Input.flush_buffered_events()
func point(p: Vector2) -> void: if not finger: move(p, Vector2.ZERO, false)
func press(p: Vector2, on: bool, no := 0, off := false) -> void:
	if finger: var t := InputEventScreenTouch.new(); t.index = no; t.position = p; t.pressed = on; t.canceled = off; send(t); return
	var e := InputEventMouseButton.new(); e.position = p; e.global_position = p; e.button_index = MOUSE_BUTTON_LEFT; e.pressed = on; e.button_mask = MOUSE_BUTTON_MASK_LEFT if on else 0; send(e)
func move(p: Vector2, by: Vector2, held := true) -> void:
	if finger: var t := InputEventScreenDrag.new(); t.index = 0; t.position = p; t.relative = by; send(t); return
	var e := InputEventMouseMotion.new(); e.position = p; e.global_position = p; e.relative = by; e.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0; send(e)

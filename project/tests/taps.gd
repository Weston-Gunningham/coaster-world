extends SceneTree
## Somebody who taps everything: the whole game without a window, with random taps, drags, keys and screen sizes, one park after another.
## node tools/taps.mjs starts several of them and collects what they find.
const SIZES := [Vector2i(375, 812), Vector2i(812, 375), Vector2i(1280, 720), Vector2i(768, 1024), Vector2i(320, 480), Vector2i(1600, 900), Vector2i(260, 260), Vector2i(1000, 300)]
const LEAVE := ["Open a file", "Save to a file", "Full screen"] # these open windows of the computer
const NAMES := ["A", "Grandmothers Wonderland!", "  ", "%s %d", "<b>ü</b> 漢字", "Willow Bay"]
var g: Game
var R := RandomNumberGenerator.new()
var o := {}
var until := 0
var left := 0            # what is left of this park, in deeds
var going := false
var done := {}           # what was done, and how often
var pages := {}
var tools := {}
var buttons := {}
func _init() -> void:
	for a in OS.get_cmdline_user_args(): o[a.get_slice("=", 0)] = a.substr(a.find("=") + 1)
	R.seed = int(o.get("seed", "1"))
	seed(R.seed)
	var dir := "user://test_taps%s" % o.get("seed", "1")
	DirAccess.make_dir_recursive_absolute(dir)
	for q in DirAccess.get_files_at(dir): DirAccess.remove_absolute(dir + "/" + q)
	Save.DIR = dir
	Save.OPTIONS = dir + "/options.json"
	until = Time.get_ticks_msec() + int(o.get("secs", "50")) * 1000
	g = Game.new().setup({ server = o.get("server", "http://127.0.0.1:9"), phone = o.get("phone", "0") })
	root.add_child.call_deferred(g)
func _process(_dt: float) -> bool:
	if g == null or not g.is_node_ready() or going: return false
	if Time.get_ticks_msec() > until:
		if o.has("code") and not ended: _come_back()
		else:
			_end()
			return true
		return false
	if left <= 0: _next()
	else:
		left -= 1
		if left % 50 == 0: _still_there()
		else: _deed()
	return false
## The road that a real finger takes: the engine makes the mouse of a phone by itself.
func _send(e: InputEvent) -> void:
	Input.parse_input_event(e)
	Input.flush_buffered_events()
func _count(k: String, d := done) -> void: d[k] = d.get(k, 0) + 1

# ---- one park after another
func _next() -> void:
	going = true
	left = R.randi_range(40, 260)
	_size()
	for i in 900: # a park may still be in the making
		if g.hud._busy == null: break
		await process_frame
	if g.playing: g.to_title()
	for i in R.randi_range(1, 30): await process_frame # the first screen with its crowd
	var how := R.randi() % 6
	var saved: Array = Save.list()
	if o.has("code"): await _together()
	elif how == 0 and not saved.is_empty():
		_count("go on with a saved park")
		g.title_._load(saved[R.randi() % saved.size()].id)
		for i in 400:
			if g.playing: break
			await process_frame
	elif how == 1:
		_count("the busy sample park")
		var c := Company.new()
		c.unpack(Save.from_bytes(FileAccess.get_file_as_bytes("res://art/title.park")))
		await g.ground_of(c.pack())
		c.free = R.randf() < 0.5
		g.co = c
		g.slot = "busy"
		g._go()
	elif how == 2:
		_count("a park from before there was flat land")
		await g.ground(7 + R.randi() % 3, "meadow", Land.HILLY)
		var c := Company.new()
		c.free = R.randf() < 0.5
		c.open_site("meadow", 7, "Old", Land.HILLY)
		c.cash = 1000000.0
		Demo.run(c, false)
		g.co = c
		g.slot = Save.fresh()
		g._go()
	else:
		_count("a new park")
		await g.begin(NAMES[R.randi() % NAMES.size()], how > 3, 7 + R.randi() % 3)
		g.sound._near = 90 # the crowd of the first screen still in the ear, and somebody about to laugh
		g.sound._chat = 0.0
	if not o.has("code"): _gift()
	await _start_with_something()
	going = false
## Half of the time the tester begins in the track designer or on a ride. By chance alone nobody stays there for long.
func _start_with_something() -> void:
	if not g.playing or g.park == null: return
	var x := R.randf()
	if x < 0.4:
		var all: Array = Catalog.TRACKS.keys()
		g.take_tool(func() -> Tool: return TrackTool.new(all[R.randi() % all.size()]))
		_count("began in the designer")
	elif x < 0.6:
		var shapes := Dig.SHAPES.keys()
		var k: String = shapes[R.randi() % shapes.size()]
		if g.park.land.recipe == Land.FLAT_LAND: g.take_tool(func() -> Tool: return DigTool.new(Dig.SHAPES[k].kind, k if R.randf() < 0.6 else ""))
		_count("began with a lake or a hill")
	elif x < 0.75:
		for i in 90: await process_frame # the models come one after another
		var l: Array = g.world.rides.values()
		if l.is_empty() or not g.playing: return
		g.ride_along(l[R.randi() % l.size()])
		_count("began on a ride")
func _gift() -> void:
	if R.randf() < 0.5: g.co.cash += 2000000.0
	if R.randf() < 0.4: g.co.rank = R.randi_range(0, 7)

# ---- several testers in one shared park: one makes it and leaves its code in a file
var ended := false
func _together() -> void:
	if o.has("host") and not FileAccess.file_exists(o.code):
		_count("shared a park")
		await g.begin("Together", R.randf() < 0.5, 7)
		g.co.cash += 2000000.0
		g.co.rank = 5
		g.net.share()
		await _until(func() -> bool: return g.net.state == "on")
		var f := FileAccess.open(o.code + ".new", FileAccess.WRITE)
		f.store_string(g.net.code)
		f.close()
		DirAccess.rename_absolute(o.code + ".new", o.code)
		return
	await _until(func() -> bool: return FileAccess.file_exists(o.code))
	_count("came into the shared park")
	g.net.join(FileAccess.get_file_as_string(o.code))
	await _until(func() -> bool: return g.playing and g.net.state == "on")
func _until(f: Callable, ms := 20000) -> void:
	var t := Time.get_ticks_msec()
	while not f.call():
		if Time.get_ticks_msec() - t > ms:
			printerr("ERROR: waited in vain: state %s, playing %s, %s" % [g.net.state, g.playing, g.net.error])
			return
		await process_frame
func _come_back() -> void: # everybody puts everything down, comes back in and says for a while what the park looks like
	going = true
	ended = true
	g.drop_tool()
	g.hud.shut_modal()
	g.hud.close()
	if g.riding: g.stop_riding()
	if not g.playing or g.net.state != "on" or g.net.seeing or g.net.code != FileAccess.get_file_as_string(o.code):
		if g.playing: g.to_title()
		await _together()
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 14000:
		if Time.get_ticks_msec() - t > 6000: print("park: %d" % g.park.mark())
		await create_timer(0.5).timeout
	print("ends with $%d, %d rides, %d parks, %d people here, keeper %s" % [g.co.cash, g.park.rides.size(), g.co.parks.size(), g.net.people.size(), g.net.keeps()])
	going = false

func _apart(a: Park, b: Park) -> String: # what is in one park and not in the other
	var s := ""
	for k: String in ["h", "water", "own", "kind"]: if hash(a.land.get(k)) != hash(b.land.get(k)): s += "land %s, " % k
	for r: Ride in b.rides.values():
		var q: Ride = a.rides.get(r.id)
		if q == null: s += "%s is missing, " % r.key
		elif [q.x, q.y, q.z, q.rot, q.level, q.built, q.list.size(), q.key] != [r.x, r.y, r.z, r.rot, r.level, r.built, r.list.size(), r.key]: s += "%s: level %d and %d, built %s and %s, job '%s' and '%s', %.2f s to go, " % [r.key, q.level, r.level, q.built, r.built, q.job, r.job, r.done_t - g.co.now()]
	for p: Vector3i in b.net.at:
		var i: int = b.net.at[p]
		var j: int = a.net.at.get(p, -1)
		if j < 0: s += "path %s is missing, " % p
		elif [a.net.style[j], a.net.queue[j], a.net.extra[j] % 32] != [b.net.style[i], b.net.queue[i], b.net.extra[i] % 32]: s += "path %s: %s and %s, " % [p, [a.net.style[j], a.net.queue[j], a.net.extra[j]], [b.net.style[i], b.net.queue[i], b.net.extra[i]]]
	if a.net.at.size() != b.net.at.size(): s += "%d and %d paths, " % [a.net.at.size(), b.net.at.size()]
	if str(a.decor) != str(b.decor): s += "%d and %d scenery, " % [a.decor.size(), b.decor.size()]
	if a.staff.map(func(q: Dictionary) -> int: return q.id) != b.staff.map(func(q: Dictionary) -> int: return q.id): s += "staff, "
	return s + "fee %s and %s, name %s and %s" % [a.fee, b.fee, a.title, b.title]
## After all that happened: is everything in the file? The park, the purse, and a track that is not finished.
func _saved() -> void:
	if not g.playing or g.co.visit or g.slot == "": return
	var a := g.park.entrance()
	var b := g.park.inside_gate()
	if a < 0 or b < 0 or g.park.net.field(b).far[a] >= 1 << 20: printerr("ERROR: nobody can come into the park any more")
	g.save(true)
	var c := Company.new()
	c.skew = g.co.skew
	c.unpack(Save.read(g.slot))
	if c.park().mark() != g.park.mark() or c.parks.keys() != g.co.parks.keys() or c.hammers != g.co.hammers or absf(c.cash - g.co.cash) > 0.01 or c.prints.size() != g.co.prints.size():
		printerr("ERROR: the save is not the park: %s %s, %d and %d rides, $%d and $%d, %d and %d hammers. %s" % [c.here, g.co.here, c.park().rides.size(), g.park.rides.size(), roundi(c.cash), roundi(g.co.cash), c.hammers, g.co.hammers, _apart(c.park(), g.park)])
	var t := g.tool as TrackTool
	if t and t._mine and t.list.size() > t.stations:
		if str(Save.info(g.slot).get("drafts", {}).get(t.key, {}).get("list", "")) != " ".join(t.list): printerr("ERROR: the track in hand is not saved")
		_count("unfinished tracks saved")
	_count("saves compared")

func _on_top(p: Vector2) -> Array: # what of the menus lies there and takes a tap
	return g.hud.find_children("*", "Control", true, false).filter(func(c: Control) -> bool: return c.is_visible_in_tree() and c.mouse_filter != Control.MOUSE_FILTER_IGNORE and Rect2(Vector2.ZERO, c.size).has_point(c.get_global_transform_with_canvas().affine_inverse() * p)).map(func(c: Control) -> String: return "%s %s" % [c.get_class(), c.get("text")])
## After all that happened: does a tap still open something? A game that no longer listens says nothing about it.
func _still_there() -> void:
	if not g.playing: return
	going = true
	for i in 900: # another park may be in the making
		if g.hud._busy == null: break
		await process_frame
	_saved()
	g.drop_tool()
	g.hud.close()
	if g.riding: g.stop_riding()
	if g.hud.hidden_: g.hud.hide_all(false)
	var was := root.size
	root.size = SIZES[R.randi() % 4]
	for i in 6: await process_frame
	g.hud.shut_modal() # news may come at any time
	var b: BaseButton = null
	for q: Button in g.hud.low.find_children("*", "Button", true, false): if _named(q, "Rides"): b = q
	if b: _tap(b.get_global_transform_with_canvas() * (b.size * 0.5))
	for i in 3: await process_frame
	if g.playing and g.hud.page == null: printerr("ERROR: a tap on Rides does nothing any more: button %s, modal %s, tool %s, busy %s" % [b, g.hud.modal, g.tool, g.hud._busy])
	else: _count("still listens")
	g.hud.close()
	for i in 2: await process_frame
	var then_ := []
	for i in 400: # and a ride or a guest in the middle of the screen? Once the view has come to rest: what is under a finger must not glide away before the tap
		then_ = [g.view.focus, g.view.tile, g.view.cam.global_position]
		await process_frame
		if then_ == [g.view.focus, g.view.tile, g.view.cam.global_position]: break
	for i in 30:
		if g.hud.modal: # it takes a picture until a question is really gone
			g.hud.shut_modal()
			await process_frame
		var p := Vector2(R.randf_range(0.3, 0.7), R.randf_range(0.35, 0.65)) * Vector2(root.size)
		var q := g.world.pick(p)
		if not (q.has("ride") or q.has("guest")): continue
		_tap(p)
		await process_frame
		if g.playing and g.hud.page == null and q.has("guest") and not g.world.pick(p).has("guest"): _count("a guest walked on")
		elif g.playing and g.hud.page == null and not _on_top(p).is_empty(): _count("a button lay on top")
		elif g.playing and g.hud.page == null:
			var how := "%s, fingers %s, down %s, riding %s, modal %s, tool %s, at %s of %s. There is now %s. It began at %s, moved %s, mouse %s, window %s, view %s, before %s" % [q, g._touch, g._down, g.riding, g.hud.modal, g.tool, p, root.size, g.world.pick(p), g._start, g._moved, g.mouse, g.view.win, [g.view.focus, g.view.tile, g.view.cam.global_position], then_]
			_tap(p); await process_frame
			printerr("ERROR: a tap in the park does nothing%s: %s" % [" any more" if g.hud.page == null else ", but the next one does", how])
		else: _count("the park still listens")
		break
	root.size = was
	going = false
func _named(b: Button, word: String) -> bool: return b.is_visible_in_tree() and (b.text == word or b.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == word))

# ---- one deed
func _deed() -> void:
	if g.hud.page: _count(g.hud.page.title, pages)
	if g.tool: _count(g.tool.get_script().get_global_name(), tools)
	var x := R.randf()
	if x < 0.62: _button()
	elif x < 0.80: _tap(_spot())
	elif x < 0.87: _drag()
	elif x < 0.93: _key()
	elif x < 0.95: _size()
	elif x < 0.97: _pinch()
	elif x < 0.985: g.hud.close()
	else: g.set_speed(R.randi_range(0, 3))
func _spot() -> Vector2: return Vector2(R.randf(), R.randf()) * Vector2(root.size)
func _button() -> void:
	var l: Array = root.find_children("*", "BaseButton", true, false).filter(func(b: BaseButton) -> bool: return b.is_visible_in_tree() and not b.disabled and not (b is Button and b.text in LEAVE))
	if l.is_empty(): return
	var b: BaseButton = l[R.randi() % l.size()]
	for i in 2: # rather one that was seldom pressed
		var c: BaseButton = l[R.randi() % l.size()]
		if buttons.get(_word(c), 0) < buttons.get(_word(b), 0): b = c
	var e := root.gui_get_focus_owner()
	if e is LineEdit: (e as LineEdit).text = NAMES[R.randi() % NAMES.size()]
	var q: Node = b.get_parent()
	while q and not q is ScrollContainer: q = q.get_parent()
	if q: (q as ScrollContainer).ensure_control_visible(b)
	if _word(b) == "✕" and R.randf() < 0.8: return # stay a while
	if g.hud.modal and g.hud.modal.is_ancestor_of(b) and R.randf() < 0.5: g.hud._asked -= 1000 # they have read the question
	_count(_word(b), buttons)
	_count("button")
	_tap(b.get_global_transform_with_canvas() * (b.size * 0.5))
func _word(b: BaseButton) -> String: # its words, without numbers. A picture button is known by its picture
	if not b is Button: return "?"
	var w := (b as Button).text.strip_edges()
	if w == "" or w == " ":
		var i := (b as Button).icon
		if i is AtlasTexture: return "pic %s" % (i as AtlasTexture).region.position
		var l := b.find_children("*", "Label", true, false)
		return "card " + str(l[0].text) if not l.is_empty() else "colour"
	for d in 10: w = w.replace(str(d), "")
	return w.replace(",", "").replace(".", "")
func _tap(p: Vector2) -> void:
	_count("tap")
	_point(p)
	_press(p, true)
	_press(p, false)
func _drag() -> void:
	_count("drag")
	var p := _spot()
	var to := p + Vector2(R.randf_range(-200, 200), R.randf_range(-200, 200))
	_point(p)
	_press(p, true)
	for i in 6:
		_move(p.lerp(to, (i + 1) / 6.0), (to - p) / 6.0)
		if i == 3 and R.randf() < 0.05:
			_count("another app came")
			g.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_press(to, false)
func _key() -> void:
	_count("key")
	var k: Key = [KEY_Q, KEY_E, KEY_R, KEY_ESCAPE, KEY_SPACE, KEY_EQUAL, KEY_MINUS, KEY_H, KEY_ENTER, KEY_BACKSPACE, KEY_DELETE, KEY_Z, KEY_UP, KEY_LEFT, KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0].pick_random()
	for on in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = on
		_send(e)
	if g.playing and g.hud.hidden_ and not g.riding: g.hud.hide_all(false)
func _size() -> void:
	_count("another screen size")
	root.size = SIZES[R.randi() % SIZES.size()]
func _pinch() -> void:
	_count("pinch")
	var m := _spot()
	for on in [true, false]:
		for i in 2: _touch(i, m + Vector2(40 - 80 * i, 0), on)
		if on: for j in 5: for i in 2: _slide(i, m + Vector2(40 - 80 * i, 0).rotated(j * 0.3) * (1.0 + j * R.randf_range(-0.1, 0.3)))
func _touch(i: int, p: Vector2, on: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = p
	e.pressed = on
	if not on and not going and R.randf() < 0.04: # a swipe home, or a call
		e.canceled = true
		_count("broken off")
	_send(e)
func _slide(i: int, p: Vector2, by := Vector2.ZERO) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = p
	e.relative = by
	_send(e)
func _point(p: Vector2) -> void: if not g.phone: _move(p, Vector2.ZERO, false)
func _move(p: Vector2, by: Vector2, held := true) -> void:
	if g.phone:
		_slide(0, p, by)
		return
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	e.relative = by
	if held: e.button_mask = MOUSE_BUTTON_MASK_LEFT
	_send(e)
func _press(p: Vector2, on: bool) -> void:
	if g.phone:
		_touch(0, p, on)
		return
	var e := InputEventMouseButton.new()
	e.position = p
	e.global_position = p
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = on
	if on: e.button_mask = MOUSE_BUTTON_MASK_LEFT
	_send(e)

func _end() -> void:
	done.merge(tools)
	print("done: ", JSON.stringify(done).replace(":", ": "))
	print("pages: %d %s" % [pages.size(), pages.keys()])
	print("buttons: ", JSON.stringify(buttons).replace(":", ": "))
	print("taps ended well")

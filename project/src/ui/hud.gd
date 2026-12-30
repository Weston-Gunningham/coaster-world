class_name Hud
extends CanvasLayer
## Everything that lies over the park: money and stars at the top, the building buttons at the bottom, one sheet for pages, short messages, and labels
## that float above rides.

var g: Game
var root := Control.new()
var k := 2                          # screen pixels for each menu pixel
var W := 640.0
var H := 360.0
var tall_ := false                  # a phone held upright
var top := UI.row(3)
var right := UI.row(3)
var goals := UI.col(2)
var low := PanelContainer.new()     # building buttons, or the bar of the tool in hand
var sheet := PanelContainer.new()
var page: Page = null
var stack: Array[Callable] = []     # how to make the pages underneath
var floats := Floats.new()
var friends := Friends.new()        # the other players in the park
var toasts := UI.col(3)
var dim := ColorRect.new()
var modal: Control = null
var _asking: Array[Page] = []       # pages that were put away while their question was open
var _body := UI.Scroller.new()
var _title: Label
var _back: Button
var _t := 0.0
var _low := Vector2.ZERO
var _live: Array[Callable] = []
var _goal_key := ""
var hidden_ := false
var seat_bar: SeatBar = null
var _later: Array[Callable] = []     # boxes that came up during a ride wait until we are back

const BUTTONS := [["rides", "tb_rides", "Rides"], ["coasters", "tb_coasters", "Coasters"], ["water", "tb_water", "Water"], ["shops", "tb_shops", "Stalls"], ["paths", "t_pathy", "Paths"], ["scenery", "tb_scenery", "Scenery"], ["land", "t_raise", "Land"], ["clear", "t_clear", "Clear"], ["lab", "i_idea", "Ideas"], ["park", "t_gate", "Park"]]

func setup(game: Game) -> Hud:
	g = game
	layer = 10
	add_child(root)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	floats.g = g
	floats.hud = self
	friends.setup(g, self)
	for n in [floats, goals, friends, top, right, low, friends.row, friends.signs, sheet, friends.card, toasts, dim]: root.add_child(n)
	dim.color = Color(0.08, 0.07, 0.16, 0.55)
	dim.visible = false
	sheet.add_theme_stylebox_override("panel", UI.box("panel", 7, 6, 5, 8))
	sheet.visible = false
	var v := UI.col(4)
	var h := UI.row(4)
	_back = UI.button("◀", "paper", back)
	_title = UI.text("", "bold", UI.CREAM)
	var ribbon := UI.inside("ribbon", _title, 11, 3, 11, 5)
	UI.put(h, [_back, ribbon, UI.spring(), UI.button("✕", "paper", close)])
	UI.put(v, [h, _body])
	sheet.add_child(v)
	low.add_theme_stylebox_override("panel", UI.box("panel", 5, 4, 5, 6))
	toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_make_top()
	return self

func fit(size: Vector2) -> void:
	var small := minf(size.x, size.y)
	var auto := maxi(1, int(minf(size.x / 480.0, size.y / 262.0))) if size.x >= size.y else maxi(1, int(minf(size.x / 270.0, size.y / 430.0)))
	if not g.phone and size.x >= size.y: auto = maxi(1, int(minf(size.x / 630.0, size.y / 350.0)))
	k = clampi(auto + int(g.set_.get("big", 0)), 1, 8)
	if small / k < 170: k = maxi(1, int(small / 170.0))
	transform = Transform2D(0.0, Vector2(k, k), 0.0, Vector2.ZERO)
	W = floorf(size.x / k)
	H = floorf(size.y / k)
	tall_ = H > W
	root.size = Vector2(W, H)
	dim.size = root.size
	floats.size = root.size
	friends.size = root.size
	if low.get_child_count() > 0: tool_bar() # the buttons stand in one row or in two
	_place()
	if page: _reopen()

func _safe() -> Vector4: return g.safe / k      # rounded corners and camera holes: left, top, right, bottom
func _place() -> void:
	var s := _safe()
	top.position = Vector2(4 + s.x, 3 + s.y)
	var rw := right.get_combined_minimum_size().x
	right.size = Vector2(rw, 0)
	right.position = Vector2(W - rw - 4 - s.z, 3 + s.y + (20 if tall_ else 0))
	goals.position = Vector2(4 + s.x, 24 + s.y + (21 if tall_ else 0))
	goals.size.x = 0
	dim.size = root.size
	var all: Array = low.get_child(0).get_children() if g.tool == null and not tall_ and low.get_child_count() > 0 else []
	if not all.is_empty() and all[0].has_meta("least"): # the building buttons share the row with an open page
		var need := 0.0
		for b in all: need += b.get_meta("least")
		var room := W - s.x - s.z - (sheet_wide() + 4.0 if sheet.visible else 0.0) - 18.0 - all.size() * 2.0
		var more := clampf(floorf((room - need) / all.size()), 0.0, 16.0)
		for b in all: b.custom_minimum_size.x = b.get_meta("least") + more if more < 12.0 else 46.0
	low.reset_size()
	var m := low.get_combined_minimum_size()
	m.x = minf(m.x, W - 4)
	low.size = m
	_low = m
	var free := W - s.x - s.z - (sheet.size.x + 4 if sheet.visible and not tall_ else 0.0)
	low.position = Vector2(roundf(s.x + maxf(2, (free - m.x) * 0.5)), H - m.y - 1 - s.w)
	if sheet.visible:
		if tall_:
			var h := roundf(minf(H * 0.56, H - 60))
			sheet.position = Vector2(2, H - h - s.w)
			sheet.size = Vector2(W - 4, h)
		else:
			var w := sheet_wide()
			sheet.position = Vector2(W - w - 2 - s.z, 22 + s.y)
			sheet.size = Vector2(w, H - 24 - s.y - s.w)
	low.visible = not hidden_ and not (tall_ and sheet.visible)
	top.visible = not hidden_
	right.visible = not hidden_
	goals.visible = not hidden_ and not (tall_ and sheet.visible) and g.tool == null
	friends.place(s)
	_put_toasts()
	if seat_bar: seat_bar.place(root.size, s)
	if modal:
		modal.reset_size()
		modal.position = ((root.size - modal.size) * 0.5).round()
func _put_toasts() -> void: # at the top in the middle, but not over the goals
	var s := _safe()
	var to := W - 10.0 - s.z - (sheet.size.x if sheet.visible and not tall_ else 0.0)
	var from := 10.0 + s.x
	var y := 26.0 + s.y + (20.0 if tall_ else 0.0)
	var w := minf(to - from, 260.0)
	var x := (from + to - w) * 0.5
	if goals.visible and goals.get_child_count() > 0:
		var g_ := goals.get_combined_minimum_size()
		var beside := goals.position.x + g_.x + 5.0
		if tall_: y = goals.position.y + g_.y + 3.0
		elif to - beside >= 170.0:
			w = minf(to - beside, 260.0)
			x = maxf(x, beside)
			x = minf(x, to - w)
	toasts.size = Vector2(w, 0)
	toasts.position = Vector2(roundf(x), roundf(y))
func sheet_wide() -> float: return clampf(roundf(W * 0.36), 206, 262)

# ---- top of the screen
func _chip(pic: String, f: Callable, cb: Callable, tip := "") -> Button:
	var b := UI.button("", "paper", cb, pic, "bold")
	for s in ["normal", "hover", "pressed", "hover_pressed"]: b.add_theme_stylebox_override(s, UI.box("chip", 4, 3, 5, 1, 1.25 if s == "hover" else 1.0))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(c, UI.CREAM)
	b.tooltip_text = tip
	_live.append(func() -> void:
		var t: String = f.call()
		if b.text != t:
			b.text = t
			top.reset_size.call_deferred())
	return b
func _make_top() -> void:
	top.add_child(_chip("i_cash", func() -> String: return UiText.money(g.co.cash), func() -> void: open(func() -> Page: return Pages.Money.new()), "Money"))
	top.add_child(_chip("i_guest", func() -> String: return str(g.park.crowd.count), func() -> void: open(func() -> Page: return Pages.Folk.new()), "Guests in the park"))
	top.add_child(_chip("i_star", func() -> String: return "%.1f" % g.park.stars, func() -> void: open(func() -> Page: return Pages.ParkInfo.new()), "Park rating"))
	top.add_child(_chip("i_hammer", func() -> String: return str(g.co.hammers), func() -> void: open(func() -> Page: return Office.Goals.new()), "Golden hammers finish jobs at once"))
	top.add_child(_chip("i_crew", func() -> String: return "%d/%d" % [g.co.crews_busy(), g.co.crews] if not g.co.free else "free", func() -> void: open(func() -> Page: return Office.Crews.new()), "Building crews at work"))
	var sp := UI.row(0)
	for q in [["⏸", 0], ["▶", 1], ["⏩", 2]]:
		var b := UI.button(q[0], "dark", func() -> void: g.set_speed(q[1] if q[1] != 2 else (4 if g.speed == 2 else 2)), "", "text")
		b.custom_minimum_size = Vector2(20, 18)
		var was := [-1]
		_live.append(func() -> void:
			var on: bool = g.speed == q[1] or (q[1] == 2 and g.speed > 2)
			if was[0] != int(on):
				was[0] = int(on)
				UI.dress(b, "gold" if on else "dark")
			if q[1] == 2 and b.text != ("4" if g.speed == 4 else "") + "⏩": b.text = ("4" if g.speed == 4 else "") + "⏩")
		sp.add_child(b)
	right.add_child(sp)
	var spin := UI.button("↻", "paper", func() -> void: g.rotate_view(1))
	spin.custom_minimum_size = Vector2(21, 18)
	spin.tooltip_text = "Turn the view (Q and E)"
	right.add_child(spin)
	for q in [["t_map", func() -> Page: return Office.MapPage.new(), "Map"], ["i_link", func() -> Page: return Office.Share.new(), "Build together"], ["i_gear", func() -> Page: return Office.Menu.new(), "Menu"]]:
		var b := UI.button("", "paper", open.bind(q[1]), q[0])
		b.custom_minimum_size = Vector2(21, 18)
		b.tooltip_text = q[2]
		right.add_child(b)

# ---- bottom of the screen
func toolbar() -> void:
	for c in low.get_children():
		low.remove_child(c)
		c.queue_free()
	var per := 5 if tall_ else 10
	var grid := GridContainer.new()
	grid.columns = per
	for q in ["h_separation", "v_separation"]: grid.add_theme_constant_override(q, 2)
	var w := floorf((W - 16 - per * 2) / per) if tall_ else minf(46.0, floorf((W - 16 - per * 2) / per))
	for q in BUTTONS:
		var b := UI.button("", "paper", g.pick_tool.bind(q[0]))
		b.custom_minimum_size = Vector2(minf(w, 56), 36)
		var i := UI.icon(q[1])
		i.set_anchors_preset(Control.PRESET_FULL_RECT)
		i.offset_bottom = -12
		i.offset_top = 1
		var l := UI.mid(UI.text(q[2], "text"))
		l.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		l.offset_top = -13
		l.offset_bottom = -4
		b.add_child(i)
		b.add_child(l)
		b.set_meta("least", ceilf(UI.fonts.text.get_string_size(q[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x) + 7.0)
		grid.add_child(b)
	low.add_child(grid)
	_place.call_deferred()
## Shows what the tool in hand needs instead of the building buttons.
func tool_bar() -> void:
	for c in low.get_children():
		low.remove_child(c)
		c.queue_free()
	if g.tool == null:
		toolbar()
		return
	low.add_child(g.tool.bar())
	_place.call_deferred()

func hide_all(on: bool) -> void:
	hidden_ = on
	floats.visible = not on
	if on: close()
	_place()
## Sitting on a ride: nothing on screen but a way off.
func riding_bar(on: bool) -> void:
	hide_all(on)
	if seat_bar:
		seat_bar.queue_free()
		seat_bar = null
	if not on: return
	seat_bar = SeatBar.new().setup(g)
	root.add_child(seat_bar)
	_place.call_deferred()

# ---- pages
func open(make: Callable, fresh := true) -> void:
	if fresh: stack.clear()
	stack.append(make)
	_show()
func _put_away() -> void: # the page that is open
	if page == null: return
	page.gone()
	_body.remove_child(page)
	if modal: _asking.append(page) # it has asked something, and the answer goes to it
	else: page.queue_free()
	page = null
func _show() -> void:
	_put_away()
	page = stack[-1].call()
	var was := sheet.visible
	sheet.visible = true
	_place()
	_body.scroll_vertical = 0
	_body.add_child(page)
	page.open(g, (W - 28 if tall_ else sheet_wide() - 26))
	_title.text = page.title
	_back.visible = stack.size() > 1
	if not was and g.sound: g.sound.play("open")
	_place.call_deferred()
func _reopen() -> void:
	var keep := _body.scroll_vertical
	_show()
	_body.set_deferred("scroll_vertical", keep)
func retitle() -> void: if page: _title.text = page.title
func back() -> void:
	if stack.size() < 2:
		close()
		return
	stack.pop_back()
	_show()
func close() -> void:
	_put_away()
	stack.clear()
	sheet.visible = false
	g.world.mark([]) if g.tool == null else null
	_place()

# ---- messages
func toast(t: String, pic := "i_bell", col := "chip_light", secs := 3.4) -> void:
	if g.riding: return # news of the park can wait: they stand on the pages too
	for c in toasts.get_children():
		if c.get_meta("text", "") == t: return
	if toasts.get_child_count() > 2: toasts.get_child(0).queue_free()
	var h := UI.row(5)
	_put_toasts()
	var long := (UI.fonts.text as Font).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x > toasts.size.x - 34.0
	var l := UI.text(t, "text", UI.INK if col == "chip_light" else UI.CREAM, long)
	UI.put(h, [UI.icon(pic), l])
	var p := UI.inside(col, h, 6, 4, 6, 4)
	p.set_meta("text", t)
	for q: Control in [p, h] + h.get_children(): q.mouse_filter = Control.MOUSE_FILTER_IGNORE # a tap on it is meant for the park
	if not long: p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	toasts.add_child(p)
	p.modulate.a = 0.0
	var tw := p.create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.12)
	tw.tween_interval(secs)
	tw.tween_property(p, "modulate:a", 0.0, 0.3)
	tw.tween_callback(p.queue_free)

# ---- a box in the middle that wants an answer
var _asked := 0
func ask(title_: String, body: Control, buttons: Array, closable := true) -> void:
	if g.riding:
		_later.append(ask.bind(title_, body, buttons, closable))
		return
	shut_modal()
	_asked = Time.get_ticks_msec()
	var v := UI.col(6)
	v.custom_minimum_size.x = minf(W - 30, 220)
	var l := UI.text(title_, "bold", UI.CREAM)
	var rib := UI.inside("ribbon", l, 12, 3, 12, 5)
	rib.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(rib)
	v.add_child(body)
	var h := UI.row(4)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	for b in buttons: # [words, colour, what to do]
		h.add_child(UI.button(b[0], b[1], func() -> void:
			if Time.get_ticks_msec() - _asked < 350: return # the second half of a double tap on a ride: nobody has read the question yet
			shut_modal()
			if b.size() > 2 and (b[2] as Callable).is_valid(): b[2].call()))
	v.add_child(h)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.box("panel", 10, 8, 10, 10))
	p.add_child(v)
	modal = p
	root.add_child(p)
	dim.visible = true
	if closable: # a tap beside it says no
		dim.gui_input.connect(func(e: InputEvent) -> void:
			var up: bool = (e is InputEventScreenTouch or (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT)) and not e.pressed and not e.canceled
			if up and Time.get_ticks_msec() - _asked > 500: shut_modal()) # when the finger goes up, or the rest of the tap would hit the park. Not at once: that tap was meant for something else
	_place.call_deferred()
## Something takes a moment: a bar in the middle, and nothing else can be pressed. No words takes it away.
var _busy: Control = null
func busy(t: String, part := 0.0) -> void:
	if t == "":
		if _busy: _busy.queue_free()
		_busy = null
		return
	if _busy == null:
		_busy = Control.new()
		_busy.mouse_filter = Control.MOUSE_FILTER_STOP
		_busy.add_child(UI.inside("panel", UI.col(4), 12, 9, 12, 12))
		var v := _busy.get_child(0).get_child(0)
		var bar := UI.Meter.new("", 0.0, "green", 1.0)
		bar.custom_minimum_size.x = 130
		UI.put(v, [UI.mid(UI.text(t, "bold")), bar])
		root.add_child(_busy)
	_busy.move_to_front()
	_busy.size = root.size
	var p: Control = _busy.get_child(0)
	p.reset_size()
	p.position = ((root.size - p.size) * 0.5).round()
	(p.get_child(0).get_child(1) as UI.Meter).set_to(part)
func shut_modal() -> void:
	if modal:
		modal.queue_free()
		modal = null
	dim.visible = false
	for c in dim.gui_input.get_connections(): dim.gui_input.disconnect(c.callable)
	for p in _asking: p.queue_free()
	_asking.clear()
func sure(title_: String, words: String, yes: String, cb: Callable, col := "coral") -> void:
	ask(title_, UI.mid(UI.text(words, "text", UI.INK, true)), [["Keep it", "paper", Callable()], [yes, col, cb]])
## Asks for a few letters. Phones get their own box because the on-screen keyboard is unreliable inside a game.
func type_in(title_: String, was: String, cb: Callable, most := 24, buttons := []) -> void:
	if OS.has_feature("web") and g.phone:
		var r: Variant = JavaScriptBridge.eval("window.prompt(%s, %s)" % [JSON.stringify(title_), JSON.stringify(was)], true)
		if r != null and str(r) != "": cb.call(UiText.clean(str(r), most))
		return
	var e := LineEdit.new()
	e.text = was
	e.max_length = most
	e.add_theme_font_override("font", UI.fonts.bold)
	e.add_theme_font_size_override("font_size", 8)
	e.add_theme_color_override("font_color", UI.INK)
	e.add_theme_color_override("caret_color", UI.RED)
	for s in ["normal", "focus"]: e.add_theme_stylebox_override(s, UI.box("inset", 6, 5, 6, 5))
	ask(title_, e, buttons + [["Cancel", "paper", Callable()], ["Done", "green", func() -> void: cb.call(UiText.clean(e.text, most))]])
	e.text_submitted.connect(func(t: String) -> void:
		shut_modal()
		cb.call(UiText.clean(t, most)))
	_type_in.call_deferred(e.get_instance_id())
func _type_in(id: int) -> void:
	var e := instance_from_id(id) as LineEdit
	if e == null or not e.is_inside_tree(): return # closed again already
	e.grab_focus()
	e.select_all()

# ---- keeping up
func frame(dt: float) -> void:
	_t += dt
	floats.queue_redraw()
	friends.frame(dt)
	if not _later.is_empty() and not g.riding and modal == null: _later.pop_front().call()
	if low.visible and low.get_combined_minimum_size().y != _low.y: _place() # words that wrap find their height one frame late
	if _t < 0.2: return
	_t = 0.0
	if g.park == null: return # on the way to a shared park there is nothing to count yet
	for f in _live: f.call()
	if page: page.tick()
	_goals()
func _goals() -> void: # what to do next, in the corner
	if g.co.free or hidden_ or not g.playing: return
	var l := g.co.extras().filter(func(q: Dictionary) -> bool: return g.co.progress(q) >= q.n) + g.co.goals()
	var key := ""
	for q in l: key += "%s%d " % [q.id, mini(g.co.progress(q), q.n)]
	key += str(tall_) + str(g.set_.get("goals", true))
	if key == _goal_key: return
	_goal_key = key
	for c in goals.get_children():
		goals.remove_child(c)
		c.queue_free()
	if not g.set_.get("goals", true): return
	for i in mini(l.size(), 1 if tall_ else 3):
		var q: Dictionary = l[i]
		var n := mini(g.co.progress(q), q.n)
		if n >= q.n:
			var b := UI.button("%s  Collect!" % q.text, "green", g.act.bind({ a = "co", do = "goal", id = q.id }), "i_star", "text")
			b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			goals.add_child(b)
			continue
		var h := UI.row(4)
		UI.put(h, [UI.icon("i_flag"), UI.text(q.text, "text", UI.CREAM), UI.text("%d/%d" % [n, q.n], "text", Color("#f2bc52"))])
		var p := UI.inside("chip", h, 4, 2, 6, 2)
		p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		goals.add_child(p)
	goals.reset_size.call_deferred()
	_put_toasts.call_deferred()

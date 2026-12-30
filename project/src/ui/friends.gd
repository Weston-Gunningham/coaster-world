class_name Friends
extends Control
## The other players on the screen: the hand of each with their name and what they are doing, what they say, an arrow to whoever is out of sight,
## their names at the top, and the page about everybody who is here.

const SIGNS := [["wave", "i_wave", "Wave"], ["heart", "i_heart", "Send a heart"], ["wow", "i_wow", "Wow!"], ["look", "i_pin", "Show them a place"], ["say", "i_talk", "Say something (T)"]]
var g: Game
var hud: Hud
var row := UI.row(2)                 # their names at the top
var signs := UI.row(2)               # what one can send them
var card := PanelContainer.new()     # somebody asks us to ride along
var fresh := false                   # something has just come in
var area := Rect2()                  # the part of the park that nothing lies over
var _chips := {}                     # id -> their button at the top
var _arrows := {}                    # id -> the button at the rim that leads to them
var _key := ""
var _card_of := {}
var _ups: Array = []                 # signs that float up: [picture, where, age]
var _line := ""                      # what somebody says while we sit in a ride
var _line_col := Color.WHITE
var _line_left := 0.0
var _signs_left := 0.0
var _t := 0.0

func setup(game: Game, h: Hud) -> void:
	g = game
	hud = h
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	signs.visible = false
	card.visible = false
	card.add_theme_stylebox_override("panel", UI.box("panel", 8, 6, 8, 8))
	for q: Array in SIGNS:
		var b := UI.button("", "paper", send.bind(q[0]), q[1])
		b.custom_minimum_size = Vector2(25, 23)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.tooltip_text = q[2]
		b.set_meta("k", q[0])
		signs.add_child(b)
func send(k: String) -> void:
	_signs_left = 9.0
	match k:
		"look": g.others.point()
		"say": g.others.write()
		_: g.others.hail(k)
	if k in ["look", "say"]: _signs(false)
func _signs(on: bool) -> void:
	signs.visible = on and g.others.some() and not hud.hidden_
	_signs_left = 9.0
	for b: Button in signs.get_children(): b.visible = not g.net.seeing or b.get_meta("k") in ["wave", "heart", "wow"]
static func icon(k: String) -> String:
	for q: Array in SIGNS: if q[0] == k: return q[1]
	return "t_seat" if k == "ride" else "i_heart"
static func page() -> Page: return Together.new()

# ================================================================ where everything goes
func place(s: Vector4) -> void:
	var on := g.others.some() and not hud.hidden_
	row.visible = on
	if not on: signs.visible = false
	var from := Vector2(4 + s.x, hud.right.position.y) if hud.tall_ else Vector2(hud.top.position.x + hud.top.get_combined_minimum_size().x + 6, hud.top.position.y)
	_names(hud.right.position.x - from.x - 5)
	row.reset_size()
	row.position = from
	signs.reset_size()
	signs.position = Vector2(minf(from.x, hud.W - signs.get_combined_minimum_size().x - 4 - s.z), from.y + 21)
	var end := Vector2(hud.W - 3 - s.z, hud.H - 3 - s.w)
	if hud.sheet.visible:
		if hud.tall_: end.y = hud.sheet.position.y - 3
		else: end.x = hud.sheet.position.x - 3
	if hud.low.visible: end.y = minf(end.y, hud.low.position.y - 3)
	area.position = Vector2(3 + s.x, from.y + 21)
	area.end = end.max(area.position + Vector2(40, 40))
	if card.visible:
		card.reset_size()
		card.position = Vector2(roundf(area.position.x + (area.size.x - card.size.x) * 0.5), roundf(area.end.y - card.size.y - 4))
## Their names, as long as there is room: whole, the first word, a letter.
func _names(room: float) -> void:
	var l := g.others.friends
	var f: Font = UI.fonts.bold
	var how := 0
	while how < 2:
		var w := 24.0
		for q in l: w += f.get_string_size(_short(q.name, how), HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 26.0
		if w <= room: break
		how += 1
	var key := "%d " % how
	for q in l: key += "%d%s%s%s " % [q.id, q.name, q.away, g.others.watching == q]
	if key == _key: return
	_key = key
	for c in row.get_children():
		row.remove_child(c)
		c.queue_free()
	_chips.clear()
	if l.is_empty(): return
	for q in l:
		var b := UI.button(_short(q.name, how), "paper", hud.open.bind(page), "i_dot")
		for s in ["normal", "hover", "pressed", "hover_pressed"]: b.add_theme_stylebox_override(s, UI.box("chip", 4, 3, 5, 1, 1.25 if s == "hover" else 1.0))
		for s in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(s, Color("#ffeb9c") if g.others.watching == q else UI.CREAM)
		for s in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color", "icon_hover_pressed_color"]: b.add_theme_color_override(s, q.col)
		b.tooltip_text = q.name
		b.modulate.a = 0.6 if q.away else 1.0
		row.add_child(b)
		_chips[q.id] = b
	var more := UI.button("", "paper", func() -> void: _signs(not signs.visible), "i_talk")
	more.custom_minimum_size = Vector2(21, 18)
	more.tooltip_text = "Wave, show or say something"
	row.add_child(more)
static func _short(n: String, how: int) -> String: return n if how == 0 else (n.get_slice(" ", 0).left(9) if how == 1 else n.left(1))

# ================================================================ keeping up
func frame(dt: float) -> void:
	var o := g.others
	visible = g.playing and (o.some() or not _ups.is_empty()) and (g.riding or not hud.hidden_)
	if not visible:
		if row.visible or card.visible or not _arrows.is_empty(): _nobody()
		return
	_t += dt
	if _t > 0.2:
		_t = 0.0
		place(hud._safe())
	_signs_left -= dt
	if _signs_left <= 0.0: signs.visible = false
	_line_left -= dt
	for q: Array in _ups: q[2] += dt
	_ups = _ups.filter(func(q: Array) -> bool: return q[2] < 1.4)
	_ask_along()
	_lead_there()
	queue_redraw()
func _nobody() -> void:
	_names(0.0)
	row.visible = false
	signs.visible = false
	card.visible = false
	_card_of = {}
	for b: Button in _arrows.values(): b.queue_free()
	_arrows.clear()
	_line_left = 0.0
func in_sight(f: Others.Friend) -> bool: return visible and not g.riding and f.at != Vector3.INF and area.has_point(_spot(f.at))
func _spot(p: Vector3) -> Vector2: return (g.view.to_screen(p) / hud.k).round()
## Says it on the screen for somebody whose hand cannot be seen.
func tell(f: Others.Friend, t: String, k: String) -> void:
	var s := "%s: %s" % [f.name, t] if k == "say" else "%s %s." % [f.name, t]
	if g.riding:
		_line = s
		_line_col = f.col
		_line_left = 6.0
	else: hud.toast(s, icon(k), "chip_light", 4.5)
## Our own sign goes up from the buttons, so that one sees that it is out.
func ours(k: String) -> void:
	var at := signs.position + Vector2(12 + 27 * maxi(0, SIGNS.map(func(q: Array) -> String: return q[0]).find(k)), 4) if signs.visible else Vector2(size.x * 0.5, size.y * 0.7)
	_ups.append([icon(k), at, 0.0])
func _ask_along() -> void: # the question whether we ride with them
	var q := g.others.invite
	var due := not q.is_empty() and not g.riding and not hud.hidden_
	if due == card.visible and (not due or is_same(q, _card_of)): return
	_card_of = q
	for c in card.get_children():
		card.remove_child(c)
		c.queue_free()
	card.visible = due
	if not due: return
	var v := UI.col(5)
	v.add_child(UI.mid(UI.text("%s would like to ride %s with you." % [q.f.name, g.park.rides[q.r].title], "text", UI.INK)))
	var h := UI.row(4)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	UI.put(h, [UI.button("Not now", "paper", func() -> void: g.others.invite = {}), UI.button("Ride along", "green", func() -> void: g.others.ride_with(g.world.rides.get(q.r)), "t_seat")])
	v.add_child(h)
	card.add_child(v)
	place.call_deferred(hud._safe())
## Buttons at the rim for those who are out of sight.
func _lead_there() -> void:
	var seen := {}
	if not g.riding and not hud.modal:
		var taken: Array[Rect2] = []
		if card.visible: taken.append(Rect2(card.position, card.size))
		if hud.goals.visible: for c: Control in hud.goals.get_children(): taken.append(Rect2(hud.goals.position + c.position, c.size))
		for f in g.others.friends:
			if f.at == Vector3.INF or f.away: continue
			var p := _spot(f.at)
			if area.has_point(p): continue
			seen[f.id] = true
			var b: Button = _arrows.get(f.id)
			if b == null:
				b = UI.button(_short(f.name, 1), "paper", g.others.go.bind(f), "", "text")
				for s in ["normal", "hover", "pressed", "hover_pressed"]: b.add_theme_stylebox_override(s, UI.box("chip", 5, 3, 5, 2, 1.25 if s == "hover" else 1.0))
				for s in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(s, UI.CREAM)
				b.tooltip_text = "Go to %s" % f.name
				add_child(b)
				_arrows[f.id] = b
			b.reset_size()
			var room := area.grow(-7)
			var r := Rect2((p - b.size * 0.5).clamp(room.position, room.end - b.size).round(), b.size)
			for q in taken: if r.intersects(q): r.position.y = q.end.y + 3 if q.end.y + 3 + r.size.y < room.end.y else q.position.y - r.size.y - 3 # beside each other
			taken.append(r)
			b.position = r.position
	for id: int in _arrows.keys():
		if seen.has(id): continue
		_arrows[id].queue_free()
		_arrows.erase(id)

# ================================================================ drawing
func _draw() -> void:
	if g.park == null: return
	if g.riding:
		if _line_left > 0.0: _bubble(Vector2(roundf(size.x * 0.5), 84.0), _line, _line_col, minf(1.0, _line_left * 2.0), false)
		return
	for q: Dictionary in g.others.pins: _pin(q)
	for f in g.others.friends:
		if f.at == Vector3.INF: continue
		var p := _spot(f.at)
		if _arrows.has(f.id): _arrow(_arrows[f.id], p, f)
		if area.has_point(p): _hand(f, p)
	for q: Array in _ups: _sign(q[0], q[1], q[2])
func _hand(f: Others.Friend, p: Vector2) -> void:
	var a := 0.45 if f.away else 1.0
	var rides := g.others.ride_of(f) != null
	if not rides: draw_texture(UI.tex("t_point"), p - Vector2(4, 0), Color(f.col.lightened(0.15), a))
	var bold: Font = UI.fonts.bold
	var small: Font = UI.fonts.text
	var t := g.others.words(f)
	var w := maxf(bold.get_string_size(f.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x, small.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x) + 14.0
	var at := p + (Vector2(-w * 0.5, -32) if rides else Vector2(8, 11))
	if not rides and at.x + w > area.end.x: at.x = p.x - w - 2
	at = at.round().clamp(area.position, (area.end - Vector2(w, 23)).max(area.position))
	draw_style_box(UI.box("chip", 4, 3, 5, 1), Rect2(at, Vector2(w, 23)))
	draw_rect(Rect2(at + Vector2(3, 4), Vector2(2, 14)), f.col)
	draw_string(bold, at + Vector2(8, 10), f.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(UI.CREAM, a))
	draw_string(small, at + Vector2(8, 19), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(Color("#f2bc52"), a))
	if f.says_left > 0.0: _bubble(Vector2(p.x, minf(p.y, at.y) - 4.0), f.says, f.col, minf(1.0, f.says_left * 2.0))
	if f.sign_age < 1.8: _sign(icon(f.sign), p + Vector2(2, -6), f.sign_age * 0.8)
func _bubble(p: Vector2, t: String, c: Color, a: float, tail := true) -> void: # it stands on this point
	var f: Font = UI.fonts.bold
	var one := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	var w := minf(one + 1.0, minf(130.0, area.size.x - 14.0))
	var s := f.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, w, 8, -1)
	var r := Rect2(Vector2(p.x - (s.x + 14.0) * 0.5, p.y - s.y - 13.0).round(), Vector2(s.x + 14.0, s.y + 8.0).round())
	r.position = r.position.clamp(area.position, (area.end - r.size).max(area.position)) if tail else r.position
	draw_set_transform(Vector2.ZERO)
	draw_style_box(UI.box("chip_light", 5, 4, 5, 4), r)
	if tail: draw_colored_polygon(PackedVector2Array([Vector2(p.x - 3, r.end.y - 1), Vector2(p.x + 3, r.end.y - 1), Vector2(p.x, r.end.y + 4)]), UI.CREAM)
	draw_rect(Rect2(r.position + Vector2(3, 3), Vector2(2, r.size.y - 7)), Color(c, a))
	draw_multiline_string(f, r.position + Vector2(9, 3 + f.get_ascent(8)), t, HORIZONTAL_ALIGNMENT_LEFT, w, 8, -1, Color(UI.INK, a))
func _sign(pic: String, p: Vector2, age: float) -> void:
	var t := UI.tex(pic)
	var s := t.get_size() * 2.0
	var a := clampf((1.4 - age) * 2.5, 0.0, 1.0)
	draw_texture_rect(t, Rect2((p - Vector2(s.x * 0.5 - sin(age * 9.0) * 3.0, s.y + age * 26.0)).round(), s), false, Color(1, 1, 1, a))
func _pin(q: Dictionary) -> void:
	var p := _spot(q.p)
	var room := area.grow(-8)
	var there := area.has_point(p)
	if not there: p = p.clamp(room.position, room.end)
	var t := UI.tex("i_pin")
	var up := absf(sin(float(q.left) * 5.0)) * 5.0
	draw_texture_rect(t, Rect2((p - Vector2(t.get_width(), t.get_height() * 2.0 + up)).round(), t.get_size() * 2.0), false, Color(q.col, minf(1.0, q.left)))
	if q.w != "" and there: _bubble(p - Vector2(0, 30), "%s: look here!" % q.w, q.col, 1.0)
func _arrow(b: Button, p: Vector2, f: Others.Friend) -> void:
	var r := Rect2(b.position, b.size)
	var c := r.get_center()
	var d := (p - c).normalized()
	var out := minf((r.size.x * 0.5 + 1.0) / maxf(absf(d.x), 0.001), (r.size.y * 0.5 + 1.0) / maxf(absf(d.y), 0.001))
	var e := c + d * out
	var n := d.orthogonal() * 5.0
	var tri := PackedVector2Array([e + d * 7.0, e + n, e - n])
	draw_colored_polygon(tri, f.col)
	draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), UI.INK, 1.0)

# ================================================================ the page about everybody who is here
class Together:
	extends Page
	func _init() -> void:
		super()
		title = "Together"
	func make() -> void:
		var o := g.others
		var was := o.news
		lives.append(func() -> void: if o.news != was and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): rebuild.call_deferred()) # never under a finger
		if not o.some():
			say("Nobody else is here just now. Send somebody the link, and you see everything they do while you build together.")
			add(UI.wide(UI.button("To the link", "green", g.hud.open.bind(func() -> Page: return Office.Share.new()), "i_link")))
		for f in o.friends: _friend(f)
		if o.some():
			add(UI.head("Tell them something"))
			var h := UI.row(3)
			for q: Array in SIGNS:
				if g.net.seeing and not q[0] in ["wave", "heart", "wow"]: continue
				var b := UI.wide(UI.button("", "paper", g.hud.friends.send.bind(q[0]), q[1])) as Button
				b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
				b.custom_minimum_size.y = 23
				b.tooltip_text = q[2]
				h.add_child(b)
			add(h)
			if not g.net.seeing:
				var l := UI.flow(3)
				for t: String in Others.PHRASES: l.add_child(UI.button(t, "paper", o.say.bind(t), "", "text"))
				add(l)
		if not o.talk.is_empty():
			var v := UI.col(2)
			for m: Dictionary in o.talk.slice(-7):
				var h := UI.row(4)
				var c := ColorRect.new()
				c.color = Others.colour(m.f)
				c.custom_minimum_size = Vector2(2, 8)
				c.mouse_filter = Control.MOUSE_FILTER_IGNORE
				UI.put(h, [c, UI.text("%s: %s" % [m.w if m.f != g.net._me else "You", m.s], "text", UI.INK, true)])
				v.add_child(h)
			add(UI.inside("inset", v, 6, 5, 6, 5))
		if not o.deeds.is_empty():
			add(UI.head("What the others have done"))
			for i in mini(8, o.deeds.size()):
				var q: Dictionary = o.deeds[-1 - i]
				var h := UI.row(4)
				h.add_child(UI.text("%s %s%s." % [q.w, q.t, "" if q.n < 2 else ", %d times" % q.n], "text", UI.INK, true))
				if q.p != Vector3.INF: h.add_child(UI.button("Go there", "paper", _go.bind(q.p), "", "text"))
				add(h)
		if g.net.seeing: return
		add(UI.head("You"))
		var y := UI.row(6)
		var n := UI.col(3)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var b := UI.flow(3)
		UI.put(b, [UI.button("Look different", "paper", func() -> void:
			o.change_look()
			rebuild(), "", "text"), UI.button("Change name", "paper", Office.Share.name_me.bind(self), "i_pen", "text")])
		UI.put(n, [UI.text(str(g.set_.get("name", "Guest")), "bold"), b])
		UI.put(y, [UI.Face.new(o.mine()), n])
		add(y)
		say("This is how the others see you on a ride.")
	func _go(p: Vector3) -> void:
		g.others.watching = null
		g.view.zoom = maxi(g.view.zoom, 3)
		g.go_to(p)
	func _friend(f: Others.Friend) -> void:
		var o := g.others
		var h := UI.row(6)
		var v := UI.col(2)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var t := UI.row(4)
		var c := ColorRect.new()
		c.color = f.col
		c.custom_minimum_size = Vector2(8, 8)
		c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.put(t, [c, UI.called(f.name, 120.0)])
		UI.put(v, [t, live_text(UI.text("", "text", UI.SOFT, true), o.words.bind(f))])
		UI.put(h, [UI.Face.new(f.look), v])
		var all := UI.col(4)
		all.add_child(h)
		var b := UI.flow(3)
		b.add_child(UI.button("Go there", "paper", o.go.bind(f), "", "text"))
		b.add_child(UI.button("Watch", "gold" if o.watching == f else "paper", o.watch.bind(f), "i_eye", "text"))
		if o.ride_of(f): b.add_child(UI.button("Ride along", "green", func() -> void: o.ride_with(o.ride_of(f)), "t_seat", "text"))
		all.add_child(b)
		add(UI.inside("inset", all, 6, 5, 6, 6))

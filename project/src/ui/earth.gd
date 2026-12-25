class_name Earth
extends RefCounted
## The pages about lakes and hills: which shapes there are, and one that somebody has built.

const NAME := { lake = "Lakes", hill = "Hills" }

## The card that leads to them.
static func door(g: Game, kind: String) -> Control:
	var v := UI.col(1)
	v.add_child(UI.text("Lakes" if kind == "lake" else "Hills", "bold"))
	v.add_child(UI.text("Build your own lake, as big and in whatever shape you like." if kind == "lake" else "Pile up a hill for the view, or for a coaster to run around.", "text", UI.SOFT, true))
	return card("kidney" if kind == "lake" else "twins", v, func() -> void: g.hud.open(func() -> Page: return Shapes.new(kind), false), 58)
static func card(shape: String, inside: Control, cb: Callable, tall := 56) -> Button:
	var b := Pages.card("", inside, cb, tall)
	var pic := TextureRect.new()
	pic.texture = picture(shape)
	pic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	pic.custom_minimum_size.x = W + 4
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.get_child(0).add_child(pic)
	b.get_child(0).move_child(pic, 0)
	return b

class Shapes extends Page:
	var kind := "lake"
	func _init(k: String) -> void:
		super()
		kind = k
		title = NAME[k]
	func make() -> void:
		if g.park.land.recipe != Land.FLAT_LAND:
			say("Lakes and hills are building projects for flat land. This park still has the hills it was made with.")
			if not g.co.visit:
				say("Your crews can make it flat and dry, for free. Everything you built stays, and so does a copy of the park as it is now.")
				add(UI.wide(UI.button("Make it flat", "teal", g.flatten, "t_level")))
			return
		say("A crew digs it out and the water comes by itself. It goes round your rides, and a path across it becomes a bridge." if kind == "lake" else "A crew piles it up. It leaves room for rides and paths, and you can build on top.")
		var begun: bool = DigTool.kept.has("%s %s" % [g.park.id, kind])
		add(UI.wide(UI.button("Go on with your drawing" if begun else "Draw your own", "green", g.take_tool.bind(func() -> Tool: return DigTool.new(kind)), "i_pen", "big" if room > 230 and not begun else "bold")))
		add(UI.head("Ready-made shapes"))
		for k: String in Dig.SHAPES:
			var s: Dictionary = Dig.SHAPES[k]
			if s.kind != kind: continue
			var v := UI.col(2)
			v.add_child(UI.text(s.name, "bold"))
			var w := _work(k)
			v.add_child(Pages.cost_row(g, w[0], w[1] * g.co.pace()))
			v.add_child(UI.text("Any size you like", "text", UI.SOFT))
			add(Earth.card(k, v, g.take_tool.bind(func() -> Tool: return DigTool.new(kind, k))))
		var mine := g.park.digs.values().filter(func(d: Dig) -> bool: return d.kind == kind)
		if mine.is_empty(): return
		add(UI.head("In this park"))
		for d: Dig in mine:
			var h := UI.row(3)
			UI.put(h, [UI.wide(UI.button(d.title, "paper", func() -> void: g.hud.open(func() -> Page: return Info.new(d), false), "t_" + kind, "text")), UI.button("", "paper", func() -> void: g.go_to(d.middle()), "i_eye")])
			add(h)
	static var _known := {}
	static func _work(k: String) -> Array:
		if not _known.has(k): _known[k] = Dig.work({}, Dig.alone(k), true)
		return _known[k]

class Info extends Page:
	var d: Dig
	func _init(dig: Dig) -> void:
		super()
		d = dig
		title = dig.title
	func make() -> void:
		if not g.park.digs.has(d.id):
			say("It is gone.")
			return
		var was := d.job
		lives.append(func() -> void: if d.job != was or not g.park.digs.has(d.id): rebuild.call_deferred())
		var lake := d.kind == "lake"
		var h := UI.row(6)
		var v := UI.col(3)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(UI.text(("The crew is digging." if lake else "The crew is piling it up.") if d.job == "new" else ("The crew changes its shape." if d.job == "more" else ("A lake" if lake else "A hill")), "bold", UI.INK, true))
		var b := UI.row(2)
		UI.put(b, [UI.button("", "paper", func() -> void: g.hud.type_in("New name", d.title, func(t: String) -> void:
			g.act({ a = "name", id = d.id, n = t })
			title = d.title
			if not is_inside_tree(): rebuild()
			g.hud.retitle()), "i_pen"), UI.button("", "paper", func() -> void: g.go_to(d.middle()), "i_eye")])
		v.add_child(b)
		UI.put(h, [UI.icon("t_" + d.kind), v])
		add(h)
		if d.job != "":
			var m := UI.Meter.new("", 0.0, "gold", 1.0)
			add(m)
			var hurry := UI.wide(UI.button("", "gold", func() -> void: if g.act({ a = "hurry", id = d.id }): g.sound.play("hammer") if g.sound else null, "i_hammer"))
			live(func() -> void:
				var left := d.left(g.park.now())
				m.set_to(d.progress(g.park.now()), UiText.time(left))
				hurry.text = "Finish now: %s" % UiText.plural(g.park.hammers(left), "hammer"))
			add(hurry)
			say("You have %s. Goals pay out more." % UiText.plural(g.co.hammers, "golden hammer"))
			add(UI.wide(UI.button("Stop building", "paper", ClearTool.remove_dig.bind(g, d), "i_bin", "text")))
			return
		var most := 0
		for i: int in d.bed: most = maxi(most, absi(int(d.bed[i]) - Land.GROUND))
		add(UI.pair("Size", UI.text(UiText.plural(d.size(), "tile"), "text")))
		add(UI.pair("Deepest" if lake else "Highest", UI.text("%d m" % (most * 2), "text")))
		add(UI.pair("Spent on it", UI.text(UiText.money(d.spent), "text")))
		say("Guests love to walk beside water. Paths near it put them in a better mood, and swans can live here." if lake else "Guests like the view. Paths near it put them in a better mood.")
		add(UI.wide(UI.button("Change its shape", "teal", g.take_tool.bind(func() -> Tool: return DigTool.new(d.kind, "", d)), "i_pen")))
		add(UI.wide(UI.button("Fill it in" if lake else "Take it away", "paper", ClearTool.remove_dig.bind(g, d), "i_bin", "text")))

# ================================================================ little pictures of the shapes
const W := 58
const H := 42
static var _shots := {}
const GREENS := ["#3f7d3c", "#56994a", "#74b957", "#9bd86c", "#c3ec8a"]
const STONES := ["#4c485e", "#6b677d", "#8f8ba0", "#b9b5c5", "#dcdae4"]
const EARTHS := ["#6f4434", "#8a5a3c", "#a5704a", "#c08a5c", "#d8a874"]
## How high a hill is at a spot of its picture, in pixels.
static func _rise(s: Dictionary, q: Vector2) -> float:
	var o := 0.0
	for c: Array in s.of:
		var t := 1.0 - q.distance_to(Vector2(c[0], c[1])) / float(c[2])
		if c.size() > 3: o *= clampf(-t * float(c[2]) * 4.5, 0.0, 1.0) if t < 0.0 else 0.0
		elif t > 0.0:
			match s.style:
				"round": o = sqrt(o * o + pow(float(c[2]) * 21.0 * (1.0 - (1.0 - t) * (1.0 - t)), 2.0))
				"rock": o = maxf(o, minf(1.0, t * 1.15) * float(c[2]) * float(s.top) * 2.6)
				"table": o = maxf(o, 13.0 * minf(1.0, t * 7.0))
	return o
static func _pile(im: Image, s: Dictionary, mid: Vector2, half: Vector2) -> void: # a hill, lit from the left, painted from the back to the front
	var up := PackedFloat32Array()
	up.resize(W * H)
	for y in H:
		for x in W:
			var o := _rise(s, (Vector2(x, y) - mid) / half)
			if o > 1.0 and s.style == "rock": o += float(Dig.dice(x / 4, y / 3) % 7) * 0.55 - 1.5
			up[y * W + x] = maxf(0.0, o)
	var mine := PackedByteArray()
	mine.resize(W * H)
	for y in range(1, H - 1):
		for x in range(1, W - 1):
			var i := y * W + x
			if up[i] < 0.6: continue
			var n := Vector3(up[i - 1] - up[i + 1], (up[i - W] - up[i + W]) * 0.5, 1.6).normalized()
			var lit := clampf(n.dot(Vector3(-0.72, -0.12, 0.62)) * 0.5 + 0.42, 0.0, 0.999)
			var step := clampi(int(lit * 5.0 + (0.3 if (x + y) % 2 else -0.1)), 0, 4)
			var top := y - int(up[i])
			for v in range(maxi(0, top), y + 1):
				var of: Array = STONES if s.style == "rock" else GREENS
				if s.style == "table" and (v > top + 1 or up[i] < 12.5):
					of = EARTHS
					step = (2 if (y - v) % 5 != 2 else 1) - (1 if n.x > 0.4 else 0)
				var c := Color(of[step])
				if s.style == "rock" and up[i] > 20.0 and v <= top + 1: c = Color("#ffffff") if step > 1 else Color("#c9d3ea")
				if s.style == "rock" and up[i] < 4.0: c = Color(GREENS[clampi(step, 0, 3)])
				im.set_pixel(x, v, c)
				mine[v * W + x] = 1
	for x in range(1, W - 1): # a dark line where it ends against what lies behind
		for y in range(1, H - 1): if mine[y * W + x] and not mine[(y - 1) * W + x]: im.set_pixel(x, y, Color("#2f5a3a") if s.style != "rock" else Color("#3a3550"))
static func picture(k: String) -> Texture2D:
	if _shots.has(k): return _shots[k]
	var s: Dictionary = Dig.SHAPES[k]
	var lake: bool = s.kind == "lake"
	var im := Image.create_empty(W, H, false, Image.FORMAT_RGBA8)
	var mid := Vector2(W * 0.5 - 0.5, H * (0.44 if lake else 0.58))
	var half := Vector2(W * 0.43, W * 0.215) # one looks at it from the side
	if s.of.is_empty(): half = Vector2(W * 0.45, W * 0.27)
	# how far each spot is from the edge
	var far := PackedFloat32Array()
	far.resize(W * H)
	for y in H: for x in W: far[y * W + x] = 99.0 if Dig._in(s.of, (Vector2(x, y) - mid) / half) else 0.0
	for back in 2:
		for n in W * H:
			var i := n if back == 0 else W * H - 1 - n
			var x := i % W
			var y := i / W
			if far[i] == 0.0: continue
			var e := -1 if back == 0 else 1
			var a := far[i - e * -1] if x + e >= 0 and x + e < W else 0.0
			var b := far[i + e * W] if y + e >= 0 and y + e < H else 0.0
			far[i] = minf(far[i], minf(a + 1.0, b + 2.0))
	# the lawn it lies in
	var lawn := Vector2(W * 0.5, W * 0.29)
	for y in H:
		for x in W:
			var q := (Vector2(x, y) - mid) / lawn
			var on := absf(q.x) ** 2.6 + absf(q.y) ** 2.6
			if on <= 1.0: im.set_pixel(x, y, Color("#8fcf62") if (x * 7 + y * 13) % 11 else Color("#79b955"))
			for d in 4: if on > 1.0 and absf(q.x) ** 2.6 + absf((y - d - 1 - mid.y) / lawn.y) ** 2.6 <= 1.0 and im.get_pixel(x, y).a == 0.0: im.set_pixel(x, y, [Color("#5c8f3f"), Color("#a5704a"), Color("#8a5a3c"), Color("#3a3550")][d])
	if lake:
		for y in H:
			for x in W:
				var f := far[y * W + x]
				if f <= 0.0: continue
				var c := Color("#e9cf94") if f <= 1.0 else (Color("#d5f3f0") if f <= 2.0 else (Color("#62bfdc") if f <= 5.0 else (Color("#4a9fd4") if f <= 9.0 else Color("#3a7cc0"))))
				if f > 3.0 and (x * 5 + y * 23) % 37 == 0: c = Color("#d5f3f0")
				im.set_pixel(x, y, c)
	else: _pile(im, s, mid, half)
	_shots[k] = ImageTexture.create_from_image(im)
	return _shots[k]

class_name LandTool
extends Tool
## Buying plots, raising and lowering ground, painting it, and filling hollows with water.

const SIZES := [1, 2, 3, 5, 8]
const SOIL := ["Grass", "Sand", "Dirt", "Rock", "Snow", "Clover", "Paving", "Tiles"]
var mode := "buy"
var act_ := 1                  # +1 up, -1 down, 0 level
var n := 3
var soil := 0
var fill := true
var plot := -1                 # the plot picked to buy
var _at := Vector2i(-1, -1)
var _done := {}
var _level := 0
var _hold := 0.0
var _down := false
var _note: Label
var _buy: Button

func _init(m := "buy") -> void: mode = m
func begun() -> void:
	RenderingServer.global_shader_parameter_set("grid", 1.0)
	_mode(mode)
func stop() -> void:
	RenderingServer.global_shader_parameter_set("grid", 0.0)
	g.hud.floats.notes = []
	g.world.mark([])
func _dig(k: String) -> void: g.hud.open(func() -> Page: return Earth.Shapes.new(k))
func _mode(m: String) -> void:
	mode = m
	grabs = m != "buy"
	plot = -1
	g.hud.floats.notes = []
	g.world.mark([])
	if m == "buy":
		if g.view.zoom > 2:
			g.view.zoom = 2
		_sale()
	else: g.hint("land")
	g.hud.tool_bar()

func work() -> Array: return ["land", mode]
func held() -> Dictionary:
	if mode == "buy": return { k = "plot", p = plot } if plot >= 0 else {}
	return { k = "area", x = _at.x - (_size() - 1) / 2, y = _at.y - (_size() - 1) / 2, n = _size() } if _at.x >= 0 and (g.mouse or _down) else {}

# ---- plots for sale
func _sale() -> void:
	var l := []
	var marks := []
	for p in Land.PN * Land.PN:
		if g.park.land.own[p] == 1 or not g.park.plot_joined(p): continue
		var x := (p % Land.PN) * Land.PLOT
		var y := (p / Land.PN) * Land.PLOT
		var on := p == plot
		var c := g.park.plot_cost(p)
		var can := g.co.free or g.co.cash >= c
		l.append([Vector3(x + 8, g.park.land.ground(x + 8, y + 8) + 0.6, y + 8), UiText.money(c) if not g.co.free else "Free", Color("#ffeb9c") if can else Color("#f29b8a")])
		var col := Color("#f2bc52") if on else (Color("#6cd46c") if can else Color("#e2857f"))
		for i in Land.PLOT:
			for q in [[x + i, y], [x + i, y + Land.PLOT - 1], [x, y + i], [x + Land.PLOT - 1, y + i]]: marks.append([q[0], q[1], -1, col])
		if on:
			for j in range(1, Land.PLOT - 1): for i in range(1, Land.PLOT - 1): if (i + j) % 2: marks.append([x + i, y + j, -1, col])
	g.hud.floats.notes = l
	g.world.mark(marks)
	if _buy and is_instance_valid(_buy):
		_buy.disabled = plot < 0
		_buy.text = "Buy" if plot < 0 else ("Buy for %s" % UiText.money(g.park.plot_cost(plot)) if not g.co.free else "Take this plot")
func _pick(p: Vector2) -> void:
	var t := tile_at(p)
	if t.x < 0: return
	var q := Land.plot_of(t.x, t.y)
	if g.park.land.own[q] == 1:
		g.no("This land is already yours.")
		return
	if not g.park.plot_joined(q):
		g.no("Buy land next to what you own first.")
		return
	if q == plot: _pay()
	else:
		plot = q
		if g.sound: g.sound.play("tick")
		_sale()
func _pay() -> void:
	if plot < 0: return
	if g.act({ a = "land", p = plot }):
		if g.sound: g.sound.play("land")
		plot = -1
	_sale()

# ---- brushes
func _marks() -> void:
	if _at.x < 0:
		g.world.mark([])
		return
	var x0 := _at.x - (_size() - 1) / 2
	var y0 := _at.y - (_size() - 1) / 2
	var m := []
	for y in range(y0, y0 + _size()):
		for x in range(x0, x0 + _size()):
			var no := g.park.ours(x, y)
			if no == "" and mode == "shape" and g.park.busy.has(Vector2i(x, y)): no = "x"
			m.append([x, y, -1, Color("#e2574f") if no != "" else (Color("#6cd46c") if mode != "water" else Color("#5cc4e8"))])
	g.world.mark(m)
func _size() -> int: return 1 if mode == "water" else n
func hover(p: Vector2) -> void:
	last = p
	if mode == "buy": return
	_at = tile_at(p)
	_marks()
func press(p: Vector2) -> void:
	_done.clear()
	_down = true
	_hold = 0.45
	hover(p)
	if mode == "buy": return
	if _at.x >= 0: _level = g.park.land.height(_at.x, _at.y)
	_do(true)
func drag(p: Vector2) -> void:
	hover(p)
	_do(false)
func release(p: Vector2, tapped: bool) -> void:
	_down = false
	if mode == "buy" and tapped: _pick(p)
	if not g.mouse: g.world.mark([]) if mode != "buy" else null
func tick(dt: float) -> void: # keep pressing to keep raising
	if not _down or mode != "shape" or act_ == 0: return
	_hold -= dt
	if _hold > 0.0: return
	_hold = 0.22
	_done.clear()
	_do(false)
func _do(first: bool) -> void:
	if _at.x < 0: return
	if mode == "water":
		if not first: return
		if g.act({ a = "water", x = _at.x, y = _at.y, v = fill }) and g.sound: g.sound.play("splash")
		return
	if _done.has(_at): return
	_done[_at] = 1
	if mode == "soil":
		if g.act({ a = "soil", x = _at.x, y = _at.y, n = n, k = soil }, not first) and g.sound: g.sound.play("plant")
		return
	# while dragging, only the part of the brush that is new moves, so slopes stay even
	var m := { a = "shape", x = _at.x, y = _at.y, n = n, d = act_ }
	if act_ == 0: m.to = _level
	elif not first and _done.size() > 1 and n > 1: m.n = 1
	if g.act(m, not first) and g.sound: g.sound.play("dig")
	_marks()

func bar() -> Control:
	var v := UI.col(3)
	var tabs := UI.row(2)
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	if g.park.land.recipe == Land.FLAT_LAND: # lakes and hills are building projects here
		for q in [["buy", "Buy land"], ["lake", "Lake"], ["hill", "Hill"], ["soil", "Paint"]]: tabs.add_child(UI.button(q[1], "gold" if mode == q[0] else "paper", _mode.bind(q[0]) if q[0] in ["buy", "soil"] else _dig.bind(q[0]), "", "text"))
	else:
		for q in [["buy", "Buy land"], ["shape", "Shape"], ["soil", "Paint"], ["water", "Water"]]: tabs.add_child(UI.button(q[1], "gold" if mode == q[0] else "paper", _mode.bind(q[0]), "", "text"))
	v.add_child(tabs)
	var h := UI.row(3)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(leave_button())
	match mode:
		"buy":
			_note = UI.text(("%s of land. Tap a plot with a price on it." if not g.co.free else "%s of land. Tap a plot next to yours to add it.") % UiText.plural(g.park.plots(), "plot"), "text", UI.SOFT, true)
			_note.custom_minimum_size.x = 150
			v.add_child(_note)
			_buy = big("Buy", "green", _pay, "i_cash")
			_buy.disabled = plot < 0
			h.add_child(_buy)
			_sale.call_deferred()
		"shape":
			for q in [[1, "t_raise", "Raise"], [-1, "t_lower", "Lower"], [0, "t_level", "Level"]]:
				h.add_child(UI.button(q[2], "gold" if act_ == q[0] else "paper", func() -> void:
					act_ = q[0]
					g.hud.tool_bar(), q[1], "text"))
			h.add_child(_brush())
		"soil":
			var cols := Biome.ground_colors(g.park.land.biome)
			var s := UI.row(2)
			s.alignment = BoxContainer.ALIGNMENT_CENTER
			for i in 8:
				var b := UI.button(" ", "card_on" if soil == i else "card", func() -> void:
					soil = i
					g.hud.tool_bar())
				b.custom_minimum_size = Vector2(26, 22)
				b.tooltip_text = SOIL[i]
				var r := ColorRect.new()
				r.color = cols[i]
				r.mouse_filter = Control.MOUSE_FILTER_IGNORE
				r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
				b.add_child(r)
				s.add_child(b)
			v.add_child(s)
			h.add_child(UI.text(SOIL[soil], "bold"))
			h.add_child(_brush())
		"water":
			for q in [[true, "t_wet", "Fill"], [false, "t_dry", "Drain"]]:
				h.add_child(UI.button(q[2], "gold" if fill == q[0] else "paper", func() -> void:
					fill = q[0]
					g.hud.tool_bar(), q[1], "text"))
			var t := UI.text("Lower some ground first, then tap the hollow to fill it.", "text", UI.SOFT, true)
			t.custom_minimum_size.x = 140
			v.add_child(t)
	v.add_child(h)
	return v
func _brush() -> Control:
	var h := UI.row(2)
	UI.put(h, [UI.button("-", "paper", func() -> void:
		n = SIZES[maxi(0, SIZES.find(n) - 1)]
		g.hud.tool_bar()), UI.text("%dx%d" % [n, n], "bold"), UI.button("+", "paper", func() -> void:
		n = SIZES[mini(SIZES.size() - 1, SIZES.find(n) + 1)]
		g.hud.tool_bar())])
	return h

class_name DigTool
extends Tool
## Lakes and hills. Either a ready-made shape that one sets down like a ride, or a brush that draws any shape. The brush also changes one that is finished.
## Shows at once what would become of it: how deep or high each tile gets, and what it leaves out.

const BRUSH := [2, 3, 5, 8, 12]
const SEA := [Color("#a9e6ee"), Color("#6cc3e0"), Color("#4a9fd4"), Color("#3a7cc0"), Color("#2f5da6")]   # by depth
const NOT_OURS := Color("#e2574f")
static var kept := {}           # drawings that were put away unfinished: park and kind -> tiles

var kind := "lake"
var key := ""                   # the ready-made shape, or "" when it is drawn
var old: Dig = null             # a finished one that gets another shape
var style := "round"
var top := 4
var wide := 9
var rot := 7
var at := Vector2i(-1, -1)
var cells := {}                 # what is drawn: tile -> true
var brush := 5
var add := true
var plan := {}                  # what Dig.draw makes of it
var cost := 0.0
var secs := 0.0
var why := ""
var _undo: Array[Dictionary] = []
var _shape: Array[Vector2i] = []
var _shape_of := []
var _off := Vector2i.ZERO
var _pen := Vector2i(-1, -1)    # where the brush was last
var _drawing := false
var _built := false
var _wait := -1.0
var _took := 0.0
var _hill: MeshInstance3D = null
var _mat := plan_paint()
var _note: Label
var _cost: Label
var _time: Label
var _go: Button

func _init(what: String, shape := "", dig: Dig = null) -> void:
	kind = what
	key = shape
	old = dig
	if shape != "":
		var s: Dictionary = Dig.SHAPES[shape]
		wide = s.size
		style = s.get("style", "round")
		top = s.get("top", 4)
	if dig:
		style = dig.style if dig.style != "" else "round"
		top = dig.top
		for i: int in dig.bed: cells[i] = true
func free_hand() -> bool: return key == ""
func _name() -> String: return "%s %s" % [g.park.id, kind]

func begun() -> void:
	RenderingServer.global_shader_parameter_set("grid", 1.0)
	_hill = MeshInstance3D.new()
	_hill.material_override = _mat
	_hill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.world.holder.add_child(_hill)
	rot = posmod(7 - 2 * g.view.quarter, 8) # upright on the screen
	grabs = free_hand()
	if free_hand():
		if old == null: cells = (kept.get(_name(), {}) as Dictionary).duplicate()
		g.hint("brush")
	else:
		at = _good_place()
		g.hint("dig")
	_work_out()
	if old or not free_hand(): _whole.call_deferred()
func stop() -> void:
	step_up()
	RenderingServer.global_shader_parameter_set("grid", 0.0)
	if _hill: _hill.queue_free()
	g.world.mark([])
	if free_hand() and old == null:
		if _built or cells.is_empty(): kept.erase(_name())
		else: kept[_name()] = cells
func tick(dt: float) -> void:
	if _wait > 0.0:
		_wait -= dt
		if _wait <= 0.0: _work_out()

func work() -> Array: return ["dig", kind]
func where() -> Vector3: return Vector3(at.x + 0.5, Land.GROUND * Land.STEP, at.y + 0.5) if not free_hand() and at.x >= 0 else Vector3.INF
var _sent := {}                 # the plan that was put in rows last, and the rows
var _rows: Array = []
func _in_rows() -> Array:
	if not is_same(_sent, plan):
		_sent = plan
		_rows = Dig.rows(Dig.sorted(plan.bed)) if plan.has("bed") else Dig.rows(Dig.sorted(_tiles()))
	return _rows
func held() -> Dictionary: return { k = "dig", d = kind, r = _in_rows(), o = why == "" }

# ================================================================ where it goes
func _tiles() -> Dictionary:
	if free_hand(): return cells
	var o := {}
	if _shape_of != [key, wide, rot]: # the same while it is moved about
		_shape_of = [key, wide, rot]
		_shape = Dig.stamp(key, wide, rot)
	for q in _shape: if Land.inside(q.x + at.x, q.y + at.y): o[Dig.number(q.x + at.x, q.y + at.y)] = true
	return o
func _good_place() -> Vector2i: # On a phone we look farther: the view goes there by itself
	var m := middle_tile()
	if m.x < 0: m = Vector2i(int(g.view.focus.x), int(g.view.focus.z))
	var eye := g.view.basis_now().z
	return Dig.spot(g.park, Dig.stamp(key, wide, rot), m, 16 if g.phone else 7, Vector2i(signi(roundi(eye.x * 2.0)), signi(roundi(eye.z * 2.0))))
func _whole() -> void: # all of it on the screen
	if g.tool != self or not g.phone: return
	var all := _tiles()
	if all.is_empty(): return
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for i: int in all:
		var p := Vector2(i % Land.N + i / Land.N, i % Land.N - i / Land.N) # along the edges of the screen
		lo = lo.min(p)
		hi = hi.max(p)
	var pos := PackedVector3Array()
	for q: Vector2 in [lo, hi, Vector2(lo.x, hi.y), Vector2(hi.x, lo.y)]:
		for i in 6: pos.append(Vector3((q.x + q.y) * 0.5 + 0.5, Land.GROUND * Land.STEP, (q.x - q.y) * 0.5 + 0.5))
	show_whole((pos[0] + pos[6]) * 0.5, pos)

func hover(p: Vector2) -> void:
	last = p
	if free_hand():
		_pen = tile_at(p)
		_paint()
	else: _to(tile_at(p))
func _to(t: Vector2i) -> void:
	if t.x < 0 or t == at: return
	at = t
	_soon()
func press(p: Vector2) -> void:
	var t := tile_at(p)
	if free_hand():
		_undo.append(cells.duplicate())
		if _undo.size() > 40: _undo.pop_front()
		_drawing = true
		_pen = t
		_stroke(t, t)
		return
	grabs = false
	if g.mouse or t.x < 0: return
	grabs = Vector2(t - at).length() <= wide * 0.5 + 1.5 # a finger that starts near it drags it along
	_off = at - t
func drag(p: Vector2) -> void:
	var t := tile_at(p)
	if t.x < 0: return
	if not free_hand():
		_to(t + _off if not g.mouse else t)
		return
	if t == _pen or not _drawing: return
	_stroke(_pen if _pen.x >= 0 else t, t)
	_pen = t
func release(p: Vector2, tapped: bool) -> void:
	if free_hand():
		_drawing = false
		if not g.mouse: _pen = Vector2i(-1, -1)
		if not _undo.is_empty() and _undo[-1].size() == cells.size() and _undo[-1].keys() == cells.keys(): _undo.pop_back()
		_work_out()
		g.hud.tool_bar()
		return
	if grabs and not tapped: return
	if g.mouse:
		_to(tile_at(p))
		if tapped: build()
	elif tapped: _to(tile_at(p))
func let_go(p: Vector2) -> void: # a second finger came: that was no stroke
	if free_hand() and _drawing and not _undo.is_empty(): cells = _undo[-1].duplicate()
	release(p, false)
func turn() -> void:
	if free_hand(): return
	rot = (rot + 1) % 8
	_work_out()
func bigger(n: int) -> void:
	if free_hand(): brush = BRUSH[clampi(BRUSH.find(brush) + n, 0, BRUSH.size() - 1)]
	else:
		wide = clampi(wide + n * (1 if wide + mini(n, 0) < 12 else (2 if wide + mini(n, 0) < 24 else 3)), 4, 44)
		_work_out()
		_whole()
	g.hud.tool_bar()
func higher(n: int) -> void:
	top = clampi(top + n * (1 if top + mini(n, 0) < 8 else 2), 1, Dig.HIGH)
	_work_out()
	g.hud.tool_bar()
func undo() -> void:
	if _undo.is_empty(): return
	cells = _undo.pop_back()
	_work_out()
	g.hud.tool_bar()
func by_hand() -> void: # go on with the brush from here
	var all := _tiles()
	key = ""
	grabs = true
	cells = all
	_undo.clear()
	g.hint("brush")
	_work_out()
	g.hud.tool_bar()

func _stroke(a: Vector2i, b: Vector2i) -> void:
	var n := maxi(absi(a.x - b.x), absi(a.y - b.y))
	for i in n + 1:
		var m := Vector2(a).lerp(Vector2(b), float(i) / maxi(1, n)).round()
		for q in _dab(Vector2i(m)):
			if not add: cells.erase(Dig.number(q.x, q.y))
			elif cells.size() < Dig.MOST * 2: cells[Dig.number(q.x, q.y)] = true
	_soon()
func _dab(m: Vector2i) -> Array[Vector2i]: # the tiles under the brush
	var o: Array[Vector2i] = []
	var half := (brush - 1) / 2
	var mid := Vector2.ONE * (brush - 1) * 0.5
	for y in brush:
		for x in brush:
			if brush > 3 and Vector2(x, y).distance_to(mid) > brush * 0.5 + 0.1: continue
			var q := m + Vector2i(x - half, y - half)
			if Land.inside(q.x, q.y): o.append(q)
	return o

# ================================================================ what becomes of it
func _soon() -> void: # a slow phone waits until the finger rests
	if _took < 9.0: _work_out()
	else:
		_wait = 0.07
		plan = {}
		_paint()
func _work_out() -> void:
	_wait = -1.0
	var t := Time.get_ticks_usec()
	var all := _tiles()
	plan = Dig.draw(g.park, kind, Dig.sorted(all), style, top, old.id if old else 0)
	var w := Dig.work(old.bed if old else {}, plan.bed, old == null)
	cost = w[0]
	secs = w[1] * g.co.pace()
	why = plan.why
	if free_hand() and cells.is_empty(): why = "Draw it on the ground."
	elif why == "" and old and w[1] == 0.0: why = "Draw or take away with the brush."
	elif why == "": why = g.park._afford(cost)
	if why == "" and g.co.crews_free() < 1: why = "All your crews are busy."
	if kind == "hill":
		_hill.mesh = _heap()
		_mat.set_shader_parameter("wash", Color(0.42, 0.86, 0.46, 0.18) if why == "" else Color(0.95, 0.25, 0.25, 0.45))
	_took = lerpf(_took, (Time.get_ticks_usec() - t) / 1000.0, 0.4)
	_paint()
func _paint() -> void:
	var m := []
	if plan.is_empty():
		for i: int in _tiles(): m.append([i % Land.N, i / Land.N, -1, SEA[1] if kind == "lake" else Color("#8fc86a")])
	else:
		for i: int in plan.bed:
			if kind == "lake": m.append([i % Land.N, i / Land.N, Land.GROUND, SEA[clampi(Land.GROUND - int(plan.bed[i]) - 1, 0, 4)]])
			elif plan.bed[i] <= Land.GROUND: m.append([i % Land.N, i / Land.N, -1, Color("#8fc86a")])
		for i: int in plan.out: if plan.out[i] == "land": m.append([i % Land.N, i / Land.N, -1, NOT_OURS])
		if old: for i: int in old.bed: if not plan.bed.has(i): m.append([i % Land.N, i / Land.N, Land.GROUND, Color("#e8a33a")]) # goes
	var pen := []
	if free_hand() and _pen.x >= 0 and g.mouse:
		for q in _dab(_pen): pen.append([q.x, q.y, -1, Color("#fff6e2") if add else NOT_OURS])
	g.world.mark(m, pen)
	_words_now()
func _heap() -> ArrayMesh: # the hill as it is going to be
	var k := Kit.new()
	var bed: Dictionary = plan.bed
	var B: Dictionary = Biome.ALL[g.park.land.biome]
	var green := Color(B.grass)
	for i: int in bed:
		var x := i % Land.N
		var y := i / Land.N
		var c := Dig.corners(bed, i)
		var up: int = int(bed[i]) - Land.GROUND
		var p: Array[Vector3] = []
		for q in 4: p.append(Vector3(x + (1 if q == 1 or q == 2 else 0), c[q] * Land.STEP + 0.03, y + (1 if q >= 2 else 0)))
		k.paint((Color("#eef4fa") if up >= Dig.SNOWY and not g.park.land.biome in ["mesa", "coast", "ember"] else (Color("#9a94a4") if up >= 2 else green)) if style == "rock" else green.lerp(Color("#ffeb9c"), minf(0.35, up * 0.04)))
		k.quad(p[3], p[2], p[1], p[0])
		k.paint("#a37c55" if style != "rock" else "#86829a")
		for d in 4: # sides
			var o: int = i + Land.DY[d] * Land.N + Land.DX[d]
			if int(bed.get(o, Land.GROUND)) >= int(bed[i]): continue
			var e := Dig.corners(bed, o) if bed.has(o) else Vector4i.ONE * Land.GROUND
			var a := p[(d + 1) % 4]
			var b := p[(d + 2) % 4]
			var a0 := Vector3(a.x, e[d] * Land.STEP, a.z)
			var b0 := Vector3(b.x, e[(d + 3) % 4] * Land.STEP, b.z)
			if a.y - a0.y > 0.05 or b.y - b0.y > 0.05: k.quad(b0, a0, a, b)
	return k.mesh()

func _words_now() -> void:
	if _note == null or not is_instance_valid(_note) or plan.is_empty(): return
	var red := why != ""
	var t := why
	if free_hand() and cells.is_empty(): red = false
	if t == "":
		var bridge := false
		for i: int in plan.bed: if kind == "lake" and Dig._path_on(g.park, i): bridge = true
		var round_: bool = plan.out.values().any(func(q: String) -> bool: return q in ["ride", "path", "dig", "gate"])
		if plan.out.values().has("land"): t = "It ends where your land ends."
		elif bridge: t = "The path across it becomes a bridge."
		elif round_: t = "It leaves room for what stands there."
		elif old: t = "Orange goes." if old.bed.keys().any(func(i: int) -> bool: return not plan.bed.has(i)) else "The new shape."
		else: t = "%s, %s." % [UiText.plural(plan.bed.size(), "tile"), _reach()]
	_note.text = t
	_note.add_theme_color_override("font_color", UI.RED if red else UI.SOFT)
	_cost.text = UiText.money(cost) if not g.co.free else "Free"
	_time.text = UiText.time(secs) if not g.co.free else "now"
	_go.disabled = why != ""
func _reach() -> String:
	var most := 0
	for i: int in plan.bed: most = maxi(most, absi(int(plan.bed[i]) - Land.GROUND))
	return "%d m %s" % [most * 2, "deep" if kind == "lake" else "high"]

func build() -> void:
	if _wait > 0.0: _work_out()
	if why != "":
		g.no(why)
		return
	var m := { a = "dig", k = kind, r = Dig.rows(Dig.sorted(_tiles())), style = style, top = top }
	if old: m.id = old.id
	if not g.act(m): return
	_built = true
	if g.sound: g.sound.play("dig")
	g.drop_tool()

func bar() -> Control:
	var tall := g.hud.W < 330
	var info := UI.row(6)
	var side := UI.col(1)
	side.custom_minimum_size.x = 150
	var head := UI.row(4)
	var n := UI.called(old.title if old else (Dig.SHAPES[key].name if key != "" else ("Your own lake" if kind == "lake" else "Your own hill")), 150.0)
	if tall: side.add_child(n)
	else: UI.put(head, [n, UI.spring()])
	_cost = UI.text("", "bold")
	_time = UI.text("", "bold")
	UI.put(head, [UI.icon("i_cash"), _cost, UI.icon("i_clock"), _time])
	side.add_child(head)
	_note = UI.text("", "text", UI.SOFT, true)
	_note.custom_minimum_size = Vector2(150, 20)
	side.add_child(_note)
	var pic := TextureRect.new()
	pic.texture = Earth.picture(key) if key != "" else UI.tex("t_" + kind)
	pic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.put(info, [pic, side])
	var set_ := UI.flow(3)
	set_.alignment = FlowContainer.ALIGNMENT_CENTER
	if free_hand():
		set_.add_child(UI.button("Draw", "gold" if add else "paper", _brush.bind(true), "", "text"))
		set_.add_child(UI.button("Take away", "gold" if not add else "paper", _brush.bind(false), "", "text"))
	else: set_.add_child(UI.button("↻", "blue", turn))
	set_.add_child(_step("%d m" % ((brush if free_hand() else wide) * 4), bigger, "How big"))
	if kind == "hill":
		set_.add_child(_step("%d m high" % (top * 2), higher, "How high"))
		set_.add_child(UI.button({ round = "Grassy", rock = "Rocky", table = "Flat top" }[style], "paper", func() -> void:
			style = Dig.STYLES[(Dig.STYLES.find(style) + 1) % 3]
			_work_out()
			g.hud.tool_bar(), "t_hill", "text"))
	if free_hand():
		var b := UI.button("Undo", "paper", undo, "", "text")
		b.disabled = _undo.is_empty()
		set_.add_child(b)
	_go = big("Change it" if old else "Build", "green", build, "i_hammer")
	var row := [leave_button(), _go]
	if not free_hand(): row.insert(1, UI.button("Draw on it", "paper", by_hand, "i_pen", "text"))
	elif not cells.is_empty() and old == null: row.insert(1, UI.button("Start again", "paper", _clean, "", "text"))
	var c := frame_bar([info, set_], row)
	_words_now()
	return c
func _step(t: String, f: Callable, tip: String) -> Control:
	var h := UI.row(1)
	var l := UI.mid(UI.text(t, "bold"))
	l.custom_minimum_size.x = 34
	l.tooltip_text = tip
	return UI.put(h, [UI.button("-", "paper", f.bind(-1)), l, UI.button("+", "paper", f.bind(1))])
func _brush(on: bool) -> void:
	add = on
	g.hud.tool_bar()
func _clean() -> void:
	_undo.append(cells.duplicate())
	cells.clear()
	_work_out()
	g.hud.tool_bar()

class_name PathTool
extends Tool
## Draws paths: press where it starts, drag to where it ends, let go. Climbs hills by itself, or keeps its height for bridges.

const HOW := [["Follow land", "The path follows the ground."], ["Bridge", "Stays at the height where you start."], ["Up", "Climbs one step on every tile."], ["Down", "Goes down one step on every tile."]]
var style := 0
var how := 0
var rub := false
var _from := Vector2i(-1, -1)
var _lv := 0
var _to := Vector2i(-1, -1)
var _cells: Array = []
var _bad := ""
var _note: Label
var _cost: Label

func _init() -> void: grabs = true
func begun() -> void:
	RenderingServer.global_shader_parameter_set("grid", 1.0)
	g.hint("path")
func stop() -> void:
	RenderingServer.global_shader_parameter_set("grid", 0.0)
	g.world.mark([])

func work() -> Array: return ["rub" if rub else "path"]
func held() -> Dictionary:
	var c := []
	for i in range(0, _cells.size(), 4): c.append_array(_cells.slice(i, i + 3))
	return { k = "path", c = c, o = _bad == "" } if not c.is_empty() else {}
## The path under the pointer, or the land.
func _spot(p: Vector2) -> Vector3i:
	var q := g.world.pick(p)
	if q.has("path"): return g.park.net.cell[q.path]
	var t := tile_at(p)
	if t.x < 0: return Vector3i(-1, -1, -1)
	return Vector3i(t.x, t.y, Planner.level_of(g.park, t.x, t.y))
func hover(p: Vector2) -> void:
	last = p
	if _from.x >= 0: return
	var s := _spot(p)
	if s.x < 0:
		g.world.mark([])
		return
	var no := g.park.may_path(s, 255) if not rub else ("" if g.park.net.has(s) else "x")
	g.world.mark([[s.x, s.y, s.z, Color("#e2574f") if no != "" or rub else Color("#6cd46c")]])
func press(p: Vector2) -> void:
	var s := _spot(p)
	if s.x < 0: return
	_from = Vector2i(s.x, s.y)
	_lv = s.z
	_to = _from
	if rub: _rub(p)
	else: _lay()
func drag(p: Vector2) -> void:
	if rub:
		_rub(p)
		return
	if _from.x < 0: return
	var t := tile_at(p)
	if how != 0: # the finger moves over the height of the path, not over the land below
		var q := g.world.plane_at(p, _lv * Land.STEP)
		t = Vector2i(clampi(int(q.x), 0, Land.N - 1), clampi(int(q.z), 0, Land.N - 1))
	if t.x < 0 or t == _to: return
	if absi(t.x - _from.x) + absi(t.y - _from.y) > 120: return
	_to = t
	_lay()
func let_go(p: Vector2) -> void: # then nothing is laid
	_cells = []
	release(p, false)
func release(_p: Vector2, _tapped: bool) -> void:
	if not rub and _from.x >= 0 and not _cells.is_empty():
		if g.act({ a = "path", c = _cells, s = style, k = 1, up = how != 0 }) and g.sound: g.sound.play("path")
	_from = Vector2i(-1, -1)
	_cells = []
	_bad = ""
	g.world.mark([])
	_say()
func _rub(p: Vector2) -> void:
	var q := g.world.pick(p)
	if not q.has("path"): return
	var c := g.park.net.cell[q.path]
	if g.act({ a = "unpath", x = c.x, y = c.y, z = c.z, t = 1 }) and g.sound: g.sound.play("unpiece")
func _lay() -> void:
	var fixed: int = [-1, _lv, _lv + 90, 0][how]
	_cells = Planner.slopes(g.park, Planner.corner(_from, _to), _lv, fixed)
	var marks := []
	_bad = ""
	for i in range(0, _cells.size(), 4):
		var p := Vector3i(_cells[i], _cells[i + 1], _cells[i + 2])
		var no := g.park.may_path(p, _cells[i + 3])
		var old: int = g.park.net.at.get(p, -1)
		if no == "" and old >= 0 and g.park.net.queue[old] == 1: # a path goes up to a queue line, never through it
			var whose := g.park.line_owner(old)
			if whose: no = "The queue line of %s is in the way." % whose.title
		if no != "": _bad = no
		marks.append([p.x, p.y, p.z, Color("#e2574f") if no != "" else Color("#6cd46c")])
	g.world.mark(marks)
	_say()
func _say() -> void:
	if _note == null or not is_instance_valid(_note): return
	var n := _cells.size() / 4
	var each: float = Catalog.PATHS[PathNet.STYLES[style]].cost
	_cost.text = "Free" if g.co.free else (UiText.money(each * n) if n > 0 else UiText.money(each) + " a tile")
	_note.text = _bad if _bad != "" else ("Drag over paths to take them away. A queue line ends where you take a piece out." if rub else HOW[how][1])
	_note.add_theme_color_override("font_color", UI.RED if _bad != "" else UI.SOFT)

func bar() -> Control:
	var v := UI.col(3)
	var top := UI.row(4)
	_note = UI.text("", "text", UI.SOFT, true)
	_note.custom_minimum_size = Vector2(120, 19)
	_cost = UI.text("", "bold")
	UI.put(top, [_note, UI.icon("i_cash"), _cost])
	v.add_child(top)
	var h := UI.row(2)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in PathNet.STYLES.size():
		if i == 5 and not g.co.known("t_candy"): continue
		h.add_child(_swatch("path_" + str(PathNet.STYLES[i]), not rub and style == i, func() -> void:
			style = i
			rub = false
			g.hud.tool_bar()))
	h.add_child(_swatch("path_queue", false, func() -> void: g.take_tool(func() -> Tool: return QueueTool.new()), "Queue lines"))
	v.add_child(h)
	var b := UI.row(2)
	b.alignment = BoxContainer.ALIGNMENT_CENTER
	b.add_child(leave_button())
	for i in HOW.size():
		var q := UI.button(HOW[i][0], "gold" if how == i and not rub else "paper", func() -> void:
			how = i
			rub = false
			g.hud.tool_bar(), "", "text")
		b.add_child(q)
	b.add_child(UI.button("Erase", "coral" if rub else "paper", func() -> void:
		rub = not rub
		g.hud.tool_bar(), "", "text"))
	v.add_child(b)
	_say()
	return v
func _swatch(pic: String, on: bool, cb: Callable, word := "") -> Button:
	var b := UI.button("", "card_on" if on else "card", cb)
	b.custom_minimum_size = Vector2(34, 26 if word == "" else 26)
	var a := AtlasTexture.new()
	a.atlas = UI.pics
	var q: Array = UI.pic_spots.get(pic, [0, 0, 1, 1])
	a.region = Rect2(q[0] + 6, q[1] + 5, 28, 19)
	var t := TextureRect.new()
	t.texture = a
	t.position = Vector2(3, 3)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(t)
	b.tooltip_text = word if word != "" else str(Catalog.PATHS[pic.trim_prefix("path_")].name)
	return b

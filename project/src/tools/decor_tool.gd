class_name DecorTool
extends Tool
## Puts down trees, flowers, fences and benches. Tap for one, drag for many.

var key := ""
var def := {}
var rot := 1
var col := ""
var _at := {}                  # x, y, q, r, z
var _done := ""                # the last spot something went to
var _last := Vector2i(-99, -99)
var _ghost := MeshInstance3D.new()
var _mat := plan_paint()
var _why := ""
var _note: Label

func _init(k: String) -> void:
	grabs = true
	_ghost.material_override = _mat
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	take(k)
func take(k: String) -> void:
	key = k
	def = Catalog.SCENERY[k]
	col = str(def.cols[0]) if def.has("cols") else ""
	_mesh()
func _mesh() -> void: _ghost.mesh = shape(key, col)
static func shape(k: String, tint: String) -> ArrayMesh:
	var bit: int = { bench = 1, bin = 2, lamp = 4, planter = 8, speaker = 16 }.get(k, 0)
	return (Props.furniture(bit, false) if bit else Props.make(k, tint)).mesh()
func work() -> Array: return ["decor", key]
func held() -> Dictionary: return { k = "decor", r = key, c = col, x = _at.x, y = _at.y, z = _at.z, q = _at.q, s = _at.r } if not _at.is_empty() and _ghost.visible else {}
func begun() -> void:
	g.world.holder.add_child(_ghost)
	_ghost.visible = false
	RenderingServer.global_shader_parameter_set("grid", 0.6)
	g.hint("decor")
func stop() -> void:
	_ghost.queue_free()
	RenderingServer.global_shader_parameter_set("grid", 0.0)
	g.world.mark([])

func _find(p: Vector2) -> Dictionary:
	if def.on == "path":
		var q := g.world.pick(p)
		if not q.has("path"): return {}
		var c := g.park.net.cell[q.path]
		var at: Vector3 = q.at
		return { x = c.x, y = c.y, z = c.z, q = 4, r = _side(Vector2(at.x - c.x, at.z - c.y), q.path), c = q.path }
	var o := g.world.ground_at(p)
	if o == Vector3.INF: return {}
	var x := clampi(int(o.x), 0, Land.N - 1)
	var y := clampi(int(o.z), 0, Land.N - 1)
	var f := Vector2(o.x - x, o.z - y)
	var a := { x = x, y = y, z = g.park.land.height(x, y), q = 4, r = rot }
	if def.on == "free": a.q = (1 if f.x > 0.5 else 0) + (2 if f.y > 0.5 else 0)
	elif def.on == "edge": a.r = _side(f, -1)
	return a
## The side of a tile nearest to a point. On paths, open sides win over sides where the path goes on.
func _side(f: Vector2, cell: int) -> int:
	var best := 0
	var low := 9.0
	for d in 4:
		var far: float = 0.5 - (f.x - 0.5) * Land.DX[d] - (f.y - 0.5) * Land.DY[d]
		if cell >= 0 and g.park.net.link[cell * 4 + d] >= 0: far += 1.5
		if far < low:
			low = far
			best = d
	return best
func _show() -> void:
	_ghost.visible = not _at.is_empty()
	if _at.is_empty(): return
	_ghost.transform = stand(g.park, def, _at)
	_mat.set_shader_parameter("wash", Color(0.42, 0.86, 0.46, 0.20))
	g.world.mark([[_at.x, _at.y, _at.z if def.on == "path" else -1, Color("#6cd46c")]] if def.on in ["tile", "path"] else [])

## Where a thing goes that was put on this tile, on this part or side of it.
static func stand(park: Park, what: Dictionary, o: Dictionary) -> Transform3D:
	var at := Vector3(o.x + 0.5, 0, o.y + 0.5)
	var turn_ := Basis(Vector3.UP, (1 - int(o.r)) * PI * 0.5)
	if what.on == "path":
		at += Vector3(Land.DX[o.r], 0, Land.DY[o.r]) * 0.36
		at.y = o.z * Land.STEP + 0.035
		turn_ = Basis(Vector3.UP, (1 - (int(o.r) + 2) % 4) * PI * 0.5)
	else:
		if what.on == "free" and o.q < 4: at += Vector3(-0.25 if o.q % 2 == 0 else 0.25, 0, -0.25 if o.q < 2 else 0.25)
		elif what.on == "edge": at += Vector3(Land.DX[o.r], 0, Land.DY[o.r]) * 0.46
		at.y = park.land.ground(at.x, at.z) if what.on != "tile" else o.z * Land.STEP
	return Transform3D(turn_, at)

func hover(p: Vector2) -> void:
	last = p
	_at = _find(p)
	_show()
func press(p: Vector2) -> void:
	_done = ""
	_last = Vector2i(-99, -99)
	hover(p)
	_put(true)
func drag(p: Vector2) -> void:
	hover(p)
	_put(false)
func release(_p: Vector2, _tapped: bool) -> void: if not g.mouse: _ghost.visible = false
func turn() -> void:
	rot = (rot + 1) % 4
	if not _at.is_empty(): _at.r = rot
	_show()
func _put(first: bool) -> void:
	if _at.is_empty():
		if first: g.no("Benches, bins and lamps go on paths." if def.on == "path" else "Nothing grows out there.")
		return
	var id := "%d %d %d %d" % [_at.x, _at.y, _at.q, _at.r if def.on == "edge" else 0]
	if id == _done: return
	if def.on == "path" and not first and Vector2(_last).distance_to(Vector2(_at.x, _at.y)) < 3.0: return
	_done = id
	_last = Vector2i(_at.x, _at.y)
	var m := { a = "extra", x = _at.x, y = _at.y, z = _at.z, k = key, r = _at.r } if def.on == "path" else { a = "decor", k = key, x = _at.x, y = _at.y, q = _at.q, r = _at.r, c = col }
	if g.act(m, not first) and g.sound: g.sound.play("plant" if def.set in ["plants", "garden"] else "put")

func bar() -> Control:
	var h := UI.row(6)
	var side := UI.col(1)
	side.custom_minimum_size.x = 150
	var top := UI.row(4)
	UI.put(top, [UI.text(def.name, "bold"), UI.spring(), UI.icon("i_cash"), UI.text(UiText.money(def.cost) if not g.co.free else "Free", "bold")])
	side.add_child(top)
	_note = UI.text({ path = "Goes on the edge of a path.", tile = "Fills one whole tile.", free = "Four fit on one tile.", edge = "Runs along the side of a tile." }[def.on] + (" Drag to place a row." if def.on != "tile" else ""), "text", UI.SOFT, true)
	side.add_child(_note)
	UI.put(h, [UI.icon(key, true), side])
	var kids := [leave_button()]
	if def.on in ["free", "tile"]: kids.append(big("↻", "blue", turn))
	if def.has("tint"):
		for c in ["#e2574f", "#f2bc52", "#d1568e", "#fff6e2", "#7a4a9c", "#3f86c9", "#6cac4c"]:
			var b := UI.button(" ", "card_on" if col == c else "card", func() -> void:
				col = c
				_mesh()
				g.hud.tool_bar())
			b.custom_minimum_size = Vector2(16, 20)
			var r := ColorRect.new()
			r.color = Color(c)
			r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 3)
			b.add_child(r)
			kids.append(b)
	if g.hud.tall_ or not g.hud.sheet.visible: kids.append(UI.button("More", "gold", func() -> void: g.hud.open(func() -> Page: return Pages.Scenery.new()), "", "text"))
	return frame_bar([h], kids)

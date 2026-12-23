class_name PlaceTool
extends Tool
## Puts a ride, a stall or a finished track design on the map. A see-through copy follows the pointer and turns red where it does not fit.

var key := ""
var design := {}               # for tracks: list, flip, name, cols
var rot := 1
var at := Vector2i(-1, -1)
var fits := false
var why := ""
var cost := 0.0
var free_turn := true          # turns towards paths by itself until the player turns it
var auto_path := true
var _view: RideView = null
var _mat := ShaderMaterial.new()
var _words := PackedStringArray()
var _head: Track.Head = null
var _first: Track.Head = null    # where the see-through copy was made
var _off := Vector2i.ZERO
var _asked := Vector2i(-1, -1)   # where the pointer wants it; it may stand a step beside that
var _ride: Ride = null
var _note: Label
var _cost: Label
var _go: Button

func _init(k: String, d := {}) -> void:
	key = k
	design = d.duplicate()
	if d.has("list"): _words = Track.words(d.list)
	_mat.shader = load("res://shaders/ghost.gdshader")
func is_track() -> bool: return design.has("list")

func begun() -> void:
	auto_path = g.set_.get("auto_path", true)
	# suggest a place near the middle of the screen
	var m := middle_tile()
	if m.x < 0: m = Vector2i(int(g.view.focus.x), int(g.view.focus.z))
	if is_track():
		var f := find_room(key, _words, design.get("flip", false))
		if not f.is_empty():
			design.flip = f.flip
			rot = f.s[3]
			free_turn = false
			_head = Track.Head.new(int(f.s[0]), int(f.s[1]), int(f.s[2]), int(f.s[3]))
			at = _head.tile()
	else:
		var f := Planner.fit(g.park, key, m)
		if not f.is_empty() and Vector2(f.x - m.x, f.y - m.y).length() < 26.0:
			at = Vector2i(f.x, f.y)
			rot = f.r
	if at.x < 0: at = m
	_show()
	if not g.phone: return
	var where: Vector3 = _ride.middle()
	if is_track():
		show_whole.call_deferred(where, _ride.line.pos)
		return
	if not Rect2(Vector2.ZERO, g.view.win).grow(-60).has_point(g.view.to_screen(where)): g.go_to(where)
func stop() -> void:
	step_up()
	if _view: _view.queue_free()
	g.world.mark([])

func hover(p: Vector2) -> void:
	last = p
	_to(tile_at(p))
func press(p: Vector2) -> void: # a finger that starts near the ride drags it along
	grabs = false
	if g.mouse: return
	var t := tile_at(p)
	var d := g.park_size(key, rot) if not is_track() else Vector2i(3, 3)
	grabs = absi(t.x - at.x - d.x / 2) <= d.x / 2 + 2 and absi(t.y - at.y - d.y / 2) <= d.y / 2 + 2
	_off = at + (Vector2i((d.x - 1) / 2, (d.y - 1) / 2) if not is_track() else Vector2i.ZERO) - t
func drag(p: Vector2) -> void: _to(tile_at(p) + _off)
func release(p: Vector2, tapped: bool) -> void:
	if grabs and not tapped: return
	if g.mouse:
		_to(tile_at(p))
		if tapped: build()
	elif tapped: _to(tile_at(p))
func turn() -> void:
	rot = (rot + 1) % 4
	free_turn = false
	if not is_track(): _slide()
	_show()

func _to(t: Vector2i) -> void:
	if t.x < 0 or not Land.inside(t.x, t.y): return
	if not is_track(): # hold it by its middle
		var d := g.park_size(key, rot)
		t -= Vector2i((d.x - 1) / 2, (d.y - 1) / 2)
	if t == _asked: return
	_asked = t
	at = t
	if not is_track():
		if free_turn: _face()
		_slide()
	_show()
func _slide() -> void: # half on a path or on a neighbour: stand beside it instead
	if g.park.can_place(key, at.x, at.y, rot).why == "": return
	var was := at
	var was_rot := rot
	for o: Vector2i in NEAR:
		at = was + o
		rot = was_rot
		if free_turn: _face()
		if g.park.can_place(key, at.x, at.y, rot).why == "": return
	at = was
	rot = was_rot
const NEAR := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1), Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2),
	Vector2i(2, 1), Vector2i(-2, 1), Vector2i(2, -1), Vector2i(-2, -1), Vector2i(1, 2), Vector2i(-1, 2), Vector2i(1, -2), Vector2i(-1, -2), Vector2i(2, 2), Vector2i(-2, 2), Vector2i(2, -2), Vector2i(-2, -2)]
func _face() -> void: # front towards a path when there is one beside it
	var r := Ride.new().setup(key)
	var best := -1
	var mid_ := Vector2(at) + Vector2(g.park_size(key, rot)) * 0.5
	for q in [rot, (rot + 1) % 4, (rot + 3) % 4, (rot + 2) % 4]:
		var s := g.park_size(key, q)
		var c := Vector2i((mid_ - Vector2(s) * 0.5).round())
		r.place(c.x, c.y, 0, q)
		if not g.park.net.columns.get(Vector2i(r.door.x, r.door.y), []).is_empty():
			best = q
			at = c
			break
	if best >= 0: rot = best

func _show() -> void:
	var c: Dictionary
	if is_track():
		var lv := g.park.land.height(at.x, at.y)
		_head = Track.Head.on(at, lv * 2 + (7 if Catalog.TRACKS[key].has("under") else 2), rot)
		c = g.park.can_track(key, _head, _words, design.get("flip", false))
	else: c = g.park.can_place(key, at.x, at.y, rot)
	_ride = c.ride
	why = c.why
	cost = c.cost
	var poor := g.park._afford(cost)
	if why == "" and poor != "": why = poor
	if why == "" and g.co.crews_free() < 1: why = "All your crews are busy."
	fits = why == ""
	if not is_track(): # stand where it would stand
		var z: int = c.z if c.z > 0 else g.park.land.height(clampi(at.x + _ride.w / 2, 0, Land.N - 1), clampi(at.y + _ride.d / 2, 0, Land.N - 1))
		_ride.place(at.x, at.y, z, rot)
	if design.has("cols"):
		_ride.cols.clear()
		for q in design.cols: _ride.cols.append(Color(str(q)))
	_ride.job = ""
	_ride.built = true
	if _view == null: # made once, then only moved about
		_view = RideView.new()
		_view.land = g.park.land
		_view.fake = true
		var m := g.world.mats.duplicate()
		m.solid = _mat
		m.erase("fx")
		g.world.holder.add_child(_view)
		_view.setup(_ride, m)
		_first = _head
	elif is_track(): _view.transform = Transform3D(_head.turn(), _head.spot()) * Transform3D(_first.turn(), _first.spot()).affine_inverse()
	else:
		_view.position = _ride.middle()
		_view.basis = _ride.facing()
	_mat.set_shader_parameter("wash", Color(0.42, 0.86, 0.46, 0.22) if fits else Color(0.95, 0.25, 0.25, 0.55))
	var marks := []
	var ok := Color("#6cd46c") if fits else Color("#e2574f")
	if is_track():
		for q in _ride.platform(): marks.append([q.x, q.y, _ride.z, ok])
		for i in _ride.stations():
			var q := _head.tile() + Vector2i(Land.DX[rot], Land.DY[rot]) * i
			marks.append([q.x, q.y, _ride.z, ok])
	else:
		for j in _ride.d: for i in _ride.w: marks.append([_ride.x + i, _ride.y + j, _ride.z, ok])
	marks.append([_ride.door.x, _ride.door.y, _ride.z, Color("#3cb8b4")])
	if _ride.sort != "shop": marks.append([_ride.out.x, _ride.out.y, _ride.z, Color("#f2a33a")])
	g.world.mark(marks)
	_words_now()
func _words_now() -> void:
	if _note == null or not is_instance_valid(_note): return
	_note.text = why if why != "" else ("Teal: way in. Orange: way out." if _ride.sort != "shop" else "The teal tile is where guests stand.")
	_note.add_theme_color_override("font_color", UI.RED if why != "" else UI.SOFT)
	_cost.text = UiText.money(cost) if not g.co.free else "Free"
	_go.disabled = not fits

func build() -> void:
	if not fits:
		g.no(why)
		return
	var m := { a = "build", k = key, n = g.fresh_name(design.get("name", _ride.def.name)) }
	if is_track():
		_best_side()
		m.s = [_head.x2, _head.z2, _head.y, _head.way]
		m.l = " ".join(_words)
		m.flip = design.get("flip", false)
		if design.has("cols"): m.c = design.cols
	else: m.merge({ x = at.x, y = at.y, r = rot })
	if not g.act(m): return
	var r: Ride = g.park.rides.values()[-1]
	if auto_path and g.link_paths(r) != "": g.hud.toast("Lay a path to the teal tile so guests can get in.", "i_warn")
	if r.sort == "shop" and not g.phone and g.co.crews_free() > 0: # stalls often come in rows
		_show()
		return
	g.drop_tool()

func _best_side() -> void: # people get on from the side they can walk to
	if not auto_path: return
	var room := Planner.Shape.new(key, _words, rot).room(at, (_head.y - _ride.deck()) / 2)
	if Planner.walks_in(g.park, _ride, room): return
	var c := g.park.can_track(key, _head, _words, not design.get("flip", false))
	if c.why == "" and Planner.walks_in(g.park, c.ride, room): design.flip = not design.get("flip", false)

func bar() -> Control:
	var d := Catalog.find(key)
	var h := UI.row(6)
	var side := UI.col(1)
	side.custom_minimum_size.x = 150
	var top := UI.row(4)
	var n := UI.called(design.get("name", d.name), 170.0)
	if g.hud.W < 330: side.add_child(n) # a tall phone: the price goes below the name
	else: UI.put(top, [n, UI.spring()])
	_cost = UI.text("", "bold")
	UI.put(top, [UI.icon("i_cash"), _cost, UI.icon("i_clock"), UI.text(UiText.time(_ride.build_time()) if not g.co.free else "now", "bold")])
	side.add_child(top)
	_note = UI.text("", "text", UI.SOFT, true)
	_note.custom_minimum_size = Vector2(150, 20)
	side.add_child(_note)
	UI.put(h, [UI.icon(key, true), side])
	_go = big("Build", "green", build, "i_hammer")
	var path := UI.button("Path" + (" on" if auto_path else " off"), "gold" if auto_path else "paper", func() -> void:
		auto_path = not auto_path
		g.set_.auto_path = auto_path
		g.hud.tool_bar(), "t_pathy", "text")
	path.tooltip_text = "Lays a path to the door by itself"
	var c := frame_bar([h], [leave_button(), big("↻", "blue", turn), path, _go])
	_words_now()
	return c

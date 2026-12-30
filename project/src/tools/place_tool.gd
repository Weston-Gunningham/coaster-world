class_name PlaceTool
extends Tool
## Puts a ride, a stall or a finished track design on the map. A see-through copy follows the pointer and turns red where it does not fit.
## Shows the queue line and the way out that will be laid. Also moves a ride that stands already.

var key := ""
var design := {}               # for tracks: list, flip, name, cols
var rot := 1
var at := Vector2i(-1, -1)
var fits := false
var why := ""
var cost := 0.0
var free_turn := true          # turns towards paths by itself until the player turns it
var auto_path := true
var moving: Ride = null        # a ride that is picked up
var way: Approach = null       # the queue line and the paths that come with it
var _ground: Approach = null   # what the ground is like around here
var _known := []               # and when that was true
var _then := []                # the park when the ways were worked out
var _tiles := {}               # tile -> its level, and one more. Below zero: something is in the way there
const NEVER := -999            # and here nothing can stand, whatever the level
var _way_in := -1.0            # until they are worked out
var _took := 0.0               # how long that took last time, in thousandths of a second
var _marks := []
var _view: RideView = null
var _clock := 0.0
var _mat := plan_paint()
var _words := PackedStringArray()
var _head: Track.Head = null
var _first: Track.Head = null    # where the see-through copy was made
var _flip := false               # and on which side it has its platform
var _off := Vector2i.ZERO
var _asked := Vector2i(-1, -1)   # where the pointer wants it; it may stand a step beside that
var _ride: Ride = null
var _note: Label
var _cost: Label
var _go: Button

func _init(k: String, d := {}, move: Ride = null) -> void:
	key = k
	moving = move
	design = d.duplicate()
	if d.has("list"): _words = Track.words(d.list)
func is_track() -> bool: return design.has("list")

func begun() -> void:
	auto_path = g.set_.get("auto_path", true)
	# suggest a place near the middle of the screen
	var m := middle_tile()
	if m.x < 0: m = Vector2i(int(g.view.focus.x), int(g.view.focus.z))
	if moving:
		at = Vector2i(moving.x, moving.y)
		rot = moving.rot
	elif is_track():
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

func tick(dt: float) -> void: # the plan shows what it will do: the wheel turns, the train runs
	_clock += dt
	if _way_in > 0.0:
		_way_in -= dt
		if _way_in <= 0.0: _work_out()
	if _view: _view.frame(_clock, _clock)

func work() -> Array: return ["move" if moving else "place", key]
func where() -> Vector3: return _ride.middle() if _ride else Vector3.INF
func held() -> Dictionary:
	if _ride == null: return {}
	var o := { o = fits, e = flat(way.line + way.lead + way.exit) if way and fits else [] }
	if is_track(): o.merge({ k = "track", r = key, h = [_head.x2, _head.z2, _head.y, _head.way], w = " ".join(_words), c = design.get("cols", []), l = bool(design.get("flip", false)) })
	else: o.merge({ k = "ride", r = key, x = at.x, y = at.y, z = _ride.z, q = rot })
	return o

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
		if auto_path and Catalog.RIDES.has(key): _stand()
		else:
			if free_turn: _face()
			_slide()
	_show()
## A ride stands where its queue line fits in between it and the path.
func _stand() -> void:
	var r := Ride.new().setup(key)
	var mid_ := Vector2(at) + Vector2(g.park_size(key, rot)) * 0.5
	var pick := [at, rot]
	var best := 1e9
	for o: Vector2i in _round():
		if o.length() >= best: break
		for q in ([rot, (rot + 1) % 4, (rot + 3) % 4, (rot + 2) % 4] if free_turn else [rot]):
			var c := Vector2i((mid_ - Vector2(g.park_size(key, q)) * 0.5).round()) + o
			if not Land.inside(c.x, c.y): continue
			r.place(c.x, c.y, g.park.land.height(c.x, c.y), q)
			var k := Planner.rows(g.park, r)
			var v: float = o.length() + (0.0 if q == rot else 0.2) + ([6.0, 0.8, 0.0, 0.3, 0.7, 1.2][k] if k >= 0 else 2.6)
			if v >= best or _barred(r) or _can(c, q).why != "": continue
			best = v
			pick = [c, q]
	at = pick[0]
	rot = pick[1]
static var _ring: Array[Vector2i] = []
static func _round() -> Array[Vector2i]: # nearest first
	if _ring.is_empty():
		for j in range(-5, 6): for i in range(-5, 6): _ring.append(Vector2i(i, j))
		_ring.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.length_squared() < b.length_squared())
	return _ring
## Is something in the way for sure? Only a quick look before the rules are asked: many places are tried at every step of a finger, and most fall over a tile that was looked at before.
func _barred(r: Ride) -> bool:
	_around()
	var no := false
	var even := true
	for j in range(r.y, r.y + r.d):
		for i in range(r.x, r.x + r.w):
			var t := Vector2i(i, j)
			var v: int = _tiles.get(t, 0)
			if v == 0:
				v = _tile(t, r.def)
				_tiles[t] = v
			if v == NEVER: return true
			no = no or v < 0
			even = even and absi(v) - 1 == r.z
	if not no or not even: return false # uneven ground is for the rules
	for l: int in g.park.net.columns.get(Vector2i(r.door.x, r.door.y), []): if l != r.z: return false # it may stand as high as the path there
	return true
func _tile(t: Vector2i, def: Dictionary) -> int:
	var p := g.park
	if p.ours(t.x, t.y) != "" or (p.land.wet(t.x, t.y) and not def.has("lake")): return NEVER
	var lv := p.land.height(t.x, t.y)
	var high := int(def.get("h", 5))
	for e in p.busy.get(t, []):
		if e[2] == -2 or (moving and (e[2] == moving.id or (Park.is_path(e[2]) and p.line_tiles(moving).has(t)))): continue
		if lv * 2 < e[1] and (lv + high) * 2 > e[0]: return -1 - lv
	return lv + 1
func _can(c: Vector2i, q: int) -> Dictionary: return g.park.may_place(key, c.x, c.y, q, moving.id if moving else 0, g.park.line_tiles(moving) if moving else {})
func _slide() -> void: # half on a path or on a neighbour: stand beside it instead
	if _can(at, rot).why == "": return
	var was := at
	var was_rot := rot
	for o: Vector2i in NEAR:
		at = was + o
		rot = was_rot
		if free_turn: _face()
		if _can(at, rot).why == "": return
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
		c = g.park.may_track(key, _head, _words, design.get("flip", false))
	else: c = _can(at, rot)
	_ride = c.ride
	why = c.why
	cost = c.cost - (moving.value() if moving else 0)
	var poor := g.park._afford(cost)
	if why == "" and poor != "": why = poor
	if why == "" and g.co.crews_free() < 1 and not moving: why = "All your crews are busy."
	fits = why == ""
	if not is_track(): # stand where it would stand
		var z: int = c.z if c.z > 0 else g.park.land.height(clampi(at.x + _ride.w / 2, 0, Land.N - 1), clampi(at.y + _ride.d / 2, 0, Land.N - 1))
		_ride.place(at.x, at.y, z, rot)
	if design.has("cols"):
		_ride.cols.clear()
		for q in design.cols: _ride.cols.append(Color(str(q)))
	_ride.job = ""
	_ride.built = true
	if _view and is_track() and _flip != _ride.flip: # its platform is on the other side now
		_view.queue_free()
		_view = null
	if _view == null: # made once, then only moved about
		_flip = _ride.flip
		_view = RideView.new()
		_view.land = g.park.land
		_view.fake = true
		var m := g.world.mats.duplicate()
		m.solid = _mat
		m.erase("fx")
		m.erase("rider") # it is a plan, nobody sits in it yet
		g.world.holder.add_child(_view)
		_view.setup(_ride, m)
		_first = _head
	elif is_track(): _view.transform = Transform3D(_head.turn(), _head.spot()) * Transform3D(_first.turn(), _first.spot()).affine_inverse()
	else: _view.stand(_ride)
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
	_marks = marks
	way = null
	_way_in = -1.0
	if fits and auto_path and _ride.sort != "shop":
		if _took < 9.0: _work_out()
		else: _way_in = 0.07 # a slow phone waits until the finger rests
	if way == null: _paint()
## The queue line and the way out for where it stands now.
func _work_out() -> void:
	_way_in = -1.0
	var t := Time.get_ticks_usec()
	_ride.id = moving.id if moving else 0
	var room := Planner.ground_of(_ride)
	way = Approach.plan(g.park, _ride, room, -1, moving.id if moving else 0, Approach.LONG, _around() if moving == null else null)
	if is_track() and Approach.other_side(g.park, _ride, way, _around()): # much better from the other side of the station
		design.flip = not design.get("flip", false)
		(func() -> void: if g.tool == self: _show()).call_deferred()
	_took = lerpf(_took, (Time.get_ticks_usec() - t) / 1000.0, 0.4)
	_then = _now()
	_paint()
func _now() -> Array: return [g.park.net.version, g.park.busy.size(), g.park.on_tile.size(), g.park.digs.size(), g.park.rides.size()]
## The ground as it was a moment ago, so that not every step of a finger looks at every tile again.
func _around() -> Approach:
	var p := g.park
	var now := Time.get_ticks_msec()
	if _known.is_empty() or now - _known[0] > 1500 or maxi(absi(_known[1].x - at.x), absi(_known[1].y - at.y)) > 30 or _known.slice(2) != _now():
		_known = [now, at] + _now()
		_ground = null
		_tiles.clear()
	if _ground == null and not Catalog.SHOPS.has(key): _ground = Approach.survey(p, at, Planner.Steps.new(p, at, 45))
	return _ground
func _paint() -> void:
	var marks := _marks.duplicate()
	var doors := []
	if way and fits:
		for q in way.line: marks.append([q.x, q.y, way.level, QueueTool.LINE])
		for q in way.lead: marks.append([q.x, q.y, -1, PATH])
		for q in way.exit.slice(0, -1): marks.append([q.x, q.y, -1 if g.park.land.height(q.x, q.y) != _ride.z else _ride.z, PATH])
	doors.append([_ride.door.x, _ride.door.y, _ride.z, Color("#3cb8b4")])
	if _ride.sort != "shop": doors.append([_ride.out.x, _ride.out.y, _ride.z, Color("#f2a33a")])
	g.world.mark(marks, doors)
	_words_now()
const PATH := Color("#f0d8a8")
func _words_now() -> void:
	if _note == null or not is_instance_valid(_note): return
	var t := why
	var red := why != ""
	if why != "": pass
	elif _ride.sort == "shop": t = "The teal tile is where guests stand."
	elif way == null: t = "Teal: way in. Orange: way out."
	elif way.tight: t = "The way in lies right on the path. A step back leaves room for a queue line."
	elif way.why != "":
		t = "No clear way from the teal tile to a path."
		red = true
	elif way.why_out != "":
		t = "No clear way from the orange tile to a path."
		red = true
	elif way.plain: t = "No room for a queue line here, only for a path."
	else: t = "Queue line for %d and a way out%s." % [Approach.room(way.line.size()), ": " + UiText.money(way.price()) if not g.co.free else ""]
	_note.text = t
	_note.add_theme_color_override("font_color", UI.RED if red else UI.SOFT)
	_cost.text = UiText.money(cost) if not g.co.free else "Free"
	_go.disabled = not fits

func build() -> void:
	if not fits:
		g.no(why)
		return
	var shown := way if way and _then == _now() else null
	if moving:
		if g.act({ a = "move", id = moving.id, x = at.x, y = at.y, r = rot }):
			if auto_path and g.link_paths(moving, shown) != "": g.hud.toast("Lay a path to the teal tile so guests can get in.", "i_warn")
			g.drop_tool()
		return
	var m := { a = "build", k = key, n = g.fresh_name(design.get("name", _ride.def.name)) }
	if is_track():
		_best_side()
		shown = way if way and _then == _now() else null
		m.s = [_head.x2, _head.z2, _head.y, _head.way]
		m.l = " ".join(_words)
		m.flip = design.get("flip", false)
		if design.has("cols"): m.c = design.cols
	else: m.merge({ x = at.x, y = at.y, r = rot })
	if not g.act(m): return
	var r: Ride = g.park.rides.values()[-1]
	if auto_path and g.link_paths(r, shown) != "": g.hud.toast("Lay a path to the teal tile so guests can get in.", "i_warn")
	if r.sort == "shop" and not g.phone and g.co.crews_free() > 0: # stalls often come in rows
		_show()
		return
	g.drop_tool()
	if g.phone: see(r)

func _best_side() -> void: # built before the paths were worked out
	if auto_path and way == null: _work_out()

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
	UI.put(top, [UI.icon("i_cash"), _cost, UI.icon("i_clock"), UI.text(UiText.time(_ride.build_time()) if not g.co.free and not moving else "now", "bold")])
	side.add_child(top)
	_note = UI.text("", "text", UI.SOFT, true)
	_note.custom_minimum_size = Vector2(150, 20)
	side.add_child(_note)
	UI.put(h, [UI.icon(key, true), side])
	_go = big("Put it here" if moving else "Build", "green", build, "i_hammer")
	var path := UI.button("Path" + (" on" if auto_path else " off"), "gold" if auto_path else "paper", func() -> void:
		auto_path = not auto_path
		g.set_.auto_path = auto_path
		_show()
		g.hud.tool_bar(), "t_pathy", "text")
	path.tooltip_text = "Lays the queue line and the paths by itself"
	var c := frame_bar([h], [leave_button(), big("↻", "blue", turn), path, _go])
	_words_now()
	return c

class_name QueueTool
extends Tool
## Changes the queue line of a ride. Take hold of it anywhere, or at the teal door, and draw where it should go from there: what lay beyond goes.
## Going back over it makes it shorter. It never joins another line. Longer, Shorter and Fold it do it alone.

const LINE := Color("#4f9ee8")
const OLD := Color(0.89, 0.42, 0.36, 0.55)
const DOOR := Color("#3cb8b4")
const END := Color("#6cd46c")
const LOOSE := Color("#f2a33a")
const NEAR := 4                      # how close the view comes on a phone: a tile is wider than a finger there
var ride: Ride = null
var _was: Array[Vector3i] = []       # the line as it lies, door first
var _way: Array[Vector3i] = []       # and as it is being drawn
var _goal := Vector3i(-1, -1, -1)    # the path where the drawn line ends
var _at := Vector2i(-1, -1)          # the tile that the finger was on last
var _drawn := false
var _bad := ""
var _version := -1
var _note: Label
var _room: Label

func _init(r: Ride = null) -> void: ride = r
func begun() -> void:
	RenderingServer.global_shader_parameter_set("grid", 1.0)
	if ride: _look(ride)
	else:
		_near_middle()
		_show()
	g.hint("queue")
func stop() -> void:
	RenderingServer.global_shader_parameter_set("grid", 0.0)
	step_up()
	g.world.mark([])

func work() -> Array: return ["queue"]
func where() -> Vector3:
	if ride == null: return Vector3.INF
	var p: Vector3i = _way[-1] if not _way.is_empty() else _door()
	return Vector3(p.x + 0.5, p.z * Land.STEP, p.y + 0.5)
func held() -> Dictionary: return { k = "queue", c = flat(_way), o = _bad == "" } if ride and not _way.is_empty() else {}

func choose(r: Ride) -> void:
	ride = r
	_bad = ""
	_read()
	_show()
	g.hud.tool_bar()
func _look(r: Ride) -> void: # close enough to draw with a finger
	choose(r)
	if g.phone and g.view.zoom < NEAR:
		_near = g.view.zoom
		_far = NEAR
		g.view.zoom = NEAR
	var d := r.ahead()
	var front := Vector3(Land.DX[d], 0, Land.DY[d])
	for turn in [0, 1, -1]: # the ride itself would hide a line that lies behind it
		if (g.view.basis_now().rotated(Vector3.UP, turn * PI * 0.5) * Vector3.BACK).dot(front) > 0.1:
			if turn != 0: g.rotate_view(turn)
			break
	var c := Vector2(r.door.x + 0.5, r.door.y + 0.5)
	for p in _was: c = c.lerp(Vector2(p.x + 0.5, p.y + 0.5), 1.0 / (_was.size() + 1))
	g.go_to(Vector3(c.x, r.z * Land.STEP, c.y))
func _near_middle() -> void: # the ride nearest to the middle of the screen, when there is one close by
	var m := middle_tile()
	var best := 14.0
	for r: Ride in g.park.rides.values():
		var d := Vector2(r.door.x - m.x, r.door.y - m.y).length()
		if r.sort != "shop" and d < best:
			best = d
			ride = r
	if ride: _read()
func _read() -> void:
	_was.clear()
	_way.clear()
	_version = g.park.net.version
	_goal = Vector3i(-1, -1, -1)
	if ride == null or not g.park.rides.has(ride.id): return
	var net := g.park.net
	var l := g.park.line_of(ride)
	for i in l: _was.append(net.cell[i])
	if not l.is_empty():
		for d in 4:
			var o := net.link[l[-1] * 4 + d]
			if o >= 0 and net.queue[o] == 0: _goal = net.cell[o]
	_way = _was.duplicate()

# ---- the finger
func _under(p: Vector2) -> Vector3i:
	var q := g.world.pick(p)
	if q.has("path"): return g.park.net.cell[q.path]
	var lv := ride.door.z if ride else 0
	var t := tile_at(p)
	if ride: # the finger moves over the height of the line
		var s := g.world.plane_at(p, lv * Land.STEP)
		t = Vector2i(clampi(int(s.x), 0, Land.N - 1), clampi(int(s.z), 0, Land.N - 1))
	return Vector3i(t.x, t.y, Planner.level_of(g.park, t.x, t.y)) if t.x >= 0 else Vector3i(-1, -1, -1)
func press(p: Vector2) -> void:
	grabs = false
	_drawn = false
	_bad = ""
	if ride and not g.park.rides.has(ride.id): ride = null
	var s := _under(p)
	if s.x < 0: return
	_read()
	var hold := _hold(s)
	if hold < 0: # another line, or the door of another ride?
		var other: Ride = null
		var i: int = g.park.net.at.get(s, -1)
		if i >= 0 and g.park.net.queue[i] == 1: other = g.park.line_owner(i)
		if other == null: other = _door_near(s)
		if other:
			choose(other)
			hold = _hold(s)
	if hold < 0: return
	grabs = true
	_at = Vector2i(s.x, s.y)
	_way = _was.slice(0, hold + 1) if not _was.is_empty() else ([_door()] as Array[Vector3i])
	_goal = Vector3i(-1, -1, -1)
	if _at != Vector2i(_way[-1].x, _way[-1].y): # beside the end: go on from there
		_at = Vector2i(-1, -1)
func _door() -> Vector3i: return Vector3i(ride.door.x, ride.door.y, ride.door.z)
## Which piece of the chosen line the finger holds, or -1. A finger is wider than a tile, so one beside the end or the door counts too.
func _hold(s: Vector3i) -> int:
	if ride == null: return -1
	for k in _was.size(): if _was[k].x == s.x and _was[k].y == s.y: return k
	if not _was.is_empty() and _by(_was[-1], s) and not g.park.net.has(s): return _was.size() - 1
	return 0 if _by(ride.door, s) and (_was.is_empty() or not g.park.net.has(s)) else -1
static func _by(a: Vector3i, b: Vector3i) -> bool: return maxi(absi(a.x - b.x), absi(a.y - b.y)) <= 1
func _door_near(s: Vector3i) -> Ride:
	var q := g.world.pick(g._start)
	if q.has("ride") and (q.ride as Ride).sort != "shop": return null # a tap on a ride chooses it when the finger goes up
	for r: Ride in g.park.rides.values(): if r.sort != "shop" and _by(r.door, s) and (g.park.net.find(r.door.x, r.door.y, r.door.z, 1) < 0 or (r.door.x == s.x and r.door.y == s.y)): return r
	return null
func drag(p: Vector2) -> void:
	if _way.is_empty(): return
	var s := _under(p)
	var t := Vector2i(s.x, s.y)
	if s.x < 0 or t == _at: return
	_at = t
	_bad = ""
	for k in _way.size():
		if _way[k].x == t.x and _way[k].y == t.y: # back over the line: it gets shorter
			_way.resize(k + 1)
			_goal = Vector3i(-1, -1, -1)
			_drawn = _drawn or _way.size() < _was.size()
			_show()
			return
	var more := _trail(t)
	if more.is_empty(): _bad = _why_not(s)
	else:
		_drawn = true
		_goal = Vector3i(-1, -1, -1)
		var last: Vector3i = more[-1]
		var i: int = g.park.net.at.get(last, -1)
		if i >= 0 and g.park.net.queue[i] == 0:
			_goal = last
			more.resize(more.size() - 1)
		_way.append_array(more)
	_show()
func let_go(_p: Vector2) -> void: # then nothing changes
	_read()
	_show()
func release(p: Vector2, tapped: bool) -> void:
	if tapped or not _drawn:
		_read()
		if tapped:
			var q := g.world.pick(p)
			if q.has("ride"):
				if (q.ride as Ride).sort == "shop": g.no("Stalls have no queue line.")
				else: choose(q.ride)
		_show()
		return
	_drawn = false
	if _way != _was or _goal.x >= 0: put(_cells(_way, _goal))
	_read()
	_show()
	g.hud.tool_bar()

## The way from the end of the drawn line to a tile, past everything in the way. Not far: a finger hardly jumps.
func _trail(t: Vector2i) -> Array[Vector3i]:
	var none: Array[Vector3i] = []
	var a := _way[-1]
	if absi(a.x - t.x) + absi(a.y - t.y) > 40: return none
	var own := {}
	for q in _way: own[Vector2i(q.x, q.y)] = true
	var back := { Vector2i(a.x, a.y): Vector3i(-1, -1, -1) }
	var spot := { Vector2i(a.x, a.y): a }
	var todo: Array[Vector2i] = [Vector2i(a.x, a.y)]
	var k := 0
	while k < todo.size() and k < 700:
		var p := todo[k]
		k += 1
		if p == t: break
		var here: Vector3i = spot[p]
		if _is_path(here): continue # the line ends at a path
		for d in 4:
			var q := p + Vector2i(Land.DX[d], Land.DY[d])
			if back.has(q) or own.has(q) or not Land.inside(q.x, q.y): continue
			var lv := here.z
			for l in g.park.net.columns.get(q, []): if absi(l - here.z) <= 1: lv = l
			var n := Vector3i(q.x, q.y, lv)
			if not _can(n) or (_is_path(n) and q != t): continue
			back[q] = here
			spot[q] = n
			todo.append(q)
	if not spot.has(t): return none
	var o: Array[Vector3i] = []
	var c: Vector3i = spot[t]
	while c != a:
		o.append(c)
		c = back[Vector2i(c.x, c.y)]
	o.reverse()
	return o if _way.size() + o.size() <= Park.LINE else none
func _is_path(p: Vector3i) -> bool:
	var i: int = g.park.net.at.get(p, -1)
	return i >= 0 and g.park.net.queue[i] == 0
func _can(p: Vector3i) -> bool:
	var i: int = g.park.net.at.get(p, -1)
	if i >= 0: return g.park.net.queue[i] == 0 and g.park.net.ramp[i] > 3 or _was.has(p)
	return absi(g.park.land.height(p.x, p.y) - p.z) <= 2 and g.park.may_path(p, 255) == "" and not _kept_free(p)
func _kept_free(p: Vector3i) -> bool: # where others come in or out
	for r: Ride in g.park.rides.values():
		if absi(r.z - p.z) <= 2 and ((r.out.x == p.x and r.out.y == p.y) or (r != ride and r.door.x == p.x and r.door.y == p.y)): return true
	return false
func _why_not(s: Vector3i) -> String:
	var i: int = g.park.net.at.get(s, -1)
	if i >= 0 and g.park.net.queue[i] == 1:
		var r := g.park.line_owner(i)
		return "That is the queue line of %s." % r.title if r else "Another queue line lies there."
	if _way.size() > Park.LINE - 3: return "That is long enough for anybody."
	if _kept_free(s): return "Somebody comes in or out there."
	var no := g.park.may_path(s, 255)
	return no if no != "" else "There is no way around."

# ---- changes
static func _cells(way: Array[Vector3i], goal: Vector3i) -> Array:
	var c := []
	for p in way: c.append_array([p.x, p.y, p.z, 255])
	if goal.x >= 0: c.append_array([goal.x, goal.y, goal.z, 255])
	return c
func put(c: Array) -> bool:
	for k in range(0, c.size(), 4): # slopes that are there already stay
		var i: int = g.park.net.at.get(Vector3i(c[k], c[k + 1], c[k + 2]), -1)
		if i >= 0: c[k + 3] = g.park.net.ramp[i]
	if not g.act({ a = "queue", id = ride.id, c = c }): return false
	if g.sound: g.sound.play("path")
	return true
func longer() -> void:
	var c := Approach.longer(g.park, ride)
	if c.is_empty(): g.no("There is no room beside it. Draw it by hand." if _was.size() < Park.LINE - 2 else "That is long enough for anybody.")
	elif put(c): _after()
func shorter() -> void:
	var c := Approach.shorter(g.park, ride)
	if not c.is_empty():
		if put(c): _after()
	elif _was.size() > 3: # it runs straight: its last pieces become ordinary path
		if put(_cells(_was.slice(0, -2), Vector3i(-1, -1, -1))): join()
	else: g.no("It cannot be shorter.")
func fold() -> void:
	var no := g.fold_line(ride)
	if no != "": g.no(no)
	else:
		if g.sound: g.sound.play("path")
		_after()
func join() -> void: # an ordinary path from its end to the nearest one
	var c := Approach.join(g.park, ride)
	if c.is_empty(): g.no("There is no clear way from here to a path.")
	elif g.act({ a = "path", c = c, s = g.last_path, k = 1 }):
		if g.sound: g.sound.play("path")
		_after()
func _after() -> void:
	_read()
	_show()
	g.hud.tool_bar()
func loose() -> bool: return ride != null and not _was.is_empty() and _goal.x < 0
func tick(_dt: float) -> void: # somebody else changed the paths
	if _version == g.park.net.version or grabs and _drawn: return
	if ride and not g.park.rides.has(ride.id): ride = null
	_after()

# ---- what one sees
func _show() -> void:
	var marks := []
	var above := []
	for r: Ride in g.park.rides.values():
		if r.sort == "shop" or r == ride: continue
		above.append([r.door.x, r.door.y, r.z, Color(DOOR, 0.45)])
	if ride:
		for p in _was: if not _way.has(p): marks.append([p.x, p.y, p.z, OLD])
		for k in _way.size(): above.append([_way[k].x, _way[k].y, _way[k].z, LINE if k < _way.size() - 1 or _goal.x >= 0 else LOOSE])
		if _goal.x >= 0: above.append([_goal.x, _goal.y, _goal.z, END])
		if _way.is_empty(): above.append([ride.door.x, ride.door.y, ride.z, DOOR])
		else: above[-1 - (1 if _goal.x >= 0 else 0) - (_way.size() - 1)] = [_way[0].x, _way[0].y, _way[0].z, DOOR]
	g.world.mark(marks, above)
	_say()
func _say() -> void:
	if _note == null or not is_instance_valid(_note): return
	var t := ""
	var bad := _bad != ""
	if bad: t = _bad
	elif ride == null: t = "Tap a ride, or draw a line from a teal door."
	elif _drawn: t = "Let go at a path, and it joins there." if _goal.x < 0 else "It joins the path here."
	elif _was.is_empty(): t = "No line yet. Draw one from the teal door to a path, or let it be folded."
	elif _goal.x < 0:
		t = "Its end does not reach a path yet."
		bad = true
	else: t = "Hold it anywhere and draw where it should go."
	_note.text = t
	_note.add_theme_color_override("font_color", UI.RED if bad else UI.SOFT)
	if ride == null: _room.text = ""
	else: _room.text = "Room for %d" % Approach.room(_way.size())
func bar() -> Control:
	var v := UI.col(3)
	var top := UI.row(4)
	var n := UI.called(ride.title if ride else "Queue lines", 130.0)
	_room = UI.text("", "bold", UI.BLUE)
	UI.put(top, [UI.icon("t_pathy"), n, UI.spring(), _room])
	v.add_child(top)
	_note = UI.text("", "text", UI.SOFT, true)
	_note.custom_minimum_size = Vector2(150, 20)
	v.add_child(_note)
	var h := UI.row(3)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(leave_button())
	if ride:
		if not _was.is_empty():
			var a := UI.button("Shorter", "paper", shorter, "", "text")
			var b := UI.button("Longer", "paper", longer, "", "text")
			UI.put(h, [a, b])
		if loose(): h.add_child(UI.button("Join it", "gold", join, "", "text"))
		h.add_child(UI.button("Fold it for me", "gold" if _was.is_empty() else "paper", fold, "", "text"))
	h.add_child(UI.button("Paths", "paper", func() -> void: g.take_tool(func() -> Tool: return PathTool.new()), "", "text"))
	v.add_child(h)
	_say()
	return v

class_name TrackTool
extends Tool
## The designer for coasters, flumes, slides, rapids, railways and karts. First a station is put down, then every button adds one piece.
## When the line is closed a test train runs at once and the ratings appear.

const TURNS := ["l1", "l2", "l3", "sl", "st", "sr", "r3", "r2", "r1"]
const SLOPES := [[-3, "p_down3"], [-2, "p_down2"], [-1, "p_down"], [0, "p_flat"], [1, "p_up"], [2, "p_up2"], [3, "p_up3"]]
const EXTRAS := ["stn", "brk", "blk", "bst", "pho", "fall", "churn", "u03", "d03", "lp", "bl", "ck", "br", "zg", "im", "dv"]
const BIT := 6                 # pieces in one mesh, so only the last few are ever rebuilt
var key := ""
var def := {}
var cols: Array[Color] = []
var head: Track.Head = null    # where the station starts
var list := PackedStringArray()
var flip := false
var chain := true
var bank := true
var left := false              # which way loops and rolls go
var line := {}
var result := {}
var placing := true
var stations := 3
var name_ := ""
var _bits := {}                # number -> [key, node]
var _arrow := MeshInstance3D.new()
var _ghost := plan_paint()
var _show_: RideView = null    # the finished ride with its test train
var _root := Node3D.new()
var _why := ""
var _cost := 0
var _bad := false
var _hold := Vector2.ZERO
var _cells: Array = []
var _job: Planner.WayHome = null   # looking for the way home, a little every frame
var _before := PackedStringArray() # the track as it was before "Finish it for me": undo brings it back
var _walled := false           # finished, but guests cannot reach the doors
var _sided := false            # the player has picked the side of the doors
var _steps: Planner.Steps = null    # how far it is to a path from around here
var _steps_v := -1
var _mine := false             # somebody has worked on it, and it is neither built nor kept as a blueprint. See remember()
var _was := {}                 # what remember() kept, when this goes on from there
var _kept := false             # what is kept is this track, and not an older one that this one has not replaced yet

func _init(k: String, from := {}) -> void:
	key = k
	def = Catalog.TRACKS[k]
	for c in def.cols: cols.append(Color(str(c)))
	bank = def.bank
	stations = maxi(2, ceili(1.0 + (int(def.cars) - 1) * float(def.gap)))
	chain = not def.has("power") and not def.has("boost")
	name_ = def.name
	if from.has("list"):
		for w in Track.words(from.list):
			if Track.piece(w).is_empty(): break
			list.append(w)
		for i in mini(cols.size(), from.get("cols", []).size()): cols[i] = Color(str(from.cols[i]))
		if from.has("s"):
			_was = from
			chain = from.chain
			bank = from.bank
			left = from.left
		stations = 0
		while stations < list.size() and list[stations] == "stn": stations += 1
		flip = from.get("flip", false)
		_sided = from.get("side", false)
		name_ = from.get("name", name_)
	else: for i in stations: list.append("stn")

func begun() -> void:
	g.world.holder.add_child(_root)
	var k := Kit.new()
	k.paint("#6cd46c", 0, 1.0).box(Vector3(0.2, 0.0, 0), Vector3(0.4, 0.10, 0.16)).tri(Vector3(0.95, 0.05, 0), Vector3(0.4, 0.05, -0.3), Vector3(0.4, 0.05, 0.3)).tri(Vector3(0.95, 0.05, 0), Vector3(0.4, 0.05, 0.3), Vector3(0.4, 0.05, -0.3))
	_arrow.mesh = k.mesh()
	_arrow.material_override = g.world.mats.solid
	_arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(_arrow)
	RenderingServer.global_shader_parameter_set("grid", 1.0)
	_mine = not _was.is_empty()
	_kept = _mine
	if _mine and _put_back(): return
	# a first guess for the station: beside a path near the middle of the screen
	var m := middle_tile()
	if m.x < 0: m = Vector2i(int(g.view.focus.x), int(g.view.focus.z))
	head = Track.Head.on(m, g.park.land.height(m.x, m.y) * 2 + _deck(), 1)
	if list.size() > stations: # changing a saved design: put it where it fits
		line = Track.line(head, list)
		var f := find_room(key, list, flip) if closed() else {}
		if not f.is_empty():
			head = Track.Head.new(int(f.s[0]), int(f.s[1]), int(f.s[2]), int(f.s[3]))
			flip = f.flip
		if g.phone: (func() -> void: show_whole(head.spot(), line.pos)).call_deferred()
	else:
		var best := INF
		var side := false
		for j in range(-7, 8):
			for i in range(-7, 8):
				var t := m + Vector2i(i, j)
				var d := float(i * i + j * j)
				if d >= best: continue
				for w in 8:
					var h := Track.Head.on(t, g.park.land.height(clampi(t.x, 0, Land.N - 1), clampi(t.y, 0, Land.N - 1)) * 2 + _deck(), w % 4)
					flip = w > 3
					var worth := d + (_ways(h, flip) - LINE) * 4.0
					if worth >= best or _site(h) != "": continue
					worth += (27 - _free_ends(h)) * 5.0
					if worth >= best: continue
					best = worth
					head = h
					side = flip
		flip = side
	_changed()
func stop() -> void:
	remember(false)
	if _mine: g.save_soon(1.5)
	step_up()
	_root.queue_free()
	g.world.mark([])
	RenderingServer.global_shader_parameter_set("grid", 0.0)
	RenderingServer.global_shader_parameter_set("xray", 0.0)
func _deck() -> int: return 7 if def.has("under") else 2
## A track that is not built yet must not be lost, whatever closes the designer: a finger beside Undo, another player, a phone that forgets the page. Open: it was still in hand.
func remember(open: bool) -> void:
	if not _mine: return
	if list.size() <= stations:
		if _kept: g.drafts.erase(key)
		return
	_kept = true
	g.drafts[key] = { list = " ".join(list), n = list.size(), s = [head.x2, head.z2, head.y, head.way], flip = flip, side = _sided, name = name_, cols = _html(), chain = chain, bank = bank, left = left, here = g.co.here, open = open }
func _forget() -> void: # it is built, or a blueprint now
	_mine = false
	if _kept: g.drafts.erase(key)
	_kept = false
	g.save_soon(1.5)
## Back to where it was. False when something else stands there now, or in another park: then it has to be put down again.
func _put_back() -> bool:
	if str(_was.here) != g.co.here: return false
	head = Track.Head.new(int(_was.s[0]), int(_was.s[1]), int(_was.s[2]), int(_was.s[3]))
	head = Track.Head.on(head.tile(), g.park.land.height(head.tile().x, head.tile().y) * 2 + _deck(), head.way) # the ground may lie lower now
	line = Track.line(head, list)
	_cells = Track.cells(line, list, def.has("under"))
	if _spot() != "": return false
	placing = false
	_changed()
	if closed(): _finished()
	else: _follow.call_deferred()
	return true
func leave_button() -> Button: return UI.button("✕", "paper", _leave)
func _leave() -> void:
	g.drop_tool()
	if _mine and g.drafts.has(key): g.kept(key)
func _html() -> Array: return cols.map(func(c: Color) -> String: return c.to_html(false))
func work() -> Array: return ["track", key, list.size()]
func where() -> Vector3: return end().spot() if head and line.has("heads") else Vector3.INF
func held() -> Dictionary: return { k = "track", r = key, h = [head.x2, head.z2, head.y, head.way], w = " ".join(list), c = _html(), l = flip, o = not _bad } if head else {}
func end() -> Track.Head: return line.heads[-1] if line.has("heads") else head
func closed() -> bool: return line.get("closed", false)

# ---- the station
func _site(h: Track.Head) -> String: # may a station stand here?
	var words := PackedStringArray()
	for i in stations: words.append("stn")
	var ln := Track.line(h, words)
	var no := g.park.track_blocked(Track.cells(ln, words, def.has("under")))
	if no != "": return no
	var q := (h.way + (3 if flip else 1)) % 4
	for i in stations:
		var p := h.tile() + Vector2i(Land.DX[h.way], Land.DY[h.way]) * i + Vector2i(Land.DX[q], Land.DY[q])
		if g.park.ours(p.x, p.y) != "": return g.park.ours(p.x, p.y)
		var z := (h.y - _deck()) / 2
		var c := g.park.clash(p.x, p.y, z * 2, z * 2 + 6)
		if c != 0 and c != -2: return "The platform needs one clear row beside the station."
		if absi(g.park.land.height(p.x, p.y) - z) > 4: return "The ground is too steep for a platform here."
	var r := Ride.new().setup(key)
	r.lay(h, words, flip)
	no = g.park.on_a_line(r)
	if no != "": return no
	for e: int in [-1, stations]: # a train has to get out, and home again
		var p := h.tile() + Vector2i(Land.DX[h.way], Land.DY[h.way]) * e
		if g.park.ours(p.x, p.y) != "": return "Leave a tile free at both ends of the station."
		if _barred(p, h.y): return "Leave a tile free at both ends of the station."
	return ""
func _barred(p: Vector2i, y: int) -> bool: # is something in the way of a train here? Some hang below the track
	var c := g.park.clash(p.x, p.y, y - (5 if def.has("under") else 2), y + (1 if def.has("under") else 4))
	return c != 0 and c != -2
func _free_ends(h: Track.Head) -> int: # how open the ground is in front of the station and behind it
	var n := 0
	for e: int in [-5, -4, -3, -2, stations + 1, stations + 2, stations + 3, stations + 4, stations + 5]:
		for s: int in [-1, 0, 1]:
			var p := h.tile() + Vector2i(Land.DX[h.way], Land.DY[h.way]) * e + Vector2i(Land.DX[(h.way + 1) % 4], Land.DY[(h.way + 1) % 4]) * s
			if g.park.ours(p.x, p.y) == "" and not _barred(p, h.y): n += 1
	return n
const LINE := 6.0              # pieces that a queue line needs anyway
## How much path its doors would need there at the very least.
func _ways(h: Track.Head, side: bool) -> float:
	var t := h.tile()
	if _steps == null or _steps_v != g.park.net.version or maxi(absi(t.x - _steps.x0 - _steps.w / 2), absi(t.y - _steps.y0 - _steps.w / 2)) > 14:
		_steps = Planner.Steps.new(g.park, t, 24)
		_steps_v = g.park.net.version
	var q := (h.way + (3 if side else 1)) % 4
	var a := t + Vector2i(Land.DX[q], Land.DY[q]) * 2
	var b := a + Vector2i(Land.DX[h.way], Land.DY[h.way]) * (stations - 1)
	return maxf(LINE, _steps.least(a.x, a.y)) + _steps.least(b.x, b.y)
## Until the player picks a side, the doors are where it is not so far to a path.
func _face() -> void:
	if _sided: return
	var now := _ways(head, flip) + (50.0 if _site(head) != "" else 0.0)
	flip = not flip
	if _ways(head, flip) + (50.0 if _site(head) != "" else 0.0) > now - 1.5: flip = not flip
func _to(t: Vector2i) -> void:
	if t.x < 0 or (head and t == head.tile()): return
	head = Track.Head.on(t, g.park.land.height(t.x, t.y) * 2 + _deck(), head.way)
	_face()
	_changed()
func hover(p: Vector2) -> void: if placing: _to(tile_at(p))
func press(p: Vector2) -> void:
	_hold = p
	if placing and not g.mouse and tile_at(p).distance_squared_to(head.tile()) < 9: grabs = true
func drag(p: Vector2) -> void: if placing and (grabs or g.mouse): _to(tile_at(p))
func release(p: Vector2, tapped: bool) -> void:
	grabs = false
	if not placing: return
	if tapped or g.mouse: _to(tile_at(p))
	if g.mouse and tapped: settle()
func turn() -> void:
	if not placing: return
	head = Track.Head.on(head.tile(), head.y, (head.way + 1) % 4)
	_face()
	_changed()
func _spot() -> String: # may it stand here, as far as it is built?
	var no := _site(head)
	if no != "": return no
	if closed(): return str(g.park.may_track(key, head, list, flip).why)
	return g.park.track_blocked(_cells) if list.size() > stations else ""
func settle() -> void:
	var no := _spot()
	if no != "":
		g.no(no)
		return
	placing = false
	g.sound.play("thud") if g.sound else null
	_changed()
	if closed(): _finished() # a finished design that was opened again
	else: g.hud.tool_bar()
	g.hint("designer")

# ---- adding and taking away
func add(w: String) -> void:
	if closed() or _job: return
	var no := _check(w)
	if no != "":
		g.no(no)
		return
	list.append(w)
	_mine = true
	g.save_soon()
	_before = PackedStringArray()
	if g.sound: g.sound.play("piece")
	var p := Track.piece(w)
	if int(p.so) < 0: chain = false
	_changed()
	_follow()
	if closed(): _finished()
func _check(w: String) -> String: return Planner.piece_blocked(g.park, key, list, end(), _cells, w)
func slope(to: int) -> void:
	var s := end().slope
	var next := s + signi(to - s)
	var w: String = Track.STEPS["%d>%d" % [s, next]]
	add(w + ("+" if chain and (next > 0 or s > 0) else ""))
## One step steeper or flatter. Nothing is steeper than straight up.
static func next_slope(from: int, by: int, steep: int) -> int: var most := mini(steep + 1, 3); return clampi(from + by, -most, most)
func bend(w: String) -> void:
	var s := end().slope
	if w == "st":
		slope(s)
		return
	if s != 0 and w.length() == 2 and w[0] in ["l", "r"]: w = w[0] + ("u" if s > 0 else "d") + w[1]
	if w[0] == "l" or w == "sl": left = true
	if w[0] == "r" or w == "sr": left = false
	add(w + ("~" if bank and Track.piece(w).turn != 0 else "") + ("+" if chain and s > 0 else ""))
func extra(w: String) -> void:
	if w[1] == "0" and end().slope != 0: w = w[0] + "30" # the same button goes over the top, or levels out
	add(w + ("l" if left else "r") if w in ["lp", "bl", "ck", "br", "zg", "im", "dv"] else w)
func undo() -> void:
	if _job: # stop looking
		_job = null
		g.hud.tool_bar()
		return
	if _show_: _drop_show()
	_mine = true
	g.save_soon()
	if not _before.is_empty(): # everything the wand did, at once
		if g.sound: g.sound.play("unpiece")
		list = _before
		_before = PackedStringArray()
		_changed()
		_follow()
		g.hud.tool_bar()
		return
	if list.size() <= stations:
		placing = true
		_changed()
		g.hud.tool_bar()
		return
	list.remove_at(list.size() - 1)
	if g.sound: g.sound.play("unpiece")
	_changed()
	_follow()
	g.hud.tool_bar()
func back() -> bool:
	if placing: return false
	undo()
	return true
func finish() -> void: # finds the way home by itself
	if _job or closed(): return
	_job = Planner.WayHome.new(g.park, key, head, list.duplicate(), flip, chain)
	g.hud.tool_bar()
func _home() -> void: # the looking is done
	var j := _job
	_job = null
	if j.list.is_empty():
		g.no("No way back from here. Come lower, or nearer to the station.")
		g.hud.tool_bar()
		return
	_before = list
	list = j.list
	_mine = true
	g.save_soon()
	if j.back > 0: g.hud.toast("Your last piece had to go to make it fit." if j.back == 1 else "Your last %d pieces had to go to make it fit." % j.back, "i_idea")
	if j.flip != flip: _other_side()
	if g.sound: g.sound.play("wand")
	_changed()
	if closed(): _finished()
func _other_side(why := "The doors are on the other side now, so that guests can get in.") -> void:
	flip = not flip
	g.hud.toast(why, "i_idea")
func _follow() -> void:
	var p := end().spot()
	var s := g.view.to_screen(p)
	var r := Rect2(Vector2.ZERO, g.view.win).grow_individual(-g.view.win.x * 0.2, -g.view.win.y * 0.2, -g.view.win.x * 0.2, -g.view.win.y * 0.36)
	if not r.has_point(s): g.go_to(p)

# ---- drawing it
func _changed() -> void:
	line = Track.line(head, list)
	_cells = Track.cells(line, list, def.has("under"))
	_cost = Track.cost(def, list)
	var no := _spot() if placing else ""
	_why = no
	_bad = no != ""
	result = Physics.run(def, list, line, not closed()) if not placing else {}
	_ghost.set_shader_parameter("wash", Color(0.42, 0.86, 0.46, 0.22) if not _bad else Color(0.95, 0.25, 0.25, 0.55))
	var me := func(x: int, y: int, a: int, b: int) -> bool: return g.world._taken(-99, x, y, a, b) or _own(x, y, a, b)
	var tm := TrackMesh.new().setup(def, cols, list, line, g.world._land_at, me)
	var n := ceili(list.size() / float(BIT))
	for i in _bits.keys():
		if i >= n:
			_bits[i][1].queue_free()
			_bits.erase(i)
	for i in n:
		var a := i * BIT
		var b := mini(list.size(), a + BIT)
		var id := "%d %d %d %d %s %s %s" % [line.heads[a].x2, line.heads[a].z2, line.heads[a].y, line.heads[a].way, " ".join(list.slice(a, b)), placing, str(_bad)]
		if _bits.has(i) and _bits[i][0] == id: continue
		if _bits.has(i): _bits[i][1].queue_free()
		var k := Kit.new()
		var w := Kit.new()
		for j in range(a, b): tm.piece(k, w, j)
		var node := Node3D.new()
		var mi := MeshInstance3D.new()
		mi.mesh = k.mesh()
		mi.material_override = _ghost if placing else g.world.mats.solid
		node.add_child(mi)
		if not w.empty():
			var wi := MeshInstance3D.new()
			wi.mesh = w.mesh()
			wi.material_override = g.world.mats.flow
			node.add_child(wi)
		_root.add_child(node)
		_bits[i] = [id, node]
	var e := end()
	_arrow.visible = not closed()
	_arrow.transform = Transform3D(e.turn() * Basis(Vector3.BACK, atan(Track.GRAD[absi(e.slope)] * signi(e.slope)) if absi(e.slope) < 3 else PI * 0.5 * signi(e.slope)), e.spot() + Vector3(0, 0.12, 0))
	RenderingServer.global_shader_parameter_set("xray", 1.0 if e.y * Track.HU < g.world._land_at(e.x2 * 0.5, e.z2 * 0.5) - 0.3 else 0.0)
	_marks()
	_words()
func _own(x: int, y: int, a: int, b: int) -> bool:
	for c in _cells: if c[0] == x and c[1] == y and a < c[3] and b > c[2] and b > c[3]: return true
	return false
func _marks() -> void:
	var m := []
	var ok := Color("#6cd46c") if not _bad else Color("#e2574f")
	var q := (head.way + (3 if flip else 1)) % 4
	var z := (head.y - _deck()) / 2
	var n := 0
	for w in list:
		if w != "stn": break
		var t := head.tile() + Vector2i(Land.DX[head.way], Land.DY[head.way]) * n
		if placing: m.append([t.x, t.y, z, ok])
		m.append([t.x + Land.DX[q], t.y + Land.DY[q], z, ok])
		n += 1
	var a := head.tile() + Vector2i(Land.DX[q], Land.DY[q]) * 2
	var b := a + Vector2i(Land.DX[head.way], Land.DY[head.way]) * (n - 1)
	if not placing and not closed():
		var t := end().tile()
		m.append([t.x, t.y, -1, Color("#f2bc52")])
	g.world.mark(m, [[a.x, a.y, z, Color("#3cb8b4")], [b.x, b.y, z, Color("#f2a33a")]])

# ---- done: a test train and the ratings
func _finished() -> void:
	var c := g.park.may_track(key, head, list, flip)
	_walled = false
	if c.why == "" and not Planner.walks_in(g.park, c.ride, Planner.room_of(c.ride)):
		var o := g.park.may_track(key, head, list, not flip)
		if o.why == "" and Planner.walks_in(g.park, o.ride, Planner.room_of(o.ride)):
			_other_side()
			c = o
			_marks()
		else: _walled = Planner.walks_in(g.park, c.ride) or Planner.walks_in(g.park, o.ride) # only when the track itself is to blame
	elif c.why == "" and not _sided and Approach.other_side(g.park, c.ride, Approach.plan(g.park, c.ride, Planner.room_of(c.ride))):
		_other_side("The doors are on the other side now: a shorter way for guests.")
		c = g.park.may_track(key, head, list, flip)
		_marks()
	_why = c.why
	_drop_show()
	if c.why != "":
		if result.get("at", 0) > 0: g.go_to(line.pos[result.at])
		g.no(c.why)
	else:
		_show_ = RideView.new()
		_show_.fake = true
		var r: Ride = c.ride
		r.cols = cols
		r.job = ""
		r.built = true
		r.trains = 1
		_show_.setup(r, g.world.mats)
		_root.add_child(_show_)
		for i in _bits: _bits[i][1].visible = false
		if g.sound: g.sound.play("fanfare")
		show_whole.call_deferred(r.middle(), line.pos)
	g.hud.tool_bar()
func _drop_show() -> void:
	step_up()
	if _show_: _show_.queue_free()
	_show_ = null
	for i in _bits: _bits[i][1].visible = true
func tick(_dt: float) -> void:
	if _show_: _show_.frame(Time.get_ticks_msec() / 1000.0, g.park.now())
	if _job and _job.go(9000): _home()
func paint(i: int, c: Color) -> void:
	cols[i] = c
	_bits.values().map(func(b: Array) -> void: b[1].queue_free())
	_bits.clear()
	_changed()
	if closed(): _finished()
func build() -> void:
	if not closed() or _why != "":
		g.no(_why if _why != "" else "Join the track up with the station first.")
		return
	var m := { a = "build", k = key, s = [head.x2, head.z2, head.y, head.way], l = " ".join(list), flip = flip, n = g.fresh_name(name_), c = _html() }
	if not g.act(m): return
	_forget()
	var r: Ride = g.park.rides.values()[-1]
	if g.link_paths(r) != "": g.hud.toast("Lay a path to the teal tile so guests can get in.", "i_warn")
	g.drop_tool()
	see(r)
func keep() -> void: # into your own drawer of blueprints
	if not g.act({ a = "co", do = "print", p = { name = name_, key = key, list = " ".join(list), flip = flip, cols = _html(), buzz = result.get("buzz", 0), thrill = result.get("thrill", 0), queasy = result.get("queasy", 0), cost = _cost } }): return
	_forget()
	g.hud.toast("Saved to your blueprints.", "i_save")
func rename() -> void:
	g.hud.type_in("Name this ride", name_, func(t: String) -> void:
		if t != "": name_ = t
		g.hud.tool_bar())

func keyed(e: InputEventKey) -> bool:
	if placing or closed(): return false
	match e.keycode:
		KEY_UP: slope(next_slope(end().slope, 1, def.steep))
		KEY_DOWN: slope(next_slope(end().slope, -1, def.steep))
		KEY_LEFT: bend("l2" if not def.tight or e.shift_pressed else "l1")
		KEY_RIGHT: bend("r2" if not def.tight or e.shift_pressed else "r1")
		KEY_SPACE: bend("st")
		KEY_BACKSPACE: undo()
		_: return false
	return true

# ---- the bar
var _info: Label
var _speed: Label
var _money: Label
var _enable: Array = []       # [button, function that says whether it can be used]
func _words() -> void:
	if _info == null or not is_instance_valid(_info): return
	_money.text = UiText.money(_cost) if not g.co.free else "Free"
	var t := "%d pieces, %d m" % [list.size(), roundi(line.length * 4.0)]
	var h := roundi((end().y - head.y) * Track.HU * 4.0)
	_speed.text = "%d km/h" % roundi(float(result.get("end", 0.0)) * 14.4)
	_info.text = "%s, %+d m high" % [t, h]
	_info.add_theme_color_override("font_color", UI.SOFT)
	_speed.add_theme_color_override("font_color", UI.INK)
	if _bad or _why != "":
		_info.text = _why
		_info.add_theme_color_override("font_color", UI.RED)
	elif not closed() and result.get("why", "") != "":
		_speed.text = "stuck"
		_speed.add_theme_color_override("font_color", UI.RED)
		_info.text = "A train would stop before it gets here. Add chain, or a bigger drop."
		_info.add_theme_color_override("font_color", UI.RED)
	for q in _enable: q[0].disabled = not q[1].call()
var _bh := 25.0                   # how tall the piece buttons are
func bar() -> Control:
	_enable.clear()
	if placing: return _bar_site()
	if closed(): return _bar_done()
	var tight: bool = g.hud.W < 420
	var turns := TURNS.filter(func(w: String) -> bool: return w == "st" or Track.allowed(def, w))
	var slopes := SLOPES.filter(func(q: Array) -> bool: return absi(q[0]) - 1 <= int(def.steep))
	var first := turns.size() + slopes.size() + int(not def.has("power")) + int(bool(def.bank)) # buttons in the first row
	var bw := clampf(floorf((g.hud.W - 44) / float(first)) - 2.0, 22.0, 36.0 if g.phone else 26.0)
	_bh = 25.0
	if tight: # a tall phone: seven in a row, as wide as they can be
		bw = minf(40.0, floorf((g.hud.W - 30) / 7.0) - 2.0)
		_bh = 29.0
	elif g.phone: _bh = 28.0
	var aw := minf(bw, floorf((g.hud.W - 30) / float(turns.size())) - 2.0) # some have nine turns
	var top := UI.row(6)
	_info = UI.text("", "text", UI.SOFT, true)
	_info.custom_minimum_size = Vector2(120, 19)
	_info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_speed = UI.text("", "bold")
	_money = UI.text("", "bold")
	UI.put(top, [UI.icon("i_cash"), _money, _info, UI.icon("i_clock") if false else UI.gap(1), _speed])
	var a := UI.row(2)
	for w: String in turns:
		a.add_child(_piece("p_" + w, bend.bind(w), aw, func() -> bool: return end().slope == 0 or (absi(end().slope) == 1 and w.length() == 2 and not w[0] == "s") or w == "st"))
	var b := UI.row(2)
	for q: Array in slopes:
		b.add_child(_piece(q[1], slope.bind(q[0]), bw, func() -> bool: return true))
	var c := UI.row(2)
	var sw := c if tight and b.get_child_count() > 5 else b # seven slopes fill the row of a tall phone
	if not def.has("power"):
		sw.add_child(_switch("p_chain", chain, func() -> void:
			chain = not chain
			g.hud.tool_bar(), bw, "Chain lift pulls trains uphill"))
	if def.bank:
		sw.add_child(_switch("p_bank", bank, func() -> void:
			bank = not bank
			g.hud.tool_bar(), bw, "Lean into the corners"))
	for w: String in EXTRAS:
		var word := w + ("r" if w in ["lp", "bl", "ck", "br", "zg", "im", "dv"] else "")
		if not Track.allowed(def, word): continue
		c.add_child(_piece("p_" + w, extra.bind(w), bw, func() -> bool: return end().slope == int(Track.piece(word).si) or (w[1] == "0" and end().slope == int(Track.piece(word).so)), Track.piece(word).name.replace(" right", "")))
	if def.loops:
		c.add_child(_switch("p_sl" if left else "p_sr", true, func() -> void:
			left = not left
			g.hud.tool_bar(), bw, "Which way loops and rolls lean"))
	var go := UI.row(3)
	go.alignment = BoxContainer.ALIGNMENT_CENTER
	UI.put(go, [leave_button(), UI.button("Undo" if _job == null else "Stop", "paper", undo, "", "text"), UI.button("Finish it for me" if _job == null else "Looking for a way...", "plum", finish, "t_wand", "text")])
	if g.phone or tight: for x: Button in go.get_children(): x.custom_minimum_size = Vector2(30, 24)
	var v := UI.col(3)
	if not tight and first * (bw + 2.0) + 30.0 < g.hud.W:
		var two := UI.row(8)
		UI.put(two, [a, b])
		var three := UI.row(8)
		var room: float = g.hud.W - 38.0
		for x: Button in go.get_children(): room -= UI.span(x) + 3.0
		for x: Button in c.get_children(): x.custom_minimum_size.x = clampf(floorf(room / c.get_child_count()) - 2.0, 22.0, bw)
		UI.put(three, [_scroll(c, room), UI.spring(), go])
		UI.put(v, [top, two, three])
	else:
		for q in [a, b, c]:
			q.alignment = BoxContainer.ALIGNMENT_CENTER
		UI.put(v, [top, a, b, _scroll(c, g.hud.W - 20.0), go])
	_words()
	return v
var _slid := 0                    # how far that row was slid
func _scroll(c: Control, room: float) -> Control: # one row that slides sideways when there are too many buttons
	if c.get_combined_minimum_size().x < room + 4.0: return c
	var one: float = c.get_child(0).custom_minimum_size.x + 2.0
	room = (floorf(room / one - 0.45) + 0.45) * one # half a button at the edge shows that there is more
	var s := ScrollContainer.new()
	var was := _slid
	s.ready.connect(func() -> void:
		await g.get_tree().process_frame
		if not is_instance_valid(s): return
		s.scroll_horizontal = was
		s.get_h_scroll_bar().value_changed.connect(func(v: float) -> void: _slid = int(v)))
	s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	s.custom_minimum_size = Vector2(room, _bh + 1)
	for b in c.get_children(): b.mouse_filter = Control.MOUSE_FILTER_PASS
	s.add_child(c)
	return s
func _piece(pic: String, cb: Callable, wide: float, can: Callable, tip := "") -> Button:
	var b := UI.button("", "paper", cb, pic)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(wide, _bh)
	for s in ["normal", "hover", "pressed", "disabled"]: b.add_theme_stylebox_override(s, UI.box({ normal = "paper", hover = "paper", pressed = "paper_in", disabled = "off" }[s], 2, 2, 2, 4, 1.06 if s == "hover" else 1.0))
	b.add_theme_color_override("icon_disabled_color", Color(1, 1, 1, 0.35))
	b.tooltip_text = tip
	_enable.append([b, can])
	return b
func _switch(pic: String, on: bool, cb: Callable, wide: float, tip := "") -> Button:
	var b := UI.button("", "gold" if on else "paper", cb, pic)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(wide, _bh)
	var c := "gold" if on else "paper"
	for s in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(s, UI.box(c if s != "pressed" else c + "_in", 2, 2, 2, 4, 1.06 if s == "hover" else 1.0))
	b.tooltip_text = tip
	return b
func _bar_site() -> Control:
	var top := UI.row(6)
	var v := UI.col(1)
	var h := UI.row(5)
	_money = UI.text("", "bold")
	_speed = UI.text("", "bold")
	_speed.visible = false
	UI.put(h, [UI.called(name_, 130.0), UI.spring(), UI.icon("i_cash"), _money, _speed])
	_info = UI.text("", "text", UI.SOFT, true)
	_info.custom_minimum_size = Vector2(170, 19)
	UI.put(v, [h, _info])
	UI.put(top, [UI.icon(key, true), v])
	var len_ := UI.row(2)
	len_.visible = list.size() <= stations # a finished track would not fit together any more
	UI.put(len_, [UI.button("-", "paper", _longer.bind(-1)), UI.text("Station %d" % stations, "text"), UI.button("+", "paper", _longer.bind(1))])
	var c := frame_bar([top], [leave_button(), big("↻", "blue", turn), len_, UI.button("Side", "paper", func() -> void:
		_sided = true
		flip = not flip
		_changed()), big("Place", "green", settle)])
	_words()
	if _why == "": _info.text = ("First the station. " if list.size() <= stations else "") + "Teal is the way in, orange the way out."
	return c
func _longer(d: int) -> void:
	var least := maxi(2, ceili(1.0 + (int(def.cars) - 1) * float(def.gap)))
	var n := clampi(stations + d, least, 9)
	if n > stations: list.insert(0, "stn")
	elif n < stations: list.remove_at(0)
	stations = n
	_changed()
	g.hud.tool_bar()
func _bar_done() -> Control:
	var good := _why == ""
	var top := UI.row(6)
	_info = UI.text("", "text", UI.SOFT, true)
	_info.custom_minimum_size = Vector2(110, 19)
	_money = UI.text("", "bold")
	_speed = UI.text("", "bold")
	_speed.visible = false
	UI.put(top, [UI.button("", "paper", rename, "i_pen"), UI.called(name_, minf(150.0, g.hud.W - 172)), UI.icon("i_cash"), _money, UI.icon("i_clock"), UI.text(UiText.time(Track.time(def, list)) if not g.co.free else "now", "bold")])
	var v := UI.col(3)
	v.add_child(top)
	if good:
		var m := UI.row(8)
		for q in [["Fun", "buzz", "green"], ["Thrill", "thrill", "coral"], ["Queasy", "queasy", "plum"]]:
			var e := UI.Meter.new(q[0], result[q[1]], q[2], 10.0, "%.1f" % result[q[1]])
			e.lead = int((UI.fonts.text as Font).get_string_size(q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x) + 4
			e.custom_minimum_size.x = minf(90.0, floorf((g.hud.W - 42) / 3.0))
			m.add_child(e)
		v.add_child(m)
		_info.text = "%d km/h top speed, %d m drop, %d upside-down, %.1f g, %s round. %s" % [roundi(result.kmh), roundi(result.fall), result.inv, result.gmax, UiText.time(result.time), result.warn]
		v.add_child(_info)
		if _walled:
			var wall := UI.text("Guests cannot get to the station: the track is in the way. Undo a bit, or lead a bridge over it later.", "text", UI.RED, true)
			v.add_child(wall)
		var p := UI.row(3)
		p.add_child(UI.text("Colours", "text", UI.SOFT))
		for i in cols.size(): p.add_child(_dot(i))
		v.add_child(p)
	else:
		_info.text = _why
		_info.add_theme_color_override("font_color", UI.RED)
		v.add_child(_info)
	_money.text = UiText.money(_cost) if not g.co.free else "Free"
	var kids := [leave_button(), UI.button("Undo", "paper", undo, "", "text")]
	if good: kids.append_array([UI.button("Ride", "blue", func() -> void: g.ride_along(_show_), "t_seat", "text"), UI.button("Keep", "paper", keep, "i_save", "text"), big("Build", "green", build, "i_hammer")])
	return frame_bar([v], kids)
func _dot(i: int) -> Button:
	var b := UI.button("  ", "paper", func() -> void: g.hud.ask("Pick a colour", Pages.palette(cols[i], func(c: Color) -> void:
		g.hud.shut_modal()
		paint(i, c)), [["Back", "paper", Callable()]]))
	var r := ColorRect.new()
	r.color = cols[i]
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.offset_left = 3
	r.offset_top = 3
	r.offset_right = -3
	r.offset_bottom = -6
	b.add_child(r)
	return b

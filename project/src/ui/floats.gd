class_name Floats
extends Control
## Labels that float over the park: building time left, money coming in, and small signs above rides that need you.

var g: Game
var hud: Hud
var pops: Array = []           # [where, words, colour, age]
var notes: Array = []          # labels a tool wants: [where, words, colour]
var tags := false              # prices on plots for sale

func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE

func pop(where: Vector3, t: String, col: Color) -> void:
	if pops.size() > 24: pops.pop_front()
	pops.append([where, t, col, 0.0])

func _spot(p: Vector3) -> Vector2: return (g.view.to_screen(p) / hud.k).round()
func _letters(at: Vector2, t: String, col: Color, font := "bold") -> void:
	var f: Font = UI.fonts[font]
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	at = (at - Vector2(w * 0.5, 0)).round()
	for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1), Vector2(1, 1)]: draw_string(f, at + d, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, UI.INK)
	draw_string(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, col)

## What the mouse points at.
func _name_tag() -> void:
	var q := g.pointed
	var name_ := ""
	var more := ""
	if q.has("ride") and is_instance_valid(q.ride):
		var r: Ride = q.ride
		name_ = r.title
		if r.job != "": more = "%s to go" % UiText.time(r.left(g.park.now()))
		elif r.broken: more = "Broken down"
		elif not r.open: more = "Closed"
		elif r.gate < 0: more = "No path to it"
		elif r.sort == "shop": more = "%d sold today" % r.today if r.def.pay > 0 else "%d visits today" % r.today
		else: more = "%.1f fun, %s" % [r.fun(), "nobody waiting" if r.queue.is_empty() else "%d waiting" % r.queue.size()]
	elif q.has("tile") and not q.has("path") and g.park.dig_at(q.tile):
		var d := g.park.dig_at(q.tile)
		name_ = d.title
		more = "%s to go" % UiText.time(d.left(g.park.now())) if d.job != "" else "%s of %s" % [UiText.plural(d.size(), "tile"), "water" if d.kind == "lake" else "hill"]
	elif q.has("guest") and is_instance_valid(q.guest):
		name_ = (q.guest as Guest).name
		if q.guest.kind != "": more = str(Catalog.STAFF[q.guest.kind].name)
	if name_ == "": return
	var f: Font = UI.fonts.bold
	var small: Font = UI.fonts.text
	var w := maxf(f.get_string_size(name_, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x, small.get_string_size(more, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x if more != "" else 0.0) + 12.0
	var h := 23.0 if more != "" else 14.0
	var at := (g.pointed_at / hud.k + Vector2(-w * 0.5, -h - 7.0)).round()
	at = at.clamp(Vector2(2, 2), (size - Vector2(w + 2, h + 2)).max(Vector2(2, 2)))
	draw_style_box(UI.box("chip", 4, 3, 5, 1), Rect2(at, Vector2(w, h)))
	draw_string(f, at + Vector2(6, 10), name_, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, UI.CREAM)
	if more != "": draw_string(small, at + Vector2(6, 19), more, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("#f2bc52"))

func _work(p: Vector2, much: float, left: float, job: String) -> void: # how far a crew is
	var w := 38.0
	var a := (p - Vector2(w * 0.5, 9)).round()
	draw_style_box(UI.box("bar", 0, 0, 0, 0), Rect2(a, Vector2(w, 7)))
	var n := roundf((w - 2) * much)
	if n >= 2: draw_style_box(UI.box("fill_" + ("gold" if job == "new" else "blue"), 0, 0, 0, 0), Rect2(a + Vector2(1, 1), Vector2(n, 5)))
	var t := UiText.time(left)
	var tw := (UI.fonts.bold as Font).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	_letters(p + Vector2(6, -11), t, UI.CREAM)
	draw_texture(UI.tex("i_crew"), (p + Vector2(-6 - tw * 0.5, -21)).round())
func _draw() -> void:
	if g.park == null or g.riding or hud.hidden_: return
	var now := g.park.now()
	var small := g.view.tile < 20.0
	var area := Rect2(Vector2(-20, -20), size + Vector2(40, 40))
	for r: Ride in g.park.rides.values():
		var v: RideView = g.world.rides.get(r.id)
		if v == null: continue
		var top := r.middle() + Vector3(0, minf(v.tall, 5.0) + 0.3, 0) if r.sort != "track" else r.mouth() + Vector3(0, 1.6, 0)
		var p := _spot(top)
		if not area.has_point(p): continue
		if r.job != "": _work(p, r.progress(now), r.left(now), r.job)
		elif r.broken:
			draw_texture(UI.tex("i_wrench"), (p - Vector2(5, 14 + absf(sin(now * 4.0)) * 3.0)).round())
		elif r.built and r.open and r.gate < 0 and not small:
			draw_texture(UI.tex("i_warn"), (p - Vector2(5, 14)).round())
			_letters(p - Vector2(0, 16), "No path", UI.CREAM, "text")
	for d: Dig in g.park.digs.values():
		if d.job == "": continue
		var p := _spot(d.middle() + Vector3(0, 1.0, 0))
		if area.has_point(p): _work(p, d.progress(now), d.left(now), d.job)
	for q in notes:
		var p := _spot(q[0])
		if area.has_point(p): _letters(p, q[1], q[2])
	_name_tag()
	var dt := get_process_delta_time()
	for i in range(pops.size() - 1, -1, -1):
		var q: Array = pops[i]
		q[3] += dt
		if q[3] > 1.3:
			pops.remove_at(i)
			continue
		var p := _spot(q[0])
		if area.has_point(p): _letters(p - Vector2(0, roundf(q[3] * 16.0)), q[1], q[2])

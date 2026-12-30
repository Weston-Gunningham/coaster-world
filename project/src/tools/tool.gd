class_name Tool
extends RefCounted
## Something you hold while you change the park. Gets the pointer first, and fills the bar at the bottom of the screen.

var g: Game
var grabs := false             # one finger draws, two fingers move the view
var last := Vector2.ZERO       # where the pointer was
func start(game: Game) -> Tool:
	g = game
	return self
func begun() -> void: pass
func stop() -> void: pass
func hover(_p: Vector2) -> void: pass
func press(_p: Vector2) -> void: pass
func drag(_p: Vector2) -> void: pass
func release(_p: Vector2, _tapped: bool) -> void: pass
func let_go(p: Vector2) -> void: release(p, false)  # the touch was not meant for the tool: the phone broke it off, or a second finger came at once to zoom
func turn() -> void: pass
func back() -> bool: return false          # Esc: true when only a part was undone
func tick(_dt: float) -> void: pass
func keyed(_e: InputEventKey) -> bool: return false          # true when the tool used the key
func bar() -> Control: return Control.new()
# ---- for the others in a shared park, see Others
func work() -> Array: return []           # what one does with it: a word and what it is about
func where() -> Vector3: return Vector3.INF # the place it is about, when that is not where the pointer is
func held() -> Dictionary: return {}      # what one holds, as PlanView draws it
static func flat(tiles: Array) -> Array:
	var o := []
	for q: Variant in tiles:
		o.append_array([q.x, q.y])
		if q is Vector3i: o.append(q.z)
	return o

## Paint for something that is only planned.
static func plan_paint() -> ShaderMaterial: var m := ShaderMaterial.new(); m.shader = Paints.of("ghost"); m.render_priority = WorldView.PLAN; return m

func tile_at(p: Vector2) -> Vector2i:
	var q := g.world.ground_at(p)
	return Vector2i(-1, -1) if q == Vector3.INF else Vector2i(clampi(int(q.x), 0, Land.N - 1), clampi(int(q.z), 0, Land.N - 1))
func middle_tile() -> Vector2i: return tile_at(g.view.win * 0.5 - Vector2(g.hud.sheet.size.x * g.hud.k * 0.5 if g.hud.sheet.visible and not g.hud.tall_ else 0.0, 0))

## A free place for a finished track near the middle of the screen. On a phone we look farther: the view goes there by itself.
func find_room(key: String, words: PackedStringArray, flip: bool) -> Dictionary:
	var m := middle_tile()
	if m.x < 0: m = Vector2i(int(g.view.focus.x), int(g.view.focus.z))
	return Planner.fit_track(g.park, key, words, m, flip, 40 if g.phone else 9)

## Moves the view, and steps back when it must, so that a whole track can be seen above the bar. At the very least its station.
func show_whole(station: Vector3, pos: PackedVector3Array) -> void:
	if g.tool != self or pos.is_empty(): return
	var v := g.view
	var k := g.hud.k
	var free := Rect2(6 * k, 46 * k if g.hud.tall_ else 26 * k, v.win.x - 12 * k, 10)
	free.end.y = maxf(free.position.y + 60.0, v.win.y - (g.hud.low.get_combined_minimum_size().y + 12.0) * k)
	var home := v.to_screen(station)
	var box := Rect2()          # how far the track reaches from the station, in the present size
	for i in range(0, pos.size(), 6):
		var foot := pos[i]
		foot.y = minf(foot.y, g.world._land_at(foot.x, foot.z))
		box = box.expand(v.to_screen(pos[i]) - home).expand(v.to_screen(foot) - home)
	if absf(v.tile - View.ZOOMS[v.zoom]) < 0.3 and free.encloses(Rect2(home + box.position, box.size)): return
	var z := v.zoom
	while z > 0 and not _fits_in(free, box, z): z -= 1
	var s: float = View.ZOOMS[z] / v.tile
	var spot := free.get_center() - box.get_center() * s       # where the station should come
	if not _fits_in(free, box, z):
		var rim := Vector2(34, 26) * k * 0.7
		spot = spot.clamp(free.position + rim, (free.end - rim).max(free.position + rim))
	if z != v.zoom:
		if _near < 0: _near = v.zoom
		_far = z
		v.zoom = z
	var off := (spot - v.win * 0.5) / s
	g.go_to(v.above(station, -off.y) - v.basis_now().x * (off.x / (v.tile / sqrt(2.0) * v.px)))
func _fits_in(free: Rect2, box: Rect2, z: int) -> bool:
	var s: float = View.ZOOMS[z] / g.view.tile
	return box.size.x * s < free.size.x - 10.0 * g.hud.k and box.size.y * s < free.size.y - 8.0 * g.hud.k
var _near := -1             # how close the view was before it stepped back
var _far := -1
func step_up() -> void: # as close as before, unless the player has changed it since
	if _near >= 0 and g.view.zoom == _far: g.view.zoom = _near
	_near = -1
## The tool is put down and the view as close as before: the new building site may lie beside the picture now. Then we go there.
func see(r: Ride) -> void:
	var v := g.view
	var p: Vector2 = v.win * 0.5 + (v.to_screen(r.middle()) - v.win * 0.5) * (View.ZOOMS[v.zoom] / v.tile)
	if not Rect2(v.win * 0.2, v.win * Vector2(0.6, 0.45)).has_point(p): g.go_to(r.middle())

## The usual bar: a picture and words on the left, buttons on the right.
func frame_bar(kids: Array, buttons: Array) -> Control:
	var v := UI.col(4)
	for q in kids: v.add_child(q)
	var h := UI.row(4)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	for b in buttons: h.add_child(b)
	v.add_child(h)
	return v
func leave_button() -> Button: return UI.button("✕", "paper", g.drop_tool)
func big(t: String, col: String, cb: Callable, pic := "") -> Button:
	var b := UI.button(t, col, cb, pic)
	b.custom_minimum_size = Vector2(30, 24)
	return b

class_name SeatBar
extends Control
## What lies over the picture while we ride: get off, another seat, how fast, how high and how hard, and why nothing moves. The buttons fade when nobody touches anything.

var g: Game
var _off: Button
var _next: Button
var _dial := UI.row(8)
var _shown := []                     # the three numbers
var _cover: Label
var _note: Label                     # why we stand still
var _still := 0.0
var _t := 0.0
var _dark := true                    # nothing to see yet
var _full := 0.0                     # how far the work behind the cover is

func setup(game: Game) -> SeatBar:
	g = game
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover = UI.text("Hold on tight!", "bold", UI.CREAM)
	_cover.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_off = UI.button("Get off", "coral", g.stop_riding)
	_next = UI.button("Other seat", "paper", g.next_seat, "t_seat", "text")
	var words := ["km/h", "m up"]
	if g._seat.cars: words.append("g")
	for w: String in words:
		var h := UI.row(2)
		var n := UI.text("0", "bold", UI.CREAM)
		n.custom_minimum_size.x = 17
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		UI.put(h, [n, UI.text(w, "text", Color(1, 0.96, 0.88, 0.75))])
		_dial.add_child(h)
		_shown.append(n)
	_note = UI.text("", "bold", UI.CREAM)
	for n: Control in [_cover, _dial, _note, _off, _next]: add_child(n)
	return self

func _draw() -> void:
	if not _dark:
		for n: Control in [_dial, _note]: if n == _dial or _note.text != "": draw_style_box(UI.box("chip", 6, 4, 6, 4), Rect2(n.position - Vector2(7, 4), n.size + Vector2(14, 8)))
	if not _dark: return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.055, 0.05, 0.10)) # the same as the cover in lens.gdshader, which a browser may still have to learn
	var at := Vector2(roundf(size.x * 0.5) - 32, roundf(size.y * 0.5) + 12)
	draw_rect(Rect2(at, Vector2(64, 5)), Color(1, 0.96, 0.88, 0.35))
	draw_rect(Rect2(at + Vector2.ONE, Vector2(62, 3)), Color(0.055, 0.05, 0.10))
	draw_rect(Rect2(at + Vector2.ONE, Vector2(roundf(62.0 * _full), 3)), UI.CREAM)

func place(size_: Vector2, safe: Vector4) -> void:
	size = size_
	for b in [_off, _next]: b.reset_size()
	_off.position = Vector2(6 + safe.x, size.y - _off.size.y - 6 - safe.w)
	_next.position = Vector2(size.x - _next.size.x - 6 - safe.z, size.y - _next.size.y - 6 - safe.w)
	_dial.reset_size()
	_dial.position = Vector2(roundf((size.x - _dial.size.x) * 0.5), 9 + safe.y)
	_note.reset_size()
	_note.position = Vector2(roundf((size.x - _note.size.x) * 0.5), _dial.position.y + _dial.size.y + 11)
	_note.visible = not _dark
	_cover.size = Vector2(size.x, 12)
	_cover.position = Vector2(0, roundf(size.y * 0.5) - 6)
	queue_redraw()

func touched() -> void: _still = 0.0
func _fill(to: float) -> void:
	if roundf(to * 62.0) != roundf(_full * 62.0): queue_redraw()
	_full = to

func _process(dt: float) -> void:
	var real: Real = g.view.real
	if real == null: # what every ride needs is still being made
		_fill(Real.prepared() * 0.3)
		_dial.modulate.a = 0.0
		return
	_cover.modulate.a = clampf(real.shut * 2.0 - 0.6, 0.0, 1.0)
	_still += dt
	var a := move_toward(_off.modulate.a, 0.45 if _still > 5.0 and real.shut <= 0.0 else 1.0, dt * 2.0)
	if a != _off.modulate.a:
		_off.modulate.a = a
		_next.modulate.a = a
	_dial.modulate.a = 1.0 - _cover.modulate.a
	var dark := real.shut > 0.99
	if dark: _fill(maxf(_full, minf(0.3 + 0.7 * real.progress(), _full + dt * 1.6)))
	if dark != _dark:
		_dark = dark
		_note.visible = not dark
		queue_redraw()
	_t += dt
	if _t < 0.15: return
	_t = 0.0
	var why := "Broken down. A mechanic will come." if g._seat.r.broken else ("Time stands still" if g.speed == 0 else "")
	if why != _note.text:
		_note.text = why
		_note.reset_size()
		_note.position.x = roundf((size.x - _note.size.x) * 0.5)
		queue_redraw()
	var l := real.numbers()
	for i in _shown.size():
		var s := str(roundi(l[i])) if i < 2 else "%.1f" % l[i]
		if _shown[i].text != s: _shown[i].text = s

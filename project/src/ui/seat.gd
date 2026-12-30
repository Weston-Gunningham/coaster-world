class_name SeatBar
extends Control
## What lies over the picture while we ride: get off, another seat, how fast, how high and how hard, and why nothing moves. The buttons fade when nobody touches anything.
## Until the picture from the seat is there, a small sign says how far it is.

var g: Game
var _off: Button
var _next: Button
var _with := UI.row(3)               # for the others in a shared park: a wave, a heart, come along
var _dial := UI.row(8)
var _shown := []                     # the three numbers
var _board := Control.new()          # the numbers and the note
var _sign := Control.new()           # "Hold on tight!", its middle is the middle of the screen
var _cover: Label
var _note: Label                     # why we stand still
var _still := 0.0
var _t := 0.0
var _waits := 0.0                    # so long already
var _full := 0.0                     # how far the work is

func setup(game: Game) -> SeatBar:
	g = game
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover = UI.text("Hold on tight!", "bold", UI.CREAM)
	_cover.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_off = UI.button("Get off", "coral", g.get_off)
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
	for n: Control in [_board, _sign]:
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		n.modulate.a = 0.0
	UI.put(_board, [_dial, _note])
	_sign.add_child(_cover)
	_board.draw.connect(_behind)
	_sign.draw.connect(_wait_a_little)
	for k: String in ["wave", "heart", "ride"]:
		var b := UI.button("Come along" if k == "ride" else "", "paper", func() -> void:
			touched()
			if k != "ride": g.others.hail(k)
			elif is_instance_valid(g._seat): g.others.call_to(g._seat.r), Friends.icon(k) if k != "ride" else "", "text")
		if k != "ride": b.custom_minimum_size.x = 25
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.visible = k != "ride" or not g.net.seeing
		_with.add_child(b)
	for n: Control in [_board, _sign, _off, _next, _with]: add_child(n)
	return self

func _behind() -> void: # what the numbers stand on
	for n: Control in [_dial, _note]: if n == _dial or _note.text != "": _board.draw_style_box(UI.box("chip", 6, 4, 6, 4), Rect2(n.position - Vector2(7, 4), n.size + Vector2(14, 8)))
func _wait_a_little() -> void: # over the last picture of the park, while the seat is being made ready
	var w := maxf(64.0, _cover.get_minimum_size().x)
	_sign.draw_style_box(UI.box("chip", 6, 4, 6, 4), Rect2(roundf(-w * 0.5) - 9, -11, w + 18, 29))
	_sign.draw_rect(Rect2(-32, 8, 64, 5), Color(1, 0.96, 0.88, 0.35))
	_sign.draw_rect(Rect2(-31, 9, 62, 3), Color(0.055, 0.05, 0.10))
	_sign.draw_rect(Rect2(-31, 9, roundf(62.0 * _full), 3), UI.CREAM)

func place(size_: Vector2, safe: Vector4) -> void:
	size = size_
	for b in [_off, _next]: b.reset_size()
	_off.position = Vector2(6 + safe.x, size.y - _off.size.y - 6 - safe.w)
	_next.position = Vector2(size.x - _next.size.x - 6 - safe.z, size.y - _next.size.y - 6 - safe.w)
	_with.visible = g.others.some()
	_with.reset_size()
	_with.position = Vector2(roundf((size.x - _with.size.x) * 0.5), _off.position.y)
	if _with.position.x < _off.position.x + _off.size.x + 4 or _with.position.x + _with.size.x + 4 > _next.position.x: _with.position = Vector2(size.x - _with.size.x - 6 - safe.z, _off.position.y - _with.size.y - 5)
	_dial.reset_size()
	_dial.position = Vector2(roundf((size.x - _dial.size.x) * 0.5), 9 + safe.y)
	_note.reset_size()
	_note.position = Vector2(roundf((size.x - _note.size.x) * 0.5), _dial.position.y + _dial.size.y + 11)
	_board.size = size
	_sign.position = Vector2(roundf(size.x * 0.5), roundf(size.y * 0.5))
	_cover.size = Vector2(size.x, 12)
	_cover.position = Vector2(roundf(-size.x * 0.5), -8)
	_board.queue_redraw()
	_sign.queue_redraw()

func touched() -> void: _still = 0.0
func _fill(to: float) -> void:
	if roundf(to * 62.0) != roundf(_full * 62.0): _sign.queue_redraw()
	_full = to

func _process(dt: float) -> void:
	var real: Real = g.view.real
	_waits += dt
	var waits := real == null or real.shut >= 1.0
	_sign.modulate.a = move_toward(_sign.modulate.a, 1.0 if waits and _waits > 0.3 else 0.0, dt * 5.0) # who waits for a moment only need not read
	if real == null: # what every ride needs is still being made
		_fill(Real.prepared() * 0.3)
		return
	if waits: _fill(maxf(_full, minf(0.3 + 0.7 * real.progress(), _full + dt * 1.6)))
	_board.modulate.a = 1.0 - real.shut
	_still += dt
	var a := move_toward(_off.modulate.a, 0.45 if _still > 5.0 and real.shut <= 0.0 else 1.0, dt * 2.0)
	if a != _off.modulate.a:
		for n: Control in [_off, _next, _with]: n.modulate.a = a
	_t += dt
	if _t < 0.15: return
	_t = 0.0
	if _with.visible != g.others.some(): place(size, g.hud._safe())
	var why := "Broken down. A mechanic will come." if g._seat.r.broken else ("Time stands still" if g.speed == 0 else "")
	if why != _note.text:
		_note.text = why
		_note.reset_size()
		_note.position.x = roundf((size.x - _note.size.x) * 0.5)
		_board.queue_redraw()
	var l := real.numbers()
	for i in _shown.size():
		var s := str(roundi(l[i])) if i < 2 else "%.1f" % l[i]
		if _shown[i].text != s: _shown[i].text = s

class_name Page
extends VBoxContainer
## One page of a menu. make() lays it out, live() keeps numbers fresh a few times a second.

var g: Game
var title := ""
var lives: Array[Callable] = []
var room := 200.0             # how wide the page is

func _init() -> void:
	add_theme_constant_override("separation", 5)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
func open(game: Game, wide: float) -> Page:
	g = game
	room = wide
	make()
	return self
func make() -> void: pass
func gone() -> void: pass
## Colours the paths by who sweeps them, or only those of one sweeper. For live().
var _coloured := -1
func show_pieces(only: Guest = null) -> void:
	var b := g.park.crowd.brooms
	if g.tool or _coloured == b.made: return
	_coloured = b.made
	g.world.mark(b.tiles(b.who.find(only) if only else -1))
func hide_pieces() -> void:
	if _coloured >= 0 and g.tool == null: g.world.mark([])
	_coloured = -1
func rebuild() -> void:
	if not is_inside_tree(): # put away while it was asking something: the page in its place needs it
		if g.hud.page: g.hud.page.rebuild()
		return
	for c in get_children():
		remove_child(c)
		c.queue_free()
	lives.clear()
	make()
func tick() -> void:
	for f in lives: f.call()
func live(f: Callable) -> void:
	lives.append(f)
	f.call()
func live_text(l: Label, f: Callable) -> Label:
	live(func() -> void:
		var t: String = f.call()
		if l.text != t: l.text = t)
	return l
func add(c: Control) -> Control:
	add_child(c)
	return c
func say(t: String, col := UI.SOFT) -> Label:
	var l := UI.text(t, "text", col, true)
	add_child(l)
	return l
## A name on the left and a number that keeps itself up to date on the right.
func fact(name_: String, f: Callable, col := UI.INK) -> void:
	var l := UI.text("", "text", col)
	add_child(UI.pair(name_, l))
	live_text(l, f)
## - value +
func stepper(f: Callable, down: Callable, up: Callable) -> HBoxContainer:
	var h := UI.row(2)
	var l := UI.mid(UI.text("", "bold"))
	l.custom_minimum_size.x = 38
	live_text(l, f)
	return UI.put(h, [UI.button("-", "paper", down), l, UI.button("+", "paper", up)]) as HBoxContainer
func tabs(names: Array, now: int, pick: Callable) -> void:
	var h := UI.row(2)
	for i in names.size():
		var b := UI.button(names[i], "gold" if i == now else "paper", pick.bind(i), "", "text")
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		h.add_child(b)
	add_child(h)

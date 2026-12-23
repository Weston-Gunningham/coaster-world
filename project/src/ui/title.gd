class_name TitleScreen
extends Control
## The first screen. Behind it a park is busy living its life: your own when you have one, a ready-made one when you do not.

var g: Game
var logo := TextureRect.new()
var box := PanelContainer.new()
var _t := 0.0
var _what := "home"

func setup(game: Game) -> void:
	g = game
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	logo.texture = load("res://art/logo.png")
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo.stretch_mode = TextureRect.STRETCH_KEEP
	add_child(logo)
	box.add_theme_stylebox_override("panel", UI.box("panel", 9, 8, 9, 10))
	add_child(box)
func open() -> void:
	_what = "home"
	if g.net.opening: # straight to a shared park: no need for another one behind it
		_what = "wait"
		page()
		return
	page()
	_background()
	g.sound.play("title")
func shut() -> void: queue_free()
## On the way to a shared park.
func wait(t: String) -> void:
	_what = "wait"
	_say = t
	page()
var _say := "Opening the shared park..."

func _background() -> void:
	var l := Save.list()
	var o := Save.read(l[0].id) if not l.is_empty() and not g.opts.has("demo") else {}
	if o.is_empty(): o = Save.from_bytes(FileAccess.get_file_as_bytes("res://art/title.park"))
	g.backdrop(o)
func frame(dt: float) -> void: # a slow walk over the park
	_t += dt
	logo.position.y = _logo_y + roundf(sin(_t * 1.4) * 2.0)
	if g.park == null: return
	var c := g.park.land.gate
	var want := Vector3(c.x + sin(_t * 0.045) * 11.0, g.view.focus.y, c.y - 16.0 + cos(_t * 0.06) * 9.0)
	g.view.focus = g.view.focus.lerp(want, minf(1.0, dt * 0.5))
var _logo_y := 0.0
func fit() -> void: page()

func page() -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	var v := UI.col(4)
	v.custom_minimum_size.x = 170
	match _what:
		"home": _home(v)
		"new": _new(v)
		"parks": _parks(v)
		"wait":
			v.add_child(UI.mid(UI.text(_say, "bold", UI.INK, true)))
			v.add_child(UI.mid(UI.text("The server may need a minute to wake up.", "text", UI.SOFT, true)))
			v.add_child(UI.button("Cancel", "paper", g.net.give_up, "", "text"))
	box.add_child(v)
	_lay.call_deferred()
func _lay() -> void:
	var W: float = g.hud.W
	var H: float = g.hud.H
	box.reset_size()
	box.size = box.get_combined_minimum_size()
	var lw := logo.texture.get_width()
	var lh := logo.texture.get_height()
	var both := lh + 8 + box.size.y
	if both < H - 6:
		_logo_y = roundf(maxf(4.0, (H - both) * 0.38))
		logo.position = Vector2(roundf((W - lw) * 0.5), _logo_y)
		box.position = Vector2(roundf((W - box.size.x) * 0.5), _logo_y + lh + 8)
	else: # a phone on its side: next to each other
		_logo_y = roundf((H - lh) * 0.5)
		var x := roundf(maxf(4.0, (W - lw - box.size.x - 10) * 0.5))
		logo.position = Vector2(x, _logo_y)
		box.position = Vector2(x + lw + 10, roundf((H - box.size.y) * 0.5))
func _go(what: String) -> void:
	_what = what
	page()

func _home(v: VBoxContainer) -> void:
	var l := Save.list()
	var again: String = g.net.missed # somebody came for this park: that goes before everything else
	if g.net.error != "": v.add_child(UI.mid(UI.text(g.net.error, "text", UI.RED, true)))
	if again != "": v.add_child(UI.button("Try again", "green", g.net.join.bind(again), "", "big"))
	if not l.is_empty():
		var q: Dictionary = l[0]
		var b := UI.button("Continue", "green" if again == "" else "paper", _load.bind(q.id), "", "big" if again == "" else "bold")
		v.add_child(b)
		v.add_child(UI.mid(UI.text("%s, %s" % [q.title, UiText.money(q.get("cash", 0))], "text", UI.SOFT)))
	var first := l.is_empty() and again == ""
	v.add_child(UI.button("New park", "green" if first else "gold", _go.bind("new"), "", "big" if first else "bold"))
	if l.size() > 1: v.add_child(UI.button("Your parks", "paper", _go.bind("parks")))
	v.add_child(UI.button("Join with a code", "paper", func() -> void: g.hud.type_in("Type the park code", "", g.net.join, 12), "i_link"))
	var h := UI.row(4)
	UI.put(h, [UI.wide(UI.button("Open a file", "paper", g.import_file, "", "text")), UI.wide(UI.button("Settings", "paper", func() -> void: g.hud.open(func() -> Page: return Office.Menu.new()), "", "text"))])
	v.add_child(h)
func _new(v: VBoxContainer) -> void:
	v.add_child(UI.mid(UI.text("Start a new park", "bold", UI.GOLD)))
	var b := UI.button("Park owner", "green", _begin.bind(false), "", "bold")
	v.add_child(b)
	v.add_child(UI.mid(UI.text("Start with $12,000 and one field. Building takes time. Grow into a franchise.", "text", UI.SOFT, true)))
	v.add_child(UI.button("Playground", "gold", _begin.bind(true), "", "bold"))
	v.add_child(UI.mid(UI.text("Everything is free and ready at once. Just build.", "text", UI.SOFT, true)))
	v.add_child(UI.button("Back", "paper", _go.bind("home"), "", "text"))
func _begin(free: bool) -> void:
	g.hud.type_in("Name your park", "My Park", func(t: String) -> void: g.begin(t if t != "" else "My Park", free))
func _parks(v: VBoxContainer) -> void:
	v.add_child(UI.mid(UI.text("Your parks", "bold", UI.GOLD)))
	var s := UI.Scroller.new()
	s.custom_minimum_size = Vector2(210, minf(190, g.hud.H - 90))
	var u := UI.col(4)
	u.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for q in Save.list():
		var w := UI.col(1)
		UI.put(w, [UI.text(str(q.title), "bold"), UI.text("%s, %s" % [Company.RANKS[clampi(int(q.get("rank", 0)), 0, 7)].name if not q.get("free", false) else "Playground", UiText.money(q.get("cash", 0))], "text", UI.SOFT), UI.text("Code %s" % q.code if str(q.get("code", "")) != "" else "On this device", "text", UI.BLUE if str(q.get("code", "")) != "" else UI.SOFT)])
		var h := UI.row(3)
		UI.put(h, [Pages.card("", w, _load.bind(q.id), 42), UI.button("", "paper", _drop.bind(q), "i_bin")])
		u.add_child(h)
	s.add_child(u)
	v.add_child(s)
	v.add_child(UI.button("Back", "paper", _go.bind("home"), "", "text"))
func _drop(q: Dictionary) -> void:
	var words := "It will be gone from this device."
	if str(q.get("code", "")) != "": words += " Its link still works for now, but parks are not kept online forever."
	g.hud.sure("Delete %s?" % q.title, words, "Delete", func() -> void:
		Save.drop(q.id)
		_go("parks" if not Save.list().is_empty() else "home"))
func _load(id: String) -> void:
	var info := Save.info(id)
	if str(info.get("code", "")) != "": # the server may have a newer one, when somebody else has been playing
		g.net.reopen(id, str(info.code), str(info.get("look", "")))
		return
	var o := Save.read(id)
	if o.is_empty():
		g.no("This park could not be read.")
		return
	await g.ground_of(o)
	if not g.playing: g.resume(o, id)

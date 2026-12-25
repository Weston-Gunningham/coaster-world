class_name UI
extends RefCounted
## The look of every menu: cream paper, navy ink, enamel buttons. Makes the small parts that pages are built from.

const INK := Color("#2b2b44")
const SOFT := Color("#85755a")
const CREAM := Color("#fff6e2")
const RED := Color("#c23f45")
const GREEN := Color("#3b7f3a")
const GOLD := Color("#a8702c")
const BLUE := Color("#2f6fb0")
const DARK_ON := ["paper", "gold", "card", "card_on", "card_off", "off"]   # these carry dark letters
static var sheet: Texture2D
static var spots := {}
static var pics: Texture2D
static var pic_spots := {}
static var fonts := {}
static var on_click := Callable()        # the click sound
static var _boxes := {}
static var _texs := {}

static func boot() -> void:
	if sheet: return
	sheet = load("res://art/ui.png")
	spots = JSON.parse_string(FileAccess.get_file_as_string("res://art/ui.json"))
	pics = load("res://art/thumbs.png")
	pic_spots = JSON.parse_string(FileAccess.get_file_as_string("res://art/thumbs.json"))
	for f in ["text", "bold", "big"]: fonts[f] = load("res://art/%s.fnt" % f)

static func tex(n: String) -> AtlasTexture:
	if _texs.has(n): return _texs[n]
	var a := AtlasTexture.new()
	var q: Array = spots.get(n, [])
	a.atlas = sheet
	if q.is_empty(): q = pic_spots.get(n, [0, 0, 1, 1]); a.atlas = pics
	a.region = Rect2(q[0], q[1], q[2], q[3])
	a.filter_clip = true
	_texs[n] = a
	return a
## A picture from the catalogue.
static func pic(n: String) -> AtlasTexture:
	if _texs.has("pic:" + n): return _texs["pic:" + n]
	var a := AtlasTexture.new()
	var q: Array = pic_spots.get(n, [0, 0, 1, 1])
	a.atlas = pics
	a.region = Rect2(q[0], q[1], q[2], q[3])
	_texs["pic:" + n] = a
	return a

## A stretchy box from the sheet. pad: left, top, right, bottom room for what is inside.
static func box(n: String, l := 4, t := 4, r := 4, b := 4, light := 1.0) -> StyleBoxTexture:
	var key := "%s %d %d %d %d %.2f" % [n, l, t, r, b, light]
	if _boxes.has(key): return _boxes[key]
	var s := StyleBoxTexture.new()
	var q: Array = spots[n]
	s.texture = sheet
	s.region_rect = Rect2(q[0], q[1], q[2], q[3])
	if q.size() > 7:
		s.texture_margin_left = q[4]
		s.texture_margin_top = q[5]
		s.texture_margin_right = q[6]
		s.texture_margin_bottom = q[7]
	s.content_margin_left = l
	s.content_margin_top = t
	s.content_margin_right = r
	s.content_margin_bottom = b
	if light != 1.0: s.modulate_color = Color(light, light, light)
	_boxes[key] = s
	return s

static func text(t: String, font := "text", col := INK, wrap := false) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", fonts[font])
	l.add_theme_font_size_override("font_size", 16 if font == "big" else 8)
	l.add_theme_color_override("font_color", col)
	l.add_theme_constant_override("line_spacing", 1)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.custom_minimum_size.x = 40
	return l
## A name that somebody chose. It takes at most so much room and then ends in dots.
static func called(t: String, most: float, col := INK) -> Label:
	var l := text(t, "bold", col)
	l.custom_minimum_size.x = minf(most, ceilf((fonts.bold as Font).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x) + 1.0)
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.clip_text = true
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l
static func mid(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

static func icon(n: String, picture := false) -> TextureRect:
	var i := TextureRect.new()
	i.texture = pic(n) if picture else tex(n)
	i.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	i.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return i

static func dress(b: Button, col: String) -> Button:
	var card := col.begins_with("card")
	if card:
		for s in ["normal", "hover", "pressed", "hover_pressed", "disabled"]: b.add_theme_stylebox_override(s, box(col if s != "pressed" else "card_on", 4, 4, 4, 4, 1.03 if s == "hover" else 1.0))
	else:
		b.add_theme_stylebox_override("normal", box(col, 6, 3, 6, 5))
		b.add_theme_stylebox_override("hover", box(col, 6, 3, 6, 5, 1.08))
		b.add_theme_stylebox_override("pressed", box(col + "_in", 6, 5, 6, 3))
		b.add_theme_stylebox_override("hover_pressed", box(col + "_in", 6, 5, 6, 3))
		b.add_theme_stylebox_override("disabled", box("off", 6, 3, 6, 5))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var ink := INK if col in DARK_ON else CREAM
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: b.add_theme_color_override(c, ink)
	b.add_theme_color_override("font_disabled_color", Color("#8f8676"))
	return b

## A button. cb runs unless the finger was really scrolling.
static func button(t: String, col := "paper", cb := Callable(), pic_name := "", font := "bold") -> Button:
	var b := Button.new()
	b.text = t
	b.add_theme_font_override("font", fonts[font])
	b.add_theme_font_size_override("font_size", 16 if font == "big" else 8)
	b.add_theme_constant_override("h_separation", 4)
	b.focus_mode = Control.FOCUS_NONE
	if pic_name != "": b.icon = tex(pic_name)
	dress(b, col)
	if cb.is_valid(): press(b, cb)
	return b
static func press(b: BaseButton, cb: Callable) -> void:
	b.pressed.connect(func() -> void:
		if Scroller.slid or not b.is_visible_in_tree(): return # a button that is put away lets go, and that is no press
		if on_click.is_valid(): on_click.call()
		cb.call())
static func wide(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c
## How wide a button is going to be. The button itself only knows once it is on the screen.
static func span(b: Button) -> float:
	var w := b.get_theme_stylebox("normal").get_minimum_size().x
	if b.icon: w += b.icon.get_width() + (4.0 if b.text != "" else 0.0)
	if b.text != "": w += ceilf(b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x)
	return maxf(w, b.custom_minimum_size.x)

static func row(gap := 4) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return h
static func col(gap := 4) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v
static func flow(gap := 3) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", gap)
	f.add_theme_constant_override("v_separation", gap)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return f
static func gap(px := 4) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(px, px)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c
static func spring() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c
static func put(parent: Control, kids: Array) -> Control:
	for k in kids: parent.add_child(k)
	return parent
static func inside(style: String, child: Control, l := 5, t := 4, r := 5, b := 4) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(style, l, t, r, b))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(child)
	return p
static func line() -> Control:
	var c := ColorRect.new()
	c.color = Color("#d9c49c")
	c.custom_minimum_size = Vector2(0, 1)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

## A small heading with a rule under it.
static func head(t: String) -> Control:
	var v := col(2)
	return put(v, [text(t, "bold", GOLD), line()])

static func pair(a: String, b: Control) -> HBoxContainer:
	var h := row(4)
	h.add_child(text(a, "text", SOFT))
	h.add_child(spring())
	h.add_child(b)
	return h

# ---- a list you can push with a finger
class Scroller extends ScrollContainer:
	static var slid := false            # the last press turned into a scroll
	var _down := false
	var _from := Vector2.ZERO
	var _speed := 0.0
	var _last := 0
	func _init() -> void:
		horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll_deadzone = 100000
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bar := get_v_scroll_bar()
		var none := StyleBoxEmpty.new()
		none.content_margin_left = 4
		none.content_margin_right = 2
		bar.add_theme_stylebox_override("scroll", none)
		for q in ["grabber", "grabber_highlight", "grabber_pressed"]: bar.add_theme_stylebox_override(q, UI.box("grab", 0, 0, 0, 0))
	func _notification(what: int) -> void: # put away, perhaps in the middle of a push: then the push is over, or no button would work any more
		if what == NOTIFICATION_EXIT_TREE or (what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree()):
			slid = false
			_down = false
			_speed = 0.0
	func _input(e: InputEvent) -> void:
		if not is_visible_in_tree(): return
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				slid = false
				_speed = 0.0
				_down = get_global_rect().has_point(get_global_mouse_position()) and get_global_mouse_position().x < get_global_rect().end.x - 8.0
				_from = get_global_mouse_position()
			else: _down = false
		elif e is InputEventMouseMotion and _down:
			var p := get_global_mouse_position()
			if not slid and absf(p.y - _from.y) > 5.0 and get_v_scroll_bar().max_value > size.y:
				slid = true
				_from = p
			if slid:
				var d := _from.y - p.y
				scroll_vertical += roundi(d)
				_from.y += float(-roundi(d))
				var now := Time.get_ticks_msec()
				_speed = lerpf(_speed, d / maxf(0.008, (now - _last) / 1000.0), 0.4)
				_last = now
	func _process(dt: float) -> void:
		if _down or absf(_speed) < 8.0: return
		_acc += _speed * dt
		var n := int(_acc)
		_acc -= n
		scroll_vertical += n
		_speed *= pow(0.03, dt)
	var _acc := 0.0

# ---- a named bar from 0 to 10
class Meter extends Control:
	var name_ := ""
	var v := 0.0
	var most := 10.0
	var fill := "green"
	var word := ""
	var lead := 46
	func _init(n: String, value: float, f := "green", top := 10.0, w := "") -> void:
		name_ = n
		v = value
		fill = f
		most = top
		word = w
		custom_minimum_size = Vector2(90, 10)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func set_to(value: float, w := "") -> void:
		if is_equal_approx(v, value) and w == word: return
		v = value
		word = w
		queue_redraw()
	func _draw() -> void:
		var f: Font = UI.fonts.text
		var x := lead if name_ != "" else 0
		if name_ != "": draw_string(f, Vector2(0, 8), name_, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, UI.SOFT)
		var tail := f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 4 if word != "" else 0.0
		var w := size.x - x - tail
		draw_style_box(UI.box("bar", 0, 0, 0, 0), Rect2(x, 1, w, 8))
		var n := roundf((w - 2) * clampf(v / most, 0.0, 1.0))
		if n >= 2: draw_style_box(UI.box("fill_" + fill, 0, 0, 0, 0), Rect2(x + 1, 2, n, 6))
		if word != "": draw_string(f, Vector2(size.x - tail + 4, 8), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, UI.INK)

# ---- five stars, halves allowed
class Stars extends Control:
	var v := 0.0
	func _init(value: float) -> void:
		v = value
		custom_minimum_size = Vector2(58, 11)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func set_to(value: float) -> void:
		if absf(v - value) < 0.04: return
		v = value
		queue_redraw()
	func _draw() -> void:
		for i in 5:
			draw_texture(UI.tex("i_empty"), Vector2(i * 12, 0))
			var q := clampf(v - i, 0.0, 1.0)
			if q > 0.05: draw_texture_rect_region(UI.tex("i_star"), Rect2(i * 12, 0, roundf(11 * q), 11), Rect2(0, 0, roundf(11 * q), 11))

# ---- a line over time
class Chart extends Control:
	var lines: Array = []           # [colour, values]
	func _init(tall := 54) -> void:
		custom_minimum_size = Vector2(80, tall)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func show_lines(l: Array) -> void:
		lines = l
		queue_redraw()
	func _draw() -> void:
		draw_style_box(UI.box("inset", 0, 0, 0, 0), Rect2(Vector2.ZERO, size))
		var top := 1.0
		var low := 0.0
		for l in lines:
			for v in l[1]:
				top = maxf(top, v)
				low = minf(low, v)
		var h := size.y - 8.0
		if low < 0.0: draw_line(Vector2(3, 4 + h * top / (top - low)), Vector2(size.x - 3, 4 + h * top / (top - low)), Color("#d9c49c"), 1.0)
		for l in lines:
			var a: Array = l[1]
			for i in range(1, a.size()):
				var x0 := roundf(4 + (size.x - 8) * (i - 1) / maxf(1, a.size() - 1))
				var x1 := roundf(4 + (size.x - 8) * i / maxf(1, a.size() - 1))
				draw_line(Vector2(x0, roundf(4 + h * (top - a[i - 1]) / (top - low))), Vector2(x1, roundf(4 + h * (top - a[i]) / (top - low))), l[0], 2.0)

# ---- a person, drawn from the same sheet as the ones in the park
class Face extends Control:
	static var _mat: ShaderMaterial = null
	func _init(look: int, pose := 0, big := 5) -> void:
		var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/people.json"))
		var s: Dictionary = info.sizes[big]
		if _mat == null:
			_mat = ShaderMaterial.new()
			_mat.shader = Paints.of("face")
			_mat.set_shader_parameter("sheet", load("res://art/people.png"))
			_mat.set_shader_parameter("skins", PeopleView.v3(Guest.SKINS))
			_mat.set_shader_parameter("hairs", PeopleView.v3(Guest.HAIRS))
			_mat.set_shader_parameter("shirts", PeopleView.v3(Guest.SHIRTS))
			_mat.set_shader_parameter("legs", PeopleView.v3(Guest.LEGS))
		var m: ShaderMaterial = _mat.duplicate()
		var child := 25 if (look >> 17) & 1 else 0
		var q: Array = info.head[pose + child]
		m.set_shader_parameter("body", Vector4(s.w, s.h, s.foot, s.y))
		m.set_shader_parameter("hats", Vector4(s.hw, s.hh, s.hf, s.hy))
		m.set_shader_parameter("head_at", Vector3(q[0], q[1], q[2]))
		m.set_shader_parameter("ppu", float(s.T) / sqrt(2.0))
		m.set_shader_parameter("dress", look)
		m.set_shader_parameter("frame", pose)
		material = m
		custom_minimum_size = Vector2(maxi(s.w, s.hw) + 2, s.h + s.hh * 0.6)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void: draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)

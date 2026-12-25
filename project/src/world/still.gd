class_name Still
extends TextureRect
## The last picture, held on the screen while another one is being made behind it, and then melting into it. So nobody ever looks at nothing: not when we sit down, and not when we get off.
## take() asks for a copy, says true two pictures later, and only then may the view change. The graphics chip makes the copy, nothing is read back.

var held := false                    # it covers the screen
var _copy := SubViewport.new()
var _from := TextureRect.new()       # the screen once more, as the copy sees it
var _view: View
var _asked := -1                     # how many pictures had been drawn when we asked, or -1
var _since := 0
var _melts := -1.0                   # goes from 1 to 0 when nobody else says how much is left

func setup(view: View) -> Still:
	_view = view
	_copy.disable_3d = true
	_copy.gui_disable_input = true
	_copy.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_copy.size = Vector2i(2, 2)
	_copy.add_child(_from)
	add_child(_copy)
	texture = _copy.get_texture()
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	visible = false
	return self

## True when the copy is there and covers the screen.
func take() -> bool:
	if held: return true
	if _asked < 0:
		_asked = Engine.get_frames_drawn()
		_since = Engine.get_process_frames()
		for p: String in ["texture", "material", "texture_filter", "expand_mode", "stretch_mode", "position", "size"]: _from.set(p, _view.screen.get(p))
		_copy.size = Vector2i(_view.win)
		_copy.render_target_update_mode = SubViewport.UPDATE_ONCE
		return false
	var n := Engine.get_process_frames() - _since
	if n < 2 or (n < 3 and Engine.get_frames_drawn() == _asked): return false # who asks while a picture is being finished gets the next one. A window that nobody sees draws nothing, and then there is nothing to wait for
	held = true
	_asked = -1
	_melts = -1.0
	left(1.0)
	visible = true
	return true

## How much of it is left, 1 to 0. It comes a little nearer while it goes.
func left(q: float) -> void:
	size = _view.win
	pivot_offset = size * 0.5
	modulate.a = smoothstep(0.0, 1.0, q)
	scale = Vector2.ONE * (1.0 + 0.10 * (1.0 - q) * (1.0 - q))
	if q <= 0.0: drop()
## Nobody waits any longer: it melts away by itself.
func melt() -> void:
	if held: _melts = modulate.a
	else: drop()
func drop() -> void:
	held = false
	visible = false
	_asked = -1
	_melts = -1.0
	_copy.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_copy.size = Vector2i(2, 2)
	for p: String in ["texture", "material"]: _from.set(p, null)

func frame(dt: float) -> void:
	if not held: return
	if _melts >= 0.0:
		left(_melts)
		_melts = maxf(0.0, _melts - minf(dt, 0.05) * 2.8)
	elif _view.real: left(_view.real.shut)

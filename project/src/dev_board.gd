class_name DevBoard
extends RefCounted
## Measures sitting down on a ride, a stretch of the way and getting off, with the engine's own meters: Performance, the render times of the viewports, and the levels of the audio server.
## ./see.sh name "demo+board:looper" free=1 real=3. board:looper:look also looks at every picture: is one of them dark, and does it jump? That costs time, so times are only right without it.
## board:looper::6 rides for six seconds. The first go of a visit has everything to make, so it goes twice: "first" and "again".

const DARK := 0.10                    # the average light of a picture below which there is nothing to see
var g: Game
var look := false
var rows: Array[Dictionary] = []
var _from := 0
var _was := 0
var _small: Image = null
var _strip: Array[Image] = []           # some of the pictures, for shots/board_first.png and board_again.png

static func run(game: Game, key: String, way: String, secs: float) -> void:
	for go: String in ["first", "again"]:
		var b := DevBoard.new()
		b.g = game
		b.look = way == "look"
		if go == "first" and way == "warm": Real.prepare(INF)
		await b._go(key, go, secs)

func _go(key: String, go: String, secs: float) -> void:
	var tree := g.get_tree()
	var v: RideView = null
	for q: RideView in g.world.rides.values(): if q.r.key == key or q.r.title == key: v = q
	if v == null:
		print("[board] no such ride: ", key)
		return
	g.view.focus = v.r.middle()
	for i in 30: await tree.process_frame
	var ids := [g.view.vp.get_viewport_rid(), g.get_viewport().get_viewport_rid()]
	for id: RID in ids: RenderingServer.viewport_set_measure_render_time(id, true)
	_from = Time.get_ticks_usec()
	_was = _from
	for i in 12: await _row("park", ids)
	var click := Time.get_ticks_usec()
	g.ride_along(v)
	var there := 0
	while Time.get_ticks_usec() - click < 30000000:
		await _row(_phase(), ids)
		if _phase() == "seat":
			if there == 0: there = Time.get_ticks_usec()
			if Time.get_ticks_usec() - there > int(secs * 1000000.0): break
	var off := Time.get_ticks_usec()
	g.get_off()
	for i in 40: await _row("off", ids)
	for id: RID in ids: RenderingServer.viewport_set_measure_render_time(id, false)
	_say("%s %s" % [key, go], (there - click) / 1000.0 if there else -1.0)
func _phase() -> String:
	var R := g.view.real
	return "wait" if R == null or R.shut >= 1.0 else ("fade" if R.shut > 0.0 else "seat")

func _row(phase: String, ids: Array) -> void:
	if look: await RenderingServer.frame_post_draw
	else: await g.get_tree().process_frame
	var now := Time.get_ticks_usec()
	var o := { phase = phase, at = (now - _from) / 1000.0, took = (now - _was) / 1000.0, script = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, calls = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		chip = RenderingServer.viewport_get_measured_render_time_gpu(ids[0]) + RenderingServer.viewport_get_measured_render_time_gpu(ids[1]),
		engine = RenderingServer.viewport_get_measured_render_time_cpu(ids[0]) + RenderingServer.viewport_get_measured_render_time_cpu(ids[1]) + RenderingServer.get_frame_setup_time_cpu(),
		loud = db_to_linear(maxf(AudioServer.get_bus_peak_volume_left_db(0, 0), AudioServer.get_bus_peak_volume_right_db(0, 0))), light = -1.0, jump = 0.0 }
	_was = now
	if look:
		var im := g.get_viewport().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		var n := rows.filter(func(q: Dictionary) -> bool: return q.phase == phase).size()
		if n in { park = [11], wait = [0, 6, 19], fade = [2, 4, 6], seat = [1], off = [0, 3, 6, 39] }[phase]:
			var c := im.duplicate() as Image
			c.resize(480, 480 * im.get_height() / im.get_width(), Image.INTERPOLATE_BILINEAR)
			_strip.append(c)
		im.resize(48, 27, Image.INTERPOLATE_BILINEAR)
		o.light = _mean(im)
		if _small: o.jump = _apart(_small, im)
		_small = im
	rows.append(o)
static func _mean(im: Image) -> float:
	var s := 0.0
	for y in im.get_height(): for x in im.get_width(): s += im.get_pixel(x, y).get_luminance()
	return s / (im.get_width() * im.get_height())
## How different two pictures are, 0 to 1.
static func _apart(a: Image, b: Image) -> float:
	if a.get_size() != b.get_size(): return 1.0
	var s := 0.0
	for y in a.get_height():
		for x in a.get_width():
			var p := a.get_pixel(x, y)
			var q := b.get_pixel(x, y)
			s += absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b)
	return s / (3.0 * a.get_width() * a.get_height())

func _say(what: String, wait_ms: float) -> void:
	print("[board] %s: %.0f ms from the click to the seat. Sound comes out %.0f ms late" % [what, wait_ms, AudioServer.get_output_latency() * 1000.0])
	for phase: String in ["park", "wait", "fade", "seat", "off"]:
		var l := rows.filter(func(o: Dictionary) -> bool: return o.phase == phase)
		if l.is_empty(): continue
		var f := func(k: String) -> PackedFloat32Array:
			var a := PackedFloat32Array(l.map(func(o: Dictionary) -> float: return o[k]))
			a.sort()
			return a
		var t: PackedFloat32Array = f.call("took")
		var s := "[board]   %-4s %4d pictures, half under %5.1f ms, longest %6.1f | script %5.1f, engine %5.1f, chip %5.1f, %4d calls | loudest %.2f, middle %.3f" % [phase, l.size(), t[t.size() / 2], t[-1], f.call("script")[l.size() / 2], f.call("engine")[l.size() / 2], f.call("chip")[l.size() / 2], f.call("calls")[l.size() / 2], f.call("loud")[-1], f.call("loud")[l.size() / 2]]
		if look: s += " | light %.2f to %.2f, %d dark, biggest jump %.2f" % [f.call("light")[0], f.call("light")[-1], l.filter(func(o: Dictionary) -> bool: return o.light < DARK).size(), f.call("jump")[-1]]
		print(s)
	if _strip.is_empty(): return
	var z := _strip[0].get_size() + Vector2i(4, 4)
	var sheet := Image.create(z.x * 4, z.y * ceili(_strip.size() / 4.0), false, Image.FORMAT_RGB8)
	for i in _strip.size(): sheet.blit_rect(_strip[i], Rect2i(Vector2i.ZERO, z), Vector2i(i % 4, i / 4) * z)
	sheet.save_png("res://../shots/board_%s.png" % what.get_slice(" ", 1))

## One lap as it sounds from the seat: lap:looper:40:name writes shots/name.wav and, beside it, how fast the train was and where. tools/lap.mjs reads both.
static func lap(game: Game, key: String, secs: float, name_: String, start := Callable()) -> void:
	var tree := game.get_tree()
	var v: RideView = null
	for q: RideView in game.world.rides.values(): if q.r.key == key or q.r.title == key: v = q
	if v == null:
		print("[lap] no such ride: ", key)
		return
	Real.prepare(INF)
	game.set_.music = 0.0
	game.ride_along(v)
	while game.view.real == null or game.view.real.shut > 0.0: await tree.process_frame
	var R := game.view.real
	if start.is_valid(): await start.call()
	while v.cars and v.cars.pace(R.no).y < 0.05: await tree.process_frame
	var rec := AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, rec)
	rec.set_recording_active(true)
	var from := Time.get_ticks_usec()
	var log_ := []
	while Time.get_ticks_usec() - from < int(secs * 1000000.0):
		await tree.process_frame
		var o := { t = snappedf((Time.get_ticks_usec() - from) / 1000000.0, 0.001), v = snappedf(R._pace, 0.01), g = snappedf(R._g, 0.01), up = snappedf(R.seat.chair(R.no).basis.z.y, 0.01), dark = snappedf(R._cabin, 0.01) }
		if game.sound.has_method("heard"): o.merge(game.sound.heard())
		log_.append(o)
	rec.set_recording_active(false)
	rec.get_recording().save_to_wav("res://../shots/%s.wav" % name_)
	AudioServer.remove_bus_effect(0, AudioServer.get_bus_effect_count(0) - 1)
	var f := FileAccess.open("res://../shots/%s.json" % name_, FileAccess.WRITE)
	f.store_string(JSON.stringify(log_))
	print("[lap] %s: %d pictures in %.0f s" % [name_, log_.size(), secs])

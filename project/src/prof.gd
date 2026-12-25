class_name Prof
## Where the time of a frame goes: start the game with prof=1 (in a browser on this computer: /?opt=prof=1) and read the log.
static var on := false
static var _sum := {}
static var _last := 0
static var _n := 0
static var _t0 := 0
static var _one := {}                 # the same for this picture alone
static func start() -> void:
	if not on: return
	var was := _last
	_last = Time.get_ticks_usec()
	_n += 1
	if was > 0: _one.engine = _last - was
	var most := 0
	for k in _one: most += _one[k]
	if most > 150000: print("[prof] at %.1f s one picture took %d ms: %s" % [_last / 1000000.0, most / 1000, ", ".join(_one.keys().filter(func(k: String) -> bool: return _one[k] > 2000).map(func(k: String) -> String: return "%s %d" % [k, _one[k] / 1000]))])
	_one = {}
	if _last - _t0 > 4000000:
		var o := []
		var all := 0.0
		for k in _sum:
			o.append("%s %.2f" % [k, _sum[k] / 1000.0 / _n])
			all += _sum[k] / 1000.0 / _n
		if _t0 > 0: print("[prof] %.1f frames a second. Script %.2f ms: %s. Engine: process %.2f ms, %d draws, %dk corners, %d things" % [_n * 1000000.0 / (_last - _t0), all, ", ".join(o), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0, Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)])
		_sum = {}
		_n = 0
		_t0 = _last
static func lap(k: String) -> void:
	if not on: return
	var t := Time.get_ticks_usec()
	_sum[k] = _sum.get(k, 0) + t - _last
	_one[k] = _one.get(k, 0) + t - _last
	_last = t

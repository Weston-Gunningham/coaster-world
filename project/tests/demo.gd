extends SceneTree
func _init() -> void:
	var t := Time.get_ticks_msec(); var co := Company.new(); co.begin("Demo", true, 7); print("land ", Time.get_ticks_msec() - t); t = Time.get_ticks_msec(); Demo.run(co); var p := co.park(); print("demo in ", Time.get_ticks_msec() - t, " ms; rides ", p.rides.size(), " paths ", p.net.at.size(), " decor ", p.decor.size())
	var lost := 0; p.step(0.01)
	for r: Ride in p.rides.values(): if r.gate < 0: lost += 1; print("  no way to ", r.title, " door ", r.door)
	t = Time.get_ticks_msec(); for i in 60 * 240: p.step(1.0 / 60.0)
	print("one day in ", Time.get_ticks_msec() - t, " ms, guests ", p.crowd.count, " mood ", p.crowd.mood(), " stars ", p.stars, " flow ", p.flow, " lost ", lost); t = Time.get_ticks_msec(); for i in 60 * 60: p.step(1.0 / 60.0)
	print("a minute with ", p.crowd.count, " guests: ", Time.get_ticks_msec() - t, " ms (", (Time.get_ticks_msec() - t) / 3600.0, " ms a frame)"); quit()

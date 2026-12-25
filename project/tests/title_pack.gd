extends SceneTree
## Makes art/title.park, the busy park behind the title: ./t.sh title_pack 60
func _init() -> void:
	var t := Time.get_ticks_msec()
	var co := Company.new()
	co.begin("Coaster World", true, 7)
	Demo.run(co)
	var p := co.park()
	for i in 150 * 20: p.step(1.0 / 20.0)
	p.clock = 60.0
	var b := Save.to_bytes(co)
	var f := FileAccess.open("res://art/title.park", FileAccess.WRITE)
	f.store_buffer(b)
	f.close()
	print("title park: ", b.size(), " bytes, ", p.crowd.count, " guests, made in ", Time.get_ticks_msec() - t, " ms")
	Land.store(Land._name(7, "meadow", Land.FLAT_LAND), "res://art/") # so that the very first screen comes up at once
	t = Time.get_ticks_msec()
	var c2 := Company.new()
	c2.unpack(Save.from_bytes(b))
	print("loads in ", Time.get_ticks_msec() - t, " ms, ", c2.park().crowd.count, " guests, ", c2.park().rides.size(), " rides")
	quit()

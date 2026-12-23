extends SceneTree
## Is the first piece of land always a good one? Looks at many random maps. ./t.sh starts 58 -- from=1 n=40 biome=meadow
func _init() -> void:
	var o := { from = "1", n = "40", biome = "meadow" }
	for a in OS.get_cmdline_user_args(): if a.contains("="): o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var rows := []
	var t := Time.get_ticks_msec()
	for s in range(int(o.from), int(o.from) + int(o.n)):
		var L := Land.new()
		L.make(s * 911 + 7, o.biome)
		var g := L.gate
		var wet := 0
		var hilly := 0
		var low := 99
		var top := 0
		for y in range(240, 272):
			for x in range(240, 272):
				if L.wet(x, y): wet += 1
				if not L.is_flat(x, y): hilly += 1
				low = mini(low, L.height(x, y))
				top = maxi(top, L.height(x, y))
		var wide := 0 # water in the land around it, where the park grows
		for y in range(176, 272): for x in range(192, 320): wide += 1 if L.wet(x, y) else 0
		rows.append([wet / 10.24, hilly / 10.24, top - low, wide / 122.88, s * 911 + 7])
	print("%d maps, %d ms each" % [rows.size(), (Time.get_ticks_msec() - t) / rows.size()])
	for k in 4:
		rows.sort_custom(func(a: Array, b: Array) -> bool: return a[k] > b[k])
		var line := []
		for i in 8: line.append("%d: %.0f" % [rows[i][4], rows[i][k]])
		print(["under water %", "sloping %", "height range", "water around %"][k], "  worst ", ", ".join(line), "   middle ", "%.0f" % rows[rows.size() / 2][k])
	quit()

class_name ClearTool
extends Tool
## Takes things away. Tap a ride, a stall or a path to remove it, drag to sweep away trees and scenery.

var n := 2
var _at := Vector2i(-1, -1)
var _busy := false

func _init() -> void: grabs = true
func begun() -> void: g.hint("clear")
func stop() -> void: g.world.mark([])
func work() -> Array: return ["clear"]
func held() -> Dictionary: return { k = "area", x = _at.x - (n - 1) / 2, y = _at.y - (n - 1) / 2, n = n } if _at.x >= 0 and (g.mouse or g._down) else {}
func _marks() -> void:
	var m := []
	if _at.x >= 0:
		for y in range(_at.y - (n - 1) / 2, _at.y - (n - 1) / 2 + n): for x in range(_at.x - (n - 1) / 2, _at.x - (n - 1) / 2 + n): m.append([x, y, -1, Color("#e2574f")])
	g.world.mark(m)
func hover(p: Vector2) -> void:
	last = p
	var q := g.world.pick(p)
	if q.has("ride"):
		var r: Ride = q.ride
		var m := []
		if r.sort != "track":
			for j in r.d:
				for i in r.w: m.append([r.x + i, r.y + j, r.z, Color("#e2574f")])
		else:
			for c in r.platform(): m.append([c.x, c.y, r.z, Color("#e2574f")])
		g.world.mark(m)
		return
	_at = tile_at(p)
	_marks()
func press(p: Vector2) -> void:
	var q := g.world.pick(p)
	_busy = false
	if q.has("ride"):
		_busy = true
		remove(g, q.ride)
		return
	if q.has("path") and _bare(q.path):
		_busy = true
		var c := g.park.net.cell[q.path]
		if g.act({ a = "unpath", x = c.x, y = c.y, z = c.z, t = 1 }) and g.sound: g.sound.play("unpiece")
		return
	if q.has("tile") and not q.has("path") and g.park.dig_at(q.tile) and g.park.at(q.tile.x, q.tile.y) == 0 and g.park.on_tile.get(q.tile, []).is_empty() and g.park.land.tree[Dig.number(q.tile.x, q.tile.y)] == 0:
		_busy = true
		remove_dig(g, g.park.dig_at(q.tile))
		return
	_sweep(p, true)
func _bare(c: int) -> bool: # furniture goes first, then the path itself
	return g.park.net.extra[c] == 0
func drag(p: Vector2) -> void: if not _busy: _sweep(p, false)
func _sweep(p: Vector2, first: bool) -> void:
	var t := tile_at(p)
	if t.x < 0 or (t == _at and not first): return
	_at = t
	_marks()
	if g.act({ a = "clear", x = t.x, y = t.y, n = n }, true) and g.sound: g.sound.play("sweep")
	elif first: g.no("Nothing to clear here.")
func release(_p: Vector2, _tapped: bool) -> void: if not g.mouse: g.world.mark([])

static func remove(g: Game, r: Ride) -> void:
	var back := r.value() * (0.9 if not r.built else 0.35 * (1.0 - r.worn * 0.5))
	g.hud.sure("Remove %s?" % r.title, "You get %s back." % UiText.money(back) if not g.co.free else "It will be gone for good.", "Remove", func() -> void:
		if g.act({ a = "scrap", id = r.id, l = 1 }):
			if g.sound: g.sound.play("crash")
			if g.hud.page: g.hud.close())
static func remove_dig(g: Game, d: Dig) -> void:
	var stop := d.job != ""
	var back := d.bill * 0.9 if stop else d.spent * 0.35
	var what := "Stop the diggers?" if stop else ("Fill in %s?" if d.kind == "lake" else "Take %s away?") % d.title
	var then := "The ground will be as it was." if stop else "There will be lawn again."
	g.hud.sure(what, then + (" You get %s back." % UiText.money(back) if not g.co.free else ""), "Stop" if stop else ("Fill it in" if d.kind == "lake" else "Take away"), func() -> void:
		if g.act({ a = "scrap", id = d.id }):
			if g.sound: g.sound.play("dig")
			if g.hud.page: g.hud.close())
func bar() -> Control:
	var t := UI.text("Tap a ride, stall, path or lake to remove it. Drag to sweep away trees and scenery.", "text", UI.SOFT, true)
	t.custom_minimum_size.x = 200
	var size_ := UI.row(2)
	UI.put(size_, [UI.button("-", "paper", func() -> void:
		n = maxi(1, n - 1)
		g.hud.tool_bar()), UI.text("%dx%d" % [n, n], "bold"), UI.button("+", "paper", func() -> void:
		n = mini(6, n + 1)
		g.hud.tool_bar())])
	return frame_bar([t], [leave_button(), size_])

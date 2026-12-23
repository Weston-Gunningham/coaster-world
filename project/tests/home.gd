extends SceneTree
## Closes a layout and prints the whole list: ./g.sh --headless --path project -s res://tests/home.gd -- type "pieces"
func _init() -> void:
	var a := OS.get_cmdline_user_args(); Track.piece("st"); var w := Track.words(a[1]); var type: Dictionary = Catalog.TRACKS[a[0]]; var h := Track.Head.new(int(a[2]) if a.size() > 2 else 1, 0, 8, 0); var ln := Track.line(h, w)
	var home := Track.finish(type, ln.heads[-1], ln.heads[0], func(_c): return false); var full := w + home; var r := Physics.run(type, full, Track.line(h, full)); print("LIST ", " ".join(full)); print(r.ok, " ", r.why, " buzz ", r.get("buzz"), " time ", r.get("time")); quit()

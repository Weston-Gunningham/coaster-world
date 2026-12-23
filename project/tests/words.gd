extends SceneTree
func _init() -> void:
	Track.piece("st"); var g := {}
	for w in Track.P: var p: Dictionary = Track.P[w]; if not g.has(p.group): g[p.group] = []; 
	for w in Track.P: var p: Dictionary = Track.P[w]; g[p.group].append("%s(%s,%.1f%s)" % [w, p.move, p.len, "," + str(p.get("need", "")) if str(p.get("need", "")) != "" else ""])
	for q in g: print(q, ": ", " ".join(g[q]))
	for t in Catalog.TRACKS: var o := []; for w in Track.P: if Track.allowed(Catalog.TRACKS[t], w): o.append(w)
	quit()

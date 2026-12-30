class_name Net
extends Node
## Sharing a park through the server. One game keeps the clock and the money (the keeper). Everybody's actions go round through the server, which
## numbers them. The others let their own crowd walk about and are told the numbers. What is said on the line is described in ONLINE.md.

const GAME := 2                   # which game this is. One more when an older one could not play along: it would build something else from the same action. The build writes it beside the page (build.json), where the server reads it
const BEAT := 1.5                 # seconds between two reports of the keeper
const BIG := 6 * 1024 * 1024
const PATIENCE := 100.0           # seconds to wait for a server. A free one sleeps when nobody plays and needs about a minute to wake up
const LETTERS := "23456789BCDFGHJKMNPQRSTVWXZ"
const NAMES := [["Sunny", "Lucky", "Merry", "Brave", "Fuzzy", "Jolly", "Dizzy", "Snappy"], ["Otter", "Robin", "Fox", "Panda", "Gecko", "Moose", "Badger", "Koala"]]

var g: Game
var state := "off"                # off, busy (on the way in), on, lost (trying to get back)
var code := ""
var look := ""
var error := ""
var missed := ""                  # the code of a park that would not open, for another try
var people: Array = []            # [{ id, name, me, keeper, look, away }]
var opening := false              # a link in the address is being opened
var seeing := false               # only looking round
var skew := 0.0                   # server time minus the time of this device

var _ws: WebSocketPeer = null
var _said := false                # the first message has gone out
var _old: Array = []              # lines being hung up: [peer, seconds left]
var _want := {}                   # what to say when the line opens
var _bring := PackedByteArray()   # and the state that goes with it
var _in := {}                     # we are being let in; the state follows
var _slot := ""                   # the saved park this belongs to
var _own := false                 # our own copy was the newest
var _me := -1
var _keeper := -1
var _epoch := ""
var _seen := 0                    # number of the last action we heard of
var _mine := 0                    # number of our own last action
var _k := 0
var _sent: Array = []             # ours, without a number yet: [k, action]
var _did: Array = []              # the last things we did in this park: { i = which of ours it is, k, d = the action }, for a copy of it that lacks some
var _did_new := false             # and the disk does not have them all
var _shared := false              # the park that is being played has a code, even when the line is given up
var _local := {}                  # our own copy of a park that is being opened
var _asking := false              # we said that we are back, and wait for what we have missed
var _down := 0.0                  # until when our copy was the newest, once the line is dead
var _apart := false               # what is built without a line gets numbers far from those that others give away meanwhile
var _fresh_line := false
var _syncing := 0.0
var _odd := 0                     # reports in a row that do not match our park
var _lag := 0.0                   # how far the keeper's clock is ahead of ours
var _beat_in := 0.0
var _turn := 0
var _again := 0.0
var _ringing := 0.0               # how long this try has been without an answer
var _tries := 0
var _since := 0.0                 # how long this state has lasted
var _gone := 0.0                  # how long we slept
var _kept := 0.0                  # when the server last got the whole park
var _cb: JavaScriptObject = null
var _told_old := false            # that the page is older than the server

func setup(game: Game) -> Net:
	g = game
	if OS.has_feature("web"):
		_cb = JavaScriptBridge.create_callback(func(a: Array) -> void: _hidden(bool(a[0])))
		JavaScriptBridge.get_interface("window").cwHidden = _cb
		JavaScriptBridge.eval("document.addEventListener('visibilitychange',function(){window.cwHidden(document.hidden)});addEventListener('pagehide',function(){window.cwHidden(true)})", true)
	return self
func key() -> String: return "%s %s %s %s %s" % [state, code, look, error, people.map(func(p: Dictionary) -> String: return "%d%s%s" % [p.id, p.name, p.keeper])]
func alone() -> bool: return people.size() < 2
func keeps() -> bool: return _keeper == _me
## Where the server is. In a browser it is wherever the page came from.
func home() -> String:
	if g.opts.has("server"): return str(g.opts.server)
	if OS.has_feature("web"): return str(JavaScriptBridge.eval("location.origin", true))
	return FileAccess.get_file_as_string("res://server.txt").strip_edges() if FileAccess.file_exists("res://server.txt") else ""
func link(just_look := false) -> String: return "%s/%s" % [home(), look if just_look else code]
func name_() -> String:
	if str(g.set_.get("name", "")) == "":
		g.set_.name = "%s %s" % [NAMES[0][randi() % 8], NAMES[1][randi() % 8]]
		g.keep_options()
	return str(g.set_.name)

## This device: random letters, for counting who did how much.
func hand() -> String:
	if str(g.set_.get("hand", "")).length() != 8:
		g.set_.hand = ""
		for i in 8: g.set_.hand += LETTERS[randi() % LETTERS.length()]
		g.keep_options()
	return g.set_.hand

# ================================================================ getting in
## A code in the address of the page. A link that was cut short on its way here is told apart from none at all.
func boot() -> void:
	var c := ""
	if OS.has_feature("web"): c = str(JavaScriptBridge.eval("location.pathname.slice(1)||new URLSearchParams(location.search).get('w')||''", true))
	elif g.opts.has("join"): c = str(g.opts.join)
	if c == "" or c == "index.html": return
	c = clean(c)
	if c.length() != 8:
		error = "This link is not complete. A link to a park ends in eight letters and numbers."
		return
	opening = true
	g.to_title()
	join(c)
static func clean(t: String) -> String: # from a code or a whole link
	var s := t.strip_edges().trim_suffix("/").get_slice("?", 0)
	if "/" in s: s = s.get_slice("/", s.get_slice_count("/") - 1)
	var o := ""
	for c in s.to_upper(): if c in LETTERS: o += c
	return o
func share() -> void:
	if state != "off" or not g.playing or g.co.visit: return
	error = ""
	g.co.saved = g.co.now()
	_slot = g.slot
	_did = []
	_go("busy")
	_open({ t = "make", v = GAME, name = name_(), info = _info(), id = hand(), hands = g.co.hands }, Save.to_bytes(g.co))
func join(c: String) -> void:
	c = clean(c)
	if c.length() != 8:
		_fail("A park code has eight letters and numbers.")
		return
	for q in Save.list():
		if str(q.get("code", "")) == c:
			reopen(q.id, c, str(q.get("look", "")))
			return
	_start(c, "", "")
## A shared park that is saved here too. Whichever is newer counts: this copy, or the one on the server.
func reopen(id: String, c: String, l: String) -> void: _start(c, l, id)
func _start(c: String, l: String, id: String) -> void:
	leave()
	error = ""
	_slot = id
	code = c
	look = l
	_go("busy")
	_local = Save.read(id) if id != "" else {}
	_did = Save.deeds(id) if id != "" else []
	for e: Dictionary in _did: # the numbers that the server knew them by are over
		_k += 1
		e.k = _k
	var q := Save.info(id) if id != "" else {}
	var m := { t = "join", v = GAME, code = c, look = l, name = name_(), id = hand(), have = roundi(float(q.get("until", q.get("saved", 0))) * 1000.0) if not _local.is_empty() else 0 }
	if _local.has("hands"): m.hands = _local.hands
	_open(m)
	if g.title_: g.title_.wait("Opening %s..." % str(q.get("title", "the shared park")))
func give_up() -> void:
	_hang_up()
	_reset()
	opening = false
	if g.title_: g.title_.open()
func _go(s: String) -> void:
	state = s
	_since = 0.0
	_tries = 0
func _open(say: Dictionary, bytes := PackedByteArray()) -> void:
	_want = say
	_bring = bytes
	_ring()
func _ring() -> void:
	var u := home()
	if u == "":
		_fail("This copy of the game does not know where the server is.")
		return
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = BIG
	_ws.outbound_buffer_size = BIG
	_ws.max_queued_packets = 4096
	_said = false
	_fresh_line = true
	_ringing = 0.0
	if _ws.connect_to_url(u.replace("http", "ws") + "/ws") != OK: _ws = null
	_again = 1.5
func _fail(t: String) -> void:
	error = t
	var id := _slot
	var was_code := code
	var was_look := look
	_hang_up()
	_reset()
	error = t
	missed = was_code
	opening = false
	if g.playing:
		g.no(t)
		return
	if g.title_: g.title_.open()
	if id != "" and t.begins_with("The server"): # the copy on this device still works
		g.hud.ask("No connection", UI.text("The server cannot be reached, so this shared park cannot be opened. You can play a copy on your own. What you change in the copy stays here.", "text", UI.INK, true),
			[["Try again", "green", func() -> void: reopen(id, was_code, was_look)], ["Play a copy", "paper", func() -> void: _copy(id)]])
func _copy(id: String) -> void:
	var o := Save.read(id)
	if o.is_empty(): return
	o.title = UiText.clean(str(o.title), 21) + " (copy)"
	await g.ground_of(o)
	g.resume(o, Save.fresh())
	g.save()

var _hold := false # the ground is being made: whatever comes in meanwhile waits in the line
func _enter(b: PackedByteArray) -> void:
	var m := _in
	_in = {}
	_asking = false
	var first := state == "busy"
	var made: bool = first and _want.t == "make"
	var came := not b.is_empty() # a whole park, and not only what we have missed
	var o := {}
	if came:
		o = Save.from_bytes(b)
		if o.is_empty():
			_fail("The shared park could not be read.")
			return
	elif first and not made: o = _local
	if not o.is_empty():
		var line := _ws
		_hold = true
		await g.ground_of(o)
		_hold = false
		if _ws != line or state == "off": return
	_me = int(m.me)
	_epoch = str(m.epoch)
	g.others.again()
	seeing = bool(m.seeing)
	if not seeing: code = str(m.code)
	look = str(m.look)
	skew = float(m.now) / 1000.0 - Time.get_unix_time_from_system()
	_go("on")
	_syncing = 0.0
	_odd = 0
	var had := _seen
	_seen = int(m.n)
	_mine = 0
	_kept = Time.get_ticks_msec() / 1000.0
	opening = false
	var mine := {} # what we had until now
	var paid := {}
	if made: Save.note(_slot, { code = code, look = look })
	elif first:
		if _slot == "" and not seeing: _slot = Save.fresh()
		_keeper = int(m.keeper)
		if came: mine = _local
		g.resume(o, "" if seeing else _slot, seeing)
	elif came:
		mine = g.co.pack()
		paid = g.refresh(o)
	_local = {}
	_shared = not seeing
	g.co.skew = skew
	_who(m)
	for e in m.acts:
		if not came and (int(e.n) <= had or (int(e.f) == _me and _drop_sent(int(e.k)))): continue # we know that, or did it ourselves
		_do(e.d, str(e.get("h", "")), int(e.f), not first)
	var fits := true
	if came and not seeing: fits = _redo(o, mine)
	elif _fresh_line: for e in _sent: _say({ t = "act", k = e[0], d = e[1] }) # what we did while the line was down
	_fresh_line = false
	g.speed = int(m.pace)
	_address(look if seeing else code)
	if keeps() and not paid.is_empty(): g.welcome(paid)
	elif _gone > 0.0 and not came: # we were asleep: did somebody else keep the clock?
		if not keeps(): _sync()
		elif g.speed > 0: g.welcome(g.co.woke(_gone))
	_gone = 0.0
	if seeing or made: return
	# Nothing that somebody has built is ever let go. What the shared park lacks of our copy stays beside it.
	if came and not mine.is_empty() and (not fits or _lacks(mine, o)): _two(Save.aside(mine))
	if came or first: g.save()
## A park has come from the server. Does again what we did and it lacks. False when something of that has no place any more.
func _redo(o: Dictionary, mine: Dictionary) -> bool:
	if not o.has("hands"): # from a game that did not count yet: only what the server has not confirmed is sure to be missing
		if _fresh_line:
			for e in _sent:
				_do(e[1], "", _me, false)
				_say({ t = "act", k = e[0], d = e[1] })
		g.co.hands = (mine.get("hands", {}) as Dictionary).duplicate()
		return true
	var fits := true
	var got := int(g.co.hands.get(hand(), 0))
	var now := {} # things that have another number now, because somebody else has given theirs away
	if _fresh_line: _sent = []
	for e: Dictionary in _did:
		if int(e.i) <= got: continue
		var d: Dictionary = e.d
		var a := str(d.a)
		var n := int(d.get("i", 0)) if a in ["build", "decor", "hire", "dig"] else 0
		if n and (g.park.rides.has(n) or g.park.digs.has(n) or g.park.decor.has(n) or g.park.staff.any(func(q: Dictionary) -> bool: return q.id == n)):
			d.i = g.park.free_id(maxi(0, _me))
			now[n] = d.i
		if a != "co" and d.has("id"): d.id = now.get(int(d.id), int(d.id))
		if a == "co" and str(d.get("do", "")) == "unprint": d.do = "" # the list of plans may be another one
		if _do(d, hand(), _me, false) != "" and a in ["build", "decor", "path", "queue", "move", "extra", "shape", "water", "dig"]:
			if not e.has("lost"): fits = false # once is enough: the version that has it was kept then
			e.lost = true
			if n: now[n] = -1
		e.i = int(g.co.hands[hand()])
		_did_new = true
		if _fresh_line:
			_sent.append([e.k, d])
			_say({ t = "act", k = e.k, d = d })
	return fits
## Does the park that we are in now lack something of the copy that we had?
func _lacks(mine: Dictionary, o: Dictionary) -> bool:
	if not mine.has("hands") or not o.has("hands"): return state == "on" and float(mine.get("played", 0)) > float(o.get("played", 0)) + 60.0 and _did.is_empty()
	for d in mine.hands: if int(g.co.hands.get(d, 0)) < int(mine.hands[d]): return true
	return false
func _two(name_of: String) -> void:
	if name_of == "": return
	var was := g.co
	while g.hud.modal and g.co == was: await get_tree().process_frame
	if g.playing: g.hud.ask("Two versions of this park", UI.text("Somebody else has gone on with this park while yours had no connection, and not everything fits into one. This is the shared one. Your own version is on the first screen, under Your parks. It is called %s." % name_of, "text", UI.INK, true), [["Good", "green"]])
func _drop_sent(k: int) -> bool:
	for i in _sent.size():
		if _sent[i][0] == k:
			_sent.remove_at(i)
			return true
	return false
func _address(c: String) -> void: # so that loading the page again leads back here
	if OS.has_feature("web"): JavaScriptBridge.eval("history.replaceState(null,'','/%s')" % c, true)

# ================================================================ leaving
func leave() -> void:
	_did = []
	_did_new = false
	_shared = false
	if state == "off": return
	if state == "on":
		if keeps() and not seeing: _snap()
		_say({ t = "bye" })
	_hang_up()
	_reset()
	_address("")
func _hang_up() -> void:
	if _ws:
		if _ws.get_ready_state() == WebSocketPeer.STATE_OPEN: _old.append([_ws, 3.0])
		else: _ws.close()
	_ws = null
func _reset() -> void:
	_go("off")
	code = ""
	look = ""
	missed = ""
	people = []
	g.others.clear()
	seeing = false
	_sent = []
	_seen = 0
	_mine = 0
	_epoch = ""
	_me = -1
	_keeper = -1
	_in = {}
	_slot = ""
	_local = {}
	_gone = 0.0
	_asking = false
	_syncing = 0.0
	if g.co: g.co.puppet = false
func _cut() -> void: # the line went dead
	_ws = null
	match state:
		"busy":
			if _since > PATIENCE: _fail("The server cannot be reached. Check the internet and try again.")
			elif OS.has_feature("web") and not bool(JavaScriptBridge.eval("navigator.onLine", true)): _fail("The server cannot be reached, because this device is offline.")
			else: _again = 2.0
		"on":
			_down = _until() + 3.1 # the server takes a copy for newer only from three seconds on
			_apart = true
			_go("lost")
			_asking = false
			_again = 0.4
			_syncing = 0.0
		"lost": _again = minf(5.0, 1.0 + _tries * 0.8)
func _back() -> void: # try to pick the line up again
	_tries += 1
	if state == "lost":
		_want = { t = "join", v = GAME, code = look if seeing else code, look = look, name = name_(), id = hand(), epoch = _epoch, since = _seen, me = _me, have = 0 if seeing else roundi(_down * 1000.0), hands = g.co.hands }
		_bring = PackedByteArray()
	_ring()

# ================================================================ on the line
func _process(dt: float) -> void:
	for q in _old.duplicate():
		q[0].poll()
		q[1] -= dt
		if q[1] < 2.6 and q[0].get_ready_state() == WebSocketPeer.STATE_OPEN: q[0].close()
		if q[1] <= 0.0 or q[0].get_ready_state() == WebSocketPeer.STATE_CLOSED: _old.erase(q)
	if state == "off": return
	_since += dt
	if state == "lost" and _since - dt < 4.0 and _since >= 4.0: g.hud.toast("The connection dropped. Trying to get back...", "i_warn", "chip_light", 4.0)
	if _ws == null:
		_again -= dt
		if _again <= 0.0: _back()
		return
	_ws.poll()
	match _ws.get_ready_state():
		WebSocketPeer.STATE_CONNECTING:
			_ringing += dt
			if _ringing > 40.0 or (state == "busy" and _since > PATIENCE): # nobody picks up
				_ws.close()
				_cut()
		WebSocketPeer.STATE_OPEN:
			if not _said:
				_said = true
				_say(_want)
				if not _bring.is_empty(): _ws.send(_bring, WebSocketPeer.WRITE_MODE_BINARY)
			while _ws and not _hold and _ws.get_available_packet_count() > 0:
				var b := _ws.get_packet()
				if not _ws.was_string_packet():
					if not _in.is_empty(): _enter(b)
				else:
					var m: Variant = JSON.parse_string(b.get_string_from_utf8())
					if m is Dictionary: _hear(m)
			if _ws and state == "on" and not _hold: _report(dt)
		WebSocketPeer.STATE_CLOSED: _cut()
func _say(m: Dictionary) -> void:
	if _ws and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN: _ws.send_text(JSON.stringify(m, "", false, true))

func _hear(m: Dictionary) -> void:
	match str(m.get("t", "")):
		"in":
			_in = m
			if not bool(m.blob): _enter(PackedByteArray())
		"no": _refused(str(m.why))
		"yours": # ours is the newest
			_sent = []
			if state == "busy": _send_state(Save.file(_slot), Save.info(_slot), _local.get("hands"))
			else: _snap()
		"snap?": _snap()
		"act":
			_seen = int(m.n)
			if m.d is Dictionary and m.d.get("a") == "co" and m.d.get("do") in ["go", "site", "flat"]: # they take us to another park, or this one gets other land
				var line := _ws
				_hold = true
				await g.ground_for(m.d)
				_hold = false
				if _ws != line: return
			_do(m.d, str(m.get("h", "")), int(m.f), true)
		"ack":
			_seen = int(m.n)
			_mine = _seen
			_drop_sent(int(m.k))
		"beat": _told(m.d)
		"who": _who(m)
		"pace":
			g.speed = int(m.v)
			g.hud.toast("%s %s." % [_name_of(int(m.f)), "stopped the clock" if g.speed == 0 else ("started the clock again" if g.speed == 1 else "made time go faster")], "i_bell")
		"wake": _ask_back()
		"here": g.others.heard(int(m.f), m.get("d"))
		"hi": g.others.hailed(m)
		"said": g.others.said(m)
		"talk": g.others.talked(m.get("l"))
func _refused(why: String) -> void:
	if why == "old":
		_outdated()
		return
	if state == "lost" and why != "missing": # that may pass, and the game goes on meanwhile
		_hang_up()
		_again = 8.0
		return
	match why:
		"full": _fail("Eight people are in this park already. Try again later.")
		"often": _fail("That was a lot of tries. Wait a few minutes.")
		"missing": _fail("There is no park behind this code right now. Check the code, or ask whoever sent it to open the park once.")
		_: _fail("The server had a problem. Try again in a moment.")

## The page still holds an older game than the server. What was built stays on this device, and the newer game joins it in.
func _outdated() -> void:
	var web := OS.has_feature("web")
	if state == "busy": _fail("Coaster World has been updated.")
	else: # we were playing together. One goes on alone, and the line is not tried again
		_hang_up()
		_again = INF
		if _told_old: return
	_told_old = true
	if not web:
		g.hud.ask("There is a newer Coaster World", UI.text("Playing together needs the newest version of the game. This copy goes on without a connection, and nothing gets lost.", "text", UI.INK, true), [["All right", "green", func() -> void: pass]])
		return
	g.hud.ask("Coaster World has been updated", UI.text("Load the page again to go on playing together. Everything you have built is kept.", "text", UI.INK, true), [["Load it again", "green", g.reload], ["Later", "paper", func() -> void: pass]])

func _who(m: Dictionary) -> void:
	var was := people
	_keeper = int(m.keeper)
	people = []
	for p in m.people: people.append({ id = int(p.i), name = str(p.n), me = int(p.i) == _me, keeper = int(p.i) == _keeper, look = int(p.l) == 1, away = int(p.get("a", 0)) == 1 })
	g.others.who(people)
	g.co.puppet = _keeper >= 0 and not keeps()
	g.park.crowd.told = -1
	_lag = 0.0
	if was.is_empty(): return
	for p in people:
		if not p.me and not was.any(func(q: Dictionary) -> bool: return q.id == p.id): g.hud.toast("%s %s." % [p.name, "is looking round" if p.look else "is here. You see each other's hands and plans. Tap their name for more"], "i_heart", "chip_light", 5.0)
	for q in was:
		if not q.me and not people.any(func(p: Dictionary) -> bool: return q.id == p.id): g.hud.toast("%s has gone home." % q.name, "i_bell")
func _name_of(i: int) -> String:
	for p in people: if p.id == i: return p.name
	return "Somebody"

# ================================================================ actions
## Why nothing can be changed just now, or "".
func blocked() -> String:
	if _syncing > 0.0: return "One moment. The park is being brought up to date."
	if state == "lost" and not alone() and _since > 6.0: return "Waiting for the connection to come back."
	return ""
## Before an action is done here: numbers and names that must be the same for everybody.
func stamp(m: Dictionary) -> void:
	if state != "on" and state != "lost": return
	if state == "lost" and _apart:
		g.park.next += 8 * (1 + randi() % 20000)
		_apart = false
	match str(m.a):
		"build":
			m.i = g.park.free_id(maxi(0, _me))
			if str(m.get("n", "")) == "": m.n = g.park._fresh_name(str(Catalog.find(str(m.k)).name))
		"decor": m.i = g.park.free_id(maxi(0, _me))
		"dig":
			if not m.has("id"):
				m.i = g.park.free_id(maxi(0, _me))
				if str(m.get("n", "")) == "": m.n = g.park._dig_name("", str(m.k))
		"hire":
			m.i = g.park.free_id(maxi(0, _me))
			m.n = Guest.FIRST[randi() % Guest.FIRST.size()]
func acted(m: Dictionary) -> void:
	if g.co.visit: return
	_count(hand())
	if not _shared: return
	_k += 1
	var d := m.duplicate()
	_did.append({ i = int(g.co.hands[hand()]), k = _k, d = d })
	if _did.size() > 800: _did.pop_front()
	_did_new = true
	if state != "on" and state != "lost": return
	_sent.append([_k, d])
	if state == "on": _say({ t = "act", k = _k, d = m })
	elif _sent.size() > 800: _sent.pop_front()
func _count(who: String) -> void: if who != "": g.co.hands[who] = int(g.co.hands.get(who, 0)) + 1
func pace(n: int) -> void: if state == "on" and not seeing: _say({ t = "pace", v = n })
func _do(d: Variant, who: String, from: int, show: bool) -> String: # somebody else did this, or we did it before
	if not d is Dictionary or not d.has("a"): return "" # the server has only gone on counting
	_count(who) # even if it has no effect: it counts for everybody alike
	var what := g.others.about(d) if show else ""
	g.co.trust = true
	var why := g.park.act(d)
	g.co.trust = false
	if show and from != _me and why == "": g.told(d, _name_of(from), from, what)
	return why

# ================================================================ one keeps the clock, the others are told
func _report(dt: float) -> void:
	g.others.tell(dt)
	if _syncing > 0.0:
		_syncing -= dt
		if _syncing <= 0.0: _sync()
	_beat_in -= dt
	if _beat_in > 0.0 or not keeps() or alone(): return
	_beat_in = BEAT
	var p := g.park
	var c := g.co
	var ids: Array = p.rides.keys()
	var some := []
	for i in mini(10, ids.size()):
		var r: Ride = p.rides[ids[(_turn + i) % ids.size()]]
		some.append([r.id, r.riders, roundi(r.earned), r.today, snappedf(r.likes, 0.01), snappedf(r.worn, 0.001)])
	_turn += 10
	_say({ t = "beat", d = { h = p.id, n = _seen, k = p.mark(), c = snappedf(c.cash, 0.01), m = c.hammers, l = c.loan, r = c.rank, t = snappedf(p.clock, 0.01), s = p.stars, e = p.best, v = p.visitors, f = p.flow, w = p.rain,
		g = p.crowd.count, o = p.crowd.last_mood, b = p.books[-1], x = p.rides.values().filter(func(r: Ride) -> bool: return r.broken).map(func(r: Ride) -> int: return r.id), i = some } })
func _told(d: Variant) -> void:
	if not d is Dictionary or keeps() or _syncing > 0.0: return
	var c := g.co
	var p := g.park
	if str(d.h) != p.id: return
	var sure := int(d.n) >= _mine and _sent.is_empty() # it knows about everything we did
	if sure:
		c.cash = float(d.c)
		c.hammers = int(d.m)
		c.loan = float(d.l)
		while c.rank < int(d.r) and c.rank < Company.RANKS.size() - 1:
			c.rank += 1
			c.ranked.emit(c.rank)
	p.stars = float(d.s)
	p.best = int(d.e)
	p.visitors = int(d.v)
	p.flow = float(d.f)
	p.rain = float(d.w)
	p.crowd.told = int(d.g)
	p.crowd.last_mood = float(d.o)
	_lag = float(d.t) - p.clock
	if d.b is Dictionary and int(d.b.get("day", 0)) == int(p.books[-1].day): for k in d.b: p.books[-1][k] = d.b[k]
	for q in d.i:
		var r: Ride = p.rides.get(int(q[0]))
		if r == null: continue
		r.riders = int(q[1])
		r.earned = float(q[2])
		r.today = int(q[3])
		r.likes = float(q[4])
		r.worn = float(q[5])
	var down := {}
	for id in d.x: down[int(id)] = 1
	for r: Ride in p.rides.values():
		if r.broken == down.has(r.id): continue
		if r.broken: p.crowd.mend(r)
		else: p.crowd.break_down(r)
	# the same park? only fair to ask when both have heard of the same actions
	if sure and int(d.n) == _seen:
		_odd = 0 if int(d.k) == p.mark() else _odd + 1
		if _odd >= 3 or absf(_lag) > 90.0: _sync()
func _sync() -> void: # start again from the keeper's copy
	_odd = 0
	_syncing = 8.0
	_say({ t = "sync" })
## How fast time should go here to stay with the keeper.
func nudge() -> float: return clampf(1.0 + _lag * 0.25, 0.25, 6.0) if g.co.puppet and absf(_lag) > 0.4 else 1.0

func _info() -> Dictionary: return { title = g.co.title, rank = g.co.rank, parks = g.co.parks.size(), guests = g.co.guests_all(), free = g.co.free }
func _snap() -> void:
	g.co.saved = g.co.now()
	_send_state(Save.to_bytes(g.co), _info(), g.co.hands)
func _send_state(b: PackedByteArray, info: Dictionary, hands: Variant) -> void:
	var m := { t = "snap", n = _seen, info = info }
	if hands is Dictionary: m.hands = hands
	_say(m)
	if _ws: _ws.send(b, WebSocketPeer.WRITE_MODE_BINARY)
	_kept = Time.get_ticks_msec() / 1000.0
## The game has just been saved on this device. The server knows every action since it last got a whole park, so that does not have to be often.
func saved(b: PackedByteArray, leaving := false) -> void:
	if state == "on" and keeps() and not seeing and not _asking and _gone == 0.0 and (leaving or Time.get_ticks_msec() / 1000.0 - _kept > 20.0): _send_state(b, _info(), g.co.hands)
## What belongs to a shared park that is saved on this device.
func about() -> Dictionary: return { code = code, look = look, until = _until() } if state == "on" or state == "lost" else {}
## Until when nobody can have a newer copy than ours. While the line is dead, or we sleep, others may go on with the park.
func _until() -> float: return _down if state == "lost" else g.co.now() - _gone
## What we did lately, for the disk. Nothing when it has all that already.
func deeds() -> PackedByteArray:
	if not _did_new or not _shared: return PackedByteArray()
	_did_new = false
	return var_to_bytes(_did).compress(FileAccess.COMPRESSION_DEFLATE)
## The program is about to close: give the last words time to leave.
func flush() -> void:
	if _ws == null or state != "on": return
	for i in 30:
		_ws.poll()
		if _ws.get_current_outbound_buffered_amount() == 0: return
		OS.delay_msec(10)

# ================================================================ sleeping
func _hidden(on: bool) -> void:
	if on:
		if g.playing: g.save(true)
		_asking = false
		if state == "on": _say({ t = "away" })
	else: _ask_back()
func woke(gap: float) -> void:
	_gone += gap
	_ask_back()
func _ask_back() -> void:
	if state != "on" or _asking: return
	_asking = true
	_say({ t = "back", since = _seen })

# ================================================================ for the menus
func status() -> String:
	match state:
		"lost": return "Trying to get the connection back..."
		"on":
			if seeing: return "You are looking round. Nothing you do changes this park."
			if not keeps(): return "Everything is saved online as you play."
			return "Saved online %s ago." % UiText.time(maxf(1.0, Time.get_ticks_msec() / 1000.0 - _kept))
	return ""
func rename() -> void: _say({ t = "name", name = name_() })
func send_link(just_look: bool) -> void:
	if OS.has_feature("web") and bool(JavaScriptBridge.eval("!!(navigator.share&&window.cwShare)", true)):
		var words := ("Look round my park %s in Coaster World" if just_look else "Come and build %s with me in Coaster World. It carries on exactly where I left it") % g.co.title
		JavaScriptBridge.eval("window.cwShare(%s,%s)" % [JSON.stringify(words), JSON.stringify(link(just_look))], true)
	else: copy_link(just_look)
func copy_link(just_look: bool) -> void:
	if OS.has_feature("web"): # the page shows the link itself where a browser does not let it copy
		if not bool(JavaScriptBridge.eval("!!window.cwCopy(%s)" % JSON.stringify(link(just_look)), true)): return
	else: DisplayServer.clipboard_set(link(just_look))
	g.hud.toast("The link is copied. Paste it in a message.", "i_link")

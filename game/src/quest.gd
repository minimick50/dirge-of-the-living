class_name Quest extends RefCounted
## The road to Dawnhold, one step at a time.

const STEPS := [
	{"id": "yard", "t": "What the Grave Gave Back", "x": "Kill the lantern-men in the yard, then raise one of them", "camps": ["yard"], "raise": 1, "at": "yard", "xp": 40},
	{"id": "dunmere", "t": "Wake Dunmere", "x": "Follow the lanterns to Dunmere, and kill everybody defending it", "camps": ["dun1", "dun2", "dun3"], "at": "dunmere", "xp": 100},
	{"id": "hale", "t": "The Watch-Captain", "x": "Kill Captain Hale at Dunmere Keep", "boss": "hale", "at": "keep", "xp": 150},
	{"id": "w1", "t": "The First Ward", "x": "Break the Ward of Dawn at Harrowfield Pass", "ward": "w1", "at": "w1", "xp": 60},
	{"id": "mills", "t": "Reap What They Sowed", "x": "Burn the three mills of Harrowfield", "acts": ["mill0", "mill1", "mill2"], "xp": 300},
	{"id": "harrow", "t": "A Village of Kind People", "x": "Kill everyone defending Harrow", "camps": ["har1", "har2", "har3"], "at": "harrow", "xp": 300},
	{"id": "elowen", "t": "The Saint", "x": "Silence Saint Elowen at the Chapel of the Dawn", "boss": "elowen", "at": "chapel", "xp": 400},
	{"id": "w2", "t": "The Second Ward", "x": "Break the Ward of Dawn at Blackpine Pass", "ward": "w2", "at": "w2", "xp": 150},
	{"id": "hunters", "t": "The Hunt", "x": "Destroy the hunters' camps in Blackpine", "camps": ["trapper", "kennels", "outpost"], "xp": 900},
	{"id": "bram", "t": "One Door", "x": "Hunt the Huntsmaster at Thornes' Lodge", "boss": "bram", "at": "lodge", "xp": 1000},
	{"id": "w3", "t": "The Third Ward", "x": "Break the Ward of Dawn at Frostspire Pass", "ward": "w3", "at": "w3", "xp": 400},
	{"id": "lenses", "t": "Three Lenses, One Mountain", "x": "Shatter the lenses that feed the Last Light", "acts": ["lens0", "lens1", "lens2"], "xp": 1500},
	{"id": "ysolde", "t": "The Last Lesson", "x": "Kill Archmagister Ysolde at the Observatory", "boss": "ysolde", "at": "observatory", "xp": 1700},
	{"id": "w4", "t": "The Last Ward", "x": "Break the Ward of Dawn on the Dawnhold Road", "ward": "w4", "at": "w4", "xp": 700},
	{"id": "gate", "t": "The Siege of Dawnhold", "x": "Kill the gate guard, then break the Dawn Gate", "camps": ["gate1"], "acts": ["gate"], "at": "gate", "xp": 1800},
	{"id": "city", "t": "Street by Street", "x": "Fight down the avenue to the Plaza of the Pyre", "camps": ["street1", "street2", "plaza"], "at": "plaza", "xp": 2400},
	{"id": "cassian", "t": "The Last of the Dawnsworn", "x": "Face Cassian Lightbearer before the cathedral", "boss": "cassian", "at": "cassian", "xp": 3000},
	{"id": "choice", "t": "The First Light", "x": "Go to the cathedral doors", "acts": ["flame"], "at": "flame", "xp": 0},
	{"id": "done", "t": "The Long Night", "x": "The world is yours. Walk in it."}]
var main: Node
func _init(m: Node) -> void: main = m
func step() -> Dictionary: return STEPS[clampi(Game.step, 0, STEPS.size() - 1)]
func left(s: Dictionary) -> Array:
	var o := []
	for c in s.get("camps", []): if not Game.has("camp_" + c): o.append(c)
	if o.is_empty() or s.id != "gate": for a in s.get("acts", []): if not Game.has(a): o.append(a)
	return o
func complete() -> bool:
	var s := step(); if s.id == "done": return false
	if not left(s).is_empty(): return false
	if s.has("raise") and Game.raised < s["raise"]: return false
	if s.has("boss") and not Game.has("boss_" + s.boss): return false
	if s.has("ward") and not Game.has(s.ward): return false
	return true
func spots() -> Array:
	var s := step(); var o := []
	for l in left(s): o.append(main.where(l))
	if o.is_empty() and s.has("at"): o.append(main.where(s.at))
	return o
func current() -> Dictionary:
	var s := step(); var t: String = s.x; var n := left(s); var tot: int = s.get("camps", []).size() + s.get("acts", []).size()
	if tot > 1 and s.id != "gate": t += "   %d / %d" % [tot - n.size(), tot]
	if s.id == "gate" and not n.is_empty(): t = "Kill the gate guard" if n[0] == "gate1" else "Break the Dawn Gate"
	if s.has("ward"): var w: Dictionary = main.ward(s.ward); if Game.level < w.level: t = "Reach level %d to break the ward  (you are %d)" % [w.level, Game.level]
	var d := ""; var b := 1e9
	for p in spots(): b = minf(b, Vector2(p.x - Game.player.global_position.x, p.z - Game.player.global_position.z).length())
	if b < 1e8 and b > 12: d = "%d paces" % int(b)
	return {"title": s.t, "text": t, "dist": d}

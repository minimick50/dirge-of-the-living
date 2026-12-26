extends Node
## The battlefield: every combatant, corpse and projectile.

signal died(u: Node, by: Node)
signal raised(u: Node)
var units: Array = []       # living humans and walking dead, not the player
var corpses: Array = []
var root: Node3D
var form := "wings"        # wings, van, ring
var ring := Vector3.INF    # one in the ring, one across from them: the dead stand round it and watch
const RANKS := ["everyone", "the front rank", "the back rank", "the runners"]
var orders := [ROUSE.duplicate(), ROUSE.duplicate(), ROUSE.duplicate()]  # what each rank has been told: follow, attack or hold, and where, and whom
const ROUSE := {"o": "follow", "at": Vector3.ZERO, "u": null}
var who := 0                # which rank hears the next order. 0 is all of them
var paused := false
var frenzy := 0.0
var black := 0.0             # how much longer the sun is going to be out
var gloom := 0.0
var beat := 0                # frames since the field was set up
var crowd: Array = []       # the units as they stood when this frame began
var spots := PackedVector2Array()  # and where
var lost: Array = []        # [entry, when] of servants destroyed, so they can climb back out if you fall too

func drop(u: Node) -> void:
	## forget a unit before it is freed. rebuilt rather than erased so running loops keep their own copy
	units = units.filter(func(x): return is_instance_valid(x) and x != u); corpses = corpses.filter(func(x): return is_instance_valid(x) and x != u)
	for g in orders: if g.u == u: g.u = null
	if Game.player and is_instance_valid(Game.player):
		if Game.player.aim_unit == u: Game.player.aim_unit = null
		if Game.player.near_corpse == u: Game.player.near_corpse = null
func tell(o: String, at := Vector3.ZERO, u: Node = null) -> void:
	for g in 3: if who == 0 or who == g + 1: orders[g] = {"o": o, "at": at, "u": u}
func rally() -> void: who = 0; tell("follow")
func split() -> bool: return orders[0].o != orders[1].o or orders[1].o != orders[2].o
static func rank_of(d: Dictionary) -> int: return 2 if d.get("rng", 0.0) >= 12.0 else (3 if d.has("mount") or d.get("spd", 0.0) >= 5.6 else 1)
func ranks() -> Array:
	var n := [0, 0, 0, 0]
	for u in allies(): n[0] += 1; n[u.squad] += 1
	return n
func setup(r: Node3D) -> void: lost.clear(); root = r; units.clear(); corpses.clear(); rally(); ring = Vector3.INF; frenzy = 0; black = 0; paused = false
func _process(dt: float) -> void:
	dt = minf(dt, .05)
	if paused or root == null or not is_instance_valid(root): return
	frenzy = maxf(0, frenzy - dt)
	if black > 0: _black(dt)
	beat += 1; units = units.filter(func(u): return is_instance_valid(u) and not u.gone and not u.dead); crowd = units.duplicate(); spots.resize(crowd.size())
	for i in crowd.size(): var q: Vector3 = crowd[i].global_position; spots[i] = Vector2(q.x, q.z)
	var at: Vector3 = Game.player.global_position if Game.player else Vector3.ZERO; var here := Vector2(at.x, at.z)
	for i in crowd.size():
		if not is_instance_valid(crowd[i]) or crowd[i].gone: continue
		var u: Unit = crowd[i]; var far := spots[i].distance_squared_to(here); var every := 1 if far < 2000.0 or u.awake or u.busy > 0 else (2 if far < 6400.0 else 4); u.owed += dt
		if (beat + i) % every == 0: u.tick(u.owed); u.owed = 0.0
	if corpses.size() > 46: for c in corpses: if not c.claimed: c.vanish(); break
	corpses = corpses.filter(func(c): return is_instance_valid(c) and not c.gone)

func _black(dt: float) -> void:
	black -= dt; gloom -= dt; if gloom > 0: return
	gloom = 1.1; for u in within(Game.player.global_position, Data.UNDEAD, 40.0): if u is Unit: u.ail(1)
func spawn(kind: String, pos: Vector3, team: int, lv: int, person := {}) -> Unit:
	if team == Data.HUMAN and Game.ng() > 0: lv = maxi(lv, Game.level - 3 + int(lv * .2) + 2 * (Game.ng() - 1))
	if World.I.under >= 0 and pos.x > 2000.0: pos = Game.main.deep.near(pos)
	var u: Unit = (Boss.new() if Data.UNITS[kind].get("boss", false) else (Hart.new() if kind == "hart" else (Idol.new() if kind == "idol" else Unit.new()))); root.add_child(u); u.setup(kind, team, lv, person); u.global_position = World.I.ground(pos); u.home = u.global_position; units.append(u)
	if team == Data.HUMAN and Game.main and Game.main.lake: u.faint = Game.main.lake.dim(pos); if u.faint < 1.0: u.refresh(); u.hp = u.mhp
	if team == Data.HUMAN and not Data.UNITS[kind].get("boss", false): u.puppet.param("livery", Data.LIVERY[World.I.region_at(pos.x, pos.z)]); if u.horse: u.horse.param("livery", Data.LIVERY[World.I.region_at(pos.x, pos.z)])
	return u

func foes_of(team: int) -> Array:
	var o := units.filter(func(u): return u.team != team and not u.dead)
	if team == Data.HUMAN and Game.player and not Game.player.dead and not Game.player.away: o.append(Game.player)
	return o
func allies() -> Array: return units.filter(func(u): return u.team == Data.UNDEAD and not u.dead)
func nearest(pos: Vector3, team: int, r: float, skip: Node = null) -> Node:
	var b: Node = null; var bd := r * r
	for u in units:
		if u.team == team or u.dead or u == skip or u.charm > 0 and team == Data.UNDEAD: continue
		var d: float = pos.distance_squared_to(u.global_position)
		if d < bd: bd = d; b = u
	if team == Data.HUMAN and Game.player and not Game.player.dead and not Game.player.away and not Game.main.brew.hidden():
		var d: float = pos.distance_squared_to(Game.player.global_position) * 1.25
		if d < bd: b = Game.player
	return b
func within(pos: Vector3, team: int, r: float) -> Array:
	var o := []
	for u in foes_of(team):
		var q: Vector3 = u.global_position; var R: float = r + u.radius
		if Vector2(q.x - pos.x, q.z - pos.z).length_squared() < R * R: o.append(u)
	return o
func harm(pos: Vector3, team: int, r: float, dmg: float, by: Node, o := {}) -> int:
	var n := 0
	for u in within(pos, team, r): u.take(dmg, by, o); n += 1
	return n
func corpse_near(pos: Vector3, r: float) -> Unit:
	var b: Unit = null; var bd := r * r
	for c in corpses:
		if not is_instance_valid(c) or c.gone or c.claimed: continue
		var d: float = Vector2(c.global_position.x - pos.x, c.global_position.z - pos.z).length_squared()
		if d < bd: bd = d; b = c
	return b
func corpses_in(pos: Vector3, r: float) -> Array: return corpses.filter(func(c): return is_instance_valid(c) and not c.gone and not c.claimed and Vector2(c.global_position.x - pos.x, c.global_position.z - pos.z).length() < r)

func on_death(u: Unit, by: Node) -> void:
	if u.team == Data.HUMAN:
		if not u.temp: corpses.append(u)
		if Game.player: Game.player.on_kill(u, by)
		if by is Unit and is_instance_valid(by) and not by.gone and by.team == Data.UNDEAD and by.entry.has("kills"):
			by.credit(); if by.has_call("shepherd") and randf() < .34: var s := spawn("shade", u.global_position + Vector3(.8, 0, .4), Data.UNDEAD, Game.level); s.life = 16.0; s.appear(); Fx.rise(s.global_position)
		alert(u.global_position, 14.0)
	died.emit(u, by)
func alert(p: Vector3, r: float) -> void:
	for u in units: if u.team == Data.HUMAN and not u.dead and not u.def.get("civ", false) and u.global_position.distance_to(p) < r: u.awake = true

func raise_cost(kind: String) -> float: return (7.0 + 6.0 * int(Data.UNITS[kind].cost)) * (1.0 - 0.12 * Game.rank("mass")) * (.8 if Game.path("soul") > 0 else 1.0) * (1.0 - Game.boon("cheap")) * (.67 if Game.kin(kind) >= 1 else 1.0)
func raise(c: Unit, free := false) -> Unit:
	## turn a corpse into one of yours. the body you see is the body you killed
	var into: String = c.def.get("raise", ""); if into == "": return null
	if into == "zombie" and Game.has("sh_weir") and World.I.under < 0 and Vector2(c.global_position.x, c.global_position.z).length() < 310.0: into = "drowned"
	c.claimed = true; var lt: bool = Data.UNITS[into].get("lt", false); var e := {}
	if lt: e = {"kind": into, "src": c.kind, "name": Data.UNITS[into].n, "epi": "", "lv": 0, "kills": 0, "id": into}
	else:
		e = {"kind": into, "src": c.kind if c.kind != "civ" else ("woman" if c.def.m in Data.WOMEN else "peasant2"), "body": c.def.m, "vary": c.person.get("vary", 0.0), "name": c.person.name, "epi": c.person.epi, "lv": 0, "kills": maxi(Data.TIER_AT[0] if Game.path("grave") == 2 or Game.kin(into) >= 3 or Game.face("crown") and randf() < .34 else 0, int(c.person.get("kills", 0))), "id": Game.next_id}; Game.next_id += 1; Game.roster.append(e)
		if c.champ != "": e["champ"] = c.champ
		if c.person.has("vid"): Game.main.village.risen(c.person.vid, e)
	var p := c.global_position; var u := Unit.new(); root.add_child(u); u.setup(into, Data.UNDEAD, Game.level, {}, e, c); u.global_position = p; u.rotation.y = c.rotation.y; u.home = p; units.append(u); u.arise(c); corpses.erase(c)
	if Game.face("saint"): for a in allies(): if a.global_position.distance_squared_to(p) < 100.0: a.heal(a.mhp * .08)
	Fx.rise(p); Sfx.at("raise", p, -4); Game.raised += 1; raised.emit(u); Game.changed.emit(); return u
func conscript(e: Dictionary, pos: Vector3) -> Unit:
	## bring a roster member back into the world at a position
	if World.I.under >= 0 and pos.x > 2000.0: pos = Game.main.deep.near(pos)
	else: pos = World.I.dry(pos, Game.player.global_position)
	var u := Unit.new(); root.add_child(u); u.setup(e.kind, Data.UNDEAD, Game.level, {}, e); u.global_position = World.I.ground(pos); u.home = u.global_position; units.append(u); u.appear(); return u
func muster(at: Vector3) -> void:
	for u in allies(): u.remove()
	units = units.filter(func(u): return is_instance_valid(u) and not u.gone); var i := 0
	for e in Game.roster: conscript(e, at + spot(i, 0.0)); i += 1
	for l in Game.lt_on: conscript({"kind": l, "src": l.trim_prefix("d_"), "name": Data.UNITS[l].n, "epi": "", "lv": 0, "kills": 0, "id": l}, at + spot(i, 0.0)); i += 1
func reclaim(since: float) -> int:
	## when the necromancer falls, everyone who fell in the same fight rises with them
	var n := 0
	for l in lost:
		if l[1] >= since and not Game.roster.has(l[0]) and Game.used() + int(Data.UNITS[l[0].kind].cost) <= Game.command(): Game.roster.append(l[0]); n += 1
	lost.clear(); return n
func spot(i: int, yaw: float) -> Vector3:
	var row := 0; var n := i; var w := 4; var wob := Vector3(sin(i * 7.3) * .35, 0, cos(i * 5.1) * .4)
	if form == "ring":  # shoulder to shoulder, all the way round
		w = 9
		while n >= w: n -= w; row += 1; w += 5
		var a := n * TAU / w + row * .3; var r := 3.6 + row * 1.7; return (Vector3(sin(a) * r, 0, cos(a) * r) + wob * .5).rotated(Vector3.UP, yaw)
	while n >= w: n -= w; row += 1; w = mini(w + 2, 10)
	var side := 1.0 if n % 2 == 0 else -1.0; var k := n / 2
	if form == "van":  # ahead of you, with a gap to see and shoot through
		return (Vector3(side * (1.6 + k * 1.5), 0, 6.5 - row * 1.7 - k * .3) + wob).rotated(Vector3.UP, yaw)
	return (Vector3(side * (2.1 + k * 1.55 + row * .12), 0, -.5 - row * 1.75 - k * .35) + wob).rotated(Vector3.UP, yaw)  # two loose wings, with a clear lane down the middle for the eye
func dismiss(e: Dictionary) -> void:
	for u in units: if u.entry == e: u.crumble()
	Game.roster.erase(e); Game.changed.emit()

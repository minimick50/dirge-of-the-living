class_name Wyrm extends Node
## Old Marigold, who kept the pass. The living loved her, and buried her in six pieces so that everybody could have some

const PARTS := [["wy_claws", Vector3(0, 0, -.58)], ["wy_tail", Vector3(0, .1, -5.69)], ["wy_wingl", Vector3(5.8, .1, -.68)], ["wy_wingr", Vector3(-5.79, .1, -.68)], ["wy_skull", Vector3(0, .05, 5.46)], ["wy_ribs", Vector3(0, -.15, 1.66)]]
const BED := Vector2(-92, 481)
const BED_YAW := 1.4
const TOP := 185.0

var main: Node; var on := false; var P: Puppet; var bar: KitBar; var pos := Vector3.ZERO; var vel := Vector3.ZERO; var yaw := 0.0; var pitch := 0.0; var roll := 0.0; var speed := 0.0; var hp := 1.0; var fuel := 1.0; var burning := false; var tick := 0.0; var jet: GPUParticles3D; var glow: OmniLight3D; var catch_: Unit; var snatch := 0.0; var beat := 0.0; var state := "bed"; var t := 0.0
var rest := 0.0; var held := 0.0; var safe := Vector3.ZERO; var at := Vector3.INF; var seen: Unit; var dodge := 0.0; var tired := 0.0; var fright := 0.0; var busy := false; var far := 0.0; var up_ := 0.0; var bed: Array = []

func raised() -> bool: return int(Game.flags.get("wyrm", 0)) > 0
func kept() -> bool: return int(Game.flags.get("wyrm", 0)) == 2
func bed_at() -> Vector3: return main.world.at(BED.x, BED.y)
func lawn() -> Array: return [Vector4(BED.x, BED.y, 12.5, 12.5)] if Crypt.count() > 0 or raised() else []
func fwd3() -> Vector3: return Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
func hue() -> Color: return Color(1.0, .62, .2) if kept() else Color(.25, 1.0, .55)

# ------------------------------------------------------------------ where they are putting her
func place() -> void:
	off(true); bed = []; state = "bed"; P = null; busy = false; var W: World = main.world; var o := bed_at(); main.places["wyrm"] = o; var b := Basis(Vector3.UP, BED_YAW); W.remove("wybed"); W.open.erase("wybed")
	for i in 22: var a := i * TAU / 22; var q := o + b * Vector3(sin(a) * 13.0, 0, cos(a) * 11.5); var m := Mats.prop("rock0"); m.add_to_group("state"); main.add_child(m); m.global_position = W.ground(q); m.rotation.y = i * 1.7; m.scale = Vector3.ONE * (.6 + .2 * (i % 3)); m.visibility_range_end = 150.0
	if Crypt.count() == 0 and not raised(): return
	for i in mini(3 + Crypt.count() * 2, 14) if not raised() or kept() else 0: var a := i * 2.4; var m := Mats.prop("wy_flowers"); m.add_to_group("state"); main.add_child(m); m.global_position = W.ground(o + b * Vector3(sin(a) * 12.2, 0, cos(a) * 10.8)); m.rotation.y = a; m.visibility_range_end = 90.0
	if raised(): _settle_down(); return
	for i in 6: if Crypt.has_(i): _lay(i, o, b)
	main.thing(o + b * Vector3(0, 0, 8.6), 6.5, func(): return "Raise Old Marigold" if Crypt.count() == 6 else "Old Marigold   (%d of 6)" % Crypt.count(), func(): if Crypt.count() == 6: wake() else: Game.toast.emit("She is not all here yet", ""), func(): return not raised(), Color(1.0, .62, .15))
func _lay(i: int, o: Vector3, b: Basis) -> void:
	var m := Mats.prop(PARTS[i][0]); m.add_to_group("state"); main.add_child(m); var q: Vector3 = o + b * PARTS[i][1]; m.global_transform = Transform3D(b, Vector3(q.x, maxf(main.world.h(q.x, q.z), o.y - .5) + PARTS[i][1].y, q.z)); bed.append(m); if PARTS[i][0] in ["wy_ribs", "wy_skull"]: main.world.add_circle(q.x, q.z, 1.3, q.y + 1.6, "wybed")
func brought() -> void:
	## another piece of her, home
	var n := Crypt.count(); main.build_state()
	if n == 6: Game.toast.emit("That is all of her.  She is laid out by the graveyard", "quest"); main.hud.hint("Every piece of Old Marigold is home. She is laid out on the grass near the Paupers' Field, inside a ring of stones. It is marked in orange.", 12)
	elif n == 1: main.hud.hint("They have laid it out on the grass near the Paupers' Field, inside a ring of stones. There are five more, one to a land. The doors have a dragon over them.", 12)
	var id: String = {1: "wyb1", 3: "wyb3", 5: "wyb5"}.get(n, ""); if id != "" and (id != "wyb3" or Game.has("br_met")): await get_tree().create_timer(2.0, false).timeout; main.director.voice(id)
func markers() -> Array:
	if on or main.deep.on: return []
	return [{"pos": bed_at(), "col": Color(1.0, .62, .15), "s": 7.0}] if Crypt.count() == 6 and not raised() else []
func _settle_down() -> void:
	## asleep, or as near as makes no difference
	P = _her(); var o := bed_at(); pos = o; yaw = BED_YAW; P.global_transform = Transform3D(Basis(Vector3.UP, yaw), o); P.play("idle", .8, 0); state = "bed"; main.world.remove("wybed"); main.world.open.erase("wybed"); main.world.add_circle(o.x, o.z, 2.2, o.y + 4, "wybed")
	main.thing(o + Basis(Vector3.UP, BED_YAW) * Vector3(0, 0, 4.0), 7.5, "Get on", func(): mount(), func(): return raised() and not on and state == "bed" and tired <= 0, Color(1.0, .62, .15))
func _her() -> Puppet:
	var a := Puppet.new(); a.add_to_group("state"); main.add_child(a); a.setup("wyrm"); dress(a); return a
func dress(a: Puppet) -> void: a.param("soul", Color(1.0, .66, .25) if kept() else Fx.SOUL); a.param("rim", Color(1.0, .6, .2, .2) if kept() else Fx.rim(.2))

# ------------------------------------------------------------------ and up she gets
func wake() -> void:
	if busy or raised(): return
	busy = true; var d: Director = main.director; var o := bed_at(); var b := Basis(Vector3.UP, BED_YAW); var f := b * Vector3.BACK; var W: World = main.world; await d.gfade(1, .6); d.open(); Sfx.play_music("dread", 1.0); var y := d.me(o + f * 12.5, o); var tb := d.actor("tobias", d.rel(o, f, 3.4, 0, 13.4), o, "idle", "shovel", "lantern", 1.0)
	d.shot(d.rel(o, f, 5, 9.0, 20), d.up(o, .5), d.rel(o, f, 3, 12.0, 17), d.up(o, .2), 8, 52); d.gfade(0, 1.2); await d.wait(1.6); await d.say("wr1", .8)
	d.shot(d.rel(o, f, 1.4, 1.5, 15.2), d.up(o + f * 12.5, 1.6), d.rel(o, f, 1.0, 1.55, 14.8), d.up(o + f * 12.5, 1.65), 5, 40); y.play("raise", .55); await d.wait(1.5); Sfx.ui("quake", 5); Fx.shake(1.0); Fx.sigil(o, 14, 1.6, 6.0); Fx.pillar(o, Fx.SOUL, 40, 5, 4)
	var a := d.actor("wyrm", o, o + f * 9, "idle"); a.global_transform = Transform3D(b, o); a.param("soul", Color(1.0, .66, .25)); a.param("rim", Color(1.0, .6, .2, .25)); a.fade("dissolve", 1.0, 0.0, 1.8); a.play("rise", 1.0, 0, true); for m in bed: if is_instance_valid(m): m.visible = false
	d.shot(d.rel(o, f, 7.5, 1.2, 11), d.up(o + f * 2, 1.2), d.rel(o, f, 9.5, 1.6, 13.5), d.up(o + f * 3, 4.2), 5.6, 50); for i in 10: Fx.dust(o + Vector3(randf_range(-9, 9), 0, randf_range(-6, 6)), 3, 16)
	await d.wait(3.4); Sfx.play_music("wyrm", 1.0); await d.wait(2.0); a.play("roar", 1.0, .3, true); Sfx.ui("wyrm", 5); Fx.shake(1.0); d.shot(d.rel(o, f, -3.0, 1.4, 14.5), d.up(o + f * 4, 5.0), d.rel(o, f, -3.6, 1.3, 16.5), d.up(o + f * 4, 5.6), 4, 56); await d.wait(3.2); a.play("idle", .8, .5)
	var v: Vector3 = d.stage(main.where("dunmere"), 5.0); var g := (o - v).normalized(); g.y = 0; g = g.normalized(); if not d.skipping: await d.gfade(1, .4)
	var k := d.actor("boy", v, v + g * 9, "wave"); var n := d.actor("granny", d.rel(v, g, -1.1, 0, -1.4), v + g * 9, "idle"); d.shot(d.rel(v, g, .8, 1.0, 2.6), d.up(v, .95), d.rel(v, g, .5, 1.05, 2.2), d.up(v, 1.0), 6, 36); d.gfade(0, .5); await d.say("wr2", .5); n.play("talk1", .8, .3); d.shot(d.rel(v, g, -.4, 1.5, 1.3), d.up(d.rel(v, g, -1.1, 0, -1.4), 1.42), d.rel(v, g, -.5, 1.48, 1.0), d.up(d.rel(v, g, -1.1, 0, -1.4), 1.42), 6, 32); await d.say("wr3", 1.2)
	k.visible = false; n.visible = false; var hd := a.bone_pos("Head"); d.shot(d.rel(o, f, 1.8, 2.0, 15.0), hd, d.rel(o, f, 1.4, 1.9, 14.2), hd, 8, 40); await d.say("wr4", .8); d.shot(d.rel(o, f, -.9, 1.62, 10.0), d.up(o + f * 12.5, 1.66), d.rel(o, f, -.7, 1.64, 10.4), d.up(o + f * 12.5, 1.68), 6, 32); await d.say("wr5", .6)
	main.hud.cinema(false); get_tree().paused = true; var c: int = await main.menu.choose("She wants to know if the pass is open", ["\"There is no pass. There is only me.\"   (she is yours, and her fire kills)", "\"It is shut. Would you like to see?\"   (she is still herself. Her fire stops them fighting, mends your dead, and she flies faster)"]); get_tree().paused = false; main.hud.cinema(true); Game.put("wyrm", c + 1)
	d.shot(d.rel(o, f, .8, 1.66, 10.3), d.up(o + f * 12.5, 1.68), d.rel(o, f, .5, 1.68, 10.8), d.up(o + f * 12.5, 1.7), 5, 28); await d.say("wr6a" if c == 0 else "wr6b", .5); d.shot(d.rel(o, f, 2.2, 2.2, 14.6), hd, d.rel(o, f, 1.8, 2.4, 13.6), hd, 7, 34)
	if c == 0: Sfx.ui("ward_break", -4); Fx.shake(.4); a.param("soul", Fx.SOUL); a.param("rim", Fx.rim(.25))
	else: Sfx.ui("heal", 0); a.param("rim", Color(1.0, .6, .2, .5))
	await d.say("wr7a" if c == 0 else "wr7b", 1.0); await d.close(); Game.gain(int(Data.need(Game.level) * .8)); Game.points += 2; Game.toast.emit("+2 skill points", "soul"); Game.toast.emit("Old Marigold is up", "quest"); main.build_state(); busy = false
	main.hud.hint("Hold H, anywhere under the sky, and she will come for you. A tap of H still calls the horse.\nLook where you want to go. W faster, S slower, Space up, Shift to dive. Left mouse button breathes, right one picks somebody up. H puts her down.", 18); Game.changed.emit(); Game.save_game()

# ------------------------------------------------------------------ on, and off
func refused() -> String:
	if not raised(): return "Nobody comes"
	if main.deep.on: return "She will not fit"
	if main.village.on >= 0: return "They would notice"
	if main.dying or main.director.on or main.player.dead or main.boss_live != "" or main.player.at_game or main.streets.on or main.battle.st != Battle.NONE or not main.raid.on.is_empty() or not main.necro.siege.is_empty(): return "Not now"
	if tired > 0: return "She is lying down. Give her %d more seconds" % int(ceil(tired))
	return ""
func call_() -> void:
	## she comes in low from behind you, and you are not standing there any more
	var no := refused(); if no != "": Game.toast.emit(no, "warn"); Sfx.ui("deny", -10); return
	if on or busy: return
	if main.borrow.on(): main.borrow.back(true)
	busy = true; var p: Player = main.player; p.dismount(); p.act("command", 1.0); Sfx.at("wyrm", p.global_position, 2); await get_tree().create_timer(.7, false).timeout
	if refused() != "" or not is_instance_valid(p): busy = false; return
	if P == null or not is_instance_valid(P): P = _her()
	state = "coming"; var f := Vector3(-sin(p.yaw), 0, -cos(p.yaw)); var a := p.global_position - f * 46.0 + Vector3(0, 26, 0); a.y = maxf(a.y, main.world.h(a.x, a.z) + 14.0); var e := 0.0; P.play("glide", 1.4, .1); var b := a
	while e < 1.0 and is_instance_valid(P) and not p.dead:
		e += get_process_delta_time() / 1.25; var to := p.global_position + Vector3(0, 3.4, 0); var k := minf(e, 1.0); b = a.lerp(to, k); b.y = maxf(a.y + (to.y - a.y) * (1.0 - pow(1.0 - k, 2.2)), main.world.h(b.x, b.z) + 3.2); var w := atan2(f.x, f.z); P.global_transform = _pose(b, w, -.3 * (1.0 - k), 0.0); await get_tree().process_frame
	busy = false; if not is_instance_valid(P) or p.dead or refused() != "": return
	yaw = atan2(f.x, f.z); _aboard(b, 24.0); up_ = 9.0; Fx.dust(p.global_position, 3.0, 30); Fx.shake(.5)
func mount() -> void:
	var no := refused(); if no != "": Game.toast.emit(no, "warn"); return
	if on or busy: return
	main.player.dismount(); main.player.yaw = yaw + PI; _aboard(pos + Vector3(0, 3.0, 0), 6.0); up_ = 14.0; Sfx.at("flap", pos, 3)
func _aboard(o: Vector3, sp: float) -> void:
	var p: Player = main.player; on = true; state = "air"; pos = o; safe = main.world.ground(p.global_position); speed = sp; pitch = 0.0; roll = 0.0; vel = fwd3() * sp; hp = 1.0 if hp <= .05 else hp; p.away = true; p.vel_now = Vector3.ZERO; p.speed_now = 0; p.drain_stop(); p.puppet.top_level = true; p.tree.active = false; p.puppet.current = ""; p.puppet.play("ride", .6, .1); burning = false; catch_ = null; snatch = 0.0; dodge = 0.0; main.fight_hold = 0.0; main.world.remove("wybed"); p.pitch = clampf(p.pitch, -.5, .3)
	if jet == null or not is_instance_valid(jet): _fire()
	if bar == null or not is_instance_valid(bar): bar = KitBar.new(); main.hud.play.add_child(UI.anchor(bar, .5, 1, .5, 1, -310, -208, 310, -62))
	bar.show_("Old Marigold", "who kept the pass" if not kept() else "who is only looking", [["LMB", "Breathe"], ["RMB", "Pick up" if not kept() else "Bow her head"], ["Space", "Up"], ["Shift", "Dive"]], "H   put her down")
	if not Game.has("wf1"): Game.put("wf1"); get_tree().create_timer(2.6, false).timeout.connect(func(): if on: main.director.voice("wf1"))
func _fire() -> void:
	var c := hue(); jet = Fx.emitter({"n": 170, "loop": true, "pic": "flame", "col": Color(c.r, c.g, c.b, .75), "col2": Color(c.r * .5, c.g * .3, c.b * .3, 0), "speed": 46.0, "size": 3.0, "grav": 3.0, "life": .85, "spread": 5.0, "dir": Vector3(0, 0, 1), "damp": 6.0, "grow": true, "turb": .8}); (jet.process_material as ParticleProcessMaterial).inherit_velocity_ratio = 1.0; jet.add_to_group("state"); main.add_child(jet); jet.emitting = false; glow = OmniLight3D.new(); glow.light_color = c; glow.omni_range = 26.0; glow.light_energy = 0.0; glow.add_to_group("state"); main.add_child(glow)
func off(hard := false) -> void:
	## however it is that you come to be standing on the ground
	if not on: return
	on = false; var p: Player = main.player; if is_instance_valid(catch_): _drop()
	burning = false; if is_instance_valid(jet): jet.emitting = false
	if is_instance_valid(glow): glow.light_energy = 0.0
	if bar: bar.hide_()
	p.away = false; var g: Vector3 = main.world.ground(pos); if hard and (main.world.h(g.x, g.z) < -.4 or main.world.grad(g.x, g.z).length() > 1.0): g = safe
	var s: Vector2 = main.world.settle(Vector2(g.x + cos(yaw) * 5.6 + sin(yaw) * 2.0, g.z - sin(yaw) * 5.6 + cos(yaw) * 2.0), .6); p.global_position = main.world.at(s.x, s.y); p.puppet.top_level = false; p.facing = yaw; p.puppet.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO); p.puppet.current = ""; p.tree.active = not p.dead; p.vel_now = Vector3.ZERO; p.invuln = maxf(p.invuln, 1.5); Field.muster(p.global_position)
func _pose(o: Vector3, y: float, x: float, z: float) -> Transform3D: var b := Basis.from_euler(Vector3(-x, y, z)); return Transform3D(b, o - b * Vector3(0, 2.9, .4))

# ------------------------------------------------------------------ in the air
func fly(dt: float) -> void:
	var p: Player = main.player; if not is_instance_valid(P): off(true); return
	t += dt; snatch -= dt; dodge -= dt; var W: World = main.world; var v := Input.get_vector("left", "right", "up", "down") if p.control else Vector2.ZERO; if p.bot.has("dir"): v = p.bot.dir
	if state == "landing": _come_down(dt); return
	var want := p.yaw + PI; var dy := wrapf(want - yaw, -PI, PI); var turn := clampf(dy * 2.6, -1.0, 1.0) * lerpf(2.1, 1.15, clampf(speed / 40.0, 0, 1)); yaw = wrapf(yaw + turn * dt, -PI, PI); yaw -= v.x * dt * .9
	var wp := clampf(p.pitch + .12, -.95, .6); pitch = lerpf(pitch, wp * clampf(speed / 14.0, .15, 1.0), 1.0 - exp(-dt * 2.6)); roll = lerpf(roll, clampf(turn * .72 + v.x * -.5, -.95, .95) * clampf(speed / 16.0, 0, 1), 1.0 - exp(-dt * 3.4))
	var k := 1.18 if kept() else 1.0; var go := 19.0; if v.y < -.2: go = 31.0 * k
	elif v.y > .2: go = 5.0
	if p.key("sprint"): go = 46.0 * k
	go += clampf(-pitch, -.4, .9) * 16.0; speed = lerpf(speed, go, 1.0 - exp(-dt * (1.1 if go > speed else 1.7))); up_ = lerpf(up_, 13.0 if p.key("dodge") else 0.0, 1.0 - exp(-dt * 3.0))
	var f := fwd3(); vel = f * speed + Vector3(0, up_, 0); var was := pos; pos += vel * dt; _keep_clear(W, f, dt); vel = (pos - was) / maxf(dt, .001); far += vel.length() * dt
	P.global_transform = _pose(pos, yaw, pitch, -roll); var hov := speed < 10.5; var c := "hover" if hov else ("dive" if pitch < -.42 and speed > 30.0 else ("fly" if up_ > 2.5 or go > speed + 1.5 or pitch > .16 or fmod(t, 9.0) < 2.4 else "glide")); if burning and c != "dive": c += "_fire"
	P.play(c, 1.25 if up_ > 4.0 else 1.0, .35); beat -= dt; if (c.begins_with("fly") or hov) and beat <= 0: beat = P.anim.get_animation(P.current).length / P.anim.speed_scale; Sfx.at("flap", pos, 1, .9)
	var ch := P.skel.global_transform * P.skel.get_bone_global_pose(P.skel.find_bone("Chest")); p.puppet.global_transform = Transform3D(P.global_basis.orthonormalized(), ch.origin + P.global_basis * Vector3(0, -.42, .35)); p.puppet.play("ride", .6)
	p.global_position = pos; p.facing = yaw; p.speed_now = minf(speed, 6.0); p.near = {}; p.near_corpse = null; _look(p); _hands(p, dt)
	if on and hp < 1.0 and rest <= 0: hp = minf(1.0, hp + dt * .022)
	rest -= dt; fright -= dt; if fright <= 0: fright = .5; _below()
	bar.tell(hp, [fuel, 1.0 - snatch / 2.0, 1.0, 1.0]); if far > 1000.0: Game.flags["flown"] = int(Game.flags.get("flown", 0)) + 1; far -= 1000.0
	if hp <= 0.0: _spill()
func _keep_clear(W: World, f: Vector3, dt: float) -> void:
	## she knows where the ground is. She has been doing this for a very long time
	var lo := W.h(pos.x, pos.z) + 3.4; for q in [.3, .7, 1.2]: var a: Vector3 = pos + Vector3(f.x, 0, f.z) * speed * q; lo = maxf(lo, W.h(a.x, a.z) + 3.4 - q * 2.0)
	for q in [Vector3.ZERO, f * 5.0, f * 11.0]: if W.inside(pos.x + q.x, pos.y - 2.6, pos.z + q.z, 1.6) and pos.y < W.h(pos.x, pos.z) + 30.0: lo = maxf(lo, pos.y + 14.0 * dt + .02)
	if pos.y < lo: pos.y = minf(lo, pos.y + maxf(speed, 12.0) * 1.5 * dt) if pos.y > W.h(pos.x, pos.z) + 1.5 else W.h(pos.x, pos.z) + 2.0
	pos.y = minf(pos.y, TOP); var R := Vector2(pos.x, pos.z).length(); if R > 575.0: var c := -Vector3(pos.x, 0, pos.z) / R; pos += c * (R - 575.0) * minf(1.0, dt * 3.0); if R > 596.0 and fmod(t, 5.0) < dt: Game.toast.emit("There is nothing out there that wants you", "")
func eye(dt: float) -> void:
	## from behind, and a little above
	var p: Player = main.player; p.kick = p.kick.lerp(Vector2.ZERO, 1.0 - exp(-dt * 8.0)); var b := Basis.from_euler(Vector3(p.pitch + p.kick.x, p.yaw + p.kick.y, roll * .16)); var L := (15.0 + speed * .13) * clampf(p.dist / 5.0, .7, 1.7); var o := pos + Vector3(0, 4.7, 0) + b.z * L; o.y = maxf(o.y, main.world.h(o.x, o.z) + 1.0)
	var up := 0.0; while up < 14.0 and not main.world.clear(pos + Vector3(0, 2.0, 0), o + Vector3(0, up, 0), 2.5): up += 3.5  # over the top of whatever is in the way
	clear_ = lerpf(clear_, up, 1.0 - exp(-dt * 5.0)); o.y += clear_; Fx.shake_amt = maxf(0, Fx.shake_amt - dt * 2.0); var s := Fx.shake_amt * Fx.shake_amt * .5
	p.cam.global_transform = Transform3D(b, o + Vector3(sin(t * 41.0), cos(t * 37.0), 0) * s); p.cam.fov = lerpf(p.cam.fov, 66.0 + clampf(speed - 18.0, 0, 40) * .42, 1.0 - exp(-dt * 3.0))
func _look(p: Player) -> void:
	## what the cross is on, a long way down
	var o := p.cam.global_position; var f := -p.cam.global_basis.z; seen = null; var bd := .06; p.aim_unit = null
	for u in Field.units:
		if u.team == Data.UNDEAD or u.dead: continue
		var d: Vector3 = u.eye() - o; var L := d.length(); if L > 120.0: continue
		var a := acos(clampf(f.dot(d / L), -1, 1)); if a < maxf(bd * .5, 2.4 / L) and a < bd: bd = a; seen = u
	at = o + f * 90.0; for i in range(8, 60): var q := o + f * i * 1.8; if main.world.h(q.x, q.z) > q.y or main.world.inside(q.x, q.y, q.z): at = q; break
	if seen: at = seen.eye(); p.aim_unit = seen
	p.aim_point = at
func _mouth() -> Vector3: return P.bone_pos("Jaw") + P.global_basis * Vector3(0, -.05, 1.5)
func _hands(p: Player, dt: float) -> void:
	burning = p.control and p.key("attack") and fuel > (.0 if burning else .22) and state == "air"; fuel = clampf(fuel + (-.24 if burning else .17) * dt, 0.0, 1.0); if burning and fuel <= 0.0: burning = false
	jet.emitting = burning; glow.light_energy = lerpf(glow.light_energy, 9.0 if burning else 0.0, 1.0 - exp(-dt * 9.0))
	if burning:
		var m := _mouth(); var d := at - m; var L := minf(d.length(), 46.0); d = d.normalized(); jet.global_position = m; jet.look_at(m - d, Vector3.UP); var e := m + d * L; glow.global_position = m.lerp(e, .5); tick -= dt; if tick <= 0: tick = .13; _burn(m, d, L)
		if not Sfx.has_meta("wy") or float(Sfx.get_meta("wy")) < t: Sfx.set_meta("wy", t + 1.6); Sfx.at("breathe", m, 4)
	if p.tap("alt") and snatch <= 0:
		if is_instance_valid(catch_): _drop()
		else: _pick()
	if is_instance_valid(catch_): var g := P.bone_pos("LH3").lerp(P.bone_pos("RH3"), .5) - Vector3(0, 1.5, 0); catch_.global_position = g; catch_.rotation.y = yaw; catch_.puppet.play("cower", 1.6)
	if p.tap("ride") or p.tap("use"): _land()
func _burn(m: Vector3, d: Vector3, L: float) -> void:
	var e := m + d * L; var g: Vector3 = main.world.ground(e); var low := e.y - g.y < 6.0; var hit := 0; var pw := Data.hp("guard", maxi(Game.level, 14)) * .17 * (1.0 + .02 * Game.level)
	for u in Field.units.duplicate():
		if u.team == Data.UNDEAD:
			if kept() and low and u.flat(g) < 7.0: u.heal(u.mhp * .03)
			continue
		if u.dead or u.gone or u == catch_: continue
		var q: Vector3 = u.eye() - m; var a := q.dot(d); if a < 0 or a > L + 4.0 or (q - d * a).length() > 2.2 + a * .085 and (not low or u.flat(g) > 5.0): continue
		hit += 1
		if not kept():
			u.take(pw * (.35 if u.def.get("boss", false) else 1.0), main.player, {"nb": true, "dot": true}); if randf() < .3: Fx.burst(u.eye(), {"n": 6, "pic": "flame", "col": Color(hue(), .8), "speed": 2.0, "size": .5, "grav": 2.0, "life": .5})
		elif not u.def.get("boss", false): u.lull(5.0); u.awake = false; u.target = null; if randf() < .1 and Game.hud: Game.hud.shout(u, ["Oh.", "It's warm.", "It's her. It's really her.", "I had forgotten.", "She smells of toast."].pick_random())
	if low and randf() < .5: Fx.flame(g + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)), randf_range(.7, 1.3), Fx.where()); var w := Fx.where().get_child(-1); get_tree().create_timer(3.2, false).timeout.connect(func(): if is_instance_valid(w): w.queue_free())
	if low and not kept() and randf() < .12: Fx.dust(g, 2.0, 10)
	main.sky.burnt(m, d, L, .13); if hit > 0: main.fight_hold = 3.0; if not Game.has("wf2"): Game.put("wf2"); main.director.voice("wf2")
func _pick() -> void:
	if kept(): P.play("glide", 1.0); Game.toast.emit("She dips. She will not pick anybody up. She used to give rides", ""); snatch = 2.0; return
	var b: Unit = null; var bd := 11.0
	for u in Field.units: if u.team == Data.HUMAN and not u.dead and not u.def.get("boss", false) and u.tall < 1.4 and u.horse == null and not u.sport: var d: float = Vector3(u.global_position.x - pos.x, (u.global_position.y - pos.y) * .55, u.global_position.z - pos.z).length(); if d < bd: bd = d; b = u
	if b == null: Game.toast.emit("Lower, and over the top of them", ""); snatch = .5; return
	catch_ = b; b.busy = 999.0; b.hit_t = -1; b.target = null; b.errand = false; Sfx.at("death_f" if b.def.m in Data.WOMEN else "hurt", b.global_position, 0, 1.2); Fx.dust(b.global_position, 1.0, 14); snatch = .6; if Game.hud: Game.hud.shout(b, ["Put me down!", "Not up! Not up!", "Don't look down don't look down", "MUM!"].pick_random())
func _drop() -> void:
	var u := catch_; catch_ = null; snatch = 2.0; if not is_instance_valid(u) or u.dead: return
	var a := u.global_position; var v := vel * .8; var me := [u]; var g: Vector3 = main.world.ground(a + v * .8); var h := a.y - g.y; var T := sqrt(maxf(h, .5) / 11.0) + .1; var tw := u.create_tween(); tw.tween_method(func(k: float): if is_instance_valid(me[0]): var q := a + Vector3(v.x, 0, v.z) * T * k; me[0].global_position = Vector3(q.x, lerpf(a.y, main.world.h(q.x, q.z), k * k), q.z); me[0].rotation.x = k * 3.0, 0.0, 1.0, T)
	tw.tween_callback(func(): if is_instance_valid(me[0]) and not me[0].dead: me[0].rotation.x = 0.0; me[0].busy = 0.0; Fx.dust(me[0].global_position, 1.6, 20); Sfx.at("body", me[0].global_position, 3); Game.flags["dropped"] = int(Game.flags.get("dropped", 0)) + int(h > 5.0); me[0].take(1e9 if h > 5.0 else me[0].mhp * h * .15, main.player, {"nb": true}))
func _below() -> void:
	## everybody down there has seen her. They have all seen her before
	for u in Field.units:
		if u.team != Data.HUMAN or u.dead or u == catch_ or u.def.get("boss", false): continue
		var d := Vector2(u.global_position.x - pos.x, u.global_position.z - pos.z).length(); if d > 62.0: continue
		if u.def.get("civ", false):
			if d < 34.0 and u.scare <= 0: u.scare = randf_range(4, 7); var a: Vector3 = u.global_position - Vector3(pos.x, 0, pos.z); a.y = 0; u.wander = u.global_position + a.normalized().rotated(Vector3.UP, randf_range(-.6, .6)) * 14.0; if randf() < .25 and Game.hud: Game.hud.shout(u, ["Marigold?", "Marigold! ...Oh. Oh, no.", "That's not right. That isn't right.", "Get inside. Get inside!", "She's dead. I was at the funeral!", "What have you done to her?"].pick_random())
		elif not kept() or rest > 0: u.awake = true; if u.def.get("proj", "") in ["arrow", "quarrel"] and u.busy <= 0 and randf() < .3 and pos.y - u.global_position.y < 46.0: _volley(u)
func _volley(u: Unit) -> void:
	u.turn(pos, 5.0); u.puppet.play(u.def.atk[0], 1.4, .1, true); u.busy = 1.2; u.hit_t = -1; var me := [u]; get_tree().create_timer(.75, false).timeout.connect(func():
		if not on or not is_instance_valid(me[0]) or me[0].dead: return
		var o: Vector3 = me[0].eye(); var sp := 44.0; var to := pos + vel * (o.distance_to(pos) / sp) * randf_range(.7, 1.05); Proj.fire("arrow", Data.HUMAN, o, to, sp, 1.0, me[0], {}); Sfx.at("bow", o, -4))
func pricked(p: Vector3) -> bool: return on and p.distance_to(pos) < 3.6
func take(_a: float, by: Node) -> void: if by is Unit: hurt(.022)
func hurt(k: float) -> void:
	if not on or state != "air" or dodge > 0: return
	hp -= k; rest = 6.0; Fx.shake(.15 + k * 2.5); Fx.bone(pos, 6 + int(k * 80)); Sfx.at("hit_metal", pos, -4 + k * 40.0, .8); P.fade("flash", .7, 0.0, .25); main.player.kick += Vector2(randf_range(-.02, .02), randf_range(-.02, .02)) * (1.0 + k * 8.0)
func _spill() -> void:
	## she has been hit too often, and she would like to lie down
	hp = .05; tired = 75.0; Game.toast.emit("She has to go and lie down", "warn"); Sfx.at("wyrm", pos, 2, .85); Fx.bone(pos, 40); main.player.hp = maxf(main.player.hp - Game.max_hp() * .25, 1.0); _touch(true)
func down() -> void: if state == "air": _land()
func _land() -> void:
	var W: World = main.world; var g := W.ground(pos + Vector3(vel.x, 0, vel.z) * .5); var s := W.push(Vector2(g.x, g.z), 3.2); if s.distance_to(Vector2(g.x, g.z)) > .6 or g.y < .3 or W.grad(g.x, g.z).length() > .62: g = main.director.stage(g, 4.0) if g.y > .3 else g; s = W.push(Vector2(g.x, g.z), 3.0)
	if g.y < .3 or W.grad(g.x, g.z).length() > .7 or Vector2(g.x - pos.x, g.z - pos.z).length() > 60.0 or main.shore.isle(g): Game.toast.emit("There is nowhere to put her down here", "warn"); return
	if is_instance_valid(catch_): _drop()
	state = "landing"; at = g; held = 0.0; safe = pos; jet.emitting = false; glow.light_energy = 0.0; burning = false; P.play("hover", 1.2, .3)
func _come_down(dt: float) -> void:
	var p: Player = main.player; held += dt; var T := clampf(safe.distance_to(at) / 17.0, .9, 3.2); var k := clampf(held / T, 0.0, 1.0); var e := k * k * (3.0 - 2.0 * k); pos = safe.lerp(at + Vector3(0, 2.9, 0), e); pos.y = maxf(pos.y, main.world.h(pos.x, pos.z) + 2.9); pitch = lerpf(pitch, 0.0, dt * 3.0); roll = lerpf(roll, 0.0, dt * 4.0); speed = lerpf(speed, 6.0, dt * 2.0)
	if k > .82 and P.current != "land": P.play("land", 1.0, .2, true); Fx.dust(at, 4.5, 50); Sfx.at("slam", at, 2); Fx.shake(.5); if not kept(): Field.harm(at, Data.UNDEAD, 7.0, Data.hp("guard", Game.level) * .7, p, {"knock": 9.0})
	P.global_transform = _pose(pos, yaw, pitch, -roll); var ch := P.skel.global_transform * P.skel.get_bone_global_pose(P.skel.find_bone("Chest")); p.puppet.global_transform = Transform3D(P.global_basis.orthonormalized(), ch.origin + P.global_basis * Vector3(0, -.42, .35)); p.global_position = pos; if k >= 1.0: _touch()
func _touch(fell_ := false) -> void:
	var g: Vector3 = main.world.ground(pos); off(true)
	if fell_:
		state = "gone"; P.queue_free(); P = null; hp = 1.0; main.build_state(); if P: P.visible = false
	else:
		state = "waiting"; P.global_transform = Transform3D(Basis(Vector3.UP, yaw), g); held = 0.0; pos = g; if not main.things.any(func(x): return x.has("wy_on")): main.thing(g, 8.5, "Get on", func(): mount(), func(): return state == "waiting" and not on, Color(1.0, .62, .15))["wy_on"] = true
	for x in main.things: if x.has("wy_on"): x.pos = g
func update(dt: float) -> void:
	## what she does with herself when you are not on her
	if tired > 0: tired -= dt; if tired <= 0 and state == "gone": Game.toast.emit("She is up again", "soul"); state = "bed"; if P: P.visible = true
	if not on and state == "waiting" and is_instance_valid(P):
		held += dt; if P.current != "idle" and not P.anim.is_playing() or P.current == "land" and held > 1.2: P.play("idle", .9, .4)
		if held > 26.0 or main.player.global_position.distance_to(pos) > 70.0 or main.deep.on: _leave()
	if raised() and main.player.control and not on:
		if main.player.tap("ride"): held = 0.0 if state != "waiting" else held; h_ = 0.0
		if main.player.key("ride") and h_ >= 0: h_ += dt; if h_ > .5: h_ = -1.0; main.player.dismount(); call_()
var h_ := 0.0; var clear_ := 0.0
func _leave() -> void:
	state = "going"; var a := pos; var y := yaw; P.play("fly", 1.4, .3); Sfx.at("flap", pos, 0); var her := P; P = null; var tw := her.create_tween(); tw.tween_method(func(k: float): her.global_transform = _pose(a + Vector3(sin(y), 0, cos(y)) * k * k * 90.0 + Vector3(0, 2.9 + k * 60.0, 0), y, .5 * k, 0.0), 0.0, 1.0, 4.0); tw.parallel().tween_method(func(k: float): her.param("dissolve", k), 0.0, 1.0, 1.0).set_delay(3.0); tw.tween_callback(func(): her.queue_free(); if P == null and not on: _settle_down())
func prompt() -> String:
	if state != "air": return ""
	return "[center][b][color=#73ffb8]RMB[/color][/b]   Let go[/center]" if is_instance_valid(catch_) else ("[center][color=#8a8478]%s[/color][/center]" % seen.person.get("name", seen.def.n) if is_instance_valid(seen) else "")

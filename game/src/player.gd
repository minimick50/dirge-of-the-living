class_name Player extends Node3D
## You.

const UPPER := ["LowerBack", "Spine", "Spine1", "Neck", "Neck1", "Head", "LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand", "LeftFingerBase", "LeftHandFinger1", "LThumb", "RightShoulder", "RightArm", "RightForeArm", "RightHand", "RightFingerBase", "RightHandFinger1", "RThumb"]
var away := false; var team := 0; var born := 0; var radius := .45; var tall := 1.0; var dead := false; var charm := 0.0; var def := {}; var kind := "necromancer"
var hp := 100.0; var ess := 50.0; var shield := 0.0; var shield_t := 0.0
var puppet: Puppet; var tree: AnimationTree; var cam := Camera3D.new(); var facing := 0.0; var speed_now := 0.0; var vel_now := Vector3.ZERO
var yaw := 0.0; var pitch := -.18; var dist := 5.0; var dist_now := 5.0; var fov := 68.0
var act_t := 0.0; var lock_t := 0.0; var combo := 0; var cds := {}; var dodge_cd := 0.0; var slip := 0.0; var how := ""; var dash_t := 0.0; var dash_v := Vector3.ZERO; var invuln := 0.0
var control := true; var hold_q := 0.0; var aim_unit: Node = null; var aim_point := Vector3.ZERO; var drain_beam: MeshInstance3D; var drain_t := 0.0; var draining := false
var storm_t := 0.0; var storm_tick := 0.0; var embrace_cd := 0.0; var hurt := 0.0; var step_t := 0.0; var plate_cd := 0.0; var raise_cd := 0.0; var recall_cd := 0.0; var hold_f := 0.0; var hold_y := 0.0; var hold_g := 0.0; var horse: Puppet; var horse_cd := 0.0; var use_cd := 0.0; var killer: Variant = null; var ward_cd := 0.0; var mutter_at := 0; var kick := Vector2.ZERO; var beat := 0.0; var combat := 0.0; var bones: Node3D; var glow := OmniLight3D.new(); var dashed := []; var near: Dictionary = {}; var near_corpse: Unit; var thorn := 0; var at_game: Node; var lich_t := 0.0; var crown: GPUParticles3D; var loco := 0.0; var bot := {}

func _ready() -> void:
	puppet = Puppet.new(); add_child(puppet); puppet.setup("necromancer", "staff_bone"); puppet.adorn(Data.growth(Game.level)); puppet.param("rim", Fx.rim(.14)); _tree()
	add_child(cam); cam.top_level = true; cam.fov = fov; cam.far = 1500; cam.near = .08; cam.current = true
	glow.light_color = Fx.SOUL.lightened(.15); glow.light_energy = .5; glow.omni_range = 9; glow.position = Vector3(-.4, 2.0, .5); add_child(glow)
	Game.levelled.connect(_risen)
	hp = Game.max_hp(); ess = Game.max_ess(); dress()

func _tree() -> void:
	tree = AnimationTree.new(); puppet.model.add_child(tree); tree.anim_player = tree.get_path_to(puppet.anim); tree.root_node = tree.get_path_to(puppet.model)
	var t := AnimationNodeBlendTree.new(); var b := AnimationNodeBlendSpace1D.new(); b.min_space = 0; b.max_space = 7
	for q in [["idle_staff", 0.0], ["walk", 1.5], ["run", 4.4]]: var a := AnimationNodeAnimation.new(); a.animation = q[0]; b.add_blend_point(a, q[1], -1, q[0])
	b.sync = true; t.add_node("loco", b); t.add_node("ts", AnimationNodeTimeScale.new()); t.connect_node("ts", 0, "loco")
	for n in ["up", "full"]:
		var a := AnimationNodeAnimation.new(); a.animation = "bolt"; t.add_node(n + "_a", a); t.add_node(n + "_ts", AnimationNodeTimeScale.new()); t.connect_node(n + "_ts", 0, n + "_a"); var o := AnimationNodeOneShot.new(); o.fadein_time = .08; o.fadeout_time = .2
		if n == "up": o.filter_enabled = true; for x in UPPER: o.set_filter_path(NodePath("Armature/Skeleton3D:" + x), true)
		t.add_node(n, o)
	t.connect_node("up", 0, "ts"); t.connect_node("up", 1, "up_ts"); t.connect_node("full", 0, "up"); t.connect_node("full", 1, "full_ts"); t.connect_node("output", 0, "full"); tree.tree_root = t; tree.active = true

func act(n: String, sp := 1.0) -> float:
	var w := "up" if speed_now > .5 else "full"; var t: AnimationNodeBlendTree = tree.tree_root; (t.get_node(w + "_a") as AnimationNodeAnimation).animation = n; tree.set("parameters/%s_ts/scale" % w, sp); tree.set("parameters/%s/request" % w, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	if w == "up": tree.set("parameters/full/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
	act_t = puppet.length(n) / sp; return act_t
func grow(l: int) -> void:
	## it shows, at ten, and at twenty, and at thirty
	var n := Data.growth(l); if puppet.held.has(["", "mor_ribs", "mor_antlers", "mor_wings"][n]) or n == 0: return
	puppet.adorn(n); act("roar", 1.1); Sfx.at("raise", global_position, 3); Fx.bone(global_position + Vector3(0, 1.8, 0), 30); if Game.director and not Game.has("grown%d" % n): Game.put("grown%d" % n); Game.director.voice("mg%d" % n)
func dress() -> void:
	var st: String = Game.worn.staff if Game.worn.staff != "" else "st0"; puppet.hold(Data.ITEMS[st].m, "R"); puppet.wear(Data.ITEMS[Game.worn.mask].m if Game.worn.mask != "" else ""); puppet.param("dye", Data.ITEMS[Game.worn.shroud if Game.worn.shroud != "" else "sh0"].get("dye", Color(1, 1, 1))); puppet.param("soul", Fx.SOUL); puppet.param("rim", Fx.rim(.14)); glow.light_color = Fx.SOUL.lightened(.15)
	for k in ["R", "mask"]: if puppet.held.has(k): for m in puppet.held[k].find_children("*", "MeshInstance3D", true, false): m.set_instance_shader_parameter("dye", Color(1, 1, 1))
	hp = minf(hp, Game.max_hp())

func key(a: String) -> bool: return control and (Input.is_action_pressed(a) or bot.get(a, false))
func tap(a: String) -> bool: return control and Input.is_action_just_pressed(a)
func _unhandled_input(e: InputEvent) -> void:
	if not control: return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and at_game and at_game.has_method("look"): at_game.look(e.relative); return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: var s: float = .0024 * Settings.sens; yaw -= e.relative.x * s; pitch = clampf(pitch - e.relative.y * s * (-1.0 if Settings.invert else 1.0), -1.25, .7)
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP: dist = maxf(2.6, dist - .5)
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN: dist = minf(10.0, dist + .5)

func _process(dt: float) -> void:
	dt = minf(dt, .05)
	if Field.paused or World.I == null: return
	Game.time += dt; act_t -= dt; lock_t -= dt; dodge_cd -= dt; slip -= dt; invuln -= dt; embrace_cd -= dt; raise_cd -= dt; recall_cd -= dt; ward_cd -= dt; horse_cd -= dt; use_cd -= dt; combat -= dt; shield_t -= dt; hurt = maxf(0, hurt - dt * 1.6); plate_cd -= dt
	for k in cds: cds[k] -= dt * (2.5 if lich_t > 0 else 1.0) * (1.0 + .4 * Game.main.brew.mine("quick"))
	if lich_t > 0: lich_t -= dt; puppet.position.y = lerpf(puppet.position.y, .38 + .07 * sin(Time.get_ticks_msec() * .003), 1.0 - exp(-dt * 4.0)) if horse == null else puppet.position.y; if lich_t <= 0: crowned(false)
	if shield_t <= 0: shield = 0
	if thorn > 0 and shield <= 0: _outward()
	if dead: camera(dt); return
	ess = minf(Game.max_ess(), ess + Game.ess_regen() * dt * (1.0 if combat > 0 else 2.2))
	if combat <= 0: hp = minf(Game.max_hp(), hp + Game.max_hp() * .025 * dt)
	if control: var j := Input.get_vector("look_l", "look_r", "look_u", "look_d"); yaw -= j.x * dt * 2.8 * Settings.sens; pitch = clampf(pitch - j.y * dt * 2.0 * Settings.sens, -1.25, .7)
	if tap("borrow"): Game.main.borrow.press()
	if away: near_corpse = null; if Game.main.wyrm.on: Game.main.wyrm.fly(dt)
	if away and Game.main.borrow.on(): Game.main.borrow.drive(dt)
	if away: effects(dt); camera(dt); RenderingServer.global_shader_parameter_set("player_pos", global_position); return
	aim(); move(dt); hands(dt); effects(dt); camera(dt); RenderingServer.global_shader_parameter_set("player_pos", global_position)

func move(dt: float) -> void:
	var v := Input.get_vector("left", "right", "up", "down") if control and (at_game == null or at_game.free_) else Vector2.ZERO
	if bot.has("dir"): v = bot.dir
	var dir := Vector3(v.x, 0, v.y).rotated(Vector3.UP, yaw); var sp := 0.0
	if dash_t > 0:
		dash_t -= dt; global_position = World.I.walk(global_position, Vector2(dash_v.x, dash_v.z) * dt, radius)
		if Game.rank("step") > 0: for u in Field.within(global_position, team, 1.2): if not u in dashed: dashed.append(u); u.take(16.0 * Game.power() * (1 + .3 * Game.rank("step")), self); Fx.soul(u.eye(), 10)
		speed_now = 6.0; return
	if v.length() > .1:
		sp = (7.6 if key("sprint") and act_t < .1 and not draining else 4.9) * (1.0 + stat_spd()) * v.length()
		if horse: sp *= 2.05 if Game.has("mount") else 1.75
		if act_t > .15 or draining: sp = minf(sp, 3.3)
		if Game.main.below.on: sp *= .8
		if Game.main.village.on >= 0: sp = minf(sp, 4.6 if key("sprint") else 2.5)
		if Game.main.stacks.on: sp = minf(sp, 5.4 if key("sprint") else 2.6)
		if lock_t > 0: sp *= .35
	var want := dir.normalized() * sp if sp > 0 else Vector3.ZERO; vel_now = vel_now.lerp(want, 1.0 - exp(-dt * 11.0)); var old := global_position; global_position = World.I.walk(global_position, Vector2(vel_now.x, vel_now.z) * dt, radius); speed_now = Vector2(global_position.x - old.x, global_position.z - old.z).length() / dt
	if act_t > .05 or draining: facing = lerp_angle(facing, atan2(aim_point.x - global_position.x, aim_point.z - global_position.z), 1.0 - exp(-dt * 16.0))
	elif want.length() > .3: facing = lerp_angle(facing, atan2(want.x, want.z), 1.0 - exp(-dt * 11.0))
	if horse:
		horse.rotation.y = facing; puppet.rotation.y = facing; var gait := "idle" if speed_now < .6 else ("walk" if speed_now < 4.0 else "run"); horse.play(gait, 1.0 if gait == "idle" else (clampf(speed_now / 1.7, .7, 1.9) if gait == "walk" else clampf(speed_now / 9.5, .8, 1.5)), .25); puppet.play("ride", 1.0 + speed_now * .12)
		if speed_now > 1.0: step_t -= dt * speed_now; if step_t <= 0: step_t = 3.4; Sfx.at("step", global_position, -7, .7)
		return
	puppet.rotation.y = facing; loco = lerpf(loco, minf(speed_now, 7.0) if sp > 0 or speed_now > .8 else 0.0, 1.0 - exp(-dt * 10.0)); tree.set("parameters/loco/blend_position", minf(loco, 4.4)); tree.set("parameters/ts/scale", clampf(loco / 1.45, .8, 1.2) if loco < 2.0 else clampf(loco / 3.9, .9, 1.75))
	if speed_now > 1.0: step_t -= dt * speed_now; if step_t <= 0: step_t = 2.1; Sfx.at("step", global_position, -16)
func ride() -> void:
	## Clover comes when she is called. She was always very good about that
	if horse: dismount(); return
	if not Game.has("steed") or dead or Game.main.deep.on or horse_cd > 0 or draining or storm_t > 0: return
	horse_cd = 1.0; horse = Puppet.new(); add_child(horse); horse.setup("hart" if Game.has("mount") else "steed"); horse.param("undeath", .55 if Game.has("mount") else 0.0); horse.param("rim", Fx.rim(.2)); horse.param("soul", Fx.SOUL * .3); horse.rotation.y = facing; tree.active = false; puppet.current = ""; puppet.play("ride", 1.0, .2); puppet.position.y = .74; Fx.rise(global_position); Fx.dust(global_position, 1.6, 20); Sfx.at("whinny", global_position)
func dismount(thrown := false) -> void:
	if horse == null: return
	horse.queue_free(); horse = null; horse_cd = 6.0 if thrown else 1.0; puppet.position.y = 0; tree.active = not dead; puppet.current = ""; Fx.bone(global_position + Vector3.UP, 20); Fx.dust(global_position, 1.4, 14); Sfx.at("crumble", global_position, -4)
	if thrown: Game.toast.emit("You are thrown", "warn"); act("hit", 1.0)
func stat_spd() -> float: return Game.stat("spd") + .24 * Game.main.brew.mine("quick")

func shoulder(o: Vector3, right: Vector3) -> float:
	## over the right one, unless there is a wall there
	for k in [.55, .2, -.2, -.55]: var q: Vector3 = o + right * k; if not World.I.inside(q.x, q.y - .25, q.z, .24): return k
	return 0.0
func room(o: Vector3, back: Vector3, d: float) -> float:
	## how far back the eye can go from there before it is in something
	for i in range(1, 13): var q := o + back * d * i / 12.0; if World.I.inside(q.x, q.y - .25, q.z, minf(.12 + d * i * .012, .5)): return maxf(d * (i - 1) / 12.0 - .1, .7)
	return d
func camera(dt: float) -> void:
	RenderingServer.global_shader_parameter_set("eye_line", Vector4(global_position.x, global_position.y + 1.35, global_position.z, float(cam.current and not Game.main.wyrm.on))); if not cam.current: return
	if Game.main.wyrm.on: Game.main.wyrm.eye(dt); return
	if Game.main.stacks.on: over_shelves(dt); return
	kick = kick.lerp(Vector2.ZERO, 1.0 - exp(-dt * 11.0)); var W: Borrow = Game.main.borrow; var K: Array = Borrow.KITS[W.arch] if W.on() else []; var pv: Vector3 = global_position + Vector3(0, (2.5 if horse else 1.72) if K.is_empty() else K[1] * (W.u.tall if W.arch != "brute" else W.u.tall / 1.45), 0); var b := Basis.from_euler(Vector3(pitch + kick.x * Settings.shake, yaw + kick.y * Settings.shake, 0)); var d: float = dist * (1.18 if Field.allies().size() > 8 or horse else 1.0) if K.is_empty() else K[2] * dist / 5.0 * (1.0 + W.fov * .018); slant = lerpf(slant, shoulder(pv, b.x), 1.0 - exp(-dt * 8.0)); var side := b.x * slant; var o := pv + side; var L := room(o, b.z, d); var h := 0.0
	if L < 2.8 and L < d - .2 and not Game.main.deep.on:  # no room behind you: look over the top of whatever it is. Under the ground that would be the wall of the room
		for k in [.6, 1.2, 1.8, 2.4]: var n := room(o + Vector3(0, k, 0), b.z, d); if n > L + .5: L = n; h = k; if n > 3.4: break
	lift = lerpf(lift, h, 1.0 - exp(-dt * 7.0)); o.y += lift
	if b.z.y > .05 and Game.main.deep.on and Game.main.deep.kind == "cellar": L = minf(L, maxf((Game.main.deep.Y + 4.35 - o.y) / b.z.y, .7))  # there is a ceiling down there
	dist_now = L if L < dist_now else lerpf(dist_now, L, 1.0 - exp(-dt * 4.0)); var p := o + b.z * dist_now; p.y = maxf(p.y, World.I.h(p.x, p.z) + .3); Fx.shake_amt = maxf(0, Fx.shake_amt - dt * 2.0); var s := Fx.shake_amt * Fx.shake_amt * .35; var t := Time.get_ticks_msec() * .03
	cam.global_transform = Transform3D(b.rotated(b.z, sin(t * 1.3) * s * .1), p + Vector3(sin(t * 1.7), cos(t * 2.1), sin(t * 1.1)) * s); cam.fov = lerpf(cam.fov, fov + (7.0 if speed_now > 6.5 else 0.0) + (W.fov if W.on() else 0.0), 1.0 - exp(-dt * (5.0 if W.fov > -1.0 else 10.0)))

var rising := false  # you have gone up a level, and it is about to show. Three at once are still one occasion
func _risen(l: int) -> void:
	grow(l); hp = Game.max_hp(); ess = Game.max_ess(); for u in Field.allies(): u.refresh(); u.hp = u.mhp
	if rising: return
	rising = true; await get_tree().create_timer(.25, false).timeout  # whoever has just died may have something to say first
	while Game.main.director.on: await get_tree().process_frame
	rising = false; if not is_inside_tree() or Game.player != self: return
	Game.main.hud.level_up(); Fx.sigil(global_position, 5, .8, 1.4); Fx.pillar(global_position, Fx.SOUL, 14, 1.6, 1.6); Fx.soul(global_position + Vector3.UP, 50); Fx.light(global_position + Vector3.UP * 2, Fx.SOUL, 8, 1.2, 16); Sfx.ui("levelup")
var t_flash := 0.0; var lift := 0.0; var slant := .55
var lean := -.6
func over_shelves(dt: float) -> void:
	## among tall shelves the eye goes up above them, and higher still if one of them is in the way
	var S: Stacks = Game.main.stacks; var pv := global_position + Vector3(0, 1.55, 0); var want := clampf(pitch - .42, -1.2, -.4); var p := pv
	for i in 9:
		var b := Basis.from_euler(Vector3(want, yaw, 0)); p = pv + b.z * clampf(dist, 4.0, 7.0) * 1.1; if want <= -1.25 or World.I.clear(pv + Vector3(0, -.75, 0), p, .35): break
		want -= .1
	lean = lerpf(lean, want, 1.0 - exp(-dt * 6.0)); p = pv + Basis.from_euler(Vector3(lean, yaw, 0)).z * clampf(dist, 4.0, 7.0) * 1.1; var o := S.at(0, 0, 0); var low := absf(pv.x - o.x) > 9.9; var wall := 12.2 if low else 10.6; if low: p.y = minf(p.y, o.y + 4.05)  # under the gallery
	p.x = clampf(p.x, o.x - wall, o.x + wall); p.z = clampf(p.z, o.z - 20.6, o.z + 21.2)
	if p.distance_squared_to(pv) < .5 or absf(p.x - pv.x) + absf(p.z - pv.z) < .3: p += Vector3(sin(yaw), 0, cos(yaw)) * .35
	cam.global_position = p; cam.look_at(pv + Vector3(0, -.1, 0)); cam.fov = lerpf(cam.fov, fov, 1.0 - exp(-dt * 5.0)); dist_now = p.distance_to(pv)
func aim() -> void:
	var o := cam.global_position; var f := -cam.global_basis.z; var best := .11; aim_unit = null
	for u in Field.units:
		if u.team == team or u.dead: continue
		var d: Vector3 = u.eye() - o; var L := d.length(); if L > 48 or L < .5: continue
		var a := acos(clampf(f.dot(d / L), -1, 1)); var lim := best if L > 10 else best * 1.7
		if a < lim: best = a; aim_unit = u
	if aim_unit: aim_point = aim_unit.eye() - Vector3(0, .15, 0); return
	aim_point = o + f * 40
	for i in range(2, 45): var q := o + f * i; if World.I.inside(q.x, q.y, q.z): aim_point = q; break
func ground_aim(r: float) -> Vector3:
	var p: Vector3 = aim_unit.global_position if aim_unit else aim_point; var d := p - global_position; d.y = 0; return World.I.ground(global_position + d.limit_length(r))
func hand() -> Vector3: return global_position + Vector3(0, 1.65, 0) + Vector3(sin(facing), 0, cos(facing)) * .8

# ------------------------------------------------------------------- actions
func hands(dt: float) -> void:
	near = Game.main.nearest_thing(global_position) if Game.main else {}; near_corpse = Field.corpse_near(global_position, 4.2)
	if near_corpse == null: var gp := ground_aim(16.0); near_corpse = Field.corpse_near(gp, 3.0)
	elif not near.is_empty() and not near.has("first") and can_raise(near_corpse) and flat(near_corpse.global_position) < flat(near.pos) - .2: near = {}
	if not control: drain_stop(); return
	if at_game: at_game.hands(dt); return
	if tap("ride") and Game.main.village.on < 0 and not Game.main.wyrm.raised() or Game.main.wyrm.raised() and Input.is_action_just_released("ride") and Game.main.wyrm.h_ > 0: Game.main.wyrm.h_ = -1.0; ride()
	if horse and (key("attack") or key("alt") or key("slot2") or key("slot3") or key("slot4") or key("slot5") or tap("dodge") or Input.is_action_just_pressed("use") and near.is_empty()): dismount(); return
	if tap("use") and not near.is_empty() and use_cd <= 0: use_cd = .7; near.call.call(); return
	if Game.main.village.on >= 0: Game.main.village.hands(dt); return
	if Game.main.stacks.on and not Game.main.stacks.over:
		if tap("dodge") and dodge_cd <= 0: dodge(); Game.main.stacks.noise(global_position, 9.0)
		for q in ["attack", "alt", "slot1", "slot2", "slot3", "slot4", "slot5", "recall", "order_attack"]: if tap(q): Game.main.stacks.refuse(); break
		return
	if key("use") and near.is_empty() and raise_cd <= 0: raise_dead()
	if tap("devour"): devour()
	if tap("brew"): Game.main.brew.use()
	elif tap("brew_next"): Game.main.brew.next()
	if key("devour") and Input.is_joy_button_pressed(0, JOY_BUTTON_Y):
		if hold_y >= 0: hold_y += dt
		if hold_y > .55: hold_y = -1.0; Game.main.brew.use()
	else: hold_y = 0.0
	if tap("order_attack"): order("attack"); hold_q = 0.0
	if key("order_attack"):
		if hold_q >= 0: hold_q += dt
		if hold_q > .6: hold_q = -1.0; choose()
	if tap("rank"): choose()
	if tap("order_follow"): order("follow"); hold_f = 0.0
	if key("order_follow"):
		if hold_f >= 0: hold_f += dt
		if hold_f > .55: hold_f = -1.0; recall()
	if tap("order_hold"): order("hold")
	if tap("recall"): recall()
	if tap("form"): formation()
	if key("order_hold"):
		if hold_g >= 0: hold_g += dt
		if hold_g > .6: hold_g = -1.0; formation(); order("follow")
	else: hold_g = 0.0
	if tap("dodge") and dodge_cd <= 0: dodge()
	var dk := false
	for i in 5:
		var s: String = Game.bar[i]; if s == "": continue
		var a := "slot%d" % (i + 1); var on := key(a) or (i == 0 and key("alt"))
		if s == "drain":
			if on and dash_t <= 0: dk = true; drain(dt)
		elif on and act_t < .25: cast(s)
	if not dk: drain_stop()
	if key("attack") and act_t < .3 and not draining: bolt()

func bolt() -> void:
	combo += 1; var sc: bool = Data.ITEMS[Game.worn.staff].m == "scythe"; act("slash1" if sc and combo % 2 else ("slash2" if sc else ("bolt" if combo % 2 else "bolt2")), 1.5 if sc else 1.35); combat = 6.0
	after(.2 if not sc else .26, func():
		var c := randf() < .06 + .04 * Game.rank("marrow") + Game.stat("crit"); var d := 13.0 * Game.power() * (1.0 + .1 * Game.rank("marrow")) * (2.0 if c else 1.0); var o := {"crit": c, "gain": 2.5, "leech": Game.stat("leech"), "home": aim_unit, "turn": 5.0}
		if sc: o.merge({"r": 1.25, "pierce": 3, "life": .55, "size": 2.0}); d *= 1.2
		Proj.fire("soul" if Data.ITEMS[Game.worn.staff].m != "staff_dread" else "void", team, hand(), aim_point, 27.0, d, self, o); if lich_t > 0: for k in [.16, -.16]: Proj.fire("void", team, hand(), hand() + (aim_point - hand()).rotated(Vector3.UP, k), 27.0, d * .8, self, o.duplicate())
		Sfx.at("cast_bolt", hand(), -8))
func after(t: float, f: Callable) -> void: get_tree().create_timer(t, false, true).timeout.connect(func(): if is_instance_valid(self) and not dead: f.call())

func cast(s: String) -> bool:
	var d: Dictionary = Data.SKILLS[s]; if cds.get(s, 0.0) > 0: return false
	var price: float = 0.0 if lich_t > 0 and s != "lich" or Game.main.brew.mine("wake") > 0 else d.cost * (.8 if Game.path("soul") > 0 else 1.0); var busy_ := Field.nearest(global_position, team, 42.0) != null
	if ess < price:
		if cds.get("_dry", 0.0) <= 0: cds["_dry"] = 1.2; Game.toast.emit("Not enough essence", "warn"); Sfx.ui("deny", -8)
		return false
	var r := Game.rank(s); var pw := Game.power() * (1.25 if d.t == 0 and Game.path("bone") > 0 else 1.0)
	var how := Forms.cast(self, s, r, pw); if how < 0: return false
	match s if how == 0 else "":
		"lance":
			act("bolt", 1.3); after(.2, func():
				var o := {"pierce": 12, "r": .75, "leech": Game.stat("leech"), "sp": "lance"}
				if Game.rank("splinter") > 0: o["on_end"] = shards
				Proj.fire("lance", team, hand(), aim_point, 34, 26.0 * pw * (1 + .18 * (r - 1)), self, o); Sfx.at("lance", hand(), -3); kick += Vector2(.022, randf_range(-.008, .008)))
		"blast":
			var c := Field.corpse_near(ground_aim(26), 7.0); if c == null: c = Field.corpse_near(global_position, 9.0)
			if c == null: Game.toast.emit("No corpse near your aim", "warn"); cds[s] = .5; return false
			act("command", 1.5); c.claimed = true; var body := [c]; after(.25, func(): if is_instance_valid(body[0]): var p: Vector3 = body[0].global_position; Fx.explode(p, 6.0); Sfx.at("explode", p, 2); Fx.stop(.06); kick += Vector2(.03, 0); Field.harm(p, team, 6.0, 52.0 * pw * (1 + .2 * (r - 1)), self, {"knock": 9.0}); body[0].remove())
		"armor":
			act("summon", 1.4); shield = Game.max_hp() * (.35 + .1 * r) ; shield_t = 12.0; Sfx.at("bone_up", global_position); ribs(1.0, 12.0); Fx.bone(global_position + Vector3.UP, 20)
		"prison":
			var p := ground_aim(22); act("raise", 1.6); after(.35, func(): cage(p, 5.0, 3.0 + r); Sfx.at("bone_up", p); for u in Field.within(p, team, 5.0): u.take(14.0 * pw, self); if u is Unit: u.root_t = (3.0 + r) * (.4 if u.def.get("boss", false) else 1.0))
		"storm": act("raise", 1.2); storm_t = 7.0; Sfx.at("storm", global_position, 2); swirl()
		"frenzy": act("command", 1.0); Field.frenzy = 7.0 + 2.0 * r; Sfx.at("roar", global_position); Fx.ring(global_position, 16, Color(1, .2, .15), .8); for u in Field.allies(): Fx.burst(u.eye(), {"n": 12, "col": Color(1, .15, .1), "speed": 2.0, "size": .2, "grav": 2.0, "life": .8}); u.puppet.param("rim", Color(1, .15, .1, .9)); var ft: Tween = u.create_tween(); ft.tween_interval(7.0 + 2.0 * r); ft.tween_callback(u.calm)
		"stitch":
			var cs := Field.corpses_in(global_position, 14.0).filter(func(c): return not c.def.get("boss", false))
			if cs.size() < 3: Game.toast.emit("Stitchwork needs three corpses nearby", "warn"); cds[s] = .5; return false
			if Game.used() + 5 > Game.command(): Game.toast.emit("Your command is full (needs 5)", "warn"); cds[s] = .5; return false
			act("raise", .9); cs = cs.slice(0, 3); var mid := Vector3.ZERO; var nm := []
			for c in cs: mid += c.global_position / 3.0; nm.append((c.person.name as String).split(" ")[0]); c.claimed = true
			Fx.sigil(mid, 4, .8, 1.2); for c in cs: Fx.beam(c.global_position + Vector3(0, .4, 0), mid + Vector3(0, 1, 0), Fx.BLOOD * 4, .2, 1.2); c.vanish()
			after(1.0, func(): var e := {"kind": "abomination", "src": "peasant", "name": "-".join(nm), "epi": "were three people this morning", "lv": 0, "kills": 0, "id": Game.next_id, "make": Game.form("stitch") + (2 if Game.full("stitch") and Game.form("stitch") > 0 else 0)}; Game.next_id += 1; Game.roster.append(e); Field.raised.emit(Field.conscript(e, mid)); Fx.explode(mid, 4); Sfx.at("monster", mid, 3); Game.changed.emit())
		"host":
			act("summon", .9); Sfx.at("quake", global_position, 2); Fx.sigil(global_position, 9, .7, 1.5); Fx.shake(.5)
			for i in 7 + 3 * r:
				var a := i * 2.4; var q := 3.0 + (i % 3) * 2.4; after(.3 + i * .07, func():
					var u := Field.spawn("shade", global_position + Vector3(sin(a), 0, cos(a)) * q, team, Game.level); u.busy = 1.0; u.puppet.position.y = -1.9; u.create_tween().tween_property(u.puppet, "position:y", 0.0, .8); Fx.rise(u.global_position)
					if Game.form("host") == 2: u.def["again"] = true; u.life += 10.0 if Game.full("host") else 0.0)
		"curse":
			var p := ground_aim(24); act("cast", 1.3); after(.3, func(): Fx.sigil(p, 6.5, .4, 1.0, Fx.VOID); Fx.burst(p, {"n": 46, "pic": "wisp", "col": Color(Fx.VOID, .8), "speed": 2.2, "size": .7, "grav": 1.8, "life": 1.7, "disc": 6.0, "spread": 10.0, "ex": .35}); Fx.light(p + Vector3.UP * 2, Fx.VOID, 5, .9, 12); Sfx.at("curse", p); for u in Field.within(p, team, 6.5): if u is Unit: u.curse = 10.0; u.curse_k = .22 + .08 * r; u.hex = Game.form("curse"); Fx.mark(u, 2.0 * u.tall, Fx.VOID, 10.0))
		"terror":
			act("raise", 1.4); after(.35, func(): Sfx.at("banshee", global_position, 3); var fw := Vector3(-sin(yaw), 0, -cos(yaw)); Fx.apparition(World.I.ground(global_position + fw * 13.0) + Vector3.UP * 4.6, yaw, 5.5); Fx.ring(global_position, 12, Fx.VOID, .8); Fx.shake(.3); for u in Field.within(global_position, team, 12): if u is Unit and not u.def.get("boss", false): u.flee = 3.0 + 1.2 * r; u.hit_t = -1; u.busy = 0; u.fright = Game.form("terror"))
		"puppet":
			if aim_unit == null or aim_unit.def.get("boss", false) or aim_unit.get("champ") != "": Game.toast.emit("Aim at a living soldier" if aim_unit == null else "Their will is stronger than yours", "warn"); cds[s] = .5; return false
			var u: Unit = aim_unit; act("command", 1.2); u.charm_away(9.0 + 6.0 * r); u.busy = 0; Fx.beam(hand(), u.eye(), Fx.VOID, .12, .7); Sfx.at("whisper", u.global_position, 3)
		"wall":
			var p := ground_aim(18); var f := Vector3(sin(yaw), 0, cos(yaw)); var sd := Vector3(f.z, 0, -f.x); var n := 5 + r; var id := "rib%d" % Time.get_ticks_msec(); var life := 6.0 + 2.0 * r; act("raise", 1.6); Sfx.at("bone_up", p); Fx.shake(.25)
			for i in n: var q := World.I.ground(p + sd * (i - (n - 1) / 2.0) * 1.05); spike(q + f * .15, yaw + PI * (i % 2), .08, 3.3 + .5 * (i % 2), life); World.I.add_circle(q.x, q.z, .62, q.y + 3.2, id); Field.harm(q, team, 1.3, 12.0 * pw, self, {"knock": 7.0})
			get_tree().create_timer(life, false).timeout.connect(func(): World.I.remove(id); World.I.open.erase(id))
		"march":
			act("command", .9); Sfx.at("bell", global_position, 2, .8); Fx.ring(global_position, 18, Fx.SOUL, 1.0)
			for u in Field.allies(): u.heal(u.mhp * (.2 + .12 * r)); u.hush = 4.0 + r; Fx.burst(u.eye(), {"n": 10, "col": Fx.SOUL, "speed": 1.4, "size": .2, "grav": 1.4, "life": .9})
		"candle":
			var p := ground_aim(16); act("raise", 1.4); after(.3, func(): Game.main.necro.candle(p, 6.0 + 2.0 * r, 7.0 * pw * (1 + .25 * (r - 1))))
		"titan":
			act("raise", .7); var p := World.I.ground(global_position - Vector3(sin(facing), 0, cos(facing)) * 9.0); Sfx.at("quake", global_position, 6); Fx.shake(1.0); Fx.sigil(p, 11, 1.0, 2.5)
			after(.5, func(): var u := Field.spawn("colossus", p, team, Game.level); u.busy = 3.0; u.rotation.y = facing; u.puppet.position.y = -9.5; u.puppet.play("roar", .5); u.create_tween().tween_property(u.puppet, "position:y", 0.0, 2.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC); for i in 6: Fx.dust(p + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4)), 3, 16); Sfx.at("monster", p, 6, .6))
	Fx.flare(hand(), Fx.ROT if d.t == 3 else Fx.VOID if s in ["curse", "terror", "puppet"] else (Color(1, .2, .12) if s == "frenzy" else Fx.SOUL)); ess -= price; cds[s] = d.cd * Game.cdr() * (1.7 if s == "lance" and Game.form(s) == 2 else 1.0); combat = 6.0
	if busy_ and not s in ["lance", "drain"]: Game.main.growth.practise(s)
	if d.cd >= 10.0: Game.main.growth.tolled()
	return true

func shards(p: Vector3, v: Vector3) -> void:
	var b := -v.normalized()
	for i in 3 + Game.rank("splinter") * 2: Proj.fire("bonearrow", team, p + b * .6, p + (b + Vector3(randf_range(-1, 1), randf_range(.1, .7), randf_range(-1, 1))) * 5, 17, 9.0 * Game.power(), self, {"life": .7})

func drain(dt: float) -> void:
	var u := aim_unit; if u == null or u.global_position.distance_to(global_position) > 19 or ess < 1.0: drain_stop(); return
	if not draining: draining = true; act("channel", 1.0); drain_beam = Fx.beam(u.eye(), hand(), Fx.SOUL, .17, 0); Sfx.at("drain", hand(), -3)
	elif act_t < .2: act("channel", 1.0)
	Fx.aim_beam(drain_beam, u.eye(), hand()); ess -= 7.0 * dt; drain_t -= dt; combat = 6.0
	if drain_t <= 0:
		drain_t = .25; var a := 8.0 * Game.power() * (1 + .2 * (Game.rank("drain") - 1)) * (1.4 if Game.path("soul") > 0 else 1.0); var f := Game.form("drain"); var full := Game.full("drain"); var at: Vector3 = u.global_position; Game.main.growth.practise("drain"); u.take(a, self, {"nb": true}); heal(a * (.22 if f == 2 else .45)); Fx.burst(u.eye(), {"n": 5, "col": Fx.SOUL, "speed": 2.0, "size": .2, "grav": 1.0, "life": .5})
		if f == 1:
			var k := 4 if full else 2
			for q in Field.within(at, team, 8.0): if q != u and k > 0 and q is Unit: k -= 1; q.take(a * .6, self, {"nb": true, "dot": true}); heal(a * .16); Fx.beam(u.eye(), q.eye(), Fx.SOUL, .07, .26)
		elif f == 2:
			var k := 4; for q in Field.allies(): if k > 0 and q.flat(global_position) < 22 and (q.hp < q.mhp or q.buff <= 0): k -= 1; q.heal(q.mhp * .05); q.buff = maxf(q.buff, 2.0); Fx.soul(q.eye(), 3)
			if full and u is Unit and u.dead: Forms.up(u)
func drain_stop() -> void:
	if draining:
		draining = false
		if is_instance_valid(drain_beam): drain_beam.queue_free()
	if act_t > .3 and tree.get("parameters/up/active") and (tree.tree_root.get_node("up_a") as AnimationNodeAnimation).animation == "channel": tree.set("parameters/up/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT); act_t = 0

func dodge() -> void:
	var v := Input.get_vector("left", "right", "up", "down"); var d := Vector3(v.x, 0, v.y).rotated(Vector3.UP, yaw) if v.length() > .1 else Vector3(sin(facing), 0, cos(facing)); if bot.has("dir"): d = Vector3(bot.dir.x, 0, bot.dir.y).rotated(Vector3.UP, yaw)
	facing = atan2(d.x, d.z); var L := 5.2 + 1.5 * Game.rank("step"); dash_t = .26; dash_v = d.normalized() * L / dash_t; Game.main.growth.dodged(global_position); invuln = .4; slip = .3; dodge_cd = .95 * (1.0 - .1 * Game.rank("step")); dashed = []; act_t = .3; var t: AnimationNodeBlendTree = tree.tree_root; (t.get_node("full_a") as AnimationNodeAnimation).animation = "dodge"; tree.set("parameters/full_ts/scale", 1.6); tree.set("parameters/full/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	Sfx.at("dash", global_position, -4); puppet.fade("dissolve", .55, 0.0, .4); Fx.burst(global_position + Vector3.UP, {"n": 26, "col": Color(.2, .9, .6, .6), "speed": 1.4, "size": .5, "grav": .5, "life": .6, "r": .6})

func raise_dead() -> void:
	var c := near_corpse; if c == null: return
	raise_cd = .55; var into: String = c.def.get("raise", ""); var cost: int = int(Data.UNITS[into].get("cost", 1))
	if c.def.get("boss", false): return
	if Game.used() + cost > Game.command(): Game.toast.emit("Your command is full. Dismiss a servant, or grow stronger.", "warn"); Sfx.ui("deny", -8); return
	var e := Field.raise_cost(into) if combat > 0 or not Game.main.growth.whole("spade") else 0.0; if ess < e: Game.toast.emit("Not enough essence", "warn"); Sfx.ui("deny", -8); return
	act("raise", 1.75); lock_t = .3; ess -= e; combat = maxf(combat, 1.0)
	after(.34, func():
		if is_instance_valid(c) and not c.claimed: var fresh := Field.raise(c); if fresh and Game.main.growth.whole("spade"): fresh.invuln = 5.5
		mutter()
		var m := Game.rank("mass"); if m > 0: for q in Field.corpses_in(global_position, 5.0 + 4.0 * m): var k: String = q.def.get("raise", ""); if k != "" and not q.def.get("boss", false) and Game.used() + int(Data.UNITS[k].cost) <= Game.command() and ess >= Field.raise_cost(k): ess -= Field.raise_cost(k); Field.raise(q))
func mutter() -> void:
	## a word for the dead, now and then
	var now := Time.get_ticks_msec(); if now < mutter_at or Game.step < 1 or Sfx.speaking() or Game.main == null: return
	var full := Game.used() >= Game.command() and randf() < .5; mutter_at = now + int(randf_range(22, 48) * 1000); Game.main.director.voice("full0" if full else "rise%d" % (randi() % 6))
func devour() -> void:
	var c := near_corpse; if c == null or c.def.get("boss", false) or hp >= Game.max_hp() * .99: return
	c.claimed = true; act("cast", 1.5); lock_t = .3; Fx.beam(c.global_position + Vector3(0, .3, 0), hand(), Color(1, .1, .1), .16, .7); Fx.blood(c.global_position + Vector3(0, .4, 0)); heal(Game.max_hp() * .24); Sfx.at("devour", c.global_position); c.vanish()
func flat(p: Vector3) -> float: return Vector2(p.x - global_position.x, p.z - global_position.z).length()
func can_raise(c: Unit) -> bool:
	var into: String = c.def.get("raise", ""); if into == "" or c.def.get("boss", false): return false
	return Game.used() + int(Data.UNITS[into].get("cost", 1)) <= Game.command() and ess >= Field.raise_cost(into)
func formation() -> void:
	Field.form = {"wings": "van", "van": "ring", "ring": "wings"}[Field.form]; Game.flags["form"] = Field.form; act("command", 1.4); Sfx.at("order", global_position, -8); Game.toast.emit({"wings": "They walk beside you", "van": "They go before you", "ring": "They close around you"}[Field.form], "")
func recall() -> void:
	## every servant claws up out of the ground beside you
	if recall_cd > 0: Game.toast.emit("The grave needs %d more seconds" % int(ceil(recall_cd)), "warn"); Sfx.ui("deny", -10); return
	recall_cd = 12.0; act("command", 1.3); Field.rally(); Fx.sigil(global_position, 7, .4, .6); Fx.shake(.15); Sfx.at("raise", global_position, -3); var i := 0
	for u in Field.allies(): u.target = null; u.think = .3; u.blink_to(global_position + Field.spot(i, facing).rotated(Vector3.UP, 0.0) * .8); i += 1
func order(o: String) -> void:
	act("command", 1.3); var p := global_position if o != "attack" else ground_aim(42); Field.tell(o, p, aim_unit if o == "attack" else null); Fx.ring(p, {"attack": 2.4, "hold": 3.0, "follow": 4.0}[o], {"attack": Color(1, .3, .2), "hold": Fx.VOID, "follow": Fx.SOUL}[o], .5); Sfx.at("order", global_position, -4)
	for u in Field.allies():
		if Field.who > 0 and u.squad != Field.who: continue
		u.think = 0; if o != "attack": u.target = null
func choose() -> void:
	## who hears the next order: all of them, the front, the back, or the quick ones
	var n := Field.ranks()
	for i in 4: Field.who = (Field.who + 1) % 4; if n[Field.who] > 0 or Field.who == 0: break
	for u in Field.allies(): if Field.who == 0 or u.squad == Field.who: u.puppet.fade("flash", .5, 0.0, .45)
	Sfx.ui("ui_click", -4); Game.toast.emit("Listening:  %s   (%d)" % [Field.RANKS[Field.who], n[Field.who]], "")

# ------------------------------------------------------------------- effects over time
func effects(dt: float) -> void:
	if hp < Game.max_hp() * .28 and not dead and control:
		beat -= dt
		if beat <= 0: beat = lerpf(.62, 1.1, hp / (Game.max_hp() * .28)); Sfx.ui("heart", -5)
	if storm_t > 0:
		storm_t -= dt; storm_tick -= dt; if bones: bones.rotation.y += dt * 7.0; bones.scale = Vector3.ONE * minf(1.0, storm_t * 2.0)
		if storm_tick <= 0:
			storm_tick = .35; var n := Field.harm(global_position, team, 6.5, 13.0 * Game.power() * (1 + .25 * (Game.rank("storm") - 1)), self, {"knock": 2.0, "nb": true}); Fx.bone(global_position + Vector3(randf_range(-4, 4), 1, randf_range(-4, 4)), 6)
			if n > 0 and Game.form("storm") == 1: heal(Game.max_hp() * .011 * mini(n, 6))
		if storm_t <= 0 and bones: bones.queue_free(); bones = null
	glow.light_energy = .5 + .1 * sin(Time.get_ticks_msec() * .004)
func _outward() -> void:
	## it does not break inward
	var k := thorn; thorn = 0; Fx.ring(global_position, 7, Fx.SOUL, .45); Fx.bone(global_position + Vector3.UP, 40); Sfx.at("bone_up", global_position, 2, 1.3); Fx.shake(.25); for i in 10: var a := i * TAU / 10; spike(World.I.ground(global_position + Vector3(sin(a), 0, cos(a)) * 2.6), a, .9, 2.4, .5)
	for u in Field.within(global_position, team, 6.5): u.take(38.0 * Game.power() * k, self, {"knock": 10.0, "nb": true}); if k > 1 and u is Unit and not u.def.get("boss", false): u.root_t = maxf(u.root_t, 2.0)
func crowned(on: bool) -> void:
	## all the way what you are becoming, for a little while
	puppet.create_tween().tween_property(puppet, "scale", Vector3.ONE * (1.22 if on else 1.0), .5); puppet.param("undeath", .85 if on else 0.0); puppet.param("rim", Color(Fx.VOID, .8) if on else Fx.rim(.14)); glow.light_color = Fx.VOID if on else Fx.SOUL.lightened(.15); glow.omni_range = 14 if on else 9
	if on and crown == null: crown = Fx.emitter({"n": 40, "loop": true, "pic": "flame", "col": Color(.62, .35, 1.0, .8), "col2": Color(.15, .9, .6, 0), "speed": .8, "size": .34, "grav": 1.8, "life": .9, "disc": .34, "disc_in": .24, "turb": .5}); add_child(crown); crown.position.y = 2.25; crown.emitting = true
	elif not on: puppet.position.y = 0.0; Fx.soul(global_position + Vector3.UP, 24, Fx.VOID); if crown: crown.queue_free(); crown = null
func swirl(par: Node3D = null) -> Node3D:
	if par == null and bones: bones.queue_free()
	var was := bones; bones = Node3D.new(); (par if par else self).add_child(bones); _whirl("fx_bone", 84, .62); _whirl("fx_rib", 20, .7); _whirl("fx_skull", 14, .28); var e := Fx.emitter({"n": 46, "loop": true, "pic": "wisp", "col": Color(Fx.SOUL, .6), "speed": .8, "size": .8, "grav": .7, "life": 1.2, "disc": 6.0, "disc_in": 2.5}); bones.add_child(e); e.emitting = true; var made := bones; if par: bones = was
	return made
func _whirl(n: String, k: int, s: float) -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = Mats.prop_mesh(n); mm.instance_count = k
	for i in k: var a := randf() * TAU; var r := randf_range(2.2, 6.4); mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(randf() + 1.0, -a, randf())).scaled(Vector3.ONE * s * randf_range(.6, 1.3)), Vector3(sin(a) * r, randf_range(.2, 3.6), cos(a) * r)))
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; bones.add_child(mi)
func spike(p: Vector3, yaw_: float, lean: float, h: float, t: float, par: Node3D = null) -> void:
	## a rib comes up out of the ground, curling toward yaw_
	var m := Mats.prop("fx_rib"); (par if par else Fx.where()).add_child(m); m.scale = Vector3(h * 1.15, h * 1.12, h * 1.15); m.position = p + Vector3(0, -h * 1.1, 0); m.rotation = Vector3(lean, yaw_, 0); var tw := m.create_tween(); tw.tween_property(m, "position:y", p.y - .12, .16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK); tw.tween_interval(t); tw.tween_property(m, "position:y", p.y - h * 1.2, .4); tw.tween_callback(m.queue_free)
static func spikes(p: Vector3, par: Node) -> void:
	## a handful of them, closing
	for i in 5: var a := i / 5.0 * TAU; var m := Mats.prop("fx_rib"); par.add_child(m); var h := randf_range(1.0, 1.5); m.scale = Vector3.ONE * h; m.global_position = p + Vector3(sin(a), -1.4, cos(a)) * Vector3(.7, 1, .7); m.rotation = Vector3(.25, a + PI, 0); var tw := m.create_tween(); tw.tween_property(m, "global_position:y", p.y - .1, .12); tw.tween_interval(.7); tw.tween_property(m, "global_position:y", p.y - 1.8, .35); tw.tween_callback(m.queue_free)
func cage(p: Vector3, r: float, t: float) -> void:
	for i in 24: var a := i / 24.0 * TAU; spike(World.I.ground(p + Vector3(sin(a), 0, cos(a)) * r), a + PI, .12, 2.9 + .5 * (i % 2), t)
	Fx.dust(p, r, 24); Fx.shake(.3); Fx.sigil(p, r, .3, t * .6); Fx.burst(p, {"n": 30, "pic": "wisp", "col": Color(Fx.SOUL, .7), "speed": 1.6, "size": .5, "grav": 1.8, "life": 1.5, "disc": r, "spread": 14.0, "ex": .3})
func ribs(r: float, t: float) -> void: for i in 8: var a := i / 8.0 * TAU; spike(Vector3(sin(a) * r, .3, cos(a) * r), a + PI, .1, 1.5, t, puppet)

func heal(a: float) -> void: if not dead: hp = minf(Game.max_hp(), hp + a)
func take(a: float, by: Node, o := {}) -> void:
	if invuln > 0 and slip > 0 and by is Unit and not dead and is_instance_valid(by) and by.team != team and (by is Boss or by.champ != "" or by.elite) and not o.get("dot", false): slipped(by)
	if away: Game.main.wyrm.take(a, by) if Game.main.wyrm.on else (Game.main.borrow.u.take(a / Game.max_hp() * Game.main.borrow.u.mhp * .8, by, o) if Game.main.borrow.on() and is_instance_valid(Game.main.borrow.u) else null); return
	if dead or invuln > 0 or not control and not bot.has("dir"): return
	if Game.main.deep.vow("glass"): a *= 2.0
	a *= randf_range(.92, 1.08) * (.88 if Game.path("bone") > 0 else 1.0) * (1.0 - Game.boon("ward")) * (1.0 - Game.main.growth.boon("ward")) * (1.0 - minf(.3 * Game.main.brew.mine("stone"), .5)); combat = 7.0
	if horse and a > Game.max_hp() * .06: dismount(true)
	if o.get("grab", 0.0) > 0 and lock_t < .1: lock_t = .75; Fx.dust(global_position)
	if by is Unit and is_instance_valid(by) and not o.get("dot", false):
		if Game.face("plate") and plate_cd <= 0: plate_cd = 15.0; Sfx.at("block", global_position, 0, .8); Fx.ring(global_position, 1.6, Color(.7, .7, .8), .4); return
		if Game.face("thorns"): by.take(a * .4 + 3.0 * Game.power(), self, {"nb": true})
	if shield > 0:
		if thorn > 0 and by is Unit and is_instance_valid(by) and not o.get("dot", false): by.take(a * .9 + 7.0 * Game.power(), self, {"nb": true})
		var s := minf(shield, a); shield -= s; a -= s; Fx.bone(global_position + Vector3.UP, 5); if a <= 0: return
	var dot: bool = o.get("dot", false); hp -= a; hurt = minf(1.0, hurt + a / Game.max_hp() * 4.0 + (.03 if dot else .15)); if not dot: Fx.shake(clampf(a / Game.max_hp() * 2.5, .12, .6)); if t_flash < Game.time: t_flash = Game.time + .55; puppet.fade("flash", .3, 0.0, .16)
	if not dot or randf() < .2: Sfx.at("hurt", global_position, -4)
	if by and is_instance_valid(by) and by is Node3D:
		var w: Vector3 = by.global_position - global_position
		if o.get("knock", 0.0) < 0.0 and w.length() > 3.0: dash_v = Vector3(w.x, 0, w.z).normalized() * 11.0; dash_t = .3; Sfx.at("hit_metal", global_position)
		if Game.hud: Game.hud.hurt_from(atan2(-w.x, -w.z), clampf(a / Game.max_hp() * 6.0, .35, 1.0))
		var rel := wrapf(atan2(-w.x, -w.z) - yaw, -PI, PI); kick += Vector2(-.02 * cos(rel), .03 * sin(rel)) * clampf(a / Game.max_hp() * 9.0, .4, 1.6)
		if a > Game.max_hp() * .16: Fx.stop(.05)
	if o.get("leech", 0.0) > 0 and is_instance_valid(by) and by.has_method("heal"): by.heal(a * o.leech)
	if a > Game.max_hp() * .16 and act_t <= 0: act("hit", 1.2)
	if hp > 0 and hp < Game.max_hp() * .35 and Game.path("bone") == 2 and ward_cd <= 0: ward_cd = 60.0; shield = Game.max_hp() * .55; shield_t = 12.0; ribs(1.0, 12.0); Fx.bone(global_position + Vector3.UP, 20); Sfx.at("bone_up", global_position); Game.toast.emit("The bones remember their duty", "soul")
	if hp <= 0:
		if Game.rank("embrace") > 0 and embrace_cd <= 0: embrace_cd = 120.0; hp = Game.max_hp() * .35; invuln = 2.0; Fx.pillar(global_position, Fx.SOUL, 12, 2, 1.4); Fx.ring(global_position, 10, Fx.SOUL, .7); Field.harm(global_position, team, 9, 40 * Game.power(), self, {"knock": 12.0}); Game.toast.emit("Death embraces you, and lets go", "soul"); Sfx.at("banshee", global_position, 2); return
		if Game.boon("again") > 0: Game.main.deep.gifts.erase("twice"); hp = Game.max_hp() * .5; invuln = 2.0; Fx.pillar(global_position, Fx.SOUL, 12, 2, 1.4); Fx.ring(global_position, 10, Fx.SOUL, .7); Game.toast.emit("That was the borrowed time", "soul"); Sfx.at("banshee", global_position, 1); return
		dismount(); killer = by; how = Game.main.hall.mode if dot and by is Boss else (by.last if by is Boss else ""); dead = true; hp = 0; drain_stop(); control = false; tree.active = false; puppet.play("death_back", 1.0, .1, true); Sfx.ui("player_death"); Game.deaths += 1; if Game.main: Game.main.fallen()
func slipped(by: Unit) -> void:
	## they had you, and then you were not there
	slip = 0.0; ess = minf(Game.max_ess(), ess + Game.max_ess() * .14); for k in cds: cds[k] -= 1.5
	Fx.slow(.3, .22); Sfx.at("blink", global_position, 0, 1.3); Fx.number(global_position + Vector3.UP * 2.3, "A near thing", Fx.SOUL, .9); Fx.soul(global_position + Vector3.UP, 16); Game.flags["near"] = int(Game.flags.get("near", 0)) + 1
	if by is Boss: by.sway(.3 if by.kind == "nan" else .13)
	if Game.main.wants_tips("tip_slip"): Game.main.hud.hint("You stepped out of it at the last moment. That gives you back essence and time, and puts them off balance.", 9)
func revive(p: Vector3) -> void: dead = false; hp = Game.max_hp(); ess = Game.max_ess(); global_position = World.I.ground(p); control = true; tree.active = true; puppet.current = ""; invuln = 2.5; hurt = 0; vel_now = Vector3.ZERO; puppet.fade("dissolve", 1.0, 0.0, 1.2)

func on_kill(u: Unit, by: Node) -> void:
	if Game.path("soul") == 2 and randf() < .25:
		var v := Field.nearest(u.global_position, team, 22.0, u)
		if v: Proj.fire("spirit", team, u.eye(), v.global_position + Vector3.UP, 13.0, 22.0 * Game.power(), self, {"home": v, "turn": 6.0}); Sfx.at("whisper", u.global_position, -8)
	var G: Growth = Game.main.growth; G.name_(u); if Field.frenzy > 0 and Game.form("frenzy") == 1 and Game.full("frenzy"): Field.frenzy = minf(Field.frenzy + .5, 20.0)
	Game.kills += 1; Game.gain(int(Data.xp_for(u.kind, u.lv) * u.worth * (1.0 + G.bonus()))); var n := int((3 + u.lv) * (1 + .25 * Game.rank("reap") + .1 * Game.nb("well")) * (12 if u.def.get("boss", false) else 1) * (3 if by is Unit and is_instance_valid(by) and "thief" in by.entry.get("calls", []) else 1)); Game.souls += n; ess = minf(Game.max_ess(), ess + 5 + 3 * Game.rank("reap") + (4 if Game.face("moth") else 0)); if Game.rank("harvest") > 0 and u.global_position.distance_to(global_position) < 25: heal(Game.max_hp() * .02 * Game.rank("harvest"))
	var s := MeshInstance3D.new(); var q := SphereMesh.new(); q.radius = .09; q.height = .18; q.radial_segments = 8; q.rings = 4; s.mesh = q; var mt := StandardMaterial3D.new(); mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mt.albedo_color = Color(.6, 3.0, 1.8); s.material_override = mt; Fx.where().add_child(s); s.global_position = u.eye(); var tr := Fx.emitter({"n": 16, "loop": true, "col": Fx.SOUL, "speed": .2, "size": .2, "grav": 0.0, "life": .5}); s.add_child(tr); tr.emitting = true
	var a := s.global_position; var tw := s.create_tween(); tw.tween_interval(.35); tw.tween_method(func(k: float): s.global_position = a.lerp(global_position + Vector3(0, 1.3, 0), k * k) + Vector3(0, sin(k * PI) * 1.6, 0), 0.0, 1.0, .75); tw.tween_callback(func(): Sfx.at("soul_in", global_position, -14); s.queue_free())

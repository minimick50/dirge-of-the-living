class_name Hud extends CanvasLayer
## Everything on screen during play, plus subtitles and letterbox for cutscenes.

var root := Control.new(); var play := Control.new(); var hp: ColorRect; var es: ColorRect; var hp_l: Label; var es_l: Label; var ghost := 1.0; var xpbar: ProgressBar; var lvl: Label; var slots := []; var army: HFlowContainer; var cmd: Label; var ord: Label; var q_j: Label; var q_t: Label; var q_o: Label; var q_d: Label; var comp: Control; var boss_box: VBoxContainer; var boss_x: Control; var boss_bar: ProgressBar; var boss_n: Label; var boss_t: Label; var foe_box: VBoxContainer; var foe_n: Label; var foe_b: ProgressBar; var prompt: RichTextLabel; var toasts: VBoxContainer; var title_n: Label; var title_s: Label; var title_r: Label; var title_box: VBoxContainer; var sub: Label; var sub_who: Label; var sub_box: PanelContainer; var bars := []; var black: ColorRect; var vig: ColorRect; var boss: Unit; var souls: Label; var army_sig := ""; var crossh: Control; var tip: PanelContainer; var tip_l: Label; var skip: Label; var sub_t := 0.0; var white: ColorRect
var letter := 0.0; var letter_to := 0.0
var flask: Dictionary; var flask_n: Label; var row: HBoxContainer
const KEYS := ["RMB", "2", "3", "4", "5"]

func essence() -> void: var m: ShaderMaterial = es.material; m.set_shader_parameter("col", Fx.SOUL.darkened(.12)); m.set_shader_parameter("col2", Fx.SOUL.darkened(.85))
func orb(c: Color, c2: Color) -> ColorRect: var r := ColorRect.new(); r.custom_minimum_size = Vector2(150, 150); r.size = Vector2(150, 150); var m := ShaderMaterial.new(); m.shader = load("res://shaders/orb.gdshader"); m.set_shader_parameter("col", c); m.set_shader_parameter("col2", c2); m.set_shader_parameter("noise_t", Mats.tex("noise")); r.material = m; r.mouse_filter = Control.MOUSE_FILTER_IGNORE; return r
func bar(col: Color, h := 10) -> ProgressBar: var b := ProgressBar.new(); b.show_percentage = false; b.custom_minimum_size.y = h; b.add_theme_stylebox_override("background", UI.box(Color(.02, .02, .025, .85), Color(.3, .26, .2), 1, 1, 0)); b.add_theme_stylebox_override("fill", UI.box(col, col.lightened(.2), 0, 1, 0)); b.max_value = 1.0; b.step = 0.0; b.mouse_filter = Control.MOUSE_FILTER_IGNORE; return b

func _ready() -> void:
	Game.hud = self; layer = 5; process_mode = Node.PROCESS_MODE_ALWAYS; add_child(root); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vig = ColorRect.new(); vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); vig.mouse_filter = Control.MOUSE_FILTER_IGNORE; var vm := ShaderMaterial.new(); vm.shader = load("res://shaders/vig.gdshader"); vm.set_shader_parameter("noise_t", Mats.tex("noise")); vig.material = vm; root.add_child(vig)
	root.add_child(play); play.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); play.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp = orb(Color(.72, .05, .05), Color(.2, .0, .015)); play.add_child(UI.anchor(hp, .5, 1, .5, 1, -470, -176, -320, -26)); hp_l = UI.label("", 21, Color(1, .92, .88), "Cinzel", 700); hp_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; play.add_child(UI.anchor(hp_l, .5, 1, .5, 1, -470, -116, -320, -86))
	es = orb(Color(.12, .85, .55), Color(.01, .16, .13)); play.add_child(UI.anchor(es, .5, 1, .5, 1, 320, -176, 470, -26)); es_l = UI.label("", 21, Color(.9, 1, .95), "Cinzel", 700); es_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; play.add_child(UI.anchor(es_l, .5, 1, .5, 1, 320, -116, 470, -86))
	var ab := HBoxContainer.new(); row = ab; ab.alignment = BoxContainer.ALIGNMENT_CENTER; ab.add_theme_constant_override("separation", 9); play.add_child(UI.anchor(ab, .5, 1, .5, 1, -310, -118, 310, -40)); slots.append(_slot(ab, "LMB", "sk_bolt"))
	for i in 5: slots.append(_slot(ab, KEYS[i], ""))
	slots.append(_slot(ab, "E", "sk_raise")); flask = _slot(ab, "V", ""); flask_n = UI.label("", 20, Color.WHITE, "Cinzel", 700); flask_n.position = Vector2(42, 36); flask.icon.add_child(flask_n)
	xpbar = bar(Color(.55, .42, .2), 7); play.add_child(UI.anchor(xpbar, .5, 1, .5, 1, -300, -30, 300, -23)); lvl = UI.label("1", 17, UI.GOLD, "Cinzel", 700); lvl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; play.add_child(UI.anchor(lvl, .5, 1, .5, 1, -300, -24, 300, -2))
	var al := VBoxContainer.new(); al.alignment = BoxContainer.ALIGNMENT_END; al.grow_vertical = Control.GROW_DIRECTION_BEGIN; play.add_child(UI.anchor(al, 0, 1, 0, 1, 28, -190, 474, -26)); var ah := HBoxContainer.new(); ah.add_theme_constant_override("separation", 12); al.add_child(ah); cmd = UI.label("", 22, UI.SOUL, "Cinzel", 700); ah.add_child(cmd); ord = UI.label("", 19, UI.DIM); ah.add_child(ord); army = HFlowContainer.new(); army.alignment = FlowContainer.ALIGNMENT_BEGIN; army.add_theme_constant_override("h_separation", 6); army.add_theme_constant_override("v_separation", 6); al.add_child(army)
	souls = UI.label("", 20, UI.SOUL, "Cinzel", 600); souls.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; play.add_child(UI.anchor(souls, 1, 1, 1, 1, -330, -52, -28, -24))
	var qb := VBoxContainer.new(); play.add_child(UI.anchor(qb, 1, 0, 1, 0, -430, 34, -30, 250)); q_t = UI.label("", 23, UI.GOLD, "Cinzel", 600); q_o = UI.label("", 21); q_d = UI.label("", 18, UI.SOUL); q_j = UI.label("", 17, UI.DIM); for l in [q_t, q_o, q_d, q_j]: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; qb.add_child(l)
	play.add_child(UI.anchor(meter, .5, 1, .5, 1, -230, -238, 230, -134)); comp = Control.new(); comp.mouse_filter = Control.MOUSE_FILTER_IGNORE; comp.draw.connect(_compass); play.add_child(UI.anchor(comp, .5, 0, .5, 0, -330, 16, 330, 62)); crossh = Control.new(); crossh.mouse_filter = Control.MOUSE_FILTER_IGNORE; crossh.draw.connect(_cross); play.add_child(UI.anchor(crossh, .5, .5, .5, .5, -20, -20, 20, 20))
	boss_box = VBoxContainer.new(); play.add_child(UI.anchor(boss_box, .5, 0, .5, 0, -380, 74, 380, 170)); boss_n = UI.label("", 29, Color(1, .86, .62), "Cinzel", 700); boss_t = UI.label("", 20, UI.DIM, "CormorantGaramond-Italic"); boss_bar = bar(Color(.68, .1, .06), 15); for c in [boss_n, boss_t]: c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_bar.draw.connect(_notches); boss_x = Control.new(); boss_x.custom_minimum_size.y = 11; boss_x.mouse_filter = Control.MOUSE_FILTER_IGNORE; boss_x.draw.connect(_footing); boss_box.add_theme_constant_override("separation", 3)
	boss_box.add_child(boss_n); boss_box.add_child(boss_bar); boss_box.add_child(boss_x); boss_box.add_child(boss_t); boss_box.visible = false
	foe_box = VBoxContainer.new(); play.add_child(UI.anchor(foe_box, .5, 0, .5, 0, -170, 72, 170, 120)); foe_n = UI.label("", 20); foe_n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; foe_b = bar(Color(.62, .12, .08), 6); foe_box.add_child(foe_n); foe_box.add_child(foe_b)
	prompt = RichTextLabel.new(); prompt.bbcode_enabled = true; prompt.fit_content = true; prompt.scroll_active = false; prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE; prompt.add_theme_font_override("normal_font", UI.font("CormorantGaramond", 600)); prompt.add_theme_font_override("bold_font", UI.font("Cinzel", 700)); UI.sized(prompt, {"normal_font_size": 24, "bold_font_size": 21}); prompt.add_theme_constant_override("outline_size", 6); prompt.add_theme_color_override("font_outline_color", Color(0, 0, 0, .8)); play.add_child(UI.anchor(prompt, .5, 1, .5, 1, -420, -262, 420, -180))
	toasts = VBoxContainer.new(); toasts.alignment = BoxContainer.ALIGNMENT_END; play.add_child(UI.anchor(toasts, 0, 1, 0, 1, 28, -405, 860, -200)); toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_box = VBoxContainer.new(); root.add_child(UI.anchor(title_box, .5, .5, .5, .5, -600, -330, 600, -140)); title_r = UI.label("", 20, UI.DIM, "CormorantGaramond-Italic"); title_n = UI.label("", 66, Color(.95, .9, .78), "Cinzel", 500); title_s = UI.label("", 24, UI.GOLD, "CormorantGaramond-Italic"); for l in [title_r, title_n, title_s]: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; title_box.add_child(l)
	title_box.modulate.a = 0
	for i in 2: var b := ColorRect.new(); b.color = Color.BLACK; b.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(b); b.anchor_right = 1; b.anchor_top = float(i); b.anchor_bottom = float(i); bars.append(b)
	black = ColorRect.new(); black.color = Color(0, 0, 0, 0); black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); black.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(black); white = black.duplicate(); white.color = Color(1, 1, 1, 0); root.add_child(white)
	sub_box = UI.panel(UI.box(Color(0, 0, 0, .0), Color(0, 0, 0, 0), 0, 0, 6)); sub_box.mouse_filter = Control.MOUSE_FILTER_IGNORE; (sub_box.get_theme_stylebox("panel") as StyleBoxFlat).shadow_size = 0; root.add_child(UI.anchor(sub_box, .5, 1, .5, 1, -640, -168, 640, -30)); var sv := VBoxContainer.new(); sv.alignment = BoxContainer.ALIGNMENT_CENTER; sub_box.add_child(sv); sub_who = UI.label("", 19, UI.GOLD, "Cinzel", 600); sub = UI.label("", 29); for l in [sub_who, sub]: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; sv.add_child(l)
	for l in [sub, sub_who, q_t, q_o, q_d, q_j, souls, cmd, lvl, foe_n, boss_n, boss_t]: edge(l)
	lvl.remove_meta("fs")  # there is only so much room under the bar
	sub_box.visible = false; skip = UI.label("Hold Space to skip", 18, UI.DIM); root.add_child(UI.anchor(skip, 1, 0, 1, 0, -220, 24, -24, 50)); skip.visible = false
	tip = UI.panel(UI.box(Color(.03, .045, .045, .92), Color(.35, .75, .58), 1, 3, 14)); root.add_child(UI.anchor(tip, 0, .5, 0, .5, 30, -60, 420, 60)); tip_l = UI.label("", 22); tip_l.custom_minimum_size.x = 380; tip_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; tip.add_child(tip_l); tip.visible = false; tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Game.toast.connect(toast); Game.changed.connect(refresh); refresh()

func _slot(par: Control, key: String, ic: String) -> Dictionary:
	var v := Control.new(); v.custom_minimum_size = Vector2(66, 78); par.add_child(v); var p := UI.panel(UI.box(Color(.03, .03, .04, .92), Color(.4, .35, .26), 1, 3, 3)); p.position = Vector2(0, 0); p.size = Vector2(66, 66); v.add_child(p); p.mouse_filter = Control.MOUSE_FILTER_IGNORE; var t := UI.icon(ic, 60); p.add_child(t); var c := ColorRect.new(); c.mouse_filter = Control.MOUSE_FILTER_IGNORE; var m := ShaderMaterial.new(); m.shader = load("res://shaders/cool.gdshader"); c.material = m; p.add_child(c); var k := UI.label(key, 15, UI.GOLD, "Cinzel", 700); k.position = Vector2(0, 61); k.size = Vector2(66, 18); k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(k); return {"icon": t, "cool": m, "box": p}
var meter := Meter.new(); var feed: Label; var feed_n := 0; var feed_t := 0.0; var lit: VBoxContainer; var lit_n: Label; var lit_b: ProgressBar; var lit_s: Label
func fed(n: int) -> void:
	## what you have just learnt, added up while it keeps coming
	feed_n = n if feed_t <= 0 else feed_n + n; feed_t = 1.7
func _growing(dt: float) -> void:
	if feed == null:
		feed = UI.label("", 17, Color(.95, .8, .5), "Cinzel", 700); feed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; play.add_child(UI.anchor(feed, .5, 1, .5, 1, 60, -24, 300, -2))
		lit = VBoxContainer.new(); play.add_child(UI.anchor(lit, 1, .5, 1, .5, -270, -60, -30, 40)); lit.add_theme_constant_override("separation", 2); lit_n = UI.label("", 44, UI.SOUL, "Cinzel", 600); lit_s = UI.label("", 19, UI.DIM, "CormorantGaramond-Italic"); lit_b = bar(UI.SOUL, 4); for l in [lit_n, lit_s]: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		lit.add_child(lit_n); lit.add_child(lit_b); lit.add_child(lit_s)
	feed_t -= dt; feed.text = "+%d" % feed_n; feed.modulate.a = clampf(feed_t * 2.0, 0, 1); var G: Growth = Game.main.growth if Game.main else null; lit.visible = G != null and G.chain >= 3
	if lit.visible: lit_n.text = str(G.chain); lit_b.value = G.chain_t / Growth.CHAIN; lit_s.text = "the litany    +%d%% experience" % int(G.bonus() * 100)
func _owed() -> String:
	## anything that is waiting for you in the book
	if Game.main == null or Game.main.growth == null or Game.main.toil == null or Game.main.state != "play": return ""
	var G: Growth = Game.main.growth; var n := G.spare(); var o := "    +%d star%s" % [n, "" if n == 1 else "s"] if n > 0 and Game.has("st_told") else ""; if Game.yp > 0: o += "    +%d year%s" % [Game.yp, "" if Game.yp == 1 else "s"]
	if Data.PR.keys().any(func(s): return Game.rank(s) > 0 and Game.circle(s) >= 2 and Game.form(s) == 0): o += "    a spell is listening"
	return o
func refresh() -> void:
	for i in 5: var s: String = Game.bar[i]; slots[i + 1].icon.texture = load("res://assets/icons/sk_%s.png" % s) if s != "" else null
	if Game.main and Game.main.brew: var q: String = Game.main.brew.ready_(); flask.icon.texture = load("res://assets/icons/br_%s.png" % Game.main.brew.parts(q)[0]) if q != "" else null; flask_n.text = str(int(Game.main.brew.belt()[q])) if q != "" else ""; flask.icon.modulate = Brew.TINT[Game.main.brew.parts(q)[1]] if q != "" else Color.WHITE
	xpbar.value = float(Game.xp) / Data.need(Game.level); lvl.text = "Necromancer level %d%s%s" % [Game.level, "    +%d skill" % Game.points if Game.points > 0 else "", _owed()]; souls.text = "%d souls" % Game.souls
	var c := {}; for e in Game.roster: c[e.kind] = c.get(e.kind, 0) + 1
	for l in Game.lt_on: c[l] = 1
	var sig := str(c); if sig == army_sig: return
	army_sig = sig; UI.clear(army)
	for k in c: var b := Control.new(); b.custom_minimum_size = Vector2(50, 50); army.add_child(b); b.set_meta("rank", Field.rank_of(Data.UNITS[k])); var t := UI.icon("un_" + k, 50); t.size = Vector2(50, 50); b.add_child(t); if c[k] > 1: var n := UI.label(str(c[k]), 20, Color.WHITE, "Cinzel", 700); n.position = Vector2(30, 24); b.add_child(n)

func _orders() -> void:
	var W := {"follow": "following", "attack": "attacking", "hold": "holding ground"}; var n := Field.ranks(); var L := []
	for g in 3: if n[g + 1] > 0: L.append([["front", "back", "runners"][g], W[Field.orders[g].o]])
	if L.all(func(q): return q[1] == L[0][1]): ord.text = "following" if L.is_empty() else L[0][1]
	else: ord.text = "     ".join(L.map(func(q): return "%s %s" % [q[0], (q[1] as String).trim_suffix(" ground")]))
	for b in army.get_children(): b.modulate.a = 1.0 if Field.who == 0 or b.get_meta("rank", 0) == Field.who else .3
func _process(dt: float) -> void:
	letter = lerpf(letter, letter_to, 1.0 - exp(-dt * 5.0)); var H := root.size.y * .115 * letter; bars[0].offset_bottom = H; bars[1].offset_top = -H
	if sub_t > 0: sub_t -= dt; if sub_t <= 0: sub_box.visible = false
	var tb := minf(-200.0 if not sub_box.visible or letter_to > .5 else -410.0, -44.0 - cmd.get_parent().size.y - army.size.y); toasts.offset_bottom = lerpf(toasts.offset_bottom, tb, 1.0 - exp(-dt * 14.0)); toasts.offset_top = toasts.offset_bottom - 205.0  # nobody talks over anybody
	var p: Player = Game.player as Player; if p == null: return
	mark -= dt; _growing(dt)
	for h in hurts: h[1] -= dt * 1.3
	hurts = hurts.filter(func(h): return h[1] > 0)
	var mh := Game.max_hp(); var k := clampf(p.hp / mh, 0, 1); ghost = maxf(k, ghost - dt * .35); (hp.material as ShaderMaterial).set_shader_parameter("level", k); (hp.material as ShaderMaterial).set_shader_parameter("ghost", ghost); (hp.material as ShaderMaterial).set_shader_parameter("shield", clampf(p.shield / mh * 2.0, 0, 1)); (es.material as ShaderMaterial).set_shader_parameter("level", p.ess / Game.max_ess()); (es.material as ShaderMaterial).set_shader_parameter("ghost", 0.0); hp_l.text = str(int(ceil(p.hp))); es_l.text = str(int(p.ess)); (vig.material as ShaderMaterial).set_shader_parameter("hurt", p.hurt); (vig.material as ShaderMaterial).set_shader_parameter("low", clampf((.3 - k) * 4, 0, 1) if not p.dead else 0.0)
	for i in 5: var s: String = Game.bar[i]; var m: ShaderMaterial = slots[i + 1].cool; if s != "": var cd: float = Data.SKILLS[s].cd * Game.cdr(); m.set_shader_parameter("k", clampf(p.cds.get(s, 0.0) / cd, 0, 1)); m.set_shader_parameter("dry", 1.0 if p.ess < Data.SKILLS[s].cost else 0.0)
	cmd.text = "%d / %d" % [Game.used(), Game.command()]; _orders(); _prompt(p); comp.queue_redraw(); crossh.queue_redraw()
	if boss and is_instance_valid(boss) and not boss.dead: boss_box.visible = true; boss_bar.value = boss.hp / boss.mhp; boss_bar.queue_redraw(); boss_x.queue_redraw()
	elif Game.main and Game.main.stay and Game.main.stay.on == 4: boss = null; boss_box.visible = true; boss_bar.value = Game.main.stay.warm(); boss_n.text = "One of Hester's loaves"; boss_t.text = "Still warm" if boss_bar.value > .5 else ("Cooling" if boss_bar.value > .2 else "Nearly cold")
	elif Game.main and Game.main.battle and Game.main.battle.st in [Battle.JOINED, Battle.RESERVE]: var q: Battle = Game.main.battle; var n := q.foes().size(); var m: bool = is_instance_valid(q.marshal) and not q.marshal.dead; boss = null; boss_box.visible = true; boss_bar.value = clampf(q.marshal.hp / q.marshal.mhp if m else float(n) / q.full, 0, 1); boss_n.text = "Marshal Oda Renn" if m else "The Dawn Gate"; boss_t.text = "and %d more on their feet" % (n - 1) if m else "%d on their feet" % n
	elif Game.main and Game.main.sky and not Game.main.sky.bar().is_empty(): var q: Array = Game.main.sky.bar(); boss = null; boss_box.visible = true; boss_bar.value = q[0]; boss_n.text = q[1]; boss_t.text = q[2]
	elif Game.main and Game.main.raid and not Game.main.raid.on.is_empty(): var q: Raid = Game.main.raid; boss = null; boss_box.visible = true; boss_bar.value = clampf(q.on.t / Raid.RELIEF, 0, 1); boss_n.text = Data.RAIDS[q.on.i][1]; boss_t.text = "%d of %d roofs      %s" % [q.burnt(), Raid.NEED, "They are here" if q.on.relief else "Relief in %d:%02d" % [int(q.on.t) / 60, int(q.on.t) % 60]]
	elif Game.main and Game.main.necro and not Game.main.necro.siege.is_empty(): var s: Dictionary = Game.main.necro.siege; boss = null; boss_box.visible = true; boss_bar.value = s.hp / 100.0; boss_n.text = "The Altar"; boss_t.text = "Wave %d in %d" % [s.wave + 1, int(ceil(s.rest))] if s.rest > 0 else "Wave %d      %d left" % [s.wave, Game.main.necro.foes().size()]
	else: boss_box.visible = false; boss = null
	var u: Unit = p.aim_unit if p.aim_unit is Unit and is_instance_valid(p.aim_unit) else null; foe_box.visible = u != null and u != boss and not boss_box.visible
	if foe_box.visible: foe_n.text = "%s   -   %s, level %d" % [u.person.get("name", u.def.n), u.def.n if u.champ == "" else Data.TRAITS[u.trait_][0] + " champion", u.lv]; foe_b.value = u.hp / u.mhp
	if Game.main and Game.main.quest: var q: Dictionary = Game.main.quest.current(); q_t.text = q.get("title", ""); q_o.text = q.get("text", ""); q_d.text = q.get("dist", ""); var J: Array = Game.main.necro.jobs(); q_j.text = "\n".join(J.map(func(j): return "%s   %d / %d" % [j.x, int(j.h), int(j.n)])); if Game.main.deep.on: q_t.text = Game.main.deep.title(); q_o.text = Game.main.deep.objective(); q_d.text = ""; q_j.text = "\n".join(Game.main.deep.gifts.map(func(g): return Data.GIFTS[g][0]))
	if Game.main and Game.main.village and Game.main.village.on >= 0: q_t.text = Game.main.village.P(Game.main.village.on).n; q_o.text = Game.main.village.objective(); q_d.text = ""; q_j.text = ""
	if Game.main and Game.main.stay and Game.main.stay.on >= 0: q_t.text = Game.main.stay.title(); q_o.text = Game.main.stay.objective(); q_d.text = ""

func _prompt(p: Player) -> void:
	var t := ""
	if p.at_game and not p.at_game.free_: pass
	elif not p.near.is_empty(): t = "[center][b][color=#73ffb8]E[/color][/b]   %s[/center]" % p.near.text.call() if p.near.text is Callable else "[center][b][color=#73ffb8]E[/color][/b]   %s[/center]" % p.near.text
	elif p.near_corpse and is_instance_valid(p.near_corpse) and p.near_corpse.def.has("raise") and not p.near_corpse.def.get("boss", false):
		var c: Unit = p.near_corpse; var into: Dictionary = Data.UNITS[c.def["raise"]]; var nm: String = c.person.get("name", ""); t = "[center][b][color=#73ffb8]E[/color][/b]   Raise %s as a %s   [color=#7a9]%d essence, %d command[/color]" % [nm, into.n, int(Field.raise_cost(c.def["raise"])), into.cost]
		if Game.used() + int(into.cost) > Game.command(): t = "[center][color=#ff8a70]Your command is full[/color]   (%d of %d).   Release a servant in the Grimoire, Tab" % [Game.used(), Game.command()]
		elif c.champ != "": t += "   [color=#ffd27a]a champion[/color]"
		if p.hp < Game.max_hp() * .97: t += "      [b][color=#ff8a70]X[/color][/b]   Devour"
		t += "\n[color=#ada592][font_size=20]%s %s.[/font_size][/color][/center]" % [nm, c.person.get("epi", "")]
	if t == "" and Game.main: t = Game.main.wyrm.prompt() if Game.main.wyrm.on else Game.main.borrow.prompt()
	if prompt.text != t: prompt.text = t
var hurts: Array = []; var mark := 0.0; var mark_kill := false; var mark_crit := false
func hit_mark(kill: bool, crit: bool) -> void: mark = .28 if kill else .16; mark_kill = kill; mark_crit = crit
func hurt_from(a: float, k: float) -> void:
	hurts = hurts.filter(func(h): return absf(wrapf(h[0] - a, -PI, PI)) > .3); hurts.append([a, 1.0, k])
func _notches() -> void:
	## where one act ends and the next begins, and whether any of this is hurting them
	if not boss is Boss or not is_instance_valid(boss): return
	var w := boss_bar.size.x; var h := boss_bar.size.y; for g in Boss.GATE: boss_bar.draw_rect(Rect2(w * g - 1.5, -3, 3, h + 6), Color(.95, .82, .5))
	if boss.shell < .9: boss_bar.draw_rect(Rect2(0, 0, w * boss_bar.value, h), Color(.62, .66, .72, .75))
	elif boss.reel > 0: boss_bar.draw_rect(Rect2(0, 0, w * boss_bar.value, h), Color(1, .75, .3, .28 + .2 * sin(Time.get_ticks_msec() * .012)))
func _footing() -> void:
	## how near they are to going down; or how long until they are up; or how much more it takes to stop them
	if not boss is Boss or not is_instance_valid(boss): return
	var w := boss_x.size.x; var L := w * .62; var x := (w - L) * .5; var b: Boss = boss; var k := b.sway_; var c := Color(.95, .74, .32)
	if b.brk > 0: k = b.brk / b.brk0; c = Color(1, .32, .16)
	elif b.reel > 0: k = clampf(b.reel / 4.8, 0, 1); c = Color(1, .9, .6)
	boss_x.draw_rect(Rect2(x - 1, 1, L + 2, 8), Color(.02, .02, .025, .85)); boss_x.draw_rect(Rect2(x, 2, L * clampf(k, 0, 1), 6), c)
	if b.brk > 0: boss_x.draw_rect(Rect2(x - 1, 1, L + 2, 8), Color(1, .55, .35, .5 + .5 * sin(Time.get_ticks_msec() * .02)), false, 2.0)
func _cross() -> void:
	if Game.player and Game.player.at_game and Game.player.at_game.has_method("look"): return
	var o := Vector2(20, 20); var c := UI.SOUL if Game.player and Game.player.aim_unit else Color(1, 1, 1, .6); crossh.draw_arc(o, 5, 0, TAU, 20, c, 1.6, true); crossh.draw_circle(o, 1.4, c)
	if mark > 0:
		var m := Color(1, .25, .15) if mark_kill else (Color(1, .82, .3) if mark_crit else Color(1, 1, 1, .85)); m.a *= clampf(mark * 9.0, 0, 1); var s := 13.0 if mark_kill else 10.0
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]: crossh.draw_line(o + d * s * .5, o + d * s, m, 2.6 if mark_kill else 1.8, true)
	for h in hurts:
		var a: float = wrapf(h[0] - Game.player.yaw, -PI, PI); var q := -PI / 2 - a; crossh.draw_arc(o, 118, q - .3, q + .3, 14, Color(.9, .06, .03, h[1] * h[2]), 13.0 * h[1], true)
func _compass() -> void:
	var p: Player = Game.player; var w := comp.size.x; comp.draw_rect(Rect2(0, 8, w, 1), Color(.6, .5, .35, .5)); comp.draw_rect(Rect2(0, 33, w, 1), Color(.6, .5, .35, .5)); var f := UI.font("Cinzel", 600)
	var at := func(a: float) -> float: var d := wrapf(a - p.yaw, -PI, PI); return -1.0 if absf(d) > 1.25 else w * .5 - d / 1.25 * w * .5
	for q in [["N", 0.0], ["W", PI * .5], ["S", PI], ["E", -PI * .5], ["NW", PI * .25], ["SW", PI * .75], ["SE", -PI * .75], ["NE", -PI * .25]]: var x: float = at.call(q[1]); if x >= 0: comp.draw_string(f, Vector2(x - 15, 28), q[0], HORIZONTAL_ALIGNMENT_CENTER, 30, 19 if q[0].length() == 1 else 13, Color(.9, .84, .7, 1.0 - absf(x / w - .5) * 1.6))
	if Game.main == null: return
	for m in Game.main.markers(): var d: Vector3 = m.pos - p.global_position; var x: float = at.call(atan2(-d.x, -d.z)); if x >= 0: var c: Color = m.col; var s: float = m.get("s", 6.0); comp.draw_colored_polygon(PackedVector2Array([Vector2(x, 21 - s), Vector2(x + s, 21), Vector2(x, 21 + s), Vector2(x - s, 21)]), c)

# ------------------------------------------------------------------- messages
func toast(t: String, kind := "") -> void: _say(t, kind)
func _say(t: String, kind: String) -> Label:
	var c: Color = {"warn": Color(.95, .62, .42), "soul": UI.SOUL, "quest": UI.GOLD}.get(kind, UI.INK); if kind.begins_with("item"): c = Data.QCOL[int(kind.trim_prefix("item"))]; t = "Found:  " + t
	var l := UI.label(t, 24, c); edge(l); toasts.add_child(l); if toasts.get_child_count() > 4: toasts.get_child(0).queue_free()
	l.modulate.a = 0; _stay(l); return l
func _stay(l: Label) -> void:
	if l.has_meta("tw"): (l.get_meta("tw") as Tween).kill()
	var tw := l.create_tween(); l.set_meta("tw", tw); tw.tween_property(l, "modulate:a", 1.0, .2); tw.tween_interval(3.2); tw.tween_property(l, "modulate:a", 0.0, .6); tw.tween_callback(l.queue_free)
var lots := {}  # what several of them have done lately: the line that says so, and their names
func several(what: String, who: String, one: String, many: String, kind := "") -> void:
	## the same news of one after another is one piece of news
	var q: Array = lots.get(what, []); if q.is_empty() or not is_instance_valid(q[0]) or (q[0] as Label).is_queued_for_deletion(): lots[what] = [_say(one % who, kind), [who]]; return
	var L: Array = q[1]; L.append(who); q[0].text = many % ("%s and %s" % L if L.size() == 2 else "%s, %s and %d more" % [L[0], L[1], L.size() - 2]); _stay(q[0])
func level_up() -> void: banner("Level %d" % Game.level, "Your power grows", ("You have %d skill point%s   -   press Tab" % [Game.points, "" if Game.points == 1 else "s"]) if Game.points > 0 else "", 2.6)
var title_tw: Tween
func banner(n: String, r := "", s := "", t := 3.4) -> void:
	title_n.text = n; title_r.text = r; title_s.text = s; if title_tw: title_tw.kill()
	title_tw = create_tween(); title_tw.tween_property(title_box, "modulate:a", 1.0, .8); title_tw.tween_interval(t); title_tw.tween_property(title_box, "modulate:a", 0.0, 1.2)
func bow() -> void:
	## somebody has the stage: whatever was being announced goes
	if title_tw: title_tw.kill()
	title_tw = create_tween(); title_tw.tween_property(title_box, "modulate:a", 0.0, .3)
func hint(t: String, secs := 9.0) -> void:
	tip_l.text = t; tip.visible = true; tip.modulate.a = 0; UI.anchor(tip, 0, .5, 0, .5, 30, -120, 440, -60); var tw := create_tween(); tw.tween_property(tip, "modulate:a", 1.0, .3); tw.tween_interval(secs); tw.tween_property(tip, "modulate:a", 0.0, .6); tw.tween_callback(func(): if tip.modulate.a < .05: tip.visible = false)
func edge(l: Label) -> void: l.add_theme_constant_override("outline_size", 8); l.add_theme_color_override("font_outline_color", Color(.01, .012, .015, .78))  # so that it can be read over anything
func subtitle(who: String, t: String, secs: float) -> void:
	if not Settings.subtitles: return
	sub_who.text = who; sub.text = t; sub_box.visible = true; sub_t = secs; UI.anchor(sub_box, .5, 1, .5, 1, -640, -134 if letter_to > .5 else -400, 640, -4 if letter_to > .5 else -280)
func shout(u: Node3D, t: String) -> void:
	var l := Label3D.new(); l.text = t; l.font = UI.font("CormorantGaramond", 700); l.font_size = 46; l.outline_size = 12; l.pixel_size = .005; l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true; l.modulate = Color(1, .93, .8); u.add_child(l); l.position.y = 2.35; var tw := l.create_tween(); tw.tween_interval(2.2); tw.tween_property(l, "modulate:a", 0.0, .5); tw.tween_callback(l.queue_free)
func fade(a: float, t := 1.0) -> Tween: var tw := create_tween(); tw.tween_property(black, "color:a", a, t); return tw
func flash(t := .8) -> void: white.color.a = .9; create_tween().tween_property(white, "color:a", 0.0, t)
func cinema(on: bool) -> void: letter_to = 1.0 if on else 0.0; play.visible = not on; skip.visible = on; tip.visible = tip.visible and not on

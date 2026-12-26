class_name Menu extends CanvasLayer
## Title, grimoire, map, altar, settings, choices, credits.

signal picked(i: int)
var root := Control.new(); var shade: ColorRect; var page := ""; var diff := 1; var travel_ok := false; var held := ""; var body: Control; var open := false; var tip: PanelContainer; var tip_l: RichTextLabel

func _ready() -> void: layer = 10; process_mode = Node.PROCESS_MODE_ALWAYS; add_child(root); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE
func _reset(dim := .72) -> void:
	UI.clear(root); shade = ColorRect.new(); shade.color = Color(.01, .012, .016, dim); shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.add_child(shade); tip = null
func _pause(on: bool) -> void:
	open = on; get_tree().paused = on
	if Game.main: Game.main.capture(not on and Game.main.state == "play")
func close() -> void:
	UI.clear(root); page = ""; _pause(false); if Game.main: Game.main.shut = Engine.get_process_frames()
	if Game.player: Game.player.control = Game.main.state == "play" and not Game.director.on and not Game.main.dying
const PAGES := [["skills", "Skills"], ["horde", "Horde"], ["relics", "Relics"], ["journal", "Journal"], ["sky", "Sky"], ["lands", "Lands"], ["people", "People"], ["home", "Home"], ["deeds", "Deeds"], ["map", "Map"]]
func _turn(e: InputEvent) -> int:
	## the shoulders of a gamepad turn the pages, and so do Q and E
	if e is InputEventJoypadButton and e.pressed: return int(e.button_index == JOY_BUTTON_RIGHT_SHOULDER) - int(e.button_index == JOY_BUTTON_LEFT_SHOULDER)
	if e is InputEventKey and e.pressed and not e.echo: return int(e.physical_keycode == KEY_E) - int(e.physical_keycode == KEY_Q)
	return 0
func _process(dt: float) -> void:
	## the right stick moves whatever is longer than the page: the list you are in, or the first there is
	if not open or page == "map" or not is_instance_valid(body) or not body.is_inside_tree(): return
	var y := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y); if absf(y) < .2: return
	var at := root.get_viewport().gui_get_focus_owner(); var S := _lists(); if S.is_empty(): return
	var mine: Array = S.filter(func(s): return at != null and s.is_ancestor_of(at)); push += y * dt * 1300.0; var n := int(push); push -= n; (mine if not mine.is_empty() else S)[0].scroll_vertical += n
func _input(e: InputEvent) -> void:
	if not open or page in ["title", "choice", "load", ""]: return
	var go := _turn(e); var here := PAGES.find_custom(func(q): return q[0] == page)
	if go != 0 and here >= 0 and dice.is_empty(): get_viewport().set_input_as_handled(); book(PAGES[posmod(here + go, PAGES.size())][0], travel_ok); return
	if e.is_action_pressed("menu") or (page in ["skills", "horde", "relics", "journal", "sky", "lands", "people", "home", "deeds", "map", "calling"] and (e.is_action_pressed("book") or (page == "map" and e.is_action_pressed("map")) or (page == "journal" and e.is_action_pressed("journal")))): get_viewport().set_input_as_handled(); Sfx.ui("page", -8); close()

func loading(on: bool) -> void:
	UI.clear(root); page = "load" if on else ""
	if on: _reset(1.0); var v := VBoxContainer.new(); v.alignment = BoxContainer.ALIGNMENT_CENTER; v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.add_child(v); for q in [["Bring Out the Dead", 60, UI.INK, "Cinzel"], ["Digging...", 26, UI.DIM, "CormorantGaramond-Italic"]]: var l := UI.label(q[0], q[1], q[2], q[3]); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l)

func title() -> void:
	_reset(0.0); page = "title"; open = true; Game.main.capture(false); shade.mouse_filter = Control.MOUSE_FILTER_IGNORE; var g := TextureRect.new(); var gr := Gradient.new(); gr.set_color(0, Color(0, 0, 0, .62)); gr.set_color(1, Color(0, 0, 0, 0)); gr.add_point(.45, Color(0, 0, 0, .44)); var gt := GradientTexture2D.new(); gt.gradient = gr; g.texture = gt; g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; g.stretch_mode = TextureRect.STRETCH_SCALE; root.add_child(UI.anchor(g, 0, 0, .55, 1)); g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 13); root.add_child(UI.anchor(v, 0, .5, 0, .5, 110, -330, 640, 330)); v.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_child(UI.label("BRING OUT", 84, Color(.93, .88, .76), "Cinzel", 500)); v.add_child(UI.label("THE DEAD", 62, UI.GOLD, "Cinzel", 500)); v.add_child(UI.label("They burned you. They buried you. They were happy.", 25, UI.DIM, "CormorantGaramond-Italic")); var sp := Control.new(); sp.custom_minimum_size.y = 26; v.add_child(sp); var first: Button
	if Game.has_save(): first = UI.button("Continue", func(): Game.main.begin(false), 26, 380); v.add_child(first)
	var n := UI.button("Rise", func(): _new(), 26, 380); v.add_child(n); v.add_child(UI.button("Settings", func(): settings(func(): title()), 26, 380)); v.add_child(UI.button("Quit", func(): get_tree().quit(), 26, 380)); UI.focus(first if first else n)
func _new() -> void:
	_reset(.62); page = "title"; var p := _center(760, "How should they remember this?"); var t := [["A Story Told by the Fire", "Enemies are weaker. For the tale and the sights."], ["As It Happened", "The intended balance."], ["The Living Fight Back", "Tougher, faster to kill you. For seasoned gravediggers."]]
	for i in 3: p.add_child(UI.button(t[i][0], func(): diff = i; Game.main.begin(true), 25, 640)); var l := UI.label(t[i][1], 21, UI.DIM, "CormorantGaramond-Italic"); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; p.add_child(l)
	if Game.has_save(): var w := UI.label("Starting anew replaces your saved game.", 20, UI.BAD); w.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; p.add_child(w)
	p.add_child(UI.button("Back", func(): title(), 22, 200)); UI.focus(p.get_child(3))
func _center(w: float, t: String) -> VBoxContainer:
	var c := CenterContainer.new(); c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.add_child(c); var p := UI.panel(UI.box(Color(.03, .03, .04, .96), Color(.42, .36, .26), 1, 4, 34)); p.custom_minimum_size.x = w; c.add_child(p); var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 12); p.add_child(v); var l := UI.label(t, 34, UI.GOLD, "Cinzel", 600); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l); return v

func pause() -> void:
	_reset(); page = "pause"; _pause(true); var p := _center(460, "Paused"); var b := UI.button("Return to the dark", close, 25, 380); p.add_child(b); p.add_child(UI.button("Settings", func(): settings(func(): pause()), 25, 380)); p.add_child(UI.button("Controls", controls, 25, 380)); p.add_child(UI.button("Claw back to a waystone", func(): Game.main.unstick(), 25, 380)); p.add_child(UI.button("Save", func(): Game.save_game(); close(); Game.toast.emit("Saved", "soul"), 25, 380)); p.add_child(UI.button("Save and quit to title", func(): Game.save_game(); get_tree().paused = false; Sfx.play_music("", .5); get_tree().reload_current_scene(), 25, 380)); UI.focus(b)
func controls() -> void:
	_reset(); page = "pause"; var p := _center(860, "Controls"); var g := GridContainer.new(); g.columns = 4; g.add_theme_constant_override("h_separation", 26); g.add_theme_constant_override("v_separation", 7); p.add_child(g)
	for q in [["W A S D", "Move"], ["Mouse", "Look, aim"], ["Left mouse", "Staff attack"], ["Right mouse, 1", "First ability"], ["2  3  4  5", "Abilities"], ["Space", "Dodge"], ["Shift", "Run"], ["E", "Raise the dead, use"], ["X", "Devour a corpse"], ["V", "Use the bottle to hand"], ["B", "The next bottle"], ["Q", "Horde: attack"], ["C", "Who hears the next order"], ["R", "Horde: follow"], ["F", "Horde: hold"], ["T, or hold R", "Horde: recall to you"], ["G, or hold F", "Horde: change formation"], ["P", "Photo mode"], ["H", "Ride, once you have a horse"], ["H, held", "Call the dragon, once she is up"], ["Z", "Step into one of your dead, and back"], ["Tab", "Grimoire"], ["M", "Map"], ["J", "Journal"], ["Wheel", "Zoom"]]: g.add_child(UI.label(q[0], 20, UI.SOUL, "Cinzel", 600)); g.add_child(UI.label(q[1], 22))
	p.add_child(UI.label("A gamepad works too: triggers attack, A raises, B dodges, d-pad commands the horde, holding down recalls it, and holding Y uses a bottle.\nRight on the d-pad is the map; held, it steps into one of your dead. The back button is the grimoire; held, it calls something to ride.", 20, UI.DIM)); p.add_child(UI.button("Back", pause, 22, 200))

func settings(back: Callable) -> void:
	_reset(.8); page = "pause"; var p := _center(760, "Settings"); var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 34); g.add_theme_constant_override("v_separation", 10); p.add_child(g)
	var opt := func(n: String, items: Array, cur: int, f: Callable): g.add_child(UI.label(n, 24)); var b := UI.button(items[cur], func(): pass, 20, 330); var st := [cur]; b.pressed.connect(func(): st[0] = (st[0] + 1) % items.size(); b.text = items[st[0]]; f.call(st[0])); g.add_child(b)
	var sld := func(n: String, v: float, lo: float, hi: float, f: Callable): g.add_child(UI.label(n, 24)); var s := HSlider.new(); s.min_value = lo; s.max_value = hi; s.step = .05; s.value = v; s.custom_minimum_size = Vector2(330, 30); s.value_changed.connect(f); g.add_child(s)
	opt.call("Quality", ["Low", "Medium", "High", "Ultra"], Settings.quality, func(i): Settings.quality = i; Settings.adapt = false; Game.main.atmos.quality()); opt.call("Grass", ["Off", "Sparse", "Full", "Dense"], Settings.grass, func(i): Settings.grass = i; Settings.adapt = false; Game.main.world._grass()); var sc := [.5, .67, .77, 1.0]; opt.call("Render scale", ["50%", "67%", "77%", "100%"], maxi(0, sc.find(Settings.scale)), func(i): Settings.scale = sc[i]; Settings.adapt = false; Settings.apply_scale())
	opt.call("Adjust detail by itself", ["Off", "On"], int(Settings.adapt), func(i): Settings.adapt = i == 1); opt.call("Window", ["Windowed", "Fullscreen"], int(Settings.fullscreen), func(i): Settings.fullscreen = i == 1; Settings.apply_window()); opt.call("V-Sync", ["Off", "On"], int(Settings.vsync), func(i): Settings.vsync = i == 1; Settings.apply_window()); opt.call("Text", ["Normal", "Large", "Largest"], Settings.text, func(i): Settings.text = i; UI.retext(get_tree().root)); opt.call("Subtitles", ["Off", "On"], int(Settings.subtitles), func(i): Settings.subtitles = i == 1); opt.call("Invert look", ["Off", "On"], int(Settings.invert), func(i): Settings.invert = i == 1)
	sld.call("Mouse speed", Settings.sens, .2, 3.0, func(v): Settings.sens = v); sld.call("Screen shake", Settings.shake, 0.0, 1.5, func(v): Settings.shake = v)
	for b in ["Master", "Music", "Sfx", "Voice"]: sld.call({"Sfx": "Effects", "Voice": "Voices"}.get(b, b), Settings.vol[b], 0.0, 1.0, func(v): Settings.vol[b] = v; Sfx.volumes())
	p.add_child(UI.button("Done", func(): Settings.store(); back.call(), 24, 240))

# ------------------------------------------------------------------ grimoire
func book(pg: String, travel := false) -> void:
	var was: Array = _lists().map(func(s): return s.scroll_vertical) if page == pg and open else []; _reset(.8); page = pg; travel_ok = travel; _pause(true); Sfx.ui("page", -6); var f := UI.panel(UI.box(Color(.026, .027, .035, .97), Color(.45, .38, .27), 2, 4, 26)); root.add_child(UI.anchor(f, .5, .5, .5, .5, -800, -475, 800, 475)); var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 12); f.add_child(v); var tabs := HBoxContainer.new(); tabs.alignment = BoxContainer.ALIGNMENT_CENTER; tabs.add_theme_constant_override("separation", 10); v.add_child(tabs)
	var pad := not Input.get_connected_joypads().is_empty(); tabs.add_child(_key("LB" if pad else "Q"))
	for q in PAGES:
		var b := UI.button(q[1], func(): book(q[0], travel_ok), 19, 134); tabs.add_child(b)
		if q[0] == pg: b.disabled = true; b.add_theme_color_override("font_disabled_color", UI.SOUL)
	tabs.add_child(_key("RB" if pad else "E")); body = Control.new(); body.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(body); call("_" + pg); for s in _lists(): s.follow_focus = true
	if not was.is_empty(): _stay(was)
	if not pad: return
	var bs: Array = body.find_children("*", "Button", true, false).filter(func(b): return not b.disabled and b.visible)  # somewhere for a pad to start from
	if pg == "skills": bs = bs.filter(func(b): return b.position.distance_to(_node(sel)) < 60.0) + bs
	elif pg == "sky": bs = bs.filter(func(b): return b.has_meta("star") and Game.main.growth.can_light(b.get_meta("star")[0], b.get_meta("star")[1])) + bs
	if not bs.is_empty(): UI.focus(bs[0])
func _lists() -> Array: return body.find_children("*", "ScrollContainer", true, false) if is_instance_valid(body) and body.is_inside_tree() else []
func _stay(was: Array) -> void:
	## the same page again, because something on it changed: where you had got to, not back at the top
	var b := body; await get_tree().process_frame; if b != body: return
	var L := _lists(); for i in mini(L.size(), was.size()): L[i].scroll_vertical = was[i]
func _key(t: String) -> Label: var l := UI.label(t, 18, UI.DIM, "Cinzel", 700); l.custom_minimum_size.x = 34; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; return l
func _tip(t: String, at: Vector2) -> void:
	if tip == null: tip = UI.panel(UI.box(Color(.02, .025, .03, .98), Color(.4, .8, .62), 1, 3, 14)); tip.custom_minimum_size.x = 370; tip.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(tip); tip_l = RichTextLabel.new(); tip_l.bbcode_enabled = true; tip_l.fit_content = true; tip_l.custom_minimum_size.x = 340; tip_l.mouse_filter = Control.MOUSE_FILTER_IGNORE; tip_l.add_theme_font_override("normal_font", UI.font("CormorantGaramond", 600)); tip_l.add_theme_font_override("bold_font", UI.font("Cinzel", 700)); tip_l.add_theme_font_override("italics_font", UI.font("CormorantGaramond-Italic", 500)); UI.sized(tip_l, {"normal_font_size": 21, "bold_font_size": 22, "italics_font_size": 20}); tip.add_child(tip_l)
	tip_l.text = t; tip.visible = t != ""; tip.reset_size(); tip.move_to_front(); tip.position = Vector2(at.x + 26 if at.x < 1340 else at.x - 410, clampf(at.y - 40, 20, 760))
func _hot(c: Control, t: Callable) -> void: c.mouse_filter = Control.MOUSE_FILTER_STOP; c.mouse_entered.connect(func(): _tip(t.call(), c.global_position + Vector2(c.size.x, 0))); c.mouse_exited.connect(func(): if tip: tip.visible = false); c.focus_entered.connect(func(): _tip(t.call(), c.global_position + Vector2(c.size.x, 0)))

var push := 0.0
var sel := "lance"
func _node(s: String) -> Vector2: var d: Dictionary = Data.SKILLS[s]; return Vector2(d.t * 262 + 46 + d.x * 79, 126 + d.y * 103)
func _skills() -> void:
	## three trees, and on the right whichever of it you are looking at
	var h := UI.label("%d point%s to spend    -    necromancer level %d" % [Game.points, "" if Game.points == 1 else "s", Game.level], 25, UI.SOUL if Game.points > 0 else UI.DIM); h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; body.add_child(UI.anchor(h, 0, 0, 0, 0, 0, 0, 1040, 34))
	var line := Control.new(); line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); line.mouse_filter = Control.MOUSE_FILTER_IGNORE; body.add_child(line)
	line.draw.connect(func(): for s in Data.SKILLS: var d: Dictionary = Data.SKILLS[s]; if d.has("req"): line.draw_line(_node(d.req), _node(s), UI.SOUL if Game.rank(d.req) > 0 else Color(.24, .23, .22), 3.0, true))
	for t in 4:
		var p := UI.panel(UI.box(Color(.05, .05, .062, .55), Color(.25, .22, .17), 1, 3, 10)); p.position = Vector2(t * 262, 40); p.size = Vector2(250, 664); p.mouse_filter = Control.MOUSE_FILTER_IGNORE; body.add_child(p); body.move_child(p, 0); var n := UI.label(Data.TREES[t][0], 25, UI.GOLD, "Cinzel", 600); n.position = Vector2(t * 262 + 14, 46); body.add_child(n)
		var q := UI.label("%d spent" % Game.spent(t), 18, UI.DIM, "CormorantGaramond-Italic"); q.position = Vector2(t * 262 + 176, 53); body.add_child(q)
	for s in Data.SKILLS:
		var d: Dictionary = Data.SKILLS[s]; if d.t > 3: continue
		var b := Button.new(); var r := Game.rank(s); var can := Game.can_learn(s); var big := 68.0 if d.has("tree") else 58.0; b.position = _node(s) - Vector2(big, big) / 2; b.size = Vector2(big, big); b.add_theme_stylebox_override("normal", UI.box(Color(.03, .03, .04), Color(.95, .9, .7) if s == sel else (UI.SOUL if r > 0 else (UI.GOLD if can else Color(.25, .23, .2))), 3 if s == sel else 2, 4, 3)); b.add_theme_stylebox_override("hover", UI.box(Color(.05, .1, .09), Color(.6, 1, .8), 3, 4, 3)); b.add_theme_stylebox_override("pressed", UI.box(Color(.05, .2, .15), Color(.6, 1, .8), 3, 4, 3)); b.add_theme_stylebox_override("focus", UI.box(Color(0, 0, 0, 0), Color(.6, 1, .8), 3, 4, 3)); body.add_child(b)
		var ic := UI.icon("sk_" + s, big - 8); ic.position = Vector2(4, 4); ic.size = Vector2(big - 8, big - 8); ic.modulate = Color.WHITE if r > 0 else (Color(.75, .75, .75) if can else Color(.33, .33, .36)); b.add_child(ic)
		var l := UI.label("%d/%d" % [r, d.max], 14, UI.SOUL if r > 0 else UI.DIM, "Cinzel", 700); l.position = Vector2(0, big); l.size = Vector2(big, 16); l.add_theme_constant_override("outline_size", 6); l.add_theme_color_override("font_outline_color", Color(.02, .02, .025)); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; b.add_child(l)
		if Data.PR.has(s) and r > 0:  # how far it has come
			var c := Game.circle(s); var o := Control.new(); o.size = Vector2(big, big); o.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(o); var need := c >= 2 and Game.form(s) == 0; o.draw.connect(func():
				for i in 3: var at := Vector2(big - 8, 9 + i * 12); o.draw_circle(at, 5.0, Color(0, 0, 0, .8)); o.draw_circle(at, 3.4, (UI.GOLD if need else UI.SOUL) if i < c else Color(.3, .3, .3)))
		b.pressed.connect(_click_skill.bind(s))
		_hot(b, func(): return "[b][color=#e2b562]%s[/color][/b]\n%s\n[color=#ada592]%s[/color]" % [d.n, d.d, _why(s)])
	_bar(); _about(sel)
func _why(s: String) -> String:
	var d: Dictionary = Data.SKILLS[s]
	if Game.rank(s) >= d.max: return "There is no more of it to learn"
	if Game.level < d.lv: return "Needs level %d" % d.lv
	if d.has("req") and Game.rank(d.req) == 0: return "Needs %s" % Data.SKILLS[d.req].n
	if Game.spent(d.t) < int(d.get("tree", 0)): return "Needs %d points spent in %s. You have spent %d" % [d.tree, Data.TREES[d.t][0], Game.spent(d.t)]
	return "Click to learn" if Game.points > 0 else "You have no points to spend"
func _about(s: String) -> void:
	## all there is to know about one of them, and what you have told it to be
	var d: Dictionary = Data.SKILLS[s]; var r := Game.rank(s); var p := UI.panel(UI.box(Color(.045, .045, .056, .8), Color(.42, .36, .26), 1, 3, 18)); p.position = Vector2(1058, 0); p.size = Vector2(490, 826); body.add_child(p); var ps := ScrollContainer.new(); ps.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; p.add_child(ps); var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 7); ps.add_child(v)
	var wrap := func(t: String, z: int, c: Color, it := false) -> Label: var l := UI.label(t, z, c, "CormorantGaramond-Italic" if it else "CormorantGaramond"); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = 446; return l
	var top := HBoxContainer.new(); top.add_theme_constant_override("separation", 14); v.add_child(top); top.add_child(UI.icon("sk_" + s, 82)); var tv := VBoxContainer.new(); tv.alignment = BoxContainer.ALIGNMENT_CENTER; tv.add_theme_constant_override("separation", -2); top.add_child(tv); var dn := UI.label(d.n, 28, UI.GOLD, "Cinzel", 600); dn.custom_minimum_size.x = 350; dn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; tv.add_child(dn); var dr: Label = wrap.call("Rank %d of %d%s" % [r, d.max, "      %d essence, %s seconds" % [d.cost, ("%.1f" if d.cd * Game.cdr() < 10 else "%.0f") % (d.cd * Game.cdr())] if d.get("act", false) else ""], 19, UI.DIM); dr.custom_minimum_size.x = 350; tv.add_child(dr)
	v.add_child(wrap.call(d.d, 22, UI.INK)); if d.r != "": v.add_child(wrap.call(d.r, 20, UI.SOUL))
	var why := _why(s); if why == "Click to learn": v.add_child(UI.button("Learn it   (1 point)" if r == 0 else "Another rank   (1 point)", func(): _click_skill(s), 18, 446))
	else: v.add_child(wrap.call(why, 19, UI.DIM, true))
	if not Data.PR.has(s): if d.get("act", false) and r > 0: v.add_child(wrap.call("To move it, click on it again and then on a slot below.", 18, UI.DIM, true))
	if not Data.PR.has(s): return
	var c := Game.circle(s); var n := int(Game.practice.get(s, 0)); var P: Array = Data.PR[s]; v.add_child(UI.label(["It does not know you yet", "The first circle", "The second circle", "The third circle"][c if r > 0 else 0], 21, UI.GOLD, "Cinzel", 600)); var bk := ColorRect.new(); bk.color = Color(.12, .15, .16); bk.custom_minimum_size = Vector2(446, 8); v.add_child(bk); var fl := ColorRect.new(); fl.color = UI.SOUL if c < 3 else UI.GOLD; var k := clampf(float(n) / P[0], 0, 1) * .4 + clampf(float(n - P[0]) / (P[1] - P[0]), 0, 1) * .6; fl.size = Vector2(446 * k, 8); bk.add_child(fl); var tk := ColorRect.new(); tk.color = Color(.9, .84, .7, .8); tk.position = Vector2(178, -2); tk.size = Vector2(2, 12); bk.add_child(tk)
	v.add_child(wrap.call("It has been used %d times. %s" % [n, "It listens at %d." % P[0] if c == 1 else ("There is a third circle, at %d." % P[1] if c == 2 else "There is nothing left between you.")] if r > 0 else "Spells grow by being used. At the second circle you may tell it what to be.", 18, UI.DIM, true))
	for i in 2:
		var F: Array = Data.FORMS[s][i]; var on := Game.form(s) == i + 1; var cp := UI.panel(UI.box(Color(.04, .1, .08, .85) if on else Color(.035, .035, .045, .8), UI.SOUL if on else (UI.GOLD if c >= 2 else Color(.25, .23, .2)), 2 if on else 1, 3, 11)); v.add_child(cp); var ch := HBoxContainer.new(); ch.add_theme_constant_override("separation", 12); cp.add_child(ch); var ic := UI.icon("fm_%s%d" % [s, i + 1], 66); ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; ic.modulate = Color.WHITE if c >= 2 else Color(.42, .42, .46); ch.add_child(ic)
		var cv := VBoxContainer.new(); cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; cv.add_theme_constant_override("separation", 1); ch.add_child(cv); var ct := HBoxContainer.new(); cv.add_child(ct); var cn := UI.label(F[0], 21, UI.SOUL if on else UI.INK, "Cinzel", 600); cn.size_flags_horizontal = Control.SIZE_EXPAND_FILL; ct.add_child(cn)
		if c >= 2 and r > 0: var cb := UI.button("It is this" if on else "Be this", _be.bind(s, i + 1), 15); cb.disabled = on; ct.add_child(cb)
		var w1: Label = wrap.call(F[1], 19, UI.INK if c >= 2 else UI.DIM); w1.custom_minimum_size.x = 346; cv.add_child(w1); var w2: Label = wrap.call("Third circle: " + F[2], 18, UI.SOUL if c >= 3 else UI.DIM, true); w2.custom_minimum_size.x = 346; cv.add_child(w2)
func _be(s: String, i: int) -> void: if Game.main.growth.shape(s, i): book("skills")
func _year(k: String) -> void: if Game.main.growth.spend(k): book("sky")
func _star(c: String, i: int) -> void:
	if Game.main.growth.light(c, i): book("sky"); _figure(c, i)
	else: Sfx.ui("deny", -10)
func _call(r: Dictionary, k: String) -> void:
	Game.main.growth.call_(r, k); var L: Array = Game.main.growth.waiting()
	if L.is_empty(): book("horde")
	else: calling(L[0])
func _click_skill(s: String) -> void:
	var was := sel; sel = s
	if Game.learn(s): Sfx.ui("quest", -6); book("skills")
	elif Game.rank(s) > 0 and Data.SKILLS[s].get("act", false): Sfx.ui("ui_click", -8); book("skills"); held = s; _bar()
	elif was != s: Sfx.ui("ui_click", -8); book("skills")
	else: Sfx.ui("deny", -10)

# ------------------------------------------------------------------ the sky
var said_: VBoxContainer
func _sky() -> void:
	## what they have put you up there as, and what is still dark
	var G: Growth = Game.main.growth; var M := Vector2(350, 0); var sm := ColorRect.new(); sm.position = M; sm.size = Vector2(1198, 620); var mt := ShaderMaterial.new(); mt.shader = load("res://shaders/nightmap.gdshader"); mt.set_shader_parameter("noise_t", Mats.tex("noise")); mt.set_shader_parameter("soul", Fx.SOUL); sm.material = mt; sm.mouse_filter = Control.MOUSE_FILTER_IGNORE; body.add_child(sm)
	var sc := ScrollContainer.new(); sc.size = Vector2(342, 832); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; body.add_child(sc); var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 2); sc.add_child(v); v.add_child(UI.label("%d star%s to light" % [G.spare(), "" if G.spare() == 1 else "s"], 27, UI.SOUL if G.spare() > 0 else UI.DIM, "Cinzel", 600)); var w := UI.label("One for each of these. They look up too: every star you light makes the living a little harder to kill.", 18, UI.DIM, "CormorantGaramond-Italic"); w.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; w.custom_minimum_size.x = 320; v.add_child(w)
	for q in G.sources(): var all_: bool = q[1] >= q[2]; var row := HBoxContainer.new(); row.custom_minimum_size.x = 322; v.add_child(row); var t := UI.label(q[0], 19, UI.SOUL if all_ else UI.INK); t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; row.add_child(t); row.add_child(UI.label("%d of %d" % [q[1], q[2]], 19, UI.SOUL if all_ else (UI.GOLD if int(q[1]) > 0 else UI.DIM)))
	var fb := UI.button("Let them all go out", func(): G.forget(); book("sky"), 16, 322); fb.disabled = Game.stars.is_empty(); fb.tooltip_text = "Every star back in your hand, to light again as you like"; v.add_child(UI.label(" ", 6)); v.add_child(fb)
	v.add_child(UI.label(" ", 6)); v.add_child(UI.label("Years in the ground", 23, UI.GOLD, "Cinzel", 600)); var y := UI.label("After level %d you do not get older. You get deeper. %s" % [Game.maxlv(), "%d to spend." % Game.yp if Game.yp > 0 else ""], 18, UI.SOUL if Game.yp > 0 else UI.DIM, "CormorantGaramond-Italic"); y.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; y.custom_minimum_size.x = 320; v.add_child(y); var yg := GridContainer.new(); yg.columns = 2; yg.add_theme_constant_override("h_separation", 8); yg.add_theme_constant_override("v_separation", 6); v.add_child(yg)
	for k in Data.YEARS: var b := UI.button("%s   %d" % [Data.YEARS[k][0], G.year(k)], _year.bind(k), 17, 157); b.disabled = Game.yp <= 0; b.tooltip_text = "%s for each year" % Data.YEARS[k][1]; yg.add_child(b)
	var o := Control.new(); o.position = M; o.size = Vector2(1198, 620); o.mouse_filter = Control.MOUSE_FILTER_IGNORE; body.add_child(o)
	o.draw.connect(_figures.bind(o))
	for c in Data.SKY:
		var q: Array = Data.SKY[c]; var done_ := G.whole(c); var l := UI.label(q[0], 19, Color(1, .92, .7) if done_ else UI.DIM, "Cinzel", 600); l.position = M + q[3] + Vector2(-115, 124 if c == "door" else 108); l.size = Vector2(230, 22); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; body.add_child(l)
		for i in q[4].size():
			var b := Button.new(); b.position = M + q[3] + q[4][i] - Vector2(17, 17); b.size = Vector2(34, 34); for st in ["normal", "pressed", "disabled"]: b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
			for st in ["hover", "focus"]: b.add_theme_stylebox_override(st, UI.box(Color(0, 0, 0, 0), Color(1, 1, 1, .7), 2, 17, 0))
			b.set_meta("star", [c, i]); body.add_child(b); b.mouse_entered.connect(_figure.bind(c, i)); b.focus_entered.connect(_figure.bind(c, i)); b.pressed.connect(_star.bind(c, i))
	said_ = VBoxContainer.new(); said_.position = Vector2(366, 636); said_.size = Vector2(1170, 190); said_.add_theme_constant_override("separation", 3); body.add_child(said_); _figure("", 0)
func _figures(o: Control) -> void:
	var G: Growth = Game.main.growth
	for c in Data.SKY:
		var q: Array = Data.SKY[c]; var done_ := G.whole(c); var warm := Color(1, .9, .6) if done_ else UI.SOUL; var P: Array = q[4].map(func(v): return q[3] + v); var is_lit := func(i: int) -> bool: return "%s:%d" % [c, i] in Game.stars
		for l in q[5]:
			var on: bool = is_lit.call(l[0]) and is_lit.call(l[1]); o.draw_line(P[l[0]], P[l[1]], Color(warm, .9) if on else Color(.45, .5, .6, .28), 3.0 if on else 1.5, true)
		for i in P.size():
			var on: bool = is_lit.call(i); var can := G.can_light(c, i)
			if on: o.draw_circle(P[i], 17, Color(warm, .12)); o.draw_circle(P[i], 11, Color(warm, .22))
			o.draw_circle(P[i], 6.5 if on else 5.0, warm.lerp(Color.WHITE, .6) if on else (UI.GOLD if can else Color(.4, .44, .52, .8)))
			if can: o.draw_arc(P[i], 11, 0, TAU, 20, Color(UI.GOLD, .7), 1.5, true)
func _figure(c: String, i: int) -> void:
	_say(c, i); for l in said_.get_children(): l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = 1160
func _say(c: String, i: int) -> void:
	UI.clear(said_); var G: Growth = Game.main.growth
	if c == "": said_.add_child(UI.label("Begin a figure anywhere. After that, light only what touches what is lit.", 22, UI.INK)); said_.add_child(UI.label("Each star gives a little. A finished figure does something, and can be seen in the real sky by anybody who looks up.", 20, UI.DIM, "CormorantGaramond-Italic")); return
	var q: Array = Data.SKY[c]; said_.add_child(UI.label("%s     %d of %d" % [q[0], G.lit(c), q[4].size()], 27, UI.GOLD, "Cinzel", 600)); said_.add_child(UI.label(q[1] + ".", 20, UI.DIM, "CormorantGaramond-Italic")); said_.add_child(UI.label("This star:  %s" % _gives(q[6][i % q[6].size()]), 22, UI.SOUL if "%s:%d" % [c, i] in Game.stars else UI.INK)); said_.add_child(UI.label("All of it:  %s" % q[2], 22, UI.SOUL if G.whole(c) else UI.INK))
	if c == "door" and G.wholes() < Data.DOOR_NEEDS: said_.add_child(UI.label("It will not open until %d of the others are finished. You have %d." % [Data.DOOR_NEEDS, G.wholes()], 20, UI.GOLD))
const GIVES := [["dmg", "+%.1f%% harm", 100], ["minion", "your dead are %.1f%% stronger", 100], ["hp", "+%d life", 1], ["ess", "+%d essence", 1], ["leech", "%.1f%% of the harm you do comes back as life", 100], ["crit", "+%.1f%% critical chance", 100], ["cdr", "spells come back %.1f%% sooner", 100], ["cmd", "+%d command", 1], ["spd", "+%.1f%% speed", 100]]
func _gives(d: Dictionary) -> String: return ", ".join(GIVES.filter(func(g): return d.has(g[0])).map(func(g): return g[1] % (d[g[0]] * g[2])))

# ------------------------------------------------------------------ what would you like to be
func calling(r: Dictionary) -> void:
	_reset(.8); page = "calling"; _pause(true); var G: Growth = Game.main.growth; var p := _center(1180, "What would %s like to be?" % r.name); var s := UI.label("%s.   %s" % [Data.rank_name(r), "Once a %s." % (Data.UNITS[r.src].n as String).to_lower() if Data.UNITS.has(r.get("src", "")) else ""], 22, UI.DIM, "CormorantGaramond-Italic"); s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; p.add_child(s); var hb := HBoxContainer.new(); hb.alignment = BoxContainer.ALIGNMENT_CENTER; hb.add_theme_constant_override("separation", 16); p.add_child(hb); var first: Button
	for k in G.offer(r):
		var q: Array = Data.CALLS[k]; var c := UI.panel(UI.box(Color(.04, .04, .05, .9), Color(q[2].r, q[2].g, q[2].b, .7), 1, 3, 18)); c.custom_minimum_size = Vector2(356, 330); hb.add_child(c); var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 10); c.add_child(v); var ic := UI.icon("cl_" + k, 96); ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; v.add_child(ic); var n := UI.label(q[0], 27, q[2].lightened(.3), "Cinzel", 600); n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(n)
		var t := UI.label(q[1], 23); t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; t.custom_minimum_size = Vector2(310, 96); v.add_child(t); var b := UI.button("This", _call.bind(r, k), 21, 300); v.add_child(b); if first == null: first = b
	var bk := UI.button("Let them think about it", func(): book("horde"), 20, 330); bk.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; p.add_child(bk); UI.focus(first)
func _click_slot(i: int) -> void:
	if held == "": held = Game.bar[i]
	else:
		var o := Game.bar.find(held)
		if o >= 0: Game.bar[o] = Game.bar[i]
		Game.bar[i] = held; held = ""; Game.changed.emit()
	Sfx.ui("ui_click", -8); _bar()
var bar_row: HBoxContainer
func _bar() -> void:
	if bar_row and is_instance_valid(bar_row): bar_row.queue_free()
	bar_row = HBoxContainer.new(); bar_row.alignment = BoxContainer.ALIGNMENT_CENTER; bar_row.add_theme_constant_override("separation", 12); body.add_child(UI.anchor(bar_row, 0, 1, 0, 1, 0, -88, 1010, 0)); bar_row.add_child(UI.label("Place %s in:" % Data.SKILLS[held].n if held != "" else "Action bar:", 23, UI.SOUL if held != "" else UI.DIM))
	for i in 5:
		var b := Button.new(); b.custom_minimum_size = Vector2(72, 72); b.add_theme_stylebox_override("normal", UI.box(Color(.03, .03, .04), UI.SOUL if held != "" else Color(.4, .35, .26), 2, 3, 3)); b.add_theme_stylebox_override("hover", UI.box(Color(.05, .1, .09), Color(.6, 1, .8), 2, 3, 3)); var ic := UI.icon("sk_" + Game.bar[i] if Game.bar[i] != "" else "", 62); ic.position = Vector2(5, 5); ic.size = Vector2(62, 62); b.add_child(ic); var k := UI.label(["RMB", "2", "3", "4", "5"][i], 15, UI.GOLD, "Cinzel", 700); k.position = Vector2(4, 50); b.add_child(k); bar_row.add_child(b)
		b.pressed.connect(_click_slot.bind(i))

func _horde() -> void:
	var h := UI.label("Command  %d / %d        raised in all: %d        killed: %d" % [Game.used(), Game.command(), Game.raised, Game.kills], 25, UI.SOUL); h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; body.add_child(UI.anchor(h, 0, 0, 1, 0, 0, 0, 0, 34)); var lb := VBoxContainer.new(); lb.add_theme_constant_override("separation", 8); var ls := ScrollContainer.new(); ls.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; body.add_child(UI.anchor(ls, 0, 0, 0, 1, 0, 46, 478, 0)); ls.add_child(lb); lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; var lh := UI.label("Lieutenants   (%d may walk with you)" % Game.lt_max(), 24, UI.GOLD, "Cinzel", 600); lh.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; lb.add_child(lh); if Game.lts.is_empty(): var e := UI.label("None yet. The Dawnsworn will serve better dead.", 22, UI.DIM, "CormorantGaramond-Italic"); lb.add_child(e)
	for l in Game.lts:
		var on: bool = l in Game.lt_on; var b := UI.button("", _click_lt.bind(l), 20, 440)
		b.custom_minimum_size.y = 108; var row := HBoxContainer.new(); row.mouse_filter = Control.MOUSE_FILTER_IGNORE; row.position = Vector2(8, 8); row.add_theme_constant_override("separation", 12); b.add_child(row); row.add_child(UI.icon("un_" + l, 88)); var v := VBoxContainer.new(); v.mouse_filter = Control.MOUSE_FILTER_IGNORE; row.add_child(v); var ln := UI.label(Data.UNITS[l].n, 23, UI.SOUL if on else UI.INK, "Cinzel", 600); ln.custom_minimum_size.x = 364; ln.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(ln); var ds := UI.label(("Walks with you. " if on else "Resting. ") + Data.UNITS[l].desc + ("   Bond %s: %s" % [["none yet", "one", "two", "three"][Game.main.growth.bond(l)], Data.BONDS[l][2] if Game.main.growth.bond(l) >= 3 else "%d of %d killed" % [int(Game.flags.get("bond_" + l, 0)), Data.BOND_AT[Game.main.growth.bond(l)]]] if Data.BONDS.has(l) else ""), 19, UI.DIM, "CormorantGaramond-Italic"); ds.custom_minimum_size.x = 364; ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(ds); lb.add_child(b); v.minimum_size_changed.connect(func(): b.custom_minimum_size.y = maxf(84.0, v.get_combined_minimum_size().y + 18.0))
	var sc := ScrollContainer.new(); body.add_child(UI.anchor(sc, 0, 0, 1, 1, 492, 46, 0, 0)); var g := GridContainer.new(); g.columns = 2; g.size_flags_horizontal = Control.SIZE_EXPAND_FILL; g.add_theme_constant_override("h_separation", 12); g.add_theme_constant_override("v_separation", 10); sc.add_child(g); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	if Game.roster.is_empty(): g.add_child(UI.label("No one follows you. Yet.", 24, UI.DIM, "CormorantGaramond-Italic"))
	var owe: Array = Game.main.growth.waiting(); if not owe.is_empty(): var ob := UI.button("%d of them would like to be something" % owe.size(), func(): calling(owe[0]), 21, 440); ob.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; ob.add_theme_color_override("font_color", UI.GOLD); lb.add_child(ob)
	var rs := Game.roster.duplicate(); rs.sort_custom(func(a, b): return a.kills > b.kills)
	for r in rs:
		var p := UI.panel(UI.box(Color(.05, .05, .06, .8), Color(.28, .25, .2), 1, 3, 8)); p.custom_minimum_size = Vector2(440, 82); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; p.tooltip_text = "%s, %s" % [r.name, r.epi] if r.epi != "" else ""; g.add_child(p); var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 10); p.add_child(row); row.add_child(UI.icon("un_" + r.kind, 80)); var v := VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.add_theme_constant_override("separation", -3); row.add_child(v); var nr := HBoxContainer.new(); nr.add_theme_constant_override("separation", 5); v.add_child(nr); var nl := UI.label(r.name, 21, Color(1, .82, .45) if r.has("champ") else UI.INK, "Cinzel", 600); nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; nr.add_child(nl); for k in Game.main.growth.calls(r): var ci := UI.icon("cl_" + k, 25); ci.mouse_filter = Control.MOUSE_FILTER_STOP; ci.tooltip_text = "%s.  %s" % [Data.CALLS[k][0], Data.CALLS[k][1]]; nr.add_child(ci)
		var tr := Data.tier(r); var rl := UI.label("Yours by name. Always comes back" if r.has("bound") else "%s, once a %s" % [Data.rank_name(r), (Data.UNITS[r.src].n as String).to_lower()], 19, [UI.SOUL, Color(.5, .95, 1), Color(.78, .6, 1)][tr]); rl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; v.add_child(rl); var el := UI.label("%s%d kill%s.  %s" % ["%d of %d,  " % [Data.done(r), Data.TIER_AT[tr]] if tr < 2 and Data.TIERS.has(r.kind) else "", int(r.kills), "" if int(r.kills) == 1 else "s", r.epi], 18, UI.DIM, "CormorantGaramond-Italic"); el.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; v.add_child(el); var bb := VBoxContainer.new(); bb.alignment = BoxContainer.ALIGNMENT_CENTER; bb.add_theme_constant_override("separation", 4); row.add_child(bb)
		if tr < 2 and Data.TIERS.has(r.kind): var c: int = [150, 480][tr]; var up := UI.button("Exalt  %d" % c, func(): exalt(r, c), 15); up.disabled = Game.souls < c; up.tooltip_text = "Spend %d souls to raise this servant to its next rank" % c; bb.add_child(up)
		if Game.main.growth.owed(r) > 0: var cb := UI.button("Choose", func(): calling(r), 15); cb.add_theme_color_override("font_color", UI.GOLD); bb.add_child(cb)
		var x := UI.button("Release", func(): Field.dismiss(r); book("horde"), 15); bb.add_child(x)

func exalt(r: Dictionary, c: int) -> void:
	## souls buy what killing would have earned
	if Game.souls < c or Data.tier(r) >= 2 or not Data.TIERS.has(r.kind): return
	Game.souls -= c; var need: int = Data.TIER_AT[Data.tier(r)] - Data.done(r); var done := false
	for u in Field.allies(): if u.entry == r: u.lived(need); done = true
	if not done: r["seen"] = int(r.get("seen", 0)) + need
	Sfx.ui("evolve", -5); Game.changed.emit(); book("horde")
func letter(i: int, back := false) -> void: leaf(Data.LORE[i][0], Data.LORE[i][1], back)
func leaf(head: String, text: String, back := false) -> void:
	## something written down
	_reset(.7); page = "letter"; _pause(true); var c := CenterContainer.new(); c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.add_child(c); var p := UI.panel(UI.box(Color(.79, .72, .57), Color(.36, .26, .15), 3, 3, 46)); p.custom_minimum_size.x = 760; c.add_child(p); var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 20); p.add_child(v); var h := UI.label(head, 27, Color(.32, .12, .06), "Cinzel", 700); h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(h); var t := UI.label(text, 29, Color(.16, .1, .06), "CormorantGaramond-Italic", 600); t.custom_minimum_size.x = 660; t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(t); var b := UI.button("Fold it away", (func(): book("journal")) if back else close, 22, 260); b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; v.add_child(b); UI.focus(b)
func notice(b: Dictionary) -> void:
	## a board by the road, and you on it
	_reset(.7); page = "letter"; _pause(true); var N: Notice = Game.main.notice; var c := CenterContainer.new(); c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.add_child(c); var p := UI.panel(UI.box(Color(.79, .72, .57), Color(.36, .26, .15), 3, 3, 40)); p.custom_minimum_size.x = 640; c.add_child(p); var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 16); p.add_child(v)
	var pic := TextureRect.new(); pic.texture = load("res://assets/icons/poster%d.png" % N.likeness()); pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; pic.custom_minimum_size = Vector2(400, 400); v.add_child(pic); var l := UI.label(N.words(b.i), 27, Color(.16, .1, .06)); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = 560; v.add_child(l)
	var h := HBoxContainer.new(); h.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_theme_constant_override("separation", 16); v.add_child(h); var t := UI.button("Take it down", func(): close(); N.tear(b), 22, 230); h.add_child(t); h.add_child(UI.button("Leave it up", close, 22, 230)); UI.focus(t)
func _click_lt(l: String) -> void:
	if l in Game.lt_on:
		Game.lt_on.erase(l)
		for u in Field.allies(): if u.kind == l: u.crumble()
	else:
		if Game.lt_on.size() >= Game.lt_max(): var o: String = Game.lt_on.pop_front(); for u in Field.allies(): if u.kind == o: u.crumble()
		Game.lt_on.append(l); Game.flags["lt_" + l] = 0
	Game.changed.emit(); book("horde")

func _relics() -> void:
	var sl := VBoxContainer.new(); sl.add_theme_constant_override("separation", 10); sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; var ss := ScrollContainer.new(); ss.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; ss.add_child(sl); body.add_child(UI.anchor(ss, 0, 0, 0, 1, 0, 6, 530, 0)); sl.add_child(UI.label("Worn", 26, UI.GOLD, "Cinzel", 600))
	for s in ["mask", "staff", "shroud", "relic", "charm"]: var id: String = Game.worn[s]; var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 14); row.add_child(UI.icon("it_" + id if id != "" else "", 88)); var v := VBoxContainer.new(); row.add_child(v); v.add_child(UI.label(s.capitalize(), 19, UI.DIM)); v.add_child(UI.label(Data.ITEMS[id].n + ("  +%d" % Game.temper(id) if Game.temper(id) > 0 else "") if id != "" else "Nothing", 24, Data.QCOL[Data.ITEMS[id].q] if id != "" else UI.DIM, "Cinzel", 600)); var q := UI.label(_stats(id), 20, UI.SOUL); v.add_child(q); sl.add_child(row); if id != "" and Game.temper(id) < Game.nb("forge") and _stats(id) != "": var c := 160 * (int(Data.ITEMS[id].q) + 1) * (Game.temper(id) + 1); var tb := UI.button("Temper: 20%% stronger   (%d souls)" % c, func(): Game.souls -= c; Game.put("tm_" + id, Game.temper(id) + 1); Sfx.ui("evolve", -4); Game.changed.emit(); book("relics"), 17, 330); tb.disabled = Game.souls < c; v.add_child(tb)
	for s in Data.SETS: if Game.pieces(s) > 0: sl.add_child(UI.label("%s   %d of 3" % [Data.SETS[s][0], Game.pieces(s)], 20, UI.SOUL if Game.pieces(s) > 1 else UI.DIM))
	var B: Brew = Game.main.brew
	if B.held() > 0:
		sl.add_child(UI.label("On your belt   (%d of %d)" % [B.held(), B.cap()], 26, UI.GOLD, "Cinzel", 600)); var bg := GridContainer.new(); bg.columns = 6; bg.add_theme_constant_override("h_separation", 8); bg.add_theme_constant_override("v_separation", 8); sl.add_child(bg)
		for k in B.belt(): if int(B.belt()[k]) > 0: _bottle(bg, k)
	sl.add_child(UI.label("Your strength", 26, UI.GOLD, "Cinzel", 600)); for q in ["Health   %d" % int(Game.max_hp()), "Essence   %d   (+%.1f a second)" % [int(Game.max_ess()), Game.ess_regen()], "Power   x%.2f" % Game.power(), "Minion damage   x%.2f" % Game.minion_dmg(), "Minion health   x%.2f" % Game.minion_hp(), "Command   %d" % Game.command(), "Souls   %d" % Game.souls]: sl.add_child(UI.label(q, 23))
	var t := UI.label("Carried   (click to wear)", 26, UI.GOLD, "Cinzel", 600); t.position = Vector2(560, 6); body.add_child(t); var cs := ScrollContainer.new(); cs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; body.add_child(UI.anchor(cs, 0, 0, 1, 1, 560, 52, 0, 0)); var cv := VBoxContainer.new(); cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; cv.add_theme_constant_override("separation", 8); cs.add_child(cv); var G := {}
	for q in [["staff", "Staffs"], ["shroud", "Shrouds"], ["mask", "Masks"], ["relic", "Relics"], ["charm", "Charms"]]:
		var n: int = Game.bag.filter(func(id): return Data.ITEMS[id].s == q[0]).size(); if n == 0: continue
		cv.add_child(UI.label("%s   %d" % [q[1], n], 20, UI.DIM, "Cinzel", 600)); var g := GridContainer.new(); g.columns = 7; g.add_theme_constant_override("h_separation", 14); g.add_theme_constant_override("v_separation", 14); cv.add_child(g); G[q[0]] = g
	var bag: Array = Game.bag.duplicate(); bag.sort_custom(func(a, b): return Game.bag.find(a) < Game.bag.find(b) if Data.ITEMS[a].q == Data.ITEMS[b].q else Data.ITEMS[a].q > Data.ITEMS[b].q)  # the best of each kind first
	for id in bag: var it: Dictionary = Data.ITEMS[id]; var b := Button.new(); b.custom_minimum_size = Vector2(112, 112); var on: bool = Game.worn[it.s] == id; b.add_theme_stylebox_override("normal", UI.box(Color(.03, .03, .04), Data.QCOL[it.q], 4 if on else 2, 4, 4)); b.add_theme_stylebox_override("hover", UI.box(Color(.07, .09, .09), Color.WHITE, 3, 4, 4)); var ic := UI.icon("it_" + id, 100); ic.position = Vector2(6, 6); ic.size = Vector2(100, 100); b.add_child(ic); G[it.s].add_child(b); b.pressed.connect(func(): Game.equip(id); Sfx.ui("bone_up", -10); book("relics")); _hot(b, func(): return "[b][color=#%s]%s[/color][/b]\n%s %s\n[color=#8fdcb4]%s[/color]\n[i][color=#ada592]%s[/color][/i]" % [(Data.QCOL[it.q] as Color).to_html(false), it.n, Data.QNAME[it.q], it.s, _stats(id) + ("\n" + it.f if it.has("f") else ""), it.d])
func _bottle(par: Control, k: String) -> void:
	## click it, and it is the one that comes to hand
	var B: Brew = Game.main.brew; var q := B.parts(k); var b := Button.new(); b.custom_minimum_size = Vector2(76, 76); var on := B.ready_() == k; b.add_theme_stylebox_override("normal", UI.box(Color(.03, .03, .04), UI.GOLD if on else Color(.3, .3, .32), 3 if on else 1, 3, 3)); b.add_theme_stylebox_override("hover", UI.box(Color(.07, .09, .09), Color.WHITE, 2, 3, 3)); var ic := UI.icon("br_" + (q[0] as String), 66); ic.position = Vector2(5, 5); ic.modulate = Brew.TINT[q[1]]; ic.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(ic)
	var n := UI.label(str(int(B.belt()[k])), 20, Color.WHITE, "Cinzel", 700); n.position = Vector2(48, 46); b.add_child(n); b.set_meta("bottle", k); par.add_child(b); b.pressed.connect(func(): Game.flags["br_sel"] = k; Sfx.ui("cork", -10); Game.changed.emit(); book("relics")); _hot(b, func(): return "[b]%s[/b]   %s\n%s" % [B.name_(k), "*".repeat(q[2]), Herbal.MAKES[q[0]].d[q[1]]])
func _stats(id: String) -> String:
	if id == "": return ""
	var it: Dictionary = Data.ITEMS[id]; var o := []; for q in [["dmg", "+%d%% power", 100], ["minion", "+%d%% minion strength", 100], ["hp", "+%d health", 1], ["ess", "+%d essence", 1], ["leech", "%d%% life drain", 100], ["crit", "+%d%% critical chance", 100], ["cdr", "-%d%% cooldowns", 100], ["cmd", "+%d command", 1], ["spd", "+%d%% speed", 100], ["rot", "+%d%% sickness", 100]]: if it.has(q[0]) and it[q[0]] > 0: o.append(q[1] % int(round(it[q[0]] * q[2] * (1.0 + .2 * Game.temper(id)))))
	return "\n".join(o)

func _journal() -> void:
	var sc := ScrollContainer.new(); sc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); body.add_child(sc); var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 5); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.add_child(v); v.add_child(UI.label("The road to Dawnhold", 27, UI.GOLD, "Cinzel", 600))
	v.add_child(UI.label("%s.   %s" % [Quest.STEPS[Game.step].t, Game.main.quest.current().text], 25, UI.SOUL)); for i in Game.step: v.add_child(UI.label("   " + Quest.STEPS[i].t, 21, UI.DIM))
	var J: Array = Game.main.necro.jobs()
	if not J.is_empty():
		v.add_child(UI.label(" ", 10)); v.add_child(UI.label("Contracts", 27, UI.GOLD, "Cinzel", 600)); for j in J: v.add_child(UI.label("   %s.   %d of %d" % [j.x, int(j.h), int(j.n)], 23))
	v.add_child(UI.label(" ", 10)); v.add_child(UI.label("Other work", 27, UI.GOLD, "Cinzel", 600)); var n: int = Game.main.ks(); v.add_child(UI.label("The Gravedigger's Boy:   %d of 5 keepsakes found%s" % [n, ". Bring them to Tobias at the altar" if n == 5 and not Game.has("tobias_whole") else (". He remembers everything" if Game.has("tobias_whole") else "")], 23)); var b := 0; for i in 3: b += int(Game.has("bone%d" % i))
	v.add_child(UI.label("The Titan's Bones:   " + ("it walks when you call" if Game.has("titan_done") else ("%d of 3 taken from the crusaders" % b if Game.has("w6") else "the Ashfields lie behind a ward. Return at level 12")), 23))
	if Game.has("field_done"): v.add_child(UI.label("The Dawn Gate:   " + ["", "You gave her one hour", "She will call them out in order"][int(Game.flags.field_done)], 22, UI.INK))
	if Game.has("streets_done"): v.add_child(UI.label("The Long Avenue:   " + ("%d people got away over your head" if int(Game.flags.streets_done) == 1 else "%d got away before the ropes were cut") % Game.main.streets.away_(), 22, UI.INK))
	for i in 4: if Game.main.village.open_(i): v.add_child(UI.label("%s:   %s" % [Game.main.village.P(i).n, "There is a lamp still lit on the road, and nobody there but your dead" if Game.main.village.flag("vl_%d" % i) == 0 else ("%d of them left, and %d who know you well" % [Game.main.village.left(i).size(), Game.main.village.ids(i).filter(func(k): return Game.main.village.known(k) == 3).size()] if Game.main.village.lived(i) else "It is very quiet there now")], 22, UI.INK))
	if Game.main.brew.open_(): v.add_child(UI.label("The still-room:   " + ("%d of 11 brews found, and %d of 18 things that grow" % [Game.main.brew.known().size(), Game.main.brew.found().size()] if Game.has("br_met") else "There is a lean-to by the Paupers' Field, and somebody in it is saying \"Excuse me\""), 22, UI.INK))
	if Game.main.stacks.open_(): v.add_child(UI.label("The Library:   " + ["The College has a catalogue of the dead. There are steps down, round the side", "You put it back. She will read to you, if you ask", "You have the catalogue, and the librarian"][int(Game.flags.get("stacks_done", 0))], 22, UI.INK))
	if Game.level >= Shut.LV or Game.has("tc_saw"): v.add_child(UI.label("Tallowcross:   " + (["", "They poured nothing away. You did", "They are still in there, and very much better"][int(Game.flags.get("tc_done", 0))] if Game.main.tallow.done() else ("A shut town, at the far edge of the Ashfields" if Game.main.tallow.far() == 1 else "You have got as far as %s" % Shut.NAMES[Game.main.tallow.far()])), 22, UI.INK))
	if Game.main.nave.open_(): v.add_child(UI.label("The Last Service:   " + (["They are still singing in the cathedral. There is a side door, by the great ones", "You stood there for the whole of it", "She sings for you now"][int(Game.flags.get("nave_done", 0))]), 23))
	for r in 6:
		var c := 0
		for i in 3: c += int(Game.has("shrine%d_%d" % [r, i]))
		v.add_child(UI.label("Sun shrines of %s:   %d of 3 defiled" % [Data.REGIONS[r].replace("The A", "the A"), c], 23, UI.DIM if c == 3 else UI.INK))
	v.add_child(UI.label(" ", 10)); v.add_child(UI.label("The seven shores   (%d of 7 taken)" % Game.main.shore.tally(), 27, UI.GOLD, "Cinzel", 600))
	for j in 7:
		var k: String = Shore.ALL[j]; var D: Array = Data.SHORES[k]; if not Game.main.shore.open(j) and j < 6: continue
		v.add_child(UI.label("   %s.   %s" % [Game.main._pname(k), "Yours.   %s." % Data.AFTER[k][clampi(int(Game.flags.get("sx_" + k, 0)), 0, Data.AFTER[k].size() - 1)] if Game.main.shore.done(k) else ("%s Level %d." % [D[1], int(D[2])] if j < 6 or Game.main.shore.done("harbour") else "In the middle of the lake. You would need a ship.")], 22, UI.DIM if Game.has("sx_" + k) else UI.INK))
	v.add_child(UI.label("   Out of the lake:   %d of %d" % [Game.main.lake.caught(), Data.CATCH.size()], 22, UI.INK))
	v.add_child(UI.label(" ", 10)); v.add_child(UI.label("Small things noticed:   %d of %d" % [Game.main.life.seen(), Game.main.world.info.sights.size()], 23, UI.INK)); v.add_child(UI.label(" ", 10)); var gn := 0; for i in 6: gn += int(Game.has("rest%d" % i))
	v.add_child(UI.label("The restless   (%d of 6 answered)" % gn, 27, UI.GOLD, "Cinzel", 600))
	for i in 6:
		var q: Array = Data.RESTLESS[i]; var st := int(Game.flags.get("rest%d" % i, 0)); if st == 0 and int(q[6]) != 0 and not Game.has(["", "w1", "w2", "w3", "w4", "w6"][int(q[6])]): continue
		v.add_child(UI.label(["   Somebody is still waiting in %s, near %s." % [Data.REGIONS[int(q[6])], {"fields": "the wheat fields", "ws4": "the Dawnhold road"}.get(q[4], Game.main._pname(q[4]))], "   %s is at rest." % q[0], "   %s serves you." % q[0]][st], 22, UI.INK if st == 0 else UI.DIM))
	if Game.has("wy_met"):
		var W: Wyrm = Game.main.wyrm; v.add_child(UI.label(" ", 10)); v.add_child(UI.label("Old Marigold   (%s)" % ("she is up" if W.raised() else "%d of 6" % Crypt.count()), 27, UI.GOLD, "Cinzel", 600))
		for i in 6: v.add_child(UI.label("   %s, in %s.   %s" % [Crypt.NAME[i], Data.REGIONS[i].replace("The A", "the A"), "%s." % (Crypt.BONE[i][0] as String).capitalize().replace("Of", "of").replace("Her O", "Her o") if Crypt.has_(i) else "Level %d." % Crypt.LV[i]], 22, UI.DIM if Crypt.has_(i) else UI.INK))
		if W.raised(): v.add_child(UI.label("   Sky posts left: %d.   Balloons left: %d.   %s" % [Game.main.sky.posts_left(), Game.main.sky.bags_left(), "The sky is yours." if Game.main.sky.done() else ""], 22, UI.INK))
	v.add_child(UI.label(" ", 10)); v.add_child(UI.label("The ones who stayed   (%d of 6 heard)" % Game.main.stay.tally(), 27, UI.GOLD, "Cinzel", 600))
	for i in 6:
		var q: Dictionary = Data.STAYED[i]; var st: int = Game.main.stay.done(i); if st == 0 and not Game.main.stay.ready_(i): continue
		var r := HBoxContainer.new(); v.add_child(r); r.add_child(UI.label("   " + ("%s.   Somebody is not running away, %s." % [q.t, q.near] if st == 0 else "%s.   %s" % [q.t, ["You counted to a hundred.", "They ran."][st - 1] if i == 1 else ("%s %s." % ["Ned" if i == 4 else q.n, ["was left alone", "serves you"][st - 1]])]), 22, UI.INK if st == 0 else UI.DIM))
		if i == 3 and st > 0: r.add_child(UI.label("     ", 10)); r.add_child(UI.button("Read it", func(): leaf("The Last Book.   The only page", Game.main.stay.book(st - 1), true), 18, 130))
	v.add_child(UI.label(" ", 10)); var cn := 0; for k in Data.CHAMPIONS: cn += int(Game.has(k))
	v.add_child(UI.label("Champions of the living   (%d of 12)" % cn, 27, UI.GOLD, "Cinzel", 600))
	for k in Data.CHAMPIONS:
		var c: Array = Data.CHAMPIONS[k]; var ok: bool = int(c[3]) == 0 or Game.has(["", "w1", "w2", "w3", "w4", "w6"][int(c[3])]); if not ok: continue
		v.add_child(UI.label(("   %s, %s.   Dead." if Game.has(k) else "   %s, %s.   %s, near %s. Level %d.") % ([c[0], c[1]] if Game.has(k) else [c[0], c[1], Data.REGIONS[int(c[3])], Game.main._pname(c[5]) if Game.main._pname(c[5]) != "The road" else "the wheat fields", int(c[4])]), 22, UI.DIM if Game.has(k) else UI.INK))
	v.add_child(UI.label(" ", 10)); v.add_child(UI.label("Letters   (%d of %d)" % [Game.main.life.found(), Data.LORE.size()], 27, UI.GOLD, "Cinzel", 600))
	for i in Data.LORE.size(): if Game.has("lore%d" % i): var lb := UI.button(Data.LORE[i][0], func(): letter(i, true), 20, 560); lb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; v.add_child(lb)
	_halves(v); var t := int(Game.time); v.add_child(UI.label(" ", 10)); v.add_child(UI.label("Awake for %d:%02d:%02d    -    died %d time%s, not counting the first" % [t / 3600, t / 60 % 60, t % 60, Game.deaths, "" if Game.deaths == 1 else "s"], 21, UI.DIM, "CormorantGaramond-Italic"))

func _halves(v: VBoxContainer) -> void:
	## two columns, cut between the chapters where it comes out most even
	var secs := [[]]; var all := 0.0; var best := 1e9; var cut := 1; var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 44); var col := []
	for c in v.get_children():
		v.remove_child(c); if c is Label and c.text == " ": c.queue_free(); secs.append([]); continue
		secs[-1].append(c); all += 1.0
	var run := 0.0
	for i in secs.size(): run += secs[i].size() + 1.2; if absf(run * 2.0 - all - secs.size() * 1.2) < best: best = absf(run * 2.0 - all - secs.size() * 1.2); cut = i + 1
	for i in 2: var c := VBoxContainer.new(); c.add_theme_constant_override("separation", 5); c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; c.size_flags_stretch_ratio = 1.0; h.add_child(c); col.append(c)
	for i in secs.size():
		var c: VBoxContainer = col[int(i >= cut)]; if c.get_child_count() > 0: c.add_child(UI.label(" ", 10))
		for n in secs[i]:
			c.add_child(n); for l in [n] + n.get_children(): if l is Label and l.text.strip_edges() != "": l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l.custom_minimum_size.x = 200
	v.add_child(h)

func _lands() -> void:
	## how much of each of them you have had, what that is worth, and who is minding it
	var Q: Realm = Game.main.realm; var sc := ScrollContainer.new(); sc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); body.add_child(sc); var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 40); g.add_theme_constant_override("v_separation", 26); g.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.add_child(g)
	for r in 6:
		var v := VBoxContainer.new(); v.custom_minimum_size.x = 720; v.add_theme_constant_override("separation", 3); g.add_child(v)
		if not Q.open_(r): v.add_child(UI.label(Data.REGIONS[r], 27, UI.DIM, "Cinzel", 600)); v.add_child(UI.label("Behind a ward.   %s" % Data.RLV[r], 20, UI.DIM)); continue
		var k := Q.share(r); v.add_child(UI.label("%s   %d%%" % [Data.REGIONS[r], int(k * 100)], 27, UI.GOLD, "Cinzel", 600)); var b := ColorRect.new(); b.color = Color(.12, .15, .16); b.custom_minimum_size = Vector2(690, 9); v.add_child(b); var c := ColorRect.new(); c.color = UI.SOUL if k < 1.0 else UI.GOLD; c.size = Vector2(690 * k, 9); b.add_child(c)
		for s in [.3, .6]: var t := ColorRect.new(); t.color = Color(.9, .84, .7, .8); t.position = Vector2(690 * s, -2); t.size = Vector2(2, 13); b.add_child(t)
		var w := GridContainer.new(); w.columns = 2; w.add_theme_constant_override("h_separation", 26); w.add_theme_constant_override("v_separation", -3); v.add_child(w)
		for q in Q.tally(r):
			var all_: bool = q[1] >= q[2]; var row := HBoxContainer.new(); row.custom_minimum_size.x = 332; w.add_child(row); var t := UI.label(q[0], 20, UI.SOUL if all_ else UI.INK); t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; row.add_child(t); row.add_child(UI.label("done" if all_ else "%d of %d" % [q[1], q[2]] if int(q[2]) > 1 else "not yet", 20, UI.SOUL if all_ else UI.GOLD if int(q[1]) > 0 else UI.DIM))
		for i in 3: var ll := UI.label("%s   %s" % [["At 30%:", "At 60%:", "All of it:"][i], ["it tells you where its chests are", "+1 command, +1 skill point", "%s:  %s" % [Realm.WHOLE[r][0], Realm.WHOLE[r][2]]][i]], 20, UI.SOUL if Game.has("realm%d_%d" % [r, i]) else UI.DIM); ll.custom_minimum_size.x = 690; ll.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(ll)
		var m := Q.minder(r); var e := Q.fit()
		if not m.is_empty(): var y := UI.button("%s is minding it   (call back)" % m.e.name, func(): Q.recall(r); book("lands"), 19, 560); y.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; y.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; v.add_child(y)
		elif Game.has("fallen%d" % r): var z := UI.button("Leave %s in charge   (sends souls back)" % e.name if not e.is_empty() else "You have nobody to leave here", func(): Q.leave(r, Q.fit()); book("lands"), 19, 560); z.disabled = e.is_empty(); z.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; z.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; v.add_child(z)
var vil := -1
func _people() -> void:
	## everybody that you have said good morning to
	var V: Village = Game.main.village; var v := VBoxContainer.new(); v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); v.add_theme_constant_override("separation", 8); body.add_child(v); if vil < 0: vil = maxi(V.on, 0) if V.on >= 0 else (range(4).filter(func(i): return V.lived(i)) + [0])[0]
	var h := HBoxContainer.new(); h.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_theme_constant_override("separation", 14); v.add_child(h)
	for i in 4:
		var b := UI.button("%s%s" % [V.P(i).n, "" if not V.open_(i) else ("   (%d left)" % V.left(i).size() if V.lived(i) else ("   (empty)" if V.ended(i) else ""))], func(): vil = i; book("people"), 21, 340); b.disabled = i == vil; h.add_child(b); if i == vil: b.add_theme_color_override("font_disabled_color", UI.SOUL)
	var note := func(t: String, z := 23, c := UI.DIM) -> void: var l := UI.label(t, z, c, "CormorantGaramond-Italic"); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(l)
	if not V.open_(vil): note.call("%s has not fallen yet. When it has, and it is quiet, there will be a lamp by the road." % Data.REGIONS[V.P(vil).land]); return
	if not V.lived(vil) and not V.ended(vil): note.call("Nobody lives there now but your dead. Go to the last lamp on the road, take them out of it, and leave the gate open. The living always come back to where they were happy."); return
	note.call("%d know you by sight.   %d walked out to you.   %d were sent home.   %d did not get the choice.%s" % [V.ids(vil).filter(func(k): return Game.has("vm_" + k)).size(), V.ids(vil).filter(func(k): return V.st(k) == 2).size(), V.spared(vil), V.ids(vil).filter(func(k): return V.st(k) == 3).size(), "" if not Game.has("vrang_%d" % vil) else "   They have rung the bell for you."], 22)
	var sc := ScrollContainer.new(); sc.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(sc); var g := GridContainer.new(); g.columns = 2; g.size_flags_horizontal = Control.SIZE_EXPAND_FILL; g.add_theme_constant_override("h_separation", 34); g.add_theme_constant_override("v_separation", 12); sc.add_child(g)
	for id in V.ids(vil):
		var q: Dictionary = Census.FOLK[id]; var met := Game.has("vm_" + id); var s := V.st(id); var c := VBoxContainer.new(); c.custom_minimum_size.x = 716; c.add_theme_constant_override("separation", -1); g.add_child(c); var r := HBoxContainer.new(); c.add_child(r)
		var n := UI.label(q.n if met or s > 1 else (q.what as String).substr(0, 1).to_upper() + (q.what as String).substr(1), 25, UI.GOLD if s < 2 else (UI.SOUL if s == 2 else UI.DIM), "Cinzel", 600); n.size_flags_horizontal = Control.SIZE_EXPAND_FILL; r.add_child(n); r.add_child(UI.label(["", "By the last lamp, tonight", "Walked out to you", "Killed", "Sent home"][s], 20, [UI.DIM, UI.GOLD, UI.SOUL, UI.BAD, Color(.7, .85, 1.0)][s], "CormorantGaramond-Italic"))
		for i in 3:
			var t: String = q.k[i] if V.knows(id, i) else ["Say good morning.", "Somebody else would know.", "It would take a favour, or a game, or standing still where they are talking."][i]
			if i == 1 and not V.knows(id, 1): var w: Array = V.ids(vil).filter(func(k): return Census.FOLK[k].about == id and Game.has("vm_" + k)); if not w.is_empty(): t = "%s would know." % Census.FOLK[w[0]].n
			var l := UI.label(t, 20, UI.INK if V.knows(id, i) else Color(.42, .4, .37), "CormorantGaramond" if V.knows(id, i) else "CormorantGaramond-Italic"); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = 700; c.add_child(l)
		for w in Census.TIES: if id in [w[0], w[1]]: var o: String = w[1] if w[0] == id else w[0]; if met and Game.has("vm_" + o): c.add_child(UI.label("%s:  %s" % [Census.TIE[w[2]], Census.FOLK[o].n], 19, Color(.8, .66, .5)))
		if s == 2: var l := UI.label(q.do, 20, UI.SOUL, "CormorantGaramond-Italic"); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = 700; c.add_child(l)

# ------------------------------------------------------------------ bones
var dice := {}
func bones(id: String) -> void: dice = {"id": id, "you": 0, "them": 0, "run": 0, "mine": true, "face": 0, "say": "First to forty. Throw as often as you like, and keep it when you have had enough. A one takes the lot."}; _bones()
func _bones() -> void:
	_reset(.5); page = "bones"; _pause(true); var n: String = Census.FOLK[dice.id].n; var p := _center(760, "Bones, with %s" % n); var h := HBoxContainer.new(); h.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_theme_constant_override("separation", 40); p.add_child(h)
	for q in [["You", dice.you, dice.mine], ["", 0, false], [n, dice.them, not dice.mine]]:
		if q[0] == "": h.add_child(_die(dice.face)); continue
		var c := VBoxContainer.new(); c.custom_minimum_size.x = 230; h.add_child(c); for z in [[q[0], 24, UI.GOLD if q[2] else UI.DIM], [str(q[1]), 58, UI.INK], ["+ %d" % dice.run if q[2] else " ", 26, UI.SOUL]]: var l := UI.label(z[0], z[1], z[2], "Cinzel", 600); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; c.add_child(l)
	var t := UI.label(dice.say, 23, UI.INK, "CormorantGaramond-Italic"); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; t.custom_minimum_size = Vector2(680, 64); p.add_child(t); var b := HBoxContainer.new(); b.alignment = BoxContainer.ALIGNMENT_CENTER; b.add_theme_constant_override("separation", 18); p.add_child(b)
	var x := UI.button("Throw", func(): _throw(), 25, 220); var y := UI.button("Keep %d" % dice.run, func(): _keep(), 25, 220); b.add_child(x); b.add_child(y); b.add_child(UI.button("Get up", close, 22, 160)); x.disabled = not dice.mine; y.disabled = not dice.mine or dice.run == 0; if dice.mine: UI.focus(x)
func _die(n: int) -> Control:
	var c := Control.new(); c.custom_minimum_size = Vector2(110, 110); c.draw.connect(func():
		c.draw_style_box(UI.box(Color(.86, .8, .66), Color(.4, .34, .24), 3, 16, 0), Rect2(5, 5, 100, 100))
		for q in {1: [[1, 1]], 2: [[0, 0], [2, 2]], 3: [[0, 0], [1, 1], [2, 2]], 4: [[0, 0], [2, 0], [0, 2], [2, 2]], 5: [[0, 0], [2, 0], [1, 1], [0, 2], [2, 2]], 6: [[0, 0], [2, 0], [0, 1], [2, 1], [0, 2], [2, 2]]}.get(n, []): c.draw_circle(Vector2(29 + q[0] * 26, 29 + q[1] * 26), 8.5, Color(.55, .06, .04) if n == 1 else Color(.1, .08, .07)))
	return c
func _throw() -> void:
	var r := randi_range(1, 6); dice.face = r; Sfx.ui("bones", -4, randf_range(.9, 1.15)); var n: String = "You" if dice.mine else Census.FOLK[dice.id].n
	if r == 1:
		dice.say = "%s threw a one. That is all of it gone." % n; dice.run = 0; dice.mine = not dice.mine; _bones(); if not dice.mine: _theirs()
	else: dice.run += r; dice.say = "%s threw a %s." % [n, ["", "", "two", "three", "four", "five", "six"][r]]; _bones()
func _keep() -> void:
	var w := "you" if dice.mine else "them"; dice[w] += dice.run; dice.say = "%s kept %d." % ["You" if dice.mine else Census.FOLK[dice.id].n, dice.run]; dice.run = 0
	if dice[w] >= 40: var id: String = dice.id; var won: bool = dice.mine; dice = {}; close(); Game.main.village.bones_over(id, won); return
	dice.mine = not dice.mine; _bones(); if not dice.mine: _theirs()
func _theirs() -> void:
	## they each have their own idea of when to stop
	var id: String = dice.id
	while page == "bones" and not dice.is_empty() and not dice.mine:
		await get_tree().create_timer(.95 if not Game.director.fast else .01, true, false, true).timeout; if page != "bones" or dice.is_empty() or dice.id != id or dice.mine: return
		if dice.run >= int(Census.FOLK[id].bones) or dice.them + dice.run >= 40: _keep(); return
		_throw()
# ------------------------------------------------------------------ the pot
var pot: Pot; var side: VBoxContainer; var form := 0
func brewing() -> void:
	_reset(.8); page = "brew"; _pause(true); pot = Pot.new(); pot.form = form; Game.main.brew.pot = pot; var f := UI.panel(UI.box(Color(.026, .027, .035, .97), Color(.45, .38, .27), 2, 4, 20)); root.add_child(UI.anchor(f, .5, .5, .5, .5, -810, -450, 810, 450)); var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 26); f.add_child(h)
	h.add_child(pot); pot.size_flags_vertical = Control.SIZE_SHRINK_CENTER; side = VBoxContainer.new(); side.add_theme_constant_override("separation", 7); side.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(side); pot.turned.connect(_word); Sfx.ui("bubble", -8); if not Game.has("br_read"): Game.put("br_read"); Game.main.brew.gall("ga4", true)
	_brew()
var word: Label; var word2: Label
func _word() -> void:
	## what it looks like it is going to be
	if word == null or not is_instance_valid(word) or pot == null: return
	var w := pot.what(); var k: String = w[0]; var B: Brew = Game.main.brew; var kn := B.known().has(k)
	if pot.put.is_empty(): word.text = "The pot is clean"; word2.text = "Put something in, and see which way it pulls. Hold Stir to go along with it. Keep out of the scum."
	elif k == "soup": word.text = "Soup, so far" if pot.spoilt < 3 else "It has caught.  Soup"; word2.text = "%d of %d in the pot%s" % [pot.put.filter(func(q): return q[0] != "~").size(), Herbal.FULL, "" if pot.spoilt == 0 else ".   It has caught %s" % ["", "once", "twice", "and that is that"][mini(pot.spoilt, 3)]]
	else: word.text = "%s   %s" % [Herbal.MAKES[k].n if kn else "Something", ["", "*", "* *", "* * *"][w[1]]]; word2.text = (Herbal.MAKES[k].d[pot.form] as String) if kn else "You will not know what it is until you take it off."
	word.add_theme_color_override("font_color", Herbal.MAKES[k].c.lightened(.25) if k != "soup" and kn else UI.GOLD)
func _brew() -> void:
	## everything that is not the pot
	var B: Brew = Game.main.brew; UI.clear(side); word = UI.label("", 31, UI.GOLD, "Cinzel", 600); side.add_child(word); word2 = UI.label("", 21, UI.INK, "CormorantGaramond-Italic"); word2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; word2.custom_minimum_size = Vector2(700, 54); side.add_child(word2); _word()
	var r := HBoxContainer.new(); r.add_theme_constant_override("separation", 10); side.add_child(r)
	for i in 3:
		var b := UI.button("%s, %s" % [Herbal.FORM[i], Herbal.VERB[i]], func(): _form(i), 19, 226); b.disabled = i == pot.form or pot.done; r.add_child(b); if i == pot.form: b.add_theme_color_override("font_disabled_color", [Color(.6, .95, .85), Color(1.0, .82, .4), Color(1.0, .45, .4)][i])
	var g := GridContainer.new(); g.columns = 3; g.add_theme_constant_override("h_separation", 8); g.add_theme_constant_override("v_separation", 5); side.add_child(g); var first: Button = null
	for k in Herbal.HERBS:
		var n := B.have(k); var fd: bool = k in B.found(); var b := UI.button("", func(): if B.drop(pot, k): _brew(), 18, 230); b.custom_minimum_size.y = 50; b.set_meta("herb", k); b.disabled = n <= 0 or pot.done or pot.put.size() >= Herbal.FULL; g.add_child(b); if first == null and not b.disabled: first = b
		if not fd: b.text = "- - -"; _hot(b, func(): return "Something that grows in %s." % (Data.REGIONS[Herbal.HERBS[k].r] as String).replace("The A", "the A")); continue
		var ic := UI.icon("hb_" + k, 40); ic.position = Vector2(5, 5); ic.size = Vector2(40, 40); b.add_child(ic); var l := UI.label(Herbal.HERBS[k].n, 18, UI.INK if n > 0 else UI.DIM); l.position = Vector2(50, 3); b.add_child(l); var c := UI.label("%d" % n, 17, UI.SOUL if n > 0 else UI.DIM, "Cinzel", 700); c.position = Vector2(50, 25); b.add_child(c)
		var a := Control.new(); a.position = Vector2(200, 25); a.mouse_filter = Control.MOUSE_FILTER_IGNORE; var v := Vector2(Herbal.HERBS[k].v[0], -Herbal.HERBS[k].v[1]); a.draw.connect(func(): var e := v * 48.0; a.draw_line(-e * .5, e * .5, Color(1, .93, .7, .85), 2.4, true); a.draw_circle(e * .5, 4.0, Color(1, .93, .7, .95))); b.add_child(a); _hot(b, func(): return "[b]%s[/b]\n%s\n[color=#8a8]%s[/color]" % [Herbal.HERBS[k].n, Herbal.HERBS[k].d, Data.REGIONS[Herbal.HERBS[k].r]])
	var w := HBoxContainer.new(); w.add_theme_constant_override("separation", 10); side.add_child(w)
	if not pot.done:
		var s := UI.button("Stir   (hold)", func(): pass, 23, 200); s.button_down.connect(func(): pot.stirring = true); s.button_up.connect(func(): pot.stirring = false); s.disabled = pot.put.is_empty(); w.add_child(s)
		w.add_child(UI.button("Ground" if pot.ground else "Whole", func(): pot.ground = not pot.ground; Sfx.ui("grind", -10); _brew(), 20, 130)); _hot(w.get_child(1), func(): return "Whole, it goes gently. Ground up first, it pulls half as far again."); var z := UI.button("Water it   (%d)" % pot.water, func(): pot.thin(); Sfx.ui("pour", -8); _brew(), 20, 160); z.disabled = pot.water <= 0 or pot.put.is_empty(); w.add_child(z); var o := UI.button("Take it off", take_off, 23, 170); o.disabled = pot.put.is_empty(); w.add_child(o)
		if first == null: first = s
	else: first = UI.button("Clean the pot", brewing, 23, 230); w.add_child(first)
	if pot.done: w.add_child(UI.button("Leave", close, 20, 110))
	var K: Array = Herbal.MAKES.keys().filter(func(k): return B.known().has(k)); var t := UI.label("The same again   (%d of 11 found, and %d of %d bottles on your belt)" % [K.size(), B.held(), B.cap()], 20, UI.DIM); side.add_child(t); var q := GridContainer.new(); q.columns = 4; q.add_theme_constant_override("h_separation", 8); q.add_theme_constant_override("v_separation", 5); side.add_child(q)
	for k in K:
		var b := UI.button("%s  %s" % [Herbal.MAKES[k].n, "*".repeat(int(B.known()[k].q))], func(): var n := B.again(k, pot.form); if n > 0: Game.toast.emit("+%d   %s" % [n, B.name_(B.key(k, pot.form, int(B.known()[k].q)))], "soul"); _brew(), 17, 172); b.disabled = not B.can_again(k); q.add_child(b); _hot(b, func(): return "[b]%s[/b], %s\n%s\n[color=#8a8]%s[/color]" % [Herbal.MAKES[k].n, Herbal.VERB[pot.form], Herbal.MAKES[k].d[pot.form], ", ".join(B.cost(k).keys().map(func(h): return "%d %s" % [int(B.cost(k)[h]), Herbal.HERBS[h].n]))])
	if first and not Input.get_connected_joypads().is_empty(): UI.focus(first)
func _form(i: int) -> void:
	form = i; pot.form = i; Sfx.ui("pour", -10); if i > 0 and not Game.has("br_form%d" % i): Game.put("br_form%d" % i); Game.main.brew.gall(["", "ga11", "ga12"][i], true)
	_brew()
func take_off() -> void:
	var a: Array = Game.main.brew.off(pot); if a.is_empty(): return
	_brew(); word.text = "%d  %s   %s" % [a[2], "bottles of soup" if a[0] == "soup" else "bottles of " + (Herbal.MAKES[a[0]].n as String), "" if a[0] == "soup" else ["", "*", "* *", "* * *"][a[1]]]; word2.text = Herbal.MAKES[a[0]].d[pot.form] if a[2] > 0 else "There is no room on your belt. She has poured it on the roses."
func sow(i: int) -> void:
	## one in the ground, and four of it in five minutes
	_reset(.6); page = "sow"; _pause(true); var B: Brew = Game.main.brew; var p := _center(860, "What will you put in it?"); var g := GridContainer.new(); g.columns = 3; g.add_theme_constant_override("h_separation", 10); g.add_theme_constant_override("v_separation", 8); p.add_child(g); var L: Array = Herbal.HERBS.keys().filter(func(k): return B.have(k) > 0)
	for k in L: g.add_child(UI.button("%s   %d" % [Herbal.HERBS[k].n, B.have(k)], func(): close(); B.sow(i, k), 20, 260))
	if L.is_empty(): p.add_child(UI.label("You have not got anything to plant.", 23, UI.DIM))
	var z := UI.button("Nothing", close, 20, 200); p.add_child(z); UI.focus(g.get_child(0) if not L.is_empty() else z)
var home := "errands"; var trip := ""; var party: Array = []
func home_(k: String) -> void: home = k; book("home")
func _home() -> void:
	## the place itself: what it has become, who is in bed, who is out, and what could still go up
	var T: Town = Game.main.town; var hb := HBoxContainer.new(); hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); hb.add_theme_constant_override("separation", 30); body.add_child(hb); var L := VBoxContainer.new(); L.custom_minimum_size.x = 420; L.add_theme_constant_override("separation", 7); hb.add_child(L)
	var wrap := func(t: String, z: int, c: Color, w := 410.0, it := false) -> Label: var l := UI.label(t, z, c, "CormorantGaramond-Italic" if it else "CormorantGaramond"); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = w; return l
	var r := T.rank(); var p := T.pride(); L.add_child(UI.label(Parish.RANKS[r][0], 36, UI.GOLD, "Cinzel", 700)); L.add_child(wrap.call("The Paupers' Field, Gravemoor", 21, UI.DIM, 410.0, true)); var nx: int = int(Parish.RANKS[mini(r + 1, 5)][1]); var lo: int = int(Parish.RANKS[r][1]); var k := clampf(float(p - lo) / maxi(nx - lo, 1), 0, 1) if r < 5 else 1.0
	var b := ColorRect.new(); b.color = Color(.12, .15, .16); b.custom_minimum_size = Vector2(400, 9); L.add_child(b); var c := ColorRect.new(); c.color = UI.SOUL if r < 5 else UI.GOLD; c.size = Vector2(400 * k, 9); b.add_child(c); L.add_child(wrap.call("Pride  %d%s" % [p, "" if r == 5 else "  of  %d" % nx], 21, UI.INK)); L.add_child(wrap.call("It grows with what you build and put up, who sleeps here, who is glad to come, and what you have done.", 18, UI.DIM, 410.0, true))
	for i in range(1, 6): L.add_child(wrap.call("%s:  %s" % [Parish.RANKS[i][0], Parish.RANKS[i][2]], 19, UI.SOUL if i <= r else UI.DIM))
	L.add_child(UI.label(" ", 6)); var S := Parish.VISIT.keys().filter(func(q): return Game.has("tw_v_" + q)); L.add_child(wrap.call("Came to the gate:  %d of %d" % [S.size(), Parish.VISIT.size()], 21, UI.INK)); L.add_child(wrap.call("Stayed:  %s" % (", ".join(S.filter(func(q): return int(Game.flags.get("tw_v_" + q, 0)) == 2).map(func(q): return Parish.VISIT[q].n)) if S.any(func(q): return int(Game.flags.get("tw_v_" + q, 0)) == 2) else "nobody yet"), 19, UI.DIM)); L.add_child(wrap.call("Errands run:  %d.   Different ones done well:  %d of %d" % [int(Game.flags.get("tw_n", 0)), T.done(), Parish.ERRANDS.size()], 19, UI.DIM)); L.add_child(UI.label(" ", 6)); L.add_child(UI.button("The buildings", necropolis, 20, 400))
	var V := VBoxContainer.new(); V.size_flags_horizontal = Control.SIZE_EXPAND_FILL; V.add_theme_constant_override("separation", 10); hb.add_child(V); var tb := HBoxContainer.new(); tb.add_theme_constant_override("separation", 12); V.add_child(tb)
	for q in [["errands", "Errands   %d of %d out" % [T.out().size(), T.slots()]], ["beds", "Beds   %d of %d" % [T.beds().size(), T.cap()]], ["grounds", "The grounds   %d of %d" % [Parish.GROUNDS.keys().filter(func(z): return T.has_(z)).size(), Parish.GROUNDS.size()]]]:
		var t := UI.button(q[1], func(): trip = ""; home_(q[0]), 20, 345); tb.add_child(t); if home == q[0]: t.disabled = true; t.add_theme_color_override("font_disabled_color", UI.SOUL)
	if not T.open_(): V.add_child(wrap.call("There is nothing to look after yet. Come back when Captain Hale is dead.", 23, UI.DIM, 900.0, true)); return
	var sc := ScrollContainer.new(); sc.size_flags_vertical = Control.SIZE_EXPAND_FILL; sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; V.add_child(sc); var g := VBoxContainer.new(); g.size_flags_horizontal = Control.SIZE_EXPAND_FILL; g.add_theme_constant_override("separation", 9); sc.add_child(g)
	match home:
		"errands": _errands(g, T, wrap)
		"beds": _bedding(g, T, wrap)
		"grounds": _grounds(g, T, wrap)
func _row(g: Container, col: Color) -> VBoxContainer: var p := UI.panel(UI.box(Color(.045, .045, .056, .8), col, 1, 3, 11)); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; g.add_child(p); var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 1); p.add_child(v); return v
const HAND := {"many": "a few pairs of hands", "strong": "somebody strong", "ghost": "somebody who does not need the door", "nose": "a good nose", "dry": "somebody who does not breathe", "aim": "a good shot", "fire": "somebody who is on fire"}
func _errands(g: VBoxContainer, T: Town, wrap: Callable) -> void:
	if trip != "": _party(g, T, wrap); return
	for q in T.back():
		var v := _row(g, UI.GOLD); var h := HBoxContainer.new(); v.add_child(h); var n := UI.label("They are back:  %s" % Parish.ERRANDS[q.id].h, 23, UI.GOLD, "Cinzel", 600); n.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(n); h.add_child(UI.button("Hear about it", _hear.bind(q), 18, 190))
	for q in T.out(): var v := _row(g, Color(.3, .45, .38)); var s := int(float(q.end) - Game.time); v.add_child(UI.label("%s   -   back in %d:%02d" % [Parish.ERRANDS[q.id].h, s / 60, s % 60], 21, UI.SOUL)); v.add_child(wrap.call(", ".join(q.who.map(func(e): return e.name)), 18, UI.DIM, 980.0))
	for id in Parish.ERRANDS:
		var E: Dictionary = Parish.ERRANDS[id]; if not Game.main.realm.open_(int(E.r)) or T.parties().any(func(q): return q.id == id): continue
		var v := _row(g, Color(.28, .25, .2)); var h := HBoxContainer.new(); v.add_child(h); var n := UI.label("%s%s" % [E.h, "   (done before)" if Game.has("tw_e_" + id) else ""], 22, UI.INK if not Game.has("tw_e_" + id) else UI.DIM, "Cinzel", 600); n.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(n); var b := UI.button("Send somebody", func(): trip = id; party = T.pick(id); home_("errands"), 18, 190); b.disabled = T.out().size() >= T.slots(); h.add_child(b)
		v.add_child(wrap.call(E.why, 20, UI.INK, 980.0, true)); v.add_child(wrap.call("%s.   It wants %s%s.   %d minutes.   %d souls, if it goes well%s" % [Data.REGIONS[int(E.r)], HAND[E.w], ", %d of them" % int(E.n) if int(E.n) > 1 and E.w == "many" else (", and plenty of it" if int(E.n) > 2 else ""), int(E.t), T.pay(id, true), "" if Game.level >= int(E.lv) else ".   It would go better at level %d" % int(E.lv)], 18, UI.DIM, 980.0))
func _party(g: VBoxContainer, T: Town, wrap: Callable) -> void:
	## who is going
	var E: Dictionary = Parish.ERRANDS[trip]; party = party.filter(func(e): return e in T.beds() or e in Game.roster); g.add_child(UI.label(E.h, 27, UI.GOLD, "Cinzel", 600)); g.add_child(wrap.call(E.why, 21, UI.INK, 980.0, true)); var o := T.odds(trip, party); var say := "Nobody has been asked yet" if party.is_empty() else ("It will go well" if o > .85 else ("It ought to go well" if o > .65 else ("It could go either way" if o > .4 else "It will not go well")))
	g.add_child(wrap.call("It wants %s.   Up to %d may go.   %s." % [HAND[E.w], T.most(trip), say], 21, UI.SOUL if o > .65 else (UI.GOLD if o > .4 else UI.BAD), 980.0)); var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 12); g.add_child(h); var b := UI.button("Off you go", _off, 21, 240); b.disabled = party.is_empty(); h.add_child(b); h.add_child(UI.button("Not now", func(): trip = ""; home_("errands"), 21, 200))
	var gr := GridContainer.new(); gr.columns = 3; gr.add_theme_constant_override("h_separation", 10); gr.add_theme_constant_override("v_separation", 8); g.add_child(gr); var A: Array = T.beds() + Game.roster.filter(func(e): return not e.has("bound") and not e.has("down")); A.sort_custom(func(x, y): return T.worth(x, E.w) * 10 + Data.tier(x) > T.worth(y, E.w) * 10 + Data.tier(y))
	for e in A:
		var on: bool = e in party; var w: int = T.worth(e, E.w); var bt := UI.button("%s%s\n%s%s" % ["\u2713  " if on else "", e.name, Data.rank_name(e), "" if e in T.beds() else "   (with you)"], _join.bind(e), 17, 332); bt.add_theme_color_override("font_color", UI.SOUL if on else (UI.INK if w > 0 else UI.DIM)); gr.add_child(bt)
func _off() -> void:
	if Game.main.town.send(trip, party): trip = ""; party = []
	home_("errands")
func _join(e: Dictionary) -> void:
	if e in party: party.erase(e)
	elif party.size() < Game.main.town.most(trip): party.append(e)
	home_("errands")
func _hear(q: Dictionary) -> void: var T: Town = Game.main.town; var h: String = Parish.ERRANDS[q.id].h; var t := T.hear(q); Sfx.ui("page"); leaf(h, t)
func _bedding(g: VBoxContainer, T: Town, wrap: Callable) -> void:
	## two lists, and a name goes from one to the other
	var still: bool = Game.main.fight_hold <= 0 and not Game.main.deep.on; g.add_child(wrap.call("Whoever is in bed does not count towards your command (%d of %d), and learns a little by lying still. They come when they are called." % [Game.used(), Game.command()] if still else "Not while you are fighting, or under the ground.", 20, UI.DIM, 980.0, true)); var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 22); g.add_child(h)
	for side in 2:
		var v := VBoxContainer.new(); v.custom_minimum_size.x = 490; v.add_theme_constant_override("separation", 6); h.add_child(v); var A: Array = (T.beds() if side == 0 else Game.roster.filter(func(e): return not e.has("bound") and not e.has("down"))).duplicate(); A.sort_custom(func(x, y): return Data.tier(x) * 1000 + int(x.get("kills", 0)) > Data.tier(y) * 1000 + int(y.get("kills", 0))); v.add_child(UI.label("In bed   (%d of %d)" % [T.beds().size(), T.cap()] if side == 0 else "On their feet", 24, UI.GOLD, "Cinzel", 600)); if A.is_empty(): v.add_child(UI.label("Nobody", 20, UI.DIM))
		for e in A:
			var c := _row(v, Color(.28, .25, .2)); var hh := HBoxContainer.new(); hh.add_theme_constant_override("separation", 10); c.add_child(hh); hh.add_child(UI.icon("un_" + e.kind, 46)); var m := VBoxContainer.new(); m.size_flags_horizontal = Control.SIZE_EXPAND_FILL; m.add_theme_constant_override("separation", -4); hh.add_child(m); var nl := UI.label(e.name, 20, UI.INK, "Cinzel", 600); nl.clip_text = true; m.add_child(nl); m.add_child(UI.label("%s.   %d kill%s" % [Data.rank_name(e), int(e.get("kills", 0)), "" if int(e.get("kills", 0)) == 1 else "s"], 17, [UI.DIM, Color(.5, .95, 1), Color(.78, .6, 1)][Data.tier(e)]))
			var b := UI.button("Get up" if side == 0 else "To bed", func(): T.wake(e) if side == 0 else T.tuck(e); home_("beds"), 16, 110); b.disabled = not still or side == 1 and T.beds().size() >= T.cap(); hh.add_child(b)
func _grounds(g: VBoxContainer, T: Town, wrap: Callable) -> void:
	for k in Parish.GROUNDS:
		var G: Dictionary = Parish.GROUNDS[k]; var on: bool = T.has_(k); if not on and int(G.c) == 0: continue
		var v := _row(g, Color(.3, .45, .38) if on else Color(.28, .25, .2)); var h := HBoxContainer.new(); v.add_child(h); var n := UI.label(G.n, 22, UI.SOUL if on else UI.INK, "Cinzel", 600); n.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(n)
		if not on: var b := UI.button("Put it up   %d" % int(G.c), func(): T.buy(k); home_("grounds"), 18, 220); b.disabled = Game.souls < int(G.c); h.add_child(b)
		var give: String = ",  ".join(G.k.keys().map(func(z): return {"ess": "+%d essence" % int(G.k[z]), "hp": "+%d life" % int(G.k[z]), "crit": "+%d%% critical" % int(float(G.k[z]) * 100), "cdr": "spells return %d%% faster" % int(float(G.k[z]) * 100), "minion": "your dead are %d%% stronger" % int(float(G.k[z]) * 100)}[z])); v.add_child(wrap.call("%s%s" % [G.d, "   %s." % give if give != "" else ""], 20, UI.DIM, 980.0, true))
func _deeds() -> void:
	## what you have done, and who you have done it with
	var L: Node = Game.main.legend; var hb := HBoxContainer.new(); hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); hb.add_theme_constant_override("separation", 26); body.add_child(hb); var col := func(w: float) -> VBoxContainer: var sc := ScrollContainer.new(); sc.custom_minimum_size.x = w; sc.size_flags_vertical = Control.SIZE_EXPAND_FILL; sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; hb.add_child(sc); var v := VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.add_theme_constant_override("separation", 7); sc.add_child(v); return v
	var a: VBoxContainer = col.call(750.0); var N: Notice = Game.main.notice; a.add_child(UI.label("The living call you %s.   There %s." % [Data.FAME[maxi(N.stage(), 0)][1], "is no longer a reward" if N.stage() >= 4 else "is a reward of %d crowns" % N.price() if N.stage() > 0 else "is no reward yet"], 23, UI.INK, "CormorantGaramond-Italic")); var n: int = Data.DEEDS.filter(func(d): return Game.has("dd_" + d[0])).size(); a.add_child(UI.label("Deeds   (%d of %d)" % [n, Data.DEEDS.size()], 27, UI.GOLD, "Cinzel", 600))
	for d in Data.DEEDS: var ok: bool = Game.has("dd_" + d[0]); a.add_child(UI.label(d[1], 22, UI.SOUL if ok else UI.INK, "Cinzel", 600)); a.add_child(UI.label("   %s   %s" % [d[2], "Done." if ok else "%d / %d.   Pays %d souls" % [mini(L.tally(d[3]), int(d[4])), int(d[4]), int(d[5])]], 19, UI.DIM))
	for l in a.get_children(): l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var b: VBoxContainer = col.call(740.0); b.add_child(UI.label("The Book of the Dead", 27, UI.GOLD, "Cinzel", 600))
	for g in L.grudges(): b.add_child(UI.label("%s killed you%s, and is waiting." % [g.name, "" if int(g.n) < 2 else " %d times" % int(g.n)], 21, Color(1, .5, .42)))
	for k in Data.TIERS:
		var c := int(Game.flags.get("rz_" + k, 0)); var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 14); b.add_child(row); row.add_child(UI.icon("un_" + k if c > 0 else "", 62)); var v := VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.add_theme_constant_override("separation", 0); row.add_child(v); v.add_child(UI.label("%s   %d raised" % [Data.UNITS[k].n, c] if c > 0 else "Not yet raised", 22, UI.INK if c > 0 else UI.DIM, "Cinzel", 600)); var t := UI.label(Data.UNITS[k].get("desc", "") + "   They become the %s, and then the %s." % Data.TIERS[k] + _knows(k, c) if c > 0 else "Raised from %s." % many_from(k), 19, UI.DIM); t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(t)
	for l in b.find_children("*", "Label", true, false): l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_child(UI.label(" ", 8)); b.add_child(UI.label("The ones who came before", 27, UI.GOLD, "Cinzel", 600))
	for i in 6: var st := int(Game.flags.get("six%d" % i, 0)); var t := UI.label([("%s.   A barrow by %s, level %d." % [Data.SIX[i][0], Data.SIX[i][2], Data.SIX[i][3]]), "%s.   You drank what was left." % Data.SIX[i][0], Data.SIX[i][6]][st], 20, UI.DIM if st != 2 else UI.INK); t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; b.add_child(t)
func _knows(k: String, c: int) -> String:
	## how well you know what they are thinking
	var n := Game.kin(k); return ("   You know them: they %s." % ", ".join(Data.KIN.slice(0, n)) if n > 0 else "") + ("   At %d they %s." % [Data.KIN_AT[n], Data.KIN[n]] if n < 3 else "")
func many_from(k: String) -> String:
	if k == "drowned": return "a villager, within sight of the lake"
	for u in Data.UNITS: if Data.UNITS[u].get("raise", "") == k: return "the " + (Data.UNITS[u].n as String).to_lower()
	return "three corpses, with thread" if k != "neighbour" else "somebody in one of the villages"
func _under(d: Deep) -> void:
	## a map of what you have walked through
	var o := Control.new(); o.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); body.add_child(o); o.draw.connect(func():
		var s := 16.5; var at := func(p: Vector3) -> Vector2: return Vector2((p.x - Deep.X0 + Deep.NC) / 2.0, (p.z + Deep.NC) / 2.0) * s + Vector2(30, 30)
		for k in Deep.NC * Deep.NC: if d.walk[k] and d.seen_[k]: o.draw_rect(Rect2(Vector2(k % Deep.NC, k / Deep.NC) * s + Vector2(30, 30), Vector2(s + .5, s + .5)), Color(.2, .21, .23))
		for m in d.markers(): var c: Vector2 = at.call(m.pos); o.draw_circle(c, 8, m.col)
		var q: Vector2 = at.call(Game.player.global_position); var a: float = -Game.player.yaw; o.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -15).rotated(a), q + Vector2(9, 10).rotated(a), q + Vector2(0, 5).rotated(a), q + Vector2(-9, 10).rotated(a)]), Color(.1, .9, .6)))
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 12); body.add_child(UI.anchor(v, 0, 0, 1, 1, 840, 20, 0, 0)); v.add_child(UI.label(d.title(), 30, UI.GOLD, "Cinzel", 600)); v.add_child(UI.label("Level %d" % d.depth, 24)); v.add_child(UI.label(d.objective(), 23, UI.SOUL))
	for g in d.gifts: v.add_child(UI.label("%s.   %s" % [Data.GIFTS[g][0], Data.GIFTS[g][1]], 20, UI.DIM))
	v.add_child(UI.button("Climb out from here", func(): close(); d.leave(), 21, 330))
func _map() -> void:
	if Game.main.deep.on: _under(Game.main.deep); return
	var S := Chart.S; var m := TextureRect.new(); m.texture = load("res://data/map.webp"); m.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; m.size = Vector2(S, S); body.add_child(m); var mn: Node = Game.main
	var at := Chart.spot; var o := Chart.new(mn); body.add_child(o); o.told.connect(func(t: String, p: Vector2): _tip(t, p)); o.chosen.connect(func(i: int): if travel_ok: mn.travel(i))
	for r in 6: var a := deg_to_rad(mn.world.info.regions[r].ang); var c: Vector2 = at.call(Vector3(cos(a) * 545, 0, sin(a) * 545)); var l := UI.label(Data.REGIONS[r], 22, Color(1, .95, .82), "Cinzel", 700); l.add_theme_color_override("font_outline_color", Color(.09, .05, .03)); l.add_theme_constant_override("outline_size", 9); l.size = Vector2(220, 28); l.position = c - Vector2(110, 22); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; body.add_child(l); var k := UI.label((Data.RLV[r] as String).trim_prefix("Necromancer "), 19, Color(1, .82, .5)); k.add_theme_color_override("font_outline_color", Color(.09, .05, .03)); k.add_theme_constant_override("outline_size", 8); k.size = Vector2(220, 22); k.position = c + Vector2(-110, 2); k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; body.add_child(k)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 7); body.add_child(UI.anchor(v, 0, 0, 1, 1, S + 34, 0, 0, 0)); v.add_child(UI.label("Waystones", 27, UI.GOLD, "Cinzel", 600)); var hint := UI.label("Choose where to rise." if travel_ok else "Stand at a waystone to travel between them.", 22, UI.DIM, "CormorantGaramond-Italic"); v.add_child(hint)
	for i in 6: var kn := Game.has("ws%d" % i); var nm: String = ["Paupers' Field", "Harrowfield Pass", "Blackpine Pass", "Frostspire Pass", "Dawnhold Road", "Ashfield Pass"][i]; var b := UI.button(nm if kn else "Unknown", func(): mn.travel(i), 21, 400); b.disabled = not kn or not travel_ok; v.add_child(b)
	v.add_child(UI.label("On the map", 27, UI.GOLD, "Cinzel", 600)); var kg := GridContainer.new(); kg.columns = 2; kg.add_theme_constant_override("h_separation", 26); kg.add_theme_constant_override("v_separation", 5); v.add_child(kg)
	for q in Chart.KEY:
		if not o.has(q[0]): continue
		var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 10); kg.add_child(row); var c := Control.new(); c.custom_minimum_size = Vector2(32, 30); c.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.draw.connect(func(): Chart.mark(c, q[0], Vector2(16, 16))); row.add_child(c); row.add_child(UI.label(q[1], 21, UI.INK))
	var say := UI.label("Point at a mark to see what it is." if Input.get_connected_joypads().is_empty() else "Move the right stick to point at a mark.", 21, UI.DIM, "CormorantGaramond-Italic"); v.add_child(say)

func harden() -> void: for u in Field.allies(): u.refresh()
func altar() -> void:
	_reset(); page = "altar"; _pause(true); var p := _center(1100, "The Altar of the Ossuary"); var hb := HBoxContainer.new(); hb.alignment = BoxContainer.ALIGNMENT_CENTER; hb.add_theme_constant_override("separation", 14); p.add_child(hb); hb.add_child(UI.button("The Necropolis", necropolis, 22, 246)); var cb := UI.button("Contracts", contracts, 22, 246); cb.disabled = Game.step < 3; hb.add_child(cb); var pb := UI.button("Your path" if Game.level >= 10 else "Path: level 10", paths, 22, 246); pb.disabled = Game.level < 10; hb.add_child(pb); var rb := UI.button("Night raids", raids, 22, 246); rb.disabled = not Game.has("fallen0"); hb.add_child(rb); var s := UI.label("%d souls" % Game.souls, 30, UI.SOUL, "Cinzel", 600); s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; p.add_child(s); var n := int(Game.flags.get("cmd_bonus", 0)); var c1 := 150 + 170 * n; var pool := Data.ITEMS.keys().filter(func(k): return not k in Game.bag and Data.ITEMS[k].s == "relic" and not k in Data.TOLD and Data.ITEMS[k].q <= 1 + Game.level / 8); var c3 := 350 + 60 * Game.level
	var row := func(t: String, d: String, cost: int, ok: bool, f: Callable): var b := UI.button("%s   -   %d souls" % [t, cost], func(): Game.souls -= cost; f.call(); Sfx.ui("shrine", -4); Game.changed.emit(); altar(), 23, 780); b.disabled = not ok or Game.souls < cost; p.add_child(b); var l := UI.label(d, 20, UI.DIM, "CormorantGaramond-Italic"); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; p.add_child(l)
	row.call("Widen the grave", "+1 command, for ever. You have widened it %d time%s." % [n, "" if n == 1 else "s"], c1, n < 12, func(): Game.put("cmd_bonus", n + 1)); var ed := int(Game.flags.get("rite_edge", 0)); var si := int(Game.flags.get("rite_sinew", 0)); row.call("Rite of the Edge   %d / 10" % ed, "Every servant strikes 6% harder, for ever.", 120 + 130 * ed, ed < 10, func(): Game.put("rite_edge", ed + 1); harden()); row.call("Rite of Sinew   %d / 10" % si, "Every servant holds together 8% longer, for ever.", 120 + 130 * si, si < 10, func(): Game.put("rite_sinew", si + 1); harden())
	row.call("Dig up a relic", "Someone important is buried here. They will not mind." if not pool.is_empty() else "There is nothing left worth digging for, at your level.", c3, not pool.is_empty(), func(): Game.give(pool.pick_random())); row.call("Unlearn", "Return every skill point. The dead forgive easily.", 100, Game.level > 1, func(): Game.respec()); p.add_child(UI.button("Rise", close, 24, 240))
	if Game.main.quest.step().id == "done": p.add_child(UI.button("Let the dawn come back   (start again, stronger)", func(): Game.main.dawn_again(), 22, 780)); var dl := UI.label("The story begins again. You keep your level, skills, relics, horde and necropolis. The living come back harder.", 19, UI.DIM, "CormorantGaramond-Italic"); dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; p.add_child(dl)

func raids() -> void:
	## they rebuild. Go and see
	_reset(); page = "altar"; _pause(true); var p := _center(1000, "Night Raids"); var q: Raid = Game.main.raid; var s := UI.label("The living go back to what you took from them, and mend it.\nLead your dead in by night, burn %d roofs, and be away before the relief column comes. The first banner from each town is worth 1 command." % Raid.NEED, 21, UI.DIM, "CormorantGaramond-Italic"); s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; p.add_child(s); var first: Button = null
	for i in 6:
		var w := i; var ok := q.ready_(i) and q.rested(i); var b := UI.button("%s%s" % [Data.RAIDS[i][1], "   (its land still stands)" if not q.ready_(i) else ("   (they are still putting the roofs on)" if not q.rested(i) else ("   level %d%s" % [clampi(Game.level - 1, int(Game.main.world.info.regions[i].lv[0]) + 3, 40), "" if Game.has("raid%d" % i) else ",  banner"]))], func(): q.begin(w), 23, 860); b.disabled = not ok; p.add_child(b); if ok and first == null: first = b
	var l := UI.label("Raids: %d      Roofs: %d" % [int(Game.flags.get("raids", 0)), int(Game.flags.get("roofs", 0))], 20, UI.DIM); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; p.add_child(l); var r := UI.button("Back", altar, 22, 220); p.add_child(r); UI.focus(first if first else r)
func necropolis() -> void:
	## what stands in the Paupers' Field, and what could
	var from: Callable = home_.bind(home) if page == "home" else altar; _reset(); page = "altar"; _pause(true); var p := _center(1180, "The Necropolis"); var s := UI.label("%d souls" % Game.souls, 26, UI.SOUL, "Cinzel", 600); s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; p.add_child(s); var n: Necro = Game.main.necro
	for k in Data.WORKS:
		var t := Game.nb(k); var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 16); p.add_child(row); row.add_child(UI.icon("nb_" + k, 78)); var v := VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.add_theme_constant_override("separation", 0); row.add_child(v); v.add_child(UI.label("%s   %s" % [Data.WORKS[k][0], ["", "I", "II", "III"][t]], 24, UI.GOLD if t > 0 else UI.INK, "Cinzel", 600))
		if t > 0: v.add_child(UI.label(Data.WORKS[k][1][t - 1], 20, UI.SOUL))
		if t < 3: v.add_child(UI.label(("Next: " if t > 0 else "") + Data.WORKS[k][1][t], 19, UI.DIM, "CormorantGaramond-Italic"))
		var c := n.cost(k); var b := UI.button("Raise   %d" % c if t < 3 else "Complete", func(): close(); n.raise_work(k), 20, 200); b.disabled = t >= 3 or Game.souls < c or Game.step < 2; b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; row.add_child(b)
	p.add_child(UI.label("Siege: ring the bell by the crypt, once Captain Hale is dead. Best so far: wave %d." % int(Game.flags.get("siege_best", 0)), 20, UI.DIM)); var r := UI.button("Back", from, 22, 220); p.add_child(r); UI.focus(r)
func contracts() -> void:
	## a list of names, and a price beside each
	_reset(); page = "altar"; _pause(true); var n: Necro = Game.main.necro; var p := _center(1120, "Contracts"); var J := n.jobs(); var h := UI.label("You keep %d of %d.   %d finished so far; every fifth pays in relics." % [J.size(), n.room(), int(Game.flags.get("jobs_done", 0))], 22, UI.SOUL); h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; p.add_child(h)
	var line := func(j: Dictionary, bt: String, on: bool, f: Callable, col: Color): var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 14); p.add_child(row); var v := VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(v); v.add_child(UI.label(j.x, 24, col)); v.add_child(UI.label("%d souls,  %d experience%s" % [int(j.pay), int(j.xp), "      %d / %d" % [int(j.h), int(j.n)] if bt == "Give up" else ""], 19, UI.DIM)); var b := UI.button(bt, f, 20, 170); b.disabled = not on; row.add_child(b)
	for j in J: line.call(j, "Give up", true, func(): n.abandon(j); contracts(), UI.SOUL)
	if not J.is_empty(): p.add_child(HSeparator.new())
	for i in 3: line.call(n.offers()[i], "Accept", J.size() < n.room(), func(): n.accept(i); contracts(), UI.INK)
	var hb := HBoxContainer.new(); hb.alignment = BoxContainer.ALIGNMENT_CENTER; hb.add_theme_constant_override("separation", 14); p.add_child(hb); var rr := UI.button("Ask for others   (40 souls)", func(): n.reroll(); contracts(), 20, 330); rr.disabled = Game.souls < 40; hb.add_child(rr); var r := UI.button("Back", altar, 20, 200); hb.add_child(r); UI.focus(r)
func paths() -> void:
	## what kind of thing you are becoming
	_reset(); page = "altar"; _pause(true); var p := _center(1560, "Four Paths"); var now: String = Game.flags.get("path", ""); var s := UI.label("Choose once for nothing. Changing your mind costs 500 souls." if now == "" else "You are %s. To be something else costs 500 souls." % Data.PATHS[now][0], 22, UI.DIM, "CormorantGaramond-Italic"); s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; p.add_child(s); var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 18); p.add_child(hb)
	for k in Data.PATHS:
		var d: Array = Data.PATHS[k]; var c := UI.panel(UI.box(Color(.045, .045, .055, .95), UI.SOUL if k == now else Color(.3, .27, .2), 2 if k == now else 1, 4, 18)); c.custom_minimum_size = Vector2(362, 440); hb.add_child(c); var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 12); c.add_child(v); var ic := UI.icon("sk_" + {"bone": "storm", "grave": "legion", "soul": "drain", "plague": "miasma"}[k], 96); ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; v.add_child(ic)
		for q in [[d[0], 26, UI.GOLD, "Cinzel"], [d[1], 21, UI.DIM, "CormorantGaramond-Italic"], ["Level 10.  " + d[2], 21, UI.INK, "CormorantGaramond"], ["Level 20.  " + d[3], 21, UI.INK if Game.level >= 20 else UI.DIM, "CormorantGaramond"]]: var l := UI.label(q[0], q[1], q[2], q[3]); l.custom_minimum_size.x = 322; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l)
		var b := UI.button("Your path" if k == now else "Walk it", func(): Game.souls -= 500 if now != "" else 0; Game.put("path", k); Fx.tune(); Game.player.dress(); harden(); Sfx.ui("evolve"); close(); Game.main.director.voice("pt_" + k); Fx.pillar(Game.player.global_position, Fx.SOUL, 14, 1.4, 1.6); Game.changed.emit(), 21, 200); b.disabled = k == now or now != "" and Game.souls < 500; b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; v.add_child(b)
	var r := UI.button("Back", altar, 22, 220); p.add_child(r); UI.focus(r)
func stair() -> void:
	## how far down to begin, and the echoes
	_reset(); page = "altar"; _pause(true); var p := _center(900, "The Long Stair"); var best := int(Game.flags.get("stair_best", 0)); var s := UI.label("Every level is laid out afresh. You may climb out whenever nobody is trying to stop you, and keep what you found.\nFurthest down so far: %s" % ("level %d" % best if best > 0 else "you have not looked yet"), 21, UI.DIM, "CormorantGaramond-Italic"); s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; s.custom_minimum_size.x = 820; p.add_child(s)
	for n in range(1, int(Game.flags.get("stair_from", 1)) + 1, 5): p.add_child(UI.button("Begin at level %d" % n, func(): close(); Game.main.deep.enter("stair", 0, n), 23, 820))
	var e := Game.nb("hall") > 0
	p.add_child(UI.label("Echoes   (raise the Hall of the Defeated to wake them)" if not e else "Echoes: fight them again. Each time, they remember you better", 22, UI.GOLD)); var hb := HBoxContainer.new(); hb.alignment = BoxContainer.ALIGNMENT_CENTER; hb.add_theme_constant_override("separation", 10); p.add_child(hb); var i := 0
	for k in ["hale", "elowen", "bram", "ysolde", "cassian"]: var w := i; var n := int(Game.flags.get("echo_" + k, 0)); var b := UI.button("%s%s" % [["Hale", "Elowen", "Bram", "Ysolde", "Cassian"][i], "   %d" % n if n > 0 else ""], func(): close(); Game.main.deep.enter("echo", w), 20, 158); b.disabled = not e or not Game.has("boss_" + k); hb.add_child(b); i += 1
	if e and Data.LANDBOSS.all(func(k): return Game.has("boss_" + k)):
		p.add_child(UI.label("Vows: each is worth 60%% more.   %d of 20 kept" % Deep.kept(), 22, UI.GOLD)); var on: Array = Game.flags.get("vows", []); var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 10); g.add_theme_constant_override("v_separation", 8); p.add_child(g)
		for v in Data.VOWS: g.add_child(UI.button("%s%s" % ["\u2713  " if v[0] in on else "", v[1]], _vow.bind(v[0]), 19, 405))
		p.add_child(UI.button("All five, one after another%s" % ("" if not Game.has("night_best") else "   (your best: %d:%02d)" % [int(Game.flags.night_best) / 60, int(Game.flags.night_best) % 60]), func(): close(); Game.main.deep.enter("echo", 0, 5), 23, 820))
	var r := UI.button("Not now", close, 22, 220); p.add_child(r); UI.focus(r)
func _vow(k: String) -> void:
	var on: Array = (Game.flags.get("vows", []) as Array).duplicate(); if k in on: on.erase(k)
	else: on.append(k)
	Game.flags["vows"] = on; stair()
func ferry(i: int) -> void:
	## the captain asks where to
	_reset(); page = "altar"; _pause(true); var p := _center(900, "The Halcyon"); var s := UI.label("\"Where to?\"", 25, UI.DIM, "CormorantGaramond-Italic"); s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; p.add_child(s); var first: Button = null
	for j in 7:
		var k: String = Shore.ALL[j]; var ok: bool = Game.main.shore.open(j) and j != i; var why := "you are here" if j == i else ("not until you are level 25" if j == 6 else "its ward still stands"); var w := j
		var b := UI.button("%s%s" % [Game.main._pname(k), ("   (%s)" % ("yours" if Game.main.shore.done(k) else "level %d" % int(Data.SHORES[k][2]))) if ok else "   (%s)" % why], func(): Game.main.shore.sail(i, w), 23, 820); b.disabled = not ok; p.add_child(b); if ok and first == null: first = b
	var r := UI.button("Stay ashore", close, 22, 260); p.add_child(r); UI.focus(first if first else r)
func gift(a: Array) -> void:
	## one of three, for as long as you stay down there
	if a.is_empty(): return
	_reset(.55); page = "choice"; _pause(true); var p := _center(1240, "Something is offered"); var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 18); p.add_child(hb); var i := 0; var first: Button = null
	for g in a:
		var d: Array = Data.GIFTS[g]; var w := i; var c := UI.panel(UI.box(Color(.045, .045, .055, .95), Color(.3, .5, .42), 1, 4, 18)); c.custom_minimum_size = Vector2(376, 330); hb.add_child(c); var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 14); c.add_child(v); var ic := UI.icon("sk_" + d[3], 92); ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; v.add_child(ic)
		for q in [[d[0], 26, UI.GOLD, "Cinzel"], [d[1], 22, UI.INK, "CormorantGaramond"]]: var l := UI.label(q[0], q[1], q[2], q[3]); l.custom_minimum_size.x = 336; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l)
		var b := UI.button("Take it", func(): picked.emit(w), 22, 200); b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; v.add_child(b); i += 1; if first == null: first = b
	UI.focus(first); var r := 0
	if not Game.director.fast: r = await picked
	Game.main.deep.gifts.append(a[r]); Sfx.ui("evolve", -5); UI.clear(root); page = ""; _pause(false); Game.player.hp = minf(Game.max_hp(), Game.player.hp + Game.max_hp() * .35); Game.changed.emit(); for u in Field.allies(): u.refresh()
func plea(q: Array) -> int:
	## a letter, and the two things that you could write at the bottom of it
	_reset(.7); page = "choice"; open = true; get_tree().paused = true; Game.main.capture(false); var c := CenterContainer.new(); c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.add_child(c); var p := UI.panel(UI.box(Color(.79, .72, .57), Color(.36, .26, .15), 3, 3, 46)); p.custom_minimum_size.x = 860; c.add_child(p); var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 20); p.add_child(v)
	var h := UI.label(q[0], 27, Color(.32, .12, .06), "Cinzel", 700); h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(h); var t := UI.label(q[1], 31, Color(.16, .1, .06), "CormorantGaramond-Italic", 600); t.custom_minimum_size.x = 760; t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(t); var first: Button
	for i in 2: var b := UI.button(q[2 + i][0], func(): picked.emit(i), 24, 760); v.add_child(b); if first == null: first = b
	UI.focus(first); var r: int = await _asked()
	get_tree().paused = false; return r
func _asked() -> int:
	if Game.director.fast or Game.main.auto.has("end"): await get_tree().process_frame; return clampi(int(Game.main.auto.get("end", "0")), 0, 1)
	return await picked
func choose(q: String, a: Array) -> int:
	_reset(.35); page = "choice"; open = true; Game.main.capture(false); var p := _center(980, q)
	for i in a.size(): p.add_child(UI.button(a[i], func(): picked.emit(i), 27, 900))
	var bs: Array = p.get_children().slice(1); for b in bs: b.disabled = true  # whoever is tapping Space to get here has not answered anything yet
	get_tree().create_timer(.5).timeout.connect(func():
		for b in bs: if is_instance_valid(b): b.disabled = false
		if not bs.is_empty() and is_instance_valid(bs[0]): UI.focus(bs[0]))
	var r: int = 1
	if Game.director.fast or Game.main.auto.has("end"): r = int(Game.main.auto.get("end", "1"))
	else: r = await picked
	UI.clear(root); page = ""; open = false; Game.main.capture(true); return r
func credits(t: String) -> void:
	_reset(1.0); page = "choice"; var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 14); v.anchor_right = 1; root.add_child(v); v.position.y = 1100
	for q in [[t, 38, UI.INK, "CormorantGaramond-Italic"], ["", 40, UI.INK, "Cinzel"], ["BRING OUT THE DEAD", 58, UI.GOLD, "Cinzel"], ["", 30, UI.INK, "Cinzel"], ["%s raised.   %s killed.   %s forgotten." % [Game.raised, Game.kills, maxi(0, Game.kills - Game.raised)], 28, UI.SOUL, "Cinzel"], ["", 30, UI.INK, "Cinzel"], ["Built in Godot, with models made in Blender", 25, UI.DIM, "CormorantGaramond"], ["Human base anatomy: MakeHuman community (CC0)", 25, UI.DIM, "CormorantGaramond"], ["Movement: Carnegie Mellon University motion capture database", 25, UI.DIM, "CormorantGaramond"], ["Instruments: FluidR3 by Frank Wen.   Voices: Kokoro.   Type: Cinzel, Cormorant", 25, UI.DIM, "CormorantGaramond"], ["Six were still waiting. You let %d of them go." % range(6).filter(func(i): return int(Game.flags.get("rest%d" % i, 0)) == 1).size(), 28, UI.INK, "CormorantGaramond-Italic"], ["", 60, UI.INK, "Cinzel"], ["Nobody asked their names. You could have.", 30, UI.INK, "CormorantGaramond-Italic"]]: var l := UI.label(q[0], q[1], q[2], q[3]); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l)
	if Game.director.fast or Game.main.auto.has("end"): UI.clear(root); page = ""; return
	var tw := create_tween(); tw.tween_property(v, "position:y", -1000.0, 34.0); var e := 0.0
	while e < 34.0 and not (e > 2.0 and (Input.is_action_pressed("dodge") or Input.is_action_pressed("menu"))): await get_tree().process_frame; e += get_process_delta_time()
	tw.kill(); UI.clear(root); page = ""

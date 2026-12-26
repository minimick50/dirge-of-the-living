class_name KitBar extends VBoxContainer
## Whoever you are at the moment: a name, how they are holding up, and the three or four things that they can do

var who: Label; var sub: Label; var life: ProgressBar; var row: HBoxContainer; var cells: Array = []; var foot: Label
func _init() -> void:
	alignment = BoxContainer.ALIGNMENT_END; mouse_filter = Control.MOUSE_FILTER_IGNORE; add_theme_constant_override("separation", 3); visible = false
	who = UI.label("", 26, UI.SOUL, "Cinzel", 700); sub = UI.label("", 19, UI.DIM, "CormorantGaramond-Italic"); foot = UI.label("", 18, UI.DIM); life = Game.hud.bar(UI.SOUL.darkened(.25), 9); row = HBoxContainer.new(); row.alignment = BoxContainer.ALIGNMENT_CENTER; row.add_theme_constant_override("separation", 14)
	for l in [who, sub, foot]: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for c in [who, sub, life, row, foot]: add_child(c)
func show_(n: String, s: String, keys: Array, f := "") -> void:
	## keys: [what to press, what it does]
	who.text = n; sub.text = s; foot.text = f; UI.clear(row); cells = []
	for k in keys:
		var v := VBoxContainer.new(); v.custom_minimum_size.x = 128; v.add_theme_constant_override("separation", 2); row.add_child(v); var a := UI.label(k[0], 19, UI.GOLD, "Cinzel", 700); var b := UI.label(k[1], 20); var g: ProgressBar = Game.hud.bar(Color(.55, .45, .25), 4)
		for l in [a, b]: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		for c in [a, b, g]: v.add_child(c)
		cells.append([a, b, g])
	visible = true; Game.hud.row.visible = false
func tell(hp: float, k: Array) -> void:
	## how much is left of them, and how ready each of those is, from nought to one
	life.value = hp
	for i in mini(cells.size(), k.size()): var r := clampf(k[i], 0.0, 1.0); cells[i][2].value = r; cells[i][1].modulate.a = 1.0 if r >= 1.0 else .5
func hide_() -> void: visible = false; Game.hud.row.visible = true

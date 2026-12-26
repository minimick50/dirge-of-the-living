class_name UI
## Shared look: fonts, panels, buttons.

const INK := Color(.86, .82, .72); const DIM := Color(.68, .645, .575); const GOLD := Color(.88, .7, .38); const SOUL := Color(.45, 1.0, .72); const BAD := Color(.95, .38, .3)
static var fonts := {}
const TEXT := [1.0, 1.14, 1.28]
static func px(size: int) -> int: return size if size <= 10 else roundi(maxi(size, 17) * TEXT[Settings.text])
static func sized(c: Control, keys: Dictionary) -> void:
	## its letters follow the size chosen in the settings, now and when that changes
	c.set_meta("fs", keys)
	for k in keys: c.add_theme_font_size_override(k, px(keys[k]))
static func retext(n: Node) -> void:
	if n.has_meta("fs"): sized(n, n.get_meta("fs"))
	for c in n.get_children(): retext(c)
static func font(n := "Cinzel", w := 500) -> Font:
	var k := n + str(w)
	if not fonts.has(k): var f := FontVariation.new(); f.base_font = load("res://assets/fonts/%s.ttf" % n); f.variation_opentype = {"wght": w}; fonts[k] = f
	return fonts[k]
static func label(t: String, size := 20, col := INK, fnt := "CormorantGaramond", w := 600) -> Label:
	var l := Label.new(); l.text = t; l.add_theme_font_override("font", font(fnt, w)); sized(l, {"font_size": size}); l.add_theme_color_override("font_color", col); l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, .85)); l.add_theme_constant_override("shadow_offset_x", 1); l.add_theme_constant_override("shadow_offset_y", 2); l.add_theme_constant_override("shadow_outline_size", 1); l.mouse_filter = Control.MOUSE_FILTER_IGNORE; return l
static func box(bg := Color(.035, .035, .045, .93), border := Color(.36, .31, .23), bw := 1, r := 3, pad := 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = bg; s.border_color = border; s.set_border_width_all(bw); s.set_corner_radius_all(r); s.set_content_margin_all(pad); s.shadow_color = Color(0, 0, 0, .5); s.shadow_size = 8; return s
static func panel(sb: StyleBox = null) -> PanelContainer: var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", sb if sb else box()); return p
static func button(t: String, f: Callable, size := 24, w := 0.0) -> Button:
	var b := Button.new(); b.text = t; b.add_theme_font_override("font", font("Cinzel", 600)); sized(b, {"font_size": size}); b.add_theme_color_override("font_color", INK); b.add_theme_color_override("font_hover_color", SOUL); b.add_theme_color_override("font_focus_color", SOUL); b.add_theme_color_override("font_pressed_color", Color.WHITE); b.add_theme_color_override("font_disabled_color", Color(.5, .475, .435))
	b.add_theme_stylebox_override("normal", box(Color(.05, .05, .065, .82), Color(.3, .26, .2), 1, 2, 9)); b.add_theme_stylebox_override("hover", box(Color(.06, .13, .11, .95), Color(.35, .85, .62), 1, 2, 9)); b.add_theme_stylebox_override("focus", box(Color(.06, .13, .11, .55), Color(.35, .85, .62), 1, 2, 9)); b.add_theme_stylebox_override("pressed", box(Color(.1, .24, .19, 1), Color(.5, 1, .75), 1, 2, 9)); b.add_theme_stylebox_override("disabled", box(Color(.04, .04, .05, .6), Color(.18, .17, .15), 1, 2, 9))
	if w > 0: b.custom_minimum_size.x = w
	b.pressed.connect(func(): Sfx.ui("ui_click", -10); f.call()); b.mouse_entered.connect(func(): Sfx.ui("ui_click", -24, 1.4)); return b
static func icon(n: String, s := 56) -> TextureRect:
	var t := TextureRect.new(); t.texture = load("res://assets/icons/%s.png" % n) if n != "" and ResourceLoader.exists("res://assets/icons/%s.png" % n) else null; t.custom_minimum_size = Vector2(s, s); t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; t.mouse_filter = Control.MOUSE_FILTER_IGNORE; return t
static func focus(c: Control) -> void: var id := c.get_instance_id(); (func(): var q := instance_from_id(id) as Control; if q and q.is_inside_tree(): q.grab_focus()).call_deferred()
static func clear(n: Node) -> void: for c in n.get_children(): n.remove_child(c); c.queue_free()
static func anchor(c: Control, l: float, t: float, r: float, b: float, ol := 0.0, ot := 0.0, orr := 0.0, ob := 0.0) -> Control: c.anchor_left = l; c.anchor_top = t; c.anchor_right = r; c.anchor_bottom = b; c.offset_left = ol; c.offset_top = ot; c.offset_right = orr; c.offset_bottom = ob; return c

"""A small photographer's studio in Blender: takes the pictures that the icons are made of.
shoot() gets parts (vertices, triangles, colour, what it is made of) and gives a square picture with an alpha channel. One light from the upper left, a cold one from behind, soft shadows."""
import os, tempfile
import numpy as np
LIT = {"soul", "holy", "lamp", "ember", "lit", True}
#        rough metal bump size-of-grain subsurface how-much-the-colour-wanders
LOOK = {"metal": (.30, .95, .10, 16, 0, .10), "iron": (.52, .85, .22, 12, 0, .20), "gold": (.26, 1.0, .08, 14, 0, .08), "bone": (.48, 0, .24, 13, .10, .22), "skin": (.46, 0, .10, 22, .22, .10), "cloth": (.95, 0, .22, 34, 0, .16),
        "quilt": (.92, 0, .3, 9, 0, .14), "leather": (.50, 0, .30, 20, 0, .20), "wood": (.66, 0, .32, 7, 0, .30), "hair": (.42, 0, .2, 30, 0, .2), "fur": (.8, 0, .5, 26, 0, .3), "stone": (.86, 0, .42, 8, 0, .24), "wax": (.35, 0, .05, 8, .5, .06), "brew": (.06, 0, .02, 6, .35, .16), "crust": (.62, 0, .3, 9, .1, .34), "foliage": (.42, 0, .06, 12, .1, .3), "x": (.55, 0, .12, 15, .04, .12)}
SAME = {"horn": "bone", "eye": "wax", "fur2": "fur", "wool": "fur", "flesh": "skin", "bark": "wood", "thatch": "wood", "plaster": "stone", "brick": "stone", "rock": "stone", "marble": "stone", "steel": "metal", "rust": "iron", "petal": "wax", "leaf": "foliage", "paper": "cloth", "straw": "wood", "planks": "wood", "shingle": "wood", "wicker": "wood", "plate": "metal", "mail": "iron"}
RAW = {"wood": (.60, .44, .30), "planks": (.68, .50, .34), "shingle": (.52, .32, .24), "thatch": (.74, .6, .36), "leather": (.5, .34, .24), "stone": (.72, .7, .66), "bark": (.5, .42, .34)}  # what the pattern would have added to a pale colour
_b = None


def _made_of(mat, col):
    m = SAME.get(mat, mat)
    if m in LOOK and m != "x": return m
    r, g, b = np.clip(np.asarray(col, float).reshape(-1, 3).mean(0), 0, 1)
    if r > .72 and .5 < g < .82 and b < .45 and r - b > .4: return "gold"
    if max(r, g, b) - min(r, g, b) < .09 and .5 < r < .86: return "metal"
    if r > .7 and .06 < r - b < .3 and r > g > b: return "bone"
    return "x"


def _leaves(v, t, col):
    """a card that is a spray of leaves in the game is eight of them here"""
    if len(v) % 4: return v, t, col
    r = np.random.default_rng(3); V = []; C = []; col = np.tile(col, (len(v), 1)) if col.ndim == 1 else col
    for q, c in zip(v.reshape(-1, 4, 3), col.reshape(-1, 4, 3)):
        o = q.mean(0); x, y = (q[1] - q[0]) / 2, (q[3] - q[0]) / 2; z = np.cross(x, y); z = z / max(np.linalg.norm(z), 1e-9) * np.linalg.norm(x)
        for i in range(8): a = i * .785 + r.uniform(-.3, .3); d = x * np.cos(a) + y * np.sin(a) + z * r.uniform(-.35, .35); s = np.cross(z, d) / np.linalg.norm(z) * .24; m = o + d * r.uniform(.05, .3); V += [m, m + d * .32 + s, m + d * .74, m + d * .32 - s]; C += [c[0] * r.uniform(.7, 1.25)] * 4
    return np.array(V), np.array([(k, k + 1, k + 2) for k in range(0, len(V), 4)] + [(k, k + 2, k + 3) for k in range(0, len(V), 4)]), np.clip(C, 0, 1)


def _scene():
    global _b
    if _b: return _b
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True); s = bpy.context.scene; s.render.engine = "CYCLES"; s.cycles.device = "CPU"; s.cycles.samples = 144; s.cycles.use_adaptive_sampling = True; s.cycles.adaptive_threshold = .012; s.cycles.max_bounces = 5; s.cycles.sample_clamp_indirect = 3
    s.render.threads_mode = "FIXED"; s.render.threads = 1; s.render.film_transparent = True; s.view_settings.view_transform = "Standard"; s.render.image_settings.file_format = "PNG"; s.render.image_settings.color_mode = "RGBA"
    w = bpy.data.worlds.new("w"); s.world = w; w.use_nodes = True; t = w.node_tree; bg = t.nodes.get("Background") or t.nodes.new("ShaderNodeBackground"); bg.inputs[0].default_value = (.34, .42, .5, 1); bg.inputs[1].default_value = .16
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); cam.data.type = "ORTHO"; cam.data.ortho_scale = 2; cam.location = (0, 0, 12); s.collection.objects.link(cam); s.camera = cam
    from mathutils import Vector
    for at, size, e, c in (((-3.2, 4.4, 5.0), 2.0, 345, (1, .95, .86)), ((3.8, 2.2, -3.4), 2.4, 620, (.5, .95, .85)), ((-4.2, -.6, -3.0), 2.0, 170, (.6, .75, 1)), ((2.6, -3.2, 5.2), 4.0, 16, (.8, .85, 1))):
        l = bpy.data.lights.new("l", "AREA"); l.size = size; l.energy = e; l.color = c; o = bpy.data.objects.new("l", l); o.location = at; o.rotation_euler = (-Vector(at)).to_track_quat("-Z", "Y").to_euler(); s.collection.objects.link(o)
    _b = bpy; return bpy


def _material(bpy, look, lit):
    n = "lit" if lit else look; m = bpy.data.materials.get(n)
    if m: return m
    m = bpy.data.materials.new(n); m.use_nodes = True; t = m.node_tree; t.nodes.clear(); N = lambda k: t.nodes.new("ShaderNode" + k); L = t.links.new; out = N("OutputMaterial"); col = N("VertexColor"); col.layer_name = "Col"
    if lit:
        e = N("Emission"); f = N("LayerWeight"); f.inputs[0].default_value = .35; mx = N("Mix"); mx.data_type = "RGBA"; up = N("Mix"); up.data_type = "RGBA"; up.inputs[0].default_value = .22; up.inputs[7].default_value = (1, 1, 1, 1); L(col.outputs[0], up.inputs[6]); L(f.outputs[1], mx.inputs[0]); L(up.outputs[2], mx.inputs[6]); L(col.outputs[0], mx.inputs[7]); L(mx.outputs[2], e.inputs[0]); e.inputs[1].default_value = 1.25; L(e.outputs[0], out.inputs[0]); return m
    rough, metal, bump, grain, sss, wander = LOOK[look]; p = N("BsdfPrincipled"); L(p.outputs[0], out.inputs[0]); P = p.inputs; P["Roughness"].default_value = rough; P["Metallic"].default_value = metal; P["Subsurface Weight"].default_value = sss; P["Subsurface Radius"].default_value = (.12, .06, .04); P["Specular IOR Level"].default_value = .45
    if look == "cloth": P["Sheen Weight"].default_value = .25
    if look == "brew": P["Coat Weight"].default_value = 1.0; P["Coat Roughness"].default_value = .03; P["Emission Strength"].default_value = .42; L(col.outputs[0], P["Emission Color"])
    tc = N("TexCoord"); mp = N("Mapping"); L(tc.outputs["Object"], mp.inputs[0])
    if look == "wood": mp.inputs["Scale"].default_value = (1, .22, 1)
    no = N("TexNoise"); no.inputs["Scale"].default_value = grain; no.inputs["Detail"].default_value = 5; L(mp.outputs[0], no.inputs["Vector"]); bg = N("TexNoise"); bg.inputs["Scale"].default_value = grain * .22; bg.inputs["Detail"].default_value = 4; L(mp.outputs[0], bg.inputs["Vector"])
    bu = N("Bump"); bu.inputs["Strength"].default_value = bump; bu.inputs["Distance"].default_value = .05; L(no.outputs[0], bu.inputs["Height"]); L(bu.outputs[0], P["Normal"])
    ao = N("AmbientOcclusion"); ao.inputs["Distance"].default_value = .16; ao.samples = 6; ge = N("NewGeometry"); ed = N("MapRange"); ed.inputs[1].default_value = .5; ed.inputs[2].default_value = .62; ed.inputs[3].default_value = 1.0; ed.inputs[4].default_value = 1.5; L(ge.outputs["Pointiness"], ed.inputs[0])
    wa = N("MapRange"); wa.inputs[1].default_value = .3; wa.inputs[2].default_value = .7; wa.inputs[3].default_value = 1 - wander * 1.5; wa.inputs[4].default_value = 1 + wander; L(bg.outputs[0], wa.inputs[0]); da = N("MapRange"); da.inputs[3].default_value = .16; da.inputs[4].default_value = 1.0; L(ao.outputs["AO"], da.inputs[0])
    m1 = N("Math"); m1.operation = "MULTIPLY"; L(ed.outputs[0], m1.inputs[0]); L(wa.outputs[0], m1.inputs[1]); m2 = N("Math"); m2.operation = "MULTIPLY"; L(m1.outputs[0], m2.inputs[0]); L(da.outputs[0], m2.inputs[1]); vm = N("VectorMath"); vm.operation = "SCALE"; L(col.outputs[0], vm.inputs[0]); L(m2.outputs[0], vm.inputs["Scale"]); L(vm.outputs[0], P["Base Color"]); return m


def shoot(parts, yaw=.5, pit=.1, roll=0.0, fit=.8, size=256):
    bpy = _scene(); s = bpy.context.scene; cy, sy, cp, sp, cr, sr = np.cos(yaw), np.sin(yaw), np.cos(pit), np.sin(pit), np.cos(roll), np.sin(roll)
    M = np.array([[cr, -sr, 0], [sr, cr, 0], [0, 0, 1]]) @ np.array([[1, 0, 0], [0, cp, -sp], [0, sp, cp]]) @ np.array([[cy, 0, -sy], [0, 1, 0], [sy, 0, cy]]); Q = [np.asarray(p[0], float) @ M.T for p in parts]; A = np.concatenate(Q); lo, hi = A.min(0), A.max(0); c = (lo + hi) / 2; k = 2 * fit / max((hi - lo)[:2].max(), 1e-6); made = []
    for q, (v, t, col, mat) in zip(Q, parts):
        if not len(t) or mat == "fire": continue
        t = np.asarray(t, int); col = np.asarray(col, float); q, t, col = _leaves((q - c) * k, t, col) if mat == "leaf" else ((q - c) * k, t, col); me = bpy.data.meshes.new("m"); me.vertices.add(len(q)); me.vertices.foreach_set("co", q.astype("f4").ravel()); me.loops.add(len(t) * 3); me.loops.foreach_set("vertex_index", t.astype("i4").ravel()); me.polygons.add(len(t)); me.polygons.foreach_set("loop_start", np.arange(0, len(t) * 3, 3, dtype="i4")); me.update(calc_edges=True); me.validate()
        if mat in RAW and col.reshape(-1, 3).mean() > .3: col = col * RAW[mat]
        cc = np.clip(np.tile(col, (len(q), 1)) if col.ndim == 1 else col, 0, 1) ** 1.76; at = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT"); at.data.foreach_set("color", np.c_[cc, np.ones(len(cc))].astype("f4").ravel()); me.shade_smooth(); me.set_sharp_from_angle(angle=.75)
        lit = mat in LIT; me.materials.append(_material(bpy, _made_of(mat, col), lit)); o = bpy.data.objects.new("o", me); s.collection.objects.link(o); made.append((o, me))
    s.render.resolution_x = s.render.resolution_y = size; f = tempfile.mktemp(suffix=".png"); s.render.filepath = f; bpy.ops.render.render(write_still=True); from PIL import Image; im = np.asarray(Image.open(f).convert("RGBA"), float) / 255; os.remove(f)
    for o, me in made: bpy.data.objects.remove(o); bpy.data.meshes.remove(me)
    return im

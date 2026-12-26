"""Small implicit-surface sculpting kit: combine shapes, mesh them, decimate in Blender."""
import numpy as np
from skimage import measure


# every shape knows how thin its thinnest limb is, however many others it has been joined to: mesh() has to carve finer than that
def thin_(f, *gs):
    t = [g.thin for g in gs if hasattr(g, "thin")]
    if t: f.thin = min(t)
    return f
def U(v): v = np.asarray(v, float); return v / max(np.linalg.norm(v), 1e-9)
def sph(c, r): return lambda p: np.linalg.norm(p - np.array(c), axis=-1) - r
def ell(c, r, rot=None):
    r = np.array(r, float); c = np.array(c, float)
    def f(p):
        q = p - c
        if rot is not None: q = q @ np.asarray(rot)
        k0 = np.linalg.norm(q / r, axis=-1); k1 = np.linalg.norm(q / (r * r), axis=-1)
        return np.where(k1 < 1e-9, -r.min(), k0 * (k0 - 1) / np.maximum(k1, 1e-9))
    return f
def cap(a, b, ra, rb=None):
    a, b = np.array(a, float), np.array(b, float); rb = ra if rb is None else rb; ab = b - a; L = max(ab @ ab, 1e-12)
    def f(p):
        t = np.clip(((p - a) @ ab) / L, 0, 1); return np.linalg.norm(p - (a + t[..., None] * ab), axis=-1) - (ra + (rb - ra) * t)
    f.limbs = [(np.array([a, b]), np.array([ra, rb], float))]; f.thin = float(min(ra, rb)); return f  # the line it was built along, for whoever has to put bark on it
def box(c, h, r=0.0, rot=None):
    c, h = np.array(c, float), np.array(h, float) - r
    def f(p):
        q = p - c
        if rot is not None: q = q @ np.asarray(rot)
        q = np.abs(q) - h; return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - r
    return f
def path(pts, rad):
    fs = [cap(pts[i], pts[i + 1], rad[i], rad[i + 1]) for i in range(len(pts) - 1)]
    g = lambda p: np.min([f(p) for f in fs], 0); g.limbs = [(np.array(pts, float), np.array(rad, float))]
    def thick(p):
        """how thick it is where it is nearest to p"""
        best = None
        for i in range(len(pts) - 1):
            a, b = np.array(pts[i], float), np.array(pts[i + 1], float); ab = b - a; t = np.clip(((p - a) @ ab) / max(ab @ ab, 1e-12), 0, 1); r = rad[i] + (rad[i + 1] - rad[i]) * t; d = np.linalg.norm(p - (a + t[..., None] * ab), axis=-1) - r
            best = (d, r) if best is None else (np.minimum(best[0], d), np.where(d < best[0], r, best[1]))
        return best[1]
    g.thick = thick; return thin_(g, *fs)
def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1); return b * (1 - h) + a * h - k * h * (1 - h)
def uni(*fs, k=0.0):
    def f(p):
        d = fs[0](p)
        for g in fs[1:]: d = smin(d, g(p), k) if k > 0 else np.minimum(d, g(p))
        return d
    if all(hasattr(g, "limbs") for g in fs): f.limbs = [l for g in fs for l in g.limbs]
    return thin_(f, *fs)
def sub(a, *bs, k=0.004):
    def f(p):
        d = a(p)
        for b in bs: d = -smin(-d, b(p), k) if k > 0 else np.maximum(d, -b(p))
        return d
    return thin_(f, a)
def inter(a, b): return thin_(lambda p: np.maximum(a(p), b(p)), a, b)
def mirror(f): return thin_(lambda p: f(np.stack([np.abs(p[..., 0]), p[..., 1], p[..., 2]], -1)), f)
def noise(f, amp, freq, seed=0):
    r = np.random.default_rng(seed); K = r.normal(size=(7, 3)) * freq; ph = r.uniform(0, 6.28, 7)
    # the roughness of a limb is no more than it can bear: it used to bite the thin ends off
    g = (lambda p: f(p) + amp * np.clip(f.thick(p) / (amp * 4.5), .12, 1) * np.sin(p @ K.T + ph).sum(-1) / 2.6) if getattr(f, "thin", 1e9) < amp * 4.5 and hasattr(f, "thick") else (lambda p: f(p) + amp * np.sin(p @ K.T + ph).sum(-1) / 2.6)
    if hasattr(f, "limbs"): g.limbs = f.limbs
    return thin_(g, f)


def mesh(f, lo, hi, res, tris=None):
    lo, hi = np.array(lo, float), np.array(hi, float); fine = max(getattr(f, "thin", 1e9) * .9, (np.prod(hi - lo) / 5e6) ** (1 / 3))
    if fine < res * .98: res = fine; tris = tris and int(tris * 1.12) + 6  # a limb thinner than the grid it is carved on comes out as crumbs in the air
    n = np.maximum(((hi - lo) / res).astype(int) + 1, 4)
    g = np.stack(np.meshgrid(*[lo[i] + np.arange(n[i]) * res for i in range(3)], indexing="ij"), -1)
    d = np.concatenate([f(s) for s in np.array_split(g, max(1, len(g) // 24))], 0)
    if d.min() >= -res * .05: return mesh(f, lo, hi, res * .5, tris)
    v, t, _, _ = measure.marching_cubes(d, 0, spacing=(res,) * 3)
    v = v + lo
    if tris and len(t) > tris: v, t = decimate(v, t, tris)
    v, t = scraps(v, t)
    # orient outwards
    a, b, c = v[t[:, 0]], v[t[:, 1]], v[t[:, 2]]
    if (np.einsum("ij,ij->i", a, np.cross(b, c)).sum()) < 0: t = t[:, ::-1]
    return v, t


def scraps(v, t):
    """without the pieces of a face or four that hang in the air beside something larger"""
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
    l = connected_components(coo_matrix((np.ones(len(t) * 2), (np.r_[t[:, 0], t[:, 1]], np.r_[t[:, 1], t[:, 2]])), shape=(len(v),) * 2), directed=False)[1][t[:, 0]]; c = np.bincount(l)
    if (c > 0).sum() < 2 or c.max() < 12 or not ((c > 0) & (c < 5)).any(): return v, t
    t = t[c[l] > 4]; k = np.unique(t); m = np.zeros(len(v), int); m[k] = np.arange(len(k)); return v[k], m[t]
def decimate(v, t, tris):
    import bpy
    me = bpy.data.meshes.new("d"); me.from_pydata(v.tolist(), [], t.tolist()); ob = bpy.data.objects.new("d", me)
    bpy.context.scene.collection.objects.link(ob)
    m = ob.modifiers.new("d", "DECIMATE"); m.ratio = tris / len(t)
    dg = bpy.context.evaluated_depsgraph_get(); ev = ob.evaluated_get(dg); e = ev.to_mesh(); e.calc_loop_triangles()
    nv = np.zeros(len(e.vertices) * 3); e.vertices.foreach_get("co", nv)
    nt = np.zeros(len(e.loop_triangles) * 3, dtype=np.int32); e.loop_triangles.foreach_get("vertices", nt)
    ev.to_mesh_clear(); bpy.data.objects.remove(ob); bpy.data.meshes.remove(me)
    return nv.reshape(-1, 3), nt.reshape(-1, 3).astype(int)


# ------------------------------------------------------------------ anatomy
def skull(detail=0.0022, tris=2600):
    """human skull, origin between the ears, facing +Z. returns (cranium, jaw) meshes"""
    cr = uni(ell((0, .034, -.016), (.067, .066, .086)), ell((0, .016, .032), (.055, .046, .05)), k=.03)
    face = uni(ell((0, -.034, .05), (.043, .042, .032)), ell((0, -.062, .05), (.031, .018, .034)), k=.02)
    s = uni(cr, face, k=.026)
    s = uni(s, mirror(cap((.018, .012, .081), (.05, .01, .064), .0085, .0085)), k=.014)
    s = uni(s, mirror(ell((.046, -.029, .061), (.017, .0125, .017))), k=.014)
    s = uni(s, mirror(path([(.052, -.028, .058), (.063, -.024, .033), (.066, -.014, .0), (.062, -.004, -.02)], [.0095, .0068, .006, .007])), k=.009)
    s = uni(s, cap((0, .008, .083), (0, -.012, .092), .006, .005), k=.01)
    s = sub(s, mirror(ell((.031, -.008, .088), (.0195, .0175, .034))), k=.005)
    s = sub(s, mirror(ell((.0065, -.037, .092), (.0062, .0135, .022), np.array([[.96, .28, 0], [-.28, .96, 0], [0, 0, 1]]))), k=.003)
    s = sub(s, mirror(ell((.078, .004, .03), (.017, .032, .03))), k=.012)
    s = sub(s, ell((0, -.075, .02), (.026, .02, .03)), k=.008)
    teeth = []
    for i in range(7):
        a = (i - 3) * .3; teeth.append(box((np.sin(a) * .0275, -.0795, .045 + np.cos(a) * .035), (.0036, .0065, .003), .0018))
    s = uni(s, *teeth, k=.0025)
    v, t = mesh(s, (-.085, -.095, -.115), (.085, .12, .105), detail, tris)
    j = uni(mirror(path([(.05, -.075, .012), (.033, -.103, .055), (.0, -.111, .077)], [.0095, .0115, .013])), mirror(ell((.051, -.055, .012), (.0065, .038, .019))), k=.012)
    lt = []
    for i in range(7):
        a = (i - 3) * .3; lt.append(box((np.sin(a) * .0265, -.0945, .044 + np.cos(a) * .034), (.0034, .0062, .003), .0018))
    j = uni(j, *lt, k=.003)
    jv, jt = mesh(j, (-.07, -.13, -.012), (.07, -.015, .098), detail, int(tris * .35))
    return (v, t), (jv, jt)


def longbone(a, b, r, knob=1.9, res=.0045, tris=170):
    a, b = np.array(a, float), np.array(b, float); d = U(b - a); s = U(np.cross(d, [0.02, 0.03, 1]))
    m = a * .5 + b * .5 + np.cross(s, d) * r * .5
    f = uni(path([a + d * r, m, b - d * r], [r * 1.12, r * .82, r * 1.05]), sph(a + s * r * .75, r * knob * .72), sph(a - s * r * .75, r * knob * .66),
            sph(b + s * r * .8, r * knob * .68), sph(b - s * r * .8, r * knob * .68), k=r * .9)
    return mesh(f, np.minimum(a, b) - r * 3, np.maximum(a, b) + r * 3, max(res, r / 4), tris)

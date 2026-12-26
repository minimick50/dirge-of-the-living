"""Weapons and hand props. Grip at the origin, business end along +Y, edge along +Z."""
import sys
import numpy as np
from multiprocessing import Pool
from charkit import *
from characters import GOLD, STEEL, IRON, small_skull, ao
from sdf import inter, longbone

W = {}
def wp(f): W[f.__name__] = f; return f
B0 = one("Hips")
def S(f, lo, hi, res, tris, mat, col): v, t = mesh(f, lo, hi, res, tris); return Piece(v, t, B0, mat, col)
def L(prof, mat, col, seg=14, at=(0, 0, 0)):
    v, t = lathe(prof, seg); p = Piece(v + np.array(at), t, B0, mat, col); n = normals(p.v, p.t)
    if np.einsum("ij,ij->i", n, (p.v - p.v.mean(0)) * [1, 0, 1]).sum() < 0: p.t = p.t[:, ::-1]
    return p
def blade(l, w, th, y0=.12, col=STEEL, curve=0.0, tip=.14, jag=0.0, seed=1):
    r = np.random.default_rng(seed); ys = np.linspace(y0, y0 + l, 14); V = []
    for i, y in enumerate(ys):
        t = i / 13; k = min(1, (1 - t) * l / tip) ** .8 * (1 - .25 * t); c = curve * t * t; j = jag * r.uniform(-1, .3)
        V += [[0, y, c + w * k + j], [th * k + .0006, y, c + w * k * .28], [th * k * .55 + .0005, y, c], [th * k + .0006, y, c - w * k * .28], [0, y, c - w * k], [-th * k - .0006, y, c - w * k * .28], [-th * k * .55 - .0005, y, c], [-th * k - .0006, y, c + w * k * .28]]
    p = Piece(V, quads(grid(14, 8)), B0, "metal", col); n = normals(p.v, p.t)
    if n[:, 0] @ p.v[:, 0] < 0: p.t = p.t[:, ::-1]
    return p
def shaft(a, b, r, mat="wood", col=(.3, .2, .13), wob=.006, seed=0, res=.011):
    q = np.random.default_rng(seed); n = max(4, int((b - a) / .22)); pts = [np.array([q.normal() * wob, a + (b - a) * i / n, q.normal() * wob]) for i in range(n + 1)]
    return S(path(pts, [r * q.uniform(.9, 1.12) for _ in pts]), (-r * 3 - wob * 3, a - r * 2, -r * 3 - wob * 3), (r * 3 + wob * 3, b + r * 2, r * 3 + wob * 3), max(res * .7, r * .55), 420, mat, col)
def hilt(gw=.11, col=GOLD, grip=.1, lcol=(.22, .13, .09)):
    return [L([(.0005, -.09), (.018, -.085), (.024, -.068), (.018, -.05), (.012, -.047)], "metal", col), L([(.0135, -.05), (.0155, .0), (.0135, .05), (.0135, .1)], "leather", lcol), S(uni(path([(0, .108, -gw), (0, .1, 0), (0, .108, gw)], [.011, .014, .011]), sph((0, .11, gw), .016), sph((0, .11, -gw), .016), k=.01), (-.03, .07, -gw - .03), (.03, .14, gw + .03), .007, 260, "metal", col)]
def crystal(c, r, h, mat="soul", col=(.3, 1, .7), n=6):
    a = np.linspace(0, 6.283, n, endpoint=False); V = [[0, h, 0], [0, -h * .8, 0]] + [[np.sin(x) * r, h * .15, np.cos(x) * r] for x in a]; T = [[0, 2 + i, 2 + (i + 1) % n] for i in range(n)] + [[1, 2 + (i + 1) % n, 2 + i] for i in range(n)]; T = np.array(T); V = np.array(V) + c
    i = np.arange(len(T) * 3).reshape(-1, 3); return Piece(V[T.ravel()], i, B0, mat, col)

@wp
def sword(): return hilt() + [blade(.78, .028, .0055)]
@wp
def rusty_sword(): return hilt(.1, IRON) + [blade(.72, .028, .0055, col=(.42, .33, .27), jag=.007)]
@wp
def greatsword(): return [L([(.0005, -.2), (.022, -.195), (.03, -.175), (.022, -.155), (.014, -.15)], "metal", GOLD), L([(.015, -.15), (.017, -.02), (.015, .1)], "leather", (.25, .15, .1))] + hilt(.17)[2:] + [blade(1.2, .04, .007, tip=.18)]
@wp
def dawnblade(): g = greatsword(); g[-1] = blade(1.25, .046, .008, col=(.95, .86, .62), tip=.2); g[-1].mat = "holyblade"; return g + [crystal(np.array([0, .11, 0]), .022, .035, "holy", (1, .8, .4))]
@wp
def dreadblade(): g = greatsword(); g[-1] = blade(1.2, .05, .008, col=(.2, .2, .23), tip=.22, jag=.012); return g + [small_skull(np.array([0, .13, .0]), .42, "Hips", 1.57)]
@wp
def axe():
    f = lambda s: inter(sub(cap((0, .72, s * .06), (0, .72, s * .2), .1, .17), box((0, .72, s * .52), (.3, .5, .235)), k=.004), box((0, .72, s * .1), (.017, .3, .3), .004)); o = [shaft(-.35, .86, .017)]
    for s in (1, -1): o.append(S(f(s), (-.03, .5, min(0, s * .33)), (.03, .94, max(0, s * .33)), .0085, 520, "metal", STEEL))
    return o + [S(box((0, .72, 0), (.032, .075, .034), .012), (-.05, .62, -.06), (.05, .82, .06), .012, 120, "metal", IRON), L([(.024, 0), (.03, .02), (.0005, .06)], "metal", IRON, at=(0, .83, 0))]
@wp
def pitchfork(): return [shaft(-.75, .75, .014), S(uni(path([(0, .75, -.1), (0, .78, 0), (0, .75, .1)], [.009, .012, .009]), *[path([(0, .76, z), (.012, .95, z * 1.05), (.0, 1.1, z)], [.0075, .0065, .002]) for z in (-.1, 0, .1)], k=.006), (-.03, .7, -.14), (.04, 1.13, .14), .008, 380, "metal", IRON)]
@wp
def jousting(): return [L([(.0005, -.55), (.03, -.54), (.03, -.2), (.022, -.1), (.022, .1), (.034, .2), (.03, 1.2), (.018, 2.3), (.0005, 2.32)], "wood", (.62, .52, .4), 12), L([(.03, .14), (.115, .16), (.12, .175), (.045, .3), (.034, .3)], "metal", STEEL, 18), S(cap((0, 2.28, 0), (0, 2.52, 0), .022, .001), (-.03, 2.24, -.03), (.03, 2.54, .03), .008, 90, "metal", STEEL)] + [L([(.036 - i * .0016, .42 + i * .2), (.037 - i * .0016, .5 + i * .2), (.036 - i * .0016, .52 + i * .2)], "cloth", (.62, .16, .12), 10) for i in range(8)]
@wp
def handbell(): return [L([(.0005, -.06), (.018, -.055), (.015, .08), (.02, .1), (.0005, .1)], "wood", (.3, .18, .1), 12), L([(.02, .1), (.045, .12), (.058, .19), (.09, .275), (.1, .285), (.092, .29), (.05, .2), (.0005, .14)], "metal", (.85, .66, .32), 18), S(sph((0, .27, 0), .02), (-.03, .24, -.03), (.03, .3, .03), .009, 60, "metal", (.3, .3, .32))]
@wp
def harpoon(): return [shaft(-.95, .95, .017, "wood", (.36, .27, .18)), S(uni(cap((0, .9, 0), (0, 1.22, 0), .012, .009), cap((0, 1.2, 0), (0, 1.42, 0), .02, .001), cap((0, 1.24, 0), (0, 1.14, .075), .012, .003), cap((0, 1.24, 0), (0, 1.14, -.075), .012, .003), k=.01), (-.03, .87, -.1), (.03, 1.45, .1), .008, 260, "metal", STEEL)] + [L([(.021, .7 + i * .025), (.024, .71 + i * .025), (.021, .72 + i * .025)], "cloth", (.6, .5, .34), 10) for i in range(6)]
@wp
def club(): return [S(sdf.noise(path([(0, -.12, 0), (0, .3, .01), (0, .62, 0)], [.014, .025, .045]), .004, 40), (-.09, -.17, -.09), (.09, .72, .09), .013, 300, "wood", (.34, .23, .15))] + [S(cap((np.sin(a) * .03, .5 + .03 * (i % 3), np.cos(a) * .03), (np.sin(a) * .075, .51 + .03 * (i % 3), np.cos(a) * .075), .007, .001), (-.1, .45, -.1), (.1, .62, .1), .009, 24, "metal", IRON) for i, a in enumerate(np.arange(7) * .9)]
@wp
def torch(): return [shaft(-.15, .45, .015), S(sdf.noise(ell((0, .5, 0), (.035, .07, .035)), .005, 70), (-.06, .4, -.06), (.06, .6, .06), .01, 200, "cloth", (.2, .14, .1))]
@wp
def shovel(): return [shaft(-.55, .55, .015), S(cap((-.06, -.57, 0), (.06, -.57, 0), .016), (-.1, -.6, -.03), (.1, -.54, .03), .01, 80, "wood", (.3, .2, .13)), S(inter(sub(ell((0, .72, .02), (.105, .19, .03)), ell((0, .74, .055), (.1, .2, .035)), k=.004), box((0, .74, 0), (.2, .18, .2))), (-.13, .52, -.03), (.13, .93, .07), .0085, 420, "metal", IRON)]
@wp
def lantern(): return [S(uni(path([(0, 0, -.03), (0, -.03, -.05), (0, -.09, -.05)], [.004] * 3), path([(0, 0, .03), (0, -.03, .05), (0, -.09, .05)], [.004] * 3), cap((0, 0, -.03), (0, 0, .03), .005)), (-.02, -.1, -.07), (.02, .02, .07), .006, 180, "metal", IRON), L([(.0005, -.07), (.03, -.08), (.062, -.105), (.06, -.112), (.045, -.112)], "metal", IRON), L([(.05, -.285), (.062, -.28), (.06, -.262), (.045, -.26)], "metal", IRON), L([(.042, -.26), (.048, -.19), (.042, -.112)], "lamp", (1., .7, .3))] + [S(cap((np.sin(a) * .05, -.27, np.cos(a) * .05), (np.sin(a) * .05, -.105, np.cos(a) * .05), .0045), (-.07, -.29, -.07), (.07, -.09, .07), .009, 40, "metal", IRON) for a in np.arange(4) * 1.571 + .4]
@wp
def bow(): return [S(uni(path([(0, 0, .0), (0, .28, .055), (0, .55, .0), (0, .72, -.1), (0, .79, -.09)], [.016, .013, .011, .008, .005]), path([(0, 0, .0), (0, -.28, .055), (0, -.55, .0), (0, -.72, -.1), (0, -.79, -.09)], [.016, .013, .011, .008, .005]), k=.004), (-.03, -.82, -.14), (.03, .82, .09), .0095, 700, "wood", (.36, .22, .12)), S(cap((0, .76, -.098), (0, -.76, -.098), .0022), (-.008, -.78, -.108), (.008, .78, -.088), .0035, 60, "cloth", (.8, .78, .7)), L([(.019, -.07), (.021, 0), (.019, .07)], "leather", (.2, .12, .08))]
@wp
def shield():
    n = 15; m = 11; V = []
    for i in range(n):
        t = i / (n - 1); y = .34 - t * .84; w = .25 * np.sqrt(max(1 - max(0, (t - .3) / .7) ** 2.1, .0004)) * (1 if t > .1 else .93 + t * .7)
        for u in np.linspace(-1, 1, m): V.append([y * 0 + u * w, y, .06 - (u * w) ** 2 * 1.3 - (t - .4) ** 2 * .12])
    V = np.array(V); T = quads(grid(n, m, False)); v, t = solid(V, T[:, ::-1] if normals(V, T)[:, 2].sum() < 0 else T, .012); p = Piece(v, t, B0, "cloth", (.62, .16, .12)); p.uv = np.stack([v[:, 0] / .5 + .5, (.34 - v[:, 1]) / .5], 1); p.flag = 1.; o = [p]
    rim = [V[j * m] for j in range(n)] + [V[(n - 1 - j) * m + m - 1] for j in range(n)]; f = path([np.array(q) for q in rim] + [np.array(rim[0])], [.011] * (2 * n + 1)); return o + [S(f, (-.29, -.55, -.06), (.29, .38, .1), .012, 700, "metal", STEEL), S(ell((0, 0, .055), (.05, .05, .03)), (-.07, -.07, .01), (.07, .07, .1), .01, 160, "metal", GOLD)]
@wp
def bone_shield():
    o = []; r = np.random.default_rng(2)
    for k in range(7): x = (k - 3) * .062; h = .3 - abs(k - 3) * .035; v, t = sdf.longbone((x, -h, .04 - x * x), (x + r.normal() * .012, h, .04 - x * x), .02); o.append(Piece(v, t, B0, "bone", (.7, .64, .52)))
    for y in (-.13, .13): o.append(S(path([(-.21, y, .02), (0, y, .065), (.21, y, .02)], [.012] * 3), (-.24, y - .03, -.01), (.24, y + .03, .1), .011, 160, "leather", (.25, .16, .1)))
    return o + [small_skull(np.array([0, .0, .085]), .95, "Hips")]
@wp
def staff_priest(): return [shaft(-.95, .72, .014, "metal", GOLD, 0), S(uni(*[cap((0, .86, 0), (0, .86 + np.cos(a) * (.17 if i % 2 == 0 else .12), np.sin(a) * (.17 if i % 2 == 0 else .12)), .011, .002) for i, a in enumerate(np.arange(16) * .3927)], ell((0, .86, 0), (.022, .055, .055)), k=.008), (-.04, .66, -.2), (.04, 1.06, .2), .009, 900, "holy", (1., .8, .4))]
@wp
def staff_mage(): return [shaft(-.95, .7, .015, "wood", (.75, .72, .66), .003), S(uni(path([(0, .7, 0), (0, .78, .08), (0, .9, .09), (0, .98, .03)], [.015, .012, .01, .002]), path([(0, .7, 0), (0, .78, -.08), (0, .9, -.09), (0, .98, -.03)], [.015, .012, .01, .002]), k=.01), (-.03, .66, -.12), (.03, 1.0, .12), .009, 400, "metal", GOLD), S(sph((0, .87, 0), .046), (-.06, .81, -.06), (.06, .93, .06), .012, 220, "holy", (.5, .75, 1.))]
def spine(a, b, r, col, seed=0):
    o = []; n = int((b - a) / .042)
    for k in range(n): y = a + (b - a) * k / n; q = r * (1 - .25 * k / n); o.append(S(uni(ell((np.sin(k * .5) * .004, y, 0), (q, .0195, q)), cap((0, y, 0), (0, y - .012, -q * 2.1), q * .3, q * .18), mirror(cap((0, y, 0), (q * 1.6, y, -q * .5), q * .26, q * .16)), k=.006), (-r * 2.4, y - .035, -r * 2.8), (r * 2.4, y + .035, r * 2), .0085, 90, "bone", np.array(col) * (.9 + .1 * (k % 2))))
    return o
@wp
def staff_bone():
    p = [np.array([0, .72, -.0]), np.array([0, .8, -.09]), np.array([0, .95, -.1]), np.array([0, 1.06, -.02])]; q = [a * [1, 1, -1] for a in p]
    return [shaft(-1.0, .72, .0165, "wood", (.19, .15, .13), .009, 4)] + spine(.2, .72, .021, (.72, .66, .54)) + [small_skull(np.array([0, .8, .0]), .78, "Hips", 0), S(uni(path(p, [.017, .014, .01, .002]), path(q, [.017, .014, .01, .002]), k=.006), (-.04, .67, -.14), (.04, 1.1, .14), .0095, 460, "bone", (.45, .39, .32)), crystal(np.array([0, .97, 0]), .03, .06)] + [crystal(np.array([np.sin(a) * .035, .92, np.cos(a) * .035]), .011, .026) for a in (0, 2.1, 4.2)]
@wp
def staff_dread():
    o = [shaft(-1.0, .7, .018, "metal", (.2, .19, .22), .004, 4)] + spine(.0, .72, .023, (.5, .46, .42)); f = []
    for a in np.arange(5) * 1.2566: d = np.array([np.sin(a), 0, np.cos(a)]); f.append(path([d * .02 + [0, .7, 0], d * .11 + [0, .79, 0], d * .1 + [0, .93, 0], d * .03 + [0, 1.03, 0]], [.015, .013, .01, .002]))
    return o + [S(uni(*f, k=.008), (-.15, .66, -.15), (.15, 1.06, .15), .011, 1000, "bone", (.3, .27, .27)), crystal(np.array([0, .88, 0]), .046, .085, "soul", (.75, .4, 1.))] + [small_skull(np.array([np.sin(a) * .05, .68, np.cos(a) * .05]), .4, "Hips", a) for a in (0, 2.094, 4.189)]
@wp
def scythe():
    n = 16; V = []
    for i in range(n):
        t = i / (n - 1); a = t * 1.75; c = np.array([0, .86 + .1 * np.sin(a) - .28 * (1 - np.cos(a)), .02 + .72 * np.sin(a * .82)]); w = .085 * (1 - t) ** .7 + .001; u = np.array([0, np.cos(a * .9), .55 * np.sin(a)]); u /= np.linalg.norm(u)
        V += [c + u * w * .35 + [.006 * (1 - t), 0, 0], c - u * w * .9, c + u * w * .35 - [.006 * (1 - t), 0, 0]]
    p = Piece(V, quads(grid(n, 3)), B0, "metal", (.3, .3, .34)); nn = normals(p.v, p.t)
    if nn[::3, 0].sum() < 0: p.t = p.t[:, ::-1]
    return [shaft(-1.0, .88, .017, "wood", (.17, .13, .12), .01, 3), p, small_skull(np.array([0, .86, .01]), .7, "Hips", 0), crystal(np.array([0, 1.02, 0]), .022, .05)] + spine(.3, .8, .02, (.7, .64, .52))
@wp
def cleaver(): return [shaft(-.12, .35, .02, "wood", (.25, .17, .12), .003), S(inter(uni(box((0, .62, .06), (.012, .28, .13), .004), k=.0), sdf.noise(box((0, .62, .06), (.03, .27, .125)), .01, 45)), (-.03, .3, -.09), (.03, .94, .22), .011, 500, "metal", (.34, .28, .24))]
@wp
def arrow(): return [S(cap((0, -.35, 0), (0, .33, 0), .0045), (-.01, -.36, -.01), (.01, .34, .01), .007, 60, "wood", (.5, .38, .25)), S(cap((0, .33, 0), (0, .4, 0), .012, .001), (-.02, .31, -.02), (.02, .41, .02), .007, 60, "metal", STEEL), S(uni(box((0, -.28, 0), (.0015, .06, .024)), box((0, -.28, 0), (.024, .06, .0015))), (-.03, -.36, -.03), (.03, -.2, .03), .006, 120, "cloth", (.8, .78, .7))]


def export_static(name, pieces, path, bake=True):
    g = GLB(); V = np.concatenate([p.v for p in pieces]); o = 0; Ts = []
    for p in pieces: Ts.append(p.t + o); o += len(p.v)
    A = ao(V, np.concatenate(Ts), 14, .12) if bake else np.ones(len(V)); o = 0; by = {}; tris = 0
    for p in pieces: p.A = A[o:o + len(p.v)]; o += len(p.v); by.setdefault(p.mat, []).append(p)
    pr = []
    for m, ps in by.items():
        P_, N_, U_, U2, C_, I_ = [], [], [], [], [], []; o = 0
        for p in ps:
            n = normals(p.v, p.t); uv = p.uv
            if uv is None: n, uv = laid(p, n, 2.2)
            P_.append(p.v); N_.append(n); U_.append(uv); U2.append(np.stack([np.zeros(len(n)), np.full(len(n), getattr(p, "flag", 0.))], 1)); C_.append(np.concatenate([np.clip(p.c, 0, 1), p.A[:, None]], 1)); I_.append(p.t + o); o += len(n); tris += len(p.t)
        pr.append(dict(pos=np.concatenate(P_), nrm=np.concatenate(N_), uv=np.concatenate(U_), uv2=np.concatenate(U2), col=np.concatenate(C_), idx=np.concatenate(I_), mat=g.material(m, double=m == "cloth")))
    g.save(f"{path}/{name}.glb", [g.mesh(name, pr)]); return tris
def flag(w, y0, h, col, tat=0.0, sun=True, seed=3):
    """a cloth hanging from a crossbar, ragged at the foot when tat > 0"""
    r = np.random.default_rng(seed); n, m = 12, 9; V = []
    for i in range(n):
        for u in np.linspace(-1, 1, m): t = i / (n - 1); V.append([u * w, y0 - t * (h - tat * abs(np.sin(u * 7 + seed)) * r.uniform(.3, 1) * (t > .6)), .028 * np.sin(t * 5 + u * 2.4) * t])
    V = np.array(V); v, t = solid(V, quads(grid(n, m, False)), .006); q = Piece(v, t, B0, "cloth", col); q.uv = np.stack([v[:, 0] / (w * 2.2) + .5, (y0 - v[:, 1]) / (h * 1.05)], 1); q.flag = 1. if sun else 0.; return q
def bar(w, y, r, mat, col): return S(cap((-w, y, 0), (w, y, 0), r, r), (-w - .02, y - .03, -.03), (w + .02, y + .03, .03), .008, 160, mat, col)
@wp
def banner(): return [shaft(-1.0, 1.75, .017), bar(.36, 1.6, .011, "wood", (.3, .2, .13)), flag(.33, 1.6, 1.0, (.78, .7, .5)), S(sph((0, 1.79, 0), .035), (-.05, 1.74, -.05), (.05, 1.84, .05), .012, 160, "metal", GOLD)]
@wp
def banner_dead(): return [shaft(-1.0, 1.7, .017, "bone", (.7, .64, .5), .012), bar(.37, 1.56, .012, "bone", (.7, .64, .5)), flag(.34, 1.56, 1.1, (.07, .12, .1), .34, False, 5), small_skull(np.array([0, 1.74, 0]), .5, "Hips", 1.57)]
# what grows on Morrow at levels 10, 20 and 30. Metres from the joint each hangs on: Spine1, Head, Spine1
OLD = (.72, .66, .53)
def horn(pts, r, res=.011, tris=420, col=OLD, seed=1): q = [np.array(p, float) for p in pts]; return S(sdf.noise(path(q, list(np.linspace(r, .003, len(q)) if np.ndim(r) == 0 else r)), .0025, 90, seed), np.min(q, 0) - .05, np.max(q, 0) + .05, res, tris, "bone", col)
@wp
def mor_ribs():
    o = [S(sdf.noise(uni(*[ell((0, .27 - i * .062, -.165 - .035 * np.sin(i * .5)), (.034, .024, .05)) for i in range(7)], k=.012), .003, 80), (-.08, -.2, -.3), (.08, .36, -.06), .009, 700, "bone", OLD)]
    for s in (1, -1):
        for i, (w, h, l) in enumerate(((.13, .2, .2), (.2, .235, .25), (.27, .23, .27), (.33, .18, .25))): o.append(horn([(s * .02, .25 - i * .035, -.17), (s * w * .6, .29 - i * .02, -.2), (s * w, .25 + h * .55, -.17 + i * .012), (s * (w - .015), .25 + h + l * .35, -.08 + i * .012)], .0165, seed=i + 3))
        o.append(horn([(s * .03, .02, -.19), (s * .12, .05, -.25), (s * .2, .0, -.29), (s * .235, -.1, -.27)], .015, seed=9))
    return o + [crystal(np.array([0, .3, -.215]), .021, .06, "soul", (.3, 1, .7))]
@wp
def mor_antlers():
    o = []
    for s in (1, -1):
        m = [(s * .07, .115, -.01), (s * .14, .21, -.035), (s * .2, .33, -.05), (s * .19, .47, -.02), (s * .23, .59, .02)]; o.append(horn(m, .017, tris=560, seed=5))
        for a, b, c in ((1, (s * .1, .33, .055), (s * .11, .42, .075)), (2, (s * .285, .39, -.02), (s * .325, .47, .0)), (3, (s * .14, .55, -.05), (s * .13, .62, -.03)), (1, (s * .2, .22, -.11), (s * .255, .27, -.15))): o.append(horn([m[a], b, c], .0105, tris=170, seed=a + 7))
    for i in range(7): a = (i - 3) * .4; r = .098; o.append(horn([(np.sin(a) * r, .125, np.cos(a) * r * 1.05), (np.sin(a) * r * 1.12, .165, np.cos(a) * r * 1.15), (np.sin(a) * r * 1.2, .165 + (.075 if i % 2 else .045), np.cos(a) * r * 1.05)], .0085, .008, 90, seed=i))
    return o + [crystal(np.array([0, .225, .075]), .015, .055, "soul", (.3, 1, .7))]
@wp
def mor_wings():
    o = []
    for s in (1, -1):
        sh, el, wr = np.array([s * .06, .13, -.17]), np.array([s * .34, .52, -.34]), np.array([s * .5, .8, -.24]); o += [horn([sh, sh * .5 + el * .5 + [0, .03, -.03], el], [.022, .016, .021], tris=360, seed=2), horn([el, el * .5 + wr * .5 + [s * .02, 0, -.02], wr], [.02, .013, .018], tris=360, seed=3)]
        for i, (x, y, z) in enumerate(((.86, .72, -.2), (.88, .36, -.27), (.76, .02, -.33), (.56, -.22, -.36))): e = np.array([s * x, y, z]); m = wr * .5 + e * .5 + [s * .06, .07 - i * .02, -.04]; o.append(horn([wr, m, e], [.0125, .008, .002], tris=230, seed=i + 11))
        o.append(horn([wr, wr + [s * .03, .1, .06], wr + [s * .01, .19, .12]], .012, tris=130, seed=17)); o += [small_skull(el + [0, .02, .02], .42, "Hips", s * .6), crystal(wr, .016, .05, "soul", (.3, 1, .7))]
    return o
def pavise(col, rim, rimc):
    n, m = 9, 9; V = np.array([[u * .3, .52 - i / (n - 1) * 1.18, .09 - (u * .3) ** 2 * 1.2] for i in range(n) for u in np.linspace(-1, 1, m)]); T = quads(grid(n, m, False)); v, t = solid(V, T[:, ::-1] if normals(V, T)[:, 2].sum() < 0 else T, .016); q = Piece(v, t, B0, "cloth", col); q.uv = np.stack([v[:, 0] / .62 + .5, (.36 - v[:, 1]) / .62], 1); q.flag = 1.
    z = lambda x: .1 - x * x * 1.2; e = [(-.3, .52, z(.3)), (0, .55, z(0)), (.3, .52, z(.3)), (.3, -.1, z(.3)), (.3, -.66, z(.3)), (0, -.69, z(0)), (-.3, -.66, z(.3)), (-.3, -.1, z(.3)), (-.3, .52, z(.3))]
    return [q, S(path(e, [.017] * len(e)), (-.34, -.73, -.05), (.34, .59, .14), .014, 700, rim, rimc)]
@wp
def tower(): return pavise((.74, .7, .6), "metal", STEEL)
@wp
def tower_bone(): q = pavise((.12, .13, .11), "bone", (.74, .68, .54)); q[0].flag = 0.; return q + [small_skull(np.array([0, .02, .12]), 1.15, "Hips")]
@wp
def loaf(): c = np.array([.03, .1, .06]); return [S(sub(uni(ell(c, (.095, .075, .155)), k=.01), *[cap(c + [-.09, .078, z], c + [.09, .078, z + .05], .009) for z in (-.09, -.03, .03, .09)], k=.012), c - .2, c + .2, .009, 420, "leather", (.78, .5, .22))]
def poleaxe(sh, steel, bone=False):
    f = inter(sub(cap((0, 1.18, .05), (0, 1.18, .17), .13, .2), box((0, 1.18, .62), (.3, .5, .36)), k=.004), box((0, 1.18, .12), (.013, .3, .24), .004)); o = [shaft(-.95, 1.05, .017, *sh), S(f, (-.03, .92, -.02), (.03, 1.44, .36), .0085, 620, "metal", steel)]
    o.append(S(uni(cap((0, 1.18, -.02), (0, 1.13, -.2), .022, .003), box((0, 1.17, 0), (.026, .14, .028), .01), k=.012), (-.05, 1.0, -.23), (.05, 1.34, .05), .01, 260, "metal", steel)); b = blade(.42, .028, .009, y0=1.28, col=steel, tip=.3); return o + [b]
@wp
def halberd(): return poleaxe(("wood", (.3, .14, .1)), STEEL) + [L([(.02, .9 + i * .03), (.034 - i * .004, .915 + i * .03), (.02, .93 + i * .03)], "cloth", (.62, .14, .1), 10) for i in range(3)]
@wp
def halberd_dead(): return poleaxe(("bone", (.68, .62, .5)), (.24, .25, .29)) + [small_skull(np.array([0, 1.0, .02]), .5, "Hips", 1.57)]
def xbow(wood, metal, string):
    limbs = path([(-.44, .3, -.0), (-.3, .4, 0), (0, .45, 0), (.3, .4, 0), (.44, .3, 0)], [.009, .016, .021, .016, .009]); o = [S(uni(box((0, .12, 0), (.022, .34, .026), .012), box((0, -.27, -.03), (.02, .1, .045), .016), cap((0, -.02, -.03), (0, -.06, -.11), .012, .009), k=.02), (-.06, -.42, -.15), (.06, .5, .06), .012, 420, "wood", wood), S(limbs, (-.48, .25, -.04), (.48, .5, .04), .0095, 520, "metal", metal)]
    o.append(S(uni(cap((-.43, .3, .0), (0, .08, .028), .003), cap((.43, .3, 0), (0, .08, .028), .003), k=.002), (-.46, .05, -.02), (.46, .33, .05), .006, 160, "cloth", string)); o.append(S(uni(path([(-.05, .46, 0), (-.055, .56, 0), (.055, .56, 0), (.05, .46, 0)], [.008] * 4), k=.004), (-.08, .43, -.03), (.08, .6, .03), .008, 160, "metal", IRON))
    return o + [S(cap((0, .09, .034), (0, .5, .034), .008), (-.02, .06, .015), (.02, .53, .055), .008, 80, "wood", (.6, .5, .36)), S(cap((0, .5, .034), (0, .58, .034), .013, .001), (-.02, .47, .01), (.02, .6, .055), .007, 60, "metal", metal)]
def flat_(ps):
    """turned over in the hand until the bow lies level when it is aimed"""
    c, s = .824, .567
    for p in ps: x, y, z = p.v.T; p.v = np.stack([x * s + z * c, y, z * s - x * c], 1)
    return ps
@wp
def crossbow(): return flat_(xbow((.38, .23, .13), STEEL, (.82, .78, .68)))
@wp
def crossbow_dead(): return flat_(xbow((.62, .56, .45), (.3, .3, .33), (.4, .8, .6)))
def lamp_(mat, col):
    c = np.array([0, .86, .2]); return [shaft(-1.0, 1.05, .015, "wood", (.32, .2, .12)), S(path([(0, 1.0, 0), (0, 1.13, .04), (0, 1.15, .14), (0, 1.07, .2)], [.012, .013, .011, .007]), (-.03, .96, -.04), (.03, 1.2, .25), .009, 260, "metal", GOLD), L([(.0005, .2), (.03, .18), (.085, .12), (.09, .105), (.07, .1)], "metal", GOLD, 12, c), L([(.07, -.13), (.09, -.125), (.085, -.1), (.06, -.095)], "metal", GOLD, 12, c), L([(.0005, -.1), (.055, -.095), (.066, .0), (.055, .1), (.0005, .1)], mat, col, 12, c)] + [S(cap(c + [np.sin(a) * .075, -.115, np.cos(a) * .075], c + [np.sin(a) * .075, .11, np.cos(a) * .075], .0055), c + [np.sin(a) * .075 - .02, -.14, np.cos(a) * .075 - .02], c + [np.sin(a) * .075 + .02, .13, np.cos(a) * .075 + .02], .008, 40, "metal", GOLD) for a in np.arange(6) * 1.0472]
@wp
def lamp_staff(): return lamp_("lamp", (1., .74, .36))
@wp
def lamp_dead(): return lamp_("soul", (.3, 1, .7))
@wp
def firepipe(): return [L([(.0005, -.42), (.022, -.42), (.022, .55), (.03, .57), (.03, .62), (.024, .64), (.05, .8), (.058, .8), (.05, .795), (.02, .66), (.0005, .66)], "metal", (.4, .36, .33), 14), L([(.0005, .665), (.03, .7), (.0005, .72)], "metal", (.12, .1, .1), 10), S(uni(cap((0, .05, 0), (0, .05, -.12), .014), cap((0, -.3, 0), (0, -.36, -.1), .015), k=.01), (-.04, -.42, -.16), (.04, .1, .04), .012, 160, "wood", (.3, .19, .12))] + [L([(.022, y), (.032, y + .005), (.032, y + .035), (.022, y + .04)], "metal", (.6, .42, .2), 14) for y in (-.15, .2, .45)]
@wp
def cane(): return [shaft(-.62, .1, .011, "wood", (.86, .84, .78), .003), S(uni(cap((0, .1, 0), (0, .13, .02), .013), cap((0, .13, .02), (0, .12, .1), .013), k=.008), (-.03, .07, -.03), (.03, .17, .14), .008, 120, "wood", (.3, .19, .12))]
@wp
def catalogue(): return [S(box((s * .13, .06, .1), (.125, .02, .17), .01), (s * .13 - .15, .02, -.1), (s * .13 + .15, .1, .3), .012, 160, "cloth", (.86, .8, .64)) for s in (1, -1)] + [S(box((0, .035, .1), (.275, .012, .19), .008), (-.3, 0, -.12), (.3, .07, .32), .012, 160, "leather", (.45, .08, .07))]
@wp
def flail():
    o = [shaft(-.4, .42, .016, "wood", (.28, .18, .11))]; r = np.random.default_rng(6)
    for k, a in enumerate((-.35, .0, .35)):
        P = [np.array([np.sin(a) * i * .05, .43 + i * .062 - .012 * i * i * .1, .02 * np.sin(i * 1.3 + k)]) for i in range(7)]; o += [S(sub(ell(q, (.013, .02, .007) if i % 2 else (.007, .02, .013)), ell(q, (.006, .012, .02) if i % 2 else (.02, .012, .006)), k=.001), q - .03, q + .03, .006, 40, "metal", (.4, .38, .36)) for i, q in enumerate(P[:-1])]
        e = P[-1]; o.append(S(uni(sph(e, .026), *[cap(e, e + d / np.linalg.norm(d) * .05, .008, .001) for d in r.normal(size=(7, 3))], k=.004), e - .06, e + .06, .008, 170, "metal", (.36, .33, .31)))
    return o
@wp
def gaff(): return [shaft(-.95, .85, .018, "wood", (.36, .27, .18)), S(uni(cap((0, .8, 0), (0, 1.12, 0), .016, .011), path([(0, 1.05, 0), (0, 1.2, .03), (0, 1.27, .12), (0, 1.2, .2), (0, 1.1, .2)], [.012, .013, .013, .01, .002]), cap((0, 1.1, 0), (0, 1.3, -.01), .011, .001), k=.008), (-.04, .76, -.04), (.04, 1.34, .24), .009, 420, "metal", (.4, .37, .35))]
@wp
def limesack(): return [S(sdf.noise(uni(ell((0, -.13, .02), (.085, .12, .08)), ell((0, .0, .0), (.035, .035, .035)), k=.05), .006, 34), (-.12, -.28, -.1), (.12, .06, .13), .012, 320, "cloth", (.8, .78, .7)), S(ell((0, -.022, 0), (.034, .012, .034)), (-.05, -.05, -.05), (.05, .02, .05), .008, 90, "cloth", (.42, .33, .2))]
@wp
def ratpole():
    o = [shaft(-1.0, 1.25, .015, "wood", (.4, .3, .2)), S(cap((-.28, 1.2, 0), (.28, 1.2, 0), .011), (-.31, 1.17, -.03), (.31, 1.23, .03), .008, 90, "wood", (.4, .3, .2))]
    for i, x in enumerate((-.24, -.12, .1, .22)): y = .98 - .03 * (i % 2); o.append(S(uni(path([(x, 1.2, 0), (x + .005, 1.1, .006), (x, y + .05, 0)], [.004, .005, .011]), ell((x, y, 0), (.028, .062, .027)), ell((x, y - .075, .006), (.018, .028, .018)), mirror(lambda p: 1.0 + p[..., 0] * 0), k=.012), (x - .06, y - .13, -.05), (x + .06, 1.23, .05), .0095, 230, "fur", ((.23, .19, .17), (.34, .28, .22))[i % 2]))
    return o
@wp
def mancatcher():
    f = lambda m: path([(0, 1.05, 0), (m * .1, 1.13, 0), (m * .17, 1.27, 0), (m * .14, 1.41, 0), (m * .05, 1.48, 0)], [.014, .013, .012, .01, .005]); o = [shaft(-1.0, 1.02, .017, "wood", (.33, .24, .16))]
    return o + [S(uni(cap((0, .92, 0), (0, 1.08, 0), .023, .018), f(1), f(-1), *[cap((m * x, y, 0), (m * (x - .055), y + .004, 0), .008, .001) for m in (1, -1) for x, y in ((.15, 1.22), (.17, 1.3), (.14, 1.38))], k=.006), (-.22, .88, -.04), (.22, 1.52, .04), .0095, 620, "metal", (.52, .52, .54))]
@wp
def bonesaw(): return [S(uni(path([(0, -.06, .0), (0, .0, .035), (0, .08, .0)], [.015, .018, .015]), cap((0, -.06, 0), (0, .08, 0), .014), k=.01), (-.03, -.09, -.03), (.03, .11, .07), .009, 180, "wood", (.34, .2, .12)), S(uni(path([(0, .08, -.02), (0, .16, -.09), (0, .5, -.09), (0, .56, .0)], [.009] * 4), k=.004), (-.02, .05, -.12), (.02, .59, .03), .008, 170, "metal", STEEL)] + [S(uni(box((0, .32, .012), (.0022, .24, .014)), *[cap((0, .1 + i * .032, .02), (0, .108 + i * .032, .042), .005, .001) for i in range(15)], k=.002), (-.02, .05, -.02), (.02, .59, .06), .0065, 330, "metal", (.62, .6, .6))]
@wp
def rapier(): return [L([(.0005, -.1), (.016, -.095), (.02, -.08), (.012, -.062)], "metal", GOLD), L([(.011, -.06), (.013, .0), (.011, .07)], "leather", (.13, .1, .12)), S(uni(sub(ell((0, .1, 0), (.06, .045, .06)), ell((0, .08, 0), (.054, .045, .054)), k=.002), path([(0, .09, .055), (0, .02, .075), (0, -.07, .03)], [.006] * 3), cap((-.11, .1, 0), (.11, .1, 0), .006), k=.004), (-.13, -.09, -.08), (.13, .16, .1), .0085, 520, "metal", GOLD), blade(1.02, .012, .005, tip=.3)]
@wp
def physic():
    """a rod, a snake that has been told to behave, and a still"""
    P = [(np.sin(t * 7.5) * .045, -.25 + t * 1.0, np.cos(t * 7.5) * .045) for t in np.linspace(0, 1, 22)]; o = [shaft(-1.0, .85, .0145, "wood", (.62, .5, .34), .003), S(path(P, list(np.linspace(.004, .015, 18)) + [.017, .019, .02, .012]), (-.09, -.3, -.09), (.09, .82, .09), .0095, 620, "metal", GOLD)]
    return o + [S(uni(path([(0, .84, .11), (0, .93, .13), (0, 1.02, .1)], [.007] * 3), path([(0, .84, -.11), (0, .93, -.13), (0, 1.02, -.1)], [.007] * 3), cap((0, .84, -.11), (0, .84, .11), .009), k=.004), (-.03, .8, -.17), (.03, 1.06, .17), .0085, 240, "metal", GOLD), S(uni(ell((0, .95, 0), (.062, .07, .062)), cap((0, 1.0, 0), (0, 1.12, 0), .017, .015), k=.02), (-.09, .85, -.09), (.09, 1.16, .09), .0085, 420, "holy", (1, .76, .36))]
@wp
def vial(): return [S(uni(ell((0, 0, 0), (.045, .05, .045)), cap((0, .03, 0), (0, .1, 0), .015), k=.015), (-.06, -.06, -.06), (.06, .13, .06), .008, 240, "soul", (.55, 1, .3)), S(cap((0, .1, 0), (0, .125, 0), .014), (-.03, .08, -.03), (.03, .15, .03), .008, 40, "wood", (.4, .28, .18))]
def hawk_(col, bone=False):
    w = lambda m: uni(path([(m * .04, .02, .02), (m * .17, .07, .03), (m * .34, .04, -.03)], [.022, .017, .006]), *[cap((m * (.08 + i * .045), .045, .015), (m * (.1 + i * .056), .03, -.13 - .012 * (3 - abs(i - 2))), .015, .006) for i in range(6)], k=.012)
    o = [S(uni(ell((0, .0, 0), (.036, .036, .085)), sph((0, .03, .085), .027), *[cap((x, .0, -.06), (x * 2.2, -.005, -.2), .017, .012) for x in (-.02, 0, .02)], w(1), w(-1), k=.014), (-.4, -.09, -.25), (.4, .14, .15), .0115, 1200, "bone" if bone else "fur", col), S(path([(0, .032, .105), (0, .03, .13), (0, .014, .138)], [.011, .008, .002]), (-.03, -.01, .08), (.03, .06, .16), .006, 70, "bone", (.75, .62, .25))]
    return o + [S(sph((m * .016, .04, .1), .006), (m * .016 - .012, .028, .088), (m * .016 + .012, .052, .112), .004, 40, "soul" if bone else "holy", (.3, 1, .7) if bone else (1, .7, .2)) for m in (1, -1)]
@wp
def hawk(): return hawk_((.45, .32, .2))
@wp
def crow(): return hawk_((.2, .2, .27), True)
# ------------------------------------------------------------------ faces to put on over your own, in the frame of the head
HB = np.array([0, .062, .03])
def face_(f, tris=1400, mat="bone", col=(.8, .75, .62), hole=True):
    """a plate over the front of the skull, with somewhere to look out of"""
    g = lambda p: np.maximum(np.maximum(f(p), -ell(HB + [0, 0, -.02], (.083, .122, .104))(p)), -(p[..., 2] - .012)); g = sub(g, *[ell(HB + [s * .036, .004, .1], (.022, .0145, .06)) for s in (1, -1)], k=.004) if hole else g
    return S(g, (-.17, -.16, -.03), (.17, .27, .36), .0068, tris, mat, col)
MB = lambda k=1.0: ell(HB + [0, -.005, -.01], (.1 * k, .138 * k, .124 * k))
def eyes_(col=(.3, 1, .7), mat="soul"): return [S(sph(HB + [s * .036, .004, .085], .0115), HB + [s * .036 - .02, -.016, .065], HB + [s * .036 + .02, .024, .105], .005, 60, mat, col) for s in (1, -1)]
def rim_(col, mat="metal", r=.026): return [S(lambda p, s=s: np.hypot(np.hypot(p[..., 0] - HB[0] - s * .037, p[..., 1] - HB[1] - .005) - r, p[..., 2] - HB[2] - .1) - .0062, HB + [s * .037 - .045, -.04, .075], HB + [s * .037 + .045, .05, .125], .0055, 200, mat, col) for s in (1, -1)]
@wp
def mk_beak(): return [face_(uni(MB(), path([HB + [0, -.01, .09], HB + [0, -.03, .19], HB + [0, -.085, .28], HB + [0, -.155, .325]], [.054, .043, .024, .003]), k=.03), 1700, "leather", (.2, .13, .1))] + rim_((.7, .52, .26)) + eyes_()
@wp
def mk_saint():
    a = np.linspace(-1.5, 1.5, 11); return [face_(uni(MB(), ell(HB + [0, -.012, .115], (.013, .032, .016)), k=.018), 1300, "metal", (.95, .74, .34))] + [S(uni(*[cap(HB + [np.sin(x) * .11, .02 + np.cos(x) * .12, -.02], HB + [np.sin(x) * (.2 if i % 2 else .17), .02 + np.cos(x) * (.24 if i % 2 else .2), -.03], .009, .002) for i, x in enumerate(a)], k=.004), (-.26, -.02, -.05), (.26, .36, .06), .009, 700, "metal", (.95, .74, .34))] + eyes_((1, .8, .4), "holy") + [S(uni(*[cap(HB + [s * .036, -.02, .112], HB + [s * .04, -.09, .094], .0055, .003) for s in (1, -1)]), HB + [-.07, -.12, .05], HB + [.07, 0, .14], .005, 110, "leather", (.35, .04, .04))]
@wp
def mk_hound(): return [face_(uni(MB(), path([HB + [0, -.03, .08], HB + [0, -.045, .17], HB + [0, -.055, .22]], [.056, .043, .034]), *[path([HB + [s * .06, .1, .0], HB + [s * .085, .19, -.01], HB + [s * .075, .25, .0]], [.034, .022, .003]) for s in (1, -1)], k=.022), 1700, "bone", (.7, .64, .52))] + eyes_((1, .35, .15), "holy") + [S(uni(*[cap(HB + [s * (.012 + .012 * i), -.06, .235 - .03 * i], HB + [s * (.013 + .012 * i), -.06 - (.05 if i == 1 else .026), .238 - .03 * i], .0065, .001) for i in range(4) for s in (1, -1)], k=.001), HB + [-.08, -.13, .1], HB + [.08, -.03, .27], .006, 260, "bone", (.88, .84, .74))]
@wp
def mk_nobody(): return [face_(MB(), 1000, "bone", (.93, .91, .86), False)]
@wp
def mk_thorns(): r = np.random.default_rng(9); return [S(uni(*[path([HB + [np.sin(a) * .108, .055 + .05 * np.sin(a * n + k), np.cos(a) * .13 - .012] for a in np.linspace(-1.9, 1.9, 18)], [.009] * 18) for n, k in ((2, 0), (3, 2), (2.5, 4))], *[cap(HB + [np.sin(a) * .108, y, np.cos(a) * .13 - .012], HB + [np.sin(a) * .155, y + r.uniform(-.03, .05), np.cos(a) * .18 - .012], .007, .001) for a, y in zip(np.linspace(-1.8, 1.8, 20), r.uniform(.0, .11, 20))], k=.004), (-.2, -.02, -.12), (.2, .22, .24), .0085, 1500, "wood", (.2, .14, .09))] + eyes_()
@wp
def mk_plate(): return [face_(uni(MB(1.03), box(HB + [0, .012, .095], (.085, .026, .02), .01), k=.012), 1300, "metal", (.34, .34, .38))] + [S(uni(*[sph(HB + [s * x, y, z], .0075) for s in (1, -1) for x, y, z in ((.05, -.06, .092), (.04, -.09, .083), (.078, .05, .068), (.083, -.02, .063))], cap(HB + [0, .05, .125], HB + [0, .15, .04], .011, .008), k=.001), HB + [-.11, -.11, .02], HB + [.11, .18, .15], .0065, 380, "metal", (.7, .55, .3))] + eyes_((1, .4, .12), "holy")
FEEL = lambda s, t: HB + np.array([np.interp(t, (0, .5, 1), (s * .04, s * .08, s * .15)), np.interp(t, (0, .5, 1), (.1, .2, .27)), np.interp(t, (0, .5, 1), (.06, .09, .07))])  # along one of its feelers
@wp
def mk_moth(): return [face_(uni(MB(), *[path([HB + [s * .04, .1, .06], HB + [s * .08, .2, .09], HB + [s * .15, .27, .07]], [.011, .008, .004]) for s in (1, -1)], *[cap(FEEL(s, .2 + .19 * i), FEEL(s, .2 + .19 * i) + [s * .034, -.012 + .002 * i, .010], .005, .002) for s in (1, -1) for i in range(5)], k=.01), 1700, "fur", (.62, .55, .44))] + [S(ell(HB + [s * .045, .012, .098], (.036, .042, .016)), HB + [s * .045 - .05, -.05, .07], HB + [s * .045 + .05, .07, .13], .0075, 160, "soul", (.3, 1, .7)) for s in (1, -1)]
@wp
def mk_straw(): return [face_(sdf.noise(uni(MB(1.02), ell(HB + [0, -.02, .1], (.03, .04, .03)), k=.03), .005, 34), 1200, "straw", (.72, .6, .38))] + [S(uni(*[cap(HB + [x, -.06 + .02 * abs(x) * 9, .118 - x * x * 6], HB + [x + .004, -.088 + .02 * abs(x) * 9, .112 - x * x * 6], .004) for x in np.linspace(-.05, .05, 7)], path([HB + [x, -.074 + .18 * abs(x), .117 - x * x * 6] for x in np.linspace(-.06, .06, 7)], [.0045] * 7)), HB + [-.09, -.12, .06], HB + [.09, -.02, .14], .0055, 240, "leather", (.12, .08, .06))] + [S(uni(*[cap(HB + [np.sin(a) * .1, .09, np.cos(a) * .1 - .02], HB + [np.sin(a) * .16, .14 + .03 * (i % 3), np.cos(a) * .13 - .02], .007, .002) for i, a in enumerate(np.linspace(-1.5, 1.5, 11))]), (-.2, .1, -.05), (.2, .28, .16), .009, 330, "straw", (.86, .72, .4))] + eyes_()
@wp
def mk_crown():
    """it had a face in it already"""
    a = np.linspace(0, 6.283, 12, endpoint=False); return [face_(MB(1.02), 1200, "bone", (.16, .15, .19))] + [S(uni(*[path([HB + [np.sin(x) * .105, .085, np.cos(x) * .125 - .012], HB + [np.sin(x) * .118, .15, np.cos(x) * .14 - .012], HB + [np.sin(x) * .112, .2 + (.075 if i % 2 == 0 else .02), np.cos(x) * .13 - .012]], [.014, .011, .0015]) for i, x in enumerate(a)], lambda p: np.hypot(np.hypot(p[..., 0] / .84, p[..., 2] - HB[2] + .012) - .127, p[..., 1] - HB[1] - .09) - .012, k=.007), (-.17, .11, -.17), (.17, .4, .2), .0088, 1700, "bone", (.75, .69, .55))] + eyes_((.7, .35, 1), "soul") + [crystal(HB + np.array([0, .125, .135]), .015, .04, "soul", (.7, .35, 1))]
# ------------------------------------------------------------------ what people hold when they are not holding a weapon
def pail_(w, h, mat, col, band): return [L([(.0005, -.2 - h), (w * .82, -.2 - h), (w, -.2), (w * .96, -.198), (w * .78, -.18 - h), (.0005, -.18 - h)], mat, col, 18)] + [L([(w * k, y), (w * k + .004, y + .004), (w * k + .004, y + .02), (w * k, y + .024)], "metal" if band == IRON else mat, band, 18) for k, y in ((.88, -.2 - h * .72), (.97, -.2 - h * .22))] + [S(path([(np.cos(a) * w * .97, -.2 + np.sin(a) * .2, 0) for a in np.linspace(0, np.pi, 13)], [.005] * 13), (-w - .02, -.22, -.02), (w + .02, .02, .02), .008, 140, "metal" if band == IRON else mat, band)]
@wp
def bucket(): return pail_(.13, .24, "wood", (.5, .37, .24), IRON) + [L([(.0005, -.235), (.12, -.235)], "cloth", (.5, .64, .72), 16)]
@wp
def basket(): return pail_(.17, .13, "straw", (.7, .52, .3), (.56, .4, .22)) + [S(sdf.noise(ell((0, -.2, 0), (.14, .05, .14)), .012, 26), (-.18, -.29, -.18), (.18, -.12, .18), .016, 150, "cloth", (.86, .82, .74))]
@wp
def sledge(): return [shaft(-.12, .36, .013, "wood", (.46, .33, .2)), S(box((0, .36, .02), (.03, .032, .075), .008), (-.05, .3, -.08), (.05, .42, .12), .008, 160, "metal", (.38, .38, .41))]
@wp
def broom(): return [shaft(-.75, .62, .0135, "wood", (.5, .38, .24)), S(sdf.noise(cap((0, .62, 0), (0, .95, 0), .03, .1), .012, 60), (-.13, .56, -.13), (.13, 1.06, .13), .013, 420, "straw", (.72, .56, .3)), L([(.034, .64), (.04, .65), (.04, .67), (.034, .68)], "cloth", (.5, .2, .14), 12)]
@wp
def ladle(): return [shaft(-.35, .62, .011, "wood", (.5, .37, .22)), S(sub(ell((0, .68, .02), (.055, .07, .035)), ell((0, .68, .05), (.045, .06, .035)), k=.004), (-.08, .58, -.04), (.08, .78, .08), .008, 180, "wood", (.5, .37, .22))]
@wp
def mug(): return [L([(.0005, -.055), (.038, -.055), (.044, .06), (.04, .062), (.036, -.04), (.0005, -.04)], "wood", (.52, .38, .24), 14), L([(.0415, .02), (.046, .024), (.046, .034), (.042, .038)], "metal", IRON, 14), L([(.0005, .05), (.038, .05)], "cloth", (.6, .4, .16), 12)]
@wp
def fiddle():
    """neck in the hand, and the rest of it under the chin"""
    f = uni(ell((0, -.29, .0), (.1, .1, .026)), ell((0, -.42, .0), (.118, .1, .027)), k=.03); f = sub(f, mirror(ell((.118, -.352, 0), (.034, .05, .05))), k=.01); C = (.5, .22, .08)
    return [S(f, (-.15, -.55, -.05), (.15, -.16, .05), .0095, 620, "wood", C), S(uni(box((0, -.06, .012), (.012, .16, .01), .004), path([(0, .1, .01), (0, .15, 0), (0, .17, -.025), (0, .15, -.04)], [.012, .012, .011, .006]), k=.008), (-.03, -.24, -.06), (.03, .2, .04), .008, 220, "wood", (.16, .1, .07)), S(uni(box((0, -.38, .036), (.03, .004, .012), .002), box((0, -.17, .03), (.0025, .22, .0015))), (-.05, -.41, .02), (.05, .08, .06), .006, 90, "bone", (.85, .8, .66))]
@wp
def fbow(): return [S(uni(path([(0, -.06, 0), (0, .2, .012), (0, .44, .01), (0, .58, -.004)], [.006, .005, .0045, .004]), box((0, -.045, -.016), (.006, .022, .014), .003), k=.004), (-.02, -.09, -.05), (.02, .62, .03), .0055, 160, "wood", (.34, .18, .09)), S(cap((0, -.03, -.028), (0, .575, -.012), .0028), (-.01, -.05, -.04), (.01, .6, 0), .005, 50, "cloth", (.92, .9, .82))]
@wp
def nosegay():
    from flowers import Bunch
    b = Bunch(21); r = b.r
    for i in range(11):
        a = i * 2.4; d = .017 * np.sqrt(i); q = np.array([np.sin(a) * d, .115 + .022 * (i % 3) - d * .3, np.cos(a) * d]); k = i % 4
        b.stalk([(-np.sin(a) * d * .35, -.095 + .012 * (i % 3), -np.cos(a) * d * .35), (0, -.01, 0), q], .0023, .0019, (.28, .44, .18)); b.head(q, (np.sin(a) * d * 14, 1, np.cos(a) * d * 14), (.030, .027, .031, .028)[k], ("rose", "buttercup", "daisy", "cornflower")[k], ((.92, .28, .34), (.98, .82, .3), (.95, .93, .9), (.5, .44, .92))[k])
    for i in range(6): a = i * 1.047 + .4; b.leaf((np.sin(a) * .008, .01, np.cos(a) * .008), a, .085, .016, 48, .3)
    q = b.piece("cloth"); q.uv = np.zeros((len(q.v), 2)); return [q, L([(.011, -.034), (.0165, -.022), (.0165, .0), (.012, .012)], "cloth", (.86, .8, .66), 12)]
@wp
def letter(): return [S(box((0, .06, .05), (.055, .004, .08), .002), (-.08, .04, -.05), (.08, .08, .15), .009, 90, "cloth", (.93, .88, .76)), S(ell((0, .066, .05), (.014, .005, .014)), (-.03, .05, .02), (.03, .08, .08), .006, 50, "leather", (.62, .1, .08))]
@wp
def linen(): return [S(sdf.noise(uni(ell((.06, .02, .1), (.17, .03, .12)), ell((.12, -.08, .12), (.08, .12, .06)), k=.05), .014, 20), (-.18, -.26, -.08), (.3, .12, .28), .016, 320, "cloth", (.95, .93, .87))]
@wp
def staffcrook(): return [shaft(-.95, .78, .0135, "wood", (.48, .35, .22)), S(path([(0, .76, 0), (0, .9, 0), (0, 1.0, .05), (0, 1.0, .14), (0, .92, .18), (0, .86, .15)], [.0135, .0135, .013, .012, .011, .008]), (-.03, .72, -.03), (.03, 1.04, .22), .009, 260, "wood", (.4, .28, .17))]
def job(a): n, p = a; ps = W[n](); r = [(q.v + [0, 0, 0], q.t, q.c) for q in ps]; return n, export_static(n, ps, p), r
if __name__ == "__main__":
    with Pool(4) as P: res = P.map(job, [(n, sys.argv[1]) for n in (sys.argv[3].split(",") if len(sys.argv) > 3 else W)], 1)
    print({n: t for n, t, _ in res})
    if len(sys.argv) > 2:
        import rast; parts = []
        for i, (n, t, r) in enumerate(res): parts += [(v[:, [2, 1, 0]] * [1, 1, -1] + [(i % 11 - 5) * .52, -1.15 * 2 * (i // 11) + 1.2, 0], q, c) for v, q, c in r]
        rast.render(parts, sys.argv[2], ((.35, .1),), 1300, (0, 0, 0), 5.9)

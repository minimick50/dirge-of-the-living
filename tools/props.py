"""World props and architecture. Metres, Y up, front toward +Z. Also writes collision footprints."""
import sys, os, json
from multiprocessing import Pool
import numpy as np
import charkit as K, sdf
from strip import strip
from charkit import Piece, lathe, quads, grid, normals, one, smooth, solid
from characters import small_skull, ao
from sdf import *
from glb import GLB
from flowers import Bunch
RN = np.random.default_rng
B0 = one("Hips")
STONE, WHITE, PLAS, WOOD, DWOOD, ROOF, THAT = (.8, .78, .75), (.95, .93, .88), (.95, .9, .8), (.75, .66, .55), (.42, .34, .28), (.9, .8, .72), (.95, .88, .7)
GOLD, IRONC = (.85, .62, .25), (.24, .24, .27)
P, FOOT = {}, {}
def prop(*boxes, circles=(), h=3.0):
    """boxes: (cx, cz, hx, hz, yaw) footprints that block movement"""
    def d(f): P[f.__name__] = f; FOOT[f.__name__] = {"boxes": [list(map(float, b)) for b in boxes], "circles": [list(map(float, c)) for c in circles], "h": h}; return f
    return d


def rotm(e): from scipy.spatial.transform import Rotation as R; return R.from_euler("YXZ", [e[1], e[0], e[2]], degrees=True).as_matrix()
def bx(c, s, mat, col=(1, 1, 1), rot=None, bev=.02, jit=0.0, seed=0, taper=1.0):
    """bevelled box with flat shading. s = full size"""
    h = np.array(s, float) / 2; b = min(bev, h.min() * .6); V, T = [], []; idx = {}
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                for k in range(3): p = np.array([sx, sy, sz]) * h; q = p - np.array([sx, sy, sz]) * b; q[k] = p[k]; idx[(sx, sy, sz, k)] = len(V); V.append(q)
    S = [-1, 1]
    def q4(a, b_, c_, d): T.extend([[a, b_, c_], [a, c_, d]])
    for k in range(3):
        o = [i for i in range(3) if i != k]
        for s_ in S:
            f = lambda a, b_: idx[tuple({k: s_, o[0]: a, o[1]: b_}[i] for i in range(3)) + (k,)]; q4(f(-1, -1), f(1, -1), f(1, 1), f(-1, 1))
        for a in S:
            for b_ in S:
                e = lambda t, kk: idx[tuple({k: t, o[0]: a, o[1]: b_}[i] for i in range(3)) + (kk,)]; q4(e(-1, o[0]), e(1, o[0]), e(1, o[1]), e(-1, o[1]))
    for a in S:
        for b_ in S:
            for c_ in S: T.append([idx[(a, b_, c_, 0)], idx[(a, b_, c_, 1)], idx[(a, b_, c_, 2)]])
    V = np.array(V); T = np.array(T); m = V[T].mean(1); n = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]); f = np.einsum("ij,ij->i", n, m) < 0; T[f] = T[f][:, ::-1]
    if taper != 1: k = (V[:, 1:2] + h[1]) / (2 * h[1]); V[:, [0, 2]] *= 1 + (taper - 1) * k
    if jit: r = RN(seed); g = r.normal(size=(8, 3)) * jit; ix = ((V > 0) @ [1, 2, 4]); V = V + g[ix]
    p = Piece(V, T, B0, mat, col); p.uvb = V + np.array(c) * [1, 1, 1] * .37; p.flat = True
    if rot is not None: M = rotm(rot); p.v = p.v @ M.T
    p.v = p.v + np.array(c, float); return p
def sh(V, T, mat, col, flat=True): p = Piece(V, T, B0, mat, col); p.flat = flat; p.uvb = p.v; return p
def fixn(p, c):
    n = normals(p.v, p.t)
    if np.einsum("ij,ij->i", n, p.v - np.array(c)).sum() < 0: p.t = p.t[:, ::-1]
    return p
def lat(prof, mat, col, seg=16, at=(0, 0, 0), flat=False):
    v, t = lathe(prof, seg); p = fixn(sh(v + np.array(at), t, mat, col, flat), np.array(at) + [0, np.mean([q[1] for q in prof]), 0])
    if mat in ("stone", "marble", "plaster", "slab", "planks", "bark"):
        wrap_round(p, at)
        if flat: i = p.t.ravel(); p.v, p.w, p.uvb = p.v[i], p.w[i], p.uvb[i]; p.c = p.c[i]; p.uv = p.wrap.reshape(-1, 2); p.t = np.arange(len(i)).reshape(-1, 3); p.apart = True; del p.wrap  # every face its own corners
    return p
def org(f, lo, hi, res, tris, mat, col):
    thin = min((float(r.min()) for _, r in getattr(f, "limbs", ())), default=1e9) * .9  # a twig thinner than the grid it is carved on comes out as crumbs in the air
    if thin < res: res = max(min(res, thin), (np.prod(np.array(hi, float) - np.array(lo, float)) / 7e6) ** (1 / 3))
    if tris and hasattr(f, "limbs"): tris = int(tris * 1.12) + 6
    v, t = whole(*mesh(f, lo, hi, res, tris), len(getattr(f, "limbs", ())) == 1); p = sh(v, t, mat, col, False)
    if mat in ("bark", "planks") and hasattr(f, "limbs"): wrap_limb(p, f.limbs)
    return p
def whole(v, t, one):
    """without the crumbs: whatever hangs in the air beside a limb, and scraps of a few faces beside anything"""
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
    l = connected_components(coo_matrix((np.ones(len(t) * 2), (np.r_[t[:, 0], t[:, 1]], np.r_[t[:, 1], t[:, 2]])), shape=(len(v),) * 2), directed=False)[1][t[:, 0]]; c = np.bincount(l)
    if (c > 0).sum() < 2: return v, t
    t = t[c[l] == c.max()] if one else t[c[l] > 4]; k = np.unique(t); m = np.zeros(len(v), int); m[k] = np.arange(len(k)); return v[k], m[t]
def turns(a): return a - a[:, :1] - np.round((a - a[:, :1]) / (2 * np.pi)) * 2 * np.pi + a[:, :1]  # the three corners of a face on the same side of where a circle closes
def flat_on(q, n, s):
    """the picture laid straight on, from whichever side each face looks to"""
    k = np.abs(n).argmax(1)[:, None, None]; return np.where(k == 0, np.stack([q[..., 2], -q[..., 1]], -1), np.where(k == 1, q[..., [0, 2]], np.stack([q[..., 0], -q[..., 1]], -1))) * s
def wrap_round(p, at, more=1):
    """anything turned: each band of it has the pattern going round a whole number of times. On a wall the courses lie level, and on a rim the joints point to the middle. A disc has the picture laid straight on"""
    s = SCALE[p.mat] * more; q = p.v[p.t] - np.array(at, float); r = np.hypot(q[..., 0], q[..., 2]); n = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]); n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-12
    a = turns(np.arctan2(q[..., 0], q[..., 2])); lo, hi = r.min(1), r.max(1); N = np.maximum(1, np.round(2 * np.pi * np.round((lo + hi) / 2, 3) * s)); rim = np.abs(n[:, 1]) > .72; up = np.where(rim[:, None], r, -q[..., 1]) * s
    p.wrap = np.where(((lo < .04) | (hi > lo * 2.4))[:, None, None], flat_on(q, n, SCALE[p.mat]), np.stack([a / (2 * np.pi) * N[:, None], up][::-1 if p.mat == "bark" else 1], -1))
def wrap_limb(p, limbs):
    """bark runs along a limb and goes round it a whole number of times, finer on a twig than on a trunk"""
    s = SCALE[p.mat]; q = p.v[p.t]; m = q.mean(1); best = np.full(len(m), 1e9); out = np.zeros((len(m), 3, 2)); n = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]); n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-12
    for L, R in limbs:
        d = L[1:] - L[:-1]; l = np.linalg.norm(d, axis=1); k = l > 1e-6; d, l, A, Ra, Rb = d[k] / l[k][:, None], l[k], L[:-1][k], R[:-1][k], R[1:][k]
        if len(d) == 0: continue
        x = np.cross(d[0], [0, 0, 1.0] if abs(d[0][2]) < .8 else [1.0, 0, 0]); X = []
        for e in d: x = x - e * (x @ e); x = x / np.linalg.norm(x); X.append(x)  # carried along the limb without twisting
        X = np.array(X); Y = np.cross(d, X); start = np.concatenate([[0], np.cumsum(l)[:-1]])
        def near(P): t = np.clip(np.einsum("nsk,sk->ns", P[:, None] - A, d) / l, 0, 1); return np.linalg.norm(P[:, None] - A - (t * l)[..., None] * d, axis=2) - (Ra + (Rb - Ra) * t), t
        mine = near(m)[0].min(1); take = mine < best; best = np.minimum(best, mine)
        if not take.any(): continue
        C = q[take].reshape(-1, 3); g, t = near(C); i = g.argmin(1); w = C - A[i]; along = np.einsum("nk,nk->n", w, d[i]); a = np.arctan2(np.einsum("nk,nk->n", w, Y[i]), np.einsum("nk,nk->n", w, X[i]))
        r = max(float(np.average((Ra + Rb) / 2, weights=l)), .02); N = max(1, round(2 * np.pi * r * s)) if p.mat == "bark" else 2 * np.pi * r * s; fine = np.clip(N / (2 * np.pi * r * s), 1, 2.6); uv = np.stack([(start[i] + along).reshape(-1, 3) * s * fine, turns(a.reshape(-1, 3)) / (2 * np.pi) * N], -1)  # the ridges lie across the picture, so its width goes along the limb
        if p.mat == "planks": uv = uv[..., ::-1] + [.03, 0]  # a planed pole: the boards stand in their picture. It is not a whole one, and where it closes there is a crack
        end = np.abs(np.einsum("nk,nk->n", n[take], d[i].reshape(-1, 3, 3)[:, 0])) > .82; uv[end] = flat_on(q[take], n[take], s)[end]; out[take] = uv
    p.wrap = out
def rot_all(ps, yaw, at=(0, 0, 0), s=1.0):
    M = rotm((0, yaw, 0))
    for p in ps: p.v = p.v * s @ M.T + np.array(at); p.uvb = getattr(p, "uvb", p.v)
    return ps
def gable(w, d, y, rise, mat, col, over=.5, th=.22, sag=.06, seed=0, axis="z"):
    """pitched roof with thickness; ridge along z"""
    r = RN(seed); n = max(4, int(d / 1.2)); m = 6; V, U = [], []; hw = w / 2 + over
    for s in (-1, 1):
        for i in range(n + 1):
            z = -d / 2 - over + (d + 2 * over) * i / n
            for j in range(m + 1): t = j / m; x = s * hw * (1 - t); yy = y - over * rise / (w / 2) + (rise + over * rise / (w / 2)) * t - sag * np.sin(np.pi * i / n) * t - .05 * np.sin(np.pi * t); q = r.normal() * .018; V.append([x, yy + q, z]); U.append([z, t * np.hypot(hw, rise)])
    V = np.array(V); k = (n + 1) * (m + 1); T = np.concatenate([quads(grid(n + 1, m + 1, False)), quads(grid(n + 1, m + 1, False)) + k]); N = normals(V, T); f = N[:, 1] < 0; T0 = T[:len(T) // 2]; T1 = T[len(T) // 2:]
    if N[:k, 1].sum() < 0: T0 = T0[:, ::-1]
    if N[k:, 1].sum() < 0: T1 = T1[:, ::-1]
    out = []
    for A, q, u in ((V[:k], T0, U[:k]), (V[k:], T1 - k, U[k:])): v, t = K.solid(A, q, th); p = sh(v, t, mat, col); p.uv = np.tile(np.array(u) * .42, (2, 1)); out.append(p)
    return out + [bx((0, y + rise + .04, 0), (.3, .22, d + 2 * over + .1), "planks", DWOOD, bev=.05, jit=.015)]
def gwall(w, y, rise, z, mat, col, th=.24): V = np.array([[-w / 2, y, z - th / 2], [w / 2, y, z - th / 2], [0, y + rise, z - th / 2], [-w / 2, y, z + th / 2], [w / 2, y, z + th / 2], [0, y + rise, z + th / 2]]); T = np.array([[0, 2, 1], [3, 4, 5], [0, 1, 4], [0, 4, 3], [1, 2, 5], [1, 5, 4], [2, 0, 3], [2, 3, 5]]); return fixn(sh(V, T, mat, col), [0, y + rise * .4, z])
def window(c, w, h, yaw=0, frame=DWOOD, lit="lit", cross=True, shut=None, box=False):
    o = [pb((0, 0, 0), (w, h, .08), "room" if lit == "lit" else lit, (1, .75, .4))]; o[0].win = o[0].v[:, :2].copy(); o += [pb((0, s * h / 2, .03), (w + .18, .1, .16), "planks", frame) for s in (1, -1)] + [pb((s * w / 2, 0, .03), (.1, h + .1, .16), "planks", frame) for s in (1, -1)]
    if cross: o += [pb((0, 0, .04), (.045, h, .07), "planks", frame), pb((0, 0, .04), (w, .045, .07), "planks", frame)]
    if shut: o += [pb((s * (w / 2 + .27), 0, .06), (.38, h + .06, .05), "planks", np.clip(np.array(shut) * (2.0 if s > 0 else 1.85), 0, 1), (0, s * 7, 0)) for s in (1, -1)] + [pb((s * (w / 2 + .27), q * h * .28, .1), (.32, .07, .04), "planks", np.array(shut) * 1.3, (0, s * 7, 0)) for s in (1, -1) for q in (1, -1)]
    if box:
        r = RN(int(abs(c[0] * 31 + c[1] * 7 + c[2] * 13))); hue = [(1, .28, .2), (1, .9, .45), (.95, .92, .95), (.75, .4, .95)][r.integers(4)]; o += [pb((0, -h / 2 - .14, .2), (w + .1, .2, .24), "planks", WOOD)]
        for i in range(17): g = i % 3 == 0; k = r.uniform(.05, .085); o.append(pb((r.uniform(-w * .5, w * .5), -h / 2 + r.uniform(-.03, .07 if g else .13), .2 + r.uniform(-.08, .12)), (k, .025, k * 1.2) if not g else (.035, .16, .06), box, hue if not g else (.3, .48, .16), (r.uniform(-50, 50), r.uniform(0, 180), r.uniform(-50, 50))))
    return rot_all(o, yaw, c)
def hallwin(c, w, h, yaw=0, col=STONE):
    """a tall church-like window: a pointed head, two mullions, and a hall behind it"""
    n = 7; a = np.linspace(0, np.pi / 2, n); g = [(-w / 2, -h / 2), (w / 2, -h / 2)] + [(w / 2 - w * (1 - np.cos(q)), h / 2 + np.sin(q) * w * .8) for q in a[:-1] if w * (1 - np.cos(q)) < w / 2] ; g += [(0, h / 2 + np.sin(np.arccos(.5)) * w * .8)] + [(-x, y) for x, y in g[2:][::-1]]
    V = np.array([(x, y, .04) for x, y in g]); T = np.array([[0, i, i + 1] for i in range(1, len(g) - 1)]); p = sh(V, T, "hall", (1, .82, .52)); p = p if normals(p.v, p.t)[:, 2].sum() > 0 else sh(V, T[:, ::-1], "hall", (1, .82, .52)); p.win = V[:, :2].copy()
    o = [p, bx((0, -h / 2 - .1, .08), (w + .5, .24, .4), "stone", col, bev=.03)] + [bx((s * (w / 2 + .1), 0, .06), (.22, h, .3), "stone", col, bev=.02) for s in (1, -1)] + [bx((s * w / 6, w * .12, .07), (.07, h + w * .3, .1), "stone", col, bev=.01) for s in (1, -1)] + [bx((0, y, .07), (w, .08, .1), "stone", col, bev=.01) for y in (-h * .12, h * .24)]
    for s in (1, -1):
        q = [np.array((s * x, y)) for x, y in g[2:2 + (len(g) - 1) // 2]]
        for i in range(len(q) - 1): m = (q[i] + q[i + 1]) / 2; e = q[i + 1] - q[i]; o.append(bx((m[0] + s * .08, m[1] + .06, .06), (np.hypot(*e) + .1, .22, .3), "stone", col, (0, 0, np.degrees(np.arctan2(e[1], e[0]))), bev=.02))
    return rot_all(o, yaw, c)
def door(c, w=1.05, h=2.1, yaw=0, col=(.5, .38, .28), arch=False):
    o = [bx(((i - 1.5) * w / 4, h / 2, 0), (w / 4 - .015, h, .1), "planks", np.array(col) * (.85 + .1 * (i % 3)), bev=.012) for i in range(4)] + [bx((0, h * q, .06), (w * .95, .09, .03), "iron", IRONC, bev=.008) for q in (.22, .78)] + [bx((s * (w / 2 + .08), h / 2 + .05, .02), (.17, h + .1, .24), "planks", DWOOD, jit=.01) for s in (1, -1)] + [bx((0, h + .1, .02), (w + .5, .2, .26), "planks", DWOOD, jit=.01), org(sph((w * .32, h * .48, .09), .04), (w * .32 - .06, h * .48 - .06, .03), (w * .32 + .06, h * .48 + .06, .15), .02, 40, "iron", IRONC)]
    return rot_all(o, yaw, c)
SHUT = [(.36, .5, .42), (.62, .3, .22), (.36, .42, .56), (.62, .52, .3), (.5, .34, .4)]
def house(w, d, h, roof, seed, floors=1, wallm="plaster", frame=True, lit=True, chim=True):
    r = RN(seed); o = [bx((0, .1, 0), (w + .3, .9, d + .3), "stone", STONE, bev=.06, jit=.02, seed=seed)]; wc = {"plaster": PLAS, "stone": STONE, "marble": WHITE, "planks": WOOD}[wallm]; y0 = .45; dx = r.choice([-1, 1]) * w * .18; H_ = h * floors; L = "lit" if lit else "dark"; sc_ = SHUT[seed % 5] if lit else None
    o.append(bx((0, y0 + h / 2, 0), (w, h, d), wallm, wc, bev=.03)); over = 0
    if floors > 1: over = .35; o.append(bx((0, y0 + h * (1 + floors) / 2 - .09, 0), (w + over * 2, h * (floors - 1) - .18, d + over * 2), wallm, wc, bev=.03)); o += [bx((x, y0 + h - .08, 0), (.16, .18, d + over * 2 + .3), "planks", DWOOD, jit=.01) for x in np.linspace(-w / 2, w / 2, 6)]
    if frame:
        for f in range(floors):
            e = over if f else 0; W, D, y = w / 2 + e, d / 2 + e, y0 + h * f
            for sx in (1, -1):
                for sz in (1, -1): o.append(bx((sx * W, y + h / 2, sz * D), (.26, h, .26), "planks", DWOOD, jit=.014, seed=seed + 1))
            for s in (1, -1):
                for yy in (y + .1, y + h - .08): o += [bx((0, yy, s * (D + .02)), (2 * W, .2, .12), "planks", DWOOD, jit=.01), bx((s * (W + .02), yy, 0), (.12, .2, 2 * D), "planks", DWOOD, jit=.01)]
                for x in np.linspace(-W, W, max(3, int(W * 1.1) + 2))[1:-1]:
                    gap = [(-w * .26, .92), (w * .26, .92)] if f else ([(-dx * 1.6, .95), (dx, .8)] if s > 0 else [])  # nothing runs across a window or a door
                    if any(abs(x - g) < e_ for g, e_ in gap): continue
                    o.append(bx((x, y + h / 2, s * (D + .015)), (.16, h, .1), "planks", DWOOD, jit=.012, seed=int(x * 10) + 40))
                L_ = np.hypot(h * .8, D * .55); a = np.degrees(np.arctan2(h * .8, D * .55)); o.append(bx((s * (W + .02), y + h / 2, D * .62), (.1, .15, L_), "planks", DWOOD, (a, 0, 0), jit=.01)); o.append(bx((s * (W + .02), y + h / 2, -D * .62), (.1, .15, L_), "planks", DWOOD, (-a, 0, 0), jit=.01))
    rise = (w / 2 + over) * (1.25 if roof == "thatch" else 1.05); W, D = w + over * 2, d + over * 2; o += gable(W, D, y0 + H_, rise, roof, THAT if roof == "thatch" else ROOF, .55, .34 if roof == "thatch" else .16, .1, seed)
    for s in (1, -1):
        o.append(gwall(W - .05, y0 + H_ - .02, rise - .06, s * (D / 2 - .12), wallm, wc))
        if frame: o += [bx((0, y0 + H_ + rise * .42, s * (D / 2 + .02)), (.16, rise * .84, .1), "planks", DWOOD), bx((0, y0 + H_ + rise * .36, s * (D / 2 + .025)), (W * .62, .15, .1), "planks", DWOOD)]
        if rise > 2: o += window((0, y0 + H_ + rise * .2, s * (D / 2 + .02)), .6, .6, 0 if s > 0 else 180, lit=L)
    o += door((dx, y0 - .02, d / 2 + .04)); o.append(bx((dx, .22, d / 2 + .55), (1.6, .42, .9), "stone", STONE, bev=.05, jit=.02))
    o += window((-dx * 1.6, y0 + h * .55, d / 2 + .03), .85, .85, 0, lit=L, shut=sc_, box=lit and wallm)
    for s in (1, -1):
        for z in ((-d * .25, d * .22) if d > 6 else (0,)): o += window((s * (w / 2 + .03), y0 + h * .55, z), .8, .85, 90 * s, lit=L, shut=sc_)
    if floors > 1:
        for fl in range(1, floors):
            for x in (-w * .26, w * .26): o += window((x, y0 + h * (fl + .5), D / 2 + .03), .8, .9, 0, lit=L, shut=sc_, box=lit and fl == 1 and wallm); o += window((x, y0 + h * (fl + .5), -D / 2 - .03), .8, .9, 180, lit=L)
            for s in (1, -1): o += window((s * (W / 2 + .03), y0 + h * (fl + .5), 0), .8, .9, 90 * s, lit=L, shut=sc_)
    if chim: x = w * .3; o += [bx((x, y0 + H_ + rise * .55, -d * .2), (.85, rise * 1.5, .85), "stone", STONE, bev=.05, jit=.03, seed=seed), bx((x, y0 + H_ + rise * 1.32, -d * .2), (1.05, .2, 1.05), "stone", STONE, bev=.04)] + [lat([(.13, 0), (.17, .04), (.14, .34), (.18, .4)], "stone", (.62, .36, .24), 6, (x + q * .24, y0 + H_ + rise * 1.32 + .08, -d * .2), True) for q in (1, -1)]
    return o
def townhouse(w, d, seed, floors=3, wallm="marble", frame=False, shop=False, turret=0, balcony=False):
    """what the people of Dawnhold live in: tall, narrow, proud of itself"""
    h = 2.9; o = house(w, d, h, "shingle", seed, floors, wallm, frame); y0 = .45; H_ = h * floors; W, D = w / 2 + .35, d / 2 + .35; wc = np.array(WHITE if wallm == "marble" else PLAS) * (.72, .69, .62); rise = W * 1.05
    if not frame:
        for f in range(1, floors): o += [bx((0, y0 + h * f + .04, s * (D + .03)), (W * 2 + .2, .22, .16), "stone", STONE, bev=.03) for s in (1, -1)] + [bx((s * (W + .03), y0 + h * f + .04, 0), (.16, .22, D * 2 + .2), "stone", STONE, bev=.03) for s in (1, -1)]
        for s in (1, -1):
            for i in range(int(h * (floors - 1) / .62)): k = i % 2; o.append(pb((s * (W - .17 + .03), y0 + h + .4 + i * .62, D - (.14 if k else .2) + .04), (.42 if k else .6, .5, .34), "stone", STONE))
    for s in (1, -1):  # a window in the roof, each side
        z = D * (.32 if s > 0 else -.3); x = W * .5; y = y0 + H_ + rise * .46; q = [bx((0, -.1, -.6), (1.25, 1.3, 1.7), wallm, wc, bev=.03)] + gable(1.25, 2.0, .52, .62, "shingle", ROOF, .16, .1, .02, seed) + [gwall(1.2, .5, .58, .2, wallm, wc, .1)] + window((0, .02, .27), .66, .74, 0); [setattr(p, "v", p.v + [0, 0, -.75]) for p in q[1:4]]; o += rot_all(q, 90 * s, (s * (x + .55), y, z))
    if shop:  # a shop front, an awning, and a sign with a picture on it, for those who cannot read
        dx = RN(seed).choice([-1, 1]) * w * .18; x = -dx * 1.6; o += [sheet((x - 1.15, 2.95, D - .2), (x + 1.15, 2.95, D - .2), (x - 1.2, 2.45, D + 1.05), (x + 1.2, 2.45, D + 1.05), 5, 8, .06, "cloth", ((.72, .18, .14), (.2, .36, .5), (.62, .5, .2))[seed % 3]), bx((x, 1.0, D + .1), (1.9, .12, .7), "planks", WOOD, bev=.02)] + [bx((x + s * .8, .72, D + .3), (.1, .6, .1), "planks", DWOOD) for s in (1, -1)] + [org(ell((x + q * .26, 1.16, D + .12 + (i % 2) * .2), (.12, .1, .12)), (x + q * .26 - .16, 1.0, D - .1), (x + q * .26 + .16, 1.34, D + .55), .05, 30, "planks", ((.78, .55, .28), (.8, .3, .2), (.5, .6, .25))[i % 3]) for i, q in enumerate((-3, -2, -1, 0, 1, 2, 3))]
        o += [bx((dx + .95, 3.05, D + .45), (.07, .07, 1.0), "iron", IRONC, bev=.01), bx((dx + .95, 2.6, D + .62), (.06, .62, .74), "planks", (.46, .32, .2), bev=.02), bx((dx + .95, 2.6, D + .62), (.09, .36, .36), "gold", GOLD, (45, 0, 0), bev=.02)]
    if balcony: y = y0 + h * 2 + .02; o += [bx((0, y, D + .55), (3.2, .14, 1.1), "planks", WOOD, bev=.02), bx((0, y + .95, D + 1.04), (3.2, .09, .09), "planks", DWOOD)] + [pb((-1.55 + i * .345, y + .5, D + 1.04), (.06, .86, .06), "planks", DWOOD) for i in range(10)] + [bx((s * 1.5, y - .42, D + .5), (.14, .14, 1.15), "planks", DWOOD, (38, 0, 0)) for s in (1, -1)]
    if turret:
        c = (turret * W, 0, D); top = y0 + H_ + .5; o += [lat([(.2, h * .85), (1.0, h * 1.12), (1.22, h * 1.2), (1.22, top), (1.36, top + .1), (1.36, top + .34)], wallm, wc, 12, c, True), lat([(1.62, top + .3), (.9, top + 2.0), (.3, top + 3.9), (.001, top + 4.7)], "shingle", ROOF, 12, c, True), sunburst((c[0], top + 5.1, c[2]), .5)]
        for fl in range(1, floors): o += window((c[0] + turret * .87, y0 + h * (fl + .55), c[2] + .87), .5, 1.0, 45 * turret)
    return o

@prop((0, 0, 3.1, 3.9, 0), h=7)
def house_a(): return house(6, 7.6, 2.7, "thatch", 1)
@prop((0, 0, 3.4, 4.4, 0), h=9)
def house_b(): return house(6.6, 8.6, 2.7, "shingle", 2, 2)
@prop((0, 0, 2.7, 3.2, 0), h=6)
def house_c(): return house(5.2, 6.2, 2.6, "shingle", 3, 1, "stone", False)
@prop((0, 0, 3.4, 4.6, 0), h=9)
def cityhouse_a(): return townhouse(6.4, 8.8, 4, 3, "plaster", True, True)
@prop((0, 0, 3.9, 3.9, 0), h=12)
def cityhouse_b(): return townhouse(7.2, 7.3, 5, 3, "marble", False, False, 1, True)
@prop((0, 0, 8.6, 4.4, 0), h=13)
def town_row():
    """three houses that have been leaning on each other for two hundred years"""
    def of(ps, w, sides, x, z):  # whatever is on a wall that touches the next house is left out
        q = [p for p in ps if not any(np.ptp(p.v[:, 0]) < .7 and (p.v[:, 0] * s).min() > w / 2 - .06 for s in sides)]; return rot_all(q, 0, (x, 0, z))
    return of(townhouse(5.2, 8.0, 7, 3, "plaster", True, True), 5.2, (1,), -5.7, 0) + of(townhouse(5.0, 7.6, 12, 4, "marble", False, False, 0, True), 5.0, (1, -1), .05, .2) + of(townhouse(5.2, 8.0, 9, 3, "plaster", True, True), 5.2, (-1,), 5.8, -.1)
@prop((0, 0, 4.6, 6.9, 0), h=10)
def barn():
    o = [bx((0, .1, 0), (9.2, .7, 13.6), "stone", STONE, bev=.06), bx((0, 2.4, 0), (9, 4.2, 13.4), "planks", (1.0, .66, .55), bev=.03)] + gable(9, 13.4, 4.5, 4.2, "shingle", ROOF, .7, .18, .16, 6)
    for s in (1, -1): o.append(gwall(8.95, 4.48, 4.1, s * 6.58, "planks", (1.0, .66, .55)))
    for s in (1, -1):
        for x in (-4.5, 4.5): o.append(bx((x, 2.4, s * 6.7), (.3, 4.3, .3), "planks", DWOOD))
    o += [bx((0, 1.85, 6.75), (3.6, 3.5, .12), "planks", (.78, .5, .42)), bx((0, 1.85, 6.84), (.2, 3.5, .08), "planks", WOOD), bx((0, 1.85, 6.86), (4.8, .2, .08), "planks", WOOD, (0, 0, 44)), bx((0, 1.85, 6.86), (4.8, .2, .08), "planks", WOOD, (0, 0, -44)), bx((0, 3.7, 6.85), (4.0, .25, .14), "planks", DWOOD)] + window((0, 6.2, 6.72), 1.1, 1.1, 0, lit="dark"); return o
@prop(circles=((0, 0, 3.4),), h=14)
def windmill(): return [lat([(3.6, -.4), (3.5, .6), (3.1, 3), (2.55, 9), (2.45, 9.6)], "plaster", PLAS, 14, flat=True), lat([(3.75, -.5), (3.7, 1.0), (3.5, 1.1)], "stone", STONE, 14, flat=True), lat([(2.95, 9.4), (2.4, 10.6), (1.1, 12.0), (.001, 12.6)], "shingle", ROOF, 14, flat=True), bx((0, 10.4, 1.9), (.55, .55, 2.8), "planks", DWOOD)] + door((0, .2, 3.42)) + window((0, 5, 2.93), .8, 1, 0) + window((3.1, 3.4, 0), .8, 1, 90) + [lat([(2.72, 9.2), (2.85, 9.35), (2.72, 9.5)], "planks", DWOOD, 14)]
@prop(h=1)
def windmill_sails():
    o = [org(ell((0, 0, .1), (.5, .5, .4)), (-.7, -.7, -.5), (.7, .7, .7), .12, 200, "planks", DWOOD)]
    for k in range(4):
        q = [bx((0, 3.4, 0), (.2, 6.8, .2), "planks", WOOD)] + [bx((.62, y, .02), (1.3, .07, .07), "planks", WOOD, bev=.01) for y in np.arange(1.4, 6.8, .62)] + [bx((1.25, 4.0, .02), (.08, 5.3, .08), "planks", WOOD, bev=.01), bx((.66, 4.0, -.03), (1.1, 5.1, .015), "cloth", (.86, .8, .66), bev=.001, jit=.03, seed=k)]
        M = rotm((0, 0, 90 * k))
        for p in q: p.v = p.v @ M.T; o.append(p)
    return o
def crenel(x0, x1, y, z, th, mat, col, n): return [bx((x0 + (x1 - x0) * (i + .5) / n, y + .5, z), ((x1 - x0) / n * .56, 1.0, th), mat, col, bev=.05, jit=.015, seed=i) for i in range(n)]
def hang_(at, w, h, fork=.0, wave=.05, red=(.62, .15, .11), sun=.65, both=True):
    """wool, with a gold border, a sun, and enough wind in it to show that it is cloth. at: the middle of the bar that it hangs from"""
    at = np.array(at, float); H = w / 2; e = .10 / H if w < 1.4 else .15 / H; U_ = [-1, -1 + e, -1 + e + .02, -.58, -.28, 0, .28, .58, 1 - e - .02, 1 - e, 1]; t0 = .10 / h; T_ = [0, t0, t0 + .006] + list(np.linspace(.08, .90, max(13, int(h * 2.8)))) + [1 - t0 * 1.9, 1 - t0 * 1.9 + .006, 1]; T_ = sorted(set(np.round([t for t in T_ if t <= 1 - t0 * 1.9 + .006 or t == 1], 5))); n, m = len(T_), len(U_); V, C = [], []
    z = lambda u, t: (wave * np.sin(t * 2 * h + u * 1.9) + wave * .5 * np.sin(t * 4.1 * h + u * 3.3)) * t ** .8 + wave * 1.6 * t
    for t in T_:
        for u in U_:
            low = h * (1 - fork * (1 - min(1, abs(u) * 1.12)) ** .8); V.append([u * H * (1 - .05 * np.sin(t * 3.14)), -t * low, z(u, t)]); C.append((.76, .56, .2) if abs(u) > 1 - e - .01 or t < t0 + .003 or t > 1 - t0 * 1.9 + .003 else np.array(red) * (1 - .24 * max(0, np.sin(t * 2 * h + u * 1.9 + .8)) * t))
    v, t_ = solid(np.array(V), quads(grid(n, m, False)), .014); f = sh(v + at, t_, "banner", (1, 1, 1), False); f.c = np.concatenate([np.array(C)] * (len(v) // len(C))); o = [f]
    if sun:
        c = .40; y = -c * h * (1 - fork * .55 * 0); b = z(0, c)
        for s_ in ((1, -1) if both else (1,)): q = sunburst((0, 0, 0), w * sun); q.v[:, 2] *= .22; q.v[:, 2] += s_ * .02; q.v = q.v + at + [0, y, b + s_ * .02]; o.append(q)
    o.append(org(cap((at[0] - H * 1.2, at[1] + .04, at[2]), (at[0] + H * 1.2, at[1] + .04, at[2]), .03 + w * .006), at - [H * 1.2 + .1, .06, .1], at + [H * 1.2 + .1, .14, .1], .035, 64, "planks", DWOOD))
    return o + [org(sph((at[0] + s * H * 1.25, at[1] + .04, at[2]), .045 + w * .01), (at[0] + s * H * 1.25 - .13, at[1] - .09, at[2] - .13), (at[0] + s * H * 1.25 + .13, at[1] + .17, at[2] + .13), .036, 40, "gold", GOLD) for s in (1, -1)] + [bx((at[0] + s * H * .97, at[1] - h - .05, at[2] + z(s, 1)), (.035, .13, .035), "gold", GOLD, bev=.01) for s in (1, -1)]
@prop((0, 0, 4.2, 4.2, 0), h=18)
def keep_tower():
    o = [bx((0, 6.6, 0), (8, 14.4, 8), "stone", STONE, bev=.14, jit=.04, taper=.9), bx((0, .2, 0), (8.8, 2.2, 8.8), "stone", STONE, bev=.3, taper=.94), bx((0, 13.9, 0), (8.6, 1.2, 8.6), "stone", STONE, bev=.12)]
    for k in range(4): o += rot_all(crenel(-4.3, 4.3, 14.4, 4.0, .55, "stone", STONE, 5), 90 * k)
    for k in range(4):
        for y in (4.8, 9.4): o += rot_all([bx((0, y, 3.95 - y * .025), (.45, 1.7, .3), "lit", (1, .7, .35), bev=.02), bx((0, y - .95, 4.0 - y * .025), (.9, .2, .35), "stone", STONE), bx((0, y + .95, 4.0 - y * .025), (.9, .25, .35), "stone", STONE)], 90 * k)
    o += door((0, .1, 4.35), 1.8, 2.9) + hang_((0, 11.8, 4.06), 1.8, 4.5, .16, .03, both=False) + [bx((s * 3.3, 14.0 + .9, 3.3), (.18, 3.4, .18), "planks", DWOOD) for s in (1,)]; return o
@prop((0, 0, 1.9, 1.9, 0), h=10)
def watchtower():
    o = [bx((sx * 1.6, 3.6, sz * 1.6), (.3, 7.6, .3), "planks", WOOD, (sz * -2.2, 0, sx * 2.2), jit=.02, seed=sx + 2 * sz + 5) for sx in (1, -1) for sz in (1, -1)] + [bx((0, 6.6, 0), (4.4, .22, 4.4), "planks", WOOD), bx((0, 9.5, 0), (.1, .1, .1), "planks", WOOD)]
    for k in range(4): o += rot_all([bx((0, 7.6, 2.1), (4.3, .16, .12), "planks", WOOD), bx((0, 7.1, 2.1), (4.2, .75, .07), "planks", WOOD), bx((2.05, 8.2, 2.05), (.18, 3.1, .18), "planks", DWOOD), bx((0, 2.0, 1.72), (4.6, .15, .12), "planks", WOOD, (0, 0, 32)), bx((0, 4.6, 1.65), (4.3, .15, .12), "planks", WOOD, (0, 0, -32))], 90 * k)
    v = np.array([[-2.8, 9.6, -2.8], [2.8, 9.6, -2.8], [2.8, 9.6, 2.8], [-2.8, 9.6, 2.8], [0, 11.4, 0]]); o.append(fixn(sh(v[[0, 1, 4, 1, 2, 4, 2, 3, 4, 3, 0, 4, 0, 2, 1, 0, 3, 2]], np.arange(18).reshape(-1, 3), "shingle", ROOF), [0, 9.7, 0])); o += [bx((0, y, 1.95 + .1), (.6, .07, .09), "planks", WOOD) for y in np.arange(.5, 6.6, .42)] + [bx((s * .32, 3.4, 2.02), (.09, 6.8, .09), "planks", WOOD) for s in (1, -1)]; return o
@prop((0, 1, 4.6, 8.2, 0), h=18)
def chapel():
    o = [bx((0, .1, 0), (9, 1.0, 15), "stone", STONE, bev=.1), bx((0, 3.3, 0), (8.2, 5.6, 14), "stone", STONE, bev=.06)] + gable(8.2, 14, 6.1, 5.2, "shingle", ROOF, .5, .18, .08, 9)
    for s in (1, -1): o.append(gwall(8.1, 6.05, 5.1, s * 6.88, "stone", STONE))
    for s in (1, -1):
        for z in (-5, -1.7, 1.6, 4.9): o += [bx((s * 4.4, 2.6, z), (.8, 4.8, .8), "stone", STONE, bev=.08, taper=.8), bx((s * 4.14, 3.6, z + 1.65), (.1, 2.7, .85), "glass", (1, .8, .45), bev=.02)] if z < 4 else [bx((s * 4.4, 2.6, z), (.8, 4.8, .8), "stone", STONE, bev=.08, taper=.8)]
    o += [bx((0, 6.8, 8.0), (4.2, 13.4, 4.2), "stone", STONE, bev=.1, taper=.93), bx((0, 13.4, 8.0), (4.4, .5, 4.4), "stone", STONE)]; v = np.array([[-2.3, 13.6, 5.7], [2.3, 13.6, 5.7], [2.3, 13.6, 10.3], [-2.3, 13.6, 10.3], [0, 21, 8]]); o.append(fixn(sh(v[[0, 1, 4, 1, 2, 4, 2, 3, 4, 3, 0, 4]], np.arange(12).reshape(-1, 3), "shingle", ROOF), [0, 14, 8]))
    for k, (x, z, y) in enumerate(((0, 10.0, 0), (2.0, 8, 90), (-2.0, 8, -90))): o += rot_all([bx((0, 0, 0), (1.1, 2.0, .15), "dark", (.02, .02, .02), bev=.02), bx((0, -1.1, .05), (1.5, .2, .3), "stone", STONE)], y, (x, 11.4, z))
    o += door((0, .35, 10.12), 1.7, 2.9) + [bx((0, 5.6, 10.08), (1.3, 1.9, .1), "glass", (1, .8, .45), bev=.02), sunburst((0, 22.0, 8), 1.0), bx((0, .3, 11), (2.6, .5, 1.6), "stone", STONE, bev=.06)]; return o
def sunburst(c, s, mat="gold", col=GOLD):
    n = 32; a = np.arange(n) / n * 6.283; r = np.where(np.arange(n) % 4 == 0, .62, np.where(np.arange(n) % 2 == 0, .44, .27)); V = [[0, 0, .1], [0, 0, -.1]] + [[np.sin(x) * q, np.cos(x) * q, 0] for x, q in zip(a, r)]; T = [[0, 2 + (i + 1) % n, 2 + i] for i in range(n)] + [[1, 2 + i, 2 + (i + 1) % n] for i in range(n)]; return sh(np.array(V) * s + c, np.array(T), mat, col)
@prop((0, 0, 5.2, 3.6, 0), h=8)
def lodge():
    o = [bx((0, .1, 0), (10.6, .8, 7.4), "stone", STONE, bev=.1, jit=.03)]
    for i in range(9):
        y = .65 + i * .34; r = .185
        for s in (1, -1): o += [org(noise(cap((-5.35, y, s * 3.3), (5.35, y, s * 3.3), r), .008, 5, i), (-5.7, y - .25, s * 3.3 - .25), (5.7, y + .25, s * 3.3 + .25), .13, 110, "bark", (.95, .8, .65)), org(noise(cap((s * 5.0, y + .17, -3.6), (s * 5.0, y + .17, 3.6), r), .008, 5, i + 20), (s * 5 - .25, y - .1, -3.9), (s * 5 + .25, y + .45, 3.9), .13, 90, "bark", (.95, .8, .65))]
    o += [rot_all([p], 90)[0] for p in gable(7.0, 10.4, 3.6, 3.4, "shingle", (.7, .72, .6), .8, .2, .12, 7)]
    for s in (1, -1): p = gwall(6.7, 3.6, 3.2, s * 4.9, "planks", WOOD); rot_all([p], 90); o.append(p)
    o += door((0, .45, 3.52), 1.5, 2.3) + window((-2.8, 1.9, 3.5), 1, .9) + window((2.8, 1.9, 3.5), 1, .9); o.append(bx((3, 4.4, -2), (1.1, 6.4, 1.1), "stone", STONE, bev=.08, jit=.04)); q = [np.array([0, 3.4, 3.6])]
    for s in (1, -1): A = [np.array([s * .1, 3.45, 3.75]), np.array([s * .5, 3.8, 3.9]), np.array([s * .75, 4.4, 3.8])]; o.append(org(uni(path(A, [.07, .055, .015]), cap(A[1], A[1] + [s * .1, .5, .2], .045, .01), k=.05), np.min(A, 0) - .4, np.max(A, 0) + .6, .05, 160, "bone", (.7, .6, .46)))
    return o
@prop((0, 0, 1.5, 1.9, 0), h=3)
def tent():
    """canvas in four widths, sewn: it hangs a little between the poles, is pegged down along the sides, tied back on one side of the way in, and somebody sleeps in it"""
    r = RN(61); CAN = np.array((.72, .66, .5)); L = 2.02; Z_ = np.unique(np.round(np.concatenate([np.linspace(-L, L, 21)] + [[k * 1.01 - .045, k * 1.01 - .032, k * 1.01 + .032, k * 1.01 + .045] for k in (-1, 0, 1)]), 4)); Z_ = Z_[[not any(.05 < abs(z - k * 1.01) < .09 or abs(z - k * 1.01) < .03 for k in (-1, 0, 1)) for z in Z_]]; n, m = len(Z_), 19; o = []
    def dye(V, seam=True, x0=0):
        c = np.tile(CAN, (len(V), 1)); y = V[:, 1:2]; c = c * (1 - .42 * np.clip((.42 - y) / .42, 0, 1) ** 1.5 * np.array((.8, 1.0, 1.25)))  # the wet comes up from the ground
        if seam: c = c * (1 - .34 * (np.abs(V[:, 2:3] - np.round(V[:, 2:3] / 1.01) * 1.01) < .036) * (np.abs(V[:, 2:3]) < 1.5))
        blot = np.sin(V[:, :1] * 2.1 + V[:, 2:3] * 1.3 + x0) * np.sin(V[:, 2:3] * 2.9 - V[:, 1:2] * 1.7 + x0); return c * (1 - .13 * np.clip(blot, 0, 1))
    V = []
    for i in range(n):
        z = Z_[i]; hang = np.sin(np.pi * (z + L) / (2 * L)); peg = np.abs(np.sin(np.pi * (z + L) / (2 * L) * 4))
        for j in range(m):
            t = j / (m - 1) * 2 - 1; a = abs(t); x = 1.72 * a; y = 2.42 * (1 - a) ** .93 - .10 * hang * (1 - a) - .17 * np.sin(a * np.pi) * (.55 + .45 * hang) + .018 * np.sin(z * 7 + a * 5) * a
            if j in (0, m - 1): y = .015 + .085 * peg; x += .07 * (1 - peg)
            V.append([np.sign(t) * x, y, z])
    p = sh(np.array(V), quads(grid(n, m, False)), "cloth", (1, 1, 1), False); p = fixn(p, [0, 0, 0]); v, t = solid(p.v, p.t, .022); q = sh(v, t, "cloth", (1, 1, 1), False); q.c = dye(v); o.append(q)
    def flap(P, belly, k, holes=None):  # rows of points from the top down
        P = np.array(P, float); a, b = P.shape[:2]; q = P.reshape(-1, 3); f = sh(q, quads(grid(a, b, False)), "cloth", (1, 1, 1), False); f.c = dye(q, False, k) * .94; return two(f)
    def tri(z, x0, x1, out, k, a=11, b=9): return flap([[[(x0 + (x1 - x0) * u) * 1.66 * (i / (a - 1)), 2.36 - 2.33 * i / (a - 1) - .02 * np.sin(u * 9), z + out * np.sin(np.pi * u) * np.sin(np.pi * min(1, i / (a - 1) * .9 + .05)) + .03 * np.sin(u * 14) * i / (a - 1)] for u in np.linspace(0, 1, b)] for i in range(a)], 0, k)
    o.append(tri(-L + .03, -1, 1, -.10, 1, 11, 13)); o.append(tri(L - .03, -1, -.12, .07, 2))  # the back, and the half that is closed
    tie = lambda i, u: (lambda t: [1.62 * t - u * (.20 + .34 * abs(t - .55) ** 1.1) * min(1, t * 3), 2.36 - 2.33 * t, L - .03 + .10 * np.sin(u * 3.14) * (1 - .5 * t) + .05 * np.sin(u * 16) * t])(i / 12)
    o.append(flap([[tie(i, u) for u in np.linspace(0, 1, 7)] for i in range(13)], 0, 3)); o.append(bx((1.62 * .55 - .10, 2.36 - 2.33 * .55, L + .03), (.30, .05, .16), "leather", (.42, .3, .18), (0, 0, -34), bev=.015))
    for z in (-2.07, 2.07): o += [org(noise(cap((s * -.14, 2.64, z + s * .03), (s * 1.70, -.06, z + s * .03), .047, .055), .006, 6, int(z) + s + 5), (min(s * -.14, s * 1.7) - .1, -.15, z - .15), (max(s * -.14, s * 1.7) + .1, 2.8, z + .15), .05, 84, "planks", WOOD) for s in (1, -1)] + [bx((0, 2.44, z), (.17, .13, .15), "leather", (.45, .34, .2), (0, 0, 8), bev=.03)]
    o.append(org(cap((0, 2.46, -2.42), (0, 2.46, 2.42), .045), (-.1, 2.36, -2.55), (.1, 2.56, 2.55), .045, 60, "planks", WOOD))
    for s in (1, -1): o += [beam_((0, 2.46, s * 2.3), (s * .25, .06, s * 3.15), .018, "leather", (.6, .5, .34), bev=0), bx((s * .25, .1, s * 3.16), (.05, .34, .05), "planks", DWOOD, (s * 24, 0, 0), bev=.01)]
    for s in (1, -1): o += [bx((s * 1.84, .08, -L + L * .5 * k), (.045, .26, .045), "planks", DWOOD, (0, 0, s * -26), bev=.008) for k in range(5)]
    bed = lambda x, z: .17 + .035 * np.cos((x - .42) * 3.0) + .015 * np.sin(z * 9 + x * 4)
    G = [[x, bed(x, z) if 0 < i < 8 and 0 < j < 12 else .02, z] for i, x in enumerate(np.linspace(-.02, .92, 9)) for j, z in enumerate(np.linspace(-1.55, .75, 13))]; q = np.array(G); f = fixn(sh(q, quads(grid(9, 13, False)), "cloth", (.46, .17, .13), False), [.45, -1, -.4]); f.c = np.where((np.abs(q[:, 2:3] - .28) < .17), np.array([[.66, .55, .36]]), np.array([[.46, .17, .13]])); o.append(f)
    o += [org(ell((.45, .2, -1.36), (.33, .10, .17)), (.05, .05, -1.6), (.85, .35, -1.1), .06, 70, "cloth", (.74, .68, .55)), org(noise(ell((-.78, .2, -1.2), (.26, .24, .20)), .02, 8), (-1.15, -.05, -1.5), (-.4, .52, -.9), .07, 90, "leather", (.36, .24, .14)), bx((-.78, .33, -1.02), (.3, .16, .05), "leather", (.28, .18, .11), (10, 0, 0), bev=.02)]
    return o + [beam_((0, 2.40, 1.15), (0, 2.02, 1.15), .012, "iron", IRONC, bev=0), bx((0, 1.90, 1.15), (.13, .17, .13), "lit", (1, .68, .3), bev=.01), bx((0, 2.0, 1.15), (.18, .035, .18), "iron", IRONC, bev=.005), bx((0, 1.80, 1.15), (.17, .03, .17), "iron", IRONC, bev=.005)]
@prop((0, 0, 10, 1.3, 0), h=10)
def city_wall(): return [bx((x, 8.36, 1.3), (2.4, .12, .14), "planks", DWOOD) for x in (-5, 5)] + [bx((x, 6.0, 1.22), (.16, 1.3, .1), "dark", (.1, .1, .1), bev=.01) for x in (-9, 0, 9)] + [bx((0, 4.0, 0), (20.2, 10, 2.4), "marble", WHITE, bev=.08), bx((0, .2, 0), (20.2, 2.6, 3.0), "marble", WHITE, bev=.25), bx((0, 9.0, 0), (20.2, .5, 3.0), "marble", WHITE, bev=.08)] + crenel(-10, 10, 9.2, 1.25, .5, "marble", WHITE, 9) + [q for x in (-5, 5) for q in hang_((x, 8.3, 1.36), 2.0, 4.9, .14, .03, both=False)]
@prop(circles=((0, 0, 3.6),), h=16)
def city_tower(): return [lat([(4.2, -1), (3.9, 1.6), (3.4, 2.2), (3.2, 12.4), (3.9, 13.2), (3.9, 14.4), (3.4, 14.4), (3.4, 13.6)], "marble", WHITE, 18, flat=True), lat([(4.1, 14.6), (2.5, 18.2), (.9, 22.4), (.001, 24.6)], "shingle", (.62, .72, .95), 18, flat=True), sunburst((0, 25.3, 0), 1.3)] + [bx((np.sin(a) * 3.65, 15.1, np.cos(a) * 3.65), (.9, 1.0, .5), "marble", WHITE, (0, np.degrees(a), 0), bev=.05) for a in np.arange(9) * .698] + [bx((np.sin(a) * 3.3, 8, np.cos(a) * 3.3), (.5, 1.8, .3), "lit", (1, .7, .35), (0, np.degrees(a), 0)) for a in np.arange(5) * 1.2566]
@prop((-6.6, 0, 3.4, 2.6, 0), (6.6, 0, 3.4, 2.6, 0), h=16)
def city_gate():
    o = []
    for s in (1, -1): o += [bx((s * 6.4, 7, 0), (6.4, 16, 5.2), "marble", WHITE, bev=.12, taper=.95), bx((s * 6.4, 15.2, 0), (7, .8, 5.8), "marble", WHITE, bev=.1), *hang_((s * 6.4, 12.3, 2.72), 2.6, 7.5, .12, .035, sun=.62, both=False)] + rot_all(crenel(-3.4, 3.4, 15.6, 2.6, .5, "marble", WHITE, 4), 0, (s * 6.4, 0, 0)) + [bx((s * 6.4, .3, 0), (7, 2.8, 5.8), "marble", WHITE, bev=.25)]
    n = 13; a = np.linspace(0, np.pi, n)
    for i in range(n - 1): m = (a[i] + a[i + 1]) / 2; o.append(bx((np.cos(m) * 3.75, 6.4 + np.sin(m) * 3.75, 0), (1.3, 1.02, 4.6), "marble", WHITE, (0, 0, np.degrees(m)), bev=.06))
    return o + [bx((0, 12.6, 0), (7.4, 4.2, 4.4), "marble", WHITE, bev=.1), sunburst((0, 12.6, 2.35), 2.6)] + crenel(-3.3, 3.3, 14.7, 2.0, .5, "marble", WHITE, 4)
@prop((0, 0, 3.2, .4, 0), h=9)
def gate_door(): return [bx(((i - 3.5) * .8, 4.2 + (np.sqrt(max(0, 1 - ((i - 3.5) / 4.1) ** 2)) - 1) * 1.6, 0), (.78, 8.6 + (np.sqrt(max(0, 1 - ((i - 3.5) / 4.1) ** 2)) - 1) * 3.2 + 2.4, .4), "planks", (.6, .46, .34), jit=.012, seed=i) for i in range(8)] + [bx((0, y, .23), (6.3, .35, .09), "gold", GOLD) for y in (1.4, 4.2, 7)] + [bx((0, 4.3, .25), (.18, 8.6, .1), "gold", GOLD)] + [sunburst((s * 1.6, 5.6, .32), 1.3) for s in (1, -1)]
@prop((0, -6, 13, 26, 0), (-11.5, 23, 4.4, 4.4, 0), (11.5, 23, 4.4, 4.4, 0), h=60)
def cathedral():
    M, W = "marble", WHITE; o = [bx((0, .4, -4), (32, 2.4, 60), M, W, bev=.3), bx((0, 10, -6), (16, 20, 50), M, W, bev=.1)] + [bx((s * 11, 6, -6), (7, 12, 48), M, W, bev=.1) for s in (1, -1)]; o += gable(16, 50, 20, 11, "shingle", (.62, .72, .95), .5, .3, .05, 3)
    for p in o[-3:]: p.v = p.v + [0, 0, -6]
    for s in (1, -1): p = gwall(15.9, 19.9, 10.8, 18.9 if s > 0 else -30.9, M, W, .4); o.append(p)
    for s in (1, -1):
        v = np.array([[s * 7.6, 15.5, -30], [s * 7.6, 15.5, 18], [s * 15, 11.8, 18], [s * 15, 11.8, -30]]); o.append(fixn(sh(v, np.array([[0, 1, 2], [0, 2, 3]]), "shingle", (.62, .72, .95)), [0, 0, -6]))
        for z in np.arange(-28, 18, 7.4): o += [bx((s * 15.4, 6.2, z), (2, 13, 1.5), M, W, bev=.12, taper=.82), bx((s * 15.4, 13.6, z), (1.0, 2.6, .9), M, W, bev=.1, taper=.15), bx((s * 11.6, 15.6, z), (8.4, .9, .8), M, W, (0, 0, -s * 32), bev=.1), *pane_((s * 14.62, 5.4, z + 3.7), 2.9, 5.0, 90 * s), *rib_([(s * 14.6, 7.9 + y, z + 3.7 + x_) for x_, y in parch(3.2, 2.5, 6)], .3, M, W), bx((s * 14.7, 2.8, z + 3.7), (.5, .3, 3.5), M, W, bev=.04), *[bx((s * 14.7, 6.0, z + 3.7 + q), (.14, 6.4, .1), M, W, bev=.01) for q in (-.5, .5)], *pane_((s * 8.12, 16.6, z + 3.7), 2.4, 2.8, 90 * s), *rib_([(s * 8.1, 18.0 + y, z + 3.7 + x_) for x_, y in parch(2.6, 2.1, 5)], .22, M, W)]
    for s in (1, -1):
        x = s * 11.5; o += [bx((x, 15, 23), (8.4, 31, 8.4), M, W, bev=.18, taper=.92), bx((x, 30.8, 23), (8.6, .9, 8.6), M, W, bev=.12), lat([(4.0, 31.2), (3.7, 32), (3.4, 36.5), (3.7, 37.2)], M, W, 8, (x, 0, 23), True), lat([(3.9, 37.2), (2.2, 45), (.9, 53), (.001, 58)], "shingle", (.62, .72, .95), 8, (x, 0, 23), True), sunburst((x, 59, 23), 2.2)]
        for sx in (1, -1):
            for sz in (1, -1): o.append(lat([(.65, 31), (.6, 33), (.001, 36.5)], M, W, 6, (x + sx * 3.7, 0, 23 + sz * 3.7), True))
        for k in range(4): o += rot_all(pane_((0, 23.6, 4.03), 1.9, 4.4, 0) + rib_([(x_, 25.8 + y, 4.05) for x_, y in parch(2.1, 1.6, 5)], .2, M, W) + pane_((0, 12.6, 4.22), 1.6, 3.8, 0) + rib_([(x_, 14.5 + y, 4.24) for x_, y in parch(1.8, 1.4, 5)], .2, M, W), 90 * k, (x, 0, 23))
    n = 40; a = np.arange(n) / n * 6.283; V = np.array([[0, 16.5, 19.35]] + [[np.sin(q) * 4.0, 16.5 + np.cos(q) * 4.0, 19.3] for q in a]); o.append(fixn(sh(V, np.array([[0, 1 + i, 1 + (i + 1) % n] for i in range(n)]), "stained", (1, 1, 1)), [0, 16, 10])); o[-1].win = V[:, :2] - [0, 16.0]; o.append(org(lambda p: np.hypot(np.hypot(p[..., 0], p[..., 1] - 16.5) - 4.1, p[..., 2] - 19.4) - .35, (-5, 11.6, 18.8), (5, 21.4, 20), .3, 700, M, W)); o.append(sunburst((0, 16.5, 19.6), 2.2)); o += [bx((np.cos(q) * 2.6, 16.5 + np.sin(q) * 2.6, 19.42), (2.9, .14, .2), M, W, (0, 0, np.degrees(q)), bev=.02) for q in np.arange(12) * np.pi / 6]; n = 11; a = np.linspace(0, np.pi, n)
    for i in range(n - 1):
        m = (a[i] + a[i + 1]) / 2
        for q, (rr, z) in enumerate(((2.6, 19.2), (3.3, 19.7), (4.0, 20.2))): o.append(bx((np.cos(m) * rr, 5.6 + np.sin(m) * rr, z), (.8, rr * .36, 1.0), M, W, (0, 0, np.degrees(m)), bev=.06))
    for s in (1, -1): o += [bx((s * (2.6 + q * .7), 3.4, 19.2 + q * .5), (.75, 5.2, 1.0), M, W, bev=.08) for q in range(3)]
    o += [bx(((i - 2.5) * .86, 4.9, 19.0), (.84, 7.4, .5), "planks", (.5, .36, .27), bev=.04, jit=.01, seed=i) for i in range(6)] + [bx((0, y, 19.28), (5.2, .26, .08), "gold", GOLD) for y in (2.6, 4.6, 6.6)] + [bx((0, 4.9, 19.3), (.16, 7.4, .1), "gold", GOLD)] + [bx((0, .1 + k * .28, 25.5 - k * .8), (18 - k, .3, 6), M, W, bev=.04) for k in range(5)]; o += [lat([(7.5, 27.0), (7.2, 30), (7.0, 34), (7.4, 34.6)], M, W, 16, (0, 0, -18), True), lat([(7.3, 34.6), (6.9, 38), (5.4, 41.4), (3, 43.6), (1.2, 44.4), (1.1, 46.5), (.001, 47)], "gold", GOLD, 24, (0, 0, -18)), sunburst((0, 49.4, -18), 4.2)] + [bx((np.sin(q) * 7.15, 31, -18 + np.cos(q) * 7.15), (1.2, 3.8, .3), "glass", (1, .8, .42), (0, np.degrees(q), 0)) for q in np.arange(12) * .5236]
    return o
CST = (.75, .8, .88)
def spire_(c, r, y0, y1, n=8, roof=(.55, .66, .9)):
    """a slim round tower with lit slits winding up it, and a steep hat"""
    o = [lat([(r * 1.12, y0), (r, y0 + .8), (r * .96, y1 - .8), (r * 1.14, y1 - .2), (r * 1.14, y1 + .5)], "stone", CST, 12, (c[0], 0, c[1]), True), lat([(r * 1.3, y1 + .5), (r * .62, y1 + r * 2.3), (r * .22, y1 + r * 4.0), (.001, y1 + r * 4.9)], "shingle", roof, 12, (c[0], 0, c[1]), True), org(sph((c[0], y1 + r * 4.95, c[1]), .22), (c[0] - .4, y1 + r * 4.95 - .4, c[1] - .4), (c[0] + .4, y1 + r * 4.95 + .4, c[1] + .4), .1, 60, "gold", GOLD)]
    for i in range(int((y1 - y0 - 3) / 2.2)): a = i * 70 + 20; o += window((c[0] + np.sin(np.radians(a)) * r, y0 + 2.6 + i * 2.2, c[1] + np.cos(np.radians(a)) * r), .42, 1.15, a, frame=DWOOD, cross=False)
    return o
@prop((0, 0, 8.4, 6.4, 0), h=16)
def college():
    """a hall of the College of the Dawn: buttressed, pinnacled, and full of lamps"""
    o = [bx((0, .2, 0), (17.6, 2.6, 13.6), "stone", CST, bev=.2), bx((0, 5, 0), (16, 9, 12), "stone", CST, bev=.1), bx((0, 9.6, 0), (16.8, .6, 12.8), "stone", CST, bev=.1), bx((0, 2.1, 0), (16.3, .3, 12.3), "stone", np.array(CST) * .9, bev=.05)]; g = gable(12, 16, 9.8, 6.4, "shingle", (.55, .66, .9), .5, .2, .05, 8); o += rot_all(g, 90)
    for s in (1, -1): p = gwall(11.9, 9.7, 6.2, s * 7.8, "stone", CST); rot_all([p], 90); o.append(p)
    for s, yw in ((1, 0), (-1, 180)):
        for x in (-6.2, -3.15, 3.15, 6.2) if s > 0 else (-6.2, -3.15, 0, 3.15, 6.2): o += hallwin((x, 5.0, s * 6.02), 1.5, 4.0, yw, CST)
        for x in (-8, -4.7, 4.7, 8) if s > 0 else (-8, -4.7, -1.6, 1.6, 4.7, 8): o += [bx((x, 4.2, s * 6.5), (.95, 8.8, 1.3), "stone", CST, bev=.1, taper=.72), lat([(.42, 8.6), (.42, 10.6), (.55, 10.7), (.001, 12.6)], "stone", CST, 4, (x, 0, s * 6.35), True)]
    for s in (1, -1):  # each end: two tall lights and a rose
        for z in (-3.0, 3.0): o += hallwin((s * 8.02, 5.0, z), 1.7, 4.2, 90 * s, CST)
        o += rot_all([lat([(.0005, 0), (1.35, 0)], "hall", (1, .82, .52), 20)], 0); c = o.pop(); v = c.v[:, [0, 2, 1]]; c.v = v; c.uvb = v; c.win = v[:, :2].copy(); c.t = c.t if normals(c.v, c.t)[:, 2].sum() > 0 else c.t[:, ::-1]; o += rot_all([c] + [bx((np.cos(a) * 1.45, np.sin(a) * 1.45, .05), (.62, .28, .34), "stone", CST, (0, 0, np.degrees(a) + 90), bev=.03) for a in np.arange(16) * np.pi / 8] + [bx((np.cos(a) * .72, np.sin(a) * .72, .06), (1.35, .09, .12), "stone", CST, (0, 0, np.degrees(a)), bev=.01) for a in np.arange(8) * np.pi / 4], 90 * s, (s * 7.98, 11.6, 0))
        o += [bx((s * 7.9, 9.7 + 6.4 * (1 - q), k * 6.2 * q), (.7, .34, .9), "stone", CST, (k * 46, 0, 0), bev=.04) for k in (1, -1) for q in (.12, .3, .48, .66, .84)]
    for x in (-4.6, 0, 4.6): q = [bx((0, 0, -.6), (1.5, 1.5, 1.6), "stone", CST, bev=.04)] + window((0, .1, .22), .8, 1.0, 0) + gable(1.5, 1.8, .7, .8, "shingle", (.55, .66, .9), .16, .1, .02, 3); o += rot_all(q, 0, (x, 12.2, 4.2))
    o += [bx((0, .2 + k * .28, 8.6 - k * .52), (6.4 - k * .5, .3, 1.2), "stone", np.array(CST) * .95, bev=.05) for k in range(4)] + [bx((s * 1.75, 2.9, 6.75), (.7, 5.2, 1.2), "stone", CST, bev=.06) for s in (1, -1)] + [bx((s * .98, 5.95, 6.75), (2.5, .6, 1.3), "stone", CST, (0, 0, -s * 38), bev=.05) for s in (1, -1)] + door((0, 1.2, 6.3), 2.4, 3.5) + [sunburst((0, 7.9, 6.3), 1.5)]
    return o + spire_((8.6, -6.0), 2.3, 0, 15.5) + spire_((-8.4, 6.2), 1.15, 0, 12.5)
@prop((0, -1.7, 4.7, .3, 0), circles=((-4.5, 1.5, .28), (-2.25, 1.5, .28), (0, 1.5, .28), (2.25, 1.5, .28), (4.5, 1.5, .28)), h=5)
def cloister():
    """nine metres of covered walk, for thinking in"""
    o = [bx((0, -.12, 0), (9.6, .5, 4.2), "slab", (.8, .82, .88), bev=.06), bx((0, 2.0, -1.7), (9.5, 4.2, .5), "stone", CST, bev=.05), bx((0, 3.55, 1.5), (9.5, .4, .55), "stone", CST, bev=.05)]
    for i in range(5): x = -4.5 + i * 2.25; o += [lat([(.3, .1), (.3, .32), (.17, .45), (.16, 2.3), (.3, 2.5), (.3, 2.72)], "stone", CST, 8, (x, 0, 1.5), True)]
    for i in range(4):
        x = -3.375 + i * 2.25
        for s in (1, -1): o += [bx((x + s * .82, 2.92, 1.5), (.75, .3, .42), "stone", CST, (0, 0, -s * 52), bev=.03), bx((x + s * .32, 3.32, 1.5), (.72, .3, .42), "stone", CST, (0, 0, -s * 24), bev=.03), bx((x + s * .92, 3.25, 1.5), (.45, .5, .4), "stone", CST, bev=.02)]
    r = sheet((-4.95, 4.75, -2.1), (4.95, 4.75, -2.1), (-4.95, 3.62, 2.15), (4.95, 3.62, 2.15), 6, 10, .03, "shingle", (.55, .66, .9)); o += [r, bx((0, 4.72, -2.05), (9.9, .22, .3), "stone", CST, bev=.04), bx((0, 3.55, 2.12), (9.9, .14, .12), "planks", DWOOD)] + [bx((x, 3.75, .0), (.14, .16, 3.9), "planks", DWOOD, (15, 0, 0)) for x in np.linspace(-4.5, 4.5, 7)]
    return o + [bx((0, 3.1, 0), (.03, .9, .03), "iron", IRONC, bev=.004), bx((0, 2.55, 0), (.24, .34, .24), "lit", (1, .72, .34), bev=.02), bx((0, 2.75, 0), (.32, .07, .32), "iron", IRONC, bev=.01), bx((-2.6, .38, -1.2), (2.2, .1, .46), "stone", CST, bev=.02), bx((2.6, .38, -1.2), (2.2, .1, .46), "stone", CST, bev=.02)] + [bx((x + s * .9, .2, -1.2), (.16, .4, .4), "stone", CST, bev=.02) for x in (-2.6, 2.6) for s in (1, -1)]
def hoop(R_, w, th, M, c, col=GOLD, n=40):
    v, t = lathe([(R_ - th, -w), (R_ + th, -w), (R_ + th, w), (R_ - th, w), (R_ - th, -w)], n); return sh(v @ np.asarray(M).T + np.array(c, float), t, "gold", col, False)
@prop(circles=((0, 0, 2.0),), h=7)
def orrery():
    """the sky, in brass, stopped at the minute that you came through the pass"""
    c = (0, 4.2, 0); o = [lat([(2.3, -.2), (2.3, .25), (1.9, .3), (1.9, .6), (1.5, .65), (1.5, .9)], "stone", CST, 16, flat=True), lat([(.5, .9), (.3, 1.2), (.2, 1.7), (.34, 1.85), (.001, 2.0)], "gold", (.7, .52, .24), 12)]
    for R_, e in ((2.35, (0, 0, 0)), (2.2, (90, 0, 0)), (2.05, (66, 30, 0)), (1.75, (90, 90, 0)), (1.4, (24, 60, 0)), (1.05, (50, -40, 0))): o.append(hoop(R_, .07, .035, rotm(e), c))
    for R_, e, a, s, col, m in ((2.05, (66, 30, 0), 40, .2, (.4, .55, .8), "smooth"), (1.75, (90, 90, 0), 200, .16, (.8, .45, .3), "smooth"), (1.4, (24, 60, 0), 120, .24, (.85, .78, .6), "smooth"), (1.05, (50, -40, 0), 300, .12, (.6, .6, .65), "smooth"), (0, (0, 0, 0), 0, .42, (1, .8, .4), "holy")): q = np.array(c) + rotm(e) @ np.array([np.cos(np.radians(a)) * R_, 0, np.sin(np.radians(a)) * R_]); o.append(org(sph(q, s), q - s - .1, q + s + .1, s * .4, 130, m, col))
    return o + [org(cap((0, 1.8, 0), (0, 6.6, 0), .035, .035), (-.1, 1.7, -.1), (.1, 6.7, .1), .05, 60, "gold", GOLD)] + [bx((np.sin(a) * 2.0, .95, np.cos(a) * 2.0), (.5, .7, .12), "gold", (.6, .46, .22), (-20, np.degrees(a), 0), bev=.02) for a in np.arange(4) * 1.571 + .785]
@prop(circles=((0, 0, 3.9),), h=30)
def star_tower():
    """where they went to count"""
    o = [lat([(4.6, -1), (4.4, .8), (3.9, 1.4), (3.5, 17.4), (4.3, 18.6), (4.3, 19.6), (3.9, 19.6), (3.9, 19.1)], "stone", CST, 20, flat=True)] + [bx((np.sin(a) * 4.1, 20.1, np.cos(a) * 4.1), (.9, 1.0, .5), "stone", CST, (0, np.degrees(a), 0), bev=.05) for a in np.arange(12) * .5236]
    for i in range(7): a = i * 64 + 10; k = 1.6 + i * 2.1; R_ = 3.86 - (k + 1) * .022; o += window((np.sin(np.radians(a)) * R_, k + 1.4, np.cos(np.radians(a)) * R_), .7, 1.5, a, frame=DWOOD)
    for i in range(8): a = i * 45; q = [bx((0, 9.4, 3.55), (.7, 15.6, .7), "stone", CST, bev=.05, taper=.8)]; o += rot_all(q, a + 22)
    o += [lat([(2.9, 19.0), (2.9, 21.6), (2.6, 23.4), (1.7, 24.9), (.001, 25.6)], "gold", (.55, .62, .6), 22), org(cap((0, 22, 1.2), (0, 26.4, 5.4), .62, .46), (-.8, 21, 0), (.8, 27.2, 6.4), .2, 320, "gold", (.7, .52, .24)), org(cap((0, 26.4, 5.4), (0, 26.9, 5.9), .6, .6), (-.8, 25.6, 4.6), (.8, 27.7, 6.7), .2, 160, "gold", GOLD)]
    return o + door((0, .5, 4.02), 1.4, 2.6) + [bx((0, .3, 4.7), (2.8, .5, 1.6), "stone", CST, bev=.05)]
def blaze(c, r, h, n=3, soul=0.0):
    """flames: a few crossed sheets for the fire shader to draw on"""
    o = []
    for i in range(n): a = np.pi * i / n + .3; d = np.array([np.cos(a) * r, 0, np.sin(a) * r]); V = np.array([-d, d, d + [0, h, 0], -d + [0, h, 0]]) + np.array(c, float); q = sh(V, np.array([[0, 1, 2], [0, 2, 3]]), "fire", (1, 1, 1), False); q.uv = np.array([[0, 1], [1, 1], [1, 0], [0, 0]], float); q.n = np.tile(np.array([-np.sin(a), 0, np.cos(a)]), (4, 1)); q.win = np.tile([i * .37, soul], (4, 1)); o.append(q)
    return o
def wheel_(c): p = lat([(.0005, -.035), (.35, -.035), (.36, .035), (.0005, .035)], "planks", DWOOD, 16, flat=True); p.v = p.v @ rotm((90, 0, 0)).T + np.array(c, float); return p
@prop((0, 0, 1.0, .5, 0), h=2)
def book_cart():
    r = RN(31); o = [bx((0, .78, 0), (1.9, .08, .8), "planks", WOOD, bev=.01), bx((0, 1.2, -.36), (1.9, .85, .06), "planks", WOOD, bev=.01)] + [bx((s * .92, 1.0, 0), (.06, .5, .78), "planks", WOOD, bev=.01) for s in (1, -1)]
    for s in (1, -1): o += [wheel_((s * .7, .36, z)) for z in (.44, -.44)]
    x = -.84
    while x < .8: wd = r.uniform(.07, .16); hh = r.uniform(.34, .56); o.append(bx((x + wd / 2, .83 + hh / 2, r.uniform(-.08, .08)), (wd, hh, .42), "leather", ((.6, .16, .12), (.16, .32, .36), (.55, .42, .18), (.28, .2, .4), (.7, .62, .45))[r.integers(5)], (0, 0, r.choice([0, 0, 6])), bev=.01)); x += wd + .01
    return o + [bx((-.6 + i * .5, .5 + .0 * i, .1), (.42, .09, .32), "leather", ((.6, .16, .12), (.16, .32, .36), (.55, .42, .18))[i], (0, 14 * i, 0), bev=.01) for i in range(3)]
@prop(circles=((0, 0, 7.2),), h=16)
def observatory(): return [lat([(8.4, -.5), (8.2, 1), (7.4, 1.4), (7.2, 8), (7.8, 8.6), (7.8, 9.2)], "stone", (.75, .8, .88), 20, flat=True), lat([(7.3, 9.2), (7.1, 12), (5.6, 15), (3, 16.8), (.001, 17.4)], "gold", GOLD, 26), org(cap((0, 13, 2), (0, 18.5, 8.5), 1.1, .8), (-1.6, 11, 0), (1.6, 20.5, 10.5), .3, 400, "gold", (.7, .52, .24)), org(sph((0, 18.6, 8.65), .72), (-1, 17.6, 7.6), (1, 19.6, 9.7), .25, 200, "holy", (.6, .8, 1))] + [bx((np.sin(a) * 7.3, 5, np.cos(a) * 7.3), (1.2, 4, .3), "glass", (.6, .8, 1), (0, np.degrees(a), 0)) for a in np.arange(9) * .698 + .35] + [bx((np.sin(a) * 7.6, 4.6, np.cos(a) * 7.6), (.8, 8.6, .9), "stone", (.75, .8, .88), (0, np.degrees(a), 0), bev=.08) for a in np.arange(9) * .698] + door((0, .4, 7.5), 1.9, 3)
@prop((-2.6, 0, .9, .9, 0), (2.6, 0, .9, .9, 0), h=7)
def ruin_arch():
    o = [bx((s * 2.6, 2.0 + (0 if s > 0 else -.4), 0), (1.4, 5.0 - (0 if s > 0 else .8), 1.4), "stone", STONE, bev=.12, jit=.05, seed=3 + s) for s in (1, -1)]; a = np.linspace(0, np.pi, 9)
    for i in range(6): m = (a[i] + a[i + 1]) / 2; o.append(bx((np.cos(m) * 2.6, 4.5 + np.sin(m) * 2.4, 0), (1.2, .98, 1.3), "stone", STONE, (0, 0, np.degrees(m)), bev=.1, jit=.05, seed=i))
    return o + [bx((-3.6 + k * .9, .2, 1.6 + (k % 2) * .8), (.9, .7, .8), "stone", STONE, (20 * k, 40 * k, 12), bev=.1, jit=.06, seed=k) for k in range(3)]
@prop((0, 0, 3, .55, 0), h=3)
def ruin_wall(): r = RN(5); return [bx((-2.6 + i * .87, (.5 + j) * .62, r.normal() * .03), (.84, .6, .9), "stone", STONE, (0, r.normal() * 3, r.normal() * 1.5), bev=.08, jit=.03, seed=i * 9 + j) for i in range(7) for j in range(int(np.clip(5 - abs(i - 2) * .9 + r.uniform(-1, 1), 1, 5)))]
@prop(circles=((0, 0, .75),), h=5)
def ruin_pillar(): return [bx((0, .2, 0), (1.7, .7, 1.7), "slab", STONE, bev=.1, jit=.03), lat([(.62, .5), (.6, 1.0), (.55, 3.6), (.5, 4.3), (.36, 4.6), (.1, 4.2)], "slab", STONE, 12, flat=True)]
@prop((0, 0, 3.1, 4.1, 0), h=7)
def crypt():
    D = (.55, .55, .6); o = [bx((0, .2, 0), (6.6, 1.0, 8.6), "stone", D, bev=.12, jit=.03), bx((0, 2.4, -.2), (5.4, 4.0, 7.4), "stone", D, bev=.08)] + gable(5.6, 7.4, 4.4, 2.5, "stone", D, .35, .3, .02, 2)
    for s in (1, -1): o += [gwall(5.3, 4.38, 2.3, s * 3.45 - .2 * 0, "stone", D), lat([(.45, .6), (.4, .9), (.34, 3.7), (.48, 4.1)], "stone", (.7, .7, .74), 10, (s * 2.2, 0, 4.0), True)]
    return o + [bx((0, 4.35, 4.0), (5.6, .5, 1.0), "stone", D, bev=.06), bx((0, 1.9, 3.55), (1.7, 2.9, .2), "dark", (.01, .01, .012), bev=.01), bx((0, .35, 4.6), (3.2, .5, 1.4), "stone", D, bev=.08), small_skull(np.array([0, 5.5, 3.72]), 4.2, "Hips", 0, (.7, .68, .6))] + [org(cap((s * .5, 1.2, 3.75), (s * .5, 3.3, 3.75), .03), (s * .5 - .08, 1.1, 3.6), (s * .5 + .08, 3.4, 3.9), .03, 60, "iron", IRONC) for s in (-1.3, 1.3)]
def plate_(w, h, d, top="round", r=.012):
    """a slab standing up: straight sides and some sort of top. Distances, so that a border can be drawn at so much from the edge"""
    R_ = w / 2
    def f(p):
        x, y, z = np.abs(p[..., 0]), p[..., 1], np.abs(p[..., 2])
        if top == "round": a = np.where(y > h - R_, np.hypot(x, y - (h - R_)) - R_, x - R_)
        elif top == "shoulder": a = np.maximum(np.minimum(np.maximum(x - R_, y - (h - R_ * .62)), np.hypot(x, y - (h - R_ * .62)) - R_ * .70), -9)
        else: a = np.where(y > h - R_ * 1.25, np.maximum(np.hypot(x + R_ * .62, y - (h - R_ * 1.25)) - R_ * 1.62, -9), x - R_)
        q = np.stack([a + r, z - d / 2 + r], -1); return np.hypot(np.maximum(q[..., 0], 0), np.maximum(q[..., 1], 0)) + np.minimum(np.maximum(q[..., 0], q[..., 1]), 0) - r
    return f
def skull_(c, k, z):
    """in relief, with nothing below the teeth. c: where, k: how large"""
    x, y = c; m = lambda f: mirror(f) if x == 0 else f
    return uni(ell((x, y + .02 * k, z), (.066 * k, .064 * k, .030)), ell((x, y - .045 * k, z), (.040 * k, .038 * k, .026)), k=.014), [m(ell((x + .026 * k, y + .002 * k, z + .026), (.0185 * k, .0175 * k, .026))), ell((x, y - .030 * k, z + .028), (.009 * k, .014 * k, .020))] + [cap((x + q * .012 * k, y - .055 * k, z + .026), (x + q * .012 * k, y - .078 * k, z + .026), .0032) for q in (-1.5, -.5, .5, 1.5)]
def writing_(r, w, y, z, rows, size=.030, gap=.052, M=None, at=(0, 0, 0)):
    """a name, two dates, and a line that nobody reads any more: cut too small to be letters, and read as words"""
    V, T = [], []
    for k in range(rows):
        h = size * (1.25 if k == 0 else .8); W_ = w * ((.86, .62, .92, .80, .55, .7)[k % 6]); x = -W_ / 2; yy = y - k * gap
        while x < W_ / 2 - .012:
            l = min(r.uniform(.035, .11), W_ / 2 - x)
            for q in np.arange(x, x + l - .005, .0125):  # letters: uprights, some joined at the top or the foot
                a = h * r.choice((1.0, 1.0, .72)); b = len(V); V += [(q, yy, z), (q + .0036, yy, z), (q + .0036, yy + a, z), (q, yy + a, z)]; T += [(b, b + 1, b + 2), (b, b + 2, b + 3)]
                if r.random() < .55 and q + .0125 < x + l: e = yy + (a - .0036 if r.random() < .5 else r.choice((0, a * .45))); b = len(V); V += [(q, e, z), (q + .0125, e, z), (q + .0125, e + .0034, z), (q, e + .0034, z)]; T += [(b, b + 1, b + 2), (b, b + 2, b + 3)]
            x += l + .022
    V = np.array(V, float); V = V if M is None else V @ np.asarray(M).T; return sh(V + np.array(at), np.array(T), "dark", (.10, .10, .09), False)
def aged(p, r, wet=.30):
    """rain from above, damp from below: darker at the foot and under edges, green where it stays wet, pale where it has worn"""
    y = p.v[:, 1]; n = normals(p.v, p.t); g = np.clip(np.sin(p.v[:, 0] * 9 + r.uniform(0, 6)) * np.sin(p.v[:, 2] * 11 + r.uniform(0, 6)) + np.sin(p.v[:, 0] * 23 + y * 17) * .4, -1, 1) * .5 + .5; c = np.tile(np.array((.64, .63, .61)), (len(y), 1)) * (.90 + .14 * g)[:, None]
    m = np.clip(np.clip((wet - y) / wet, 0, 1) * 1.1 * (.45 + .9 * g) + np.clip(n[:, 1] - .45, 0, 1) * 1.1 * (g > .42) * g, 0, 1)[:, None]; c = c * (1 - m) + np.array((.33, .38, .20)) * m; p.c = np.clip(c * (1 - .22 * np.clip(-n[:, 1], 0, 1))[:, None], 0, 1); return p
def mound_(r, col=(.62, .52, .42)):
    """dug, and filled in again with something in the way"""
    f = uni(ell((0, -.09, .98), (.40, .27, .92)), ell((.05, -.02, .72), (.30, .20, .46)), ell((-.06, -.03, 1.30), (.28, .18, .42)), k=.10); f = uni(f, *[sph((np.sin(a) * r.uniform(.30, .44), r.uniform(.0, .05), .98 + np.cos(a) * r.uniform(.72, .96)), r.uniform(.016, .034)) for a in np.linspace(0, 6.1, 26)], k=.03); p = org(noise(noise(f, .030, 5, int(r.integers(99))), .010, 17, 3), (-.62, -.05, -.05), (.62, .34, 2.05), .034, 900, "dirt", (1, 1, 1)); p.flat = False
    g = np.sin(p.v[:, 0] * 13) * np.sin(p.v[:, 2] * 9 + 1) * .5 + .5; e = np.clip((.10 - p.v[:, 1]) / .10, 0, 1)[:, None] * (.35 + .5 * g)[:, None]; p.c = np.clip(np.tile(np.array(col), (len(g), 1)) * (.82 + .3 * g)[:, None] * (1 - e) + np.array((.42, .47, .26)) * e, 0, 1); p.uv = p.v[:, [0, 2]] * .5; return p
def head_stone(seed, kind):
    """0: a round head with a skull on it, 1: a cross with a ring, 2: a pillar with an urn, 3: a box to keep somebody in"""
    r = RN(seed); chip = lambda P_: [sph(p, q) for *p, q in P_]
    if kind == 4:  # frost got into it. The top half has lain in the grass for longer than it stood
        f = plate_(.60, .98, .14, "shoulder"); z = .07; n_ = np.array([.22, 1, .12]); n_ = n_ / np.linalg.norm(n_); edge = noise(lambda p: p @ n_ - .50, .030, 9, 6); rim = lambda p: np.maximum(np.abs(plate_(.60, .98, .14, "shoulder")(p * [1, 1, 0]) + .034) - .008, np.abs(p[..., 2] - z) - .012); b, cut = skull_((0, .74), 1.1, z + .003); g = sub(uni(sub(f, rim, k=.004), b, k=.006), *cut, k=.003)
        low = lambda p: np.maximum(g(p), edge(p)); high = lambda p: np.maximum(g(p), .012 - edge(p)); low = uni(low, box((0, -.03, 0), (.38, .09, .14), .02), k=.02)
        p = aged(org(noise(low, .0018, 11, seed), (-.42, -.15, -.18), (.42, .72, .18), .0095, 2300, "slab", (1, 1, 1)), r, .34); w_ = writing_(r, .42, .40, z + .0022, 5, .032, .056); lean = rotm((-9, 0, 4)); q = aged(org(noise(high, .0018, 11, seed), (-.40, .30, -.18), (.40, 1.04, .18), .0095, 2100, "slab", (1, 1, 1)), r, .05); M = rotm((-84, 0, 0)); c = np.array([0, .74, 0])
        for k in (p, w_): k.v = k.v @ lean.T; k.uvb = k.v
        q.v = (q.v - c) @ (rotm((0, 31, 0)) @ M).T + [.30, .085, .52]; q.uvb = q.v; up = np.clip(normals(q.v, q.t)[:, 1], 0, 1)[:, None] * .35; q.c = q.c * (1 - up) + np.array((.34, .40, .20)) * up; return [p, w_, q]
    if kind == 5:  # for those who could not pay for a stone. Two boards, and whatever name there was room for
        o = [org(noise(box((0, .42, 0), (.062, .62, .026), .010), .004, 14, 3), (-.10, -.25, -.06), (.10, 1.08, .06), .011, 420, "planks", (.62, .58, .52)), org(noise(box((.015, .72, .034), (.29, .055, .020), .010), .004, 13, 5), (-.33, .64, -.01), (.36, .80, .08), .011, 380, "planks", (.68, .63, .56))] + [org(sph((x, .72 + y, .056), .010), (x - .014, .705 + y, .045), (x + .014, .735 + y, .068), .004, 40, "iron", IRONC) for x, y in ((-.022, .018), (.026, -.018))] + [writing_(r, .40, .704, .0565, 1, .030, .05)]; lean = rotm((-7, 0, 7))
        for q in o: q.v = q.v @ lean.T; q.uvb = q.v
        b = Bunch(seed); P_ = np.array([.10, .16, .44])
        for i in range(7): a = r.uniform(-.5, .5); e = P_ + [a * .16, .015 + .01 * i, .16 + r.uniform(0, .05)]; b.stalk([P_ + [a * .02, .01, 0], e], .0035, .0025, (.30, .36, .18)); b.head(e, (a * .5, .9, .4), r.uniform(.030, .040), "daisy", np.array((.86, .82, .72)) * r.uniform(.85, 1.05))
        return o + [mound_(r, (.55, .46, .37)), b.piece()]
    if kind == 0:
        h = 1.02; f = plate_(.64, h, .15); z = .075; b, cut = skull_((0, .775), 1.35, z + .004); wing = mirror(path([(.075, .775, z + .004), (.155, .815, z + .004), (.245, .775, z + .002)], [.020, .024, .009])); wing2 = mirror(path([(.075, .740, z + .003), (.145, .750, z + .003), (.215, .705, z + .001)], [.016, .017, .008]))
        f = sub(f, lambda p: np.maximum(np.abs(plate_(.64, h, .15)(p * [1, 1, 0]) + .034) - .009, np.abs(p[..., 2] - z) - .014), k=.004); f = uni(f, b, wing, wing2, k=.006); f = sub(f, *cut, k=.003); f = sub(f, *chip([(.33, .93, .05, .06), (-.335, .42, .06, .035), (.20, 1.03, -.06, .045)]), k=.012)
        f = uni(f, box((0, -.03, 0), (.40, .09, .15), .02), k=.02); p = aged(org(noise(f, .0016, 11, seed), (-.44, -.15, -.18), (.44, 1.08, .18), .0085, 4200, "slab", (1, 1, 1)), r); lean = rotm((-5, 0, 2.2)); o = [p, writing_(r, .46, .575, z + .0022, 6, .034, .060)]
        for q in o: q.v = q.v @ lean.T; q.uvb = q.v
        return o + [mound_(r)]
    if kind == 1:
        d = .070; x_ = lambda a, b, w0, w1: lambda p: (lambda t: np.maximum(np.maximum(np.abs(p[..., a]) - (w0 + (w1 - w0) * t ** 2), np.abs(p[..., 2]) - d), 0))(np.clip(np.abs(p[..., b] - (0 if b == 0 else .92)) / .34, 0, 1))
        def cross(p): x, y, z = np.abs(p[..., 0]), p[..., 1] - .92, np.abs(p[..., 2]); tv = np.where(y > 0, np.clip(y / .30, 0, 1), np.clip(-y / .95, 0, 1)); up = np.maximum(x - (.052 + .034 * tv ** 1.6), np.maximum(y - .32, -y - 1.05)); th = np.clip(x / .32, 0, 1); ac = np.maximum(np.abs(y) - (.052 + .034 * th ** 1.6), x - .33); return np.maximum(np.minimum(up, ac), z - d)
        ring = lambda p: np.maximum(np.abs(np.hypot(p[..., 0], p[..., 1] - .92) - .212) - .030, np.abs(p[..., 2]) - .046); hub = ell((0, .92, d), (.046, .046, .024)); f = uni(cross, ring, k=.006); f = uni(f, hub, k=.006); knots = [cap((s * a, .92 + b, d + .002), (s * a2, .92 + b2, d + .002), .0085) for s in (1, -1) for a, b, a2, b2 in ((.09, .022, .27, .044), (.09, -.022, .27, -.044))] + [cap((s * .024, .92 + q, d + .002), (s * .044, .92 + q2, d + .002), .0085) for s in (1, -1) for q, q2 in ((.09, .26), (-.09, -.60))]; f = sub(f, *knots, k=.003)
        f = uni(f, box((0, .02, 0), (.25, .13, .17), .02), box((0, -.05, 0), (.34, .10, .24), .02), k=.012); f = sub(f, *chip([(-.33, .99, .06, .05), (.09, 1.25, -.05, .04), (.26, .16, .17, .05)]), k=.012); p = aged(org(noise(f, .0018, 11, seed), (-.40, -.17, -.28), (.40, 1.29, .28), .0095, 3600, "slab", (1, 1, 1)), r, .36); lean = rotm((3, 0, -3.4)); p.v = p.v @ lean.T; p.uvb = p.v; return [p, mound_(r)]
    if kind == 2:
        def shaft(p): t = np.clip((p[..., 1] - .42) / 1.05, 0, 1); w = .165 - .045 * t; return np.maximum(np.maximum(np.abs(p[..., 0]), np.abs(p[..., 2])) - w, np.maximum((np.abs(p[..., 0]) + np.abs(p[..., 2])) * .7071 - w * 1.27, np.maximum(p[..., 1] - 1.46, .3 - p[..., 1])))
        f = uni(shaft, box((0, .33, 0), (.24, .10, .24), .02), box((0, .16, 0), (.31, .10, .31), .02), box((0, -.02, 0), (.40, .12, .40), .025), box((0, 1.47, 0), (.165, .035, .165), .012), k=.008); f = sub(f, *[lambda p, a=a, s=s: np.maximum(np.maximum(np.abs(p[..., 2 - a]) - .085, np.abs(p[..., 1] - .92) - .30), np.abs(p[..., a] * s - .158) - .014) for a in (0, 2) for s in (1, -1)], k=.004)
        urn = lambda p: (lambda y, q: np.maximum(q - np.interp(y, [1.50, 1.52, 1.56, 1.60, 1.68, 1.76, 1.81, 1.84, 1.87, 1.92, 1.95], [.075, .070, .030, .045, .098, .104, .070, .088, .070, .026, .0]), np.maximum(1.49 - y, y - 1.96)) * .7)(p[..., 1], np.hypot(p[..., 0], p[..., 2])); f = uni(f, urn, k=.006); cloth = noise(uni(path([(-.11, 1.80, .02), (0, 1.90, .05), (.10, 1.79, .05), (.125, 1.60, .06), (.115, 1.47, .10)], [.018, .026, .028, .022, .014]), k=.02), .010, 22, 4); f = uni(f, cloth, k=.014)
        f = sub(f, *chip([(.36, .06, .38, .07), (-.24, .40, .24, .045), (.13, 1.30, -.12, .04)]), k=.012); p = aged(org(noise(f, .0018, 9, seed), (-.44, -.16, -.44), (.44, 1.99, .44), .0125, 4200, "slab", (1, 1, 1)), r, .42); lean = rotm((0, 0, 1.6)); o = [p] + [writing_(r, .135, 1.10, 0, 5, .022, .044, rotm((0, a, 0)), rotm((0, a, 0)) @ (0, 0, .1455)) for a in (0,)]
        for q in o: q.v = q.v @ lean.T; q.uvb = q.v
        return o
    f = uni(box((0, .19, 0), (.43, .22, .98), .012), box((0, -.02, 0), (.54, .07, 1.10), .02), k=.01); f = uni(f, *[cap((sx * .44, -.02, sz * .99), (sx * .44, .40, sz * .99), .050) for sx in (1, -1) for sz in (1, -1)], k=.012); pan = lambda c, h_: (lambda p: np.maximum(np.max(np.abs(p - np.array(c)) - np.array(h_), -1), -9)); f = sub(f, *[pan((sx * .445, .20, z), (.030, .125, .27)) for sx in (1, -1) for z in (-.32, .32)], *[pan((0, .20, sz * .995), (.29, .125, .030)) for sz in (1, -1)], k=.004)
    p = aged(org(noise(f, .002, 8, seed), (-.60, -.12, -1.16), (.60, .44, 1.16), .0165, 2400, "slab", (1, 1, 1)), r, .24); g = uni(box((0, .455, 0), (.55, .042, 1.10), .022), box((0, .415, 0), (.49, .03, 1.04), .015), k=.012); b, cut = skull_((0, .60), 1.6, .014); flat = lambda h: (lambda p: h(np.stack([p[..., 0], -p[..., 2], p[..., 1] - .497], -1))); bones = [flat(cap((s * -.13, .40, .0), (s * .13, .50, .0), .017)) for s in (1, -1)] + [flat(sph((sx * .135, y, 0), .023)) for sx in (1, -1) for y in (.392, .508)]
    g = uni(g, flat(b), *bones, k=.006); g = sub(g, *[flat(c) for c in cut], k=.003); crack = [cap((-.60, .50, .30), (-.16, .505, .22), .010), cap((-.16, .505, .22), (.14, .505, .36), .009), cap((.14, .505, .36), (.60, .50, .27), .010)]; g = sub(g, *crack, sph((.55, .47, -1.08), .10), sph((-.56, .50, .33), .055), k=.010); q = aged(org(noise(g, .002, 9, seed + 1), (-.62, .36, -1.18), (.62, .56, 1.18), .0125, 3600, "slab", (1, 1, 1)), r, .01); M = rotm((0, 1.6, 0)); q.v = q.v @ M.T + [.012, 0, .01]; q.uvb = q.v
    return [p, q, writing_(r, .62, 0, 0, 5, .046, .082, M @ np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], float), (.012, .4985, -.08))]
for i in range(4): (lambda i: P.__setitem__(f"grave{i}", lambda: head_stone(i + 3, i)))(i); FOOT[f"grave{i}"] = {"boxes": [[0, 0, .4, .2, 0]] if i < 3 else [[0, 0, .55, 1.1, 0]], "circles": [], "h": 1.2}
P["grave0b"] = lambda: head_stone(9, 4); P["grave1b"] = lambda: head_stone(8, 5); FOOT["grave0b"] = FOOT["grave1b"] = {"boxes": [], "circles": [], "h": 1.2}  # one in so many stands where the other would have: world.gd, KIN
@prop((0, 0, 1.6, .08, 0), h=1.2)
def fence(): r = RN(1); return [bx((x, .5, 0), (.12, 1.3, .12), "planks", WOOD, (r.normal() * 3, 0, r.normal() * 3), jit=.012) for x in (-1.5, 0, 1.5)] + [bx((0, y, .07), (3.3, .12, .05), "planks", WOOD, (0, 0, r.normal() * 1.4), jit=.012) for y in (.45, .85)]
@prop((0, 0, 1.6, .08, 0), h=1.8)
def iron_fence(): return [bx((x, .8, 0), (.035, 1.7, .035), "iron", IRONC, bev=.006) for x in np.linspace(-1.5, 1.5, 11)] + [bx((0, y, 0), (3.2, .05, .05), "iron", IRONC, bev=.008) for y in (.25, 1.35)] + [org(ell((x, 1.72, 0), (.035, .09, .035)), (x - .06, 1.6, -.06), (x + .06, 1.85, .06), .025, 30, "iron", IRONC) for x in np.linspace(-1.5, 1.5, 11)]
@prop((0, 0, 1.0, 1.9, 0), h=1.6)
def cart():
    o = [bx((x, .85, 0), (.24, .07, 2.7), "planks", WOOD, jit=.008, seed=int(x * 9) + 20) for x in np.linspace(-.6, .6, 6)] + [bx((s * .72, 1.15, 0), (.07, .55, 2.7), "planks", WOOD, (0, 0, s * -8)) for s in (1, -1)] + [bx((s * .45, .75, 2.2), (.09, .09, 2.2), "planks", WOOD, (8, 0, 0)) for s in (1, -1)] + [bx((0, .6, -.1), (2.0, .12, .12), "planks", DWOOD)]
    for s in (1, -1): v, t = lathe([(.52, -.045), (.6, -.045), (.6, .045), (.52, .045), (.52, -.045)], 20); p = sh(v[:, [1, 0, 2]] + [s * .95, .6, -.1], t, "planks", DWOOD); o.append(fixn(p, [s * .95, .6, -.1])); o += [bx((s * .95, .6, -.1), (.05, 1.08, .07), "planks", WOOD, (45 * k, 0, 0)) for k in range(4)]
    return o
@prop(circles=((0, 0, .42),), h=1)
def barrel():
    p = lat([(.001, .015), (.285, .015), (.297, .0), (.335, .13), (.366, .28), (.381, .42), (.384, .48), (.381, .54), (.366, .68), (.335, .83), (.297, .96), (.27, .96), (.262, .90), (.001, .90)], "planks", WOOD, 22); wrap_round(p, (0, 0, 0), 2)
    hoop = lambda y, r, w: lat([(r - .004, y - w), (r + .011, y - w * .9), (r + .013, y + w * .9), (r - .002, y + w)], "iron", IRONC, 22)
    return [p] + [hoop(y, r, .022) for y, r in ((.07, .318), (.24, .358), (.72, .358), (.89, .318))] + [org(cap((.17, .47, .335), (.19, .47, .405), .032, .028), (.1, .4, .29), (.27, .54, .45), .03, 40, "planks", DWOOD)]
@prop((0, 0, .45, .45, 0), h=.9)
def crate(): return [bx((0, .43, 0), (.8, .8, .8), "planks", WOOD, bev=.01)] + [bx((sx * .39, .43, sz * .39), (.11, .88, .11), "planks", DWOOD) for sx in (1, -1) for sz in (1, -1)] + [bx((0, y, s * .4), (.8, .1, .06), "planks", DWOOD) for y in (.06, .81) for s in (1, -1)] + [bx((s * .4, y, 0), (.06, .1, .8), "planks", DWOOD) for y in (.06, .81) for s in (1, -1)]
@prop(circles=((0, 0, 1.2),), h=2.4)
def haystack():
    """round a pole, and combed downwards so that the rain runs off"""
    r = RN(5); prof = [(1.18, 0), (1.30, .30), (1.36, .70), (1.28, 1.15), (1.06, 1.62), (.76, 2.05), (.42, 2.42), (.12, 2.66), (.001, 2.70)]; H = np.array([y for _, y in prof]); W_ = np.array([x for x, _ in prof]); at = lambda y: np.interp(y, H, W_)
    f = noise(lambda p: (np.hypot(p[..., 0], p[..., 2]) - np.interp(p[..., 1], H, W_)) * .8, .05, 4, 5); f0 = f; f = lambda p: np.maximum(f0(p), np.maximum(-p[..., 1] - .05, p[..., 1] - 2.70)); o = [org(f, (-1.6, -.1, -1.6), (1.6, 2.8, 1.6), .10, 1300, "hay", (.98, .90, .74))]; b = Bunch(5)
    for i in range(520):
        y = 2.62 * (1 - r.random() ** .62) + .04; a = r.uniform(0, 6.283); w = at(y) + .03; d = np.array([np.sin(a), 0, np.cos(a)]); slope = (at(min(y + .1, 2.7)) - at(max(y - .1, 0))) / .2; dn = U(d * (-slope) * .9 + np.array([0, -1.0, 0]) + r.normal(size=3) * .22 + d * r.uniform(.05, .35)); b.petal(np.array([0, y, 0]) + d * w, dn, d, r.uniform(0, 16), r.uniform(.22, .46), r.uniform(.007, .013), 0, .25, np.array((.66, .50, .22)) * r.uniform(.7, 1.25), (0, .5, 1.0), .7)
    for i in range(150): a = r.uniform(0, 6.283); w = r.uniform(1.18, 1.75); b.petal(np.array([np.sin(a) * w, .012, np.cos(a) * w]), U(np.array([r.normal(), .04, r.normal()])), np.array([0, 1.0, 0]), 2, r.uniform(.18, .42), .009, 0, .1, np.array((.60, .46, .22)) * r.uniform(.7, 1.2), (0, .5, 1.0), .7)
    return o + [b.piece(), beam_((.02, 2.3, 0), (-.03, 3.12, .02), .06, "bark", (.6, .52, .42), taper=.7)]
@prop(circles=((0, 0, .9),), h=1.3)
def haybale():
    """rolled, and tied twice"""
    v, t = lathe([(.001, -.6), (.42, -.605), (.8, -.6), (.85, -.5), (.87, -.36), (.835, -.29), (.865, -.2), (.875, 0), (.865, .2), (.835, .29), (.87, .36), (.85, .5), (.8, .6), (.42, .605), (.001, .6)], 24); o = [fixn(sh(v[:, [1, 0, 2]] + [0, .78, 0], t, "hay", (1, .95, .82), False), [0, .78, 0])]
    for x in (-.29, .29): v, t = lathe([(.835, -.014), (.853, -.012), (.853, .012), (.835, .014)], 24); o.append(fixn(sh(v[:, [1, 0, 2]] + [x, .78, 0], t, "leather", (.42, .3, .17), False), [x, .78, 0]))
    return o
@prop(circles=((0, 0, 1.15),), h=3)
def well(): return [lat([(1.15, -.3), (1.15, .85), (1.2, .95), (.85, .95), (.82, .2)], "stone", STONE, 14, flat=True), lat([(.83, .3), (.001, .3)], "dark", (.01, .015, .02), 14)] + [bx((s * 1.0, 1.7, 0), (.14, 2.6, .14), "planks", DWOOD) for s in (1, -1)] + [org(cap((-1.1, 2.0, 0), (1.1, 2.0, 0), .09), (-1.3, 1.85, -.15), (1.3, 2.15, .15), .06, 100, "planks", WOOD)] + [rot_all([p], 90)[0] for p in gable(1.7, 2.3, 2.8, .7, "shingle", ROOF, .2, .08, .02)]
@prop(circles=((0, 0, .15),), h=2.6)
def signpost(): return [bx((0, 1.1, 0), (.14, 2.8, .14), "planks", DWOOD, (0, 0, 2), jit=.012), bx((.45, 2.1, .06), (1.1, .28, .06), "planks", WOOD, (0, 8, -3), jit=.01), bx((-.4, 1.7, .06), (1.0, .26, .06), "planks", WOOD, (0, -12, 4), jit=.01)]
@prop(circles=((0, 0, .18),), h=3)
def lamp_post(): return [bx((0, 1.4, 0), (.13, 3.2, .13), "planks", DWOOD, jit=.01), bx((.3, 2.85, 0), (.75, .09, .09), "planks", DWOOD), bx((.6, 2.45, 0), (.26, .36, .26), "lit", (1, .7, .3), bev=.02), bx((.6, 2.67, 0), (.36, .08, .36), "iron", IRONC), bx((.6, 2.24, 0), (.34, .06, .34), "iron", IRONC)] + [bx((.6 + sx * .15, 2.45, sz * .15), (.03, .42, .03), "iron", IRONC, bev=.004) for sx in (1, -1) for sz in (1, -1)]
@prop(circles=((0, 0, .5),), h=1.4)
def brazier(): return blaze((0, .98, 0), .46, 1.15) + [lat([(.12, .55), (.38, .75), (.5, 1.05), (.46, 1.05), (.3, .85), (.001, .82)], "iron", IRONC, 14), org(noise(ell((0, 1.0, 0), (.36, .13, .36)), .04, 16), (-.5, .8, -.5), (.5, 1.2, .5), .07, 200, "ember", (1, .5, .2))] + [org(cap((np.sin(a) * .15, .72, np.cos(a) * .15), (np.sin(a) * .42, 0, np.cos(a) * .42), .03), (-.55, -.05, -.55), (.55, .8, .55), .035, 60, "iron", IRONC) for a in (0, 2.09, 4.19)]
@prop(circles=((0, 0, .7),), h=.6)
def campfire(): return blaze((0, .02, 0), .55, 1.35, 4) + [org(noise(ell((np.sin(a) * .62, .06, np.cos(a) * .62), (.17, .13, .15)), .02, 9, i), (np.sin(a) * .62 - .25, -.12, np.cos(a) * .62 - .25), (np.sin(a) * .62 + .25, .25, np.cos(a) * .62 + .25), .06, 60, "stone", STONE) for i, a in enumerate(np.arange(9) * .698)] + [org(cap((np.sin(a) * .5, .06, np.cos(a) * .5), (0, .42, 0), .065, .05), (-.6, -.05, -.6), (.6, .5, .6), .045, 70, "bark", (.5, .42, .36)) for a in (0, 1.26, 2.5, 3.77, 5.0)] + [org(ell((0, .06, 0), (.36, .06, .36)), (-.45, -.03, -.45), (.45, .15, .45), .06, 100, "ember", (1, .5, .2))]
@prop((0, 0, 1.7, .9, 0), h=2.8)
def stall(goods=True):
    o = [bx((0, .85, 0), (3.0, .1, 1.3), "planks", WOOD, jit=.01), bx((0, .42, .6), (2.9, .8, .06), "planks", WOOD)] + [bx((sx * 1.5, 1.3, sz * .65), (.1, 2.7 if sz < 0 else 2.3, .1), "planks", DWOOD) for sx in (1, -1) for sz in (1, -1)] + [bx((-1.4 + i * .4, 2.5, 0), (.4, .03, 1.9), "cloth", ((.62, .16, .12) if i % 2 else (.9, .86, .75)), (14, 0, 0), bev=.005) for i in range(8)]
    if not goods: return o
    r = RN(2); return o + pile_(apple_, 9, -1.1, -.8, -.2, .1, .90, r, .082) + pile_(onion_, 9, -.2, .1, -.1, .2, .89, r, .084) + pile_(spud_, 9, -.75, -.4, -.1, .25, .895, r, .098) + gourd_((.75, .90, .1), r, 1.25) + gourd_((1.05, .90, -.15), r) + cabbage_((.45, .90, -.25), r, 1.1)
@prop(circles=((0, 0, .2),), h=2.4)
def scarecrow():
    """somebody's second best coat, and the rest of the haystack"""
    ps, at, _ = sitter("peasant", lambda A: A.P(A.STAND, RA=(-1, .02, 0), RF=(-1, -.05, .05), LA=(1, .02, 0), LF=(1, -.05, .05))); D = np.array([0, .30, 0]); r = RN(17); o = [bx((0, .92, -.02), (.085, 1.94, .085), "planks", DWOOD), bx((0, at["RightArm"][1] + .30, -.02), (1.60, .075, .075), "planks", DWOOD)]
    for p, v in ps:
        if p.mat in ("cloth", "straw"): q = sh(v + D, p.t, "thatch" if p.mat == "straw" else "cloth", np.array((.95, .78, .42)) if p.mat == "straw" else np.array((.30, .35, .37)) if p.v[:, 1].mean() > .75 else p.c * .9, False); q = K.lighten(q, .55) if len(q.t) > 900 else q; q.uvb = q.v; o.append(q)
    for x, y, z, w, t, c in ((.085, 1.42, .165, .085, 9, (.62, .30, .22)), (-.075, 1.13, .215, .10, -14, (.70, .60, .34)), (-.10, 1.52, .13, .06, 20, (.42, .46, .56))): o.append(bx((x, y, z + .008), (w, w * 1.1, .012), "cloth", c, (-6, x * 160, t), bev=.004))
    h = at["Head"] + D + [0, .012, .035]; o.append(org(noise(uni(ell(h, (.112, .135, .122)), cap(h - [0, .10, .02], h - [0, .15, .03], .066, .060), k=.04), .006, 34, 3), h - .24, h + .24, .016, 900, "cloth", (.74, .64, .45))); K2 = (.07, .05, .04)
    o += [org(cap(h + [s * .044 - .018, .03, .112], h + [s * .044 + .018, .002, .114], .0055), h - .2, h + .2, .006, 60, "smooth", K2) for s in (1, -1)] + [org(cap(h + [s * .044 - .018, .002, .114], h + [s * .044 + .018, .03, .112], .0055), h - .2, h + .2, .006, 60, "smooth", K2) for s in (1, -1)] + [org(path([h + [x, -.052 - .9 * x * x * 4, .112 - abs(x) * .28] for x in np.linspace(-.05, .05, 7)], [.0038] * 7), h - .2, h + .2, .005, 120, "smooth", K2)] + [org(cap(h + [x, -.040 - 3.6 * x * x, .114 - abs(x) * .28], h + [x, -.066 - 3.6 * x * x, .112 - abs(x) * .28], .0030), h - .2, h + .2, .005, 30, "smooth", K2) for x in (-.034, -.012, .012, .034)]
    for c, d, n in [(at[a] + D, np.array(k, float), 26) for a, k in (("RightForeArm", (-1, -.3, .05)), ("LeftForeArm", (1, -.3, .05)), ("RightFoot", (0, -1, .1)), ("LeftFoot", (0, -1, .1)))] + [(h - [0, .15, .02], np.array((0, -.5, .8)), 20)]:  # it is coming out of him everywhere
        b = Bunch(int(r.integers(999)))
        for i in range(n): e = U(d + r.normal(size=3) * .30); q = c - d * .10 + r.normal(size=3) * .018; b.petal(q, U(np.cross(e, (.3, .5, .8))), e, 86, r.uniform(.16, .27), .0055, 0, r.uniform(0, .12), np.array((.86, .70, .38)) * r.uniform(.75, 1.15), (0, .5, 1.0), .8)
        o.append(b.piece())
    return o
@prop(circles=((0, 0, .15),), h=5)
def banner_pole():
    """the colours of the Dawn, on a pole"""
    return [org(noise(cap((0, -.2, 0), (0, 4.98, 0), .062, .046), .004, 5), (-.12, -.3, -.12), (.12, 5.1, .12), .055, 110, "planks", DWOOD), sunburst((0, 5.2, 0), .5)] + hang_((0, 4.62, .1), 1.14, 2.62, .24, .055) + [beam_((s * .5, 4.68, .1), (0, 4.93, .03), .014, "leather", (.6, .5, .34), bev=0) for s in (1, -1)]
@prop(circles=((0, 0, 1.6),), h=5)
def pyre(): r = RN(4); return [bx((0, 2.2, 0), (.3, 5.0, .3), "planks", DWOOD, jit=.02), bx((0, .9, 0), (1.6, .16, 1.6), "planks", WOOD, jit=.02)] + [org(noise(cap((np.sin(a) * r.uniform(1.3, 1.8), .06, np.cos(a) * r.uniform(1.3, 1.8)), (np.sin(a + .4) * .25, r.uniform(.7, 1.1), np.cos(a + .4) * .25), r.uniform(.06, .1), .05), .008, 12, i), (-2, -.1, -2), (2, 1.3, 2), .075, 60, "bark", (.8, .68, .55)) for i, a in enumerate(np.linspace(0, 6.283, 26, endpoint=False))]
@prop((0, 0, .9, .5, 0), h=1.8)
def barricade(): return [org(cap((x, .0, .5 * s), (x + .1 * s, 1.5, -.55 * s), .06, .012), (x - .3, -.1, -.8), (x + .3, 1.6, .8), .045, 60, "bark", (.8, .66, .5)) for x in np.linspace(-1.1, 1.1, 6) for s in (1, -1)] + [org(cap((-1.35, .72, 0), (1.35, .72, 0), .07), (-1.5, .6, -.12), (1.5, .85, .12), .05, 60, "bark", (.8, .66, .5))]
@prop(circles=((0, 0, 1.0),), h=1)
def bone_pile():
    r = RN(7); o = []
    for i in range(22): a = r.uniform(0, 6.28); q = r.uniform(0, .85); c = np.array([np.sin(a) * q, .08 + (1 - q) * .32, np.cos(a) * q]); d = U(r.normal(size=3) * [1, .35, 1]) * r.uniform(.15, .27); v, t = longbone(c - d, c + d, .025); o.append(sh(v, t, "bone", np.array((.74, .68, .55)) * r.uniform(.75, 1.05), False))
    return o + [small_skull(np.array([np.sin(a) * .5, .2 + .2 * (i % 2), np.cos(a) * .5]), 1.25, "Hips", a) for i, a in enumerate(np.arange(5) * 1.3)]
@prop(circles=((0, 0, 1.0),), h=4)
def waystone():
    from weapons import crystal
    return [lat([(1.5, -.2), (1.45, .22), (1.2, .3), (1.15, .5), (.001, .52)], "slab", (.5, .5, .56), 10, flat=True), bx((0, 1.9, 0), (.9, 3.0, .55), "slab", (.42, .42, .48), bev=.08, jit=.04, taper=.62), small_skull(np.array([0, 2.35, .22]), 2.3, "Hips"), crystal(np.array([0, 3.75, 0]), .16, .34)] + [bx((s * .72, 1.0, .1), (.22, 1.4, .22), "bone", (.6, .55, .46), (0, 0, s * -16), bev=.06, taper=.3) for s in (1, -1)]
@prop(circles=((0, 0, .9),), h=4)
def shrine(): return [bx((0, .15, 0), (2.0, .6, 2.0), "marble", WHITE, bev=.08), bx((0, .5, 0), (1.5, .3, 1.5), "marble", WHITE, bev=.06), lat([(.3, .6), (.24, .8), (.2, 2.3), (.34, 2.6)], "marble", WHITE, 10), sunburst((0, 3.3, 0), 1.5, "holy", (1, .8, .4)), lat([(.24, 3.05), (.28, 3.3), (.24, 3.55)], "gold", GOLD, 14)]
@prop((0, 0, .55, .4, 0), h=.9)
def chest():
    o = [bx((0, .28, 0), (1.0, .52, .62), "planks", (.55, .4, .3), bev=.02)]; a = np.linspace(0, np.pi, 8); V = np.array([[x, .54 + np.sin(q) * .24, np.cos(q) * .31] for x in (-.5, .5) for q in a]); T = quads(np.array([[i, i + 1, i + 9, i + 8] for i in range(7)])); T = np.concatenate([T, [[0, i + 1, i] for i in range(1, 7)], [[8, 8 + i, 9 + i] for i in range(1, 7)]]); o.append(fixn(sh(V, T, "planks", (.55, .4, .3)), [0, .54, 0])); return o + [bx((x, .42, 0), (.09, .72, .67), "iron", (.4, .36, .3), bev=.01) for x in (-.38, .38)] + [bx((0, .52, .33), (.18, .2, .06), "gold", GOLD)]
@prop(h=1)
def note(): return [bx((0, .62, 0), (.09, 1.3, .09), "planks", DWOOD, (3, 0, -4), jit=.012), bx((0, 1.12, .07), (.5, .62, .035), "planks", WOOD, (-8, 0, 3), jit=.01), bx((.01, 1.13, .1), (.36, .48, .012), "plaster", (1.0, .93, .74), (-8, 0, -4), bev=.004, jit=.008), bx((.01, 1.33, .1), (.03, .03, .05), "iron", IRONC)]
@prop((0, 0, 1.3, .7, 0), h=1.4)
def altar(): return [bx((0, .1, 0), (3.2, .4, 2.0), "slab", (.45, .45, .5), bev=.06), bx((0, .7, 0), (2.2, 1.0, 1.1), "slab", (.42, .42, .47), bev=.05, taper=.92), bx((0, 1.25, 0), (2.7, .2, 1.4), "slab", (.5, .5, .55), bev=.04)] + [small_skull(np.array([x, .75, .56]), 1.5, "Hips") for x in (-.7, 0, .7)] + [lat([(.05, 1.35), (.045, 1.35 + h), (.001, 1.36 + h)], "bone", (.85, .8, .68), 8, (x, 0, z)) for x, z, h in ((-1.1, .3, .3), (-1.0, -.2, .45), (1.1, .25, .4), (.95, -.3, .25))] + [lat([(.022, 1.38 + h), (.03, 1.43 + h), (.001, 1.52 + h)], "soul", (.3, 1, .7), 6, (x, 0, z)) for x, z, h in ((-1.1, .3, .3), (-1.0, -.2, .45), (1.1, .25, .4), (.95, -.3, .25))]
@prop((0, -.5, 1.4, 1.0, 0), h=4)
def bone_throne():
    D = (.34, .33, .37); o = [bx((0, .15, .2), (3.6, .5, 3.0), "slab", D, bev=.08), bx((0, .55, 0), (2.4, .4, 2.0), "slab", D, bev=.06), bx((0, .85, .05), (1.2, .3, 1.1), "slab", D, bev=.05), bx((0, 2.0, -.55), (1.3, 2.4, .3), "slab", D, bev=.06, taper=.8)]; o += [bx((s * .66, 1.2, .05), (.22, .5, 1.1), "bone", (.6, .55, .46), bev=.05) for s in (1, -1)] + [small_skull(np.array([s * .66, 1.55, .6]), 1.3, "Hips") for s in (1, -1)]
    for k in range(9): a = (k - 4) * .24; q = [np.array([np.sin(a) * .5, 1.6, -.72]), np.array([np.sin(a) * 1.25, 2.9, -.95]), np.array([np.sin(a) * 1.7, 4.1 - abs(k - 4) * .22, -.75])]; o.append(org(path(q, [.09, .07, .01]), np.min(q, 0) - .15, np.max(q, 0) + .15, .05, 120, "bone", (.68, .62, .5)))
    return o + [small_skull(np.array([0, 3.2, -.42]), 2.4, "Hips")]
@prop((0, 0, 1.0, 1.0, 0), h=5)
def sun_lens(): return [bx((0, .2, 0), (2.4, .7, 2.4), "stone", (.75, .8, .88), bev=.08), lat([(.4, .5), (.28, .9), (.24, 2.4), (.36, 2.7)], "gold", GOLD, 12), org(lambda p: np.hypot(np.hypot(p[..., 0], p[..., 1] - 3.9) - 1.15, p[..., 2]) - .09, (-1.4, 2.5, -.2), (1.4, 5.3, .2), .065, 700, "gold", GOLD), org(ell((0, 3.9, 0), (1.08, 1.08, .16)), (-1.2, 2.7, -.25), (1.2, 5.1, .25), .11, 400, "holy", (.7, .88, 1))]
def chain_(line, w, mat, col, wire=.2):
    """links along a line, every other one on its edge, each through the next"""
    line = np.array(line, float); d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))]; L = w * 1.7; step = L - 2.4 * wire * w; n = max(2, int(round(d[-1] / step))); V = []; T = []; k = 0
    a = np.linspace(0, 2 * np.pi, 14, endpoint=False); ring = np.stack([np.cos(a) * w / 2, np.sin(a) * w / 2 + np.sign(np.sin(a).round(6)) * (L - w) / 2], 1); out = np.stack([np.cos(a), np.sin(a)], 1); b = np.linspace(0, 2 * np.pi, 6, endpoint=False)
    for i in range(n):
        at = (i + .5) / n * d[-1]; c = np.array([np.interp(at, d, line[:, j]) for j in range(3)]); e = np.array([np.interp(min(at + .02, d[-1]), d, line[:, j]) - np.interp(max(at - .02, 0), d, line[:, j]) for j in range(3)]); e /= np.linalg.norm(e)
        s = np.cross(e, (0, 0, 1.0)); s /= np.linalg.norm(s) + 1e-9; f = np.cross(s, e); s, f = (s, f) if i % 2 else (f, s); r = w * wire / 2 * 1.15
        q = c + (ring[:, None, 0:1] - out[:, None, 0:1] * r + out[:, None, 0:1] * np.cos(b)[None, :, None] * r) * s + (ring[:, None, 1:2] - out[:, None, 1:2] * r + out[:, None, 1:2] * np.cos(b)[None, :, None] * r) * e + np.sin(b)[None, :, None] * r * f; V.append(q.reshape(-1, 3))
        g = np.arange(84).reshape(14, 6); A, B_, C, D = g, np.roll(g, -1, 0), np.roll(np.roll(g, -1, 0), -1, 1), np.roll(g, -1, 1); t = np.concatenate([np.stack([A, B_, C], -1).reshape(-1, 3), np.stack([A, C, D], -1).reshape(-1, 3)])
        m = q.reshape(-1, 3); h = np.cross(m[t[:, 1]] - m[t[:, 0]], m[t[:, 2]] - m[t[:, 0]]); near = c + ((m[t].mean(1) - c) @ e)[:, None].clip(-(L - w) / 2, (L - w) / 2) * e; z = m[t].mean(1) - near; z -= z / np.linalg.norm(z, axis=1, keepdims=True) * (w / 2 - r); t = t if (h * z).sum() > 0 else t[:, ::-1]; T.append(t + k); k += 84
    return [sh(np.concatenate(V), np.concatenate(T), mat, col, False)]
def lying_(name, k, at, mat, col, keep=.4, trim=None, gown=False):
    """carved on the lid, on their back, with their hands folded. at: the middle of the lid"""
    ps, J, _ = sitter(name, lambda A: A.P(A.STAND, RA=(-.36, -.90, .10), RF=(.84, .26, .34), LA=(.36, -.90, .10), LF=(-.84, .40, .40), spine=(0, 0, 0), pitch=(24, 24))); o = []; hip = J["Hips"][1]; h = max(v[:, 1].max() for p, v in ps)
    for p, v in ps:
        if p.mat == "eye" or gown and p.mat == "leather": continue
        v = v.copy(); d = np.clip((hip + .06 - v[:, 1]) / .25, 0, 1) * (p.mat in ("cloth", "cape", "fur")); v[:, 2] = (lambda e: v[:, 2] * (1 - .66 * d) * (1 - e) - .10 * e)(d * np.clip(1 - v[:, 1] / .24, 0, 1) ** 2) if gown else np.where(v[:, 2] > .19, .19 + (v[:, 2] - .19) * (1 - .88 * d) - .11 * d * np.exp(-(v[:, 0] / .075) ** 2), v[:, 2])  # cloth lies where they do
        w = np.stack([v[:, 0], v[:, 2] + .085, h / 2 - v[:, 1]], 1) * k + at; w[:, 1] = np.maximum(w[:, 1], at[1] - .01); g = trim and p.mat == "metal"; q = sh(w, p.t, trim[0] if g else mat, trim[1] if g else col, False); q = K.lighten(q, keep) if len(q.t) > 300 else q; q.uvb = q.v; o.append(q)
    return o
def quartz_(c, d, L, w, mat, col, r):
    """one crystal: six sides, no two alike, and a point that is not in the middle"""
    c, d = np.array(c, float), U(np.array(d, float)); a = U(np.cross(d, (.31, .2, .93))); b = np.cross(d, a); g = np.arange(6) * 1.0472 + r.uniform(-.16, .16, 6) + r.uniform(0, 1); k = w * r.uniform(.78, 1.12, 6); ring = lambda m, t: c + (np.outer(np.cos(g) * k, a) + np.outer(np.sin(g) * k, b)) * m + np.outer(t, d)
    V = np.vstack([ring(1.0, np.zeros(6)), ring(.90, L * r.uniform(.60, .86, 6)), c + d * L + (a * r.normal() + b * r.normal()) * w * .22]); q = np.arange(6); e = (q + 1) % 6; T = np.concatenate([np.stack([q, e, e + 6], 1), np.stack([q, e + 6, q + 6], 1), np.stack([q + 6, e + 6, np.full(6, 12)], 1)])
    h = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]); T = T if (h * (V[T].mean(1) - c - d * L * .4)).sum() > 0 else T[:, ::-1]; return sh(V, T, mat, np.clip(np.array(col) * np.r_[np.full(6, .62), r.uniform(.92, 1.08, 6), 1.22][:, None], 0, 1))
def cluster_(r, mat, col, big, small, at=(0, 0, 0), lean=.55):
    """big: angle, how far out, how tall, how thick. And a litter of small ones round the foot of them"""
    o = [quartz_(np.array(at) + [np.sin(a) * d, -.06 * L, np.cos(a) * d], (np.sin(a) * lean * d + r.normal() * .06, 1, np.cos(a) * lean * d + r.normal() * .06), L, w, mat, np.array(col) * r.uniform(.8, 1.1), r) for a, d, L, w in big]; R_ = max(d + w for _, d, _, w in big)
    for i in range(small): a = i * 2.4 + r.uniform(-.4, .4); d = R_ * r.uniform(.55, 1.12); L = R_ * r.uniform(.22, .5); o.append(quartz_(np.array(at) + [np.sin(a) * d, -.04, np.cos(a) * d], (np.sin(a) * r.uniform(.3, 1.0), 1, np.cos(a) * r.uniform(.3, 1.0)), L, L * r.uniform(.16, .26), mat, np.array(col) * r.uniform(.7, 1.12), r))
    return o
def icicle_(top, tip, w, col, r, n=7):
    top, tip = np.array(top, float), np.array(tip, float); t = np.array((0, .12, .34, .58, .80)); k = w * np.array((1.35, .92, .66, .42, .22)); g = np.arange(n) * 6.2832 / n; V = [top + (tip - top) * a + np.array([r.normal(), 0, r.normal()]) * w * .10 * (a > 0) + np.stack([np.cos(g), 0 * g, np.sin(g) * .8], 1) * q * r.uniform(.86, 1.14, (n, 1)) for a, q in zip(t, k)]
    q = np.arange(n); e = (q + 1) % n; T = [np.concatenate([np.stack([q + i * n, e + i * n, e + i * n + n], 1), np.stack([q + i * n, e + i * n + n, q + i * n + n], 1)]) for i in range(4)] + [np.stack([q + 4 * n, e + 4 * n, np.full(n, 5 * n)], 1)]; V = np.vstack(V + [tip]); return fixn(sh(V, np.concatenate(T), "slab", np.clip(np.array(col) * np.r_[np.repeat((.8, .92, 1, 1.05, 1.1), n), 1.15][:, None], 0, 1.3), False), (top + tip) / 2)
def sitter(name, pose):
    """somebody out of the story, holding still for the carver: their pieces, where every corner of them is, and where each joint is"""
    import characters as C, anim as A
    C.CARVED = True; b, J, ps = C.CAST[name](); C.CARVED = False; ps = K.fit(ps, b); loc, pos = A.solve(pose(A)); PJ, _, W = A.fk(loc, pos); o = []
    for p in ps:
        v = np.zeros_like(p.v)
        for i in range(len(K.NAMES)):
            w = p.w[:, i:i + 1]
            if w.max() > 0: v += w * (W[i].apply(p.v - J[0][i]) + PJ[i])
        o.append((p, v))
    return o, {n: PJ[i] for i, n in enumerate(K.NAMES)}, {n: W[i] for i, n in enumerate(K.NAMES)}
@prop((0, 0, 1.0, 1.0, 0), h=7)
def statue():
    o = [bx((0, .6, 0), (2.0, 1.6, 2.0), "marble", WHITE, bev=.08), bx((0, 1.5, 0), (1.7, .25, 1.7), "marble", WHITE, bev=.05)]
    for p, v in sitter("knight", lambda A: A.P(A.REL if hasattr(A, "REL") else A.STAND, RA=(-.25, -.85, .5), RF=(.45, -.2, .85), LA=(.25, -.85, .5), LF=(-.45, -.2, .85), head=(16, 0, 0)))[0]:
        q = sh(v * 1.9 + [0, 1.6, 0], p.t, "smooth", (.9, .88, .82), False); q = K.lighten(q, .4) if len(q.t) > 500 else q; q.uvb = q.v; q.flat = False; o.append(q)
    return o + [bx((0, 2.9, .82), (.1, 2.5, .16), "smooth", (.9, .88, .82), bev=.03), bx((0, 4.0, .82), (.8, .12, .14), "smooth", (.9, .88, .82), bev=.03)]
@prop((0, 0, 1.0, 1.0, 0), h=5)
def bell_frame(): return [bx((s * 1.2, 1.9, 0), (.22, 4.2, .22), "planks", DWOOD, jit=.015) for s in (1, -1)] + [bx((0, 3.9, 0), (3.0, .25, .25), "planks", DWOOD), lat([(.5, 2.5), (.44, 2.65), (.32, 3.0), (.26, 3.4), (.001, 3.55)], "gold", (.6, .45, .22), 18), org(sph((0, 2.55, 0), .09), (-.12, 2.4, -.12), (.12, 2.7, .12), .05, 60, "iron", IRONC)] + [rot_all([p], 90)[0] for p in gable(1.4, 3.0, 4.0, .7, "shingle", ROOF, .2, .08, .02)]
@prop(circles=((0, 0, .5),), h=3)
def gibbet(): return [bx((0, 2.2, 0), (.22, 5, .22), "planks", DWOOD, jit=.02), bx((.7, 4.4, 0), (1.7, .18, .18), "planks", DWOOD), bx((.4, 3.9, 0), (1.1, .12, .12), "planks", DWOOD, (0, 0, 45))] + [org(cap((1.3, 4.35, 0), (1.3, 3.5, 0), .015), (1.2, 3.4, -.1), (1.4, 4.4, .1), .02, 40, "iron", IRONC)] + [lat([(r, y), (r + .02, y + .03), (r, y + .06)], "iron", IRONC, 12, (1.3, 0, 0)) for r, y in ((.1, 3.45), (.34, 3.0), (.36, 2.4), (.3, 1.8))] + [org(path([(1.3 + np.sin(a) * .1, 3.48, np.cos(a) * .1), (1.3 + np.sin(a) * .35, 3.0, np.cos(a) * .35), (1.3 + np.sin(a) * .37, 2.4, np.cos(a) * .37), (1.3 + np.sin(a) * .31, 1.82, np.cos(a) * .31)], [.018] * 4), (.8, 1.7, -.5), (1.8, 3.6, .5), .026, 60, "iron", IRONC) for a in np.arange(6) * 1.047] + [small_skull(np.array([1.3, 2.95, .05]), 1.1, "Hips")]
def vertebra(at_, s, turn, seed):
    """one bone of a back: a waisted drum with a rim at each end, an arch over the cord, a blade leaning back and a wing to each side"""
    f = uni(ell((0, 0, .42), (.63, .57, .17)), ell((0, 0, -.42), (.63, .57, .17)), ell((0, -.02, 0), (.47, .43, .62)), k=.13)
    arch = [cap((q * .33, .38, -.05), (q * .27, .84, -.12), .15, .13) for q in (1, -1)] + [cap((q * .27, .84, -.12), (0, 1.06, -.2), .13, .14) for q in (1, -1)] + [ell((q * .31, .86, z), (.16, .13, .2)) for q in (1, -1) for z in (.34, -.5)]
    wing = [path([(q * .3, .62, -.08), (q * .78, .74, -.2), (q * 1.22, .8, -.42)], [.19, .13, .11]) for q in (1, -1)] + [ell((q * 1.27, .8, -.44), (.17, .14, .16)) for q in (1, -1)]
    f = uni(f, *arch, *wing, cap((0, 1.02, -.24), (0, 1.62, -.66), .17, .12), ell((0, 1.42, -.56), (.1, .62, .27), rotm((-34, 0, 0))), ell((0, 1.86, -.86), (.13, .15, .22), rotm((-34, 0, 0))), k=.12)
    p = org(noise(f, .022, 5, seed), (-1.6, -.75, -1.4), (1.6, 2.3, .8), .065, 680, "bone", (.7, .65, .54)); p.v = p.v * s @ rotm(turn).T + np.array(at_); p.uvb = p.v; return p
@prop((-6, 0, 1.2, 2.2, 0), (6, 0, 1.2, 2.2, 0), h=9)
def titan_ribs(): return [setattr(p, "large", True) or p for p in ribs_()]
def ribs_():
    o = []
    for i in range(6):
        z = (i - 2.5) * 2.6; s0 = 1 - abs(i - 2) * .1
        for s in (1, -1): q = [np.array([s * 6.2 * s0 * np.sin(t) ** .8, 9.2 * s0 * (1 - np.cos(t)) / 2 - .6, z + np.sin(t * 2) * .5]) for t in np.linspace(.25, 2.75 if i != 3 or s > 0 else 1.6, 8)]; o.append(org(noise(path(q, [.42, .4, .38, .35, .31, .26, .2, .1]), .035, 3, i), np.min(q, 0) - .6, np.max(q, 0) + .6, .17, 420, "bone", (.7, .65, .54)))
    return o + [vertebra((0, 8.6 - abs(i - 6) * .16, (i - 6) * 1.35), 1.06 - .012 * abs(i - 6), (np.degrees(np.arctan(.16 / 1.35)) * np.sign(i - 6) + RN(i).uniform(-4, 4), RN(i + 40).uniform(-5, 5), RN(i + 80).uniform(-5, 5)), i) for i in range(13)]
@prop(circles=((0, 0, 3.2),), h=6)
def titan_skull(): p = small_skull(np.array([0, 2.6, 0]), 34, "Hips", 0, (.72, .67, .55)); (v, t), (jv, jt) = sdf.skull(.003, 3200); p.v, p.t = v * 34 + [0, 2.4, 0], t; p.w = np.tile(B0, (len(v), 1)); p.c = np.tile((.72, .67, .55), (len(v), 1)); M = rotm((-14, 0, 9)); p.v = (p.v - [0, 2.4, 0]) @ M.T + [0, 2.4, 0]; p.large = True; return [p]


# ------------------------------------------------------------------ nature
def trunk(q, r, mat="bark", col=(1, .95, .9), res=.09, tris=260, amp=.02, seed=0): q = [np.array(a, float) for a in q]; return org(noise(path(q, r), amp, 7, seed), np.min(q, 0) - max(r) * 1.6, np.max(q, 0) + max(r) * 1.6, max(res, min(r) * .8), tris, mat, col)
def cards(C, D, S, mat, col, r, up=.0):
    """leaf quads: centres, facing-ish directions, sizes"""
    V, U_, T, Cc = [], [], [], []
    for i, (c, d, s) in enumerate(zip(C, D, S)):
        d = U(d); x = U(np.cross(d, r.normal(size=3))) * s; y = np.cross(d, x); b = len(V) ; V += [c - x - y, c + x - y, c + x + y, c - x + y]; U_ += [[0, 1], [1, 1], [1, 0], [0, 0]]; T += [[b, b + 1, b + 2], [b, b + 2, b + 3]]; k = r.uniform(.75, 1.2); Cc += [np.array(col) * k] * 4
    p = Piece(np.array(V), np.array(T), B0, mat, np.clip(Cc, 0, 1)); p.uv = np.array(U_, float); p.flat = False; return p
def pine(h, seed, snow=False):
    r = RN(seed); o = [trunk([(0, -.4, 0), (r.normal() * .1, h * .5, r.normal() * .1), (0, h * .97, 0)], [h * .024 + .06, h * .016 + .03, .02], seed=seed)]; V, U_, T, C_ = [], [], [], []; n = int(h * 1.7); N_ = []
    for i in range(n):
        t = i / (n - 1); y = h * (.16 + .82 * t); L = (h * .24) * (1 - t) ** .82 + .25; k = max(5, int(9 - 4 * t)); a0 = r.uniform(0, 6.28)
        for j in range(k):
            a = a0 + j / k * 6.283 + r.normal() * .12; l = L * r.uniform(.60, 1.16); d = np.array([np.sin(a), 0, np.cos(a)]); s = np.array([np.cos(a), 0, -np.sin(a)]); w = l * r.uniform(.29, .37); dr = l * r.uniform(.20, .56); yb = y + r.uniform(-.5, .5) * h * .82 / n * 1.1; lean = s * l * r.uniform(-.12, .12); p0 = np.array([0, yb, 0]); p1 = d * l * .55 + [0, yb - dr * .32, 0] + lean * .5; p2 = d * l + [0, yb - dr, 0] + lean; b = len(V)
            V += [p0 - s * w * .25, p0 + s * w * .25, p1 - s * w + [0, -.12 * l, 0], p1 + [0, .05 * l, 0], p1 + s * w + [0, -.12 * l, 0], p2 - s * w * .5 + [0, -.05, 0], p2 + s * w * .5 + [0, -.05, 0]]; U_ += [[.38, 0], [.62, 0], [0, .55], [.5, .55], [1, .55], [.2, 1], [.8, 1]]; T += [[b, b + 3, b + 2], [b, b + 1, b + 3], [b + 1, b + 4, b + 3], [b + 2, b + 3, b + 5], [b + 3, b + 6, b + 5], [b + 3, b + 4, b + 6]]; q = r.uniform(.8, 1.15); c = np.array((.62, .8, .6)) * q; C_ += [c * .55, c * .55, c * .9, c, c * .9, c * 1.15, c * 1.15]; N_ += [U(d + [0, .9, 0])] * 7
    p = Piece(np.array(V), np.array(T), B0, "needle_snow" if snow else "needle", np.clip(C_, 0, 1)); p.uv = np.array(U_); p.flat = False; p.n = np.array(N_); return o + [p]
for i, h in enumerate((13, 9, 17)): (lambda i, h: P.__setitem__(f"pine{i}", lambda: pine(h, i + 2)))(i, h); FOOT[f"pine{i}"] = {"boxes": [], "circles": [[0, 0, .45]], "h": 9}
for i, h in enumerate((12, 8)): (lambda i, h: P.__setitem__(f"snowpine{i}", lambda: pine(h, i + 12, True)))(i, h); FOOT[f"snowpine{i}"] = {"boxes": [], "circles": [[0, 0, .45]], "h": 9}
def branchy(seed, h, depth=3, spread=.8, thick=.05, leaf=None, lcol=(.5, .6, .3), twist=.35):
    r = RN(seed); o = []; tips = []
    def grow(p, d, L, R, k):
        q = [p]; n = 4
        for i in range(n): d = U(d + r.normal(size=3) * twist * [1, .5, 1] + [0, .08 if leaf else -.02, 0]); q.append(q[-1] + d * L / n)
        o.append(trunk(q, list(np.linspace(R, R * .55, n + 1)), res=max(.05, R * .55), tris=max(36, int(230 * R / (h * thick))), amp=R * .12, seed=int(r.integers(1e6)), col=(1, .95, .9) if leaf else (.72, .69, .7)))
        if k == 0: tips.append((q[-1], d)); tips.append((q[-2], d)); return
        for j in range(r.integers(2, 4)):
            a = r.uniform(0, 6.283); nd = U(d * (1 - spread * .4) + np.array([np.sin(a), r.uniform(-.1, .5), np.cos(a)]) * spread); i = r.integers(2, n + 1); grow(q[i], nd, L * r.uniform(.6, .8), R * (.55 if i == n else .45), k - 1)
    grow(np.array([0, -.4, 0]), np.array([0, 1, 0.]), h * .5, h * thick, depth)
    if leaf:
        C, D, S = [], [], []; cc = np.mean([t[0] for t in tips], 0); b = Bunch(seed)
        for p, d in tips:
            for _ in range(leaf):
                q = r.normal(size=3) * h * .075; e = np.linalg.norm(q); q = p + q * min(1, .135 * h / e)  # none of them hangs in the air: it is never far from its twig, and those that stand out have one of their own
                if e > .085 * h: b.stalk([p, p * .5 + q * .5 + [0, .012 * h, 0], q], .0022 * h, .0009 * h, (.22, .18, .13), 3)
                C.append(q); D.append(r.normal(size=3)); S.append(r.uniform(.6, 1.0) * h * .07)
        p = cards(C, D, S, "leaf", lcol, r); p.n = np.repeat(np.array([U(np.array(c) - cc + [0, h * .12, 0]) for c in C]), 4, 0); o += [p, b.piece()]
    return o
for i, (s, h) in enumerate(((21, 9), (33, 7), (45, 11))): (lambda i, s, h: P.__setitem__(f"deadtree{i}", lambda: branchy(s, h, 3, .95, .042)))(i, s, h); FOOT[f"deadtree{i}"] = {"boxes": [], "circles": [[0, 0, .5]], "h": 7}
for i, (s, h) in enumerate(((51, 10), (62, 8))): (lambda i, s, h: P.__setitem__(f"oak{i}", lambda: branchy(s, h, 3, .8, .05, 13, (.5, .6, .3), .2)))(i, s, h); FOOT[f"oak{i}"] = {"boxes": [], "circles": [[0, 0, .5]], "h": 7}
def rock_(seed, s, el=(1, .7, .9)):
    r = RN(seed); f = ell((0, 0, 0), np.array(el) * s)
    for _ in range(9): n = U(r.normal(size=3)); d = r.uniform(.62, .86) * s * np.linalg.norm(n * el); g = f; f = (lambda g, n, d: lambda p: np.maximum(g(p), p @ n - d))(g, n, d)
    return [org(noise(f, s * .035, 3.2 / s, seed), np.array(el) * -s * 1.15, np.array(el) * s * 1.15, s * .1, 260, "rock", (1, 1, 1))]
for i, (s, el) in enumerate(((.7, (1, .7, .9)), (1.5, (1, .8, .85)), (2.8, (1.1, .9, .8)), (5.5, (1, 1.25, .85)))): (lambda i, s, el: P.__setitem__(f"rock{i}", lambda: rock_(i + 5, s, el)))(i, s, el); FOOT[f"rock{i}"] = {"boxes": [], "circles": [[0, 0, s * .85]] if i else [], "h": s}
@prop(circles=((0, 0, .8),), h=5)
def standing_stone(): return [bx((0, 2.0, 0), (1.3, 5, .8), "rock", (.95, .95, 1), (3, 0, -3), bev=.22, jit=.16, seed=8, taper=.7)]
@prop(h=1)
def bush(far=False):
    """three rounded heads of leaves grown into one, on a few stems. From far off, a third of the leaves, larger"""
    r = RN(3); n = 108; H = np.array([(0, .50, 0, .56, .44), (.38, .36, .16, .40, .32), (-.32, .38, -.20, .42, .34)]); w = H[r.choice(3, n, p=(.48, .26, .26))]; d = r.normal(size=(n, 3)); d /= np.linalg.norm(d, axis=1, keepdims=True); d[:, 1] = np.abs(d[:, 1]) * 1.1 - .25; k = r.uniform(.30, 1.0, (n, 1)) ** .45
    C = w[:, :3] + d * k * w[:, [3, 4, 3]]; C[:, 1] = np.maximum(C[:, 1], .10); p = cards(C, d + r.normal(size=(n, 3)) * .55, r.uniform(.15, .235, n), "leaf", (.42, .52, .28), r); p.n = np.repeat(np.array([U(c * [1, .9, 1] + [0, .1, 0]) for c in C]), 4, 0); p.c = np.clip(p.c * np.repeat(.62 + .42 * k * np.clip(.55 + C[:, 1:2] * .75, .5, 1.1), 4, 0), 0, 1)
    if far: q = np.arange(0, n, 3); v = p.v.reshape(-1, 4, 3)[q]; c = v.mean(1, keepdims=True); p.v = (c + (v - c) * 1.62).reshape(-1, 3); p.c = p.c.reshape(-1, 4, 3)[q].reshape(-1, 3); p.n = p.n.reshape(-1, 4, 3)[q].reshape(-1, 3); p.uv = p.uv.reshape(-1, 4, 2)[q].reshape(-1, 2); m = len(p.v); p.t = p.t[:len(q) * 2]; p.w = p.w[:m]; return [p]
    b = Bunch(3)
    for i in range(7): a = i * 2.4; e = np.array([np.sin(a) * .34, r.uniform(.34, .60), np.cos(a) * .34]); b.stalk([(np.sin(a) * .05, -.05, np.cos(a) * .05), e * [.45, .55, .45], e], .017, .006, (.30, .24, .16), 5)
    return [p, b.piece()]
@prop(h=1)
def fern(far=False):
    """nine fronds and everything that grows along them. From far off, nine straps with a picture of it"""
    r = RN(5); F = [(j / 9 * 6.283 + r.normal() * .2, r.uniform(.6, .9)) for j in range(9)]
    if far:
        V, U_, T, C_, N_ = [], [], [], [], []
        for a, L in F:
            d = np.array([np.sin(a), 0, np.cos(a)]); s = np.array([np.cos(a), 0, -np.sin(a)]); b = len(V)
            for i in range(4): t = i / 3; p = d * L * t + [0, .5 * np.sin(t * 2.2), 0]; V += [p - s * .15, p + s * .15]; U_ += [[0, t], [1, t]]; C_ += [(.4 + .15 * t, .55 + .15 * t, .3)] * 2; N_ += [U(d * .4 + [0, 1, 0])] * 2
            for i in range(3): k = b + i * 2; T += [[k, k + 1, k + 3], [k, k + 3, k + 2]]
        p = Piece(np.array(V), np.array(T), B0, "needle", np.array(C_)); p.uv = np.array(U_, float); p.flat = False; p.n = np.array(N_); return [p]
    b = Bunch(5); q = b.r
    for a, L in F:
        d = np.array([np.sin(a), 0, np.cos(a)]); s = np.array([np.cos(a), 0, -np.sin(a)]); L *= 1.06; at = lambda t: d * L * t + np.array([0, .5 * np.sin(t * 2.2), 0]); g = np.array((.17, .29, .12)) * q.uniform(.8, 1.2); b.beat = q.random(); b.free = L * .40; b.stalk([at(t) for t in np.linspace(0, 1, 6)], .009, .003, (.24, .26, .12), 3)
        for i in range(15):
            t = .13 + .86 * i / 14; e = U(at(t + .02) - at(t - .02)); up = U(np.cross(e, s)); up = up if up[1] > 0 else -up; b.free = L * .40 * t * t; w = .185 * np.sin(np.pi * (t * .80 + .17)) + .012
            for k in (1, -1): b.petal(at(t), U(s * k + e * .52), up, 7 + q.normal() * 5, w * q.uniform(.92, 1.06), w * .115 + .004, 0, .26, g * (.86 + .34 * t) * q.uniform(.9, 1.1), (0, .4, 1.0), .7)
    return [b.piece()]
@prop(h=1)
def mushrooms(): r = RN(6); o = []; [o.extend([lat([(.03 * s, 0), (.022 * s, .2 * s), (.02 * s, .24 * s)], "bone", (.75, .72, .65), 7, (x, 0, z)), lat([(.001, .22 * s), (.12 * s, .21 * s), (.1 * s, .27 * s), (.05 * s, .32 * s), (.001, .335 * s)], "soulcap", (.3, 1, .7), 9, (x, 0, z))]) for x, z, s in ((0, 0, 1.4), (.22, .1, .9), (-.15, .18, 1.0), (.05, -.2, .7), (-.24, -.1, .6))]; return o


def cone_tree(h, w, col, n=3, y0=.14):
    o = [lat([(h * .02 + .05, -.3), (h * .012 + .03, h * .3)], "bark", (.7, .65, .6), 5)]
    for i in range(n): a = y0 + i * (1 - y0) / n * .86; o.append(lat([(w * h * (1 - i / n * .78), h * a), (w * h * (1 - i / n * .78) * .45, h * (a + .2)), (.001, h * min(1, a + (1 - y0) / n * 1.55))], "far", np.array(col) * (.85 + .1 * i), 7))
    return o
for n_, h_, w_, c_ in (("pine0_far", 13, .2, (.13, .19, .12)), ("pine1_far", 9, .22, (.13, .19, .12)), ("pine2_far", 17, .19, (.13, .19, .12)), ("snowpine0_far", 12, .2, (.55, .62, .68)), ("snowpine1_far", 8, .22, (.55, .62, .68))): (lambda n, h, w, c: P.__setitem__(n, lambda: cone_tree(h, w, c)))(n_, h_, w_, c_)
def thinned(name, every=4, grow=1.95, boughs=7):
    """the same tree from a long way off: its own trunk and largest boughs, and one leaf in four, larger"""
    ps = P[name](); L = [p for p in ps if p.mat == "leaf"][0]; W = sorted((p for p in ps if p.mat == "bark"), key=lambda p: -len(p.t))[:boughs]; out = []
    for i, p in enumerate(W): out.append(K.lighten(p, max(12, 40 - i * 7) / len(p.t), 0))
    q = np.argsort(RN(5).random(len(L.v) // 4))[::every]; v = L.v.reshape(-1, 4, 3)[q]; c = v.mean(1, keepdims=True); L.v = (c + (v - c) * grow).reshape(-1, 3); L.c = L.c.reshape(-1, 4, 3)[q].reshape(-1, 3); L.n = L.n.reshape(-1, 4, 3)[q].reshape(-1, 3); L.uv = L.uv.reshape(-1, 4, 2)[q].reshape(-1, 2); L.w = np.tile(B0, (len(L.v), 1)); L.t = np.concatenate([[[k * 4, k * 4 + 1, k * 4 + 2], [k * 4, k * 4 + 2, k * 4 + 3]] for k in range(len(q))]); return out + [L]
for n_ in ("oak0", "oak1"): (lambda n: P.__setitem__(n + "_far", lambda: thinned(n)))(n_)


# ---- the necropolis: black stone, bone, and a green that is nobody's favourite colour
BLK, BLK2, BN, PALE = (.27, .27, .31), (.35, .34, .39), (.74, .68, .54), (.35, 1., .7)
def pb(c, s, mat, col, rot=None, bev=0):
    """a plain twelve-triangle box, for books and cut marks"""
    h = np.array(s, float) / 2; V = np.array([[x, y, z] for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]) * h; T = np.array([[0, 1, 3], [0, 3, 2], [4, 6, 7], [4, 7, 5], [0, 4, 5], [0, 5, 1], [2, 3, 7], [2, 7, 6], [0, 2, 6], [0, 6, 4], [1, 5, 7], [1, 7, 3]])
    p = Piece(V, T, B0, mat, col); p.flat = True; p.uvb = V + np.array(c) * .37
    if rot is not None: p.v = p.v @ rotm(rot).T
    p.v = p.v + np.array(c, float); return fixn(p, c)
def tusk(pts, r, col=BN, tris=170): q = np.array(pts, float); n = len(q); return org(path(list(q), list(np.linspace(r, r * .12, n))), q.min(0) - r * 1.6, q.max(0) + r * 1.6, max(.028, r * .5), tris, "bone", col)
def flame(c, r, h, seed=0): f = lambda p: noise(uni(ell(np.array(c) + (0, h * .18, 0), (r, h * .3, r)), cap(np.array(c) + (0, h * .2, 0), np.array(c) + (r * .2, h, 0), r * .62, r * .06), k=r * .5), r * .22, 5 / r * .4, seed)(p); return org(f, np.array(c) - (r * 1.5, h * .3, r * 1.5), np.array(c) + (r * 1.5, h * 1.12, r * 1.5), r * .3, 170, "soul", PALE)
def runes(h, w, z, seed, y0=.6):
    """cut marks that glow, up the face of a stone"""
    r = RN(seed); o = []
    for i in range(int((h - y0) / .5)): y = y0 + i * .5; o += [pb((r.uniform(-.2, .2) * w, y + r.uniform(-.05, .05), z(y)), (w * r.uniform(.25, .6), .045, .04), "soul", PALE, (0, 0, r.choice([0, 0, 35, -35, 90])), bev=.004), pb((r.uniform(-.2, .2) * w, y + .17, z(y + .17)), (.05, .24, .04), "soul", PALE, (0, 0, r.uniform(-20, 20)), bev=.004)]
    return o
def skulls(n, r, y, k=1.2, a0=0.): return [small_skull(np.array([np.sin(a) * r, y, np.cos(a) * r]), k, "Hips", a) for a in a0 + np.arange(n) * 2 * np.pi / n]
@prop(circles=((0, 0, .4),), h=2)
def soul_brazier(): return blaze((0, 1.28, 0), .42, 1.2, 3, 1.0) + [lat([(.05, .9), (.2, 1.0), (.42, 1.22), (.46, 1.36), (.41, 1.36), (.3, 1.2), (.001, 1.16)], "iron", IRONC, 12), flame((0, 1.24, 0), .27, .85, 3)] + [tusk([(np.sin(a) * .1, 1.02, np.cos(a) * .1), (np.sin(a) * .3, .6, np.cos(a) * .3), (np.sin(a) * .24, .25, np.cos(a) * .24), (np.sin(a) * .52, -.05, np.cos(a) * .52)], .055, tris=110) for a in (0, 2.09, 4.19)] + [small_skull(np.array([0, .84, .12]), 1.05, "Hips", 0)]
@prop(circles=((0, 0, .2),), h=4)
def grave_banner():
    r = RN(4); V = []; n, m = 12, 9
    for i in range(n):
        for u in np.linspace(-1, 1, m): t = i / (n - 1); V.append([u * .52, 3.7 - t * (2.3 - .7 * abs(np.sin(u * 7)) * r.uniform(.4, 1) * (t > .6)), .1 + .07 * np.sin(t * 4.6 + u * 2.2) * t])
    v, t = solid(np.array(V), quads(grid(n, m, False)), .012)
    return [tusk([(0, -.2, 0), (.03, 1.4, .02), (-.03, 2.8, 0), (0, 4.3, 0)], .07), org(cap((-.62, 3.72, .05), (.62, 3.72, .05), .045), (-.7, 3.6, -.05), (.7, 3.84, .15), .04, 90, "bone", BN), sh(v, t, "cloth", (.045, .09, .075), False), small_skull(np.array([0, 4.15, .06]), 1.5, "Hips"), bx((0, 2.95, .19), (.07, .62, .02), "soul", PALE, bev=.004), bx((0, 3.08, .19), (.36, .07, .02), "soul", PALE, bev=.004), bx((0, 2.62, .2), (.22, .06, .02), "soul", PALE, bev=.004)]
@prop(circles=((0, 0, .62),), h=5)
def obelisk(): return [bx((0, .15, 0), (1.5, .5, 1.5), "slab", BLK2, bev=.08, jit=.02), bx((0, 2.3, 0), (.98, 4.0, .98), "slab", BLK, bev=.05, taper=.62, jit=.015, seed=2), bx((0, 4.55, 0), (.62, .55, .62), "slab", BLK, bev=.03, taper=.05)] + runes(3.9, .7, lambda y: .5 - (y - .3) * .047, 7) + rot_all(runes(3.6, .7, lambda y: .5 - (y - .3) * .047, 12), 180) + [small_skull(np.array([0, .55, .56]), 1.3, "Hips")]
@prop(circles=((0, 0, 1.9),), h=4)
def soul_well():
    from weapons import crystal
    o = [lat([(2.35, -.2), (2.3, .28), (1.9, .34), (1.86, .95), (1.98, 1.06), (1.95, 1.18), (1.5, 1.18), (1.46, .7)], "slab", BLK2, 16, flat=True), lat([(1.48, .92), (.8, .97), (.001, .94)], "soul", PALE, 16)] + skulls(8, 1.86, .74, 1.45, .39)
    for a in np.arange(4) * np.pi / 2 + np.pi / 4: u = np.array([np.sin(a), 0, np.cos(a)]); o.append(tusk([u * 2.1 + (0, 0, 0), u * 2.6 + (0, 1.3, 0), u * 2.3 + (0, 2.7, 0), u * 1.2 + (0, 3.7, 0), u * .35 + (0, 3.8, 0)], .2, tris=240))
    q = crystal(np.array([0, 2.35, 0]), .3, .75); q.mat = "soul"; q.uvb = q.v; q.flat = True; return o + [q]
@prop(circles=((0, 0, 2.1),), h=3)
def charnel_pit():
    r = RN(11); o = [bx((np.sin(a) * 2.2, .22 + r.uniform(-.05, .1), np.cos(a) * 2.2), (1.02, .8, .62), "slab", np.array(BLK2) * r.uniform(.8, 1.15), (r.normal() * 4, np.degrees(a), r.normal() * 4), bev=.08, jit=.03, seed=i) for i, a in enumerate(np.arange(14) * 2 * np.pi / 14)] + [lat([(2.05, .25), (1.2, .55), (.001, .8)], "slab", (.16, .13, .11), 14)]
    for i in range(34): a = r.uniform(0, 6.28); q = r.uniform(0, 1.8); c = np.array([np.sin(a) * q, .84 - q * .24, np.cos(a) * q]); d = U(r.normal(size=3) * [1, .45, 1]) * r.uniform(.22, .4); v, t = longbone(c - d, c + d, .036); o.append(sh(v, t, "bone", np.array(BN) * r.uniform(.7, 1.05), False))
    for i in range(12): a = i * 2.4; q = .35 + 1.3 * (i % 5) / 5; o.append(small_skull(np.array([np.sin(a) * q, 1.0 - q * .25, np.cos(a) * q]), 1.6, "Hips", a))
    for s in (1, -1):
        for k in range(4): z = -1.0 + k * .62; o.append(tusk([(s * .25, .5, z), (s * 1.25, 1.0, z), (s * 1.35, 1.95, z + .05), (s * .55, 2.75 - k * .12, z + .1)], .1, tris=130))
    return o
@prop((0, -1.0, 1.7, 1.2, 0), (0, 1.9, .55, .35, 0), h=6)
def black_forge():
    from weapons import crystal
    o = [bx((0, .1, -.8), (4.0, .6, 3.4), "slab", BLK2, bev=.08, jit=.02), bx((0, 1.5, -1.2), (3.2, 2.7, 2.2), "slab", BLK, bev=.12, taper=.8, jit=.03), bx((0, 4.1, -1.5), (1.25, 3.2, 1.2), "slab", BLK, bev=.08, taper=.72, jit=.02, seed=4), bx((0, 5.75, -1.5), (1.2, .28, 1.15), "slab", BLK2, bev=.05), flame((0, 5.75, -1.5), .3, .9, 8)]
    o += blaze((0, .7, .2), .62, 1.3) + [bx((0, 1.15, .02), (1.35, 1.15, .3), "ember", (1, .42, .12), bev=.05), small_skull(np.array([0, 2.45, .0]), 5.2, "Hips", 0, (.62, .57, .46))] + [tusk([(s * .85, .35, .15), (s * 1.05, 1.1, .35), (s * .8, 1.95, .3), (s * .25, 2.0, .3)], .13) for s in (1, -1)] + [tusk([(x, 1.72, .22), (x * .96, 1.3, .27)], .07, tris=70) for x in (-.5, -.25, 0, .25, .5)]
    A = (.13, .13, .15); return o + [bx((0, .35, 1.9), (.72, .75, .6), "bark", (.35, .28, .22), bev=.05), bx((0, .82, 1.9), (.5, .26, .3), "iron", A, bev=.03, taper=1.3), bx((0, 1.03, 1.9), (1.0, .2, .4), "iron", A, bev=.03), tusk([(.45, 1.03, 1.9), (.95, 1.06, 1.9)], .11, A, 70), bx((-.12, 1.15, 1.9), (.7, .03, .07), "ember", (1, .42, .12), (0, 12, 0), bev=.004)]
@prop((0, -1.9, 2.3, .5, 0), (0, .5, .5, .45, 0), h=4)
def scriptorium():
    r = RN(6); o = [bx((0, .06, -.6), (5.4, .4, 4.2), "slab", BLK2, bev=.08, jit=.02)]
    for k, (x, z, a) in enumerate(((0, -2.1, 0), (-2.05, -1.35, 48), (2.05, -1.35, -48))):
        c = [pb((0, 1.75, -.22), (1.9, 3.2, .1), "planks", (.2, .15, .14)), *[pb((s * .95, 1.75, 0), (.12, 3.3, .5), "planks", (.24, .18, .16)) for s in (1, -1)], *[pb((0, .32 + j * .74, 0), (1.9, .08, .5), "planks", (.26, .2, .17)) for j in range(5)]]
        for j in range(4):
            x0 = -.86
            while x0 < .78: w = r.uniform(.07, .15); h = r.uniform(.38, .6); c.append(pb((x0 + w / 2, .37 + j * .74 + h / 2, .03 + r.uniform(-.03, .03)), (w, h, .32), "planks", ((.75, .16, .13), (.16, .4, .4), (.62, .48, .2), (.3, .24, .48), (.85, .78, .6))[r.integers(5)], (0, 0, r.choice([0, 0, 0, 9])), bev=.01)); x0 += w + (.03 if r.random() < .8 else .3)
        c.append(small_skull(np.array([r.uniform(-.4, .4), 3.62, .05]), 1.4, "Hips", r.normal() * .3)); o += rot_all(c, a, (x, .2, z))
    o += [tusk([(s * .1, .2, .5), (s * .34, .6, .45), (s * .16, 1.0, .5), (s * .3, 1.28, .5)], .07, tris=100) for s in (1, -1)] + [bx((0, 1.32, .5), (.95, .07, .62), "bone", (.5, .45, .36), (24, 0, 0), bev=.02)] + [bx((s * .21, 1.41, .52), (.42, .06, .54), "cloth", (.86, .8, .62), (24, 0, -s * 7), bev=.01) for s in (1, -1)] + [pb((s * .21 + r.uniform(-.03, .03), 1.475 + y * -.045, .52 + y * .1), (.26, .012, .03), "soul", PALE, (24, 0, -s * 7), bev=.002) for s in (1, -1) for y in (-1.4, -.5, .4, 1.3)]
    return o + [lat([(.05, 1.5), (.045, 1.72), (.001, 1.73)], "bone", (.85, .8, .68), 8, (.62, 0, .32)), flame((.62, 1.74, .32), .035, .13, 2), lat([(.05, 1.5), (.045, 1.62), (.001, 1.63)], "bone", (.85, .8, .68), 8, (-.6, 0, .34)), flame((-.6, 1.64, .34), .035, .13, 3)]
@prop(circles=((0, 0, .8),), h=3)
def trophy():
    """a hero in black stone, made to kneel for good"""
    import build_anims as BA; D = (.34, .34, .38); o = [bx((0, .2, 0), (1.7, .6, 1.9), "slab", BLK2, bev=.08, jit=.02), pb((0, .24, .96), (.9, .05, .03), "soul", PALE), pb((0, .34, .96), (.05, .24, .03), "soul", PALE)]
    ps, at, _ = sitter("knight", lambda A: A.P(BA.KNEES, head=(38, 0, 0), spine=(16, 0, 0))); lo = 1.5 * min(q[1] for n, q in at.items() if "Leg" in n or "Foot" in n) - .09
    for p, v in ps: v = v * 1.5 + [0, .5 - lo, 0]; v[:, 1] = np.maximum(v[:, 1], .505 + .02 * np.sin(v[:, 0] * 9)); q = sh(v, p.t, "smooth", D, False); q = K.lighten(q, .2) if len(q.t) > 300 else q; q.uvb = q.v; q.flat = False; o.append(q)
    import weapons as W_
    for q in W_.greatsword(): v = q.v * 1.35 @ rotm((0, 90, 180)).T + np.array([.0, 2.05, .78]); o.append(sh(v, q.t, "smooth", D, False))
    return o
@prop((0, 0, 1.75, .35, 0), h=3)
def bone_wall():
    r = RN(8); o = [bx((0, .1, 0), (3.6, .5, .8), "slab", BLK2, bev=.08, jit=.03)] + [tusk([(x, .1, 0), (x + r.normal() * .05, 1.0, -.16), (x + r.normal() * .08, 1.9 + .3 * (i % 2), .04), (x + r.normal() * .06, 2.6 + .45 * (i % 2), .42)], .13, np.array(BN) * r.uniform(.78, 1.02), 120) for i, x in enumerate(np.linspace(-1.6, 1.6, 9))]
    return o + [org(cap((-1.75, y, -.02), (1.75, y + .06, -.02), .06), (-1.9, y - .12, -.15), (1.9, y + .2, .12), .055, 120, "bone", np.array(BN) * .8) for y in (.85, 1.6)] + [small_skull(np.array([x, 1.68, .14]), 1.5, "Hips", x * .1) for x in (-1.2, 0, 1.2)]
@prop(circles=((0, 0, 1.5),), h=12)
def soul_spire():
    from weapons import crystal
    o = [bx((0, .2, 0), (3.6, .9, 3.6), "slab", BLK2, bev=.12, jit=.03), bx((0, 1.1, 0), (2.8, 1.2, 2.8), "slab", BLK, bev=.1, jit=.02, seed=2), bx((0, 4.9, 0), (2.1, 6.6, 2.1), "slab", BLK, bev=.08, taper=.66, jit=.03, seed=3), bx((0, 8.3, 0), (2.0, .4, 2.0), "slab", BLK2, bev=.08)]
    for k in range(4): u = lambda x, y, z: tuple(rotm((0, 45 + 90 * k, 0)) @ (x, y, z)); o += [tusk([u(0, 7.6, 1.0), u(0, 8.7, 1.65), u(0, 9.9, 1.4), u(0, 11.0, .45)], .16, tris=150), tusk([u(0, .5, 2.1), u(0, 2.0, 1.75), u(0, 3.8, 1.35), u(0, 5.3, 1.45)], .17, tris=150)]; o += rot_all(runes(7.2, 1.2, lambda y: 1.07 - (y - 1.6) * .054, 20 + k, 2.0), 90 * k)
    q = crystal(np.array([0, 9.5, 0]), .55, 1.15); q.mat = "soul"; q.uvb = q.v; q.flat = True; return o + [q] + [small_skull(np.array(rotm((0, 90 * k, 0)) @ (0, 1.15, 1.42)), 2.6, "Hips", np.pi / 2 * k) for k in range(4)]
# ---- under the ground: a kit of six-metre tiles. Walls face +Z, into the room
DST, DSL = (.62, .6, .58), (.5, .49, .5)
def courses(x0, x1, y0, y1, z, d, seed, mat="stone", rows=None, col=DST):
    """big uneven blocks, laid by people who did not expect visitors"""
    r = RN(seed); o = []; n = rows or max(1, int(round((y1 - y0) / 1.15))); h = (y1 - y0) / n
    for j in range(n):
        x = x0 - (r.uniform(.2, .7) if j % 2 else 0)
        while x < x1 - .05: w = r.uniform(1.1, 1.9); a, b = max(x, x0), min(x + w, x1); x += w; o += [pb(((a + b) / 2, y0 + (j + .5) * h, z + r.uniform(-.05, .05)), (b - a - .03, h - .03, d), mat, np.array(col) * r.uniform(.84, 1.1))] if b - a > .1 else []
    return o
@prop(h=.1)
def dg_floor():
    r = RN(31); o = [pb((0, -.24, 0), (6, .3, 6), "slab", (.3, .29, .28))]; ys = [-3, -1.3, .3, 1.7, 3]
    for a, b in zip(ys, ys[1:]):
        x = -3
        while x < 2.95: w = min(r.uniform(1.1, 2.1), 3 - x); w = 3 - x if 3 - x - w < .7 else w; o.append(pb((x + w / 2, -.12 + r.uniform(-.015, .012), (a + b) / 2), (w - .05, .22, b - a - .05), "slab", np.array(DSL) * r.uniform(.8, 1.12), (r.normal() * .4, 0, r.normal() * .4))); x += w
    return o
@prop((0, -.4, 3, .42, 0), h=9)
def dg_wall(): return courses(-3, 3, .5, 7.1, -.42, .8, 5) + [pb((0, .24, -.32), (6, .56, 1.0), "slab", DSL), pb((0, 7.3, -.3), (6, .42, 1.05), "slab", DSL)]
@prop((0, -.4, 3, .42, 0), h=9)
def dg_niche():
    """the dead are kept on shelves here, three high"""
    r = RN(12); o = [pb((0, .24, -.32), (6, .56, 1.0), "slab", DSL), pb((0, 7.3, -.3), (6, .42, 1.05), "slab", DSL), pb((0, 3.7, -.95), (6, 6.6, .2), "stone", (.2, .19, .18))] + courses(-3, 3, 5.0, 7.1, -.42, .8, 8) + [pb((x, 2.75, -.42), (.42, 4.5, .84), "stone", DST) for x in (-2.8, 0, 2.8)] + [pb((0, y, -.42), (6, .2, .86), "slab", DSL) for y in (.6, 2.05, 3.5, 4.95)]
    for y in (.72, 2.17, 3.62):
        for x in (-1.4, 1.4):
            if r.random() < .12: continue
            s = r.choice([-1, 1]); o.append(small_skull(np.array([x - s * .85, y + .13, -.4]), 1.5, "Hips", r.uniform(-.5, .5)))
            for k in range(6): c = np.array([x + r.uniform(-.65, .8) * s, y + .05 + .05 * (k % 2), -.42 + r.uniform(-.16, .16)]); d = np.array([r.uniform(.2, .34), r.uniform(-.02, .03), r.uniform(-.09, .09)]); v, t = longbone(c - d, c + d, .034); o.append(sh(v, t, "bone", np.array(BN) * r.uniform(.6, .95), False))
    return o
@prop((-2.65, 0, .4, .6, 0), (2.65, 0, .4, .6, 0), h=9)
def dg_arch():
    o = [pb((s * 2.65, 1.9, 0), (.72, 3.9, 1.1), "stone", DST) for s in (1, -1)] + [pb((s * 2.62, .22, 0), (.9, .5, 1.3), "slab", DSL) for s in (1, -1)] + [pb((s * 2.62, 3.8, 0), (.92, .3, 1.32), "slab", DSL) for s in (1, -1)]; a = np.linspace(0, np.pi, 10)
    for i in range(9): m = (a[i] + a[i + 1]) / 2; o.append(pb((np.cos(m) * 2.55, 3.9 + np.sin(m) * 1.75, 0), (.8, .96, 1.08), "stone", np.array(DST) * (1.12 if i == 4 else 1), (0, 0, np.degrees(np.arctan2(np.sin(m) * 1.75, np.cos(m) * 2.55)))))
    return o + courses(-3, 3, 6.0, 7.1, 0, .9, 3, rows=1) + [pb((s * 2.72, 5.2, 0), (.6, 1.9, .9), "stone", DST) for s in (1, -1)] + [pb((0, 7.3, 0), (6, .42, 1.1), "slab", DSL), small_skull(np.array([0, 5.75, .56]), 3.0, "Hips")]
@prop(circles=((0, 0, .85),), h=9)
def dg_pillar(): return [pb((0, .3, 0), (1.9, .7, 1.9), "slab", DSL), lat([(.72, .6), (.68, 1.0), (.62, 3.4), (.62, 5.9), (.86, 6.5), (.95, 7.0)], "stone", DST, 9, flat=True), pb((0, 7.25, 0), (2.0, .5, 2.0), "slab", DSL)] + [small_skull(np.array([np.sin(a) * .64, 2.7, np.cos(a) * .64]), 1.7, "Hips", a) for a in np.arange(6) * 1.047]
@prop((-2.75, 0, .32, .4, 0), (2.75, 0, .32, .4, 0), h=9)
def dg_rib():
    o = [pb((s * 2.78, 2.0, 0), (.5, 4.0, .7), "stone", DST) for s in (1, -1)]; a = np.linspace(0, np.pi, 8)
    return o + [pb((np.cos(m) * 2.75, 4.0 + np.sin(m) * 2.5, 0), (.6, 1.38, .66), "stone", DST, (0, 0, np.degrees(np.arctan2(np.sin(m) * 2.5, np.cos(m) * 2.75)))) for m in (a[:-1] + a[1:]) / 2]
@prop((0, 0, .62, 1.3, 0), h=1.2)
def dg_sarc(): return [bx((0, .16, 0), (1.5, .32, 2.8), "slab", DSL, bev=.05), bx((0, .62, 0), (1.15, .7, 2.4), "stone", DST, bev=.04, jit=.01), bx((.05, 1.05, .03), (1.28, .2, 2.55), "slab", DSL, (0, 3, 0), bev=.05)] + lying_("knight", 1.20, (.05, 1.15, .03), "slab", (.6, .59, .58), .3)
@prop((0, 0, 3, 3, 0), h=2)
def dg_stair():
    """down"""
    o = [pb((s * 2.72, .1, 0), (.55, .9, 6), "stone", DST) for s in (1, -1)] + [pb((0, .1, -2.72), (6, .9, .55), "stone", DST)]
    for k in range(9): o.append(pb((0, -.16 - k * .36, 2.75 - k * .56), (4.95, .34, .62), "slab", np.array(DSL) * (1 - k * .07)))
    return o + [pb((s * 2.5, -1.9, 0), (.1, 3.8, 6), "stone", np.array(DST) * .5) for s in (1, -1)] + [pb((0, -3.5, -2.1), (4.9, .1, 1.4), "soul", PALE), pb((0, -1.9, -2.5), (4.9, 3.4, .1), "dark", (.01, .02, .02))] + [small_skull(np.array([s * 2.72, .72, 2.5]), 2.2, "Hips") for s in (1, -1)]
@prop((0, -1.2, 2.4, 1.8, 0), h=9)
def dg_up():
    """the way out: steps, and at the head of them the night, with a hill, a dead tree and the grass on the edge between you and it"""
    r = RN(77); o = [pb((0, .18 + k * .36, 1.3 - k * .56), (4.4, .38 + k * .72, .6), "slab", np.array(DSL) * (1.1 - k * .03)) for k in range(7)] + [pb((s * 2.3, 1.7, -.8), (.4, 3.4, 4.6), "stone", DST) for s in (1, -1)]
    def pane(X, Y, z, col): n, m = len(X), len(Y); V = np.array([[x, y, z] for y in Y for x in X]); T = [[a, a + 1, a + n + 1, a, a + n + 1, a + n] for q in range(m - 1) for a in range(q * n, q * n + n - 1)]; p = sh(V, np.array(T).reshape(-1, 3), "day", (1, 1, 1), False); p.c = np.array([col(x, y) for x, y, _ in V]); return p
    f = lambda x, y: np.sin(x * 1.9 + y * .8) * .5 + np.sin(x * 4.3 - y * 2.6 + 1) * .3 + np.sin(x * .9 + y * 5.1 + 2) * .2
    def sky(x, y): t = np.clip((y - 4.7) / 1.9, 0, 1); return np.array((.235, .30, .42)) * (1 - t) ** 1.3 + np.array((.055, .085, .165)) * (1 - (1 - t) ** 1.3) + np.array((.05, .06, .075)) * max(0, f(x, y)) * (.4 + .6 * t)
    o.append(pane(np.linspace(-1.8, 1.8, 13), np.linspace(4.5, 6.62, 13), -2.78, sky))
    for i in range(46): x, y, k = r.uniform(-1.75, 1.75), 5.05 + 1.52 * r.random() ** .8, r.uniform(.35, 1) ** 2; q = .006 + .009 * k; o.append(pb((x, y, -2.765), (q, q, .002), "day", np.array((.86, .92, 1.0)) * (.45 + .55 * k), (0, 0, 45)))
    for z, h, c in ((-2.755, 5.12, (.10, .135, .20)), (-2.745, 4.93, (.045, .06, .09))):
        X = np.linspace(-1.8, 1.8, 19); H = h + .10 * np.sin(X * 1.3 + h * 7) + .04 * np.sin(X * 3.7 + h) + r.uniform(-.012, .012, 19); V = np.array([[x, 4.5, z] for x in X] + [[x, y, z] for x, y in zip(X, H)]); T = [[a, a + 1, a + 20, a, a + 20, a + 19] for a in range(18)]; o.append(sh(V, np.array(T).reshape(-1, 3), "day", c, False))
    INK = (.016, .02, .03)
    for q, R in (([(1.02, 3.0, -2.73), (1.0, 3.7, -2.73), (.86, 4.35, -2.73), (.93, 4.95, -2.73), (.72, 5.5, -2.73)], .075), ([(.9, 4.2, -2.73), (.45, 4.62, -2.73), (.12, 4.7, -2.73), (-.18, 5.02, -2.73)], .034), ([(.92, 4.6, -2.73), (1.3, 5.02, -2.73), (1.42, 5.5, -2.73)], .03), ([(.45, 4.62, -2.73), (.3, 5.05, -2.73), (.36, 5.3, -2.73)], .018), ([(.8, 5.25, -2.73), (.5, 5.6, -2.73), (.42, 5.9, -2.73)], .018), ([(1.02, 3.85, -2.73), (1.38, 4.2, -2.73), (1.6, 4.24, -2.73)], .022)): q = [(x * 1.1 - .1, 4.6 + (y - 3.0) * .66, z) for x, y, z in q]; o.append(org(path(q, list(np.linspace(R, R * .3, len(q)))), np.min(q, 0) - R * 2, np.max(q, 0) + R * 2, .03, 90, "day", INK))
    for i in range(64): x = -1.8 + 3.6 * (i + r.random()) / 64; h = r.uniform(.10, .30); b = r.uniform(-.09, .09); w = .012; V = np.array([[x - w, 4.6, -2.70], [x + w, 4.6, -2.70], [x + b * .4 + w * .7, 4.68 + h * .6, -2.70], [x + b * .4 - w * .7, 4.68 + h * .6, -2.70], [x + b, 4.68 + h, -2.70]]); o.append(sh(V, np.array([[0, 1, 2], [0, 2, 3], [3, 2, 4]]), "day", INK, False))
    for q in o[9:]: q.v = q.v + [0, 0, .28]; q.uvb = q.v  # clear of the wall behind it
    o += [pb((s_ * 1.98, 5.6, -2.52), (.4, 2.3, .34), "stone", np.array(DST) * .95) for s_ in (1, -1)] + [pb((0, 6.78, -2.52), (4.5, .4, .42), "slab", np.array(DSL) * 1.15), pb((0, 4.66, -2.42), (3.7, .12, .3), "slab", np.array(DSL) * .9)]
    return o
@prop(circles=((0, 0, .45),), h=3)
def dg_lamp(): return [lat([(.5, 0), (.46, .12), (.12, .22), (.07, .5), (.06, 2.2), (.2, 2.3), (.06, 2.4)], "iron", IRONC, 10), org(lambda p: np.hypot(np.hypot(p[..., 0], p[..., 1] - 2.85) - .48, p[..., 2]) - .055, (-.6, 2.25, -.1), (.6, 3.45, .1), .05, 330, "gold", GOLD)] + [org(cap((np.sin(a) * .5, 2.85 + np.cos(a) * .5, 0), (np.sin(a) * .78, 2.85 + np.cos(a) * .78, 0), .045, .008), (np.sin(a) * .64 - .2, 2.85 + np.cos(a) * .64 - .2, -.07), (np.sin(a) * .64 + .2, 2.85 + np.cos(a) * .64 + .2, .07), .035, 36, "gold", GOLD) for a in np.arange(8) * .785]
@prop(h=3)
def dg_light(): return [org(ell((0, 2.85, 0), (.36, .36, .1)), (-.45, 2.4, -.15), (.45, 3.3, .15), .06, 180, "holy", (1, .85, .5))]
@prop(h=.8)
def dg_candles():
    r = RN(9); o = [org(noise(uni(ell((0, .004, 0), (.50, .032, .36)), ell((.34, .004, .16), (.20, .026, .16)), ell((-.36, .004, -.10), (.17, .024, .19)), k=.05), .010, 5), (-.7, -.1, -.6), (.7, .16, .6), .045, 420, "smooth", (.76, .70, .55))]
    for i in range(9): a = i * 2.4; q = .12 + .05 * i; o += candle_(np.sin(a) * q, np.cos(a) * q * .7, r.uniform(.12, .46), r.uniform(.034, .046), r, True, .022)
    return o
@prop(circles=((0, 0, .5),), h=1)
def dg_urns():
    """whoever was in the small one did not take up much room"""
    U_ = [(.001, .0), (.150, .0), (.165, .012), (.160, .035), (.205, .085), (.262, .160), (.306, .255), (.326, .355), (.322, .445), (.292, .530), (.236, .605), (.172, .660), (.136, .700), (.130, .735), (.150, .765), (.186, .790), (.194, .806), (.182, .816), (.128, .800), (.112, .740), (.001, .700)]; C = np.array((.55, .42, .34)); o = []
    for x, z, c, k in ((-.3, 0, 1, 1.0), (.34, .1, .8, .92), (.02, .46, 1.15, .74)):
        o.append(lat([(a * k, b * k) for a, b in U_], "plaster", C * c, 28, (x, 0, z))); o += [lat([(a * k * 1.004, y * k), (a * k * 1.03, (y + .010) * k), (a * k * 1.03, (y + .024) * k), (a * k * 1.004, (y + .034) * k)], "plaster", C * c * .62, 28, (x, 0, z)) for y, a in ((.42, .3245), (.500, .306))]
    for i, (x, z, t, s_) in enumerate(((.10, -.45, 24, .16), (-.12, -.52, -14, .11), (.30, -.36, 40, .09))): g = np.linspace(-.7, .7, 7); v = np.array([[np.sin(a) * .30, y, np.cos(a) * .30 - .27] for y in (-1, 1) for a in g]) * [s_ / .16, s_ * .8, s_ / .16]; q = np.arange(6); v, tt = solid(v, np.concatenate([np.stack([q, q + 1, q + 8], 1), np.stack([q, q + 8, q + 7], 1)]), .018); o.append(sh(v @ rotm((78, i * 70, t)).T + [x, .035, z], tt, "plaster", C * .9, False))
    return o
@prop(circles=((0, 0, 1.3),), h=2)
def dg_rubble(): r = RN(14); return [bx((np.sin(i * 2.4) * (.25 + .16 * i), .3 + .5 * (i < 3) * (i > 0), np.cos(i * 2.4) * (.25 + .16 * i)), r.uniform(.5, 1.05, 3), "stone", np.array(DST) * r.uniform(.8, 1.05), r.uniform(-40, 40, 3), bev=.06, jit=.05, seed=i) for i in range(9)]
@prop(h=.1)
def dg_plate(): return [lat([(1.05, -.1), (1.05, .035), (.98, .05), (.001, .05)], "slab", (.6, .58, .52), 20), lat([(.95, .04), (.95, .062), (.8, .062), (.8, .04)], "gold", GOLD, 20), lat([(.34, .04), (.34, .064), (.001, .064)], "gold", GOLD, 14)] + [pb((np.sin(a) * .57, .055, np.cos(a) * .57), (.09, .02, .4), "gold", GOLD, (0, np.degrees(a), 0)) for a in np.arange(8) * .785]
@prop(h=6)
def dg_roots():
    """something is growing up there, and this is the other end of it"""
    r = RN(21); L = []; T_ = []
    def go(p, d, n, w, k):
        q = [np.array(p, float)]; d = np.array(d, float); a = r.uniform(0, 6.28, 2)
        for i in range(n): d = U(d * .80 + np.array([np.sin(i * 1.1 + a[0]) * .42, -1.0, np.cos(i * .9 + a[1]) * .16 + .03]) * .42 + r.normal(size=3) * [.13, .02, .05]); q.append(q[-1] + d * r.uniform(.24, .34) * (1 if k == 0 else .72))
        q = np.array(q); q[:, 2] = np.maximum(q[:, 2], .07); L.append((q, w))
        for i in range(1, n - 1):
            if k < 2 and r.random() < (.62 if k == 0 else .35): sd = r.choice((-1, 1)); go(q[i], (sd * .9, -.45, r.uniform(-.1, .35)), int(r.integers(3, 7)), w * (1 - i / n) * .55 + .006, k + 1)
    for i in range(6): go((-2.4 + i * .95 + r.normal() * .1, 7.0, .1), (0, -1, 0), int(r.integers(10, 17)), r.uniform(.085, .13), 0)
    b = Bunch(21)
    for q, w in L: b.stalk(list(q), w, .006 if w < .05 else .010, np.array((.30, .23, .17)) * r.uniform(.75, 1.15), 6 if w > .05 else 4)
    p = b.piece("bark"); p.uv = None; p.uvb = p.v; return [p]
@prop(h=6)
def dg_ice():
    r = RN(22); o = []
    for _ in range(13):
        x, w, y1 = r.uniform(-2.7, 2.7), r.uniform(.12, .30), r.uniform(3.4, 6.2); o.append(icicle_((x, 7.02, -.08), (x + r.normal() * .08, y1, .04), w, (.75, .95, 1.25), r))
        for k in range(2): u = x + r.uniform(-.42, .42); o.append(icicle_((u, 7.02, -.05), (u, 7.0 - (7.0 - y1) * r.uniform(.18, .5), .02), w * r.uniform(.3, .55), (.75, .95, 1.25), r, 5))
    for _ in range(9): x, w = r.uniform(-2.7, 2.7), r.uniform(.15, .34); o.append(icicle_((x, -.04, -.02), (x + r.normal() * .05, r.uniform(.5, 1.6), .05), w, (.75, .95, 1.25), r))
    return o
@prop((0, -.6, 1.5, .8, 0), h=4)
def dg_tomb():
    """a coffin stood on end and nailed shut with seven gold nails"""
    o = [bx((0, .15, 0), (4.4, .5, 3.6), "slab", DSL, bev=.08), bx((0, .5, -.3), (3.4, .4, 2.4), "slab", DSL, bev=.06), bx((0, 2.1, -.85), (2.9, 3.4, .6), "stone", DST, bev=.08, taper=.86)]; V = np.array([[-.42, .7, 0], [.42, .7, 0], [.72, 2.3, 0], [.45, 3.05, 0], [-.45, 3.05, 0], [-.72, 2.3, 0]]); F = V + [0, 0, .5]; A = np.concatenate([V, F]) + [0, 0, -.55]; n = 6
    T = [[n, n + i, n + i + 1] for i in range(1, n - 1)] + [t for i in range(n) for t in ([i, (i + 1) % n, n + (i + 1) % n], [i, n + (i + 1) % n, n + i])]; o.append(fixn(sh(A, np.array(T), "planks", (.32, .22, .18)), A.mean(0)))
    N = [(0, 2.85), (.5, 2.3), (-.5, 2.3), (.42, 1.5), (-.42, 1.5), (.28, .9), (-.28, .9)]; o += [lat([(.05, 0), (.045, .03), (.001, .05)], "gold", GOLD, 8, (x, y, 0)) for x, y in ()] + [pb((x, y, -.03), (.09, .09, .06), "gold", GOLD, (0, 0, 45)) for x, y in N]
    for s in (1, -1): o += [tusk([(s * 1.9, .4, .6), (s * 2.1, 1.4, .3), (s * 1.75, 2.7, 0), (s * 1.1, 3.6, -.4)], .13)] + [org(path([(s * 1.45, 3.3, -.7), (s * .3, 1.95 + s * .25, .02), (s * -1.45, .9, -.7)], [.05, .05, .05]), (-1.6, .7, -.85), (1.6, 3.5, .15), .055, 210, "iron", IRONC)]
    return o + [small_skull(np.array([0, 4.05, -.75]), 3.2, "Hips")]
@prop((0, -2.6, 3.6, 2.2, 0), circles=((-3.6, -1.2, 1.5), (3.6, -1.2, 1.5)), h=5)
def barrow_door():
    """the way in: a hill with a mouth"""
    o = [org(noise(sub(ell((0, -.6, -3.2), (6.2, 4.9, 5.2)), box((0, 1.1, 1.0), (1.5, 2.2, 3.2)), k=.3), .35, .8, 4), (-7, -1.2, -9), (7, 4.9, 2.8), .55, 1500, "rock", (.5, .5, .42))]
    o += [bx((s * 1.75, 1.5, .5), (.9, 3.4, 1.2), "slab", BLK2, (0, 0, s * -2), bev=.1, jit=.05, seed=5 + s) for s in (1, -1)] + [bx((0, 3.45, .5), (5.0, .85, 1.4), "slab", BLK2, (0, 0, 1.5), bev=.12, jit=.05), bx((0, 1.5, -.35), (2.7, 3.3, .25), "slab", BLK, bev=.04), bx((0, .05, 1.6), (3.0, .3, 1.6), "slab", BLK2, bev=.06)]
    return o + [small_skull(np.array([0, 3.5, 1.24]), 3.0, "Hips"), pb((0, 1.6, -.2), (.05, 2.9, .04), "soul", PALE)] + [pb((s * .62, y, -.2), (w, .05, .04), "soul", PALE, (0, 0, a * s)) for s in (1, -1) for y, w, a in ((.7, .5, 20), (1.35, .7, -15), (2.0, .4, 40), (2.6, .6, 0))]
@prop((0, 0, .95, .16, 0), h=2.95)
def notice_board():
    r = RN(90); o = [bx((s * .92, 1.2, 0), (.15, 2.7, .15), "planks", DWOOD, (0, 0, s * 1.5), jit=.01) for s in (1, -1)] + [bx((0, 1.0 + i * .235, 0), (1.72, .22, .06), "planks", np.array(WOOD) * r.uniform(.8, 1.1), jit=.01, seed=i, bev=.01) for i in range(5)] + [bx((0, 2.52, s * .2), (2.3, .06, .52), "shingle", ROOF, (s * 28, 0, 0), bev=.015) for s in (1, -1)]
    return o + [bx((x, y, .05), (w, h, .012), "plaster", np.array((.86, .78, .6)) * r.uniform(.85, 1.1), (0, 0, a), bev=.002) for x, y, w, h, a in ((-.62, 1.72, .34, .44, 4), (.63, 1.7, .36, .4, -5), (-.6, 1.22, .38, .3, -3), (.62, 1.22, .32, .42, 3))]
# ------------------------------------------------------------------ walls
@prop((0, 0, 3.55, .75, 0), h=4.4)
def keep_wall():
    r = RN(81); return [bx((0, 1.75, 0), (7.1, 4.6, 1.3), "stone", STONE, bev=.08, jit=.04), bx((0, -.1, 0), (7.3, 1.4, 1.9), "stone", STONE, bev=.16, jit=.05, taper=.9), bx((0, 4.1, 0), (7.2, .3, 1.6), "stone", STONE, bev=.06)] + crenel(-3.5, 3.5, 4.2, .52, .5, "stone", STONE, 5) + [bx((x, 1.6, .75), (.8, 4.2, .5), "stone", STONE, bev=.08, jit=.03, seed=i, taper=.8) for i, x in enumerate((-2.9, 2.9))] + [bx((0, 2.4, .66), (.16, 1.0, .06), "dark", (.1, .1, .1))]
@prop((0, 0, 3.4, .75, 0), h=2.6)
def keep_wall_broken():
    r = RN(82); o = [bx((0, -.1, 0), (7.3, 1.4, 1.9), "stone", STONE, bev=.16, jit=.05, taper=.9)]
    for i in range(8): x = -3.1 + i * .89; h = 1.0 + 2.6 * abs(np.sin(i * 1.05 + 1.2)) * (1 if i in (0, 1, 6, 7) else .5); o.append(bx((x, h / 2, r.normal() * .05), (.9, h, 1.25), "stone", STONE, bev=.08, jit=.07, seed=i))
    return o + [bx((r.uniform(-3, 3), .25, s * r.uniform(1.0, 2.0)), r.uniform(.45, .9, 3), "stone", STONE, r.uniform(-40, 40, 3), bev=.08, jit=.06, seed=20 + i) for i, s in enumerate((1, -1, 1, 1, -1, -1, 1))]
@prop((0, 0, 1.75, .3, 0), h=3)
def palisade(): r = RN(83); return [org(noise(uni(cap((x, -.3, r.normal() * .04), (x + r.normal() * .04, h, r.normal() * .05), .17, .15), cap((x, h, 0), (x, h + .42, 0), .14, .01), k=.03), .012, 6, i), (x - .3, -.5, -.35), (x + .3, h + .55, .35), .1, 110, "bark", (.9, .8, .68)) for i, (x, h) in enumerate(zip(np.linspace(-1.6, 1.6, 11), r.uniform(2.3, 2.8, 11)))] + [bx((0, y, -.2), (3.5, .16, .12), "planks", DWOOD, jit=.02) for y in (.8, 2.0)]
@prop((0, 0, 2.5, .32, 0), h=1)
def low_wall(): r = RN(84); return [bx((-2.2 + i * .74, .18 + j * .3, r.normal() * .03), (.72, .3, .5 - j * .05), "stone", STONE, (0, r.normal() * 3, 0), bev=.05, jit=.03, seed=i * 5 + j) for i in range(7) for j in range(3)] + [bx((0, 1.0, 0), (5.1, .14, .62), "stone", STONE, bev=.04, jit=.02)]
# ------------------------------------------------------------------ the seven shores
SEA, TAR, SAIL, CANV, RED, STRAWC = (.5, .46, .4), (.2, .17, .15), (.8, .77, .68), (.86, .8, .64), (.66, .17, .13), (.86, .74, .42)
def rope(a, b, r=.025, sag=.0, n=7, col=(.5, .42, .3)): a, b = np.array(a, float), np.array(b, float); q = [a + (b - a) * t - [0, sag * 4 * t * (1 - t), 0] for t in np.linspace(0, 1, n if sag else 2)]; return [bx((p + q_) / 2, (r * 2, np.linalg.norm(q_ - p) + r, r * 2), "leather", col, _al(q_ - p), bev=r * .3) for p, q_ in zip(q, q[1:])]
def _al(d): d = U(d); return (np.degrees(np.arctan2(np.hypot(d[0], d[2]), d[1])), np.degrees(np.arctan2(d[0], d[2])), 0)
def beam_(a, b, w, mat="planks", col=WOOD, **k): a, b = np.array(a, float), np.array(b, float); return bx((a + b) / 2, (w, np.linalg.norm(b - a), w), mat, col, _al(b - a), **k)
def two(p):
    m = len(p.v)
    for k in ("uv", "n", "w"):
        if getattr(p, k, None) is not None and len(getattr(p, k)) == m: setattr(p, k, np.concatenate([getattr(p, k)] * 2))
    p.v, p.t, p.uvb = np.concatenate([p.v, p.v]), np.concatenate([p.t, p.t[:, ::-1] + len(p.v)]), np.concatenate([p.v, p.v]); p.c = np.concatenate([p.c, p.c]) if np.ndim(p.c) == 2 and len(p.c) * 2 == len(p.v) else p.c; return p
def sheet(P0, P1, P2, P3, n, m, belly, mat, col, r=None, holes=0.0, dirn=(0, 0, 1)):
    """cloth between four corners, bellied out, with some of it missing"""
    s, t = np.meshgrid(np.linspace(0, 1, n), np.linspace(0, 1, m)); s, t = s.ravel()[:, None], t.ravel()[:, None]; P0, P1, P2, P3 = [np.array(x, float) for x in (P0, P1, P2, P3)]
    V = (P0 * (1 - s) + P1 * s) * (1 - t) + (P2 * (1 - s) + P3 * s) * t + np.array(dirn) * belly * np.sin(np.pi * s) * np.sin(np.pi * (.12 + t * .88)); q = grid(m, n, False)
    if r is not None and holes: V = V + r.normal(size=V.shape) * .03; q = q[r.random(len(q)) > holes * np.clip(V[q].mean(1)[:, 1] * -0 + t[q].mean(1)[:, 0] * 1.6, 0, 1)]
    return two(sh(V, quads(q), mat, col, False))
def hull(L, B, D, F, n=26, m=9, col=TAR, trim=SEA):
    """bow toward +Z, waterline at 0"""
    V = []; T = []
    zs = np.linspace(-1, 1, n)
    def br(z): return B * (1 - max(z, 0) ** 2.6) ** .75 * (1 - .28 * max(-z, 0) ** 2.2)
    def sheer(z): return F * (1 + .42 * max(z, 0) ** 2.2 + .5 * max(-z, 0) ** 2.6)
    for z in zs:
        for j in range(m): t = j / (m - 1); y = -D * (1 - .45 * abs(z) ** 3) * (1 - t) + sheer(z) * t; V.append([br(z) * np.sin(t ** .62 * np.pi / 2) + .02, y, z * L / 2 + (max(z, 0) ** 3) * t * L * .055])
    V = np.array(V); q = quads(grid(n, m, False)); R_ = sh(V, q, "planks", col, True); L_ = sh(V * [-1, 1, 1], q[:, ::-1], "planks", col, True); o = []
    for p, s in ((R_, 1), (L_, -1)): p = p if np.einsum("ij,ij->i", normals(p.v, p.t), [[s, 0, 0]] * len(p.v)).sum() > 0 else sh(p.v, p.t[:, ::-1], "planks", col, True); o.append(p)
    st = V[:m]; back = np.concatenate([st, st * [-1, 1, 1]]); o.append(fixn(sh(back, np.concatenate([[[j, j + 1, m + j + 1], [j, m + j + 1, m + j]] for j in range(m - 1)]), "planks", col), [0, 0, 0]))
    dk = lambda z: sheer(z) - F * .42
    d = np.array([[s * br(z) * .97, dk(z), z * L / 2 + (max(z, 0) ** 3) * .8 * L * .055] for z in zs for s in (-1, 1)]); t = np.array([x for i in range(n - 1) for x in ([2 * i, 2 * i + 2, 2 * i + 1], [2 * i + 1, 2 * i + 2, 2 * i + 3])]); p = sh(d, t, "planks", WOOD, True); o.append(p if normals(d, t)[:, 1].sum() > 0 else sh(d, t[:, ::-1], "planks", WOOD, True))
    for s in (1, -1):  # bulwark, inside, and the rail along the top
        a = np.array([[s * br(z) * .955, y, z * L / 2 + (max(z, 0) ** 3) * L * .055] for z in zs for y in (dk(z), sheer(z))]); tt = np.array([x for i in range(n - 1) for x in ([2 * i, 2 * i + 2, 2 * i + 1], [2 * i + 1, 2 * i + 2, 2 * i + 3])]); nn = normals(a, tt)[:, 0].sum() * s; o.append(sh(a, tt if nn < 0 else tt[:, ::-1], "planks", np.array(col) * 1.5, True))
        for i in range(n - 1): A, C = a[2 * i + 1] + [s * .06, .05, 0], a[2 * i + 3] + [s * .06, .05, 0]; o.append(beam_(A, C, .2, col=trim, bev=.03))
        for i in range(0, n - 1): A, C = [V[(i + k) * m + m - 3] * [s, 1, 1] + [s * .05, 0, 0] for k in (0, 1)]; o.append(beam_(A, C, .17, col=trim, bev=.03))
    return o, br, sheer, dk
def ship_(sails, glow):
    r = RN(6); L, B, D, F = 27, 3.7, 2.2, 2.6; o, br, sheer, dk = hull(L, B, D, F)
    # stern castle, with lamps in the windows
    y0 = dk(-.8); o += [bx((0, y0 + 1.25, -10.6), (5.0, 2.7, 4.4), "planks", (.4, .33, .28), bev=.05, jit=.03, taper=1.06), bx((0, y0 + 2.7, -10.7), (5.7, .2, 5.0), "planks", SEA, bev=.04)] + [bx((x, y0 + 1.35, -12.88), (.85, 1.15, .1), glow, (1, .75, .4), bev=.02) for x in (-1.5, 0, 1.5)] + [bx((x, y0 + 1.35, -12.93), (.1, 1.5, .12), "planks", TAR) for x in (-2.1, -.75, .75, 2.1)] + door((1.2, y0 - .1, -8.35), .95, 1.95)
    for s in (1, -1): o += [bx((s * 2.75, y0 + 3.2, -10.7), (.12, .12, 5.0), "planks", SEA)] + [bx((s * 2.75, y0 + 2.95, -13 + i * .92), (.1, .6, .1), "planks", SEA, bev=.01) for i in range(6)]
    o += [bx((0, y0 + 3.2, -13.1), (5.5, .12, .12), "planks", SEA), bx((0, y0 + 3.9, -13.0), (.14, 1.5, .14), "planks", TAR), bx((0, y0 + 4.55, -13.0), (.42, .55, .42), glow if glow == "soul" else "lit", (1, .72, .36), bev=.05), bx((0, y0 + 4.88, -13.0), (.52, .1, .52), "iron", IRONC)]
    w = [np.array([np.sin(a) * .62, y0 + 3.75 + np.cos(a) * .62, -9.2]) for a in np.arange(8) * np.pi / 4]; o += [beam_(w[i], w[(i + 1) % 8], .08, col=SEA) for i in range(8)] + [beam_(w[i], w[(i + 4) % 8], .05, col=SEA) for i in range(4)] + [bx((0, y0 + 3.2, -9.35), (.22, 1.1, .22), "planks", TAR)]
    MZ = ((-4.6, 14.5, .17), (4.4, 17.5, .2))
    for k, (z, h, R_) in enumerate(((-7.0 + 1.0, 13.0, .17), (1.0, 17.0, .21), (8.0, 14.0, .17))):
        yd = dk(z / 13.5) - .3; o.append(lat([(R_ * 1.15, 0), (R_, h * .6), (R_ * .45, h), (.001, h)], "planks", (.5, .42, .35), 10, (0, yd, z)))
        for j, (yy, wd) in enumerate(((h * .42, 7.2 - k % 2 * -1.2), (h * .72, 5.4 - k % 2 * -.9))):
            tilt = r.normal() * 3 + (9 if (k, j) == (2, 1) else 0); a = np.radians(tilt); Q = lambda x, y, zz: np.array([x * np.cos(a) - 0 * y, yd + yy + y + x * np.sin(a), z + zz]); o.append(beam_(Q(-wd / 2, 0, .25), Q(wd / 2, 0, .25), .17, col=(.45, .38, .32)))
            hs = h * (.27 if j == 0 else .23)
            if sails: o.append(sheet(Q(-wd / 2 + .2, -.1, .3), Q(wd / 2 - .2, -.1, .3), Q(-wd / 2 * 1.08, -hs, .4), Q(wd / 2 * 1.08, -hs, .4), 12, 9, 1.5, "cloth", SAIL if glow != "soul" else (.32, .46, .42), r, .42 if glow == "soul" else .06))
            else:  # furled, with ice along it
                for i in range(6): x = (i - 2.5) * wd / 6.4; o.append(bx(Q(x, -.17, .28), (wd / 6.6, .34, .36), "cloth", SAIL, (r.normal() * 4, 0, tilt), bev=.12, jit=.02, seed=i))
                o += [sh(*(lambda V: (V, np.array([[0, 1, 3], [1, 2, 3], [2, 0, 3]])))(np.array([Q(x - .06, -.3, .25), Q(x + .06, -.3, .25), Q(x, -.3, .36), Q(x + .01, -.3 - r.uniform(.2, .9), .28)])), "slab", (.75, .95, 1.25)) for x in r.uniform(-wd / 2.2, wd / 2.2, 9)]
        for s in (1, -1):
            for j in range(4): o += rope((s * .1, yd + h * .74, z), (s * br(z / 13.5) * 1.0, sheer(z / 13.5), z - 1.5 + j * 1.0 - .2), .02)
            for q in range(1, 9): t = q / 9.5; A, C = [np.array([s * .1, yd + h * .74, z]) * t + np.array([s * br(z / 13.5), sheer(z / 13.5), z - 1.7 + j * 1.0]) * (1 - t) for j in (0, 3)]; o += rope(A, C, .014)
    o += rope((0, dk(.6) + 13.2, 8.0), (0, dk(0) + 16.2, 1.0), .02) + rope((0, dk(0) + 16.2, 1.0), (0, dk(-.5) + 12.0, -6.0), .02)
    tip = np.array([0, sheer(1) + 2.2, 19.2]); o += [beam_((0, sheer(.85) - .4, 11.4), tip, .24, col=(.45, .38, .32))] + rope(tip, (0, dk(.6) + 12.8, 8.0), .02) + rope(tip - [0, .8, 2.4], (0, dk(.6) + 8.5, 8.0), .02)
    if sails: o.append(sheet((0, dk(.6) + 11.5, 8.3), (0, dk(.6) + 11.4, 8.4), (0, dk(.6) + 1.6, 9.0), tip - [0, .3, .8], 6, 7, .5, "cloth", SAIL if glow != "soul" else (.32, .46, .42), r, .3 if glow == "soul" else .0, (1, 0, 0)))
    o += [org(noise(uni(ell((0, sheer(1) - .2, 14.9), (.3, .55, .34)), cap((0, sheer(1) - .6, 14.8), (0, sheer(1) - 1.7, 14.1), .3, .16), k=.12), .02, 9), (-.6, sheer(1) - 2.2, 13.5), (.6, sheer(1) + .6, 15.5), .07, 260, "gold", GOLD)] + [bx((x, dk(z / 13.5) + .38, z), (.8, .8, .8), "planks", WOOD, (0, r.uniform(0, 90), 0), jit=.02, seed=i) for i, (x, z) in enumerate(((-1.9, -3.4), (-1.2, -2.7), (2.0, 5.0)))] + [bx((0, dk(.15) + .1, 4.4), (2.2, .3, 2.2), "planks", TAR, bev=.04)]
    return o
@prop((0, -.5, 3.4, 12.6, 0), h=8)
def halcyon():
    """a good ship, held in the ice for three winters"""
    return ship_(False, "lit")
@prop((0, -.5, 3.4, 12.6, 0), h=8)
def halcyon_dead(): return ship_(True, "soul")
@prop(h=1)
def jetty():
    """eight metres of planks on posts, its near end at the origin and running to +Z. The boards sit at 0"""
    r = RN(3); o = [bx((r.normal() * .05, -.05, .22 + i * .42), (3.9 + r.uniform(-.2, .2), .1, .39), "planks", np.array(SEA) * r.uniform(.8, 1.2), (0, r.normal() * 1.0, 0), bev=.015, jit=.01, seed=i) for i in range(19)] + [bx((s * 1.5, -.2, 4), (.2, .22, 8.0), "planks", TAR) for s in (1, -1)]
    for z in (.8, 4.2, 7.6):
        for s in (1, -1): h = r.uniform(.5, 1.0); o.append(lat([(.17, -4.5), (.16, h), (.12, h + .06), (.001, h + .06)], "bark", (.55, .48, .4), 9, (s * 2.05, 0, z)))
    return o + rope((2.05, .5, .8), (2.05, .5, 4.2), .035, .28) + rope((2.05, .5, 4.2), (2.05, .5, 7.6), .035, .3)
@prop((0, 0, .8, 1.9, 0), h=.8)
def rowboat():
    o, br, sheer, dk = hull(4.4, .8, .3, .55, 12, 6, (.42, .33, .26), WOOD); return o + [bx((0, .42, z), (1.4, .06, .3), "planks", WOOD) for z in (-1.0, .4)] + [beam_((-.5, .62, -1.6), (.7, .6, 1.5), .06), bx((-.55, .62, -1.75), (.16, .04, .5), "planks", WOOD, (0, -20, 0))]
@prop(circles=((-1.3, 0, .15), (1.3, 0, .15)), h=2.2)
def net_rack():
    r = RN(9); o = [bx((s * 1.3, .95, 0), (.12, 2.3, .12), "planks", DWOOD, (0, 0, s * 3)) for s in (1, -1)] + [bx((0, 1.95, 0), (3.0, .1, .1), "planks", DWOOD)]
    for i in range(12): x = -1.2 + i * .218; o += rope((x, 1.93, .05), (x + r.normal() * .1, .45 + r.uniform(0, .3), .18), .008, .0)
    for j in range(7): o += rope((-1.25, 1.75 - j * .2, .06 + j * .02), (1.25, 1.75 - j * .2, .06 + j * .02), .008, .1)
    return o + [lat([(.09, 0), (.12, .09), (.09, .18), (.001, .18)], "planks", (.7, .3, .2), 8, (x, .35, .2)) for x in (-.9, -.1, .7)]
@prop(h=1.5)
def reeds():
    r = RN(12); o = []; V, T, C_, U_ = [], [], [], []
    for i in range(34):
        a = r.uniform(0, 6.28); p = np.array([np.sin(a), 0, np.cos(a)]) * np.sqrt(r.random()) * .85; f = r.uniform(0, 6.28); s = np.array([np.sin(f), 0, np.cos(f)]) * .021; h = r.uniform(1.0, 2.0); l = np.array([r.normal(), 0, r.normal()]) * .16 * h; b = len(V); V += [p - s - [0, .5, 0], p + s - [0, .5, 0], p + l * .4 + [0, h * .6, 0] - s * .8, p + l * .4 + [0, h * .6, 0] + s * .8, p + l * 1.5 + [0, h, 0]]; T += [[b, b + 1, b + 3], [b, b + 3, b + 2], [b + 2, b + 3, b + 4]]; k = r.uniform(.7, 1.2); C_ += [np.array((.3, .34, .17)) * k * .6] * 2 + [np.array((.42, .44, .22)) * k] * 2 + [np.array((.62, .56, .32)) * k]
    p = Piece(np.array(V), np.array(T), B0, "cloth", np.clip(C_, 0, 1)); p.flat = False; p.uv = np.zeros((len(V), 2)); p.n = np.tile([0, 1., 0], (len(V), 1)); o.append(p)
    for i in range(7): a = r.uniform(0, 6.28); q = np.array([np.sin(a) * .6, 0, np.cos(a) * .6]) * r.random(); h = r.uniform(1.4, 2.0); o += [bx(q + [0, h / 2 - .2, 0], (.016, h + .4, .016), "cloth", (.4, .4, .2)), lat([(.001, 0), (.034, .02), (.036, .2), (.001, .23)], "cloth", (.3, .18, .1), 6, q + [0, h, 0])]
    return o
def bloom(kinds, seed, n, h0, h1, R=(.045, .065), far=False):
    """a patch of them, growing wild. kinds: what, and in which colour"""
    b = Bunch(seed, far); r = b.r
    for i in range(n): a = r.uniform(0, 6.28); p = np.array([np.sin(a), 0, np.cos(a)]) * np.sqrt(r.random()) * .8; k, c = kinds[r.integers(len(kinds))]; b.plant(p, r.uniform(h0, h1), r.uniform(*R), k, np.array(c) * r.uniform(.88, 1.08), .16, .0055, 2)
    return [b.piece()]
@prop(h=.5)
def flowers0(far=False): return bloom((("poppy", (.9, .2, .12)), ("daisy", (.95, .92, .86)), ("poppy", (.9, .28, .16))), 31, 20, .3, .6, far=far)   # poppies and daisies
@prop(h=.5)
def flowers1(far=False): return bloom((("bell", (.5, .4, .8)), ("bell", (.8, .75, .95)), ("bell", (.42, .36, .72))), 32, 22, .25, .5, (.05, .066), far)   # harebells
@prop(h=.4)
def flowers2(far=False): return bloom((("buttercup", (.95, .78, .22)), ("buttercup", (.98, .88, .45))), 33, 24, .15, .35, (.036, .050), far)   # buttercups
@prop((0, 0, 2.2, .4, 0), h=.8)
def log():
    r = RN(41); o = [org(noise(cap((-2.2, .3, 0), (2.2, .34, .1), .36, .28), .035, 5, 3), (-2.8, -.2, -.6), (2.8, .9, .7), .09, 420, "bark", (.95, .9, .82))]; o += [trunk([(x, .5, 0), (x + .1, .8, s * .4), (x + .3, 1.0, s * .75)], [.09, .06, .02], res=.05, tris=60) for x, s in ((-.8, 1), (.9, -1))]
    return o + [org(noise(ell((x, .62, .05), (.5, .09, .24)), .03, 8, i), (x - .7, .4, -.4), (x + .7, .8, .5), .06, 90, "leather", (.2, .3, .1)) for i, x in enumerate((-1.5, .1, 1.4))] + [lat([(.001, .0), (.12, .02), (.13, .05), (.001, .08)], "leather", (.75, .5, .3), 9, (x, .42, .34)) for x in (-1.1, -.9, .6)]
@prop(circles=((0, 0, .5),), h=.8)
def stump(): r = RN(42); return [org(noise(uni(cap((0, -.2, 0), (0, .55, 0), .42, .36), *[cap((0, .05, 0), (np.sin(a) * .8, -.12, np.cos(a) * .8), .16, .05) for a in (.3, 1.7, 2.9, 4.4, 5.5)], k=.14), .03, 5, 5), (-1, -.4, -1), (1, .66, 1), .075, 380, "bark", (.95, .88, .8)), lat([(.36, .58), (.36, .62), (.001, .62)], "planks", (.9, .75, .55), 14), bx((.05, .8, .02), (.05, .5, .05), "planks", WOOD, (18, 40, 0)), bx((.02, .62, -.05), (.05, .16, .3), "metal", (.5, .5, .52), (18, 40, 0))]
@prop(h=.6)
def drift(): return [org(noise(ell((0, -.35, 0), (2.6, .85, 1.5)), .1, 1.4, 6), (-3.2, -.9, -2), (3.2, .8, 2), .16, 420, "smooth", (.86, .92, 1.0))]
@prop(circles=((0, 0, 1.0),), h=2)
def ice_shard(): r = RN(43); return cluster_(r, "smooth", (.5, .72, .86), ((0, 0, 2.45, .40), (1.2, .52, 1.55, .27), (3.0, .56, 1.85, .30), (4.6, .50, 1.25, .24), (5.6, .62, .90, .19), (2.1, .72, .72, .15), (3.9, .78, .60, .14)), 10, lean=.42)
@prop((0, 0, 3.0, 3.0, 0), h=14)
def drowned_spire():
    """what still shows of the church at Low Weir"""
    o = [bx((0, 1.0, 0), (5.6, 5.4, 5.6), "stone", STONE, bev=.1, jit=.05), bx((0, 3.9, 0), (6.1, .5, 6.1), "stone", STONE, bev=.08)]
    for k in range(4): o += rot_all([bx((s * .62, 2.2, 2.83), (.24, 2.2, .16), "stone", STONE) for s in (1, 0, -1)] + [bx((0, 2.2, 2.7), (1.3, 2.0, .1), "dark", (.1, .1, .12)), bx((0, 3.36, 2.83), (1.7, .22, .2), "stone", STONE)], 90 * k)
    v = np.array([[-3.1, 4.1, -3.1], [3.1, 4.1, -3.1], [3.1, 4.1, 3.1], [-3.1, 4.1, 3.1], [0, 13.2, 0]]); o.append(fixn(sh(v[[0, 1, 4, 1, 2, 4, 2, 3, 4, 3, 0, 4]], np.arange(12).reshape(-1, 3), "shingle", (.6, .62, .58)), [0, 6, 0])); q = [org(noise(ell((x, .1, z), (w, .5, w)), .1, 3, i), (x - w * 1.4, -.6, z - w * 1.4), (x + w * 1.4, .9, z + w * 1.4), .14, 150, "leather", (.16, .24, .12)) for i, (x, z, w) in enumerate(((2.8, 1.5, .7), (-2.9, -.8, .9), (.6, 2.9, .8)))]
    return o + q + [sunburst((0, 13.8, 0), .9), bx((0, 13.3, 0), (.08, .9, .08), "iron", IRONC)]
@prop((0, 0, 1.4, 1.0, 0), h=5)
def drowned_bell():
    """the bell of Low Weir, hung up on the bank by people who meant to come back for it"""
    prof = [(.001, 1.05), (.2, 1.04), (.34, .92), (.4, .6), (.5, .25), (.7, .0), (.66, -.03), (.45, .2), (.001, .3)]; o = [beam_((s * 1.5, -.3, z), (s * .95, 4.0, 0), .24, col=DWOOD, jit=.02) for s in (1, -1) for z in (1.0, -1.0)] + [bx((0, 4.05, 0), (2.9, .3, .34), "planks", DWOOD, jit=.02), bx((0, .1, 0), (3.6, .3, 2.6), "slab", STONE, bev=.08)]
    b = lat(prof, "gold", (.55, .52, .3), 20, (0, 0, 0)); b.v = b.v * 1.25 + [0, 2.35, 0]; b.uvb = b.v; return o + [b, bx((0, 3.78, 0), (.12, .4, .12), "iron", IRONC), lat([(.001, 2.1), (.1, 2.15), (.1, 2.3), (.03, 2.4), (.03, 2.9)], "iron", IRONC, 9)] + rope((0, 2.1, 0), (.25, .7, .5), .022)
@prop((0, 0, 3.4, .5, 0), h=3)
def sluice():
    o = [bx((s * 3.1, 1.0, 0), (.9, 4.4, 1.6), "stone", STONE, bev=.1, jit=.04, seed=s + 2) for s in (1, -1)] + [bx((-2.2 + i * .74, .7, 0), (.7, 2.6, .16), "planks", (.42, .4, .32), bev=.02, jit=.015, seed=i) for i in range(7)] + [bx((0, 3.1, 0), (7.2, .3, .7), "planks", DWOOD), bx((0, 1.4, .13), (5.1, .2, .12), "iron", IRONC)] + [bx((x, 2.3, .1), (.1, 1.9, .08), "iron", IRONC) for x in (-1, 1)]
    w = [np.array([np.sin(a) * .7, 4.0 + np.cos(a) * .7, .1]) for a in np.arange(8) * np.pi / 4]; return o + [beam_(w[i], w[(i + 1) % 8], .09, "iron", IRONC) for i in range(8)] + [beam_(w[i], w[(i + 4) % 8], .06, "iron", IRONC) for i in range(4)] + [bx((0, 3.6, 0), (.2, 1.0, .2), "planks", DWOOD)]
# the harvest fair
@prop(circles=((0, 0, 6.2),), h=9)
def big_tent():
    """red and white, with room for everybody"""
    n = 24; o = []; R1, R2 = 6.4, 6.0
    for i in range(n):
        a0, a1 = i / n * 6.283, (i + 1) / n * 6.283; c = RED if i % 2 else CANV; f = lambda a, r, y: [np.sin(a) * r, y, np.cos(a) * r]; am = (a0 + a1) / 2
        rf = [f(a0, .25, 8.4), f(a1, .25, 8.4), f(a0, 3.0, 5.4), f(a1, 3.0, 5.4), f(a0, R1, 3.5), f(a1, R1, 3.5)]; o.append(fixn(sh(np.array(rf), np.array([[0, 2, 1], [1, 2, 3], [2, 4, 3], [3, 4, 5]]), "cloth", c), [0, 2, 0])); o.append(fixn(sh(np.array([f(a0, R1, 3.5), f(a1, R1, 3.5), f(am, R1 + .06, 2.85)]), np.array([[0, 1, 2]]), "cloth", c), [0, 3, 0]))
        if i not in (0, n - 1): o.append(fixn(sh(np.array([f(a0, R2, 3.55), f(a1, R2, 3.55), f(a0, R2 + .25, 0), f(a1, R2 + .25, 0)]), np.array([[0, 2, 1], [1, 2, 3]]), "cloth", CANV if i % 2 else RED), [0, 2, 0]))
        if i % 3 == 0: o += rope(f(a0, R1, 3.45), f(a0, R1 + 2.2, 0), .025)
    return o + [bx((0, 4.4, 0), (.2, 9.2, .2), "planks", DWOOD), sheet((0, 9.3, 0), (0, 8.7, 0), (1.4, 9.1, .1), (1.4, 8.8, .1), 2, 4, .1, "banner", RED), bx((0, 2.6, 5.9), (.3, .4, .3), "lit", (1, .7, .3), bev=.05)]
@prop(circles=((0, 0, .3),), h=8)
def maypole():
    o = [lat([(.14, -.3), (.12, 7.4), (.001, 7.5)], "planks", (.9, .85, .75), 10), lat([(.62, 6.9), (.7, 7.0), (.62, 7.1), (.54, 7.0), (.62, 6.9)], "leather", (.25, .4, .15), 16)]; C_ = (RED, (.9, .8, .4), (.35, .5, .6), CANV)
    for i in range(12): a = i / 12 * 6.283; e = np.array([np.sin(a) * 3.4, .15 if i % 3 else 1.6, np.cos(a) * 3.4]); m = np.array([np.sin(a) * 1.5, 3.9, np.cos(a) * 1.5]); s = np.array([np.cos(a), 0, -np.sin(a)]) * .06; t = np.array([np.sin(a) * .15, 7.0, np.cos(a) * .15]); o.append(two(sh(np.array([t - s, t + s, m - s, m + s, e - s, e + s]), np.array([[0, 1, 2], [1, 3, 2], [2, 3, 4], [3, 5, 4]]), "cloth", C_[i % 4])))
    return o + [lat([(.16, 7.5), (.2, 7.65), (.16, 7.8), (.001, 7.85)], "gold", GOLD, 12)]
@prop(circles=((-4, 0, .15), (4, 0, .15)), h=4)
def bunting():
    o = [bx((s * 4, 1.9, 0), (.11, 4.2, .11), "planks", DWOOD) for s in (1, -1)]; q = [np.array([-4 + 8 * t, 3.9 - 3.2 * t * (1 - t), 0]) for t in np.linspace(0, 1, 17)]; o += rope(q[0], q[-1], .012, .8, 17)
    for i, (a, b) in enumerate(zip(q, q[1:])): m = (a + b) / 2; o.append(two(sh(np.array([a + [.03, 0, 0], b - [.03, 0, 0], m - [0, .42, -.03]]), np.array([[0, 1, 2]]), "cloth", (RED, CANV, (.9, .7, .25), (.35, .5, .6))[i % 4])))
    return o + [bx((s * 4, 3.5, .18), (.22, .3, .22), "lit", (1, .7, .3), bev=.03) for s in (1, -1)]
@prop((0, 0, 1.2, .8, 0), h=3)
def booth():
    """a puppet show. The one with the horns is you"""
    o = [bx((-1.0 + i * .25, 1.4, s * .7), (.25, 2.8 if s < 0 else 1.5, .04), "cloth", RED if i % 2 else CANV, bev=.005) if s < 0 else bx((-1.0 + i * .25, .75, .7), (.25, 1.5, .04), "cloth", RED if i % 2 else CANV, bev=.005) for i in range(9) for s in (1, -1)] + [bx((s * 1.12, 1.4, 0), (.05, 2.8, 1.4), "cloth", CANV, bev=.01) for s in (1, -1)] + [bx((0, 1.52, .75), (2.5, .08, .4), "planks", WOOD), bx((0, 2.75, .72), (2.4, .5, .06), "planks", (.55, .18, .14)), sunburst((0, 2.8, .8), .45), bx((0, 2.98, 0), (2.5, .06, 1.6), "cloth", RED, (6, 0, 0))]
    for x, c, hc in ((-.45, (.1, .16, .13), (.85, .8, .65)), (.4, (.85, .8, .68), (.85, .65, .5))): o += [org(uni(ell((x, 1.78, .72), (.11, .2, .09)), cap((x - .2, 1.85, .74), (x + .2, 1.85, .74), .035), k=.04), (x - .3, 1.5, .55), (x + .3, 2.05, .9), .03, 90, "cloth", c), org(ell((x, 2.06, .73), (.08, .1, .08)), (x - .12, 1.9, .6), (x + .12, 2.2, .85), .03, 60, "cloth", hc)]
    return o + [org(cap((-.45 + s * .06, 2.12, .73), (-.45 + s * .15, 2.27, .73), .022, .006), (-.75, 2.05, .65), (-.15, 2.32, .8), .02, 30, "bone", (.8, .75, .6)) for s in (1, -1)]
# Sawyer's End
@prop((0, -.6, 5.2, 3.0, 0), h=6)
def sawmill():
    o = [bx((x, 1.7, z), (.34, 4.0, .34), "planks", DWOOD, jit=.02, seed=i) for i, (x, z) in enumerate(((-5, 3), (0, 3), (5, 3), (-5, -3.4), (0, -3.4), (5, -3.4)))] + [bx((0, 3.7, z), (10.6, .3, .3), "planks", DWOOD) for z in (3, -3.4)] + [bx((-5 + i * .9, 1.7, -3.5), (.86, 3.8, .1), "planks", np.array(WOOD) * (.8 + .1 * (i % 3)), bev=.01) for i in range(12)]
    o += [rot_all([p], 90)[0] for p in gable(7.2, 10.8, 3.8, 2.4, "shingle", (.66, .7, .6), .7, .2, .1, 17)] + [bx((0, .9, 0), (9.6, .22, 1.3), "planks", WOOD)] + [bx((x, .4, 0), (.3, 1.0, 1.1), "planks", DWOOD) for x in (-4, -1.4, 1.4, 4)] + [org(noise(cap((-4.4, 1.36, 0), (-.5, 1.36, 0), .34), .02, 5, 7), (-5, .9, -.5), (0, 1.8, .5), .1, 240, "bark", (.95, .85, .7))]
    n = 28; a = np.arange(n) / n * 6.283; rr = np.where(np.arange(n) % 2, 1.0, 1.14); V = np.array([[.04 * s, 1.35 + np.cos(x) * q, np.sin(x) * q] for s in (1, -1) for x, q in zip(a, rr)] + [[.04, 1.35, 0], [-.04, 1.35, 0]]); o.append(sh(V, np.array([[2 * n, i, (i + 1) % n] for i in range(n)] + [[2 * n + 1, n + (i + 1) % n, n + i] for i in range(n)]), "metal", (.62, .62, .66)))
    w = []
    for i in range(12): q = i / 12 * 6.283; w += [bx((6.1, .6 + np.cos(q) * 2.2, np.sin(q) * 2.2), (1.3, .08, .75), "planks", (.45, .42, .34), (np.degrees(-q) * -1, 0, 0)), beam_((5.6, .6, 0), (5.6, .6 + np.cos(q) * 2.3, np.sin(q) * 2.3), .12, col=DWOOD)]
    return o + w + [bx((5.4, .6, 0), (2.6, .3, .3), "planks", DWOOD), org(noise(ell((2.6, .1, 1.5), (1.5, .75, 1.0)), .05, 5, 3), (.8, -.6, .2), (4.4, 1.1, 2.8), .13, 160, "dirt", (1.2, .95, .65))]
@prop((0, 0, 2.6, 1.5, 0), h=2)
def log_pile(): return [org(noise(cap((-2.5 + r, y, z), (2.5 + r, y, z), .34), .018, 5, i), (-3.1, y - .45, z - .45), (3.1, y + .45, z + .45), .12, 130, "bark", (.95, .86, .74)) for i, (y, z, r) in enumerate(((.33, -1.05, .1), (.33, -.35, -.1), (.33, .35, .06), (.33, 1.05, -.05), (.92, -.7, .1), (.92, 0, -.12), (.92, .7, .05), (1.5, -.35, 0), (1.5, .35, .1)))] + [bx((s * 1.9, .5, 1.5), (.14, 1.2, .14), "planks", DWOOD) for s in (1, -1)]
@prop(circles=((0, 0, .9),), h=9)
def hanging_tree(): return branchy(77, 12, 3, .95, .062)
@prop(circles=((0, 0, .35),), h=3.6)
def gallows(): return [bx((-.9, 1.9, 0), (.22, 4.6, .22), "planks", DWOOD, jit=.02), bx((-.1, 4.0, 0), (1.9, .18, .18), "planks", DWOOD), beam_((-.85, 3.1, 0), (-.2, 3.95, 0), .13, col=DWOOD)] + rope((.55, 3.95, 0), (.55, 3.6, 0), .025)
@prop(h=1)
def hanged():
    """somebody in a sack. Nobody looked at who it was"""
    r = RN(5); o = shroud_((0, 0, 0), 1.75, 0, 5, col=(.50, .42, .30), hang=True); M = np.array([[1, 0, 0], [0, 0, 1], [0, 1, 0]], float)
    for q in o:  # stood up, front to +z, with the head fallen over to one side
        v = (q.v - [0, .13, 0]) @ M.T; e = np.clip((v[:, 1] - .50) / .38, 0, 1); v[:, 0] += e ** 1.4 * .085; v[:, 2] += e ** 1.4 * .035; v[:, 0] += .012 * np.sin(v[:, 1] * 3); q.v = v + [.55, 1.98, 0]; q.t = q.t[:, ::-1]; q.uvb = q.v
    top = np.array([.60, 2.62, -.02]); o += rope((.55, 3.70, 0), tuple(top), .020) + [org(ell(tuple(top + [0, -.03, -.03]), (.034, .055, .034)), top - .1, top + .08, .014, 90, "cloth", (.40, .31, .19))]
    b = np.array([.56, 1.78, .185]); T_ = rotm((-5, 0, -5)); plank = [bx((0, 0, 0), (.40, .24, .018), "planks", (.72, .63, .48), bev=.006), writing_(r, .32, .020, .0106, 2, .052, .085)]
    for q in plank: q.v = q.v @ T_.T + b; q.uvb = q.v
    return o + plank + rope(tuple(b + T_ @ (-.17, .115, 0)), (.50, 2.50, .09), .006) + rope(tuple(b + T_ @ (.17, .115, 0)), (.66, 2.50, .09), .006)
# the Kings' Rest
@prop((0, -.4, 4.4, 5.0, 0), h=11)
def mausoleum():
    W_, G_ = WHITE, GOLD; o = [bx((0, .1 + i * .3, .4 - i * .35), (10.6 - i * .8, .34, 12.4 - i * 1.0), "marble", W_, bev=.05) for i in range(3)] + [bx((0, 4.0, -1.2), (7.6, 6.4, 8.2), "marble", W_, bev=.05), bx((0, 7.5, .2), (9.4, .7, 11.0), "marble", W_, bev=.06)]
    for x in (-3.8, -1.35, 1.35, 3.8): o += [lat([(.62, .9), (.62, 1.1), (.46, 1.25), (.4, 6.4), (.56, 6.7), (.62, 7.1)], "marble", W_, 14, (x, 0, 4.7)), bx((x, 7.05, 4.7), (1.3, .25, 1.3), "marble", W_)]
    o += gable(9.6, 11.0, 7.8, 2.2, "marble", (.85, .84, .8), .2, .25, .0, 3) + [gwall(9.2, 7.8, 2.0, s * 5.2, "marble", W_, .3) for s in (1, -1)] + [sunburst((0, 8.7, 5.55), 1.1), bx((0, 2.9, 2.98), (2.0, 4.2, .16), "dark", (.14, .13, .12)), bx((0, 5.15, 3.0), (2.8, .3, .4), "gold", G_)] + [bx((s * .52, 2.85, 3.08), (.96, 4.0, .1), "gold", (.6, .46, .22), bev=.02) for s in (1, -1)] + [bx((s * 1.25, 2.9, 3.0), (.35, 4.4, .4), "marble", W_) for s in (1, -1)]
    for s in (1, -1): o += [bx((s * 3.85, 4.2, z), (.1, 2.4, .8), "glass", (1, .85, .55), bev=.02) for z in (-3.6, -1.2, 1.2)] + brazier_at((s * 4.4, .9, 6.0))
    return o
def brazier_at(c):
    q = P["brazier"]()
    for p in q: p.v = p.v + np.array(c); p.uvb = p.v
    return q
@prop((0, 0, .85, 1.5, 0), h=1.6)
def sarcophagus():
    """somebody in a crown, lying down, with their hands folded"""
    return [bx((0, .15, 0), (2.1, .4, 3.4), "marble", WHITE, bev=.05), bx((0, .68, 0), (1.6, .8, 2.9), "marble", (.88, .86, .8), bev=.04), bx((0, 1.12, 0), (1.8, .16, 3.1), "marble", WHITE, bev=.04), bx((0, 1.25, -1.10), (.72, .13, .42), "smooth", (.86, .84, .78), bev=.05)] + lying_("queen", 1.45, (0, 1.20, .02), "smooth", (.9, .88, .82), .45, ("gold", GOLD), True)
@prop(circles=((0, 0, .5),), h=7)
def cypress():
    """a flame that never goes out, and is green"""
    r = RN(61); V, U_, T_, C_, N_ = [], [], [], [], []; wide = lambda t: .66 * np.sin(np.pi * np.clip(t * .80 + .17, 0, 1)) ** .8
    for i in range(560):  # sprays that all point upwards, close to the trunk, the lower ones over the feet of the next
        t = r.random() ** .85; a = i * 2.39996 + r.normal() * .25; d = np.array([np.sin(a), 0, np.cos(a)]); w = wide(t) * r.uniform(.5, 1.0); p = d * w + [0, .12 + t * 6.3, 0]; L = r.uniform(.50, .86) * (1.08 - .40 * t); up = U(np.array([0, 1.0, 0]) + d * r.uniform(.0, .55) + r.normal(size=3) * .17); sd = U(np.cross(up, d)) * L * r.uniform(.30, .40); b = len(V); V += [p - sd, p + sd, p + up * L + sd * .8, p + up * L - sd * .8]; U_ += [[0, .04], [1, .04], [.92, 1], [.08, 1]]; T_ += [[b, b + 1, b + 2], [b, b + 2, b + 3]]; k = r.uniform(.75, 1.2) * (.55 + .45 * w / max(wide(t), .1)); C_ += [np.array((.46, .56, .40)) * k * .72] * 2 + [np.array((.46, .58, .38)) * k * 1.12] * 2; N_ += [U(d + [0, .35, 0])] * 4
    p = Piece(np.array(V), np.array(T_), B0, "needle", np.clip(C_, 0, 1)); p.uv = np.array(U_, float); p.flat = False; p.n = np.array(N_); return [trunk([(0, -.3, 0), (0, 1.5, 0), (0, 5, 0)], [.16, .12, .05], tris=90), p, org(noise(lambda q: (np.hypot(q[..., 0], q[..., 2]) - .36 * np.interp((q[..., 1] - .3) / 6.4, [0, .1, .4, .8, 1.0], [.55, .95, 1.0, .5, .02])) * .8, .05, 3, 5), (-.8, .3, -.8), (.8, 6.7, .8), .16, 240, "leather", (.085, .125, .07))]
@prop((0, 0, 1.6, .45, 0), h=1.2)
def hedge():
    r = RN(62); C, D, S = [], [], []
    for i in range(560): f = r.integers(5); x, y, z = r.uniform(-1.6, 1.6), r.uniform(.1, 1.1), r.uniform(-.4, .4); n = [(0, 0, 1), (0, 0, -1), (0, 1, 0), (0, 1, 0), (1 if x > 0 else -1, 0, 0)][f]; q = np.array([x, y, z]); q = np.where(np.array(n) != 0, np.array(n) * [1.62, 1.1, .42], q); C.append(q); D.append(np.array(n) + r.normal(size=3) * .4); S.append(r.uniform(.15, .235))
    p = cards(C, D, S, "leaf", (.32, .46, .22), r); p.n = np.repeat(np.array([U(np.array(d) + [0, .4, 0]) for d in D]), 4, 0); return [bx((0, .50, 0), (3.0, 1.0, .60), "leather", (.075, .12, .045), bev=.10), p]
def pool_(r, y, out, many, at=(0, 0), seg=40):
    """still water in a round basin, with `many` streams coming down into it, `out` from the middle"""
    a = np.arange(seg) / seg * 2 * np.pi; R = np.array([0, .3, .55, .75, .9, 1.0]) * r; V = [[0, y, 0]] + [[np.sin(q) * k, y, np.cos(q) * k] for k in R[1:] for q in a]; T = [[0, 1 + i, 1 + (i + 1) % seg] for i in range(seg)]
    for k in range(4): b, c = 1 + k * seg, 1 + (k + 1) * seg; T += [x for i in range(seg) for x in ([b + i, c + i, c + (i + 1) % seg], [b + i, c + (i + 1) % seg, b + (i + 1) % seg])]
    p = sh(np.array(V, float), np.array(T), "pool", (1, 1, 1), False); p = fixn(p, [0, y - 1, 0]); p.uv = p.v[:, [0, 2]].copy(); p.win = np.tile([out, many], (len(V), 1)).astype(float); p.v = p.v + [at[0], 0, at[1]]; return p
def fall_(a, path_, w, n=16, m=7):
    """water coming over an edge at the angle a: a curved sheet that draws together, and frays"""
    P = np.array(path_, float); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; u = np.linspace(0, 1, n); from scipy.interpolate import PchipInterpolator as I_; C = np.stack([I_(s / s[-1], P[:, k])(u) for k in (0, 1)], 1); L = s[-1]
    wide = w * (1 - .45 * np.sin(np.pi * np.clip(u * 1.1, 0, 1)) + .55 * np.clip(u - .7, 0, 1) / .3); V, U_, W = [], [], []; o, t = np.array([np.sin(a), 0, np.cos(a)]), np.array([np.cos(a), 0, -np.sin(a)])
    for i in range(n):
        for k in np.linspace(-1, 1, m): bow = (1 - k * k) * wide[i] * .55; V.append(o * (C[i, 0] + bow) + [0, C[i, 1], 0] + t * k * wide[i]); U_.append([(k + 1) / 2, u[i] * L]); W.append([u[i], 0])
    p = sh(np.array(V), quads(grid(n, m, False)), "fall", (1, 1, 1), False); p = fixn(p, [0, C[:, 1].mean(), 0]); p.uv = np.array(U_); p.win = np.array(W, float); return p
@prop(circles=((0, 0, 4.2),), h=6)
def fountain():
    o = [lat([(4.3, -.2), (4.3, .7), (4.4, .8), (4.4, .95), (3.9, .95), (3.85, .3)], "marble", WHITE, 32, flat=True), lat([(3.88, .30), (.001, .30)], "slab", (.45, .55, .55), 32), lat([(.9, .2), (.7, .9), (.42, 1.5), (.42, 2.3), (.6, 2.5), (2.0, 2.85), (2.1, 3.0), (1.9, 3.0), (.5, 2.75), (.3, 3.1), (.26, 3.7), (.36, 3.8), (1.0, 4.05), (1.05, 4.15), (.9, 4.15), (.25, 4.0), (.16, 4.4), (.001, 4.4)], "marble", WHITE, 24), sunburst((0, 5.0, 0), .9)]
    o += [pool_(3.9, .76, 3.0, 8), pool_(1.97, 2.965, 1.42, 6), pool_(.98, 4.125, .45, 5, seg=24)]
    o += [fall_(i / 8 * 6.283 + .2, [(1.96, 2.975), (2.10, 3.0), (2.30, 2.90), (2.62, 2.42), (2.85, 1.65), (3.0, .77)], .15) for i in range(8)] + [fall_(i / 6 * 6.283 + .2, [(.98, 4.13), (1.05, 4.155), (1.16, 4.08), (1.31, 3.72), (1.42, 2.97)], .085, 11, 5) for i in range(6)] + [fall_(i / 5 * 6.283 + .2, [(.03, 4.66), (.12, 4.76), (.24, 4.72), (.36, 4.48), (.45, 4.13)], .04, 8, 4) for i in range(5)]
    return o
# the Engine Yard
@prop((0, 0, 2.2, 4.4, 0), h=9)
def trebuchet():
    """Old Mercy. She throws toward -Z"""
    o = [bx((s * 1.9, .35, 0), (.45, .5, 9.4), "planks", DWOOD, jit=.02, seed=s + 3) for s in (1, -1)] + [bx((0, .35, z), (4.4, .4, .42), "planks", DWOOD) for z in (-4.2, -1.4, 1.4, 4.2)]
    for s in (1, -1): o += [beam_((s * 1.9, .5, -2.9), (s * 1.5, 6.2, 0), .32, col=WOOD), beam_((s * 1.9, .5, 2.9), (s * 1.5, 6.2, 0), .32, col=WOOD), beam_((s * 1.9, .5, 0), (s * 1.5, 6.2, 0), .26, col=WOOD), beam_((s * 1.75, 2.8, -1.75), (s * 1.75, 2.8, 1.75), .18, col=WOOD), beam_((s * 3.2, .3, 0), (s * 1.62, 4.4, 0), .2, col=DWOOD)]
    o += [bx((0, 6.25, 0), (3.6, .26, .26), "iron", IRONC)]
    w = [np.array([2.35, 1.3 + np.cos(a) * 1.0, 3.0 + np.sin(a) * 1.0]) for a in np.arange(8) * np.pi / 4]; return o + [beam_(w[i], w[(i + 1) % 8], .1) for i in range(8)] + [beam_(w[i], w[(i + 4) % 8], .08) for i in range(4)]
@prop(h=1)
def treb_arm():
    """the arm and the weight, hung on the axle at the origin"""
    A, B_ = np.array([0, 1.65, -2.6]), np.array([0, -4.55, 7.0]); return [beam_(A, B_, .36, col=WOOD, jit=.01)] + [bx(A + (B_ - A) * t, (.5, .16, .5), "iron", IRONC, _al(B_ - A)) for t in (.05, .2, .34, .5, .7)] + [bx((0, -.05, -2.7), (2.2, 2.2, 1.9), "planks", DWOOD, bev=.05, jit=.03)] + [bx((x, -.05, -2.7), (.14, 2.3, 2.0), "iron", IRONC) for x in (-.8, .8)] + rope(B_, B_ + [0, -.9, -1.6], .03)
@prop(h=1)
def boulder(): return [org(noise(sph((0, 0, 0), .55), .04, 4, 3), (-.7, -.7, -.7), (.7, .7, .7), .14, 150, "rock", (.8, .78, .75))]
@prop((0, 0, 1.0, 1.6, 0), h=2)
def ballista():
    o = [beam_((s * .9, 0, z), (s * .3, 1.2, 0), .16) for s in (1, -1) for z in (1.1, -1.1)] + [bx((0, 1.35, .1), (.34, .26, 3.2), "planks", WOOD, (-6, 0, 0)), bx((0, 1.5, 1.2), (1.5, .3, .26), "planks", DWOOD)]
    for s in (1, -1): o += [lat([(.13, 1.2), (.13, 1.85), (.001, 1.85)], "leather", (.55, .45, .3), 9, (s * .55, 0, 1.2)), beam_((s * .55, 1.5, 1.2), (s * 1.75, 1.5, .55), .1, col=WOOD)] + rope((s * 1.75, 1.5, .55), (0, 1.52, -.9), .02)
    return o + [beam_((0, 1.6, -1.0), (0, 1.85, 2.4), .05, col=WOOD), bx((0, 1.86, 2.5), (.14, .14, .3), "iron", IRONC, (-6, 0, 45))]
@prop(circles=((0, 0, 1.1),), h=1.2)
def shot_pile(): return [org(noise(sph((x, y, z), .36), .015, 7, i), (x - .5, y - .5, z - .5), (x + .5, y + .5, z + .5), .11, 90, "rock", (.75, .72, .7)) for i, (x, y, z) in enumerate(((-.7, .34, -.4), (0, .34, -.4), (.7, .34, -.4), (-.35, .34, .25), (.35, .34, .25), (0, .34, .9), (-.35, .9, -.15), (.35, .9, -.15), (0, .9, .45), (0, 1.45, .05)))]
@prop((0, 0, 1.6, 1.0, 0), h=2)
def war_wreck():
    """what the Titan left of an engine"""
    r = RN(71); o = [beam_((r.uniform(-1.8, 1.8), .1, r.uniform(-1.4, 1.4)), (r.uniform(-2.4, 2.4), r.uniform(.3, 2.6), r.uniform(-1.8, 1.8)), r.uniform(.16, .32), col=np.array((.3, .24, .2)) * r.uniform(.7, 1.1), jit=.03, seed=i) for i in range(11)]; w = [np.array([1.7 + np.sin(a) * .2, .85 + np.cos(a) * .95, .9 + np.sin(a) * .95]) for a in np.arange(8) * np.pi / 4]
    return o + [beam_(w[i], w[(i + 1) % 8], .13, col=(.35, .28, .22)) for i in range(7)] + [beam_(w[i], w[(i + 4) % 8], .09, col=(.35, .28, .22)) for i in range(4)] + [bx((-.9, .3, .2), (1.3, .5, 1.5), "iron", (.2, .19, .2), (12, 30, 9), bev=.04, jit=.05)]
# the last lamp
@prop(circles=((0, 0, 5.2),), h=42)
def lighthouse():
    """forty metres of somebody refusing"""
    o = [lat([(6.0, -1), (5.8, .8), (5.0, 1.2), (4.9, 1.6)], "stone", (.72, .72, .74), 24, flat=True)]; band = 5
    for i in range(band): y0, y1 = 1.6 + i * 5.6, 1.6 + (i + 1) * 5.6; r0, r1 = 4.8 - i * .36, 4.8 - (i + 1) * .36; o.append(lat([(r0, y0), (r1, y1)], "marble", (.86, .84, .78) if i % 2 == 0 else (.36, .15, .13), 24))
    o += [lat([(3.0, 29.6), (4.2, 30.3), (4.3, 30.7), (3.0, 30.7)], "stone", STONE, 24, flat=True), lat([(2.1, 30.7), (2.1, 31.5), (2.2, 31.7)], "marble", WHITE, 16), lat([(2.6, 35.4), (2.7, 35.7), (1.5, 37.3), (.4, 38.3), (.25, 39.2), (.001, 39.4)], "gold", (.6, .42, .2), 16), lat([(.62, 31.6), (1.0, 32.6), (1.0, 34.2), (.6, 35.2)], "holy", (1, .86, .55), 12)]
    for i in range(12): a = i / 12 * 6.283; o += [bx((np.sin(a) * 2.15, 33.5, np.cos(a) * 2.15), (.12, 3.9, .12), "iron", IRONC), bx((np.sin(a) * 4.1, 31.3, np.cos(a) * 4.1), (.08, 1.3, .08), "iron", IRONC)]; c = np.array([np.sin(a + .262) * 3.98, 0, np.cos(a + .262) * 3.98]); o += [bx(c + [0, y, 0], (2.14, .07, .07), "iron", IRONC, (0, np.degrees(a + .262), 0)) for y in (31.9, 31.45)]
    for i, (a, y) in enumerate(((0, 7.4), (90, 12.6), (180, 18.0), (270, 23.4), (0, 24.6))): R_ = 4.8 - (y - 1.6) / 5.6 * .36; o += rot_all([bx((0, y, R_ - .02), (.75, 1.5, .3), "lit", (1, .75, .42), bev=.02), bx((0, y - .95, R_ + .05), (1.2, .2, .45), "stone", STONE), bx((0, y + .9, R_ + .05), (1.2, .22, .45), "stone", STONE), bx((0, y, R_ + .13), (.06, 1.5, .06), "planks", DWOOD)], a)
    return o + door((0, .8, 5.0), 1.5, 2.6) + [bx((0, .35, 5.8), (2.6, .7, 1.8), "stone", STONE, bev=.06), bx((0, .1, 6.9), (3.0, .5, 1.2), "stone", STONE, bev=.06), bx((1.35, 2.9, 5.0), (.28, .42, .28), "lit", (1, .7, .3), bev=.04)]
@prop((0, 0, 2.4, 2.6, 0), h=5)
def keeper_hut(): return house(4.6, 5.0, 2.5, "shingle", 91, 1, "stone", False)
# ------------------------------------------------------------------ the cathedral, from the inside. x across, z toward the doors, 30 by 72 metres
MRB, RUB, DRK = (.86, .83, .76), (.42, .12, .1), (.3, .28, .3)
def parch(w, h, n=8):
    """a pointed arch, w wide and h high, as points from the left springing up to the point and down again"""
    a = np.linspace(0, np.arccos(.5), n); L_ = np.stack([-w / 2 + w * (1 - np.cos(a)), np.sin(a) / np.sin(np.arccos(.5)) * h], 1); return np.concatenate([L_, (L_ * [-1, 1])[::-1][1:]])
def rib_(P_, t, mat="stone", col=MRB, n=3):
    """a moulding along a line of points"""
    P_ = np.array(P_, float); o = []
    for a, b in zip(P_[:-1], P_[1:]): o.append(beam_(a, b + (b - a) / max(np.linalg.norm(b - a), 1e-6) * t * .35, t, mat, col, bev=.01))
    return o
def strip_(A, B, mat, col, inside):
    """a surface between two lines of points, seen from the side that inside is on"""
    A, B = np.array(A, float), np.array(B, float); n = len(A); V = np.concatenate([A, B]); T = np.concatenate([[[i, i + 1, n + i + 1], [i, n + i + 1, n + i]] for i in range(n - 1)]); p = sh(V, T, mat, col, False); m = V.mean(0)
    if np.einsum("ij,ij->i", normals(p.v, p.t), np.array(inside, float) - p.v).sum() < 0: p.t = p.t[:, ::-1]
    return p
def pane_(c, w, h, yaw, mat="stained", head=.8):
    """glass with a pointed head"""
    a = parch(w, w * head, 7); V = np.concatenate([[(-w / 2, -h / 2), (w / 2, -h / 2)], (a + [0, h / 2])[::-1]]); V = np.column_stack([V, np.zeros(len(V))]); T = np.array([[0, i, i + 1] for i in range(1, len(V) - 1)]); p = sh(V, T, mat, (1, 1, 1)); p = p if normals(p.v, p.t)[:, 2].sum() > 0 else sh(V, T[:, ::-1], mat, (1, 1, 1)); p.win = V[:, :2].copy(); return rot_all([p], yaw, c)
GREAT = (-20, 0, 20)  # the bays with a great window in them
@prop(h=24)
def nave():
    o = []; Z = [-30, -20, -10, 0, 10, 20, 30]; r = RN(77)
    for i in range(10):  # the floor, in squares
        for j in range(24):
            x, z = -13.5 + i * 3, -34.5 + j * 3; c = MRB if (i + j) % 2 else DRK; c = RUB if i in (4, 5) and (i + j) % 2 == 0 else c; q = sh(np.array([(x - 1.5, 0, z - 1.5), (x + 1.5, 0, z - 1.5), (x + 1.5, 0, z + 1.5), (x - 1.5, 0, z + 1.5)]), np.array([[0, 2, 1], [0, 3, 2]]), "marble", np.array(c) * r.uniform(.92, 1.04)); o.append(q)
    for s in (1, -1):
        for k, z in enumerate(Z):  # piers, each a bundle of shafts
            o += [lat([(1.25, 0), (1.25, .35), (1.05, .5), (.95, .8)], "stone", MRB, 8, (s * 7.2, 0, z), True), lat([(.72, .8), (.72, 8.6), (1.0, 9.0), (1.15, 9.3), (1.15, 9.6)], "stone", MRB, 10, (s * 7.2, 0, z), True)] + [lat([(.17, .5), (.17, 8.9)], "marble", np.array(MRB) * .85, 6, (s * 7.2 + np.cos(a) * .8, 0, z + np.sin(a) * .8)) for a in np.arange(4) * 1.571] + [lat([(.2, 9.4), (.2, 14.2), (.42, 14.6)], "stone", MRB, 6, (s * 6.75, 0, z), True)]
            o += rib_([(s * 15, 9.4, z), (s * 12.8, 10.8, z), (s * 10.6, 11.2, z), (s * 8.2, 10.7, z)], .34)
            o += [bx((s * 14.7, 4.8, z), (.8, 9.7, .9), "stone", MRB, bev=.05)]
        for z in Z[:-1]:  # between them: an arch, a little gallery, and light above
            a = parch(8.6, 5.4, 7); L_ = [(s * 7.2, 6.4 + y, z + 5 + x) for x, y in a]; o += rib_(L_, .55); q = [(s * 7.05, 6.4 + y, z + 5 + x) for x, y in a]; o.append(strip_(q, [(s * 7.05, 12.4, z + 5 + x) for x, y in a], "stone", MRB, (0, 9, z + 5)))
            q = [(s * 7.35, 6.4 + y, z + 5 + x) for x, y in a]; o.append(strip_(q, [(s * 7.35, 12.4, z + 5 + x) for x, y in a], "stone", MRB, (s * 11, 9, z + 5)))
            o += [bx((s * 7.0, 12.5, z + 5), (.7, .3, 10), "stone", MRB, bev=.03)] + [lat([(.09, 12.6), (.09, 13.9)], "marble", MRB, 6, (s * 6.95, 0, z + 1.4 + i * 1.2)) for i in range(7)] + [bx((s * 7.0, 14.05, z + 5), (.6, .3, 10), "stone", MRB, bev=.03), bx((s * 7.45, 13.3, z + 5), (.2, 1.8, 10), "stone", np.array(DRK) * .8, bev=.0)]
            o += [bx((s * 7.2, 17, z + k), (.5, 5.8, 3.6), "stone", MRB, bev=.0) for k in (1.8, 8.2)] + [bx((s * 7.2, 14.5, z + 5), (.5, .8, 3), "stone", MRB, bev=.0)] + pane_((s * 7.1, 16.4, z + 5), 2.8, 3.0, -90 * s) + rib_([(s * 6.95, 17.9 + y, z + 5 + x) for x, y in parch(2.9, 2.3, 5)], .2)
            o.append(bx((s * 15.2, .9, z + 5), (.9, 1.9, 10), "stone", MRB, bev=.02))
            o.append(strip_([(s * x, y, z) for x, y in ((14.9, 9.4), (12.8, 10.9), (10.6, 11.3), (7.4, 10.8))], [(s * x, y, z + 10) for x, y in ((14.9, 9.4), (12.8, 10.9), (10.6, 11.3), (7.4, 10.8))], "plaster", MRB, (s * 11, 4, z + 5)))
            if z not in GREAT: o.append(strip_([(s * 14.8, 1.8, z), (s * 14.8, 1.8, z + 10)], [(s * 14.8, 9.6, z), (s * 14.8, 9.6, z + 10)], "stone", np.array(MRB) * .92, (0, 3, z + 5)))
            else:
                a = parch(5.3, 3.6, 7); o += [strip_([(s * 14.8, 1.8, z + q), (s * 14.8, 1.8, z + q + 2.35)], [(s * 14.8, 9.6, z + q), (s * 14.8, 9.6, z + q + 2.35)], "stone", np.array(MRB) * .92, (0, 3, z + 5)) for q in (0, 7.65)] + [strip_([(s * 14.8, 5.9 + y, z + 5 + x) for x, y in a], [(s * 14.8, 9.6, z + 5 + x) for x, y in a], "stone", np.array(MRB) * .92, (0, 3, z + 5))]
    o += [bx((0, 12, -36.4), (32, 25, .5), "stone", np.array(MRB) * .8, bev=0.0)] + [bx((s * 15.9, 6, 0), (.4, 12, 73), "stone", np.array(MRB) * .8, bev=0.0) for s in (1, -1)]
    V_ = parch(14.0, 6.6, 7)  # the vault
    for z in Z: o += rib_([(x, 14.6 + y, z) for x, y in V_], .42)
    for z in Z[:-1]:
        o.append(strip_([(x, 14.75 + y, z) for x, y in V_], [(x, 14.75 + y, z + 10) for x, y in V_], "plaster", (.62, .66, .78), (0, 12, z + 5)))
        for s in (1, -1): o += rib_([(s * x, 14.6 + y - .06, z + 5 + x / 7.0 * 5) for x, y in V_], .24)
    o += rib_([(0, 21.1, z) for z in (-30, 30)], .4)
    # the east end: three tall lights, a rose, and an altar with the sun on it
    o += [bx((s * 11.2, 5, -35.6), (7.8, 10, .8), "stone", MRB, bev=.0) for s in (1, -1)] + [bx((s * 6.2, 9, -35.6), (2.6, 18, .8), "stone", MRB, bev=.0) for s in (1, -1)] + [bx((s * 2.2, 5.6, -35.6), (.9, 7, .8), "stone", MRB, bev=.03) for s in (1, -1)] + [bx((0, .9, -35.6), (11, 2, .8), "stone", MRB, bev=.0)]
    for x in (-3.8, 0, 3.8): o += pane_((x, 4.9, -35.4), 2.4 if x else 3.2, 5.6, 0)
    q = lat([(.0005, 0), (4.1, 0)], "stained", (1, 1, 1), 28); v = q.v[:, [0, 2, 1]]; q.v = v; q.uvb = v; q.win = v[:, :2] + [0, .5]; q.t = q.t if normals(q.v, q.t)[:, 2].sum() > 0 else q.t[:, ::-1]; o += rot_all([q], 0, (0, 14.6, -35.3)) + [bx((np.cos(a) * 4.3, 14.6 + np.sin(a) * 4.3, -35.2), (1.15, .5, .6), "stone", MRB, (0, 0, np.degrees(a) + 90), bev=.04) for a in np.arange(24) * np.pi / 12] + [bx((np.cos(a) * 2.4, 14.6 + np.sin(a) * 2.4, -35.15), (3.3, .16, .3), "stone", MRB, (0, 0, np.degrees(a)), bev=.02) for a in np.arange(12) * np.pi / 6] + [bx((np.cos(a) * .95, 14.6 + np.sin(a) * .95, -35.1), (.52, .18, .34), "gold", GOLD, (0, 0, np.degrees(a) + 90), bev=.02) for a in np.arange(12) * np.pi / 6]
    o += [strip_([(x, 21.4, -35.7) for x in (-7.3, -4.4)], [(x, 9.5, -35.7) for x in (-7.3, -4.4)], "stone", MRB, (0, 14, 0)), strip_([(x, 21.4, -35.7) for x in (4.4, 7.3)], [(x, 9.5, -35.7) for x in (4.4, 7.3)], "stone", MRB, (0, 14, 0)), bx((0, 20.3, -35.6), (9, 3, .7), "stone", MRB, bev=.0), bx((0, 9.7, -35.6), (9, 1.8, .7), "stone", MRB, bev=.0)]
    o += [bx((0, .14 + k * .2, -31.6 - k * .5), (13.4 - k * 1.2, .3, 7.4 - k * 1.0), "marble", np.array(MRB) * (.92 + .04 * k), bev=.03) for k in range(3)] + [bx((0, 1.2, -33), (3.6, 1.1, 1.3), "marble", MRB, bev=.06), bx((0, 1.8, -33), (4.1, .16, 1.6), "gold", GOLD, bev=.04), bx((0, 1.3, -32.3), (1.7, 1.2, .04), "banner", RUB, bev=.005), sunburst((0, 3.6, -33.4), 1.7), bx((0, 2.6, -33.4), (.12, 1.8, .12), "gold", GOLD)]
    for s in (1, -1): o += [lat([(.22, .5), (.06, .7), (.05, 2.0), (.16, 2.1)], "gold", GOLD, 8, (s * 2.6, 0, -32.6)), lat([(.05, 2.1), (.05, 2.7)], "bone", (.9, .85, .72), 6, (s * 2.6, 0, -32.6))] + blaze((s * 2.6, 2.68, -32.6), .07, .26, 2)
    # stalls for the choir, facing one another
    for s in (1, -1):
        for t in (0, 1): o += [bx((s * (4.2 + t * 1.3), .14 + t * .26, -23.5), (1.2, .3 + t * .5, 9.4), "planks", (.5, .32, .2), bev=.02), bx((s * (3.68 + t * 1.3), .62 + t * .5, -23.5), (.1, .85, 9.4), "planks", (.55, .36, .22), bev=.02), bx((s * (3.6 + t * 1.3), 1.06 + t * .5, -23.5), (.4, .06, 9.4), "planks", (.6, .4, .25), (0, 0, s * -14), bev=.01)]
        o += [bx((s * 6.2, 1.9, -23.5), (.12, 3.0, 9.4), "planks", (.45, .29, .18), bev=.02), bx((s * 6.05, 3.4, -23.5), (.7, .16, 9.6), "planks", (.5, .33, .2), bev=.03)] + [bx((s * 6.1, 1.9, -28 + i * 1.5), (.16, 3.0, .12), "planks", (.6, .4, .25), bev=.01) for i in range(7)]
    # the west doors, with everything they could carry piled against them
    o += [bx((s * 9.6, 6, 35.7), (11.2, 12, .7), "stone", MRB, bev=.0) for s in (1, -1)] + [bx((0, 13.5, 35.7), (14.6, 16, .7), "stone", MRB, bev=.0)] + [p for p in rot_all(door((0, 0, 0), 3.8, 5.2), 180, (0, 0, 35.3))]
    for i in range(17): o += rot_all([bx((0, .46, 0), (2.5, .09, .42), "planks", (.5, .34, .22), bev=.015), bx((0, .78, -.24), (2.5, .5, .07), "planks", (.5, .34, .22), (-8, 0, 0), bev=.015)] + [bx((q * 1.1, .24, 0), (.09, .5, .5), "planks", (.45, .3, .2), bev=.015) for q in (1, -1)], r.uniform(-50, 50), (r.uniform(3.8, 12.5) * r.choice([1, -1]), 0, r.uniform(28, 34)))
    return o
@prop(h=9)
def nave_window():
    """one of the six. The light in it is borrowed"""
    return pane_((0, 4.0, 0), 5.0, 3.8, 0, "stained", .7) + [bx((0, 1.95, .1), (6.0, .35, .7), "stone", MRB, bev=.03)] + [bx((s * 2.65, 4.0, .05), (.4, 4.0, .5), "stone", MRB, bev=.03) for s in (1, -1)] + [bx((s * .85, 4.6, .06), (.13, 6.4, .2), "stone", MRB, bev=.02) for s in (1, -1)] + [bx((0, y, .06), (5.0, .12, .18), "stone", MRB, bev=.02) for y in (3.4, 5.6)] + rib_([(x, 5.9 + y, .05) for x, y in parch(5.5, 3.7, 7)], .42)
@prop(h=9)
def nave_broken():
    """and what is left of it"""
    r = RN(9); o = [bx((0, 1.95, .1), (6.0, .35, .7), "stone", MRB, bev=.03)] + [bx((s * 2.65, 4.0, .05), (.4, 4.0, .5), "stone", MRB, bev=.03) for s in (1, -1)] + [bx((-.9, 3.4, .06), (.13, 2.9, .2), "stone", MRB, (0, 0, 5), bev=.02), bx((.9, 2.7, .06), (.13, 1.4, .2), "stone", MRB, (0, 0, -7), bev=.02)] + rib_([(x, 5.9 + y, .05) for x, y in parch(5.5, 3.7, 7)], .42)
    for i in range(16):  # teeth of glass round the edge, and the rest on the floor
        a = r.uniform(0, 6.28); c = np.array([np.cos(a) * 2.45, 4.7 + np.sin(a) * 2.6, 0]) if i < 9 else np.array([r.uniform(-2.6, 2.6), .03, r.uniform(.5, 3.4)]); w = r.uniform(.25, .7); V = np.array([(0, 0, 0), (w, .1, 0), (w * .4, w * 1.1, 0)]) - [w * .4, w * .3, 0]; q = sh(V, np.array([[0, 1, 2], [0, 2, 1]]), "dark", [(.4, .1, .1), (.12, .16, .4), (.5, .38, .1), (.1, .3, .16)][i % 4]); o += rot_all([q], 0, c) if i < 9 else [setattr(q, "v", q.v @ rotm((90, r.uniform(0, 360), 0)).T + c) or q]
    return o
@prop(h=2)
def nave_shaft():
    """light coming in at a slant, with the dust in it. From a window at the origin, facing +z"""
    o = []
    for k, (w, g) in enumerate(((5.0, 1.0), (3.4, .8), (1.8, .6))):
        A = [(-w / 2, 2.2 + k * .5, .3), (-w / 2, 8.6 - k * .7, .3)]; B = [(-w / 2 - .6, .05, 6.4 + k * .6), (-w / 2 - .6, .05, 13.4 - k * .8)]
        for x in (0, w): q = two(sh(np.array([(a + x, b, c) for a, b, c in A] + [(a + x * 1.24, b, c) for a, b, c in B]), np.array([[0, 1, 3], [0, 3, 2]]), "shaft", (1, 1, 1), False)); q.uv = np.tile(np.array([[0, 0], [1, 0], [0, 1], [1, 1]], float), (2, 1)); o.append(q)
    return o
@prop(h=10)
def nave_ring():
    """a hoop of candles on a chain, hung nine metres up"""
    v, t = lathe([(1.7, 8.6), (1.82, 8.6), (1.82, 8.78), (1.7, 8.78), (1.7, 8.6)], 22); o = [sh(v, t, "iron", IRONC, False), bx((0, 12.6, 0), (.05, 6.6, .05), "iron", IRONC, bev=.005)] + [beam_((np.sin(a) * 1.76, 8.7, np.cos(a) * 1.76), (0, 10.4, 0), .035, "iron", IRONC, bev=.004) for a in np.arange(4) * 1.571]
    for i in range(12): a = i / 12 * 6.283; p = (np.sin(a) * 1.76, 8.78, np.cos(a) * 1.76); o += [lat([(.045, 8.78), (.04, 9.08)], "bone", (.9, .85, .72), 5, (p[0], 0, p[2]))] + blaze((p[0], 9.06, p[2]), .06, .22, 2)
    return o

@prop((0, 0, .8, .3, 0), h=1.7)
def pavise():
    """a shield that stands up by itself, so that somebody can stand behind it"""
    r = RN(41); o = []
    for i in range(5): x = (i - 2) * .29; o.append(bx((x, .92 + .03 * (i % 2), -.42 * x * x), (.29, 1.72 + .07 * (i % 3), .06), "planks", np.array((.5, .15, .11)) * r.uniform(.85, 1.1), (-9, -x * 34, 0), bev=.012, jit=.008, seed=i))
    o += [bx((0, y, .07 - (y - .9) * .16 - .05), (1.36, .09, .05), "iron", IRONC, (-9, 0, 0), bev=.01) for y in (.38, 1.42)] + [sunburst((0, .96, .06), .52)] + [beam_((s * .36, 1.35, -.14), (s * .5, 0, -.95), .07, col=DWOOD) for s in (1, -1)] + [beam_((-.46, .5, -.62), (.46, .5, -.62), .05, col=DWOOD)]
    return o
@prop((0, 0, 1.5, .5, 0), h=1.3)
def stakes():
    """sharpened that morning. The shavings are still white"""
    r = RN(43); o = [org(cap((-1.7, .42, 0), (1.7, .4, 0), .1, .085), (-1.9, .25, -.16), (1.9, .58, .16), .06, 90, "bark", (.62, .5, .38))]
    for i in range(9):
        x = -1.5 + i * .375 + r.normal() * .04; k = 1 if i % 2 else -1; a, b = np.array([x, .02, -.62 * k]), np.array([x + r.normal() * .06, 1.12 + r.uniform(-.1, .16), .66 * k]); u = (b - a) / np.linalg.norm(b - a)
        o += [org(cap(a, b, .055, .05), np.minimum(a, b) - .08, np.maximum(a, b) + .08, .045, 60, "bark", np.array((.66, .53, .4)) * r.uniform(.85, 1.1)), org(cap(b, b + u * .24, .05, .004), np.minimum(b, b + u * .24) - .07, np.maximum(b, b + u * .24) + .07, .03, 50, "planks", (1.0, .86, .62))]
    return o + rope((-.4, .5, .1), (-.4, .3, -.1), .05) + rope((.75, .5, .1), (.75, .3, -.1), .05)
@prop(circles=((0, 0, 1.25),), h=3)
def war_drum():
    """somebody large was generous"""
    r = RN(47); o = [lat([(.001, 2.02), (1.0, 1.98), (1.08, 1.9), (1.0, 1.5), (.82, .9), (.5, .52), (.001, .45)], "hide" if "hide" in globals() else "leather", (.72, .62, .48), 26), lat([(1.06, 1.86), (1.14, 1.84), (1.14, 1.96), (1.06, 1.98)], "bone", BN, 26)]
    for i in range(12): a = i * np.pi / 6; d = np.array([np.sin(a), 0, np.cos(a)]); o.append(tusk([tuple(d * 1.12 + [0, 1.93, 0]), tuple(d * 1.12 + [0, 1.35, 0]), tuple(d * .86 + [0, .72, 0]), tuple(d * .4 + [0, .36, 0])], .055, np.array(BN) * r.uniform(.8, 1.05), 90))
    for i in range(4): a = i * np.pi / 2 + .78; d = np.array([np.sin(a), 0, np.cos(a)]); o.append(tusk([tuple(d * .5 + [0, .6, 0]), tuple(d * 1.0 + [0, .55, 0]), tuple(d * 1.28 + [0, .1, 0]), tuple(d * 1.34 + [0, -.1, 0])], .11, BN, 120))
    for s in (1, -1): v, t = longbone(np.array([s * .2, 2.1, -.45]), np.array([s * .5, 2.12, .35]), .045); o.append(sh(v, t, "bone", np.array(BN) * 1.05, False))
    return o + skulls(4, 1.16, 1.5, 1.5, 0.)
@prop(h=1)
def rope_bridge():
    """doors, mostly, and somebody's floor. Nine metres of it, from one window to the next"""
    r = RN(53); L_, o = 9.4, []; y = lambda t: -1.5 * t * (1 - t)
    for i in range(24):
        t = (i + .5) / 24; o.append(bx((r.normal() * .04, y(t), t * L_), (.86 + r.uniform(-.08, .1), .06, .33), "planks", np.array((.62, .46, .3)) * r.uniform(.7, 1.15), (r.normal() * 3, r.normal() * 5, r.normal() * 3), bev=.008))
    for s in (1, -1):
        for h, w in ((-.02, .03), (.92, .026)):
            q = [np.array([s * .44, y(t) + h, t * L_]) for t in np.linspace(0, 1, 9)]; o += [beam_(q[i], q[i + 1], w * 1.6, "cloth", (.56, .46, .32)) for i in range(8)]
        o += [beam_((s * .44, y(t), t * L_), (s * .44, y(t) + .92, t * L_), .03, "cloth", (.56, .46, .32)) for t in np.linspace(.06, .94, 9)]
    return o + [bx((.46, y(.36) + .5, .36 * L_), (.03, .5, .7), "cloth", (.72, .3, .24), (0, 0, 4)), bx((-.46, y(.7) + .55, .7 * L_), (.03, .42, .5), "cloth", (.36, .5, .66), (0, 0, -5))]
def heap_(seed):
    """whatever was in the front room"""
    r = RN(seed); o = [bx((0, .25, 0), (5.6, .5, 1.0), "planks", np.array(DWOOD) * 1.5, bev=.03)]; OAK_ = np.array((.86, .6, .38))
    def table(c, rot, k=1.0):
        M = rotm(rot); P_ = [bx((0, .74, 0), (1.7 * k, .07, .9 * k), "planks", OAK_ * r.uniform(.8, 1.3), bev=.01)] + [bx((sx * .72 * k, .36, sz * .34 * k), (.08, .72, .08), "planks", OAK_ * .7) for sx in (1, -1) for sz in (1, -1)]
        for q in P_: q.v = (q.v - [0, .4, 0]) @ M.T + c
        return P_
    o += table(np.array([-1.9, .85, .1]), (78, 0, 8)) + table(np.array([1.6, 1.05, -.05]), (100, 6, -12), 1.1) + table(np.array([.1, 1.35, .1]), (20, 30, 160), .8)
    for x, w, h, t, c in ((-2.6, .9, 2.0, 9, (.95, .4, .28)), (-.75, .95, 2.1, -7, (.42, .72, .66)), (.55, .9, 1.9, 13, (1.0, .84, .5)), (2.35, .95, 2.05, -11, (.46, .5, .86))):  # their own front doors
        o += [bx((x, h / 2 + .05, .42 + r.uniform(-.06, .06)), (w, h, .09), "planks", c, (-14 + r.uniform(-4, 4), r.uniform(-6, 6), t), bev=.02), bx((x + .28, h / 2, .5), (.05, .05, .07), "iron", IRONC)]
    for x, y, z in ((-2.3, 1.5, -.2), (1.05, 1.65, 0), (2.5, .85, -.5)): v, t = lathe([(.001, 0), (.27, 0), (.33, .28), (.33, .52), (.27, .8), (.001, .8)], 14); M = rotm((r.uniform(60, 100), r.uniform(0, 90), 0)); o.append(sh((v - [0, .4, 0]) @ M.T + [x, y, z], t, "planks", (.8, .56, .36), False))
    for i in range(7): x = -2.7 + i * .9; o.append(org(noise(ell((x, .22 + .3 * (i % 2), -.55), (.46, .2, .28)), .02, 9, i), (x - .6, -.1, -.95), (x + .6, .8, -.1), .09, 70, "cloth", np.array((.92, .84, .66)) * r.uniform(.85, 1.1)))  # flour sacks, and not all of it flour
    o += [beam_((x, .2, .55), (x + r.normal() * .3, 1.7 + r.uniform(-.2, .4), .95), .08, col=DWOOD) for x in np.linspace(-2.6, 2.6, 6)] + [bx((-1.1, .5, .62), (2.4, .5, .4), "planks", OAK_ * 1.1, (0, 0, 3), bev=.02), bx((-1.1, .95, .82), (2.4, .6, .07), "planks", OAK_ * 1.1, (8, 0, 3), bev=.02)]  # a pew
    return o
@prop((0, 0, 2.9, .6, 0), h=1.7)
def street_wall(): return heap_(61)
# ------------------------------------------------------------------ what grows, and what gets left lying about
def spikes_(cols, seed, n, h0, h1, wide, leaf=(.2, .27, .14), rad=.8, far=False):
    """heather, lavender: a stem, and a brush of colour up the top half of it. Close by, the brush is florets"""
    r = RN(seed); V, T, C_, F_ = [], [], [], []; b_ = Bunch(seed)
    for i in range(n):
        a = r.uniform(0, 6.28); p = np.array([np.sin(a), 0, np.cos(a)]) * np.sqrt(r.random()) * rad; h = r.uniform(h0, h1); l = np.array([r.normal(), 0, r.normal()]) * .13 * h; c = np.array(cols[r.integers(len(cols))]) * r.uniform(.8, 1.15); turn = r.uniform(0, 3.14, 2)
        if not far:
            P_ = lambda t: p + l * t + [0, h * t, 0]; b_.free = h * .8; b_.beat = turn[0] / 3.15; b_.stalk([p, P_(.5), P_(.97)], .0052, .0035, leaf, 3); W_ = 5
            for w in range(W_):
                t = .46 + .50 * w / (W_ - 1); b_.free = h * .8 * t * t; k_ = wide * (1.05 - .55 * abs(w / (W_ - 1) - .35))
                for q in range(4): g = turn[0] + q * 1.571 + w * .8; b_.bud(P_(t), (np.sin(g), 1.05, np.cos(g)), k_ * 1.75, k_ * .36, c * b_.r.uniform(.82, 1.15))
            b_.free = 0.0
            for q in range(2): b_.leaf(P_(.05 + .16 * q), turn[1] + q * 2.6, h * .30, h * .022, 58, .3, np.array(leaf) * 1.1)
            continue
        for k in range(2):
            f = turn[k] + k * 1.57; s = np.array([np.sin(f), 0, np.cos(f)]); b = len(V); V += [p - s * .009, p + s * .009, p + l * .5 + [0, h * .5, 0]]; T.append([b, b + 1, b + 2]); C_ += [np.array(leaf) * .7, np.array(leaf) * .7, leaf]; F_ += [[turn[0] / 3.15, h * .8 * q * q] for q in (0, 0, .5, .42, .63, .63, 1)]
            b = len(V); V += [p + l * .42 + [0, h * .42, 0], p + l * .65 + [0, h * .62, 0] - s * wide, p + l * .65 + [0, h * .62, 0] + s * wide, p + l + [0, h, 0]]; T += [[b, b + 1, b + 2], [b + 1, b + 3, b + 2]]; C_ += [c * .7, c, c, c * 1.15]
    if not far: return b_.piece()
    q = Piece(np.array(V), np.array(T), B0, "petal", np.clip(np.array(C_), 0, 1)); q.flat = False; q.uv = np.array(F_); q.n = np.tile([0, 1., 0], (len(V), 1)); return q
@prop(h=.6)
def heather(far=False): return [spikes_(((.5, .2, .46), (.62, .28, .54), (.4, .18, .42), (.56, .34, .5)), 61, 84, .26, .58, .034, far=far), org(noise(ell((0, .02, 0), (.7, .16, .7)), .05, 7), (-.9, -.1, -.9), (.9, .3, .9), .12, 120, "cloth", (.16, .19, .12))]
@prop(h=.7)
def lavender(far=False): return [spikes_(((.42, .3, .82), (.52, .4, .92), (.36, .26, .7)), 62, 70, .4, .72, .03, (.3, .38, .3), .62, far)]
@prop(h=.7)
def poppies(far=False): return bloom((("poppy", (.95, .1, .05)), ("poppy", (.85, .08, .04)), ("poppy", (1.0, .22, .08))), 63, 46, .4, .74, (.050, .078), far)
@prop(h=2)
def sunflowers(far=False):
    b = Bunch(64, far); r = b.r
    for i in range(5):
        x, z = [(0, 0), (.5, .22), (-.46, .3), (.16, -.5), (-.36, -.34)][i]; h = r.uniform(1.35, 1.95); t = np.array([x + r.normal() * .05, h, z + .1]); up = rotm((62 + r.uniform(-9, 9), r.uniform(-14, 14), 0)) @ np.array([0, 1.0, 0])
        b.free = h * .28; b.beat = i * .2; b.stalk([(x, -.05, z), (x, h * .5, z), (x + (t[0] - x) * .6, h * .93, z + .02), t - up * .012], .026, .016, (.26, .39, .14), 7); b.head(t, up, r.uniform(.25, .30), "sun", (1.0, .72, .08))
        for k in range(5): a = r.uniform(0, 1.2) + k * 2.4; b.free = h * .28 * (.18 + .15 * k) ** 2; b.petal(np.array([x, h * (.18 + .15 * k), z]), np.array([np.sin(a), 0, np.cos(a)]), np.array([0, 1.0, 0]), 30, .40 - .035 * k, .115 - .01 * k, 0, .55, np.array((.25, .42, .15)) * r.uniform(.85, 1.12), (0, .12, .34, .6, .82, 1.0), .10, .22)
    return [b.piece()]
def hung(x, w, h, col, r, y=2.02, wide=lambda t: 1.0, lean=lambda t: 0.0, n=15, m=13, pegs=2, deep=.035, top=0.0):
    """a piece of cloth on a line: it sags between its pegs, and the folds start from them. wide and lean say what sort of thing it is"""
    u, t = np.meshgrid(np.linspace(-1, 1, n), np.linspace(0, 1, m)); u, t = u.ravel(), t.ravel(); W_ = np.array([wide(k) for k in t]) * w / 2; k = np.pi * (pegs - 1) if pegs > 1 else np.pi; a, b, c = r.uniform(0, 6.28, 3); sag = .035 * w * np.abs(np.sin((u + 1) / 2 * k)) * (1 - t) ** 2
    z = deep * (np.sin(u * (2.6 + 2.2 * w) + a) * (.25 + .75 * t) + .45 * np.sin(u * (6.1 + 3 * w) + b + t * 1.7) * t) + .10 * h * np.sin(t * 1.7 + c * .1) * t; V = np.stack([x + u * W_ + np.array([lean(k_) for k_ in t]) * w, y - top - sag - t * h - .012 * np.sin(u * 5 + c) * t, z], 1)
    p = sh(V, quads(grid(m, n, False)), "cloth", col, False); p = two(p)
    return [p] + [bx((x + q * w * .46 * wide(0), y + .012, 0), (.022, .085, .03), "planks", (.8, .68, .48), bev=.004) for q in (np.linspace(-1, 1, pegs) if pegs > 1 else (0,)) if not top]
@prop(circles=((-2.4, 0, .12), (2.4, 0, .12)), h=2)
def washing():
    """it was a good drying day"""
    r = RN(65); L = (.78, .73, .64); o = [beam_((s * 2.4, -.2, 0), (s * 2.45, 2.15, 0), .09, col=WOOD) for s in (1, -1)] + rope((-2.44, 2.05, 0), (2.44, 2.05, 0), .014, .05)
    o += hung(-1.62, 1.15, 1.35, (.80, .765, .69), r, n=25, m=17, pegs=3, deep=.05)  # a sheet
    B_ = (.40, .53, .76); o += hung(-.50, .52, .74, B_, r, wide=lambda t: 1.0 + .12 * t) + hung(-.835, .19, .56, B_, r, lean=lambda t: -.55 * t, n=7, m=9, top=.03) + hung(-.165, .19, .56, B_, r, lean=lambda t: .55 * t, n=7, m=9, top=.03)  # a shirt, by the shoulders
    o += hung(.36, .52, .80, L, r, wide=lambda t: .62 + .38 * min(1, t * 3.2), n=13)  # an apron
    R_ = (.48, .17, .12); o += hung(.98, .46, .26, R_, r, n=11, m=5) + hung(.86, .215, .72, R_, r, wide=lambda t: 1.0 - .18 * t, lean=lambda t: -.12 * t, n=8, m=11, top=.24) + hung(1.10, .215, .66, R_, r, wide=lambda t: 1.0 - .18 * t, lean=lambda t: .10 * t, n=8, m=11, top=.24)  # and what goes under it
    for x in (1.46, 1.68): o += hung(x, .13, .56, (.80, .72, .52), r, wide=lambda t: 1.0 - .25 * min(t, .75) + .5 * max(0, t - .75), lean=lambda t: 3.2 * max(0, t - .80), n=6, m=14, pegs=1, deep=.012)
    return o + hung(2.05, .34, .42, L, r, n=9, m=9)
@prop(h=.6)
def foxfire():
    """it lights up rotten wood, and people who follow it"""
    r = RN(66); o = [org(noise(cap((-.75, .1, 0), (.7, .13, .1), .17, .12), .03, 7, 4), (-1.1, -.2, -.4), (1.1, .5, .5), .075, 170, "bark", (.5, .46, .4))]
    for i in range(17): x = r.uniform(-.8, .75); z = r.uniform(-.24, .3); s = r.uniform(.4, 1.0); y = .16 if abs(z) < .12 else 0.0; o += [lat([(.02 * s, 0), (.014 * s, .17 * s)], "bone", (.6, .72, .66), 5, (x, y, z)), lat([(.001, .15 * s), (.085 * s, .14 * s), (.07 * s, .19 * s), (.001, .235 * s)], "holy", (.12, .75, .62), 7, (x, y, z))]
    return o
@prop(h=.5)
def toadstools(): return [q for x, z, s in ((0, 0, 1.5), (.3, .14, 1.0), (-.24, .22, 1.15), (.08, -.3, .8), (-.34, -.16, .7), (.42, -.2, .6)) for q in (lat([(.045 * s, 0), (.03 * s, .05 * s), (.028 * s, .22 * s), (.05 * s, .2 * s)], "bone", (.92, .88, .78), 8, (x, 0, z)), lat([(.001, .19 * s), (.13 * s, .18 * s), (.125 * s, .22 * s), (.08 * s, .285 * s), (.001, .31 * s)], "cloth", (.86, .1, .06), 10, (x, 0, z)), *[pb((x + np.sin(a) * .078 * s, .275 * s - .012 * (k % 2) * s, z + np.cos(a) * .078 * s), (.03 * s, .012 * s, .03 * s), "bone", (.98, .95, .88), (18, np.degrees(a), 0)) for k, a in enumerate(np.arange(6) * 1.047)])]
@prop(circles=((0, 0, .45),), h=1.4)
def crystals(): r = RN(67); return cluster_(r, "holy", (.2, .52, .95), ((0, 0, 1.25, .150), (1.0, .27, .84, .105), (2.6, .30, .98, .115), (4.1, .28, .70, .095), (5.3, .33, .58, .080), (3.4, .46, .42, .070)), 9) + [org(noise(ell((0, .0, 0), (.78, .16, .72)), .06, 5), (-1.1, -.2, -1.1), (1.1, .4, 1.1), .1, 140, "rock", (.7, .76, .84))]
@prop(circles=((-2.6, 0, .15), (2.6, 0, .15)), h=3.4)
def prayer_flags():
    r = RN(68); o = [beam_((s * 2.6, -.3, 0), (s * 2.7, 3.3 - (s > 0) * .5, 0), .1, col=DWOOD) for s in (1, -1)] + rope((-2.68, 3.2, 0), (2.68, 2.7, 0), .018, .16); cs = ((.2, .4, .8), (.93, .92, .88), (.82, .22, .16), (.3, .6, .34), (.95, .76, .26))
    for i in range(13): t = (i + .7) / 14; x = -2.66 + 5.32 * t; y = 3.2 - .5 * t - .64 * t * (1 - t); w = .15; o.append(sheet((x - w, y, 0), (x + w, y - .03, 0), (x - w + .02, y - .4, .1 + .06 * np.sin(i)), (x + w, y - .42, .06 + .08 * np.cos(i * 1.7)), 3, 3, .03, "cloth", cs[i % 5]))
    return o + [org(noise(ell((s * 2.6, .02, 0), (.42, .3, .42)), .05, 8), (s * 2.6 - .6, -.2, -.6), (s * 2.6 + .6, .5, .6), .1, 80, "rock", (.8, .82, .86)) for s in (1, -1)]
@prop(h=1)
def roses(far=False):
    r = RN(69); C = r.normal(size=(46, 3)); C = C / np.linalg.norm(C, axis=1, keepdims=True) * r.uniform(.25, .95, (46, 1)) ** .6 * [.52, .36, .52] + [0, .42, 0]; p = cards(C, r.normal(size=(46, 3)), r.uniform(.18, .3, 46), "leaf", (.26, .4, .2), r); p.n = np.repeat(np.array([U(c + [0, .15, 0]) for c in C]), 4, 0); b = Bunch(69, far)
    for i in range(18):
        a, e = i * 2.4 + r.uniform(-.3, .3), (.12, .5, .9, .3, .7, 1.2)[i % 6] + r.uniform(-.1, .1); d = np.array([np.sin(a) * np.cos(e), np.sin(e), np.cos(a) * np.cos(e)]); c = d * [.55, .42, .55] + [0, .42, 0]; b.stalk([(d[0] * .12, .1, d[2] * .12), d * [.36, .25, .36] + [0, .38, 0], c - d * .01], .011, .006, (.24, .30, .12))
        b.head(c, d + [0, .3, 0], r.uniform(.066, .088), "rose", (.93, .90, .84) if i % 3 else (.74, .05, .09)); b.leaf(c - d * .06, a + 1.1, .10, .028, 20)
    return [p, b.piece()]
for f_ in (flowers0, flowers1, flowers2, poppies, sunflowers, roses, heather, lavender, bush, fern): (lambda f: P.__setitem__(f.__name__ + "_far", lambda: f(True)))(f_)
@prop(circles=((0, 0, .5),), h=1.2)
def obsidian(): r = RN(70); return [bx((np.sin(a) * d, h * .28, np.cos(a) * d), (h * .36, h * 1.15, h * .2), "iron", np.array((.1, .085, .11)) * r.uniform(.8, 1.3), (np.cos(a) * d * 52, r.uniform(0, 180), -np.sin(a) * d * 52), bev=.02, jit=.05, seed=i, taper=.2) for i, (a, d, h) in enumerate(((0, 0, 1.2), (.9, .4, .8), (2.3, .42, .95), (3.9, .4, .62), (5.2, .46, .7)))] + [pb((np.sin(a) * .3, .03, np.cos(a) * .3), (.3, .05, .06), "ember", (1, .3, .06), (0, np.degrees(a), 0)) for a in np.arange(5) * 1.257]
@prop(h=1.6)
def leavings():
    """nobody came back for it"""
    r = RN(72); o = []
    for i in range(6): x, z = r.uniform(-1.3, 1.3), r.uniform(-1.0, 1.0); t = np.array([r.uniform(-.5, .5), r.uniform(1.0, 1.7), r.uniform(-.5, .5)]); b = np.array([x, -.1, z]); o += [beam_(b, b + t, .04, col=np.array(DWOOD) * r.uniform(.9, 1.5)), bx(b + t * 1.05, (.05, .2, .02), "iron", (.4, .34, .3), tuple(r.uniform(-20, 20, 3)), taper=.1)]
    for x, z, rot, c in ((-.7, .4, (68, 20, 6), (.5, .12, .08)), (.8, -.3, (-74, 50, 0), (.46, .4, .32)), (.2, .8, (82, -30, 10), (.3, .1, .08))): o += [bx((x, .2, z), (.62, .82, .05), "planks", c, rot, bev=.03), bx((x, .2, z), (.2, .2, .1), "iron", IRONC, rot, bev=.05)]
    v, t = lathe([(.17, 0), (.165, .1), (.12, .19), (.001, .22)], 12); return o + [sh(v @ rotm((r.uniform(50, 130), 0, r.uniform(0, 90))).T + [x, .12, z], t, "iron", (.42, .36, .32), False) for x, z in ((-.2, -.6), (1.0, .5))]
def candle_(x, z, h, r, rn, lit=True, y=0.0, wax=(.86, .80, .64)):
    """a candle that has been burning for a while: a pool at the foot, runs down the side, a hollow at the top, a black wick and a flame"""
    H = [(r * 1.75, .001), (r * 1.60, .006), (r * 1.08, .014)] + [(r * (1.02 - .05 * q), .014 + (h - .020) * q) for q in (.18, .36, .54, .72, .88)] + [(r * .99, h - .002), (r * .90, h + .002), (r * .70, h - .008), (.001, h - .012)]; seg = 16; p = lat(H, "smooth", wax, seg); v = p.v; a = np.arctan2(v[:, 0], v[:, 2]); q = np.hypot(v[:, 0], v[:, 2]); out = np.zeros(len(v))
    for _ in range(4): t, w, low = rn.uniform(-3.14, 3.14), rn.uniform(.16, .30), h * rn.uniform(.1, .7); d = np.abs((a - t + np.pi) % (2 * np.pi) - np.pi); out += np.exp(-(d / w) ** 2) * r * .24 * np.clip((v[:, 1] - low) / (.12 * h + .004), 0, 1) * (q > r * .85) * (1 + .5 * np.exp(-((v[:, 1] - low) / (.10 * h + .004)) ** 2))
    k = (1 + out / np.maximum(q, 1e-6))[:, None]; p.v = np.where(np.array([1, 0, 1]) > 0, v * k, v) + [x, y, z]; p.uvb = p.v; hot = np.clip((v[:, 1] - h * .55) / (h * .45), 0, 1)[:, None] ** 2 * (1.0 if lit else 0.0); foot = np.clip(1 - v[:, 1] / .03, 0, 1)[:, None]; p.c = np.clip(np.array(wax)[None] * (1 - .22 * foot) * (1 - hot * .5) + np.array((1.0, .70, .34))[None] * hot * .5, 0, 1); top = y + h - .012; o = [p, lat([(.0032, 0), (.0024, .026), (.001, .028)], "smooth", (.06, .05, .05), 5, (x, top, z))]
    if lit: f = lat([(.001, .0), (.0085, .012), (.0100, .024), (.0060, .046), (.001, .074)], "ember", (1, .66, .28), 9, (x, top + .016, z)); f.v = f.v + np.array([.012, 0, .004]) * (np.clip((f.v[:, 1] - top - .03) / .06, 0, 1) ** 2)[:, None] * rn.uniform(-1, 1); o.append(f)
    return o
@prop(h=.5)
def votives():
    """for somebody. The wax has been here longer than the name has"""
    r = RN(73); o = []
    for i in range(9): a = i * 2.4; q = .07 + .045 * i; o += candle_(np.sin(a) * q, np.cos(a) * q * .8, r.uniform(.07, .24), r.uniform(.026, .038), r, i % 4 != 3)
    cup = lat([(.001, .002), (.062, .002), (.070, .012), (.066, .030), (.082, .075), (.088, .130), (.084, .160), (.078, .158), (.080, .130), (.074, .080), (.001, .070)], "smooth", (.56, .10, .07), 20, (.42, 0, .22)); band = lat([(.0885, .118), (.0905, .124), (.0905, .134), (.0880, .140)], "gold", GOLD, 20, (.42, 0, .22))
    return o + [cup, band] + candle_(.42, .22, .055, .040, r, True, .070) + [loaf_(-.36, .0, .3, 1.0, .85)]  # and somebody has left bread
@prop(circles=((0, 0, .12),), h=2.4)
def crook():
    """so that nobody gets lost"""
    return [beam_((0, -.3, 0), (0, 2.1, 0), .07, col=WOOD), beam_((0, 2.08, 0), (.12, 2.32, 0), .055, col=WOOD), beam_((.11, 2.3, 0), (.38, 2.3, 0), .05, col=WOOD), beam_((.37, 2.31, 0), (.4, 2.12, 0), .03, "iron", IRONC), bx((.4, 1.93, 0), (.18, .24, .18), "lit", (1, .72, .34), bev=.02), bx((.4, 2.08, 0), (.26, .05, .26), "iron", IRONC), bx((.4, 1.79, 0), (.24, .04, .24), "iron", IRONC)] + [bx((.4 + sx * .1, 1.93, sz * .1), (.02, .28, .02), "iron", IRONC, bev=.003) for sx in (1, -1) for sz in (1, -1)]
# ------------------------------------------------------------------ places that want a particular pair of hands
@prop((-2.1, -.6, .35, 2.3, 0), (2.1, -.6, .35, 2.3, 0), (0, -2.8, 2.4, .35, 0), h=4)
def strongroom():
    """somebody built this to keep something in, or everybody out"""
    o = [bx((s * 2.1, 1.5, -.6), (.7, 3.4, 4.6), "stone", STONE, bev=.06) for s in (1, -1)] + [bx((0, 1.5, -2.8), (4.6, 3.4, .7), "stone", STONE, bev=.06), bx((0, 2.9, 1.5), (4.8, .8, .8), "stone", STONE, bev=.08), bx((0, 3.5, -.6), (5.3, .5, 5.2), "slab", DST, bev=.1), bx((0, .06, -.5), (4.0, .2, 4.4), "slab", np.array(DST) * .8)]
    o += [bx((s * 1.4, 1.3, 1.6), (.9, 2.8, .7), "stone", np.array(STONE) * .9, bev=.05) for s in (1, -1)] + [bx((s * 2.3, 1.0, 2.0), (.8, 2.2, .7), "stone", STONE, (12, 0, 0), bev=.06) for s in (1, -1)] + [bx((0, 3.0, 1.95), (.7, .5, .1), "iron", IRONC, bev=.04), bx((0, 1.2, -2.0), (3.2, 2.4, .1), "dark", (.02, .02, .025))]
    return o + [bx((x, 3.86, z), (.6, .3, .6), "slab", DST, (0, 20 * x, 0), bev=.05, jit=.04) for x, z in ((-2, -2), (1.6, .8), (.2, -1.6))]
@prop(h=2.6)
def strong_door():
    """hinged at the left"""
    return [bx((.95, 1.25, 0), (1.9, 2.5, .16), "iron", np.array(IRONC) * .8, bev=.02)] + [bx((.95, y, .1), (1.86, .16, .06), "iron", IRONC, bev=.015) for y in (.3, 1.25, 2.2)] + [bx((x, 1.25, .1), (.12, 2.4, .05), "iron", IRONC, bev=.015) for x in (.12, .95, 1.78)] + [bx((1.5, 1.25, .16), (.34, .44, .1), "iron", (.5, .42, .28), bev=.04)]
@prop(h=.8)
def mound():
    """turned over not long ago, by somebody in a hurry"""
    r = RN(81); return [org(noise(ell((0, -.05, 0), (1.25, .52, .85)), .09, 3, 4), (-1.6, -.3, -1.2), (1.6, .8, 1.2), .075, 900, "dirt", (.52, .4, .3))] + [org(noise(ell((np.sin(a) * 1.25, .02, np.cos(a) * .9), (.16, .11, .14)), .03, 6, i), (np.sin(a) * 1.25 - .3, -.15, np.cos(a) * .9 - .3), (np.sin(a) * 1.25 + .3, .3, np.cos(a) * .9 + .3), .07, 40, "rock", np.array((.6, .57, .52)) * r.uniform(.8, 1.1)) for i, a in enumerate(np.arange(7) * .9)] + [beam_((.5, .2, -.1), (.62, 1.05, -.16), .05, col=WOOD), beam_((.4, .78, -.12), (.82, .84, -.18), .04, col=WOOD)]
@prop(circles=((0, 0, 2.4),), h=1.6)
def briars():
    """it has been trying to keep people out for years, and it is very good at it"""
    r = RN(82); o = []
    for i in range(26):
        a = r.uniform(0, 6.28); d = r.uniform(1.5, 2.6); q = []; x = a
        for t in np.linspace(0, 1, 6): x += r.uniform(.1, .32); rr = d + r.normal() * .22; q.append((np.sin(x) * rr, max(-.05, np.sin(t * 3.14) * r.uniform(.7, 1.6)), np.cos(x) * rr))
        q = np.array(q); o.append(org(path(q, [.055, .05, .045, .04, .03, .012]), q.min(0) - .12, q.max(0) + .12, .06, 130, "bark", np.array((.36, .24, .2)) * r.uniform(.7, 1.2)))
        for j in range(1, 5): c = q[j]; v = r.normal(size=3); v /= np.linalg.norm(v); o.append(bx(c + v * .09, (.03, .17, .03), "bark", (.55, .36, .26), _al(v), bev=0.0, taper=.05))
    return o
@prop(h=.4)
def old_plate():
    """there is room on it for a good many people to stand"""
    r = RN(83); o = [lat([(.001, .2), (2.5, .2), (2.62, .14), (2.66, -.2)], "slab", np.array(DST) * 1.05, 30), lat([(2.8, .06), (3.15, .05), (3.2, -.2), (2.75, -.2)], "slab", np.array(DST) * .8, 30)]
    for i in range(12): a = i * np.pi / 6; o += [bx((np.sin(a) * 1.85 + s * .09 * np.cos(a), .215, np.cos(a) * 1.85 - s * .09 * np.sin(a)), (.11, .03, .28), "slab", np.array(DST) * .5, (0, np.degrees(a), 0), bev=.01) for s in (1, -1)]
    return o + [pb((np.sin(a) * .7, .205, np.cos(a) * .7), (.05, .03, .5), "soul", PALE, (0, np.degrees(a), 0)) for a in np.arange(6) * 1.047]
@prop(h=1)
def cellar_hatch():
    """two doors in the ground, and steps going down"""
    o = [bx((s * 1.0, .16, 0), (.2, .42, 2.3), "stone", STONE, bev=.04) for s in (1, -1)] + [bx((0, .16, -1.15), (2.2, .42, .2), "stone", STONE, bev=.04), bx((0, .02, 0), (1.85, .05, 2.2), "dark", (.008, .009, .012))] + [bx((0, .1 - i * .02, 1.0 - i * .26), (1.8, .05, .26), "stone", np.array(STONE) * (.8 - i * .16), bev=.01) for i in range(4)]
    for s in (1, -1): o += [bx((s * 1.52, .66, 0), (.09, 1.0, 2.1), "planks", WOOD, (0, 0, s * -38), bev=.015)] + [bx((s * 1.5, .68, z), (.12, .9, .1), "iron", IRONC, (0, 0, s * -38), bev=.01) for z in (-.7, .7)]
    return o + [beam_((-.75, -.1, -1.0), (-.75, .95, -1.0), .05, col=DWOOD), beam_((-.75, .95, -1.0), (-.55, .95, -1.0), .04, col=DWOOD), bx((-.52, .74, -1.0), (.15, .2, .15), "lit", (1, .72, .34), bev=.02), bx((-.52, .86, -1.0), (.21, .04, .21), "iron", IRONC)]
@prop(circles=((0, 0, .3),), h=6)
def cage_post():
    """high enough that people would see it from the road"""
    return [bx((0, 2.9, 0), (.3, 6.4, .3), "planks", DWOOD, jit=.02), bx((.95, 5.75, 0), (2.5, .24, .24), "planks", DWOOD), beam_((.05, 4.7, 0), (1.0, 5.65, 0), .16, col=DWOOD)] + [beam_((0, .5, 0), (np.sin(a) * .9, -.1, np.cos(a) * .9), .16, col=DWOOD) for a in np.arange(4) * 1.57]
@prop(h=2.2)
def cage():
    """hung from the top. The origin is where the chain is"""
    o = [bx((0, -.45, 0), (.05, .9, .05), "iron", IRONC, bev=0.0), lat([(.08, -.9), (.5, -1.05), (.52, -1.12), (.08, -1.0)], "iron", IRONC, 12), lat([(.001, -2.98), (.56, -2.96), (.58, -3.06), (.001, -3.06)], "iron", IRONC, 12)]
    return o + [beam_((np.sin(a) * .52, -1.08, np.cos(a) * .52), (np.sin(a) * .56, -2.98, np.cos(a) * .56), .035, "iron", IRONC) for a in np.arange(10) * .6283] + [lat([(.555, y), (.59, y + .03), (.555, y + .06)], "iron", IRONC, 12) for y in (-1.75, -2.4)]
@prop((0, 0, .5, 1.0, 0), h=.7)
def cot():
    return [bx((0, .36, 0), (.9, .07, 2.0), "planks", WOOD, bev=.01), bx((0, .45, 0), (.84, .13, 1.9), "cloth", (.8, .76, .66), bev=.05), bx((0, .56, -.72), (.6, .14, .36), "cloth", (.9, .88, .82), bev=.06), bx((0, .54, .35), (.9, .06, 1.15), "cloth", (.5, .2, .17), bev=.03)] + [bx((sx * .4, .17, sz * .92), (.08, .36, .08), "planks", DWOOD) for sx in (1, -1) for sz in (1, -1)]
@prop(h=9)
def cellar_roof():
    """low, and leaning on every post it has"""
    r = RN(93); W = (.3, .2, .13); D = (.2, .135, .09); o = [pb((x, 5.02 + r.uniform(0, .03), 0), (1.16, .1, 18.8), "planks", np.array(W) * r.uniform(.7, 1.0)) for x in np.arange(-8.8, 9.0, 1.18)]
    for z in (-7.2, -3.6, 0, 3.6, 7.2):
        o.append(bx((0, 4.78 + r.normal() * .02, z), (18.8, .4, .36), "planks", D, (0, r.normal() * .5, 0), bev=.05, jit=.02))
        for s in (1, -1): o += [bx((s * 8.86, 2.4, z), (.34, 4.8, .34), "planks", D, bev=.05, jit=.02), pb((s * 8.35, 4.15, z), (.2, 1.5, .2), "planks", D, (0, 0, s * 42)), pb((s * 8.86, .12, z), (.62, .26, .62), "stone", (.4, .38, .35))]
        for k in range(3):
            x = r.uniform(-7.5, 7.5); n = r.integers(3, 7); L = r.uniform(.2, .5); o.append(beam_((x, 4.6, z), (x, 4.6 - L - n * .1, z), .012, "cloth", (.45, .38, .26)))
            if k == 0: o += [bx((x + (q % 2 - .5) * .13, 4.5 - L - q * .1, z + r.normal() * .03), (.15, .14, .15), "smooth", (.62, .4, .2), (0, q * 40, 12), bev=.05) for q in range(n)]
            elif k == 1: o += [pb((x + r.normal() * .05, 4.3 - L, z + r.normal() * .05), (.05, .6, .05), "cloth", (.34, .36, .2), (r.normal() * 14, q * 50, r.normal() * 14)) for q in range(7)]
            else: o += [bx((x, 4.28 - L, z), (.26, .52, .2), "smooth", (.3, .17, .12), (0, 20, 5), bev=.09, jit=.02)]
    return o
@prop(h=9)
def cellar_vault():
    """it was built to hold up something a great deal more important"""
    r = RN(94); o = [pb((0, 5.6, 0), (18.8, .3, 18.8), "stone", np.array(DST) * .8)]
    for z in (-7.2, -2.4, 2.4, 7.2):
        P = [(-9.0, 2.9), (-7.4, 4.35), (-4.4, 5.1), (0, 5.34), (4.4, 5.1), (7.4, 4.35), (9.0, 2.9)]
        for (x0, y0), (x1, y1) in zip(P, P[1:]): L = np.hypot(x1 - x0, y1 - y0); o.append(bx(((x0 + x1) / 2, (y0 + y1) / 2, z), (L + .12, .46, .7), "slab", DSL, (0, 0, np.degrees(np.arctan2(y1 - y0, x1 - x0))), bev=.05, jit=.015))
        for s in (1, -1): o += [bx((s * 8.9, 1.5, z), (.6, 3.0, .8), "stone", DST, bev=.05), pb((s * 8.86, 2.95, z), (.8, .26, 1.0), "slab", DSL), pb((s * 8.86, .14, z), (.8, .3, 1.0), "slab", DSL)]
    for x in (-4.4, 0, 4.4): o += [bx((x, 5.3, z), (.5, .34, 4.3), "slab", DSL, bev=.05) for z in (-4.8, 0, 4.8)]
    return o
@prop(h=.5)
def hartsfoot():
    """they come up where it has stood, and they do not last the night"""
    b, g_ = Bunch(91), Bunch(92); r = b.r
    for i in range(11): a, d, h = r.uniform(0, 6.28), .5 * np.sqrt(r.uniform(.01, 1)), r.uniform(.14, .38); p = np.array([np.sin(a) * d, 0, np.cos(a) * d]); e = p + [r.normal() * .03, h, r.normal() * .03]; b.stalk([p, (p + e) / 2 + [r.normal() * .01, 0, 0], e], .0062, .004, (.3, .42, .32), 5); g_.head(e, (r.normal() * .25, 1, r.normal() * .25), r.uniform(.058, .078), "star", (.62, .86, 1.0)); [b.leaf(p + [0, h * .04, 0], r.uniform(0, 6.28), .10, .022, 28, .4, np.array((.26, .40, .32))) for _ in range(3)]
    return [b.piece(), two(g_.piece("holy"))]
def jaws_(lift):
    """a gin trap, with its jaws lifted by so many degrees"""
    C_ = (.36, .33, .31); o = [bx((0, .03, 0), (.2, .05, .2), "iron", (.45, .3, .2), bev=.01), bx((0, .03, 0), (1.24, .04, .09), "iron", C_, bev=.01)] + [bx((s * .55, .05, 0), (.12, .09, .16), "iron", C_, bev=.01) for s in (1, -1)]
    for s in (1, -1):
        a = np.linspace(0, np.pi, 9); L_ = np.stack([np.cos(a) * .5, np.zeros(9), np.sin(a) * .5], 1); M = rotm((-lift, 0, 0)); L_ = L_ @ M.T; L_[:, 2] *= s; L_ += [0, .05, 0]; o += [beam_(L_[i], L_[i + 1], .05, "iron", C_, bev=.005) for i in range(8)]
        up = np.array([0, 1, -.15]) @ M.T * [1, 1, s]
        for i in range(1, 8): d = up if lift < 45 else np.array([0, .25, -s * .9]); o.append(beam_(L_[i], L_[i] + d / np.linalg.norm(d) * .14, .035, "iron", (.6, .57, .54), bev=.003))
    return o
@prop(h=.3)
def fx_trap(): return jaws_(6)
@prop(h=.7)
def fx_trap_shut(): return jaws_(76)
# ------------------------------------------------------------------ the stacks under the College. x across, z toward the door, 26 by 44 metres
OAK = (.42, .28, .17)
ROWS = (13.0, 7.0, 1.0, -5.0, -11.0)
SPINES = np.array([(.5, .14, .1), (.14, .26, .3), (.46, .34, .15), (.22, .16, .32), (.58, .5, .36), (.2, .28, .16), (.34, .2, .12)])
def spines(x0, x1, y, z, hmax, r, sides=False, gap=.06, gilt=None):
    """a shelf of books with their backs to +z, in one piece"""
    V, T_, C, x = [], [], [], x0
    while x < x1 - .05:
        if r.random() < gap: x += r.uniform(.06, .3); continue
        w = r.uniform(.055, .14); h = hmax * r.uniform(.62, .96); d = z + r.uniform(-.05, 0); w = min(w, x1 - x); q = [(x, y, d), (x + w - .006, y, d), (x + w - .006, y + h, d), (x, y + h, d), (x + w - .006, y + h, d - .3), (x, y + h, d - .3)]; n = len(V) * 6
        t = [(0, 1, 2), (0, 2, 3), (3, 2, 4), (3, 4, 5)]
        V.append(q); T_ += [(a + n, b + n, c + n) for a, b, c in t]; C.append(SPINES[r.integers(len(SPINES))] * r.uniform(.7, 1.2))
        if gilt is not None and r.random() < .5:
            for k in (.18, .74): gilt.append(((x + .004, y + h * k, d + .004), (x + w - .01, y + h * k + .018, d + .004)))
        x += w
    V = np.array(V, float).reshape(-1, 3); T_ = np.array(T_); p = sh(V, T_, "cloth", (1, 1, 1)); p.c = np.repeat(np.array(C), 6, 0) if len(p.v) == len(V) else np.repeat(np.repeat(np.array(C), 4, 0), 3, 0); return p
def bands(g):
    V = np.array([[(a[0], a[1], a[2]), (b[0], a[1], a[2]), (b[0], b[1], a[2]), (a[0], b[1], a[2])] for a, b in g], float).reshape(-1, 3); T_ = np.concatenate([[(4 * i, 4 * i + 1, 4 * i + 2), (4 * i, 4 * i + 2, 4 * i + 3)] for i in range(len(g))]); return sh(V, T_, "gold", GOLD)
def case_(w, h, n, r, d=.42, mat="planks", col=OAK, gilt=True, top=True):
    """a bookcase facing +z, its back at the origin"""
    o = [bx((0, h / 2, .02), (w, h, .05), mat, np.array(col) * .6, bev=0.0)] + [bx((s * (w / 2 - .04), h / 2, d / 2), (.08, h, d), mat, col, bev=.01) for s in (1, -1)]; g = []; st = (h - .28) / n
    for i in range(n): y = .14 + i * st; o += [pb((0, y, d / 2), (w - .1, .05, d - .02), mat, col), spines(-w / 2 + .1, w / 2 - .1, y + .03, d - .05, st - .06, r, gilt=g if gilt else None)]
    if top: o += [bx((0, h - .05, d / 2 + .02), (w + .1, .16, d + .12), mat, np.array(col) * 1.15, bev=.03)]
    return o + ([bands(g)] if g else [])
def lamp_(c, h=.42):
    """a reading lamp with a green shade"""
    return [lat([(.09, 0), (.085, .02), (.018, .04), (.015, h), (.03, h + .02)], "gold", (.6, .42, .2), 8, c), lat([(.17, h - .06), (.15, h + .03), (.07, h + .08), (.001, h + .09)], "lit", (.28, .85, .42), 10, c)]
@prop(h=14)
def stacks():
    r = RN(131); o = []; F1, F2 = (.36, .27, .2), (.24, .19, .16)
    for i in range(13):
        for j in range(22): c = F1 if (i + j) % 2 else F2; x, z = -12 + i * 2, -21 + j * 2; o.append(sh(np.array([(x - 1, 0, z - 1), (x + 1, 0, z - 1), (x + 1, 0, z + 1), (x - 1, 0, z + 1)]), np.array([[0, 2, 1], [0, 3, 2]]), "planks", np.array(c) * r.uniform(.85, 1.1)))
    o += [bx((0, .012, z + q), (26, .025, .07), "iron", (.4, .36, .3), bev=0.0) for z in ROWS for q in (-.3, .3)]
    for s in (1, -1):
        for k in range(8):
            z = -19.25 + k * 5.5; o += rot_all(case_(5.0, 4.3, 6, r, gilt=False), -90 * s, (s * 13.4, 0, z)) + rot_all(case_(5.0, 3.0, 4, r, gilt=False), -90 * s, (s * 13.4, 4.9, z))
            o += [bx((s * 13.1, 4.1, z + 2.75), (.7, 8.4, .5), "marble", (.62, .56, .48), bev=.05), bx((s * 13.0, 8.35, z + 2.75), (.95, .3, .75), "marble", (.7, .63, .52), bev=.05)]
        o += [bx((s * 12.2, 4.55, 0), (2.4, .18, 44), "planks", OAK, bev=.02), bx((s * 11.02, 5.62, 0), (.08, .08, 44), "gold", (.6, .42, .2), bev=.01), bx((s * 11.05, 4.68, 0), (.16, .16, 44), "planks", np.array(OAK) * 1.2, bev=.02)] + [lat([(.03, 4.7), (.05, 4.95), (.03, 5.2), (.03, 5.6)], "gold", (.55, .4, .2), 6, (s * 11.02, 0, -21.5 + i * 1.075)) for i in range(41)]
        o += [beam_((s * 13.2, 3.4, z + 2.75), (s * 11.3, 4.45, z + 2.75), .16, "planks", OAK, bev=.02) for z in [-19.25 + k * 5.5 for k in range(8)]]
        o.append(bx((s * 13.6, 6.5, 0), (.3, 13, 45), "plaster", (.42, .36, .3), bev=0.0))
    a = np.linspace(0, np.pi, 13); A = [(np.cos(q) * 13.0, 8.4 + np.sin(q) * 5.0, 0) for q in a]
    for k in range(9):
        z = -22 + k * 5.5; o += rib_([(x, y - .06, z) for x, y, _ in A], .32, "planks", np.array(OAK) * .9)
        if k < 8: o.append(strip_([(x, y, z) for x, y, _ in A], [(x, y, z + 5.5) for x, y, _ in A], "plaster", (.3, .33, .46), (0, 6, z + 2.7)))
    for k in range(8):  # stars, where somebody had time
        for i in range(5): q = r.uniform(.5, 2.64); z = r.uniform(-21, 21); p = np.array([np.cos(q) * 12.86, 8.4 + np.sin(q) * 4.88, z]); o.append(org(ell(p, (.07, .07, .07)), p - .12, p + .12, .06, 20, "gold", GOLD))
    # the far wall: cold windows, and between them the clock
    o += [bx((0, 7, -22.3), (27, 14, .5), "plaster", (.4, .35, .3), bev=0.0), bx((0, 4.55, -21.4), (26, .18, 1.4), "planks", OAK, bev=.02)]
    for s in (1, -1):
        for x in (8.6,): o += rot_all(case_(6.4, 4.3, 6, r, gilt=False), 0, (s * x, 0, -22.0)) + pane_((s * x, 7.2, -21.95), 3.0, 3.2, 0, "lit", .7) + rib_([(s * x + a_, 8.8 + b_, -21.9) for a_, b_ in parch(3.3, 2.4, 6)], .22, "marble", (.6, .54, .46)) + [bx((s * x + q, 7.6, -21.9), (.1, 4.2, .12), "iron", IRONC, bev=0.0) for q in (-.5, .5)] + [bx((s * x, y, -21.9), (3.0, .1, .12), "iron", IRONC, bev=0.0) for y in (6.4, 7.6, 8.8)]
    for p in o:
        if p.mat == "lit" and np.ndim(p.c) == 1: p.c = np.array((.3, .45, .85))
        elif p.mat == "lit": p.c = np.tile(np.array((.3, .45, .85)), (len(p.v), 1))
    v, t = lathe([(2.0, 0), (2.35, .0), (2.5, .12), (2.35, .3), (2.0, .3)], 36); q = sh(v[:, [0, 2, 1]] + [0, 9.2, -21.95], t, "gold", (.62, .44, .22), False); o += [fixn(q, (0, 9.2, -22.6))]
    v, t = lathe([(.0005, .1), (2.05, .1)], 36); q = sh(v[:, [0, 2, 1]] + [0, 9.2, -21.95], t, "holy", (.62, .5, .3), False); q.t = q.t if normals(q.v, q.t)[:, 2].sum() > 0 else q.t[:, ::-1]; o.append(q)
    for i in range(12): b = i * np.pi / 6; o.append(bx((np.sin(b) * 1.72, 9.2 + np.cos(b) * 1.72, -21.82), (.09 if i % 3 else .15, .34 if i % 3 else .5, .03), "iron", (.08, .07, .07), (0, 0, -np.degrees(b)), bev=0.0))
    o += [bx((s * 1.25, 3.6, -21.6), (.22, 6.4, .7), "planks", np.array(OAK) * .8, bev=.03) for s in (1, -1)] + [bx((0, 6.75, -21.6), (3.0, .3, .9), "planks", np.array(OAK) * .9, bev=.04), bx((0, .3, -21.6), (2.8, .6, .8), "planks", np.array(OAK) * .8, bev=.04)]
    # the near wall, and the way in
    o += [bx((s * 7.6, 7, 22.3), (11.6, 14, .5), "plaster", (.4, .35, .3), bev=0.0) for s in (1, -1)] + [bx((0, 9.2, 22.3), (4, 9.6, .5), "plaster", (.4, .35, .3), bev=0.0)] + rot_all(door((0, 0, 0), 3.4, 4.2), 180, (0, 0, 22.0)); o += rot_all(case_(7.5, 4.3, 6, r, gilt=False), 180, (7.6, 0, 22.0)) + rot_all(case_(7.5, 4.3, 6, r, gilt=False), 180, (-7.6, 0, 22.0))
    return o
@prop(h=3.4)
def stack_unit():
    """one length of shelving, both faces, on wheels"""
    r = RN(17); o = rot_all(case_(5.0, 3.1, 5, r, .46), 0, (0, .16, 0)) + rot_all(case_(5.0, 3.1, 5, r, .46), 180, (0, .16, 0)); return o + [bx((0, .11, 0), (5.0, .12, .9), "iron", IRONC, bev=.01)] + [bx((x, .06, z), (.16, .11, .1), "iron", (.3, .28, .27), bev=.02) for x in (-2.1, 0, 2.1) for z in (-.3, .3)] + [bx((s * 2.53, 1.7, 0), (.03, .5, .4), "banner", (.72, .62, .42), bev=0.0) for s in (1, -1)]
@prop(h=1.6)
def stack_helm():
    """turn it and a whole row moves over. It has not been oiled since the frost"""
    v, t = lathe([(.42, -.025), (.47, 0), (.42, .025), (.38, 0), (.42, -.025)], 22); q = sh(v[:, [0, 2, 1]] + [0, 1.15, .22], t, "iron", (.42, .3, .22), False); return [bx((0, .55, 0), (.3, 1.1, .3), "iron", IRONC, bev=.03), bx((0, 1.15, .06), (.22, .24, .3), "iron", (.3, .26, .24), bev=.03), fixn(q, (0, 1.15, .22))] + [beam_((0, 1.15, .22), (np.sin(a) * .43, 1.15 + np.cos(a) * .43, .22), .035, "iron", (.42, .3, .22), bev=.005) for a in np.arange(5) * 1.2566] + [lat([(.03, 0), (.035, .07), (.001, .09)], "planks", (.5, .3, .18), 6, (0, 1.58, .24))]
@prop(h=1.4)
def stack_desk():
    """where the catalogue is read, and never taken away from"""
    r = RN(23); o = [bx((0, .5, 0), (4.6, 1.0, 1.0), "planks", OAK, bev=.04), bx((0, 1.03, 0), (4.9, .1, 1.3), "planks", np.array(OAK) * 1.2, bev=.03)] + [bx((-2.0 + i * .8, .55, .52), (.66, .72, .04), "planks", np.array(OAK) * .8, bev=.03) for i in range(6)]
    o += lamp_((-1.9, 1.08, 0)) + lamp_((1.9, 1.08, 0)) + [bx((0, 1.2, .08), (1.15, .1, .75), "planks", OAK, (16, 0, 0), bev=.02)] + [bx((s * .27, 1.3, .07), (.52, .1, .68), "banner", (.6, .53, .4), (16, 0, -s * 5), bev=.02) for s in (1, -1)] + [bx((0, 1.25, .07), (1.12, .05, .74), "leather", (.3, .08, .07), (16, 0, 0), bev=.01)]
    M = rotm((16, 0, 0))  # nine hundred thousand names, in several hands
    for s in (1, -1):
        for i in range(13):
            z = -.27 + i * .045; x0, w = s * .27 - .2, .4 * (r.uniform(.55, .95) if i != 8 or s < 0 else .7); N = rotm((16, 0, -s * 5)); c = np.array([0, .056, 0]); x = x0
            while x < x0 + w: q = r.uniform(.02, .055); p = pb((0, 0, 0), (q, .003, .011), "dark", (.07, .05, .05)); p.v = (p.v + [x + q / 2 - s * .27, .053, z]) @ N.T + [s * .27, 1.3, .07]; p.uvb = p.v; o.append(p); x += q + .014
            if i == 8 and s > 0: p = pb((0, 0, 0), (.09, .003, .004), "dark", (.5, .06, .05)); p.v = (p.v + [x0 + w - .1 - .27, .056, z]) @ N.T + [.27, 1.3, .07]; p.uvb = p.v; o.append(p)
    for x in (-1.2, 1.2): o += [bx((x + r.uniform(-.05, .05), 1.12 + i * .075, r.uniform(-.08, .08)), (.46, .07, .34), "leather", SPINES[r.integers(7)], (0, r.uniform(-20, 20), 0), bev=.01) for i in range(3)]
    return o + [lat([(.05, 1.08), (.055, 1.15), (.03, 1.17), (.001, 1.17)], "dark", (.05, .05, .08), 8, (.75, 0, .3)), beam_((.75, 1.15, .3), (.86, 1.42, .22), .012, "bone", (.9, .88, .8), bev=0.0)]
@prop(h=1.6)
def stack_table():
    """a long table, two lamps, and what somebody was reading"""
    r = RN(29); o = [bx((0, .76, 0), (4.4, .08, 1.3), "planks", OAK, bev=.02)] + [bx((x, .38, z), (.12, .74, .12), "planks", np.array(OAK) * .8, bev=.01) for x in (-2.0, 2.0) for z in (-.5, .5)] + [bx((x, .43, z), (.5, .06, .46), "planks", np.array(OAK) * .9, bev=.01) for x in (-1.3, 0, 1.3) for z in (-1.0, 1.0)]
    for x in (-1.3, 0, 1.3): o += [bx((x + a, .2, z + b), (.05, .42, .05), "planks", np.array(OAK) * .8, bev=0.0) for z in (-1.0, 1.0) for a in (-.2, .2) for b in (-.18, .18)] + [bx((x, .78, z * 1.22), (.5, .62, .05), "planks", np.array(OAK) * .9, bev=.02) for z in (-1.0, 1.0)]
    return o + lamp_((-1.1, .8, 0)) + lamp_((1.1, .8, 0)) + [bx((-.2 + s * .16, .83, .2), (.3, .03, .4), "banner", (.86, .8, .64), (0, 12, -s * 5), bev=.005) for s in (1, -1)] + [bx((r.uniform(-1.9, 1.9), .84 + i * .001, r.uniform(-.45, .45)), (.3, .08, .22), "leather", SPINES[r.integers(7)], (0, r.uniform(0, 180), 0), bev=.01) for i in range(5)]
@prop(h=.4)
def stack_volume():
    """one third of everybody"""
    b = [bx((0, .33, 0), (.12, .62, .46), "leather", (.6, .08, .07), bev=.02), bx((0, .33, .012), (.095, .57, .455), "banner", (.86, .78, .56), bev=.005)] + [bx((0, y, 0), (.135, .035, .47), "gold", GOLD, bev=.005) for y in (.1, .56)]
    M = rotm((0, 0, 90))
    for p in b: p.v = p.v @ M.T + [.33, .62, 0]; p.uvb = p.v
    return b + [bx((0, .53, 0), (.8, .06, .6), "planks", OAK, bev=.02)] + [bx((x, .26, z), (.06, .5, .06), "planks", np.array(OAK) * .8, bev=.01) for x in (-.33, .33) for z in (-.23, .23)]
@prop(h=5)
def stack_pendulum():
    """hangs from the origin"""
    v, t = lathe([(.0005, -.07), (.36, -.05), (.4, 0), (.36, .05), (.0005, .07)], 24); return [bx((0, -2.2, 0), (.05, 4.4, .03), "gold", (.6, .42, .2), bev=.005), fixn(sh(v[:, [0, 2, 1]] + [0, -4.4, 0], t, "gold", GOLD, False), (0, -4.4, 0))]
@prop(h=4)
def stack_hand():
    """the long hand of the clock, pointing up from the origin"""
    return [bx((0, .6, 0), (.09, 1.7, .03), "iron", (.08, .07, .07), bev=.01, taper=.3), lat([(.12, -.03), (.12, .03), (.001, .035)], "iron", (.08, .07, .07), 10)]
@prop(h=3)
def stack_steps():
    """four steps down, a door, and a lamp somebody has forgotten to put out. Faces +z"""
    r = RN(37); S_ = (.6, .64, .72); o = [bx((s * 1.35, .75, -.6), (.5, 1.9, 3.4), "stone", S_, bev=.05, jit=.02, seed=3 + s) for s in (1, -1)] + [bx((0, 1.35, -2.35), (3.2, 3.1, .5), "stone", S_, bev=.05, jit=.02), bx((0, 2.62, -1.5), (3.4, .22, 2.4), "stone", np.array(S_) * .9, bev=.05), bx((0, 2.9, -1.6), (2.9, .36, 1.9), "shingle", (.5, .55, .66), (7, 0, 0), bev=.03)]
    o += [bx((0, .1 - k * .22, .7 - k * .42), (2.3, .3, .5), "stone", np.array(S_) * .92, bev=.04) for k in range(4)] + [bx((0, -.5, -1.4), (2.3, .1, 1.4), "stone", np.array(S_) * .7, bev=0.0), bx((0, .5, -2.02), (1.5, 2.1, .12), "planks", (.4, .27, .17), bev=.03), bx((0, .5, -2.0), (1.9, 2.4, .08), "planks", (.3, .2, .13), bev=.03)] + [bx((0, y, -1.94), (1.3, .08, .03), "iron", IRONC, bev=0.0) for y in (-.1, 1.0)]
    return o + [bx((.0, 2.2, -1.75), (.06, .24, .06), "iron", IRONC, bev=0.0), lat([(.12, 1.8), (.14, 2.0), (.1, 2.1), (.02, 2.14)], "lit", (1, .72, .36), 8, (0, 0, -1.75)), bx((1.35, 1.78, .4), (.62, .14, .9), "marble", (.8, .82, .88), bev=.04), bx((-1.35, 1.78, .4), (.62, .14, .9), "marble", (.8, .82, .88), bev=.04), bx((.85, 1.25, .98), (.6, .4, .04), "banner", (.8, .74, .58), (0, 0, 3), bev=0.0)]
@prop(h=5)
def stack_ladder():
    return [beam_((s * .28, 0, .75), (s * .24, 4.3, 0), .07, "planks", OAK, bev=.01) for s in (1, -1)] + [beam_((-.3, .35 + i * .42, .75 - (.35 + i * .42) * .174), (.3, .35 + i * .42, .75 - (.35 + i * .42) * .174), .045, "planks", np.array(OAK) * 1.2, bev=.005) for i in range(10)]
@prop(h=4)
def stack_light():
    """a hoop of lamps, hung low"""
    v, t = lathe([(1.1, 5.6), (1.18, 5.6), (1.18, 5.72), (1.1, 5.72), (1.1, 5.6)], 20); return [sh(v, t, "gold", (.5, .36, .18), False), bx((0, 9.3, 0), (.04, 7.2, .04), "iron", IRONC, bev=0.0)] + [beam_((np.sin(a) * 1.14, 5.7, np.cos(a) * 1.14), (0, 6.6, 0), .03, "gold", (.5, .36, .18), bev=0.0) for a in np.arange(3) * 2.094] + [lat([(.13, 5.42), (.11, 5.6), (.03, 5.64)], "lit", (1, .72, .36), 8, (np.sin(a) * 1.14, 0, np.cos(a) * 1.14)) for a in np.arange(6) * 1.0472]
# the lake, and what is kept round it
def petal_(c, a, e, L, w, col, mat="cloth"):
    """one petal, from c, leaning out at e degrees"""
    d = np.array([np.sin(a) * np.cos(np.radians(e)), np.sin(np.radians(e)), np.cos(a) * np.cos(np.radians(e))]); s = np.array([np.cos(a), 0, -np.sin(a)]) * w; c = np.array(c, float); v = np.array([c, c + d * L * .55 - s, c + d * L * .55 + s, c + d * L + [0, L * .12, 0]])
    q = Piece(v, np.array([[0, 1, 2], [1, 3, 2], [0, 2, 1], [1, 2, 3]]), B0, mat, np.tile(np.array(col, float), (4, 1)) * np.array([[.6], [.95], [.95], [1.1]])); q.flat = False; q.uv = np.zeros((4, 2)); q.n = np.tile(U(d * .3 + [0, 1, 0]), (4, 1)); return q
@prop(h=.4)
def lilypads():
    """somebody has put a candle on one of them"""
    r = RN(81); o = []
    for i in range(8):
        a, d, w = r.uniform(0, 6.28), r.uniform(.2, 1.5), r.uniform(.26, .46); x, z = np.sin(a) * d, np.cos(a) * d; n = 11; g = np.linspace(.25, 6.1, n) + r.uniform(0, 6); v = np.array([[x, .03, z]] + [[x + np.sin(q) * w, .035 + .012 * (k % 2), z + np.cos(q) * w] for k, q in enumerate(g)]); o.append(sh(v, np.array([[0, k, k + 1] for k in range(1, n)]), "cloth", np.array((.16, .3, .18)) * r.uniform(.8, 1.25), False))
        if i < 3: c = (x, .06, z); o += [petal_(c, k * .785 + j * .39, 22 + j * 26, .23 - .05 * j, .06, (.93, .84, .92)) for j in range(2) for k in range(8)] + [org(sph((x, .11, z), .035), (x - .05, .06, z - .05), (x + .05, .16, z + .05), .02, 30, "holy", (1, .8, .3))]
        if i == 4: o += [lat([(.035, .03), (.035, .16), (.001, .165)], "bone", (.9, .86, .74), 7, (x, 0, z)), pb((x, .2, z), (.018, .06, .018), "holy", (1, .72, .3), (0, 45, 0))]
    return o
@prop(circles=((0, 0, .75),), h=1)
def pumpkins():
    """one of them has your face"""
    r = RN(82); o = []; seg, rows = 60, 15; face = None
    for x, z, s, ry in ((0, 0, .46, 0), (.78, .22, .3, 40), (-.62, .42, .34, -30), (.2, .85, .2, 80)):
        nr = int(r.integers(9, 12)); ph, sq, turn = r.uniform(0, 6.28), r.uniform(.94, 1.05), np.radians(ry); T_ = np.linspace(.04, np.pi - .10, rows)
        def at(a, t, nr=nr, ph=ph, s=s, sq=sq, x=x, z=z):  # ribs, deeper towards the stem, and a dip where it sits
            rib = np.abs(np.sin((a + ph) * nr / 2)) ** .55; w = np.sin(t) ** .82; R = s * 1.04 * w * (.90 + .10 * rib) * (1 + .03 * np.sin(a * 2 + ph)); y = s * .78 * sq * (1 + np.cos(t) * (.97 + .03 * rib)); y = y - s * .30 * np.exp(-(w / .34) ** 2) * (t < 1.5) + s * .10 * np.exp(-(w / .30) ** 2) * (t > 1.5); return np.stack([x + np.sin(a) * R, y, z + np.cos(a) * R], -1), rib
        A = np.arange(seg) / seg * 2 * np.pi; P, rib = at(A[None], T_[:, None]); rib = np.broadcast_to(rib, P.shape[:2]); V = P.reshape(-1, 3); t = quads(grid(rows, seg)); t = t if ((V - [x, s * .7, z]) * normals(V, t)).sum() > 0 else t[:, ::-1]; tone = r.uniform(.86, 1.08); c = np.array((.90, .40, .07)) * tone * (.60 + .44 * rib.reshape(-1, 1)); up = np.clip(1 - np.repeat(T_, seg) / .55, 0, 1)[:, None]; c = c * (1 - .55 * up) + np.array((.42, .40, .12)) * .55 * up; o.append(sh(V, t, "smooth", np.clip(c, 0, 1), False))
        n = 7; k = np.arange(n) / n * 2 * np.pi; y0 = s * 1.17 * sq; d = np.array([np.sin(turn + 1), 0, np.cos(turn + 1)]); Q = []  # a stalk with corners, bent the way it grew
        for i in range(6): u = i / 5; w = s * (.145 - .085 * u ** .6) * (1 + .5 * (u == 1) * .5); C = np.array([x, y0 + s * .52 * u, z]) + d * s * .26 * u * u; j = w * (1 + .16 * (np.arange(n) % 2)); Q.append(np.stack([C[0] + np.sin(k + u * .8) * j, np.full(n, C[1]), C[2] + np.cos(k + u * .8) * j], 1))
        Q.append(np.tile(Q[-1].mean(0), (n, 1))); Q = np.concatenate(Q); q = quads(grid(7, n)); q = q if ((Q - np.array([x, y0 + s * .3, z])) * normals(Q, q) * [1, 0, 1]).sum() > 0 else q[:, ::-1]; o.append(sh(Q, q, "smooth", np.tile(np.array((.36, .37, .17)) * tone, (len(Q), 1)) * (.8 + .3 * (np.arange(len(Q)) % n % 2))[:, None], False)); face = face or at
    def on(p, off):  # a point of the face, on the skin of the big one
        a, t = np.zeros(len(p)), np.full(len(p), 1.4)
        for _ in range(24): e, _r = face(a, t); rr = np.maximum(np.hypot(e[:, 0], e[:, 2]), .05); a = a + (p[:, 0] - e[:, 0]) / rr; t = np.clip(t - (p[:, 1] - e[:, 1]) / .40 * .7, .2, 2.9)
        e, _r = face(a, t); m = e - np.array([0, .36, 0]); return e + m / np.linalg.norm(m, axis=1, keepdims=True) * off
    def tri(q, k=6):
        q = np.array(q, float); I = [(i, j) for i in range(k + 1) for j in range(k + 1 - i)]; ix = {v: n_ for n_, v in enumerate(I)}; P = np.array([(q[0] * (k - i - j) + q[1] * i + q[2] * j) / k for i, j in I]); F_ = [(ix[i, j], ix[i + 1, j], ix[i, j + 1]) for i in range(k) for j in range(k - i)] + [(ix[i + 1, j], ix[i + 1, j + 1], ix[i, j + 1]) for i in range(k) for j in range(k - i - 1)]; return P, np.array(F_)
    def mouth(g):
        X, lo, hi = [], [], []; teeth = ((-.13, -.075, 1), (-.035, .02, 0), (.07, .125, 1), (-.20, -.17, 9))
        for u in np.unique(np.concatenate([np.linspace(-.23 - g, .23 + g, 34), *[(a + g - 1e-4, a + g, b - g, b - g + 1e-4) for a, b, _ in teeth[:3]]])):
            c = .16 + .62 * u * u; w = .058 * np.sqrt(max(0, 1 - (u / (.231 + g)) ** 2)) + g * .8; a, b = c - w, c + w * .75
            for p, q, k in teeth[:3]:
                if p + g <= u <= q - g and w > .03: a, b = (a, b - .043) if k == 1 else (a + .043, b)
            X.append(u); lo.append(a + .05); hi.append(b + .05)
        n = len(X); return np.concatenate([np.stack([X, lo], 1), np.stack([X, hi], 1)]), quads(np.array([(i, i + 1, n + i + 1, n + i) for i in range(n - 1)]))
    grow = lambda q, g: [np.mean(q, 0) + (np.array(p) - np.mean(q, 0)) * g for p in q]; eye = lambda s_: [(s_ * .055, .425), (s_ * .205, .455), (s_ * .125, .565)]; nose = [(-.032, .325), (.032, .325), (0, .385)]
    for off, mat, col, g, k in ((.0150, "smooth", (.98, .70, .30), .011, 1.24), (.0190, "holy", (1, .55, .12), 0, 1.0)):
        for P, F_ in [tri(grow(eye(1), k)), tri(grow(eye(-1), k)), tri(grow(nose, k + (.1 if k > 1 else 0)), 3), mouth(g)]: v = on(P, off); nn = np.cross(v[F_[:, 1]] - v[F_[:, 0]], v[F_[:, 2]] - v[F_[:, 0]]); F_ = np.where((nn[:, 2] > 0)[:, None], F_, F_[:, ::-1]); o.append(sh(v, F_, mat, np.tile(col, (len(v), 1)), False))
    return o
@prop(circles=((0, 0, .2),), h=3)
def rowan():
    """they plant them to keep you out"""
    r = RN(83); T_ = [((0, -.2, 0), (.06, 1.1, .03), .11), ((.06, 1.05, .03), (.42, 2.0, .2), .07), ((.06, 1.05, .03), (-.36, 2.1, -.1), .07), ((.02, .9, 0), (.1, 2.5, -.32), .06), ((.42, 2.0, .2), (.8, 2.5, .35), .04), ((-.36, 2.1, -.1), (-.75, 2.6, .1), .04)]; o = [beam_(a, b, w, "bark", (.5, .46, .42), taper=.6) for a, b, w in T_]
    b = Bunch(83); C = []
    for e, f in (((.70, 2.46, .33), (.60, 2.24, .27)), ((-.66, 2.53, .05), (-.52, 2.30, -.02)), ((.10, 2.68, -.35), (.09, 2.35, -.29)), ((.02, 2.22, .30), (.06, 1.06, .03))):  # each head of leaves on the end of a branch, and every spray on a twig
        e, f = np.array(e), np.array(f); b.stalk([f, e], .017, .010, (.26, .21, .17), 5)
        for _ in range(14): q = r.normal(size=3) * [.3, .24, .3]; q = q * min(1, .40 / np.linalg.norm(q)); b.stalk([f * .35 + e * .65, e + q * .5 + [0, .02, 0], e + q], .008, .003, (.26, .21, .17), 3); C.append(e + q)
    C = np.array(C); o.append(b.piece()); p = cards(C, r.normal(size=(len(C), 3)), r.uniform(.24, .36, len(C)), "leaf", (.72, .3, .1), r); p.n = np.repeat(np.array([U(c - [0, 1.9, 0]) for c in C]), 4, 0); o.append(p)
    for i in range(30): c = C[r.integers(len(C))] + r.normal(size=3) * .05 - [0, .05, 0]; o += [lat([(.001, -.04), (.036, -.01), (.03, .03), (.001, .04)], "smooth", (.95, .1, .05), 7, tuple(c + q)) for q in ((0, 0, 0), (.055, -.03, .02), (-.03, -.05, .045))]
    return o
@prop(h=.5)
def iceflower():
    """they open when somebody drowns. That is only what people say"""
    r = RN(84); o = []
    for x, z, s in ((0, 0, 1.0), (.42, .2, .6), (-.3, .34, .7), (.1, -.42, .5)):
        for j, (n, e, L) in enumerate(((7, 12, .34), (6, 38, .26), (5, 66, .17))): o += [petal_((x, .02, z), k * 6.283 / n + j * .4, e, L * s, .06 * s, np.array((.62, .85, 1.0)) * (1 - .12 * j), "holy" if j == 2 else "smooth") for k in range(n)]
    return o
@prop(h=1)
def lilies():
    """six petals that turn back, six threads with gold on them, and leaves all the way up"""
    r = RN(85); b = Bunch(85); G = np.array((.24, .42, .19)); white = np.array((.97, .95, .88)); un = lambda v: np.asarray(v, float) / np.linalg.norm(v)
    for i in range(9):
        a, d = r.uniform(0, 6.28), r.uniform(.03, .4); p0 = np.array([np.sin(a) * d, 0, np.cos(a) * d]); h = r.uniform(.5, .92); l = p0 * .35 + np.array([r.normal(), 0, r.normal()]) * .03; t = np.array((0, .3, .6, .85, 1.0)); P = p0 + np.outer(t * t, l) + np.outer(t * h, (0, 1, 0)); at = lambda u: np.array([np.interp(u, t, P[:, k]) for k in range(3)]); b.free = h * .8; b.beat = r.random(); b.stalk(P, .0098, .0062, G * .95, 6)
        for k in range(13): u = .06 + .065 * k; b.free = h * .8 * u * u; b.leaf(at(u), k * 2.4 + i, .205 * (1 - .55 * u) * r.uniform(.85, 1.1), .0135, 34 + 14 * u, .55, G * r.uniform(.82, 1.12))
        b.free = h * .8; up = un([np.sin(i * 2.1) * .62, .80, np.cos(i * 2.1) * .62])
        if i >= 7:
            for s_ in (0, 2.2, 4.1): b.bud(P[-1], un(up + np.array([np.sin(s_), 0, np.cos(s_)]) * .55), .105, .017, np.array((.74, .82, .56)))
            continue
        x = un(np.cross(up, (.31, .2, .93))); y = np.cross(up, x); c = P[-1] + up * .012; o = r.uniform(0, 6.28)
        for k in range(6):
            q = o + k * 1.0472; e = x * np.cos(q) + y * np.sin(q); b.petal(c, e, up, 66, .205 * r.uniform(.95, 1.05), .034 if k % 2 else .025, 0.0, .78, white * (1.0 if k % 2 else .93) * r.uniform(.97, 1.02), rows=(0, .22, .46, .68, .86, 1.0), base=.30, fold=.22)
        for k in range(6): q = o + .52 + k * 1.0472; e = x * np.cos(q) + y * np.sin(q); m = c + up * .062 + e * .014; n = c + up * .100 + e * .040; b.stalk([c, m, n], .0019, .0013, np.array((.78, .84, .55)), 3); b.F[-1][:, 1] = b.free; b.bud(n - e * .010, un(e + up * .12), .024, .0046, np.array((.86, .44, .07)))
        b.stalk([c, c + up * .118], .0026, .0030, np.array((.62, .74, .40)), 4); b.F[-1][:, 1] = b.free; b.free *= .81
        if i % 2: b.bud(at(.90), un(np.array([np.cos(i * 2.0), .7, np.sin(i * 2.0)])), .095, .015, np.array((.80, .85, .62)))
    return [b.piece()]
@prop(circles=((0, 0, .3),), h=1.4)
def ironthistle():
    """something has to grow there"""
    r = RN(86); o = []
    for i in range(5):
        a, d = i * 1.256 + .3, .04 + .1 * (i % 3); b = np.array([np.sin(a) * d, 0, np.cos(a) * d]); h = r.uniform(.6, 1.25); t = b * 2.6 + [0, h, 0]; o.append(beam_(b, t, .03, "iron", (.3, .17, .11)))
        for k in range(5): g = r.uniform(0, 6.28); y = b + (t - b) * (.15 + .16 * k); o.append(pb(tuple(y + np.array([np.sin(g), .15, np.cos(g)]) * .13), (.045, .02, .28), "iron", (.36, .2, .12), (-16, np.degrees(g), 0)))
        o += [lat([(.001, -.05), (.07, -.01), (.075, .05), (.05, .1)], "iron", (.26, .15, .1), 8, tuple(t))] + [petal_(t + [0, .08, 0], q * .785, 62, .15, .02, (1, .42, .1), "ember") for q in range(8)]
    return o
@prop(h=.4)
def thrift():
    """it does not need much"""
    r = RN(87); o = [org(noise(ell((0, -.01, 0), (.38, .10, .32)), .02, 9), (-.55, -.15, -.5), (.55, .22, .5), .06, 140, "dirt", (.42, .44, .30))]
    b = Bunch(87)
    for i in range(23): a, d = r.uniform(0, 6.28), .40 * np.sqrt(r.uniform(.01, 1)); b.plant((np.sin(a) * d, .08, np.cos(a) * d), r.uniform(.14, .30), r.uniform(.036, .048), "pink", np.array((.95, .48, .66)) * r.uniform(.85, 1.08), .12, .004, 0, green=np.array((.34, .44, .26)))
    for i in range(300): a, d = r.uniform(0, 6.28), .42 * np.sqrt(r.uniform(.01, 1)); b.leaf((np.sin(a) * d, .085 * (1 - (d / .46) ** 2), np.cos(a) * d * .88), a + r.normal() * .7, r.uniform(.09, .15), .0065, r.uniform(25, 78), .3, np.array((.26, .40, .20)) * r.uniform(.7, 1.25))
    return o + [b.piece()]
@prop(h=6)
def kelp():
    """it all leans the same way, and then it all leans the other"""
    r = RN(88); b = Bunch(88)
    for i in range(7):
        a, d = r.uniform(0, 6.28), r.uniform(.05, .7); x, z = np.sin(a) * d, np.cos(a) * d; h = r.uniform(2.6, 5.6); ph = r.uniform(0, 6); g = r.uniform(0, 6.28); tone = r.uniform(.7, 1.25); at = lambda t: np.array([x + np.sin(t * 4 + ph) * .30 * t, t * h, z + np.cos(t * 3.4 + ph) * .30 * t]); b.beat = r.random(); b.free = h * .05; b.stalk([at(t) for t in np.linspace(0, 1, 12)], .024, .008, np.array((.23, .22, .09)) * tone, 5)
        for k in range(5): q = r.uniform(0, 6.28); b.free = 0; b.stalk([at(0) + [0, .10, 0], at(0) + [np.sin(q) * .10, .03, np.cos(q) * .10], at(0) + [np.sin(q) * .19, -.05, np.cos(q) * .19]], .012, .005, np.array((.20, .17, .08)), 3)  # what it holds on with
        n = int(h / .27)
        for k in range(n):  # blades to left and right, wavy at the edge, each with a float to hold it up
            t = .10 + .88 * k / n; e = g + (np.pi if k % 2 else 0) + r.normal() * .35 + t * 1.3; dr = np.array([np.sin(e), 0, np.cos(e)]); L = r.uniform(.85, 1.35) * (1.05 - .40 * t); w = L * r.uniform(.075, .105); p = at(t); up = np.array([0, 1.0, 0]); sd = np.cross(up, dr); m = 7; u = np.linspace(0, 1, m); mid = p + dr * .03 + np.outer(u * L, dr) + np.outer(L * (.75 * u - .62 * u ** 2) + np.sin(u * 8 + ph + k) * .035, up); wd = w * np.sin(np.pi * np.clip(u * .86 + .10, 0, 1)) ** .75; wd[-1] = .002; rf = np.sin(u * 17 + k) * .30
            V = np.stack([mid - np.outer(wd, sd) + np.outer(wd * rf, up), mid + np.outer(wd * .06, up), mid + np.outer(wd, sd) - np.outer(wd * rf, up)], 1).reshape(-1, 3); T_ = [q for j in range(m - 1) for c in (0, 1) for q in ((j * 3 + c, j * 3 + c + 1, j * 3 + c + 4), (j * 3 + c, j * 3 + c + 4, j * 3 + c + 3))]; col = np.array((.24, .27, .09)) * tone * r.uniform(.85, 1.2); sh_ = np.repeat(.60 + .55 * u, 3) * np.tile((1.08, .72, 1.08), m); b.add(V, np.array(T_), col[None] * sh_[:, None], np.tile(U(up + dr * .25), (len(V), 1)), np.repeat(h * .05 * t + u * L * .35, 3)); c = p + dr * .05 + [0, .012, 0]; b.bud(c - dr * .03, dr + [0, .3, 0], .075, .017, np.array((.34, .33, .12)) * tone)
    return [b.piece(), org(noise(ell((0, -.02, 0), (.62, .13, .55)), .04, 5), (-.8, -.25, -.75), (.8, .2, .75), .10, 160, "rock", (.42, .46, .40))]
@prop(h=1)
def sandbed():
    """the bottom of the lake, six paces of it"""
    r = RN(89); n = 13; g = np.linspace(-3, 3, n); V = np.array([[x, -.06 + (.035 * np.sin(z * 5.2 + np.sin(x * 1.05) * 1.4) if abs(x) < 2.95 and abs(z) < 2.95 else 0), z] for z in g for x in g]); T_ = [q for j in range(n - 1) for i in range(n - 1) for q in ([j * n + i, (j + 1) * n + i, j * n + i + 1], [j * n + i + 1, (j + 1) * n + i, (j + 1) * n + i + 1])]
    o = [sh(V, np.array(T_), "dirt", (.62, .66, .58), False)]
    for i in range(9): x, z, s = r.uniform(-2.7, 2.7), r.uniform(-2.7, 2.7), r.uniform(.04, .14); o.append(bx((x, -.03, z), (s * 2, s, s * 1.5), "rock", np.array((.7, .74, .72)) * r.uniform(.7, 1.1), (0, r.uniform(0, 180), 0), bev=s * .3))
    return o
@prop(h=2)
def bonefish():
    """one metre of it, nose toward +z. There are bigger ones"""
    C_ = (.8, .78, .68); o = [org(path([(0, 0, .3), (0, .01, 0), (0, 0, -.42)], [.026, .02, .008]), (-.05, -.05, -.46), (.05, .06, .34), .016, 90, "bone", C_), org(sub(uni(ell((0, .0, .37), (.055, .085, .13)), cap((0, -.03, .42), (0, -.02, .5), .03, .014), k=.03), mirror(sph((.05, .025, .4), .024)), k=.006), (-.09, -.12, .22), (.09, .12, .54), .014, 260, "bone", C_)]
    for i in range(9): z = .2 - i * .055; h = .13 * np.sin((i + 2) / 11 * 3.14); o += [beam_((s * .012, 0, z), (s * h * .5, t * h, z - .045), .011, "bone", C_, bev=.002, taper=.4) for s in (1, -1) for t in (1, -1)]
    o += [beam_((0, 0, -.4), (0, t * .16, -.56), .014, "bone", C_, bev=.002, taper=.3) for t in (1, .4, -.4, -1)] + [beam_((0, .1, .1 - i * .06), (0, .22 - .015 * i, .03 - i * .06), .01, "bone", C_, bev=.002, taper=.3) for i in range(5)]
    return o + [pb((s * .046, .025, .4), (.014, .02, .02), "soul", (.3, 1, .7)) for s in (1, -1)]
@prop((0, -2.6, 3.2, .7, 0), (0, .4, 3.0, .5, 0), h=4)
def gallery():
    """three rails, a counter, and a great many skulls. Faces +z"""
    o = [bx((-3 + i * .5, 2.2, -3.0), (.5, 4.6, .05), "cloth", (.1, .12, .2) if i % 2 else (.14, .17, .28), bev=.005) for i in range(13)] + [bx((s * 3.3, 2.3, z), (.18, 4.8, .18), "planks", DWOOD) for s in (1, -1) for z in (-3.0, .4)] + [bx((0, .95, .4), (6.6, .1, .8), "planks", WOOD, jit=.01), bx((0, .46, .74), (6.5, .9, .06), "planks", (.55, .16, .12))]
    o += [bx((0, y, -2.4 + .35 * i), (6.4, .09, .14), "iron", (.3, .27, .22)) for i, y in enumerate((3.3, 2.35, 1.4))] + [bx((-3.1 + i * .62, 4.75, -1.3), (.62, .04, 4.0), "cloth", RED if i % 2 else CANV, (7, 0, 0), bev=.005) for i in range(11)]
    for i in range(11): o.append(two(sh(np.array([[-3.4 + i * .62, 4.52, .72], [-2.8 + i * .62, 4.52, .72], [-3.1 + i * .62, 4.1, .74]]), np.array([[0, 1, 2]]), "cloth", RED if i % 2 else CANV)))
    return o + [bx((s * 3.3, 3.6, .56), (.24, .34, .24), "lit", (1, .7, .3), bev=.03) for s in (1, -1)] + [bx((-2.2 + i * .5, 1.06, .35), (.16, .12, .16), "gold", GOLD, (0, i * 30, 0)) for i in range(3)]
@prop(circles=((0, 0, .7),), h=8)
def striker():
    """how strong are your dead? There is a bell at the top. Faces +z"""
    o = [bx((0, .18, 0), (1.5, .36, 1.4), "planks", DWOOD, bev=.04), lat([(.3, .36), (.32, .5), (.26, .56), (.001, .56)], "leather", (.4, .16, .1), 12, (0, 0, .42)), bx((0, 3.4, -.3), (.7, 6.6, .12), "planks", (.86, .8, .66), bev=.02), bx((0, 3.4, -.22), (.1, 6.3, .06), "iron", IRONC)]
    o += [bx((s * .4, 3.4, -.28), (.12, 6.7, .16), "planks", RED if s > 0 else (.2, .3, .55)) for s in (1, -1)] + [bx((-.22 if i % 2 else .22, .95 + i * .8, -.225), (.2, .05, .03), "planks", (.1, .08, .07)) for i in range(7)] + [sunburst((0, 7.7, -.3), .42)]
    v, t = lathe([(.05, .5), (.16, .47), (.21, .3), (.25, .06), (.33, -.02), (.3, -.03), (.2, .05), (.05, .3)], 14); o.append(sh(v + np.array([0, 6.72, -.1]), t, "gold", GOLD, False)); return o + [bx((.95, .5, .5), (.12, 1.1, .12), "planks", WOOD, (0, 0, -20)), bx((1.1, 1.0, .5), (.5, .26, .26), "bark", (.6, .5, .4), (0, 0, -20), bev=.04)]
@prop(circles=((0, 0, .15),), h=4)
def racepost(): return [bx((0, .3 + i * .55, 0), (.16, .55, .16), "planks", (.92, .9, .84) if i % 2 else RED, bev=.01) for i in range(6)] + [org(sdf.uni(ell((0, 3.68, 0), (.13, .16, .15)), k=.01), (-.2, 3.45, -.2), (.2, 3.9, .2), .035, 120, "bone", (.85, .8, .66)), two(sh(np.array([[.08, 3.4, 0], [.08, 2.9, 0], [1.0, 3.15, .06]]), np.array([[0, 1, 2]]), "cloth", (.16, .4, .3)))]
@prop(h=3)
def ghostballoon():
    """it has a face, and it is pleased"""
    o = [org(uni(ell((0, 0, 0), (.24, .3, .24)), cap((0, -.28, 0), (0, -.34, 0), .05, .02), k=.04), (-.3, -.42, -.3), (.3, .34, .3), .045, 420, "soulcap", (.75, 1.0, .85))] + rope((0, -.36, 0), (.05, -1.5, 0), .006, .06); return o + [org(ell((s * .085, .05, .215), (.03, .05, .02)), (s * .085 - .05, -.02, .17), (s * .085 + .05, .12, .25), .014, 40, "smooth", (.03, .03, .04)) for s in (1, -1)] + [org(ell((0, -.08, .22), (.05, .03, .02)), (-.07, -.13, .17), (.07, -.03, .26), .014, 40, "smooth", (.03, .03, .04))]
@prop((0, 0, 1.9, 2.0, 0), h=11)
def belfry():
    """a house on wheels, with nobody's best interests at heart. Goes toward +z"""
    o = [bx((sx * 1.6, 4.8, sz * 1.6), (.3, 9.2, .3), "planks", DWOOD, (sz * -1.5, 0, sx * 1.5), jit=.02, seed=sx + 2 * sz + 5) for sx in (1, -1) for sz in (1, -1)] + [bx((0, y, 0), (3.5, .2, 3.5), "planks", WOOD) for y in (1.0, 3.8, 6.6, 9.0)]
    for k, ry in enumerate((0, 90, 180, 270)): o += rot_all([bx((-1.45 + i * .42, 5.0 + .06 * (i % 3), 1.72), (.4, 7.6 if k else 5.2, .07), "planks", np.array(WOOD) * (.72 + .1 * ((i + k) % 3)), (0, 0, (i % 3 - 1) * .8), jit=.01) for i in range(8)], ry)
    o += [bx((0, 8.0, 1.95), (2.4, 2.0, .14), "planks", DWOOD, (-14, 0, 0)), *hang_((0, 6.8, 1.92), 1.5, 2.4, .16, .03, both=False)] + [bx((s * 1.6, 9.6, 0), (.16, 1.0, 3.4), "planks", WOOD) for s in (1, -1)]
    for s in (1, -1):
        for z in (1.2, -1.2): v, t = lathe([(.001, -.12), (.78, -.12), (.82, 0), (.78, .12), (.001, .12)], 16); o.append(sh(v @ rotm((0, 0, 90)).T + np.array([s * 1.95, .8, z]), t, "planks", (.5, .4, .3), True))
    return o + [bx((-1.5 + i * .6, 9.2 + .2 * (i % 2), 1.75), (.3, .9, .12), "planks", DWOOD) for i in range(6)]
@prop(h=2)
def figurehead():
    """she looks where you are going, and has seen worse. Faces +z"""
    v, t = sdf.skull(.0052, 900)[0]; M = rotm((-14, 0, 0)); o = [sh(v @ M.T * 2.4 + np.array([0, .62, .34]), t, "bone", (.85, .8, .66), False), org(uni(path([(0, .42, .24), (0, .1, .1), (0, -.5, -.3)], [.1, .17, .1]), k=.05), (-.3, -.75, -.6), (.3, .6, .5), .05, 340, "planks", (.34, .4, .36))]
    for s in (1, -1):
        for i in range(7): o.append(beam_((s * .12, .3 - i * .09, .08 - i * .05), (s * (.95 - i * .08), .75 - i * .2, -.45 - i * .05), .05, "bone", (.8, .75, .6), taper=.35))
    return o + [org(sph((0, .62, .5), .05), (-.08, .54, .42), (.08, .7, .58), .03, 40, "soul", (.3, 1, .7))]
@prop(h=1.5)
def swivel():
    """it fires teeth. Points toward +z"""
    v, t = lathe([(.001, -.62), (.12, -.6), (.15, -.4), (.13, .1), (.12, .6), (.17, .72), (.12, .74), (.08, .7), (.07, .3)], 12); M = rotm((90, 0, 0)); return [sh(v @ M.T + np.array([0, .75, .1]), t, "iron", (.2, .22, .22), False), bx((0, .3, 0), (.12, .7, .12), "iron", IRONC), bx((0, .6, 0), (.36, .1, .14), "iron", IRONC), org(sph((0, .75, .82), .06), (-.09, .66, .73), (.09, .84, .91), .035, 40, "soul", (.3, 1, .7))]
# what spells are made of
@prop(h=1)
def fx_rib():
    """a rib, one metre tall, curving toward +z"""
    t = np.linspace(0, 1, 9); P_ = np.stack([np.zeros(9), t, .3 * np.sin(t * 1.9) ** 2 * t], 1); r = .06 * (1 - t) ** .7 + .006; f = uni(path(list(P_), list(r)), sph((0, .02, 0), .075), sph((.02, .09, -.03), .045), k=.03); return [org(f, (-.15, -.1, -.14), (.15, 1.05, .5), .024, 110, "bone", (.8, .74, .6))]
@prop(h=1)
def fx_bone():
    """somebody's thigh, end to end one metre"""
    f = uni(path([(0, -.42, 0), (.012, -.1, .015), (.0, .2, .01), (-.02, .4, 0)], [.05, .032, .034, .046]), sph((.05, -.45, 0), .062), sph((-.045, -.455, .01), .058), sph((-.075, .455, 0), .066), sph((.035, .43, 0), .052), k=.028); return [org(f, (-.18, -.55, -.12), (.18, .56, .12), .024, 150, "bone", (.74, .67, .52))]
@prop(h=1)
def fx_skull():
    """a skull with its mouth open, a metre across"""
    (v, t), (jv, jt) = sdf.skull(.0052, 900); M = rotm((24, 0, 0)); jv = jv @ M.T + [0, -.014, -.004]; return [sh(v * 5.4, t, "bone", (.8, .74, .6), False), sh(jv * 5.4, jt, "bone", (.8, .74, .6), False)]
@prop(h=1)
def fx_lance():
    """two metres of somebody's shin, sharpened. Points along -z"""
    z = np.linspace(.9, -1.15, 9); r = [.05, .085, .07, .062, .06, .055, .045, .03, .006]; q = [path([(0, 0, a) for a in z], r)] + [path([(np.cos(a) * .06, np.sin(a) * .06, -.1 + k * .2), (np.cos(a) * .11, np.sin(a) * .11, .06 + k * .2), (np.cos(a) * .15, np.sin(a) * .15, .3 + k * .2)], [.026, .018, .003]) for k in range(3) for a in (k * 1.1, k * 1.1 + 3.14)]; return [org(uni(*q, k=.02), (-.24, -.24, -1.2), (.24, .24, 1.05), .034, 420, "bone", (.95, .9, .76))]
@prop(h=9)
def fx_hand():
    """somebody else's, and much bigger. One metre from elbow to fingertip, palm toward +z"""
    C_ = (.8, .74, .6); f = [path([(-.045, 0, 0), (-.05, .2, -.012), (-.035, .4, 0)], [.036, .024, .032]), path([(.045, 0, 0), (.05, .2, .012), (.032, .4, 0)], [.03, .021, .028])]
    f += [ell((x, .435 + .012 * (i % 2), .004), (.026, .024, .024)) for i, x in enumerate((-.05, -.018, .016, .048))]; o = [org(uni(*f, k=.018), (-.14, -.06, -.1), (.14, .5, .1), .014, 900, "bone", C_)]
    for i, (x, sp, L) in enumerate(((-.075, -.2, .86), (-.026, -.05, 1.0), (.026, .09, .95), (.075, .25, .76))):
        q = np.array([x * .72, .455, 0]); a = 0.0; g = []; d = np.array([sp, 1.0, 0])
        for j, l in enumerate((.17, .125, .085, .062)):
            v = np.array([d[0], np.cos(a), np.sin(a)]); v = v / np.linalg.norm(v); e = q + v * l * L; r = .021 - .003 * j; g.append(path([q, (q + e) / 2, e - v * .008], [r, r * .66, r * .95 if j < 3 else .004])); q = e; a += (.16, .34, .32, 0)[j]
        g = uni(*g, k=.006); lo, hi = np.array([x * .72 - .1 + min(sp, 0) * .5, .4, -.06]), np.array([x * .72 + .1 + max(sp, 0) * .5, 1.0, .34]); o.append(org(g, lo, hi, .0115, 620, "bone", C_))
    q = np.array([-.052, .44, .012]); g = []
    for j, (v, l) in enumerate((((-.75, .55, .42), .12), ((-.42, .8, .5), .09), ((-.1, .85, .6), .07))): v = np.array(v) / np.linalg.norm(v); e = q + v * l; g.append(path([q, (q + e) / 2, e - v * .008], [.023, .016, .021 if j < 2 else .005])); q = e
    return o + [org(uni(*g, k=.006), (-.26, .38, -.05), (.0, .72, .24), .0115, 560, "bone", C_)]
@prop(h=1)
def fx_raven():
    """seen from below, mostly. Flies toward +z"""
    r = RN(31); K_ = (.030, .030, .042); f = uni(ell((0, 0, -.02), (.072, .066, .19)), ell((0, .040, .185), (.052, .054, .062)), cap((0, .02, .10), (0, .040, .18), .055, .050), cap((0, -.0, -.16), (0, .008, -.30), .048, .020), k=.045); o = [org(f, (-.16, -.14, -.40), (.16, .16, .3), .014, 620, "smooth", np.array(K_) * .8)]
    P, N = dotted(f, (-.12, -.11, -.33), (.12, .13, .235), .024, r); fore = np.clip((P[:, 2] - .08) / .10, 0, 1); d = np.stack([0 * P[:, 0], .12 * N[:, 1] * 0, -np.ones(len(P))], 1); vary = lambda n: np.tile(np.array(K_) * 1.35, (n, 1)) * r.uniform(.75, 1.35, (n, 1)); o.append(feathers(P, N, d, .056 - .032 * fore, .0165 - .0075 * fore, vary(len(P)), .05, 1.25)); a = np.linspace(-.40, .40, 7)
    o.append(feathers(np.stack([np.sin(a) * .05, .012 - np.abs(a) * .012, np.full(7, -.27)], 1), np.tile((0, 1.0, 0), (7, 1)), np.stack([np.sin(a), 0 * a, -np.cos(a)], 1), .22 * (1 - np.abs(a) * .25), .026, vary(7), .02, 1.2))
    beak = [org(path([(0, .046, .232), (0, .046, .275), (0, .034, .325)], [.024, .019, .004]), (-.04, .0, .20), (.04, .09, .34), .008, 120, "leather", (.045, .045, .05)), org(path([(0, .026, .232), (0, .024, .270), (0, .022, .305)], [.013, .010, .003]), (-.03, .0, .20), (.03, .05, .32), .007, 60, "leather", (.04, .04, .045))]; legs = [org(uni(cap((s * .028, -.055, -.10), (s * .030, -.070, -.21), .007, .005), *[cap((s * .030, -.070, -.21), (s * .030 + q * .018, -.078, -.245), .004, .002) for q in (-1, 0, 1)]), (s * .03 - .05, -.10, -.27), (s * .03 + .05, -.03, -.08), .007, 90, "leather", (.05, .05, .055)) for s in (1, -1)]
    return o + beak + legs + [org(sph((s * .047, .056, .208), .0095), (s * .047 - .014, .042, .194), (s * .047 + .014, .070, .222), .005, 40, "soul", (.3, 1, .7)) for s in (1, -1)]
@prop(h=1)
def fx_wing():
    """the right one. Hinged at the origin, out along +x"""
    r = RN(32); K_ = np.array((.030, .030, .042)); vary = lambda n, k=1.35: np.tile(K_ * k, (n, 1)) * r.uniform(.75, 1.35, (n, 1)); arm = uni(path([(0, 0, .02), (.20, .012, .055), (.42, .006, .045), (.58, 0, .02)], [.030, .024, .017, .007]), k=.01); o = [org(arm, (-.05, -.05, -.05), (.64, .06, .12), .012, 260, "smooth", K_ * .8)]
    for n, x0, x1, z, L0, L1, w, y, fan in ((10, .03, .36, .030, .235, .27, .030, -.004, .16), (9, .37, .585, .030, .285, .36, .024, -.002, 1.15), (11, .03, .50, .042, .150, .16, .027, .006, .5), (13, .02, .54, .055, .090, .085, .024, .012, .6)):  # those of the arm, those of the hand, and over them two rows of short ones
        t = np.linspace(0, 1, n); P = np.stack([x0 + (x1 - x0) * t, np.full(n, y), z - .025 * t ** 2 * (x1 > .55)], 1); a = fan * t ** 1.3 + (.10 if x1 > .55 else 0); o.append(feathers(P, np.tile((0, 1.0, .10), (n, 1)), np.stack([np.sin(a), 0 * a, -np.cos(a)], 1), L0 + (L1 - L0) * np.sin(t * np.pi * .75), w, vary(n), .03, 1.2))
    return o
@prop(h=1)
def fx_lantern():
    """nobody is holding it"""
    I_ = (.16, .16, .17); o = [bx((0, -.2, 0), (.26, .05, .26), "iron", I_, bev=.01), bx((0, .16, 0), (.26, .05, .26), "iron", I_, bev=.01), bx((0, .23, 0), (.17, .1, .17), "iron", I_, bev=.02, taper=.35)] + [bx((x * .1, -.02, z * .1), (.022, .34, .022), "iron", I_, bev=0.0) for x in (1, -1) for z in (1, -1)]
    v, t = lathe([(.05, .3), (.065, .315), (.05, .33), (.038, .315), (.05, .3)], 12); return o + [org(ell((0, -.05, 0), (.05, .1, .05)), (-.08, -.18, -.08), (.08, .08, .08), .018, 140, "soul", (.3, 1, .7)), sh(v, t, "iron", I_, False)]
@prop(h=1)
def hall_standard():
    """what Dunmere marched behind: a pole, a sun on the top of it, and a flag that has been in the rain"""
    G_ = (.78, .56, .18); W_ = (.3, .2, .12); r = np.random.default_rng(7); n, m = 11, 14; V = []
    for j in range(m):
        for i in range(n): u, v = i / (n - 1), j / (m - 1); V.append((-.62 + 1.24 * u + .03 * np.sin(v * 7), 4.0 - 2.5 * v - (.28 * abs(u - .5) * 2 if j == m - 1 else 0), .1 + (.07 * np.sin(u * 5.2 + v * 2.2) + .03 * np.sin(u * 11 - v * 3)) * (.25 + v)))
    V = np.array(V); Q = quads(grid(m, n, False)); o = [sh(V, Q, "cloth", (.62, .12, .09), False), sh(V - [0, 0, .012], Q[:, ::-1], "cloth", (.5, .1, .08), False), bx((0, 2.1, 0), (.1, 4.6, .1), "planks", W_, bev=.02), bx((0, 4.04, .04), (1.5, .08, .08), "planks", W_, bev=.02), bx((0, 4.72, 0), (.3, .3, .06), "gold", G_, (0, 0, 45), bev=.02)]
    o += [bx((np.sin(a) * .34, 4.72 + np.cos(a) * .34, 0), (.05, .2, .04), "gold", G_, (0, 0, -np.degrees(a)), bev=.01, taper=.3) for a in np.linspace(0, 5.5, 8)] + [bx((np.sin(a) * .2, 2.86 + np.cos(a) * .2 - .02, .2), (.07, .17, .025), "gold", G_, (0, 0, -np.degrees(a)), bev=.005) for a in np.linspace(0, 5.24, 6)]
    o += [bx((np.sin(a) * .3, .16, np.cos(a) * .3), (.1, .62, .1), "planks", W_, (np.cos(a) * -42, 0, np.sin(a) * 42), bev=.015) for a in (0, 2.09, 4.19)] + [bx((s * .7, 3.96, .04), (.07, .22, .07), "gold", G_, bev=.015) for s in (1, -1)]
    return o
@prop(h=1)
def hall_candle():
    """as tall as a man and a half, and it has been burning since he was a boy"""
    WX = (.9, .84, .68); I_ = (.17, .15, .14); f = uni(cap((0, .5, 0), (0, 2.2, 0), .125, .1), *[cap((np.sin(a) * .1, y, np.cos(a) * .1), (np.sin(a) * .125, y - L, np.cos(a) * .125), .02, .032) for a, y, L in ((.3, 2.12, .5), (1.5, 2.1, .9), (2.6, 2.15, .35), (3.9, 2.1, .7), (5.1, 2.12, 1.1))], ell((0, .5, 0), (.2, .06, .2)), k=.03)
    v, t = lathe([(.05, 0), (.42, 0), (.44, .06), (.2, .12), (.12, .2), (.12, .34), (.38, .42), (.4, .5), (.36, .5), (.1, .44)], 18)
    return [org(noise(f, .008, 9), (-.4, .35, -.4), (.4, 2.4, .4), .022, 1100, "smooth", WX), sh(v, t, "iron", I_, False), org(cap((0, 2.18, 0), (.015, 2.36, 0), .014, .01), (-.05, 2.1, -.05), (.06, 2.42, .05), .01, 40, "leather", (.05, .04, .04))]
@prop(h=1)
def hall_ice():
    """it comes up all at once, and it is not in any hurry to go"""
    r = RN(11); return cluster_(r, "ice", (.60, .81, .95), [(0, 0, 3.75, .56)] + [(i / 7 * 6.28 + r.uniform(-.2, .2), r.uniform(.46, .62), r.uniform(1.4, 2.8), r.uniform(.22, .32)) for i in range(7)], 11, lean=.36)
TB_ = (.17, .17, .19)
def bedstead_():
    o = [lat([(.035, 0), (.035, 1.0 if z > 0 else .72), (.055, (1.0 if z > 0 else .72) + .03), (.001, (1.0 if z > 0 else .72) + .1)], "iron", TB_, 7, (sx * .46, 0, z)) for sx in (1, -1) for z in (.98, -.98)]
    o += [bx((0, h, z), (.92, .035, .035), "iron", TB_, bev=.008) for h, z in ((.95, .98), (.6, .98), (.68, -.98), (.42, -.98))] + [bx((x, .78, .98), (.02, .36, .02), "iron", TB_, bev=.0) for x in (-.28, -.14, 0, .14, .28)] + [bx((x, .55, -.98), (.02, .27, .02), "iron", TB_, bev=.0) for x in (-.23, 0, .23)]
    o += [bx((sx * .46, .33, 0), (.045, .06, 1.96), "iron", TB_, bev=.01) for sx in (1, -1)] + [bx((0, .43, 0), (.88, .18, 1.86), "cloth", (.74, .7, .6), bev=.06, jit=.01)]
    o += [bx((0, .78, 1.24), (.72, 1.5, .15), "stone", (.62, .63, .64), (3, 0, 0), bev=.06, jit=.02, taper=.9), org(cap((0, 1.44, 1.2), (0, 1.52, 1.2), .33, .3), (-.4, 1.35, 1.1), (.4, 1.86, 1.32), .07, 80, "stone", (.6, .61, .62))]
    return o
@prop((0, 0, .5, 1.1, 0), h=1)
def town_bed():
    """iron, with the blanket turned down"""
    f = noise(uni(ell((0, .55, .72), (.34, .085, .17)), k=.02), .012, 12, 3)
    return bedstead_() + [org(f, (-.45, .4, .45), (.45, .72, .98), .035, 260, "cloth", (.9, .88, .8)), bx((0, .54, -.3), (.94, .05, 1.22), "cloth", (.34, .56, .5), bev=.02, jit=.012), bx((0, .575, .28), (.94, .035, .2), "cloth", (.85, .83, .75), bev=.012, jit=.01)]
@prop((0, 0, .5, 1.1, 0), h=1)
def town_bed_full():
    """and this one is taken"""
    f = noise(uni(cap((0, .55, .5), (0, .55, -.05), .2, .24), cap((.1, .53, -.05), (.12, .52, -.8), .15, .09), cap((-.1, .53, -.05), (-.12, .52, -.8), .15, .09), ell((0, .5, -.1), (.46, .09, .85)), k=.1), .014, 9, 5); sk = uni(sph((0, .66, .72), .115), ell((0, .62, .81), (.07, .05, .05)), k=.03)
    o = bedstead_() + [org(noise(ell((0, .55, .74), (.36, .08, .17)), .012, 12, 3), (-.45, .4, .45), (.45, .72, .98), .035, 220, "cloth", (.9, .88, .8)), org(f, (-.55, .36, -1.0), (.55, .92, .62), .04, 1100, "cloth", (.34, .56, .5)), org(sk, (-.16, .5, .56), (.16, .82, .9), .022, 320, "bone", (.82, .78, .66)), bx((.3, .7, -.1), (.07, .05, .42), "bone", (.8, .76, .64), (0, 14, 0), bev=.015)]
    return o + [lat([(.09, 0), (.1, .03), (.04, .05), (.035, .12)], "iron", TB_, 8, (.62, 0, .86)), lat([(.03, .12), (.028, .3), (.001, .31)], "smooth", (.88, .84, .7), 7, (.62, 0, .86)), org(ell((.62, .36, .86), (.022, .06, .022)), (.57, .28, .81), (.67, .44, .91), .014, 60, "soul", (.4, 1, .7))]
@prop(circles=((0, -2.3, .45), (0, 2.3, .45)), h=4)
def town_arch():
    """two stone posts, an iron arch, and what it says on it. You go through along +z"""
    I_ = (.13, .13, .15); o = []
    for s in (1, -1): o += [bx((s * 2.3, 1.45, 0), (.72, 2.9, .72), "stone", (.6, .6, .6), bev=.05, jit=.015), bx((s * 2.3, 2.98, 0), (.95, .2, .95), "stone", (.66, .66, .66), bev=.05), bx((s * 2.3, .14, 0), (.95, .3, .95), "stone", (.55, .55, .55), bev=.05), org(noise(ell((s * 2.3, 3.3, 0), (.26, .27, .25)), .01, 9), (s * 2.3 - .4, 3.0, -.4), (s * 2.3 + .4, 3.7, .4), .06, 200, "bone", (.78, .74, .62))]
    A = np.linspace(0, np.pi, 17)
    for R, y in ((2.1, 3.0), (1.72, 3.0)): Q = [(np.cos(a) * R, y + np.sin(a) * R * .62, 0) for a in A]; o += [bx(tuple((np.array(a) + b) / 2), (np.linalg.norm(np.array(b) - a) + .02, .06, .06), "iron", I_, (0, 0, np.degrees(np.arctan2(b[1] - a[1], b[0] - a[0]))), bev=.01) for a, b in zip(Q[:-1], Q[1:])]
    o += [bx((np.cos(a) * 1.91, 3.0 + np.sin(a) * 1.91 * .62, 0), (.03, .27, .03), "iron", I_, (0, 0, np.degrees(a) - 90), bev=.0) for a in A[1:-1]] + [bx((0, 3.02, 0), (3.9, .34, .05), "iron", (.1, .1, .12), bev=.01)]
    G = {"T": ((0, .1, .16, .04), (0, -.02, .04, .22)), "H": ((-.07, 0, .04, .26), (.07, 0, .04, .26), (0, 0, .12, .04)), "E": ((-.06, 0, .04, .26), (.02, .11, .13, .035), (.01, 0, .1, .035), (.02, -.11, .13, .035)), "F": ((-.06, 0, .04, .26), (.02, .11, .13, .035), (.01, 0, .1, .035)), "I": ((0, 0, .04, .26),), "L": ((-.06, 0, .04, .26), (.02, -.11, .13, .035)), "D": ((-.06, 0, .04, .26), (.01, .11, .1, .035), (.01, -.11, .1, .035), (.07, 0, .04, .18)), " ": ()}
    x = -1.36
    for ch in "THE FIELD": o += [bx(((x + dx) * (1 if z > 0 else -1), 3.02 + dy, z), (w, h, .03), "gold", (.86, .68, .3), bev=.0) for dx, dy, w, h in G[ch] for z in (.035, -.035)] if ch != " " else []; x += .34
    return o + [bx((0, 4.42, 0), (.34, .34, .05), "gold", (.86, .68, .3), (0, 0, 45), bev=.01), org(cap((0, 4.36, .05), (0, 4.46, .05), .09, .07), (-.12, 4.24, -.08), (.12, 4.58, .16), .03, 80, "bone", (.8, .76, .64))]
@prop(circles=((0, 0, .25),), h=3)
def town_lamp():
    """somebody's spine, and at the top of it somebody's hand, holding a light"""
    B_ = (.76, .72, .6); o = [org(noise(cap((np.sin(i * .5) * .03, .2 + i * .145, 0), (np.sin(i * .5) * .03, .25 + i * .145, 0), .075, .068), .008, 14, i), (-.16, .08 + i * .145, -.14), (.16, .38 + i * .145, .14), .035, 70, "bone", np.array(B_) * (.9 + .1 * (i % 2))) for i in range(17)]
    o += [bx((0, .08, 0), (.5, .18, .5), "stone", (.55, .55, .56), bev=.05)] + [tusk([(np.sin(a) * .06, 2.62, np.cos(a) * .06), (np.sin(a) * .24, 2.78, np.cos(a) * .24), (np.sin(a) * .23, 3.05, np.cos(a) * .23)], .03, B_, 60) for a in np.linspace(0, 5.03, 5)]
    return o + [bx((0, 2.9, 0), (.2, .26, .2), "soul", (.4, 1, .72), bev=.04), bx((0, 3.06, 0), (.28, .05, .28), "iron", (.14, .14, .16), bev=.01), bx((0, 3.13, 0), (.16, .1, .16), "iron", (.14, .14, .16), bev=.01, taper=.2)]
@prop(circles=((-1.0, 0, .2), (1.0, 0, .2)), h=2.6)
def town_bower():
    """black roses, over your head"""
    r = RN(201); I_ = (.14, .14, .15); o = [bx((sx * 1.05, 1.15, z), (.05, 2.3, .05), "iron", I_, bev=.01) for sx in (1, -1) for z in (.45, -.45)]; A = np.linspace(0, np.pi, 11)
    for z in (.45, 0, -.45): Q = [(np.cos(a) * 1.05, 2.3 + np.sin(a) * .8, z) for a in A]; o += [bx(tuple((np.array(a) + b) / 2), (np.linalg.norm(np.array(b) - a) + .02, .04, .04), "iron", I_, (0, 0, np.degrees(np.arctan2(b[1] - a[1], b[0] - a[0]))), bev=.0) for a, b in zip(Q[:-1], Q[1:])]
    C = []
    for i in range(96):
        a = r.uniform(-.95, np.pi + .95); z = r.uniform(-.55, .55); c = np.array([np.cos(np.clip(a, 0, np.pi)) * 1.07, 2.3 + np.sin(np.clip(a, 0, np.pi)) * .8, z]); c[1] -= max(0, -a, a - np.pi) * 2.2; C.append(c + r.normal(size=3) * .06)
    C = np.array(C); p = cards(C, r.normal(size=(96, 3)), r.uniform(.24, .4, 96), "leaf", (.2, .32, .17), r); p.n = np.repeat(np.array([U(c - [0, 1.4, 0]) for c in C]), 4, 0); o.append(p)
    for i in range(34): c = C[r.integers(96)] + r.normal(size=3) * .1; q = r.uniform(.06, .095); o.append(lat([(.001, -q * .5), (q, -q * .1), (q * .95, q * .5), (q * .5, q * .3), (.001, q * .55)], "cloth", (.075, .03, .05) if i % 5 else (.34, .03, .06), 7, tuple(c)))
    return o
@prop(circles=((0, 0, .6),), h=6)
def town_willow():
    """it was always going to be a willow"""
    r = RN(202); o = [trunk([(0, -.4, 0), (.15, 1.3, .05), (-.1, 2.6, .1), (.1, 3.6, 0)], [.52, .4, .33, .22], tris=260)]; C, D, S_ = [], [], []
    for i in range(9): a = i / 9 * 6.283 + r.uniform(-.2, .2); L = r.uniform(1.6, 2.4); e = np.array([np.sin(a) * L, 4.7 + r.uniform(-.3, .5), np.cos(a) * L]); o.append(trunk([(0, 3.0, 0), tuple(e * [.5, 1.02, .5]), tuple(e)], [.17, .1, .05], tris=60))
    for i in range(54):  # what hangs down
        a = r.uniform(0, 6.283); R = 3.1 * np.sqrt(r.uniform(.12, 1.0)); top = 5.6 - R * R * .13 + r.uniform(-.25, .25); low = r.uniform(.5, 1.9) + max(0, 1.6 - R) * 1.2; n = int((top - low) / .3)
        for j in range(n): q = j / max(n, 1); C.append([np.sin(a) * (R + .3 * np.sin(q * 2.2)), top - j * .3, np.cos(a) * (R + .3 * np.sin(q * 2.2))]); D.append([np.sin(a) + r.normal() * .5, .05, np.cos(a) + r.normal() * .5]); S_.append(r.uniform(.2, .3) * (1.0 - q * .35))
    for i in range(46): a = r.uniform(0, 6.283); R = 2.9 * np.sqrt(r.random()); C.append([np.sin(a) * R, 5.7 - R * R * .13 + r.uniform(-.2, .2), np.cos(a) * R]); D.append([np.sin(a) * .4, 1, np.cos(a) * .4]); S_.append(r.uniform(.34, .5))
    C = np.array(C); C[:, 1] = np.maximum(C[:, 1], .45); p = cards(C, np.array(D), S_, "leaf", (.4, .5, .28), r); p.n = np.repeat(np.array([U([c[0], 1.4, c[2]]) for c in C]), 4, 0); return o + [p]
@prop((0, 0, .95, .35, 0), h=.6)
def town_bench():
    """coffin lids, mostly"""
    return [bx((0, .47, .02), (1.9, .06, .46), "planks", WOOD, bev=.015), bx((0, .86, -.25), (1.9, .4, .05), "planks", WOOD, (-9, 0, 0), bev=.015), bx((0, .87, -.21), (.3, .05, .03), "gold", (.6, .48, .22), (-9, 0, 0), bev=.005), bx((0, .87, -.21), (.05, .3, .03), "gold", (.6, .48, .22), (-9, 0, 0), bev=.005)] + [p for s in (1, -1) for p in (tusk([(s * .8, -.02, .2), (s * .82, .3, .16), (s * .78, .5, .0)], .05, BN, 60), tusk([(s * .8, -.02, -.26), (s * .8, .5, -.2), (s * .8, 1.12, -.34)], .05, BN, 70))]
@prop(circles=((0, 0, .75),), h=2.4)
def town_raven():
    """it takes a great deal of patience. Looks along +z"""
    r = RN(203); L_ = (.13, .2, .1); f = uni(ell((0, 1.62, -.05), (.4, .46, .62)), sph((0, 2.2, .38), .27), cap((0, 1.45, -.5), (0, 1.2, -1.1), .26, .12), k=.16); B_ = [((0, 1.62, -.05), (.4, .46, .62), 210), ((0, 2.2, .38), (.27, .27, .27), 80), ((0, 1.3, -.82), (.22, .16, .34), 60), ((0, .58, -.05), (.47, .53, .47), 330)]; C, D = [], []
    for c, q, n in B_:
        for i in range(n): u_ = 1 - 2 * (i + .5) / n; v = np.array([np.sin(i * 2.39996) * np.sqrt(1 - u_ * u_), u_, np.cos(i * 2.39996) * np.sqrt(1 - u_ * u_)]); v = v if c[1] > .7 else (lambda w, k: np.where(np.arange(3) == k, np.sign(w), w))(r.uniform(-1, 1, 3), int(r.choice((0, 0, 1, 2, 2)))); C.append(np.array(c) + v * q * 1.02); D.append(v + r.normal(size=3) * .25)
    p = cards(np.array(C), np.array(D), r.uniform(.13, .20, len(C)), "leaf", (.26, .40, .19), r); p.n = np.repeat(np.array([U(d) for d in D]), 4, 0)
    return [org(f, (-.6, .95, -1.35), (.6, 2.6, .8), .09, 520, "leather", L_), p, tusk([(0, 2.2, .58), (0, 2.17, .85), (0, 2.08, 1.02)], .085, (.2, .19, .17), 70), bx((0, .55, -.05), (.95, 1.1, .95), "leather", L_, bev=.12, jit=.03), bx((0, .1, -.05), (1.15, .24, 1.15), "stone", (.6, .6, .6), bev=.05)] + [lat([(.001, -.02), (.035, 0), (.001, .02)], "soul", (.4, 1, .7), 6, (s * .2, 2.27, .54)) for s in (1, -1)]
@prop(circles=((0, 0, .75),), h=1.2)
def town_moondial():
    """there is always enough of it left"""
    o = [lat([(.75, 0), (.75, .16), (.6, .2), (.3, .3), (.24, .5), (.24, .85), (.42, 1.0), (.66, 1.06), (.66, 1.14), (.001, 1.15)], "marble", (.66, .7, .76), 20), lat([(.6, 1.15), (.6, 1.17), (.56, 1.17), (.56, 1.15)], "gold", (.6, .62, .66), 24)]
    return o + [bx((np.sin(a) * .48, 1.16, np.cos(a) * .48), (.03 if i % 3 else .06, .015, .1), "gold", (.62, .64, .7), (0, np.degrees(a), 0), bev=.0) for i, a in enumerate(np.linspace(0, 5.76, 12))] + [org(lambda q: np.maximum(np.maximum(np.hypot(q[..., 1] - 1.42, q[..., 2]) - .27, .25 - np.hypot(q[..., 1] - 1.52, q[..., 2] - .09)), np.abs(q[..., 0]) - .025), (-.06, 1.12, -.32), (.06, 1.75, .32), .016, 420, "soul", (.55, .8, 1.0))]
@prop(circles=((0, 0, 3.2),), h=.4)
def town_band():
    """six posts, a roof, and an echo"""
    o = [lat([(3.3, 0), (3.3, .32), (3.1, .38), (.001, .38)], "planks", (.42, .32, .24), 6, flat=True), lat([(3.55, 0), (3.55, .16), (3.3, .16)], "stone", (.58, .58, .58), 6, flat=True)]
    for i in range(6): a = i * np.pi / 3 + np.pi / 6 * 0; x, z = np.sin(a) * 3.0, np.cos(a) * 3.0; o += [bx((x, 1.75, z), (.13, 2.8, .13), "planks", (.12, .2, .17), (0, np.degrees(a), 0), bev=.02)] + ([bx((np.sin(a + np.pi / 6) * 2.62, h, np.cos(a + np.pi / 6) * 2.62), (2.9, .07, .06), "planks", (.12, .2, .17), (0, np.degrees(a) + 30, 0), bev=.01) for h in (1.12, .62)] if i else [])
    o += [lat([(3.75, 3.1), (3.7, 3.2), (2.5, 3.75), (1.2, 4.35), (.35, 4.9), (.12, 5.3), (.001, 5.6)], "shingle", (.2, .3, .28), 6, flat=True), lat([(3.6, 3.1), (.2, 4.3)], "planks", (.4, .3, .22), 6, flat=True), org(ell((0, 5.7, 0), (.14, .15, .14)), (-.2, 5.5, -.2), (.2, 5.9, .2), .05, 90, "bone", (.8, .76, .64))]
    return o + [bx((np.sin(a) * 1.5, .62, np.cos(a) * 1.5), (.42, .5, .42), "planks", WOOD, (0, np.degrees(a), 0), bev=.02) for a in (-.9, 0, .9)] + [bx((np.sin(a) * .7, .95, np.cos(a) * .7), (.44, .34, .03), "planks", (.3, .22, .16), (-22, np.degrees(a), 0), bev=.01) for a in (-.9, 0, .9)] + [bx((np.sin(a) * .7, .55, np.cos(a) * .7), (.04, .7, .04), "iron", (.2, .2, .2), bev=.0) for a in (-.9, 0, .9)]
@prop((0, 0, .9, .9, 0), h=4)
def town_plinth(): return [bx((0, .16, 0), (2.0, .34, 2.0), "stone", (.56, .56, .57), bev=.05), bx((0, .9, 0), (1.36, 1.24, 1.36), "stone", (.64, .64, .65), bev=.04, jit=.01), bx((0, 1.56, 0), (1.62, .14, 1.62), "stone", (.68, .68, .69), bev=.04), bx((0, .98, .7), (.86, .4, .03), "gold", (.7, .55, .26), bev=.008)] + [bx((x, .98 + y, .72), (w, .035, .02), "iron", (.14, .12, .1), bev=.0) for x, y, w in ((0, .1, .6), (0, .0, .7), (0, -.1, .44))]
@prop(circles=((0, 0, 1.2),), h=3)
def town_tooth():
    """one of thirty-one"""
    f = uni(ell((0, 2.5, 0), (.85, .55, .75)), cap((-.42, 2.2, 0), (-.5, -.3, .1), .5, .2), cap((.42, 2.2, 0), (.55, -.3, -.1), .5, .18), k=.3)
    return [org(noise(f, .03, 4, 8), (-1.2, -.4, -1.1), (1.2, 3.2, 1.1), .1, 900, "bone", (.84, .78, .62)), lat([(1.5, -.1), (1.45, .14), (1.2, .2), (.001, .22)], "stone", (.55, .55, .56), 9, flat=True), bx((0, .42, 1.12), (.8, .5, .05), "gold", (.6, .47, .22), (-14, 0, 0), bev=.01)]
@prop(h=.4)
def town_cat():
    """sitting, and not in any hurry. Looks along +z"""
    K_ = (.06, .06, .065); f = uni(ell((0, .15, -.055), (.088, .13, .115)), ell((0, .22, .0), (.066, .12, .07)), cap((0, .28, .02), (0, .36, .055), .052, .044), k=.045); f = uni(f, *[ell((s * .062, .085, -.03), (.042, .078, .088)) for s in (1, -1)], k=.02); f = uni(f, *[cap((s * .036, .02, .078), (s * .036, .21, .045), .018, .032) for s in (1, -1)], k=.02)
    f = uni(f, *[ell((s * .037, .014, .098), (.023, .016, .034)) for s in (1, -1)], *[ell((s * .07, .014, .062), (.022, .015, .045)) for s in (1, -1)], k=.012); head = uni(ell((0, .415, .078), (.060, .054, .058)), *[ell((s * .017, .394, .128), (.019, .016, .018)) for s in (1, -1)], ell((0, .408, .127), (.012, .014, .018)), k=.018)
    head = uni(head, *[path([(s * .036, .445, .072), (s * .043, .478, .068), (s * .047, .515, .064)], [.021, .014, .003]) for s in (1, -1)], k=.010); tail = path([(0, .045, -.15), (.055, .028, -.19), (.12, .025, -.18), (.17, .025, -.11), (.175, .024, -.03), (.15, .024, .04), (.105, .026, .09), (.075, .028, .115)], [.026, .024, .023, .022, .021, .020, .018, .012])
    return [org(noise(uni(uni(f, head, k=.03), tail, k=.018), .0014, 70), (-.2, -.02, -.28), (.26, .54, .2), .0085, 3400, "cloth", K_), org(ell((0, .411, .1455), (.0065, .0045, .005)), (-.015, .40, .135), (.015, .42, .155), .0025, 40, "smooth", (.42, .2, .2))] + [org(ell((s * .0245, .421, .1255), (.0125, .0098, .010), rotm((0, s * 22, s * 14))), (s * .0245 - .02, .403, .108), (s * .0245 + .02, .440, .142), .003, 90, "soul", (.9, 1, .4)) for s in (1, -1)] + [org(ell((s * .0262, .421, .1348), (.0022, .0085, .0022)), (s * .0262 - .006, .409, .129), (s * .0262 + .006, .433, .140), .0016, 40, "dark", (.01, .01, .01)) for s in (1, -1)]
# ---------------------------------------------------------------- the Hall of the Defeated, from inside
@prop(h=1)
def hall_room():
    """a long room with a fire at one end of it and a door at the other. Seventeen wide, thirty-eight long"""
    r = RN(210); ST = (.5, .5, .53); DK = (.4, .3, .22); o = []
    for i in range(6):
        for j in range(13): o.append(bx((-7.1 + i * 2.84, -.1, -17.5 + j * 2.92), (2.8, .2, 2.88), "slab", np.array(ST) * r.uniform(.72, .95), bev=.02))
    for s in (1, -1):
        for z in range(-16, 20, 8): o += [bx((s * 8.75, 2.2, z - .0 + 0), (.7, 4.4, 5.6), "stone", ST, bev=.0), bx((s * 8.45, 4.6, z + 4 - 4), (.5, .35, 5.7), "stone", np.array(ST) * 1.15, bev=.05)]
        for z in range(-20, 24, 8): o += [bx((s * 8.5, 4.6, z), (1.2, 9.2, 2.4), "stone", np.array(ST) * .95, bev=.04)]
        o += [bx((s * 8.95, 7.9, 0), (.5, 2.8, 40), "stone", np.array(ST) * .85, bev=.0)]
        for z in range(-16, 20, 8): o += pane_((s * 8.72, 5.7, z), 2.4, 1.5, -90 * s, "stained", .5) + [bx((s * 8.9, 5.4, z), (.2, 2.4, 5.6), "stone", np.array(ST) * .3, bev=.0)]
    for z in range(-20, 24, 8):  # a roof that was a ship, once
        o += [bx((0, 8.6, z), (17.4, .42, .4), "planks", DK, bev=.04)] + [p for s in (1, -1) for p in (bx((s * 4.4, 10.3, z), (9.6, .36, .36), "planks", DK, (0, 0, -s * 22), bev=.04), bx((s * 6.4, 7.7, z), (3.0, .26, .3), "planks", DK, (0, 0, s * 40), bev=.03))] + [bx((0, 10.3, z), (.32, 3.2, .32), "planks", DK, bev=.03)]
    for s in (1, -1):
        for k in range(6): o.append(bx((s * (1.0 + k * 1.55), 12.0 - k * .63, 0), (1.62, .12, 41), "planks", np.array(DK) * r.uniform(.6, .8), (0, 0, -s * 22), bev=.0))
    o += [bx((0, 5.6, 20.3), (18, 11.6, .6), "stone", np.array(ST) * .85, bev=.0), bx((0, 5.6, -20.3), (18, 11.6, .6), "stone", np.array(ST) * .85, bev=.0)] + [p for p in rot_all(door((0, 0, 0), 2.6, 3.6), 180, (0, 0, 19.95))]
    # the fire
    o += [bx((s * 2.1, 1.7, -19.3), (.9, 3.4, 1.5), "stone", np.array(ST) * 1.1, bev=.05) for s in (1, -1)] + [bx((0, 3.7, -19.2), (5.6, .6, 1.9), "stone", np.array(ST) * 1.2, bev=.06), bx((0, 7.2, -19.6), (3.6, 6.6, 1.0), "stone", ST, bev=.05, taper=.7), bx((0, 1.6, -20.0), (3.4, 3.2, .1), "dark", (.1, .08, .07), bev=.0), bx((0, .1, -19.2), (3.4, .3, 1.6), "stone", np.array(ST) * .6, bev=.03)] + blaze((0, .3, -19.2), .75, 1.6, 4) + [bx((x, .36, -19.2 + .1 * k), (1.7, .24, .24), "bark", (.3, .2, .14), (0, 14 * (k * 2 - 1), 0), bev=.05) for k, x in enumerate((-.1, .15))]
    # where you sit, and the way to it
    o += [bx((0, .1 + k * .18, -14.6 - k * .35), (7.6 - k * 1.0, .2, 5.0 - k * .8), "slab", np.array(ST) * (.9 + .1 * k), bev=.03) for k in range(3)] + [bx((0, .015, 2.4), (2.6, .03, 30), "cloth", (.13, .23, .2), bev=.0)] + [bx((s * 1.24, .02, 2.4), (.09, .035, 30), "cloth", (.7, .55, .28), bev=.0) for s in (1, -1)]
    for z in (-8, 0, 8):
        o += [lat([(.98, 6.3), (1.04, 6.36), (1.04, 6.48), (.98, 6.54)], "iron", (.13, .13, .14), 18, (0, 0, z)), bx((0, 7.6, z), (.04, 2.1, .04), "iron", (.13, .13, .14), bev=.0)] + [p for i in range(8) for a in (i * np.pi / 4,) for p in (lat([(.045, 6.54), (.04, 6.8), (.001, 6.81)], "smooth", (.88, .84, .7), 6, (np.sin(a) * 1.0, 0, z + np.cos(a) * 1.0)), org(ell((np.sin(a) * 1.0, 6.89, z + np.cos(a) * 1.0), (.03, .08, .03)), (np.sin(a) - .06, 6.78, z + np.cos(a) - .06), (np.sin(a) + .06, 7.0, z + np.cos(a) + .06), .02, 50, "ember", (1, .7, .3)))]
    return o
@prop((0, 0, 3.0, .75, 0), h=.9)
def hall_table():
    """long, and laid for whoever turns up"""
    r = RN(211); o = [bx((0, .8, 0), (6.0, .1, 1.5), "planks", (.4, .29, .2), bev=.02), bx((0, .86, 0), (5.2, .015, .5), "cloth", (.13, .23, .2), bev=.0)] + [bx((x, .4, 0), (.16, .76, 1.1), "planks", (.34, .24, .17), bev=.02) for x in (-2.5, 0, 2.5)]
    for x in np.linspace(-2.4, 2.4, 5): o += [lat([(.02, .87), (.15, .87), (.17, .89), (.15, .895), (.001, .885)], "gold", (.55, .55, .56), 12, (x, 0, s * .48)) for s in (1, -1)] + [lat([(.045, .87), (.02, .9), (.02, .98), (.055, 1.03), (.06, 1.12), (.05, 1.12), (.001, 1.02)], "gold", (.6, .5, .28), 9, (x + .24, 0, s * .5)) for s in (1, -1)]
    return o + [p for x in (-1.2, 1.2) for p in (lat([(.12, .87), (.03, .92), (.03, 1.15), (.06, 1.18)], "iron", (.16, .16, .17), 8, (x, 0, 0)), lat([(.035, 1.18), (.03, 1.42), (.001, 1.43)], "smooth", (.88, .84, .7), 6, (x, 0, 0)), org(ell((x, 1.5, 0), (.028, .075, .028)), (x - .06, 1.38, -.06), (x + .06, 1.62, .06), .018, 50, "ember", (1, .7, .3)))]
@prop(h=1)
def hall_chair(): return [bx((0, .46, 0), (.56, .07, .54), "planks", (.36, .26, .18), bev=.015), bx((0, .95, -.26), (.54, .95, .06), "planks", (.36, .26, .18), (-5, 0, 0), bev=.015), org(ell((0, 1.5, -.31), (.1, .11, .08)), (-.16, 1.36, -.42), (.16, 1.66, -.2), .035, 90, "bone", (.8, .76, .64))] + [bx((sx * .23, .23, sz * .22), (.06, .46, .06), "planks", (.32, .23, .16), bev=.01) for sx in (1, -1) for sz in (1, -1)]
@prop((0, 0, .7, .7, 0), h=1)
def hall_plinth(): return [bx((0, .1, 0), (1.5, .2, 1.5), "stone", (.5, .5, .52), bev=.04), bx((0, .42, 0), (1.2, .5, 1.2), "stone", (.6, .6, .62), bev=.03), bx((0, .7, 0), (1.36, .1, 1.36), "stone", (.66, .66, .68), bev=.03), bx((0, .42, .615), (.7, .22, .02), "gold", (.7, .55, .26), bev=.006)]
@prop(h=1)
def hall_shield():
    """on a hook. Looks along +z, and is a metre high"""
    n = 13; P_ = [(-.36, .42), (0, .47), (.36, .42), (.36, .05), (.3, -.2), (.16, -.4), (0, -.52), (-.16, -.4), (-.3, -.2), (-.36, .05)]; V = [(x * k, y * k, .0 + (1 - k) * .16 + .03) for k in (1.0, .72, .0) for x, y in P_]; m = len(P_); T = []
    for a in range(2):
        for i in range(m): j = (i + 1) % m; T += [[a * m + i, a * m + j, (a + 1) * m + j], [a * m + i, (a + 1) * m + j, (a + 1) * m + i]]
    p = fixn(sh(np.array(V), np.array(T), "iron", (.62, .62, .64), False), [0, 0, -1]); return [p] + [bx((x, y, .045), (.03, .03, .05), "gold", (.7, .55, .26), bev=.005) for x, y in P_] + [lat([(.001, -.02), (.09, -.01), (.07, .05), (.001, .08)], "gold", (.7, .55, .26), 10, (0, 0, 0))][:0] + [bx((0, .02, .2), (.2, .2, .04), "gold", (.72, .57, .27), (0, 0, 45), bev=.01)]
@prop((0, 0, 2.2, 1.2, 0), h=1)
def hall_lake():
    """a table with a lake on it: the shore, the drowned village up to its eaves, and the spire that still shows"""
    r = RN(212); n, m = 61, 37; X, Z = np.meshgrid(np.linspace(-2.2, 2.2, n), np.linspace(-1.2, 1.2, m)); q = np.hypot(X / 1.92, Z / .98); wav = .10 * np.sin(np.arctan2(Z, X) * 3 + .6) + .06 * np.sin(np.arctan2(Z, X) * 7 + 2); land = np.clip((q + wav - .82) / .42, -1.2, 1); H = .955 + .30 * np.clip(land, 0, 1) ** 1.5 * (.55 + .45 * np.sin(X * 2.3 + 1) * np.cos(Z * 3.1)) - .06 * np.clip(-land, 0, 1) + .016 * np.sin(X * 17) * np.sin(Z * 15); isl = np.exp(-(((X - .55) / .20) ** 2 + ((Z + .18) / .15) ** 2)); H = np.maximum(H, .93 + .10 * isl); high = lambda x, z: float(H[int(np.clip((z + 1.2) / 2.4 * (m - 1) + .5, 0, m - 1)), int(np.clip((x + 2.2) / 4.4 * (n - 1) + .5, 0, n - 1))])
    v = np.stack([X, H, Z], -1).reshape(-1, 3); t = quads(grid(m, n, False)); t = t if normals(v, t)[:, 1].mean() > 0 else t[:, ::-1]; y = v[:, 1]; g = np.sin(v[:, 0] * 23) * np.sin(v[:, 2] * 19) * .5 + .5; c = np.where((y < .985)[:, None], (.42, .36, .25), np.array((.17, .26, .11))[None] * (.75 + .5 * g)[:, None]); c = np.where((y > 1.15)[:, None], np.array((.40, .40, .38))[None] * (.8 + .3 * g)[:, None], c); o = [sh(v, t, "smooth", c, False)]
    w = lat([(.001, .958), (1.0, .958)], "gold", (.10, .27, .31), 40); w.v = w.v * [1.98, 1, 1.02]; w.t = w.t if normals(w.v, w.t)[:, 1].mean() > 0 else w.t[:, ::-1]; w.uvb = w.v; rim = np.concatenate([np.arange(n), np.arange(1, m) * n + n - 1, (m - 1) * n + np.arange(n - 2, -1, -1), np.arange(m - 2, -1, -1) * n]); k_ = len(rim); sk = np.concatenate([v[rim], v[rim] * [1, 0, 1] + [0, .90, 0]]); o.append(two(sh(sk, quads(np.array([(i, i + 1, i + 1 + k_, i + k_) for i in range(k_ - 1)])), "smooth", (.26, .19, .12), False))); o += [w, bx((0, .87, 0), (4.6, .10, 2.6), "planks", (.36, .26, .18), bev=.02)] + [bx((sx * 2.25, .96, 0), (.07, .16, 2.6), "planks", (.30, .21, .15), bev=.01) for sx in (1, -1)] + [bx((0, .96, sz * 1.25), (4.5, .16, .07), "planks", (.30, .21, .15), bev=.01) for sz in (1, -1)]
    k = 0
    while k < 74:
        x, z = r.uniform(-2.1, 2.1), r.uniform(-1.12, 1.12); h = high(x, z)
        if h < 1.0 or h > 1.17: continue
        k += 1; e = r.uniform(.055, .10); o.append(lat([(.001, -.01), (e * .34, .012), (e * .20, e * .42), (e * .25, e * .44), (.001, e)], "smooth", np.array((.10, .19, .09)) * r.uniform(.75, 1.3), 6, (x, h, z)))
    def cot(x, y, z, a, k=1.0, wall=(.66, .60, .48)):  # a cottage, no longer than a thumb
        M = rotm((0, a, 0)); roof = sh(np.array([(-.05, .045, .036), (.05, .045, .036), (.05, .085, 0), (-.05, .085, 0), (-.05, .045, -.036), (.05, .045, -.036)]) * k, np.array([(0, 1, 2), (0, 2, 3), (5, 4, 3), (5, 3, 2)]), "smooth", (.34, .17, .11)); body = bx((0, .02 * k, 0), (.086 * k, .06 * k, .058 * k), "smooth", wall, bev=0); two(roof)
        for q_ in (roof, body): q_.v = q_.v @ M.T + [x, y, z]; q_.uvb = q_.v
        return [roof, body]
    for x, z, a in ((-1.95, .35, 20), (-1.86, .52, 70), (-1.98, .62, -10), (1.95, -.55, 40), (1.90, -.72, -20), (.62, -.20, 15)): o += cot(x, high(x, z) - .004, z, a)
    for x, z, a, d in ((-.35, .12, 10, .052), (-.18, .24, 80, .058), (-.52, .30, 30, .066), (.02, .06, -15, .060), (-.62, .02, 60, .070), (-.10, -.16, 5, .062)): o += cot(x, .958 - d, z, a, 1.15, (.40, .44, .40))
    s_ = (-.30, -.06); o += [bx((s_[0], .985, s_[1]), (.055, .10, .055), "smooth", (.52, .54, .50), bev=0), lat([(.042, 1.03), (.001, 1.17)], "smooth", (.22, .27, .28), 5, (s_[0], 0, s_[1])), bx((s_[0], 1.185, s_[1]), (.005, .035, .005), "gold", GOLD, bev=0), bx((s_[0], 1.188, s_[1]), (.018, .005, .005), "gold", GOLD, bev=0)]
    b = np.array((.95, .966, .42)); o += [org(sub(ell(tuple(b), (.075, .020, .026)), ell(tuple(b + [0, .012, 0]), (.062, .018, .018))), b - .1, b + .1, .008, 120, "smooth", (.34, .22, .13)), lat([(.004, .0), (.004, .032), (.001, .04)], "smooth", (.12, .10, .10), 5, tuple(b))]
    return o + [bx((sx * 2.0, .41, sz * 1.05), (.16, .84, .16), "planks", (.3, .21, .15), bev=.02) for sx in (1, -1) for sz in (1, -1)]
@prop(h=1)
def hall_case():
    """a long board, for hanging things on. Looks along +z"""
    return [bx((0, 0, 0), (4.6, 1.9, .08), "planks", (.34, .25, .18), bev=.02)] + [bx((0, s * .97, .03), (4.8, .1, .14), "planks", (.44, .32, .2), bev=.02) for s in (1, -1)] + [bx((s * 2.35, 0, .03), (.1, 1.9, .14), "planks", (.44, .32, .2), bev=.02) for s in (1, -1)] + [bx((0, -.8, .06), (1.1, .16, .02), "gold", (.7, .55, .26), bev=.005)]
@prop(h=1)
def hall_frame():
    """gold, once. A metre and a half high, looks along +z, with nothing in it"""
    return [bx((0, s * .78, .02), (1.42, .13, .12), "gold", (.72, .56, .27), bev=.03) for s in (1, -1)] + [bx((s * .62, 0, .02), (.13, 1.6, .12), "gold", (.72, .56, .27), bev=.03) for s in (1, -1)] + [bx((sx * .63, sy * .78, .05), (.22, .22, .12), "gold", (.8, .63, .3), (0, 0, 45), bev=.03) for sx in (1, -1) for sy in (1, -1)] + [bx((0, 0, -.02), (1.2, 1.5, .03), "dark", (.1, .09, .08), bev=.0)]
# ---------------------------------------------------------------- Tallowcross, the shut town
SOOT, OLDP, RAG, REDP = (.36, .31, .27), (.8, .74, .62), (.74, .7, .6), (.62, .07, .05)
def lean_(ps, a=.03, b=.0):
    """nothing in this town has ever stood up straight"""
    for q in ps:
        for v in ("v", "uvb"):
            if hasattr(q, v) and not (v == "uvb" and q.uvb is q.v): w = np.array(getattr(q, v), float); w[:, 0] += a * w[:, 1] + b * np.sin(w[:, 1] * .5); setattr(q, v, w)
    return ps
def cross__(x, y, z, s=1.0, yaw=0): return rot_all([bx((0, 0, 0), (.09 * s, .78 * s, .02), "cloth", REDP, (0, 0, 4), bev=.0, jit=.012, seed=3), bx((0, .16 * s, .004), (.52 * s, .09 * s, .02), "cloth", REDP, (0, 0, -5), bev=.0, jit=.012, seed=4), bx((-.03 * s, -.47 * s, .0), (.022 * s, .26 * s, .012), "cloth", REDP, bev=.0)], yaw, (x, y, z))
def under_(r, hang=False):
    """whoever is under the sheet, on their back: head at +z, feet at -z. The cloth goes straight across every hollow"""
    t = r.uniform(-.018, .018); w = r.uniform(.92, 1.08); m = mirror
    if hang: arms = [m(cap((.185 * w, .15, .40), (.205 * w, .15, .10), .050, .045)), m(cap((.205 * w, .15, .10), (.17 * w, .17, -.14), .044, .040))]
    else: arms = [m(cap((.180 * w, .15, .41), (.205 * w, .13, .13), .052, .046)), cap((.205 * w, .13, .13), (-.05, .245, .23), .043, .038), cap((-.205 * w, .13, .13), (.05, .262, .20), .043, .038)]
    legs = [m(cap((.080, .125, -.06), (.066, .128, -.44), .082, .058)), m(ell((.066, .150, -.42), (.056, .054, .07))), m(cap((.066, .118, -.44), (.052, .085, -.82), .056, .040))] + ([m(cap((.052, .085, -.82), (.05, .125, -.98), .040, .028))] if hang else [m(cap((.055, .075, -.83), (.062, .225, -.885), .045, .034))])
    return uni(ell((t, .125, .70), (.082, .105, .118)), ell((t, .185, .685), (.030, .062, .040)), cap((t * .5, .115, .58), (0, .125, .48), .058, .066), m(cap((0, .135, .425), (.165 * w, .14, .405), .075, .062)), ell((0, .125, .27), (.168 * w, .110, .23)), ell((0, .125, .02), (.160 * w, .108, .15)), *arms, *legs, k=.055)
def shroud_(c, L=1.7, yaw=0.0, seed=0, lift=0.0, col=RAG, hang=False, n=50, m=30):
    """somebody, done up in a sheet and tied: at the neck, round the arms, at the knees and the feet. The sheet is wound on, one turn over the last, and it gathers where it is tied"""
    r = RN(seed); f = under_(r, hang); k = L / 1.7; ties = [(.555, .012), (.20, .006), (-.18, .008), (-.55, .012), (-.93 if hang else -.80, .016)]; z0, z1 = (-1.10, .905) if hang else (-1.00, .905); fine = np.sort(np.concatenate([np.linspace(z0, z1, n - 2 * len(ties)), *[(t - .022, t + .022) for t, _ in ties]])); a = np.arange(m) / m * 2 * np.pi; Z, A = np.meshgrid(fine, a, indexing="ij"); ph = r.uniform(0, 6.28, 8)
    yc = np.interp(fine, [-.98, -.80, -.4, 0, .4, .7, .9], [.11, .10, .12, .125, .13, .125, .12]); O = np.stack([0 * Z, yc[:, None] + 0 * Z, Z], -1); D = np.stack([np.sin(A), np.cos(A), 0 * Z], -1); lo, hi = np.full(Z.shape, .0), np.full(Z.shape, .42); G = np.linspace(.42, 0, 43); V_ = np.stack([f(O + D * g) for g in G]); hit = V_ < .004; first = np.where(hit.any(0), hit.argmax(0), 42); R_ = np.where(hit.any(0), G[first], .02)
    R0 = R_.copy(); R_ = np.maximum(R_, (np.roll(R_, 1, 1) + np.roll(R_, -1, 1)) * .5 * .985); R_ = np.maximum(R_, .5 * (np.roll(R_, 2, 1) + np.roll(R_, -2, 1)) * .96)
    for z, R1, R2 in ((z1, .050, .078), (z0, .040, .085)):  # what is left over at either end: drawn together, and then it opens
        e = np.abs(fine - z); q = np.clip(1 - e / .115, 0, 1)[:, None]; end = R1 + (R2 - R1) * np.clip(1 - e / .05, 0, 1)[:, None] ** .7; end = end * (1 + .30 * np.sin(A * 5 + ph[0]) + .16 * np.sin(A * 9 + ph[1])); R_ = R_ * (1 - q) + end * q if z == z1 else np.where((np.abs(fine - z) < .115)[:, None], R_ * (1 - q) + end * q, R_)
    turn = (fine[:, None] / .27 + A / (2 * np.pi) + ph[2]) % 1.0; R_ = R_ + .010 * turn ** 2 * (R_ > .06) + .0032 * np.sin(Z * 34 + A * 3 + ph[3]) + .0028 * np.sin(A * 7 + Z * 9 + ph[4])
    for z, d in ties: e = np.abs(fine - z)[:, None]; R_ = R_ - d * np.exp(-(e / .020) ** 2) - .35 * d * np.exp(-(e / .07) ** 2) + d * 1.05 * np.sin(A * 11 + ph[5] + z * 40) * np.exp(-e / .075) * (1 - np.exp(-(e / .022) ** 2))
    V = O + D * np.maximum(R_, .012)[..., None]; V[..., 1] = V[..., 1] if hang else np.maximum(V[..., 1], .004 + .006 * (np.sin(Z * 21 + A) * .5 + .5)); T = quads(grid(n, m)); v = V.reshape(-1, 3); ends = [np.array([[b + i, b + (i + 1) % m, len(v) + q] for i in range(m)]) for q, b in ((0, 0), (1, (n - 1) * m))]; v = np.concatenate([v, [V[0].mean(0) + [0, 0, .05], V[-1].mean(0) - [0, 0, .05]]])
    crease = np.concatenate([(np.clip(1 - turn / .10, 0, 1) * .30).ravel(), [.5, .5]]); mott = np.sin(v[:, 0] * 13 + ph[6]) * np.sin(v[:, 2] * 7 + ph[7]) * .5 + .5; hol = np.concatenate([np.clip((R0 * 1.02 + .004 - np.maximum(R_, .012)) / .02, 0, 1).ravel(), [0, 0]]); tie = np.max([np.exp(-(np.abs(v[:, 2] - z) / .03) ** 2) for z, _ in ties], 0); C = np.array(col) * r.uniform(.72, .90); low = np.clip((.10 - v[:, 1]) / .10, 0, 1) * (.55 + .45 * mott) if not hang else np.clip((-.55 - v[:, 2]) / .5, 0, 1) * mott; K1 = (1 - crease) * (1 - .30 * tie) * (.86 + .16 * mott)
    cc = C[None] * K1[:, None]; stain = (np.exp(-(((v[:, 0]) / .07) ** 2 + ((v[:, 2] - .665) / .075) ** 2)) * (v[:, 1] > .13) * .55 + np.exp(-(((v[:, 0] - .04) / .10) ** 2 + ((v[:, 2] - .22) / .13) ** 2)) * (v[:, 1] > .15) * r.choice((0, .35, .6)))[:, None]; cc = cc * (1 - stain) + np.array((.34, .22, .13)) * stain; cc = cc * (1 - low[:, None] * .75) + np.array((.23, .18, .13)) * low[:, None] * .75
    p = sh(v, np.concatenate([T, *ends]), "cloth", np.clip(cc, 0, 1), False); p = p if np.einsum("ij,ij->i", normals(p.v, p.t)[:n * m], (V - O).reshape(-1, 3)).sum() > 0 else sh(p.v, p.t[:, ::-1], "cloth", p.c, False); o = [p]
    for z, d in ties:  # cord, twice round, and a knot
        i = int(np.argmin(np.abs(fine - z))); g = O[i] + D[i] * (np.maximum(R_[i], .012) + .003)[:, None]; g = g if hang else np.maximum(g, [-9, .006, -9]); u = g[np.arange(0, m, 2)]; q = len(u); W_ = []
        for w_, dz in ((0, -.006), (1, .007)):
            for b in range(4): h = b * np.pi / 2 + .78; W_.append(u + D[i][np.arange(0, m, 2)] * (np.cos(h) * .0065) + [0, 0, np.sin(h) * .0065 + dz])
        W_ = np.array(W_); Vt = W_.reshape(-1, 3); Tt = []
        for w_ in (0, 4):
            for b in range(4):
                for e in range(q): e2 = (e + 1) % q; b2 = (b + 1) % 4; Tt += [(w_ * q + b * q + e, w_ * q + b * q + e2, w_ * q + b2 * q + e2), (w_ * q + b * q + e, w_ * q + b2 * q + e2, w_ * q + b2 * q + e)]
        t_ = sh(Vt, np.array(Tt), "cloth", (.33, .25, .16), False); t_ = t_ if np.einsum("ij,ij->i", normals(t_.v, t_.t), t_.v - np.tile(np.concatenate([u, u, u, u]), (2, 1))).sum() > 0 else sh(t_.v, t_.t[:, ::-1], "cloth", (.33, .25, .16), False); top = g[1] + [0, .008, 0]; o += [t_, org(ell(tuple(top), (.017, .011, .013)), top - .03, top + .03, .009, 40, "cloth", (.30, .23, .15))]
    for q in o: q.v = q.v * k; q.uvb = q.v
    return o if hang else rot_all(o, yaw, (c[0], c[1] + lift, c[2]))
def shut_(w, h, seed):
    """boards over a window"""
    r = RN(seed); return [bx((r.normal() * .04, (i - 1) * h * .3, .0), (w * 1.25, h * .2, .05), "planks", np.array(WOOD) * r.uniform(.6, .9), (0, 0, r.normal() * 7), bev=.01, jit=.01, seed=i) for i in range(3)]
def tenement(w, d, floors, seed, a=.02):
    """tall, narrow, leaning on its neighbour. Each floor sticks out over the one below. Front along +z"""
    r = RN(seed); o = [bx((0, .2, 0), (w, .9, d), "stone", np.array(STONE) * .75, bev=.06, jit=.02, seed=seed)]; y = .55; hh = 2.75; dx = r.choice([-1, 1]) * w * .24; T_ = np.array(DWOOD) * .72; wc = np.array(OLDP) * r.uniform(.72, .96)
    for f in range(floors):
        j = .42 * f; W, D, z = w + .12 * f, d + j, j / 2; F = z + D / 2; o.append(bx((0, y + hh / 2, z), (W, hh, D), "plaster", wc, bev=.03, jit=.015, seed=seed + f))
        o += [bx((0, y + .06, F + .03), (W + .18, .24, .2), "planks", T_, bev=.02), bx((0, y + hh - .1, F + .02), (W + .06, .18, .12), "planks", T_, bev=.02)] + [bx((x * (W / 2 - .08), y + hh / 2, F + .02), (.19, hh, .12), "planks", T_, bev=.02, jit=.01, seed=i) for i, x in enumerate((-1, 1))] + [bx((sx * (W / 2 + .02), y + .06, z), (.12, .22, D + .1), "planks", T_, bev=.02) for sx in (1, -1)]
        if f: o += [bx((x * W * .36, y - .22, F - .26), (.13, .5, .13), "planks", T_, (38, 0, 0), bev=.02) for x in (-1, 0, 1)]
        n = 2 if f else 1; X = (-.25, .25) if f else (-np.sign(dx) * .24,)
        for i, q in enumerate(X):
            x = q * W * (1.0 if f else 1.0); ww, wh = .95, 1.15 if f else 1.0; yy = y + hh * .52
            if r.random() < .52: o += rot_all([bx((0, 0, 0), (ww, wh, .06), "dark", (.02, .02, .025), bev=.0)] + shut_(ww, wh, seed * 9 + f * 3 + i), 0, (x, yy, F + .04))
            else: o += window((x, yy, F + .03), ww, wh, 0, T_, "lit", True, (.4, .3, .22) if r.random() < .6 else None)
            if f: o += [bx((x + s_ * W * .17, yy - .1, F + .02), (.1, hh * .8, .1), "planks", T_, (0, 0, s_ * 17), bev=.01) for s_ in (1, -1)]
        if not f: o += door((dx, y - .1, F + .04), 1.02, 2.0, 0, (.36, .27, .2)) + cross__(dx + .02, y + 1.12, F + .19, 1.25)
        for sx in (1, -1): o += rot_all(window((0, 0, 0), .7, .9, 0, T_, "dark", True), 90 * sx, (sx * (W / 2 + .03), y + hh * .52, z - D * .1)) if f else []
        y += hh
    F_ = .42 * (floors - 1); o += gable(w + .12 * floors, d + F_ + .3, y, w * .72, "shingle", np.array(ROOF) * .62, .42, .2, .16, seed); [setattr(q, "v", q.v + [0, 0, F_ / 2]) for q in o[-3:]]; o += [gwall(w + .1 * floors, y, w * .66, d / 2 + F_ + .02, "plaster", wc, .16), gwall(w, y, w * .66, -d / 2, "plaster", wc, .16)]
    cx = -np.sign(dx) * w * .3; o += [bx((cx, y + w * .42, -d * .2), (.75, w * 1.1 + 1.0, .75), "stone", np.array(STONE) * .55, bev=.04, jit=.03, seed=seed)] + [lat([(.17, y + w * .97 + .45), (.14, y + w * .97 + .95), (.17, y + w * .97 + 1.0)], "stone", (.5, .32, .26), 8, (cx + k * .18, 0, -d * .2)) for k in (1, -1)]
    o += [bx((dx - .75, 2.9, d / 2 + .34), (.05, .05, .6), "iron", IRONC, bev=.004), org(noise(ell((dx - .75, 2.45, d / 2 + .58), (.12, .3, .12)), .03, 15, seed), (dx - 1.0, 2.0, d / 2 + .3), (dx - .5, 2.88, d / 2 + .86), .05, 90, "cloth", ((.45, .4, .5), (.42, .46, .28), (.6, .52, .3))[seed % 3])]
    return lean_(o, a, .05)
@prop((0, 0, 3.1, 3.7, 0), h=11)
def tc_house_a(): return tenement(6.0, 6.8, 3, 301, .022)
@prop((0, 0, 2.7, 3.7, 0), h=13)
def tc_house_b(): return tenement(5.2, 6.8, 4, 302, -.02)
@prop((0, 0, 3.4, 3.7, 0), h=9)
def tc_house_c(): return tenement(6.6, 6.8, 2, 303, -.016)
@prop((0, 0, 2.9, 3.7, 0), h=11)
def tc_house_d(): return tenement(5.6, 6.8, 3, 307, .014)
@prop(h=1)
def tc_ground():
    """six paces of street. It has not been swept since the spring"""
    r = RN(310); n = 13; g = np.linspace(-3, 3, n); H = lambda x, z: 0 if max(abs(x), abs(z)) > 2.95 else r.uniform(-.018, .03) + .03 * np.cos(x * np.pi / 3); V = np.array([[x, -.03 + H(x, z), z] for z in g for x in g]); T_ = [q for j in range(n - 1) for i in range(n - 1) for q in ([j * n + i, (j + 1) * n + i, j * n + i + 1], [j * n + i + 1, (j + 1) * n + i, (j + 1) * n + i + 1])]
    o = [sh(V, np.array(T_), "stone", (.5, .46, .42), True)]
    for i in range(11): x, z = r.uniform(-2.8, 2.8, 2); w = r.uniform(.14, .3); o.append(bx((x, -.03, z), (w * 1.5, .12, w), "stone", np.array((.56, .52, .48)) * r.uniform(.7, 1.1), (0, r.uniform(0, 180), 0), bev=.04))
    for i in range(5): x, z = r.uniform(-2.3, 2.3, 2); o.append(org(noise(ell((x, -.035, z), (r.uniform(.4, .8), .062, r.uniform(.3, .6))), .02, 4, i), (x - 1.0, -.08, z - .9), (x + 1.0, .06, z + .9), .13, 60, "dirt", (.4, .34, .27)))
    return o
@prop(h=1)
def tc_mud():
    r = RN(311); n = 15; g = np.linspace(-3, 3, n); V = np.array([[x, -.04 + (0 if max(abs(x), abs(z)) > 2.95 else .05 * np.sin(x * 2.1 + np.sin(z * 1.4)) * np.cos(z * 1.7) + r.uniform(-.015, .015)), z] for z in g for x in g]); T_ = [q for j in range(n - 1) for i in range(n - 1) for q in ([j * n + i, (j + 1) * n + i, j * n + i + 1], [j * n + i + 1, (j + 1) * n + i, (j + 1) * n + i + 1])]
    return [sh(V, np.array(T_), "dirt", (.5, .43, .34), False)] + [bx((r.uniform(-2.8, 2.8), -.03, r.uniform(-2.8, 2.8)), (.16, .1, .13), "rock", (.6, .57, .52), (0, i * 33, 0), bev=.03) for i in range(8)]
@prop((0, 0, 3.1, .7, 0), h=8)
def tc_wall():
    r = RN(312); o = [bx((-2.55 + i * 1.02 + (.5 if j % 2 else 0) * 0, .35 + j * .74, r.normal() * .02), (1.0, .72, 1.1), "stone", np.array(STONE) * r.uniform(.42, .62), (0, r.normal() * .8, 0), bev=.04, jit=.02, seed=i * 9 + j) for j in range(9) for i in range(6)]
    return o + [bx((0, 6.95, 0), (6.2, .25, 1.5), "stone", np.array(STONE) * .5, bev=.05)] + [tusk([(x, 7.0, .2), (x + r.normal() * .03, 7.6, .35), (x, 8.1, .75)], .045, (.2, .2, .22), 50) for x in np.linspace(-2.6, 2.6, 7)] + [bx((x, 5.2, .62), (.5, .9, .1), "dark", (.02, .02, .03), bev=.02) for x in (-1.5, 1.5)]
@prop((-3.9, 0, 1.5, 1.6, 0), (3.9, 0, 1.5, 1.6, 0), h=12)
def tc_gate():
    """shut, from the inside"""
    o = []
    for s in (1, -1): o += [bx((s * 3.9, 4.6, 0), (2.8, 10.4, 3.0), "stone", np.array(STONE) * .52, bev=.12, jit=.03, seed=s + 5), bx((s * 3.9, 9.9, 0), (3.2, .4, 3.4), "stone", np.array(STONE) * .6, bev=.06)] + [bx((s * 3.9 + x, 10.6, 1.4), (.6, 1.0, .5), "stone", np.array(STONE) * .52, bev=.05) for x in (-1.1, 0, 1.1)] + [bx((s * 3.9, 6.0, 1.52), (.45, 1.5, .1), "dark", (.02, .02, .03))]
    o += [bx((0, 7.6, 0), (5.4, 1.7, 2.4), "stone", np.array(STONE) * .5, bev=.08, jit=.02), bx((0, 8.6, 0), (5.6, .3, 2.8), "stone", np.array(STONE) * .6, bev=.05), bx((0, 7.6, 1.26), (3.6, .95, .1), "planks", (.5, .4, .3), bev=.02)] + cross__(-1.35, 7.62, 1.36, .8) + cross__(1.35, 7.62, 1.36, .8)
    return o
@prop(h=7)
def tc_doors():
    o = [bx((-2.28 + i * .507, 3.3, 0), (.49, 6.7, .16), "planks", np.array(WOOD) * (.5 + .07 * (i % 3)), bev=.015, jit=.01, seed=i) for i in range(10)] + [bx((0, y, s * .12), (5.0, .32, .1), "iron", IRONC, bev=.02) for y in (1.2, 3.4, 5.6) for s in (1, -1)]
    u = np.linspace(-1, 1, 60); hang = np.stack([u * 1.95, 2.86 + .56 * u * u, .30 - .06 * u * u], 1)
    o += chain_(hang, .115, "iron", IRONC) + [bx((s * 1.98, 3.42, .22), (.13, .13, .16), "iron", IRONC, (0, 0, 45), bev=.02) for s in (1, -1)]
    return o + [bx((0, 2.68, .33), (.26, .24, .1), "iron", np.array(IRONC) * 1.25, bev=.03), bx((0, 2.70, .381), (.036, .036, .006), "dark", (.02, .02, .02), (0, 0, 45), bev=0), bx((0, 2.665, .381), (.014, .06, .006), "dark", (.02, .02, .02), bev=0)] + [bx((0, 2.3, .3), (5.3, .36, .3), "planks", DWOOD, (0, 0, 2), bev=.03)] + cross__(-1.25, 4.1, .14, 2.6) + cross__(1.25, 4.1, .14, 2.6)
@prop(circles=((0, 0, 1.25),), h=2)
def tc_cart():
    """the one that comes round. Front along +z"""
    o = [bx((x, .92, -.1), (.27, .08, 3.0), "planks", np.array(WOOD) * .62, jit=.01, seed=int(x * 9) + 20) for x in np.linspace(-.7, .7, 6)]
    for s in (1, -1):
        o += [bx((s * (.86 + .1 * i), 1.14 + i * .3, -.1), (.06, .25, 3.0), "planks", np.array(WOOD) * (.5 + .1 * i), (0, 0, s * -14), jit=.012, seed=i) for i in range(3)] + [bx((s * .97, 1.4, z), (.1, 1.15, .1), "planks", DWOOD, (0, 0, s * -14)) for z in (-1.5, -.1, 1.3)] + [bx((s * .52, .86, 2.4), (.1, .1, 2.6), "planks", DWOOD, (6, 0, 0))]
        v, t = lathe([(.7, -.055), (.8, -.055), (.8, .055), (.7, .055), (.7, -.055)], 22); q = sh(v[:, [1, 0, 2]] + [s * 1.16, .8, -.2], t, "planks", np.array(DWOOD) * .8); o.append(fixn(q, [s * 1.16, .8, -.2])); o += [bx((s * 1.16, .8, -.2), (.06, 1.44, .08), "planks", WOOD, (36 * k, 0, 0)) for k in range(5)] + [org(sph((s * 1.16, .8, -.2), .13), (s * 1.16 - .2, .6, -.4), (s * 1.16 + .2, 1.0, 0), .07, 50, "iron", IRONC)]
    o += [bx((0, 1.25, -1.6), (1.7, .6, .07), "planks", np.array(WOOD) * .55, jit=.01), bx((-.8, 2.0, 1.35), (.09, 2.3, .09), "planks", DWOOD), bx((-.62, 3.1, 1.35), (.5, .07, .07), "planks", DWOOD), bx((-.42, 2.82, 1.35), (.22, .3, .22), "lit", (1, .72, .34), bev=.02), bx((-.42, 3.0, 1.35), (.28, .06, .28), "iron", IRONC)] + [lat([(.001, 2.62), (.05, 2.6), (.07, 2.5), (.13, 2.4), (.12, 2.39), (.001, 2.44)], "gold", (.62, .46, .22), 12, (-.98, 0, 1.35))]
    for i, (x, y, z, w) in enumerate(((-.35, .98, .2, 4), (.36, .98, -.1, 176), (-.02, 1.24, .1, 9), (.3, 1.3, .3, -14))): o += shroud_((x, y, z), 1.62, w, 40 + i, n=42, m=24)
    return o + cross__(0, 1.28, -1.66, .6, 180)
@prop(h=1)
def tc_shroud(): return shroud_((0, 0, 0), 1.7, 0, 51)
@prop(circles=((0, 0, .9),), h=1)
def tc_stack():
    o = []
    for i, (x, y, w) in enumerate(((-.6, 0, 2), (-.2, 0, 178), (.22, 0, -3), (.62, 0, 181), (-.4, .27, 184), (.02, .28, 4), (.42, .27, 176), (-.18, .54, -2), (.24, .55, 183))): o += shroud_((x, y, 0), 1.66, w, 60 + i, n=38, m=22)
    return o
@prop(h=1)
def tc_pit():
    """nine paces by six. They have stopped putting up names"""
    r = RN(320); o = [bx((0, -.02, 0), (8.2, .1, 5.2), "dirt", (.16, .13, .11), bev=.0)]; f = lambda p: np.abs(np.maximum(np.abs(p[..., 0]) / 4.55, np.abs(p[..., 2]) / 3.05) - 1.0) * 3.2
    o.append(org(noise(lambda p: (np.hypot(f(p) * .8, np.maximum(p[..., 1] + .1, 0)) - .62) * .7, .13, 1.6, 2), (-5.9, -.25, -4.3), (5.9, .95, 4.3), .2, 2600, "dirt", (.46, .38, .29)))
    for i in range(15): x, z = -3.0 + (i % 5) * 1.45 + r.normal() * .12, -1.2 + (i // 5) * .95; o += shroud_((x, .05 + .16 * (i % 3 == 1), z), 1.55, 90 + r.normal() * 14, 80 + i, n=36, m=20)
    for i in range(16): x, z = r.uniform(-3.6, 3.6), r.uniform(-2, 2); o.append(org(noise(ell((x, .1, z), (.3, .06, .24)), .03, 9, i), (x - .45, .0, z - .4), (x + .45, .26, z + .4), .08, 30, "smooth", (.86, .85, .8)))
    return o
@prop(circles=((0, 0, .45),), h=3)
def tc_censer():
    """three legs, a dish, and something that is meant to help"""
    o = [bx((np.sin(a) * .42, .85, np.cos(a) * .42), (.06, 1.85, .06), "iron", IRONC, (np.cos(a) * -14, 0, np.sin(a) * 14), bev=.01) for a in np.arange(3) * 2.094]; o += [lat([(.06, 1.42), (.3, 1.5), (.44, 1.72), (.46, 1.9), (.41, 1.9), (.3, 1.72), (.001, 1.66)], "gold", (.6, .44, .22), 16)]
    return o + [org(noise(ell((0, 1.8, 0), (.34, .13, .34)), .04, 9), (-.45, 1.6, -.45), (.45, 2.02, .45), .08, 130, "ember", (1, .5, .16))] + blaze((0, 1.86, 0), .2, .5, 2) + [bx((0, .5, 0), (.5, .04, .5), "iron", IRONC)]
@prop(circles=((0, 0, 2.2), (3.1, 0, 1.0)), h=6)
def tc_still():
    """five hundred gallons, and it has never once been let go out"""
    C = (.72, .42, .24); o = [lat([(2.1, -.1), (2.1, .3), (1.75, .5), (1.7, 1.5)], "stone", np.array(STONE) * .55, 18, flat=True), lat([(1.6, 1.4), (1.95, 1.9), (2.0, 2.6), (1.75, 3.3), (1.2, 3.8), (.6, 4.1), (.42, 4.5), (.46, 5.0), (.7, 5.3), (.72, 5.7), (.45, 6.0), (.001, 6.1)], "gold", C, 26)] + [lat([(1.98, y), (2.07, y + .02), (2.07, y + .1), (1.98, y + .12)], "iron", IRONC, 24) for y in (2.0, 2.5)]
    o += [bx((0, .75, 1.62), (1.2, .9, .3), "ember", (1, .42, .12), bev=.04), bx((0, 1.28, 1.72), (1.5, .14, .24), "iron", IRONC)] + [bx((x, .75, 1.8), (.06, .9, .06), "iron", IRONC) for x in (-.4, -.13, .13, .4)]
    o += [org(path([(.5, 5.6, 0), (1.6, 5.9, 0), (2.7, 5.2, 0), (3.1, 3.8, 0), (3.1, 2.2, 0)], [.3, .24, .18, .14, .12]), (.1, 1.9, -.4), (3.5, 6.3, .4), .1, 520, "gold", C), lat([(.95, 0), (1.0, .2), (1.0, 1.9), (.9, 2.1), (.12, 2.25)], "planks", np.array(WOOD) * .55, 16, (3.1, 0, 0), True)] + [lat([(1.01, y), (1.05, y), (1.05, y + .1), (1.01, y + .1)], "iron", IRONC, 16, (3.1, 0, 0)) for y in (.4, 1.6)]
    return o + [bx((3.1, .55, 1.15), (.12, .12, .5), "gold", GOLD), org(sph((3.1, .3, 1.42), .15), (2.9, .1, 1.2), (3.3, .5, 1.65), .05, 90, "lit", (1, .74, .34))]
@prop(circles=((0, 0, .5),), h=2)
def tc_valve(): return [bx((0, .5, 0), (.3, 1.1, .3), "gold", (.66, .4, .24), bev=.05), bx((0, .06, 0), (.7, .14, .7), "iron", IRONC, bev=.03), org(lambda p: np.hypot(np.hypot(p[..., 0], p[..., 1] - 1.25) - .4, p[..., 2] - .2) - .045, (-.5, .7, .1), (.5, 1.75, .32), .05, 260, "iron", (.42, .12, .1))] + [bx((0, 1.25, .2), (.05, .8, .05), "iron", (.42, .12, .1), (0, 0, a)) for a in (0, 60, 120)] + [bx((0, 1.25, .1), (.12, .12, .3), "gold", (.66, .4, .24))]
@prop(circles=((0, 0, .35),), h=2)
def tc_screen(): return [bx((s * 1.1, 1.0, 0), (.05, 2.1, .05), "iron", IRONC, bev=.005) for s in (1, -1)] + [bx((s * 1.1, .05, 0), (.06, .06, .6), "iron", IRONC) for s in (1, -1)] + [bx((0, 2.02, 0), (2.25, .05, .05), "iron", IRONC), sheet((-1.06, 1.98, 0), (1.06, 1.98, 0), (-1.06, .32, .05), (1.06, .32, .05), 14, 8, .07, "cloth", (.84, .81, .72))]
@prop((0, 0, 1.05, .5, 0), h=1)
def tc_table():
    r = RN(330); o = [bx((0, .82, 0), (2.1, .1, .95), "planks", (.4, .25, .18), bev=.02, jit=.01)] + [bx((sx * .9, .4, sz * .36), (.12, .82, .12), "planks", DWOOD) for sx in (1, -1) for sz in (1, -1)] + [org(noise(ell((.1, .875, 0), (.62, .014, .3)), .01, 6), (-.7, .85, -.4), (.9, .91, .4), .07, 60, "smooth", (.3, .03, .03))]
    return o + [bx((-.75 + i * .16, .89, .28 - .03 * (i % 2)), (.035, .02, .26 + .05 * (i % 3)), "iron", (.6, .6, .62), (0, r.normal() * 12, 0), bev=.004) for i in range(6)] + [lat([(.001, .87), (.09, .87), (.1, 1.02), (.04, 1.08), (.035, 1.16), (.001, 1.16)], "soul", c, 10, (x, 0, -.3)) for x, c in ((.5, (.5, .9, .3)), (.72, (.95, .6, .2)), (.9, (.4, .7, .95)))]
@prop(circles=((0, 0, .3),), h=2)
def tc_sign():
    return [bx((s * .5, .95, 0), (.1, 2.0, .1), "planks", DWOOD, (0, 0, s * -2), jit=.01) for s in (1, -1)] + [bx((0, 1.45, .06), (1.35, .85, .06), "planks", (.72, .66, .54), (0, 0, -2), bev=.02, jit=.012)] + cross__(-.38, 1.5, .1, .72) + [bx((.24, 1.68 - i * .15, .1), (.6 - .12 * (i % 2), .05, .01), "cloth", (.16, .12, .1), (0, 0, -2), bev=.0) for i in range(4)]
@prop((0, 0, 1.5, .1, 0), h=1.2)
def tc_rope():
    """a rope, and some red rag. It is astonishing what people will not cross"""
    r = RN(331); return [bx((s * 1.5, .6, 0), (.1, 1.3, .1), "planks", DWOOD, (0, 0, s * 3)) for s in (1, -1)] + [org(path([(-1.5, y, 0), (-.7, y - .13, .02), (0, y - .18, 0), (.7, y - .13, -.02), (1.5, y, 0)], [.022] * 5), (-1.6, y - .3, -.08), (1.6, y + .08, .08), .04, 90, "cloth", (.6, .5, .34)) for y in (1.1, .7)] + [bx((x, .86 + .05 * abs(x), .02), (.12, .28, .012), "cloth", REDP, (0, 0, r.normal() * 10), bev=.0, jit=.012, seed=i) for i, x in enumerate((-1.05, -.5, .1, .6, 1.15))]
@prop((0, 0, 1.0, .9, 0), h=1.4)
def tc_coffins():
    def cf(y, yaw, seed, lid=True): V = lambda h, k=1.0: np.array([[-.2 * k, h, 1.0], [.2 * k, h, 1.0], [.36 * k, h, .45], [.2 * k, h, -1.0], [-.2 * k, h, -1.0], [-.36 * k, h, .45]]); v = np.concatenate([V(0), V(.36, 1.08)]); T_ = [[0, 1, 2], [0, 2, 3], [0, 3, 4], [0, 4, 5]] + [[6, 8, 7], [6, 9, 8], [6, 10, 9], [6, 11, 10]] + [q for i in range(6) for q in ([i, i + 6, (i + 1) % 6], [(i + 1) % 6, i + 6, (i + 1) % 6 + 6])]; return rot_all([fixn(sh(v, np.array(T_), "planks", np.array(WOOD) * RN(seed).uniform(.5, .75)), np.array([0, .18, 0]))], yaw, (0, y, 0))
    o = cf(0, 4, 1) + cf(.37, -5, 2) + cf(.74, 9, 3); q = cf(0, 0, 4)
    for z in q: z.v = z.v @ rotm((-72, 0, 0)).T + [.95, 1.0, -.1]; z.uvb = z.v
    return o + q
@prop((0, 0, 2.7, 2.7, 0), h=22)
def tc_belfry():
    """it has rung eleven thousand times since the spring, once for each"""
    S_ = np.array(STONE) * .5; o = [bx((0, 6.5, 0), (5.0, 13.4, 5.0), "stone", S_, bev=.1, jit=.03, seed=6), bx((0, .5, 0), (5.7, 1.6, 5.7), "stone", S_ * .9, bev=.12)] + [bx((0, y, 0), (5.35, .35, 5.35), "stone", S_ * 1.15, bev=.06) for y in (4.6, 9.0, 13.2)] + [bx((sx * 2.0, 15.4, sz * 2.0), (1.0, 4.4, 1.0), "stone", S_, bev=.06) for sx in (1, -1) for sz in (1, -1)] + [bx((0, 17.7, 0), (5.4, .5, 5.4), "stone", S_ * 1.1, bev=.06)]
    o += [lat([(3.9, 17.9), (2.4, 19.6), (1.1, 22.6), (.12, 26.0), (.001, 26.2)], "shingle", np.array(ROOF) * .5, 4, (0, 0, 0), True)]; o[-1].v = o[-1].v @ rotm((0, 45, 0)).T; o[-1].uvb = o[-1].v
    o += [lat([(1.25, 13.9), (1.1, 14.2), (.8, 15.0), (.66, 15.9), (.001, 16.2)], "gold", (.6, .45, .24), 20), bx((0, 16.5, 0), (4.4, .4, .4), "planks", DWOOD)] + door((0, .3, 2.62), 1.5, 2.6, 0, (.3, .22, .17), True) + cross__(0, 2.0, 2.78, 1.6)
    for yaw in (0, 90, 180, 270): o += rot_all([bx((0, 7.0, 2.52), (.6, 1.9, .08), "dark", (.02, .02, .03)), bx((0, 11.2, 2.54), (1.9, 1.9, .06), "smooth", (.78, .74, .62), (0, 0, 45)), bx((.0, 11.4, 2.6), (.08, .75, .03), "iron", IRONC, (0, 0, 8)), bx((.2, 11.15, 2.6), (.55, .08, .03), "iron", IRONC, (0, 0, -20))], yaw)
    return o
@prop(h=8)
def tc_garland():
    """across the street, eight paces: onions, rue, and other things that do not work"""
    r = RN(340); Y = lambda x: 5.2 - .7 * (1 - (x / 4.4) ** 2); o = [org(path([(x, Y(x), 0) for x in np.linspace(-4.4, 4.4, 9)], [.025] * 9), (-4.6, 4.3, -.1), (4.6, 5.4, .1), .06, 160, "cloth", (.5, .42, .28))]
    for i, x in enumerate(np.linspace(-3.9, 3.9, 13)): y = Y(x); h = r.uniform(.35, .7); c = ((.42, .46, .26), (.62, .5, .3), (.5, .42, .54), (.75, .68, .55))[i % 4]; o.append(org(noise(uni(ell((x, y - h * .55, 0), (.1 + .05 * (i % 2), h * .5, .1)), cap((x, y, 0), (x, y - .2, 0), .02), k=.04), .025, 14, i), (x - .25, y - h - .15, -.22), (x + .25, y + .05, .22), .055, 90, "cloth", c))
    return o
@prop(h=8)
def tc_basket():
    """they let it down on a rope, and somebody puts bread in it"""
    return [org(path([(0, 6.2, 0), (.02, 3.5, 0), (0, 1.5, 0)], [.014] * 3), (-.1, 1.4, -.1), (.1, 6.3, .1), .04, 60, "cloth", (.6, .5, .34)), lat([(.001, .75), (.26, .75), (.34, 1.05), (.36, 1.1), (.31, 1.1), (.22, .82), (.001, .82)], "thatch", (.8, .62, .4), 14)] + [org(lambda p: np.hypot(np.hypot(p[..., 0], p[..., 1] - 1.08) - .33, p[..., 2]) - .02, (-.4, 1.08, -.06), (.4, 1.48, .06), .04, 60, "thatch", (.7, .52, .32)), org(ell((.05, .98, .03), (.2, .1, .12)), (-.2, .85, -.12), (.3, 1.1, .2), .05, 60, "smooth", (.72, .48, .26))]
@prop(circles=((0, 0, .5),), h=2)
def tc_pump(): return [bx((0, .75, 0), (.34, 1.6, .34), "planks", np.array(WOOD) * .6, bev=.03), bx((0, 1.6, 0), (.46, .14, .46), "iron", IRONC, bev=.03), bx((0, 1.1, .3), (.12, .12, .5), "iron", IRONC), bx((.32, 1.35, 0), (.5, .07, .07), "iron", IRONC, (0, 0, -32)), bx((0, .2, .7), (.8, .42, .7), "stone", np.array(STONE) * .55, bev=.05), bx((0, .36, .7), (.6, .14, .5), "dark", (.02, .02, .02))] + [org(lambda p, y=y: np.hypot(np.hypot(p[..., 0], p[..., 2]) - .27, p[..., 1] - y) - .03, (-.35, y - .06, -.35), (.35, y + .06, .35), .045, 90, "iron", IRONC) for y in (.7, .95, 1.25)] + cross__(0, 1.25, .2, .45)
@prop(circles=((0, 0, 1.1),), h=6)
def tc_saint():
    """Saint Orrin, who sat up with people. There is a dog"""
    import hound; S = 1.42; C = np.array((.5, .5, .5)); top = 1.55; o = [bx((0, .2, 0), (2.2, .5, 2.2), "stone", np.array(STONE) * .55, bev=.06), bx((0, .95, 0), (1.7, 1.2, 1.7), "stone", np.array(STONE) * .62, bev=.05), bx((0, 1.52, 0), (1.52, .14, 1.52), "stone", np.array(STONE) * .66, bev=.03)]; top = 1.585; put = np.array([.16, 0, -.1])
    ps, at, turn = sitter("nock", lambda A: A.P(A.STAND, LA=(.3, -.8, .45), LF=(-.12, .5, .85), RA=(-.42, -.9, .22), RF=(-.2, -.9, .42), head=(14, 14, 0))); lo = min(v[:, 1].min() for _, v in ps) * S
    def cut(p, v, fine=.2): q = sh(v, p.t, "slab", C, False); q = K.lighten(q, fine) if len(q.t) > 300 else q; q.uvb = q.v; o.append(q)
    for p, v in ps:
        if p.mat not in ("metal", "eye"): cut(p, v * S + put + [0, top - lo, 0])
    for p in hound.living():
        if p.mat == "fur2": cut(p, p.v * 1.32 @ rotm((0, 16, 0)).T + [-.44, top + .02, -.12], .3)
    h = (at["LeftHand"] + turn["LeftHand"].apply([.085, -.03, .02])) * S + put + [0, top - lo, 0]
    return o + [lat([(.001, -.12), (.05, -.12), (.052, .2), (.03, .23), (.001, .235)], "smooth", (.9, .86, .72), 10, h)] + blaze(tuple(h + [0, .23, 0]), .07, .24, 2)
@prop(circles=((0, 0, .25),), h=4)
def tc_lamp(): return [bx((0, .15, 0), (.36, .3, .36), "stone", np.array(STONE) * .5, bev=.04), bx((0, 1.8, 0), (.09, 3.4, .09), "iron", IRONC, bev=.01), bx((0, 3.4, 0), (.5, .05, .05), "iron", IRONC), bx((0, 3.75, 0), (.3, .46, .3), "lit", (.95, .78, .3), bev=.02, taper=1.25), bx((0, 4.04, 0), (.46, .1, .46), "iron", IRONC, bev=.02, taper=.4), bx((0, 3.5, 0), (.34, .05, .34), "iron", IRONC)]
@prop(h=14)
def tc_skyline():
    """what is over the wall. A great many people used to live there"""
    r = RN(350); o = []; x = -15.0
    while x < 15:
        w, h, d = r.uniform(3.4, 5.6), r.uniform(6.5, 12.0), r.uniform(4, 6); q = [bx((0, h / 2, 0), (w, h, d), "plaster", np.array(OLDP) * r.uniform(.42, .62), bev=.0)] + gable(w, d, h, w * .75, "shingle", np.array(ROOF) * .42, .3, .2, .05, int(h * 9)) + [bx((w * .25, h + w * .5, 0), (.6, w * .9, .6), "stone", np.array(STONE) * .4, bev=.0)] + [bx((r.uniform(-.3, .3) * w, h * r.uniform(.4, .85), d / 2 + .03), (.6, .8, .05), "lit" if r.random() < .3 else "dark", (1, .7, .32) if r.random() < .9 else (.1, .1, .1), bev=.0) for _ in range(3)]
        o += lean_(rot_all(q, r.normal() * 5, (x + w / 2, 0, r.uniform(-2, 2))), r.normal() * .012); x += w * .96
    return o
@prop((0, 0, 2.0, 2.6, 0), h=4)
def tc_tent():
    return tent() + cross__(-.46, 1.12, 2.15, .62)
@prop(circles=((0, 0, .75),), h=1)
def tc_lime():
    """a handcart of quicklime, and some of it on the ground"""
    r = RN(352); o = [bx((0, .55, 0), (1.1, .08, 1.7), "planks", np.array(WOOD) * .8, jit=.01), bx((.56, .75, 0), (.06, .4, 1.7), "planks", WOOD, (0, 0, -8)), bx((-.56, .75, 0), (.06, .4, 1.7), "planks", WOOD, (0, 0, 8))] + [bx((s * .42, .6, 1.4), (.07, .07, 1.3), "planks", DWOOD, (-7, 0, 0)) for s in (1, -1)]
    for s in (1, -1): v, t = lathe([(.36, -.04), (.42, -.04), (.42, .04), (.36, .04), (.36, -.04)], 16); o.append(fixn(sh(v[:, [1, 0, 2]] + [s * .7, .42, -.1], t, "planks", DWOOD), [s * .7, .42, -.1])); o += [bx((s * .7, .42, -.1), (.04, .78, .06), "planks", WOOD, (60 * k, 0, 0)) for k in range(3)]
    o += [org(noise(ell((x, .82, z), (.3, .27, .34)), .03, 7, i), (x - .45, .5, z - .5), (x + .45, 1.18, z + .5), .09, 130, "cloth", (.76, .74, .68)) for i, (x, z) in enumerate(((-.25, -.4), (.27, -.35), (0, .3)))]; return o + [org(noise(ell((.9, .0, .3), (.8, .07, .6)), .03, 5), (-.1, -.05, -.5), (1.9, .14, 1.1), .12, 110, "smooth", (.93, .92, .88))]
@prop(circles=((0, 0, .2),), h=2)
def tc_post():
    """a post with a nail in it. What is on the nail comes separately"""
    r = RN(353); return [bx((0, .95, 0), (.2, 2.3, .2), "planks", np.array(DWOOD) * .8, (0, 0, 3), jit=.02), bx((-.02, 1.72, .14), (.04, .04, .16), "iron", IRONC)] + [lat([(.05, 0), (.055, .12 + .08 * i), (.012, .14 + .08 * i), (.001, .2 + .08 * i)], "smooth", (.88, .84, .72), 8, (np.sin(i * 1.9) * .34, 0, np.cos(i * 1.9) * .34)) for i in range(5)] + [org(ell((np.sin(i * 1.9) * .34, .24 + .08 * i, np.cos(i * 1.9) * .34), (.016, .045, .016)), (np.sin(i * 1.9) * .34 - .04, .16 + .08 * i, np.cos(i * 1.9) * .34 - .04), (np.sin(i * 1.9) * .34 + .04, .32 + .08 * i, np.cos(i * 1.9) * .34 + .04), .02, 30, "soul", (.4, 1, .7)) for i in range(5)] + [bx((r.uniform(-.1, .1), 1.2 + .14 * i, .11), (.18, .012, .012), "cloth", (.5, .4, .28), (0, 0, r.normal() * 20), bev=.0) for i in range(3)]
@prop((0, 0, 3.0, .5, 0), h=6)
def tc_arcade():
    """one bay of the infirmary: an arch, and a bed's worth of dark behind it. Looks along +z"""
    S_ = np.array(STONE) * .62; o = [bx((s * 2.7, 2.2, 0), (.6, 4.6, .8), "stone", S_, bev=.06, jit=.02, seed=s + 3) for s in (1, -1)] + [bx((0, 5.6, 0), (6.0, 1.5, .8), "stone", S_, bev=.05), bx((0, 6.45, .05), (6.2, .3, 1.1), "stone", S_ * 1.15, bev=.05), bx((0, 2.2, -2.9), (6.0, 4.8, .2), "plaster", np.array(OLDP) * .55, bev=.0), bx((0, 4.72, -1.5), (6.0, .16, 3.0), "planks", np.array(WOOD) * .5)]
    for i in range(9): a = np.pi * (i + .5) / 9; o.append(bx((np.cos(a) * 2.3, 3.3 + np.sin(a) * 1.55, 0), (.55, .5, .86), "stone", S_ * (1.1 if i % 2 else .95), (0, 0, np.degrees(a) - 90), bev=.04))
    return o + gable(6.2, 4.4, 6.6, 1.6, "shingle", np.array(ROOF) * .55, .1, .2, .05, 4, "x")
@prop(h=1)
def fx_rat():
    """one of a very great many: the rat itself, seen from far enough off"""
    import herd; k = .27; o = []
    for p in herd.build("rat"):
        n = {"fur2": 460, "flesh": 60}.get(p.mat, 40); v, t = decimate(p.v, p.t, n) if len(p.t) > n else (p.v, p.t); from scipy.spatial import cKDTree
        c = p.c[cKDTree(p.v).query(v)[1]] if np.ndim(p.c) == 2 and len(p.c) == len(p.v) else p.c; q = sh(v * k + [0, 0, -.02], t, {"fur2": "cloth", "holy": "soul"}.get(p.mat, "smooth"), np.clip(np.array(c, float) * (1.25 if p.mat == "fur2" else 1.0), 0, 1) if p.mat != "holy" else (1, .35, .15), False); o.append(q)
    return o
# ------------------------------------------------------------------ what a village has in it, when there is somebody in the village
def torus_(c, R_, r, ax=1, mat="iron", col=IRONC, res=.03, tris=140):
    c = np.array(c, float); i, j = [k for k in range(3) if k != ax]; lo = c - r * 2; hi = c + r * 2; lo[i] -= R_; lo[j] -= R_; hi[i] += R_; hi[j] += R_; return org(lambda p: np.hypot(np.hypot(p[..., i] - c[i], p[..., j] - c[j]) - R_, p[..., ax] - c[ax]) - r, lo, hi, res, tris, mat, col)
@prop((0, -.1, 1.15, .75, 0), h=3)
def vl_forge():
    """it has not been out since they came back"""
    r = RN(400); o = courses(-1.1, 1.1, 0, .9, -.1, 1.4, 7, "stone", col=STONE) + [bx((0, .92, -.1), (2.3, .12, 1.5), "slab", STONE, bev=.04), bx((.15, 1.0, .05), (1.1, .1, .8), "ember", (1, .42, .1), bev=.03)] + [org(ell((.15 + r.normal() * .3, 1.06, .05 + r.normal() * .2), (.12, .08, .11)), (-.9, .9, -.7), (1.2, 1.3, .8), .06, 40, "rock", (.16, .14, .14)) for _ in range(5)]
    o += [lat([(1.25, 1.95), (1.2, 2.05), (.55, 2.9), (.4, 3.2), (.4, 4.6), (.48, 4.65), (.48, 4.8), (.001, 4.8)], "stone", np.array(STONE) * .82, 4, (0, 0, -.25), True), bx((-1.05, 1.4, -.7), (.14, 1.1, .14), "stone", STONE), bx((1.05, 1.4, -.7), (.14, 1.1, .14), "stone", STONE)]
    return o + [org(noise(uni(ell((-1.55, .95, .1), (.42, .2, .3)), cap((-1.2, .95, .1), (-.9, .98, .1), .08, .04), k=.08), .01, 12), (-2.1, .65, -.35), (-.8, 1.25, .55), .05, 200, "cloth", (.34, .2, .12)), bx((-1.55, .4, .1), (.7, .8, .4), "planks", DWOOD)] + [bx((x, 1.55, -.78), (.05, .6 + .1 * i, .04), "iron", IRONC, (0, 0, 4 * i - 6)) for i, x in enumerate((-.6, -.4, -.2, .5, .7))]
@prop(circles=((0, 0, .38),), h=1)
def vl_anvil(): return [lat([(.001, 0), (.34, 0), (.31, .5), (.001, .5)], "bark", (.75, .62, .5), 11, flat=True), bx((0, .56, 0), (.34, .12, .24), "iron", IRONC, bev=.02), bx((0, .68, 0), (.2, .16, .14), "iron", IRONC, bev=.02), bx((0, .81, 0), (.6, .13, .19), "iron", (.4, .4, .43), bev=.02), org(cap((.28, .82, 0), (.56, .84, 0), .075, .012), (.15, .7, -.12), (.62, .94, .12), .035, 70, "iron", (.4, .4, .43)), bx((-.12, .89, .02), (.42, .03, .05), "ember", (1, .5, .14), (0, 14, 0), bev=.004)]
def round_(prof, at, r, mat, col, seg=16, squash=1.0, ribs=0, deep=.0, rows=None, lie=None, blush=None, s=1.0):
    """anything that grows round a middle: outline from the bottom to the top, ribs if it has them, lying whichever way it fell. blush: a second colour on the side of the sun"""
    t = np.linspace(0, 1, len(prof)); k = np.linspace(0, 1, rows or 9); P_ = np.stack([np.interp(k, t, np.array(prof)[:, 0]), np.interp(k, t, np.array(prof)[:, 1])], 1); a = np.arange(seg) / seg * 2 * np.pi; f = 1 - deep * (.5 + .5 * np.cos(a * ribs)) if ribs else np.ones(seg); w = 1 + .05 * np.sin(a * 2 + r.uniform(0, 6)) + .03 * np.sin(a * 3 + r.uniform(0, 6))
    V = np.concatenate([np.stack([np.sin(a) * x * f * w, np.full(seg, y * squash), np.cos(a) * x * f * w], 1) for x, y in P_]) * s; T = quads(grid(len(P_), seg)); M = rotm(lie if lie is not None else (0, r.uniform(0, 360), 0)); c = np.tile(np.array(col, float), (len(V), 1)) * (.86 + .14 * np.repeat(k, seg)[:, None]) * (1 - (.22 * (.5 + .5 * np.cos(np.tile(a, len(P_)) * ribs)) if ribs else np.zeros(len(V)))[:, None])
    if blush is not None: e = np.clip(np.sin(np.tile(a, len(P_)) + r.uniform(0, 6)) * .9 + .2, 0, 1)[:, None] * np.sin(np.pi * np.repeat(k, seg))[:, None]; c = c * (1 - e) + np.array(blush) * e
    p = sh(V @ M.T + np.array(at), T, mat, np.clip(c, 0, 1), False); return p if np.einsum("ij,ij->i", normals(p.v, p.t), p.v - p.v.mean(0)).sum() > 0 else sh(p.v, p.t[:, ::-1], mat, p.c, False)
def stem_(at, d, L, r0, col=(.24, .2, .1)): p = np.array(at, float); d = U(np.array(d, float)); return K.tube([p, p + d * L * .5 + [L * .1, 0, 0], p + d * L], [r0, r0 * .8, r0 * 1.1], 5, mat="bark", col=col) if hasattr(K, "tube") else org(cap(p, p + d * L, r0, r0 * 1.1), p - L, p + L, r0 * .9, 40, "bark", col)
APPLE = [(.0005, .012), (.014, .004), (.030, .010), (.0375, .030), (.0365, .048), (.027, .063), (.013, .066), (.005, .058), (.0005, .054)]
ONION = [(.0005, 0), (.018, .002), (.036, .018), (.041, .036), (.034, .054), (.015, .068), (.006, .078), (.005, .095), (.0005, .098)]
SPUD = [(.0005, 0), (.022, .006), (.036, .028), (.039, .055), (.035, .080), (.022, .100), (.0005, .108)]
BEET = [(.0005, -.030), (.003, -.018), (.010, -.004), (.032, .014), (.041, .034), (.036, .054), (.016, .066), (.0005, .068)]
GOURD = [(.0005, .016), (.045, .006), (.082, .020), (.100, .052), (.094, .086), (.062, .106), (.024, .104), (.0005, .098)]
CARROT = [(.0005, 0), (.006, .012), (.012, .060), (.018, .120), (.021, .160), (.014, .172), (.0005, .174)]
LOAF = [(.0005, 0), (.045, .010), (.074, .045), (.086, .110), (.088, .170), (.086, .230), (.074, .295), (.045, .330), (.0005, .340)]
def cabbage_(at, r, s=1.0):
    """leaves round a heart, each folded over the next, and the outer ones letting go"""
    x = np.array(at, float); o = [round_([(.0005, 0), (.050, .010), (.074, .045), (.076, .078), (.058, .112), (.028, .128), (.0005, .131)], x + [0, .004, 0], r, "smooth", (.46, .58, .30), 14, s=s)]; V, T, C = [], [], []; H_ = x + [0, .066 * s, 0]; n = 10
    for i in range(n):
        a = i * 2.4 + r.uniform(-.2, .2); out_ = max(0, i - 4) / 5; n0 = len(V); top = 1.55 - 1.05 * out_ + r.uniform(-.1, .1); wide = .95 - .25 * out_
        for u in np.linspace(0, 1, 7):
            for q in np.linspace(-1, 1, 7):
                el = -1.15 + (top + 1.15) * u; w = wide * (np.sin(np.pi * (.12 + .76 * u)) ** .6); b = a + q * w; R_ = (.079 + .0022 * i + .055 * out_ * u * u + (.005 * np.sin(q * 11 + i * 2) + .006 * np.sin(q * 5 + i)) * u) * s
                V.append(H_ + np.array([np.sin(b) * np.cos(el), np.sin(el) * .86, np.cos(b) * np.cos(el)]) * R_); C.append((np.array((.33, .47, .20)) * (1 - .3 * out_) + np.array((.05, .10, .06)) * out_) * (.62 + .45 * u) * (1.32 if abs(q) < .1 else 1.0) * (.9 + .2 * (i % 2)))
        T += (quads(grid(7, 7, False)) + n0).tolist()
    return o + [two(sh(np.array(V), np.array(T), "smooth", np.clip(C, 0, 1), False))]
def pile_(kind, n, x0, x1, z0, z1, y, r, step):
    """as many as there is room for, in rows, and then a row on top in the dips"""
    o = []; pts = []
    for lay in range(2):
        X, Z_ = np.meshgrid(np.arange(x0 + lay * step / 2, x1 - lay * step / 2 + 1e-6, step), np.arange(z0 + lay * step / 2, z1 - lay * step / 2 + 1e-6, step)); pts += [(a + r.normal(0, .004), y + lay * step * .62, b + r.normal(0, .004)) for a, b in zip(X.ravel(), Z_.ravel())]
    for p in pts[:n]: o += kind(p, r)
    return o
def apple_(p, r, c=(.62, .10, .07), b=(.70, .46, .12), s=1.0): t = (r.uniform(-28, 28), r.uniform(0, 360), r.uniform(-28, 28)); return [round_(APPLE, p, r, "smooth", np.array(c) * r.uniform(.85, 1.1), 12, lie=t, blush=b, s=s), stem_(np.array(p) + rotm(t) @ (0, .054 * s, 0), rotm(t) @ (.2, 1, 0), .022 * s, .0022 * s)]
def pear_(p, r): return apple_(p, r, (.50, .56, .16), (.66, .52, .16))
def onion_(p, r): return [round_(ONION, np.array(p) + [0, .012, 0], r, "smooth", np.array((.66, .40, .16)) * r.uniform(.85, 1.1), 12, lie=(r.uniform(-60, 60), r.uniform(0, 360), r.uniform(-60, 60)), ribs=12, deep=.05)]
def beet_(p, r): return [round_(BEET, np.array(p) + [0, .012, 0], r, "smooth", np.array((.34, .07, .15)) * r.uniform(.85, 1.15), 12, lie=(r.uniform(-50, 50), r.uniform(0, 360), r.uniform(-50, 50)))]
def spud_(p, r): return [round_(SPUD, np.array(p) + [-.045, .036, 0], r, "smooth", np.array((.60, .46, .28)) * r.uniform(.85, 1.1), 12, lie=(r.uniform(0, 360), r.uniform(-40, 40), -90 + r.uniform(-14, 14)))]
def gourd_(p, r, s=1.0): return [round_(GOURD, p, r, "smooth", np.array((.80, .36, .07)) * r.uniform(.9, 1.1), 40, ribs=10, deep=.10, rows=11, s=s), stem_(np.array(p) + [0, .092 * s, 0], (.35, 1, .1), .042 * s, .009 * s, (.30, .34, .14))]
def carrots_(at, r, n=6):
    """a bunch, tied at the top"""
    x = np.array(at, float); o = [round_(CARROT, x + [(i - n / 2 + .5) * .034, .018 + .020 * (i % 2), r.normal(0, .008)], r, "smooth", np.array((.82, .34, .06)) * r.uniform(.9, 1.1), 10, lie=(90 + r.uniform(-3, 3), (i - n / 2 + .5) * -5, 0), ribs=0) for i in range(n)]; b = Bunch(int(r.integers(9999)))
    for i in range(16): a = r.uniform(-.55, .55); p = x + [(i % n - n / 2 + .5) * .028, .028, .172]; b.stalk([p, p + [a * .07, .035, .07], p + [a * .19, .02 + r.uniform(0, .03), .15 + r.uniform(0, .05)]], .003, .001, (.22, .40, .12), 3); [b.leaf(p + np.array([a * .07 * k, .035, .05 + .05 * k]), a + 1.57 + d, .05, .011, 30) for k in (1.0, 1.6, 2.1) for d in (.7, -.7)]
    return o + [b.piece()]
def loaf_(x, y, z, a, s=1.0, c=(.62, .36, .14)):
    """a loaf with cuts across it, and flour on top"""
    r = np.random.default_rng(int(abs(x * 977 + z * 131) * 1000) % 99991); p = round_(LOAF, (0, 0, 0), r, "smooth", (1, 1, 1), 18, rows=22, s=s); v = p.v @ rotm((90, 0, 0)).T; v = v - (v.min(0) + v.max(0)) / 2; v[:, 1] = np.where(v[:, 1] < 0, v[:, 1] * .55, v[:, 1] * .95); v = v - [0, v[:, 1].min(), 0]; h = v[:, 1] / v[:, 1].max()
    cut = np.max([np.exp(-((v[:, 2] - q * s - v[:, 0] * .35) / (.011 * s)) ** 2) for q in (-.09, -.03, .03, .09)], 0) * np.clip((h - .62) / .2, 0, 1); v[:, 1] += cut * .008 * s; k = (np.array(c) * a)[None] * (.62 + .5 * h[:, None]); k = k * (1 - cut[:, None] * .8) + np.array((.86, .72, .48)) * a * cut[:, None] * .8; k = k + np.clip(h - .8, 0, 1)[:, None] * .5 * np.array((.8, .75, .65)) * (1 - cut[:, None]); q = r.uniform(-14, 14); return sh(v @ rotm((0, q, 0)).T + [x, y, z], p.t, "smooth", np.clip(k, 0, 1), False)
@prop((0, 0, 1.5, .75, 0), h=2.6)
def vl_stall_bread(): r = RN(401); return stall(False) + [loaf_(-1.2 + i * .24, .9, -.25 + .32 * (i % 3), r.uniform(.8, 1.15), r.uniform(.8, 1.1)) for i in range(10)] + [lat([(.001, .9), (.16, .9), (.2, 1.02), (.19, 1.03), (.14, .94), (.001, .94)], "planks", WOOD, 12, (x, 0, .3)) for x in (.95, 1.25)] + [loaf_(q + .062 * np.sin(k * 1.57), .965 + .045 * (k == 4), .3 + .062 * np.cos(k * 1.57) * (k < 4), 1.1, .42) for q in (.95, 1.25) for k in range(5)]
@prop((0, 0, 1.5, .75, 0), h=2.6)
def vl_stall_fish():
    o = stall(False) + [bx((0, .915, .1), (2.7, .03, .95), "planks", (.5, .54, .58), bev=.01)] + [bx((0, .945, .1 + k * .475), (2.7, .06, .025), "planks", DWOOD, bev=.006) for k in (1, -1)]; r = RN(402)
    for i in range(16): o += fish_((-1.22 + i * .163, .932, -.12 + .42 * (i % 2)), r, i % 3)
    return o
def fish_(at, r, kind):
    """silver, or red, or green: a back that is darker than the belly, fins, an eye, and its mouth open"""
    C = (((.30, .38, .46), (.80, .84, .86)), ((.55, .22, .14), (.86, .70, .58)), ((.24, .31, .20), (.74, .76, .58)))[kind]; n, m = 13, 12; t = np.linspace(0, 1, n); L = r.uniform(.36, .43); a = np.arange(m) / m * 2 * np.pi
    H_ = np.interp(t, (0, .03, .12, .30, .52, .78, .92, 1), (.012, .024, .042, .055, .050, .024, .014, .016)) * (1.15 if kind == 1 else 1.0); W_ = H_ * np.interp(t, (0, .3, .8, 1), (.75, .62, .45, .18)); bend = r.normal(0, .035)
    V = np.concatenate([np.stack([np.sin(a) * h + np.sin(q * 2.2) * bend, .034 + np.cos(a) * w, np.full(m, (.5 - q) * L)], 1) for q, h, w in zip(t, H_, W_)]); T = np.concatenate([quads(grid(n, m)), [[0, k + 1, k] for k in range(1, m - 1)]]); u = np.tile(np.sin(a), n); q = np.repeat(t, m); c = np.array(C[1]) * (1 - np.clip(u * 1.2 + .35, 0, 1))[:, None] + np.array(C[0]) * np.clip(u * 1.2 + .35, 0, 1)[:, None]; c = c * (1 - .35 * np.exp(-((q - .20 - .04 * np.cos(u * 1.4)) / .012) ** 2))[:, None] * r.uniform(.9, 1.08)
    p = sh(V, T, "smooth", np.clip(c, 0, 1), False); p = p if np.einsum("ij,ij->i", normals(p.v, p.t), p.v - p.v.mean(0)).sum() > 0 else sh(p.v, p.t[:, ::-1], "smooth", p.c, False); o = [p]; g = lambda q: np.sin(q * 2.2) * bend; F = np.array(C[0]) * .9
    def fin(P): P = np.array(P, float); k = len(P); v = np.concatenate([P, P]); f = [(0, i, i + 1) for i in range(1, k - 1)]; o.append(sh(v, np.array(f + [(x + k, z + k, y + k) for x, y, z in f]), "smooth", F, False))
    z = lambda q: (.5 - q) * L
    fin([(g(1), .034, z(.97)), (g(1) + .055, .036, z(1.16)), (g(1) + .012, .032, z(1.07)), (g(1) - .012, .032, z(1.07)), (g(1) - .055, .036, z(1.16))]); fin([(g(.34) + H_[4] * .9, .036, z(.32)), (g(.4) + H_[5] + .030, .038, z(.42)), (g(.6) + H_[7] + .014, .036, z(.60)), (g(.62) + H_[8] * .9, .035, z(.62))]); fin([(g(.6) - H_[7] * .9, .034, z(.60)), (g(.66) - H_[8] - .020, .036, z(.70)), (g(.76) - H_[9] * .9, .034, z(.76))]); fin([(g(.26), .034 + W_[3] * .95, z(.26)), (g(.3) - .030, .034 + W_[4] * 1.1, z(.38)), (g(.3) - .006, .034 + W_[4] * 1.15, z(.40))])
    e = np.array([g(.09) + .005, .034 + np.interp(.09, t, W_) * .94, z(.085)]); o += [org(ell(tuple(e), (.0085, .0045, .0085)), e - .014, e + .014, .0032, 60, "bone", (.86, .80, .50)), org(ell(tuple(e + [0, .0028, 0]), (.0050, .0032, .0050)), e - .011, e + .011, .0026, 40, "dark", (.03, .03, .03))]
    M = rotm((0, r.uniform(-9, 9), 0)); x = np.array(at, float)
    for p in o: p.v = p.v @ M.T + x; p.uvb = p.v
    return o
def bloom_(x, y, z, r, n, col, h=.28, sp=.11):
    """cut, and standing in something"""
    b = Bunch(int(r.integers(9999)))
    for k in range(n):
        a = r.uniform(0, 6.28); d = r.uniform(.02, sp); c = np.array(col[k % len(col)]); kind = "cornflower" if c[2] > c[0] else "daisy" if c.min() > .6 else "buttercup" if c[1] > .7 else "rose"; p = np.array([x + np.sin(a) * d, y + h * r.uniform(.75, 1.15), z + np.cos(a) * d])
        b.stalk([(x, y, z), (x + np.sin(a) * d * .35, y + h * .5, z + np.cos(a) * d * .35), p], .0055, .004, (.28, .42, .16)); b.head(p, (np.sin(a) * d * 3, .5, np.cos(a) * d * 3), r.uniform(.046, .060), kind, c * r.uniform(.92, 1.05)); b.leaf((x + np.sin(a) * d * .3, y + h * r.uniform(.2, .5), z + np.cos(a) * d * .3), a + r.normal(), h * .5, .016, 40)
    return [b.piece()]
@prop((0, 0, 1.5, .75, 0), h=2.6)
def vl_stall_flowers():
    r = RN(403); o = stall(False); C = (((.9, .3, .32), (.95, .55, .6)), ((.98, .82, .3), (.96, .64, .2)), ((.55, .5, .9), (.75, .68, .95)), ((.95, .94, .9), (.98, .9, .7)))
    for i in range(7): x = -1.2 + i * .4; z = .28 if i % 2 else -.12; o += [lat([(.001, .9), (.09, .9), (.12, 1.1), (.115, 1.11), (.08, .95), (.001, .95)], "planks", WOOD, 10, (x, 0, z))] + bloom_(x, 1.05, z, r, 7, C[i % 4], .26, .14)
    return o
@prop((0, 0, 1.5, .75, 0), h=2.6)
def vl_stall_veg():
    r = RN(404); o = stall(False); Y = .925
    for i in range(5):  # a tray of each
        x = -1.15 + i * .56; o += [bx((x, .915, .1), (.50, .03, .80), "planks", WOOD, bev=.008)] + [bx((x + k * .245, .955, .1), (.022, .10, .80), "planks", DWOOD, bev=.006) for k in (1, -1)] + [bx((x, .955, .1 + k * .395), (.50, .10, .022), "planks", DWOOD, bev=.006) for k in (1, -1)]
    for q in range(6): o += cabbage_((-1.27 + .23 * (q % 2), Y, -.15 + .245 * (q // 2)), r, 1.18)
    for q in range(4): o += carrots_((-.70 + .21 * (q % 2), Y + .002, -.24 + .33 * (q // 2)), r)
    o += pile_(apple_, 42, -.19, .13, -.22, .42, Y, r, .080) + pile_(onion_, 34, .38, .72, -.22, .42, Y - .01, r, .084) + pile_(beet_, 30, .94, 1.27, -.22, .42, Y, r, .086); return o
@prop((0, 0, 1.35, .5, 0), (0, .95, 1.2, .16, 0), (0, -.95, 1.2, .16, 0), h=1)
def vl_table():
    """there is always room for one more, they say. They say it to everybody"""
    r = RN(405); o = [bx((0, .76, -.3 + i * .3), (2.7, .07, .28), "planks", WOOD, jit=.008, seed=i) for i in range(3)] + [bx((s * 1.0, .37, z), (.1, .8, .1), "planks", DWOOD, (0, 0, s * 6)) for s in (1, -1) for z in (.3, -.3)] + [bx((0, .37, s * .95), (2.4, .06, .36), "planks", WOOD, jit=.008, seed=s + 5) for s in (1, -1)] + [bx((k * .95, .18, s * .95), (.08, .36, .28), "planks", DWOOD) for s in (1, -1) for k in (1, -1)]
    o += [lat([(.001, .8), (.045, .8), (.05, .92), (.046, .925), (.04, .83), (.001, .83)], "planks", np.array(WOOD) * r.uniform(.7, 1.1), 10, (x, 0, z)) for x, z in ((-1.05, .28), (-.5, -.3), (.1, .3), (.62, -.28), (1.1, .2))] + [loaf_(-.2, .79, .02, 1.0, 1.2), lat([(.001, .8), (.15, .8), (.2, .86), (.001, .84)], "plaster", (.6, .48, .36), 14, (.42, 0, .04)), lat([(.001, .8), (.08, .8), (.12, .93), (.06, 1.06), (.07, 1.12), (.05, 1.12), (.001, 1.05)], "plaster", (.55, .38, .26), 12, (-.78, 0, .02))]
    return o + [q for k, z, y, f in ((-.055, .0, .845, apple_), (.05, .035, .845, pear_), (.02, -.05, .845, apple_), (.0, .0, .905, apple_)) for q in f((.42 + k, y, .04 + z), RN(int(900 + k * 1000)))] + [lat([(.03, .8), (.028, .94), (.001, .945)], "bone", (.9, .86, .74), 8, (.95, 0, -.05)), org(ell((.95, .985, -.05), (.014, .035, .014)), (.9, .93, -.1), (1.0, 1.04, 0), .02, 30, "lit", (1, .75, .36))]
@prop((0, 0, .95, .22, 0), h=.8)
def vl_bench(): return [bx((0, .36, 0), (1.9, .08, .4), "planks", WOOD, bev=.015, jit=.008)] + [bx((s * .72, .165, 0), (.1, .35, .36), "planks", DWOOD, (0, 0, s * 5)) for s in (1, -1)]  # the seat is at .40, which is what puppet.gd goes by
def lay_(ps, e, at, s=1.0):
    """the same things, some other way up"""
    M = rotm(e)
    for p in ps: p.v = p.v * s @ M.T + np.array(at, float)
    return ps
@prop((0, .1, 1.35, .6, 0), h=.9)
def vl_spilt():
    """they were in the middle of dinner"""
    r = RN(431); T_ = vl_table(); o = lay_(T_[:7], (84, 0, 3), (0, .30, -.42)); o += lay_(vl_bench(), (178, 24, 2), (-.35, .41, 1.02)) + lay_(vl_bench(), (93, -38, 0), (.9, .20, -1.35))
    o += lay_([loaf_(0, 0, 0, 1.0, 1.2)], (12, 40, 8), (.55, .06, .72)) + lay_([loaf_(0, 0, 0, .8, 1.0)], (0, -60, 160), (-1.25, .1, .55))
    for x, z, a in ((-.7, .62, 20), (.15, .95, 130), (1.3, .35, 250), (1.05, .95, 300)): o += lay_([lat([(.001, 0), (.045, 0), (.05, .12), (.046, .125), (.04, .03), (.001, .03)], "planks", np.array(WOOD) * r.uniform(.7, 1.1), 10)], (90, a, 0), (x, .05, z))
    for k in range(6): a = k * 1.05 + r.uniform(-.2, .2); q = np.array([[0, 0, 0], [np.sin(a) * .15, .012, np.cos(a) * .15], [np.sin(a + .8) * .14, .012, np.cos(a + .8) * .14]]) + [.38 + np.sin(a) * r.uniform(.02, .16), .015 + .004 * k, .42 + np.cos(a) * r.uniform(.02, .16)]; o.append(two(sh(q, np.array([[0, 1, 2]]), "plaster", (.6, .48, .36))))
    o += [q for x, z, f in ((.7, .35, apple_), (1.5, .8, pear_), (-.3, 1.5, apple_), (.95, 1.5, apple_)) for q in f((x, .002, z), r)]
    g = np.linspace(-1, 1, 11); q = np.array([[x * .62, max(.012, .05 + .055 * np.sin(x * 5 + z * 3) + .05 * np.sin(z * 7 - x * 4) - .10 * max(abs(x), abs(z)) ** 3), z * .48] for x in g for z in g]); f = two(sh(q, quads(grid(11, 11, False)), "cloth", (.86, .8, .66), False)); o += lay_([f], (0, 32, 0), (-.95, 0, 1.75))
    return o + [bx((-.1, .02, 1.95), (.42, .03, .26), "cloth", (.5, .2, .17), (0, 50, 0), bev=.01)]
@prop((0, 0, 1.6, .75, 0), h=1.2)
def vl_torn():
    """a stall, when everybody had to leave it at once"""
    r = RN(432); S_ = stall(False); o = [q for q in S_ if q.mat == "planks"][:2]; o = lay_(o, (0, 0, -9), (.02, -.13, 0))
    o += [bx((sx * 1.5, h / 2 - .05, sz * .65), (.1, h, .1), "planks", DWOOD, (0, 0, k)) for sx, sz, h, k in ((1, 1, .8, 4), (1, -1, 1.0, -7), (-1, 1, 2.2, 6), (-1, -1, 2.6, 9))] + [bx((1.75, .1, 1.05), (.1, 1.5, .1), "planks", DWOOD, (84, 35, 0)), bx((.2, .08, 1.35), (.1, 1.2, .1), "planks", DWOOD, (90, 72, 0))]
    for i in range(8):  # the awning has come down on the one side
        t0, t1 = i / 8, (i + 1) / 8; g = np.linspace(0, 1, 9); P_ = lambda t, u: [-1.62 + 3.3 * t, 2.32 - 1.75 * t ** 1.25 - .10 * np.sin(np.pi * u) * (1 + t) + .05 * np.sin(u * 13 + t * 6) * t - .30 * u, -.95 + 1.95 * u]
        q = np.array([P_(t, u) for u in g for t in (t0, (t0 + t1) / 2, t1)]); o.append(two(sh(q, quads(grid(9, 3, False)), "cloth", ((.62, .16, .12) if i % 2 else (.9, .86, .75)), False)))
    o += lay_([bx((0, .14, 0), (.5, .28, .6), "planks", WOOD, bev=.01)], (0, 28, 97), (1.1, .26, 1.45))
    for k in range(19): a = r.uniform(-.9, 1.5); d = r.uniform(.1, 1.5) ** 1.1; o += (apple_, onion_, apple_, beet_, spud_)[k % 5]((1.0 + np.sin(a) * d, .002, 1.6 + np.cos(a) * d * .8), r)
    o += cabbage_((1.35, .0, 1.95), r, 1.1) + cabbage_((.45, .0, 2.35), r, 1.0) + carrots_((1.9, .0, 1.7), r)
    return o
@prop(circles=((0, 0, .5),), h=1.1)
def vl_tub():
    """she does everything twice"""
    o = [bx((s * .3, .2, z), (.08, .42, .08), "planks", DWOOD) for s in (1, -1) for z in (.25, -.25)] + [lat([(.001, .42), (.44, .42), (.52, .82), (.5, .83), (.46, .7), (.001, .7)], "planks", WOOD, 16, flat=True)] + [lat([(.45 + .012 * k, y), (.475 + .012 * k, y), (.475 + .012 * k, y + .04), (.45 + .012 * k, y + .04)], "iron", IRONC, 16) for k, y in ((0, .48), (3, .7))]
    r = RN(406); return o + [org(uni(*[sph((np.sin(a) * d, .73, np.cos(a) * d), s_) for a, d, s_ in zip(r.uniform(0, 6.3, 12), r.uniform(.05, .4, 12), r.uniform(.05, .1, 12))], k=.03), (-.5, .62, -.5), (.5, .86, .5), .05, 220, "smooth", (.95, .96, .98)), bx((.1, .86, -.2), (.34, .5, .04), "planks", WOOD, (-28, 0, 0)), org(noise(ell((-.18, .8, .2), (.16, .08, .12)), .02, 12), (-.42, .66, 0), (.1, .95, .4), .05, 80, "cloth", (.4, .5, .72))]
@prop((0, -.3, .85, .6, 0), h=1.8)
def vl_coop():
    """four of them live here, when they can be got into it"""
    o = [bx((0, .78, -.3), (1.6, .9, 1.1), "planks", np.array(WOOD) * .85, bev=.01, jit=.01)] + gable(1.7, 1.2, 1.22, .5, "shingle", ROOF, .15, .07, .02, 3)
    for p in o[1:]: p.v = p.v + [0, 0, -.3]
    return o + [bx((s * .68, .17, z), (.1, .36, .1), "planks", DWOOD) for s in (1, -1) for z in (.1, -.7)] + [bx((-.3, .74, .27), (.38, .46, .03), "dark", (.02, .015, .01)), bx((-.3, .2, .72), (.34, .04, 1.05), "planks", WOOD, (28, 0, 0))] + [bx((-.3, .1 + k * .1, .98 - k * .19), (.34, .025, .03), "planks", DWOOD) for k in range(5)] + [bx((.38, .85, .26), (.4, .3, .03), "planks", DWOOD)]
@prop((0, 0, 1.1, .06, 0), h=1.1)
def vl_hurdle(): return [bx((s * 1.05, .5, 0), (.07, 1.15, .07), "planks", DWOOD) for s in (1, -1)] + [bx((0, y, .02), (2.1, .06, .035), "planks", WOOD, (0, 0, a), jit=.008, seed=int(y * 9)) for y, a in ((.2, 1), (.42, -1), (.65, 1), (.9, 0))] + [bx((x, .55, -.01), (.05, .85, .03), "planks", WOOD, (0, 0, x * 40)) for x in (-.4, .4)]
@prop(h=.5)
def vl_garden():
    """cabbages, and something that the slugs prefer"""
    r = RN(407); o = [org(noise(ell((0, -.02, z), (1.6, .14, .26)), .04, 6, int(z * 5) + 9), (-1.7, -.12, z - .4), (1.7, .22, z + .4), .16, 90, "dirt", (.6, .48, .38)) for z in (-.7, 0, .7)]
    b = Bunch(407)
    for i in range(6):
        x = -1.35 + i * .54; b.head((x + r.normal() * .03, .10, -.7 + r.normal() * .03), (r.normal() * .1, 1, r.normal() * .1), r.uniform(.21, .27), "cabbage", np.array((.36, .56, .34)) * r.uniform(.85, 1.15))
        for k in range(3):  # what the slugs prefer
            for q in range(6): b.leaf((x - .18 + .18 * k, .08, r.normal() * .03), q * 1.05 + i, r.uniform(.26, .36), .019, r.uniform(52, 78), .35, np.array((.34, .54, .18)) * r.uniform(.8, 1.2))
    for x in (-1.2, -.4, .4, 1.2):
        o.append(beam_((x, 0, .7), (x + .05, 1.22, .7), .028)); t = np.linspace(0, 1, 16); tw = t * 13 + x; b.stalk(np.stack([x + .05 * t + np.sin(tw) * .028, .04 + t * 1.12, .7 + np.cos(tw) * .028], 1), .007, .004, (.30, .46, .18), 4)
        for q in range(30):
            u = r.uniform(.04, 1.0) ** .8; g = r.uniform(0, 6.28); c = np.array([x + .05 * u, .05 + u * 1.10, .7]) + np.array([np.sin(g), 0, np.cos(g)]) * .03; b.leaf(c, g, r.uniform(.13, .20) * (1.1 - .4 * u), r.uniform(.045, .065) * (1.1 - .4 * u), r.uniform(5, 45), .55, np.array((.30, .50, .18)) * r.uniform(.8, 1.25))
            if q % 5 == 0: b.head(c + np.array([np.sin(g), .1, np.cos(g)]) * .05, (np.sin(g), .5, np.cos(g)), .026, "buttercup", (.95, .30, .16))
            if q % 6 == 1: b.stalk([c, c + np.array([np.sin(g) * .05, -.05, np.cos(g) * .05]), c + np.array([np.sin(g) * .06, -.16, np.cos(g) * .06])], .006, .004, (.42, .60, .24), 5)
    return o + [b.piece()]
@prop((0, 0, 1.3, .4, 0), h=1.3)
def vl_hives(): return [bx((0, .42, 0), (2.6, .08, .7), "planks", WOOD)] + [bx((s * 1.1, .2, 0), (.1, .42, .6), "planks", DWOOD) for s in (1, -1)] + [p for x in (-.85, 0, .85) for p in [lat([(.33 * np.cos(k / 7 * 1.45) + (.018 if k % 2 else 0), .46 + .62 * k / 7) for k in range(8)] + [(.001, 1.12)], "thatch", (1.0, .82, .5), 14, (x, 0, 0)), bx((x, .53, .33), (.13, .06, .03), "dark", (.02, .015, .01))]]
@prop(circles=((0, 0, .62),), h=2)
def vl_pot():
    """whatever there is, and then more of it"""
    o = [bx((np.sin(a) * .5, 1.0, np.cos(a) * .5), (.06, 2.15, .06), "planks", DWOOD, (-14 * np.cos(a), 0, 14 * np.sin(a))) for a in (0.3, 2.4, 4.5)] + [lat([(.001, .42), (.26, .46), (.36, .62), (.33, .84), (.37, .87), (.31, .84), (.33, .66), (.001, .74)], "iron", IRONC, 16), bx((0, 1.4, 0), (.02, 1.1, .02), "iron", IRONC), lat([(.001, .755), (.31, .755)], "smooth", (.52, .32, .14), 16)] + [org(sph((np.sin(a) * .17, .77, np.cos(a) * .17), .045), (-.3, .7, -.3), (.3, .84, .3), .04, 30, "smooth", c) for a, c in ((0, (.9, .5, .16)), (2.2, (.86, .8, .6)), (4, (.4, .56, .24)))]
    return o + [bx((np.sin(a) * .22, .08, np.cos(a) * .22), (.09, .09, .5), "bark", (.4, .3, .24), (12, np.degrees(a), 0)) for a in (0, 1.1, 2.2, 3.3, 4.4)] + [org(noise(ell((0, .1, 0), (.24, .08, .24)), .03, 14), (-.35, 0, -.35), (.35, .26, .35), .06, 80, "ember", (1, .45, .12))]
@prop((0, 0, .95, .15, 0), h=2)
def vl_hide():
    """somebody's cow, laced up to dry"""
    r = RN(408); m, n = 60, 7; a = np.arange(m) / m * 2 * np.pi; leg = lambda c, w: np.exp(-((np.mod(a - c + np.pi, 2 * np.pi) - np.pi) / w) ** 2); R_ = .50 + .20 * (leg(.72, .20) + leg(-.72, .20)) + .24 * (leg(2.45, .18) + leg(-2.45, .18)) + .12 * leg(0, .22) + .05 * leg(np.pi, .12) + .012 * np.sin(a * 13); t = np.linspace(0, 1, n)[1:]; V = [[0, 1.15, .0]] + [[np.sin(q) * R * k * .98, 1.15 + np.cos(q) * R * k * 1.04, .035 * np.sin(q * 3) * k + .05 * (1 - k ** 2) + .012 * np.sin(q * 17) * k ** 3] for k in t for q, R in zip(a, R_)]
    T_ = [[0, 1 + i, 1 + (i + 1) % m] for i in range(m)] + [q for j in range(n - 2) for i in range(m) for q in ([1 + j * m + i, 1 + (j + 1) * m + i, 1 + (j + 1) * m + (i + 1) % m], [1 + j * m + i, 1 + (j + 1) * m + (i + 1) % m, 1 + j * m + (i + 1) % m])]; V = np.array(V); k = np.concatenate([[0], np.repeat(t, m)]); g = np.sin(V[:, 0] * 9 + 1) * np.sin(V[:, 1] * 11) * .5 + .5; c = np.array((.58, .40, .25))[None] * (.82 + .25 * g)[:, None]; e = np.clip((k - .72) / .28, 0, 1)[:, None] * .6; c = c * (1 - e) + np.array((.34, .19, .11)) * e; vein = np.exp(-(V[:, 0] / .012) ** 2)[:, None] * .3; c = c * (1 - vein)
    o = [bx((s * .9, 1.05, 0), (.09, 2.2, .09), "planks", DWOOD) for s in (1, -1)] + [bx((0, y, 0), (1.95, .08, .08), "planks", DWOOD) for y in (.35, 1.95)] + [two(sh(V, np.array(T_), "smooth", np.clip(c, 0, 1), False))]
    for i in range(0, m, 3): q = np.array([np.sin(a[i]), np.cos(a[i])]); u = min(.87 / max(abs(q[0]), 1e-3), .78 / max(abs(q[1]), 1e-3)); o.append(beam_((q[0] * R_[i] * .95, 1.15 + q[1] * R_[i] * 1.01, .02), (q[0] * u, 1.15 + q[1] * u, .0), .009, "cloth", (.62, .52, .36)))
    return o
@prop(circles=((0, 0, .42),), h=.8)
def vl_carvings():
    """everybody in the Hollow, and one who only visits"""
    r = RN(41); st = lat([(.47, -.02), (.435, .06), (.41, .16), (.40, .30), (.39, .44), (.375, .50), (.355, .512)], "bark", (.80, .68, .55), 24); a = np.arctan2(st.v[:, 0], st.v[:, 2]); q = 1 + .035 * np.sin(a * 5 + 1) + .025 * np.sin(a * 9 + 2) + .10 * np.clip(1 - st.v[:, 1] / .22, 0, 1) * np.maximum(0, np.sin(a * 4 + .5)); st.v = st.v * np.stack([q, np.ones(len(q)), q], 1); o = [st]
    n = 15; R = np.linspace(.004, .358, n); V = []; C = []  # the rings: so many winters
    for i, w in enumerate(R): t = np.arange(24) / 24 * 2 * np.pi; k = w * (1 + (.035 * np.sin(t * 5 + 1) + .025 * np.sin(t * 9 + 2)) * i / (n - 1)); V.append(np.stack([np.sin(t) * k, np.full(24, .512 + .002 * (i % 2)), np.cos(t) * k], 1)); C.append(np.tile(np.array((.66, .47, .28)) * ((.80 if i % 2 else 1.06) - .22 * (i == n - 1)), (24, 1)))
    V = np.concatenate(V); T = quads(grid(n, 24)); T = T if normals(V, T)[:, 1].mean() > 0 else T[:, ::-1]; o.append(sh(V, T, "smooth", np.concatenate(C), False)); crack = lat([(.0045, 0), (.001, .30)], "smooth", (.16, .10, .07), 4); crack.v = crack.v @ rotm((90, 0, 0)).T * [1, .3, 1] + [.03, .515, .02]; o.append(crack); W_ = np.array((.74, .53, .32))
    def doll(x, z, h, turn, col, hat, wide=1.0, arm=0):  # with a knife, of an evening
        e = .512; f = [cap((x, e + .006, z), (x, e + h * .46, z), .036 * wide, .021 * wide), ell((x, e + h * .52, z), (.028 * wide, .030, .020)), sph((x, e + h * .74, z), .0215)]; c_, s_ = np.cos(turn), np.sin(turn)
        for sd in (1, -1): sh_ = np.array([x + sd * .026 * wide * c_, e + h * .57, z - sd * .026 * wide * s_]); ha = np.array([x + sd * (.030 if arm != sd else .044) * wide * c_ + .020 * s_, e + h * (.34 if arm != sd else .72), z - sd * (.030 if arm != sd else .044) * wide * s_ + .020 * c_]); f.append(cap(sh_, ha, .0085, .0075))
        if hat == 1: f += [cap((x, e + h * .815, z), (x, e + h * .825, z), .036, .036), cap((x, e + h * .83, z), (x, e + h * .93, z), .018, .015)]
        elif hat == 2: f.append(cap((x, e + h * .72, z - .006), (x - .010 * s_, e + h * .96, z - .016 * c_), .025, .004))
        elif hat == 3: f.append(sph((x - .018 * s_, e + h * .84, z - .018 * c_), .012))
        nose = np.array([x + s_ * .021, e + h * .735, z + c_ * .021]); f.append(sph(nose, .005)); p = org(noise(uni(*f, k=.008), .0016, 60, 3), (x - .08, .5, z - .08), (x + .08, .53 + h * 1.02, z + .08), .0062, 760, "smooth", col); y = (p.v[:, 1] - e) / h; p.c = p.c * (.86 + .22 * np.clip(y, 0, 1))[:, None]; return p
    for i, (x, z, h, t, hat, wd, arm) in enumerate(((-.2, .12, .20, .5, 1, 1.0, 0), (-.05, .22, .16, .1, 3, 1.1, 1), (.12, .2, .23, -.3, 0, 1.15, 0), (.24, .04, .175, -.9, 2, .95, -1), (-.24, -.08, .19, 1.2, 1, 1.05, 0), (.05, .07, .105, .0, 0, .72, 1))): o.append(doll(x, z, h, t, W_ * (.84 + .06 * i), hat, wd, arm))
    x, z = .02, -.13; m = org(noise(uni(cap((x, .515, z), (x, .74, z), .055, .024), ell((x, .72, z), (.042, .030, .026)), sph((x, .80, z), .027), cap((x, .73, z), (x, .80, z), .015, .014), cap((x, .80, z - .008), (x, .86, z - .030), .030, .006), *[cap((x + s_ * .036, .72, z), (x + s_ * .046, .62, z + .022), .010, .008) for s_ in (1, -1)], *[path([(x + s_ * .016, .82, z), (x + s_ * .050, .88, z - .004), (x + s_ * .044, .95, z)], [.0085, .0065, .0025]) for s_ in (1, -1)], *[path([(x + s_ * .040, .872, z - .003), (x + s_ * .070, .90, z + .006)], [.005, .0022]) for s_ in (1, -1)], k=.008), .0016, 60, 5), (x - .12, .5, z - .1), (x + .12, .98, z + .1), .0070, 1100, "smooth", (.17, .135, .125)); return o + [m]
@prop(h=1)
def vl_ribbon():
    """there is somebody missing from this house. Hangs on a door, and looks along +z"""
    r = RN(409); b = Bunch(409); a = np.linspace(0, 6.2832, 25); o = []; B = (.05, .045, .05)
    for k in range(3): b.stalk(np.stack([np.sin(a) * (.20 + .014 * np.cos(a * 7 + k * 2.1)), np.cos(a) * (.20 + .014 * np.cos(a * 7 + k * 2.1)), .035 + .014 * np.sin(a * 7 + k * 2.1)], 1), .011, .011, (.22, .16, .10), 5)
    for i in range(180): g = r.uniform(0, 6.2832); q = r.uniform(-1, 1); d = np.array([np.sin(g), np.cos(g), 0]); t = np.array([np.cos(g), -np.sin(g), 0]); u = U(t * .9 + d * q * .75 + np.array([0, 0, r.uniform(.15, .8)])); c = d * (.20 + q * .02) + [0, 0, .045]; b.petal(c, u, U(np.array([0, 0, 1.0]) - u * u[2] + 1e-6), 8, r.uniform(.055, .085), r.uniform(.011, .016), 0, .15, np.array((.20, .33, .15)) * r.uniform(.75, 1.25), (0, .35, .7, 1.0), .2, .2)
    for i, g in enumerate(np.arange(9) * .6981 + .2): d = np.array([np.sin(g), np.cos(g), 0]); b.head(d * .205 + [0, 0, .072], d * r.uniform(-.2, .5) + [0, 0, 1.0], r.uniform(.036, .050), ("rose", "daisy", "daisy")[i % 3], (.94, .92, .87))
    return [b.piece()] + [org(uni(ell((s * .07, -.21, .09), (.075, .040, .020)), ell((s * .02, -.215, .098), (.028, .026, .020)), k=.012), (-.2, -.28, .05), (.2, -.14, .13), .009, 260, "cloth", B) for s in (1, -1)] + [two(sh(np.array([[s * (.015 + .06 * t) + w * .040 + s * .012 * np.sin(t * 7), -.22 - .48 * t - (.03 if w < 0 else 0) * (t > .99), .092 - .022 * t + .012 * np.sin(t * 8 + s)] for t in np.linspace(0, 1, 7) for w in (-1, 1)]), np.array([q for m in range(6) for q in ([2 * m, 2 * m + 1, 2 * m + 3], [2 * m, 2 * m + 3, 2 * m + 2])]), "cloth", B, False)) for s in (1, -1)]
@prop((0, -.2, 1.0, 1.7, 0), h=2.4)
def vl_packed():
    """everything that they could lift"""
    r = RN(410); o = cart(); Y = 1.15; o += [bx((-.35, Y + .2, .1), (.7, .45, 1.1), "planks", (.5, .36, .24), (0, 6, 0), bev=.02), bx((-.35, Y + .43, .1), (.74, .06, 1.14), "planks", (.4, .28, .2), (0, 6, 0)), org(noise(ell((.4, Y + .2, -.2), (.34, .28, .6)), .04, 7), (-.05, Y - .15, -.95), (.85, Y + .6, .55), .11, 150, "cloth", (.8, .72, .58)), org(noise(ell((.35, Y + .55, .0), (.3, .16, .5)), .04, 8, 4), (-.05, Y + .3, -.6), (.75, Y + .8, .6), .1, 120, "cloth", (.5, .22, .2))]
    ch = [bx((0, .45, 0), (.45, .06, .45), "planks", WOOD), bx((0, .8, -.2), (.45, .5, .05), "planks", WOOD)] + [bx((s * .19, .22, z), (.05, .46, .05), "planks", DWOOD) for s in (1, -1) for z in (.19, -.19)]; o += rot_all([*ch], 24, (-.3, Y + .5, -.35))
    return o + [lat([(.001, 0), (.13, 0), (.14, .3), (.16, .32), (.001, .34)], "iron", IRONC, 12, (.15, Y + .55, .75))] + rope((-.85, Y, .5), (.85, Y, .3), .018, -.75, 9)
@prop((0, 0, .9, .12, 0), h=2.2)
def vl_missing():
    """somebody has drawn them all from memory"""
    r = RN(411); o = [bx((s * .85, 1.0, 0), (.1, 2.2, .1), "planks", DWOOD) for s in (1, -1)] + [bx((0, 1.35, 0), (1.9, 1.15, .06), "planks", WOOD, jit=.01)] + gable(2.2, .4, 1.98, .18, "shingle", ROOF, .05, .05, .0, 2)
    for i in range(8):
        x = -.68 + (i % 4) * .45; y = 1.6 - (i // 4) * .5; a = r.normal() * 5; o += [bx((x, y, .04), (.33, .42, .01), "cloth", np.array((.9, .84, .7)) * r.uniform(.88, 1.05), (0, 0, a), bev=.0), org(ell((x, y + .06, .05), (.07, .09, .008)), (x - .1, y - .05, .035), (x + .1, y + .18, .065), .025, 40, "smooth", (.42, .33, .26)), bx((x, y - .1, .05), (.2, .015, .004), "cloth", (.16, .12, .1), (0, 0, a), bev=0), bx((x, y - .14, .05), (.15, .015, .004), "cloth", (.16, .12, .1), (0, 0, a), bev=0)]
    return o
@prop((0, 0, .75, .42, 0), h=1.1)
def vl_desk():
    """Letters written, 1d. Answers, by arrangement"""
    r = RN(412); return [bx((0, .8, 0), (1.5, .07, .8), "planks", (.5, .34, .22), bev=.015)] + [bx((s * .66, .4, z), (.09, .8, .09), "planks", DWOOD) for s in (1, -1) for z in (.3, -.3)] + [bx((r.uniform(-.5, .4), .842 + .004 * i, r.uniform(-.2, .2)), (.22, .004, .3), "cloth", (.93, .88, .76), (0, r.normal() * 25, 0), bev=0) for i in range(8)] + [bx((-.55, .9 + .05 * i, -.2), (.3, .05, .22), "cloth", ((.45, .1, .1), (.14, .25, .2), (.2, .2, .36))[i], (0, 8 * i - 9, 0), bev=.008) for i in range(3)] + [lat([(.001, .83), (.05, .83), (.045, .9), (.02, .92), (.001, .9)], "iron", IRONC, 10, (.42, 0, -.22)), two(sh(np.array([[.42, .9, -.22], [.5, 1.16, -.26], [.56, 1.12, -.24]]), np.array([[0, 1, 2]]), "cloth", (.95, .95, .92))), bx((.62, 1.0, .2), (.16, .24, .16), "lit", (1, .74, .36), bev=.02), bx((.62, 1.14, .2), (.2, .05, .2), "iron", IRONC)]
@prop(circles=((0, 0, .4),), h=1.8)
def vl_dress():
    """she lets it out an inch every year"""
    W_ = (.95, .93, .87); v, t = lathe([(.46, .1), (.4, .35), (.3, .7), (.17, .98), (.13, 1.05), (.17, 1.2), (.19, 1.34), (.13, 1.46), (.06, 1.5), (.001, 1.5)], 26); a = np.arctan2(v[:, 0], v[:, 2]); k = np.clip((1.0 - v[:, 1]) / .9, 0, 1); v[:, [0, 2]] *= (1 + .09 * np.sin(a * 9) * k)[:, None]; v[:, 2] *= .82
    return [fixn(sh(v, t, "cloth", W_, False), np.array([0, .8, 0])), bx((0, .06, 0), (.6, .06, .6), "planks", DWOOD), bx((0, .8, 0), (.05, 1.6, .05), "planks", DWOOD), org(sph((0, 1.56, 0), .07), (-.1, 1.44, -.1), (.1, 1.68, .1), .035, 60, "planks", WOOD)] + [org(noise(cap((s * .16, 1.38, 0), (s * .28, 1.12, .06), .06, .045), .006, 20), (min(s * .06, s * .38), 1.0, -.12), (max(s * .06, s * .38), 1.5, .18), .045, 70, "cloth", W_) for s in (1, -1)] + [org(lambda p: np.hypot(np.hypot(p[..., 0], p[..., 2] / .82) - .145, p[..., 1] - 1.06) - .02, (-.2, 1.0, -.2), (.2, 1.12, .2), .035, 90, "cloth", (.62, .72, .84))]
@prop(circles=((0, 0, .38),), h=1.2)
def vl_flowers(): r = RN(413); return [lat([(.001, 0), (.3, 0), (.37, .3), (.36, .52), (.33, .52), (.33, .44), (.001, .44)], "planks", WOOD, 14, flat=True), lat([(.355, .16), (.38, .16), (.38, .21), (.355, .21)], "iron", IRONC, 14)] + bloom_(-.1, .42, .05, r, 9, ((.92, .3, .3), (.98, .8, .32), (.95, .92, .88)), .34, .26) + bloom_(.12, .42, -.08, r, 8, ((.6, .52, .92), (.95, .6, .68)), .4, .24)
@prop(circles=((0, 0, .4),), h=1.2)
def vl_stone(): return [bx((0, .45, 0), (.62, 1.3, .4), "rock", STONE, (3, 14, -4), bev=.12, jit=.06, seed=6, taper=.8)] + [bx((x, .62, .2), (.03, .22, .02), "dark", (.05, .05, .05), (0, 14, 0), bev=0) for x in (-.1, .06)] + [org(noise(ell((-.5, .02, .1), (.5, .07, .3)), .03, 8), (-1.1, -.08, -.3), (.1, .16, .5), .11, 60, "dirt", (.5, .4, .32))]
@prop(h=.6)
def vl_hen(): return hen_((.55, .3, .14), (.3, .17, .09))
@prop(h=.6)
def vl_hen2(): return hen_((.9, .87, .8), (.7, .66, .58))
def feathers(P, N, D, L, W, C, curl=.12, edge=.72):
    """one vane each: at P, looking N, growing along D, L long and W wide. C: colour. The root is darker, and so is the edge"""
    P, N, D = (np.asarray(x, float) for x in (P, N, D)); m = len(P); N = N / np.linalg.norm(N, axis=1, keepdims=True); D = D - N * (D * N).sum(1, keepdims=True); D /= np.linalg.norm(D, axis=1, keepdims=True); S = np.cross(D, N); L, W = np.broadcast_to(L, m).astype(float), np.broadcast_to(W, m).astype(float); V = []; F = []; K_ = []
    for t, w, k in ((0, .30, .62), (.38, .92, .84), (.78, .86, .98), (1.0, .0, edge)):
        for x in ((-1, 0, 1) if w else (0,)): V.append(P + D * (L * t)[:, None] + S * (W * w * x)[:, None] + N * (L * curl * t * t + W * .30 * (1 - abs(x)) * (w > 0) + .0012)[:, None]); K_.append(np.full(m, k * (1 if x == 0 else edge if t > .3 else .8)))
    T_ = [(0, 1, 4), (0, 4, 3), (1, 2, 5), (1, 5, 4), (3, 4, 7), (3, 7, 6), (4, 5, 8), (4, 8, 7), (6, 7, 9), (7, 8, 9)]; n = len(V); V = np.stack(V, 1); K_ = np.stack(K_, 1); col = np.asarray(C, float)[:, None, :] * K_[..., None]; T_ = (np.array(T_)[None] + np.arange(m)[:, None, None] * n).reshape(-1, 3); v = V.reshape(-1, 3); f = np.cross(v[T_[:, 1]] - v[T_[:, 0]], v[T_[:, 2]] - v[T_[:, 0]]); out = np.repeat(N, n, 0)
    if (f * out[T_[:, 0]]).sum(1).mean() < 0: T_ = T_[:, ::-1]
    side = np.tile([-.5, 0, .5, -.5, 0, .5, -.5, 0, .5, 0], m)[:, None] * np.repeat(S, n, 0); q = Piece(v, T_, np.tile(B0, (len(v), 1)) if np.ndim(B0) > 1 else B0, "petal", np.clip(col.reshape(-1, 3), 0, 1) ** .86); q.flat = False; q.uv = np.zeros((len(v), 2)); q.n = out + side; q.n = q.n / np.linalg.norm(q.n, axis=1, keepdims=True); return q
def dotted(f, lo, hi, gap, r):
    """points all over a shape, none nearer to the next than gap, and which way is out"""
    q = r.uniform(lo, hi, (260000, 3)); q = q[np.abs(f(q)) < .004]; P = []; G = {}
    for p in q[r.permutation(len(q))]:
        c = tuple(np.floor(p / gap).astype(int)); near = [x for a in range(-1, 2) for b in range(-1, 2) for d in range(-1, 2) for x in G.get((c[0] + a, c[1] + b, c[2] + d), ())]
        if all(((p - x) ** 2).sum() > gap * gap for x in near): G.setdefault(c, []).append(p); P.append(p)
    P = np.array(P); N = np.stack([f(P + np.eye(3)[a] * .002) - f(P - np.eye(3)[a] * .002) for a in range(3)], 1); return P, N / np.linalg.norm(N, axis=1, keepdims=True)
def hen_(C, D):
    """looks along +z. Feathers from the neck back, each row over the next one"""
    r = np.random.default_rng(5); C, D = np.array(C, float), np.array(D, float); pale = C.mean() > .6; f = uni(ell((0, .205, -.01), (.082, .088, .125)), ell((0, .19, .055), (.07, .075, .07)), cap((0, .25, .07), (0, .35, .112), .047, .027), ell((0, .372, .124), (.027, .030, .036)), cap((0, .25, -.1), (0, .31, -.165), .05, .026), k=.04); R_ = (.82, .1, .07); Y = (.85, .6, .2); o = [org(f, (-.14, .06, -.28), (.14, .44, .2), .012, 1100, "smooth", C * .62)]
    vary = lambda n, c: np.tile(c, (n, 1)) * r.uniform(.84, 1.14, (n, 1)); P, N = dotted(f, (-.13, .1, -.24), (.13, .4, .17), .0155, r); neck = np.clip((P[:, 1] - .27) / .08, 0, 1) * (P[:, 2] > -.02); back = np.clip((P[:, 1] - .2) / .06, 0, 1); d = np.stack([0 * neck, -neck * 1.1 - .28 + .5 * back * (P[:, 2] < -.06), -1 + neck * .75], 1); face = (P[:, 1] > .352) & (P[:, 2] > .112); P, N, d, neck = P[~face], N[~face], d[~face], neck[~face]
    n = len(P); c = vary(n, C) * (1 - .20 * np.clip((.16 - P[:, 1]) / .05, 0, 1))[:, None]; c = c * (1 - neck[:, None] * .28 * (0 if pale else 1)) + np.array((.62, .36, .10)) * (neck[:, None] * .28 * (0 if pale else 1)); o.append(feathers(P, N, d, .034 + .008 * neck, .0125 - .0045 * neck, c, .10, .84 if pale else .62))
    for up, L, z, n in ((.0, .150, -.205, 7), (.012, .115, -.185, 6)):  # a tail like a hand of cards, in two tiers
        a = np.linspace(-.42, .42, n); dirs = np.stack([np.sin(a) * .62, np.full(n, .80), -np.cos(a) * .72], 1); o.append(feathers(np.stack([np.sin(a) * .024, .292 + up - np.abs(a) * .03, np.full(n, z + .03)], 1), np.stack([np.sin(a) * .8 + np.sign(a) * .2, np.full(n, .55), np.full(n, .72)], 1), dirs, L * (1 - np.abs(a) * .35), .019, vary(n, D * (.72 if up == 0 else .95)), .16, .8))
    for s in (1, -1):
        W_ = uni(ell((s * .078, .218, .005), (.016, .05, .072)), cap((s * .083, .205, -.02), (s * .083, .175, -.085), .012, .006), k=.02); o.append(org(W_, (s * .083 - .04, .09, -.15), (s * .083 + .04, .29, .1), .009, 200, "smooth", D * .7)); q, k = dotted(W_, (s * .083 - .04, .12, -.10), (s * .083 + .04, .29, .1), .0135, r); a = (k[:, 0] * s > .15) & (q[:, 2] > -.02); q, k = q[a], k[a]; o.append(feathers(q, k, np.stack([0 * q[:, 0], np.full(len(q), -.35), np.full(len(q), -1.0)], 1), .030, .0125, vary(len(q), D * 1.25), .08, .72))
        for x, y0, z0, y1, z1, n, L, w in ((.098, .186, -.030, .128, .000, 7, .098, .0125), (.1005, .222, .000, .150, .030, 7, .062, .0135), (.1000, .246, .020, .178, .052, 7, .042, .0135)):  # long ones at the back, over them two shorter rows
            t = np.linspace(0, 1, n); Q = np.stack([np.full(n, s * x) - s * .010 * np.abs(t - .45) * 2, y0 + (y1 - y0) * t, z0 + (z1 - z0) * t], 1); o.append(feathers(Q, np.stack([np.full(n, s * 1.0), .35 - .5 * t, 0 * t], 1), np.stack([0 * t - s * .12, .12 - .42 * t, -np.ones(n)], 1), L * (1 - .25 * t), w, vary(n, D * (1.12 if L < .08 else .86)), .05, .8))
        o += [org(cap((s * .034, .125, -.005), (s * .036, .02, .0), .0095, .0055), (s * .035 - .02, 0, -.03), (s * .035 + .02, .15, .02), .007, 60, "smooth", Y), org(uni(*[cap((s * .036, .009, .0), (s * .036 + x, .005, z), .0062, .0025) for x, z in ((0, .055), (.024, .044), (-.024, .044), (0, -.028))]), (s * .036 - .04, -.004, -.04), (s * .036 + .04, .02, .07), .005, 130, "smooth", Y)]
        o += [org(sph((s * .0245, .379, .140), .0062), (s * .0245 - .009, .37, .131), (s * .0245 + .009, .388, .149), .003, 60, "dark", (.02, .02, .02)), org(ell((s * .0225, .372, .137), (.007, .015, .017)), (s * .0225 - .012, .35, .115), (s * .0225 + .012, .392, .158), .0045, 90, "smooth", (.74, .16, .11))]
    comb = uni(*[ell((0, y, z), (.006, r, r * .8)) for y, z, r in ((.404, .152, .013), (.416, .137, .018), (.418, .118, .019), (.41, .099, .015))], k=.006); o.append(org(comb, (-.012, .385, .075), (.012, .445, .172), .0055, 150, "smooth", R_))
    o.append(org(uni(*[cap((s * .008, .352, .15), (s * .010, .328, .153), .006, .009) for s in (1, -1)]), (-.025, .31, .135), (.025, .365, .17), .006, 70, "smooth", R_)); o.append(org(cap((0, .369, .152), (0, .36, .19), .012, .0025), (-.02, .34, .13), (.02, .39, .2), .006, 50, "smooth", (.9, .66, .2)))
    return o
# ------------------------------------------------------------------ the still-room
def jar_(p, r, h, c, mat="ember", lid=(.5, .38, .24)):
    x, y, z = p; return [lat([(.001, 0), (r * .92, 0), (r, h * .08), (r, h * .72), (r * .72, h * .86), (r * .72, h)], mat, c, 10, p), lat([(r * .78, h), (r * .78, h * 1.1), (.001, h * 1.12)], "planks", lid, 10, p)]
def flask_(p, r, h, c, mat="ember"): return [lat([(.001, 0), (r * .8, 0), (r, h * .2), (r * .86, h * .42), (r * .3, h * .62), (r * .28, h * .92), (r * .4, h), (.001, h)], mat, c, 9, p), lat([(r * .24, h * .98), (r * .26, h * 1.12), (.001, h * 1.14)], "planks", (.6, .46, .3), 7, p)]
def bunch_(p, s, col, r):
    """hung up by the heels, to dry"""
    n = 34; a = r.uniform(0, 6.283, n); q = r.random(n) ** .7; C = np.stack([np.sin(a) * q * s * .3, -.1 - q * s * 1.15, np.cos(a) * q * s * .3], 1) + np.array(p); k = cards(C, np.stack([np.sin(a), np.full(n, -.4), np.cos(a)], 1), r.uniform(.24, .42, n) * s, "leaf", col, r); k.n = np.repeat(np.array([U([np.sin(b), .3, np.cos(b)]) for b in a]), 4, 0); return [k, bx((p[0], p[1] - .04, p[2]), (.03, .16, .03), "planks", (.7, .6, .42), bev=.0)]
@prop(h=3.4)
def br_still():
    """three walls, half a roof, and forty years of labels. The counter looks along +z"""
    r = RN(231); o = [bx((-3.2 + i * .533, 1.55, -2.6), (.52, 3.1 + .1 * r.random(), .08), "planks", np.array((.5, .4, .3)) * r.uniform(.8, 1.1), (0, 0, r.uniform(-.7, .7)), bev=.01, seed=i) for i in range(13)]
    o += [bx((s * 3.3, 1.2, -1.75), (.08, 2.4, 1.7), "planks", (.42, .34, .26), bev=.01) for s in (1, -1)] + [beam_((s * 3.25, -.2, z), (s * 3.25, y, z), .17, col=DWOOD) for s in (1, -1) for z, y in ((-2.5, 3.2), (.0, 2.5))] + [beam_((-3.5, 2.5, .0), (3.5, 2.5, .0), .16, col=DWOOD), beam_((-3.5, 3.2, -2.5), (3.5, 3.2, -2.5), .16, col=DWOOD)]
    for j in range(6): z0 = .55 - j * .62; y0 = 2.36 + j * .172; o += [bx((-3.65 + i * .56 + .1 * (j % 2), y0 + .03 * r.random(), z0), (.55, .05, .72), "shingle", np.array((.62, .56, .5)) * r.uniform(.75, 1.1), (15.5, r.uniform(-2, 2), 0), bev=.0, seed=i + j * 20) for i in range(14)]
    o += [bx((0, y, -2.36), (6.2, .05, .4), "planks", (.56, .44, .32), bev=.008) for y in (1.55, 2.05, 2.55)]
    G = ((.45, .95, .5), (1, .3, .18), (.4, .8, 1.), (.62, .4, .95), (1, .62, .2), (.72, .85, .3)); D = ((.32, .26, .2), (.24, .3, .24), (.42, .36, .28), (.2, .2, .26), (.5, .46, .4))
    for y in (1.58, 2.08, 2.58):
        x = -2.9
        while x < 2.9:
            w = r.uniform(.07, .13); h = r.uniform(.17, .34); lit = r.random() < .2; c = np.array(G[r.integers(6)]) * .42 if lit else np.array(D[r.integers(5)]) * r.uniform(.8, 1.2)
            o += (jar_ if r.random() < .6 else flask_)((x + w, y, -2.36 + r.uniform(-.06, .06)), w, h, c, "ember" if lit else "marble"); x += w * 2 + r.uniform(.03, .16) + (.3 if r.random() < .12 else 0)
    o += [bx((0, .92, -.95), (5.4, .09, .75), "planks", (.6, .47, .34), bev=.015)] + [bx((x, .45, z), (.13, .9, .13), "planks", DWOOD, bev=.01) for x in (-2.55, 0, 2.55) for z in (-1.22, -.68)] + [bx((0, .3, -.95), (5.2, .05, .6), "planks", (.45, .36, .28), bev=.01)]
    o += [lat([(.001, 0), (.13, 0), (.1, .06), (.17, .2), (.19, .3), (.165, .3), (.13, .14), (.001, .1)], "stone", (.62, .62, .64), 14, (-.55, .96, -.9)), org(cap((-.55, 1.1, -.9), (-.38, 1.44, -.82), .045, .03), (-.65, 1.0, -1.0), (-.28, 1.52, -.7), .022, 90, "bone", (.8, .74, .6))]
    o += jar_((-1.5, .96, -1.0), .15, .34, (.4, .3, .2), "marble") + flask_((-1.12, .96, -.8), .12, .36, (.14, .42, .2)) + flask_((.62, .96, -1.1), .1, .3, (.45, .12, .06)) + jar_((2.45, .96, -1.05), .16, .3, (.24, .3, .24), "marble") + [bx((-2.1, 1.0, -.86), (.5, .05, .36), "cloth", (.7, .64, .5), (0, 12, 0), bev=.01), bx((-2.1, 1.05, -.86), (.46, .05, .33), "cloth", (.76, .7, .56), (0, 8, 0), bev=.01), bx((.05, .98, -.72), (.5, .02, .3), "planks", (.72, .58, .4), (0, -8, 0), bev=.006)]
    o += [bx((1.75, 1.07, -.72), (.5, .22, .42), "planks", (.4, .3, .22), bev=.02)] + jar_((-2.2, .33, -.95), .2, .42, (.3, .27, .22), "marble") + jar_((-1.6, .33, -.9), .17, .36, (.24, .2, .2), "marble") + jar_((1.2, .33, -.95), .22, .4, (.36, .3, .22), "marble") + small_skull_at((.55, .46, -.9), 1.25)
    L = ((.36, .44, .26), (.5, .42, .24), (.42, .3, .46), (.6, .26, .2), (.3, .4, .34))
    for i in range(11): o += bunch_((-2.95 + i * .59, 2.44, .0 if i % 2 else -.06), r.uniform(.34, .5), L[i % 5], r)
    return o
def small_skull_at(p, k): return [small_skull(np.array(p), k, "Hips", .3)]
@prop(circles=((0, 0, .95),), h=1.5)
def br_pot():
    """it has been used for soup, for lye, and once for a boat"""
    r = RN(232); I_ = (.13, .13, .145); o = [lat([(.001, .42), (.4, .45), (.72, .62), (.88, .92), (.86, 1.22), (.76, 1.36), (.88, 1.44), (.9, 1.5), (.82, 1.5), (.72, 1.38), (.72, 1.28)], "iron", I_, 30), lat([(.74, 1.3), (.001, 1.315)], "soul", (.3, .8, .55), 28), lat([(.885, .98), (.905, 1.0), (.885, 1.02)], "iron", (.2, .2, .22), 30)]
    for i in range(3): a = i * 2.094 + .5; o.append(tusk([(np.sin(a) * .95, -.05, np.cos(a) * .95), (np.sin(a) * .85, .3, np.cos(a) * .85), (np.sin(a) * .66, .66, np.cos(a) * .66)], .1, I_, 80)); o[-1].mat = "iron"
    for s in (1, -1): T_ = np.linspace(0, np.pi, 9); Q = [(s * (.9 + np.sin(a) * .16), 1.24 - np.cos(a) * .13, 0) for a in T_]; o.append(org(path(Q, [.028] * 9), (min(q[0] for q in Q) - .05, 1.05, -.05), (max(q[0] for q in Q) + .05, 1.43, .05), .016, 160, "iron", (.2, .2, .22)))
    for i in range(7): a = i / 7 * 6.283 + r.uniform(-.2, .2); q = r.uniform(.45, .8); o.append(org(noise(cap((np.sin(a) * q, .1, np.cos(a) * q), (-np.sin(a) * .1, .22 + .03 * i, -np.cos(a) * .1), .075, .06), .012, 14, i), (-1.0, -.05, -1.0), (1.0, .6, 1.0), .045, 90, "bark", (.16, .12, .1)))
    for i in range(12): a = i / 12 * 6.283 + r.uniform(-.1, .1); c = (np.sin(a) * 1.12, .07, np.cos(a) * 1.12); o.append(org(noise(ell(c, (.19, .14, .16)), .035, 9, i), np.array(c) - .28, np.array(c) + .28, .07, 60, "rock", (.5, .5, .52)))
    o += [org(cap((-.35, 1.32, .1), (-1.0, 2.05, .42), .035, .03), (-1.1, 1.2, 0), (-.25, 2.15, .55), .025, 100, "planks", (.6, .46, .32)), bx((0, .1, 0), (1.0, .06, 1.0), "ember", (1.0, .3, .06), (0, 20, 0), bev=.02)]
    return o
@prop(h=.8)
def br_jar():
    """Mistress Annet Gall. She would like it noted that she was right about the well"""
    o = [lat([(.24, 0), (.25, .03), (.24, .06), (.21, .07), (.001, .07)], "gold", (.62, .46, .2), 24), lat([(.215, .52), (.235, .53), (.235, .57), (.16, .6), (.05, .62), (.05, .66), (.001, .67)], "gold", (.62, .46, .2), 24)] + [bx((np.sin(a) * .222, .3, np.cos(a) * .222), (.018, .48, .012), "gold", (.55, .4, .18), (0, np.degrees(a), 0), bev=.0) for a in np.arange(4) * np.pi / 2 + np.pi / 4]
    o.append(lat([(.205, .07), (.205, .085), (.001, .1)], "kept", (.12, .3, .16), 24))
    import characters as C
    C.CARVED = True; b, J, ps = C.CAST["granny"](); C.CARVED = False; H = K.headc(J)
    for p in ps:
        k = p.v[p.t].mean(1)[:, 1] > H[1] - .125
        if not k.any() or p.mat in ("hair", "cloth"): continue
        i = np.unique(p.t[k]); v, t = K.compact(p.v, p.t[k]); v = (v - H) * 1.32 + [0, .315, .0]; n = np.hypot(v[:, 0], v[:, 2]); v[:, [0, 2]] *= np.minimum(1, .19 / np.maximum(n, 1e-6))[:, None]; q = sh(v, t, "soul" if p.mat in ("soul", "holy") else "kept", (1, 1, 1), False); q.c = np.clip(np.array(p.c)[i] * (.6, .74, .56), 0, 1); o.append(q)
    HR = (.36, .2, .12); cap_ = noise(ell((0, .345, -.022), (.114, .12, .138)), .005, 60); o.append(org(lambda q: np.maximum(cap_(q), np.minimum(q[..., 2] - .015, .388 + np.abs(q[..., 0]) * -.35 - q[..., 1])), (-.15, .17, -.19), (.15, .5, .15), .009, 900, "kept", HR))
    for s in (1, -1): Q = [(s * .098, .36, .02), (s * .118, .28, .012), (s * .108, .19, .03), (s * .135, .11, .01)]; o.append(org(noise(path(Q, [.024, .021, .015, .005]), .004, 60, 3 + s), (min(s * .06, s * .17), .09, -.05), (max(s * .06, s * .17), .4, .08), .01, 160, "kept", HR))
    return o + [org(noise(sph((.015, .472, -.055), .042), .005, 60), (-.05, .41, -.12), (.08, .53, .01), .011, 160, "kept", HR)]
@prop(h=.4)
def br_bed():
    """the right size for a person, because that is what it was going to be"""
    r = RN(233); o = [org(noise(ell((0, .02, 0), (.5, .19, .92)), .03, 9), (-.62, -.12, -1.05), (.62, .32, 1.05), .07, 420, "dirt", (.3, .23, .18))]
    for i in range(18): a = i / 18 * 6.283; c = (np.sin(a) * .56, .05, np.cos(a) * 1.0); o.append(org(noise(ell(c, (.11, .1, .11)), .02, 14, i), np.array(c) - .17, np.array(c) + .17, .05, 44, "bone" if i % 5 == 0 else "rock", (.8, .74, .62) if i % 5 == 0 else np.array((.52, .52, .54)) * r.uniform(.8, 1.1)))
    return o + [bx((0, .32, -1.08), (.34, .5, .05), "planks", (.55, .44, .32), (-6, 4, 3), bev=.02), bx((0, .4, -1.05), (.22, .03, .01), "planks", (.2, .15, .12), (-6, 4, 3), bev=.0), bx((0, .33, -1.05), (.16, .03, .01), "planks", (.2, .15, .12), (-6, 4, 3), bev=.0)]
# ------------------------------------------------------------------ Old Marigold: her bones, the places they are kept, and what goes up into the sky after her
MARI = [(.98, .56, .08), (1.0, .68, .14), (.94, .42, .06)]
def _part(k):
    import pickle, os
    L = pickle.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../build/wyrm_parts.pkl"), "rb")); q = [x for x in L if x[0] == k]; V = np.concatenate([x[1] for x in q]); lo, hi = V.min(0), V.max(0); c = np.array([(lo[0] + hi[0]) / 2, lo[1], (lo[2] + hi[2]) / 2]); return [sh(v - c, t, "bone" if m != "soul" else "bone", col, False) for _, v, t, m, col in q]
def flowers__(r, n, w, d, y=0.0, k=1.0):
    """marigolds, without their stalks, laid where they lie"""
    b = Bunch(int(r.integers(9999)))
    for i in range(n): x, z = r.uniform(-w, w), r.uniform(-d, d); b.head((x, y + r.uniform(.012, .07), z), (r.normal() * .35, 1, r.normal() * .35), .092 * k * r.uniform(.8, 1.2), "marigold", np.array(MARI[r.integers(3)]) * r.uniform(.88, 1.08))
    return [b.piece()]
@prop(h=.8)
def wy_claws(): return _part("claws")
@prop(h=.8)
def wy_tail(): return _part("tail")
@prop(h=.8)
def wy_wingl(): return _part("wingL")
@prop(h=.8)
def wy_wingr(): return _part("wingR")
@prop(h=1.6)
def wy_ribs(): return _part("ribs")
@prop(h=1.4)
def wy_skull(): return _part("skull")
@prop((0, -1.5, 3.0, 1.9, 0), (-2.75, .9, .5, .9, 0), (2.75, .9, .5, .9, 0), h=5)
def wy_door():
    """a small stone porch with a dragon asleep along the top of it. People have left flowers"""
    r = RN(501); S = np.array(STONE); o = [bx((s * 2.75, 1.7, .1), (.95, 3.5, 2.0), "stone", S * .8, bev=.07, jit=.02, seed=s + 3) for s in (1, -1)] + [bx((0, 1.9, -1.7), (6.2, 4.0, 3.2), "stone", S * .62, bev=.1, jit=.03, seed=8), bx((0, 3.75, .1), (6.7, .6, 2.4), "stone", S * .86, bev=.06, jit=.015, seed=9), bx((0, .1, 1.3), (5.2, .24, 1.2), "slab", S * .8, bev=.04), bx((0, .24, .5), (4.6, .24, .9), "slab", S * .76, bev=.04), bx((0, 1.7, -.06), (4.5, 3.4, .1), "void", (.01, .01, .012), bev=.0)]
    back = [(-2.9, 4.35, .3), (-1.7, 4.5, .1), (-.4, 4.62, -.05), (.9, 4.6, 0), (2.0, 4.42, .25), (2.75, 4.3, .75)]; o.append(org(noise(path(back, [.1, .24, .42, .4, .24, .19]), .02, 9), (-3.3, 3.8, -.8), (3.4, 5.4, 1.4), .07, 1100, "stone", S * .95)); o.append(org(uni(ell((2.75, 4.28, 1.1), (.24, .2, .42)), path([(2.6, 4.42, .8), (2.45, 4.62, .45), (2.35, 4.6, .15)], [.07, .05, .01]), path([(2.95, 4.42, .8), (3.1, 4.62, .45), (3.1, 4.6, .15)], [.07, .05, .01]), k=.05), (2.1, 3.9, -.1), (3.4, 4.9, 1.7), .05, 420, "stone", S * .95))
    for i, x in enumerate((-1.1, -.2, .6)): o.append(sh(*K.solid(np.array([(x, 4.9, .2), (x + .5, 5.0, -.1), (x + .25, 4.55, 1.05), (x + .75, 4.5, .85)]), np.array([[0, 1, 3], [0, 3, 2]]), .05), "stone", S * .9))
    o += [q for x, z in ((-1.9, 1.6), (1.9, 1.7), (0, 2.0)) for q in rot_all(flowers__(r, 16, .5, .3), 0, (x, .2, z))]
    for i in range(23): t = i / 22; x = -2.2 + 4.4 * t; y = 3.42 - .5 * np.sin(t * np.pi); o += rot_all(flowers__(r, 2, .06, .05), 0, (x, y, 1.22))
    r_ = RN(61); return o + [p for x, z, h in ((-1.55, 1.2, .26), (-1.35, 1.4, .17), (1.5, 1.25, .3), (1.3, 1.5, .14)) for p in candle_(x, z, h, .062, r_, True, .23)]
@prop(h=.1)
def wy_pit():
    """a hole with sides, and something at the bottom that was not careful"""
    r = RN(502); o = []
    for k in range(4): o += rot_all([pb((x, -1.0 - j * 1.35, -3.0 + r.uniform(-.02, .06)), (1.46, 1.3, .5), "stone", np.array(DST) * max(.12, .85 - j * .17) * r.uniform(.85, 1.1)) for j in range(6) for x in (-2.25, -.75, .75, 2.25)] + [pb((0, -.17, -2.86), (6, .34, .34), "slab", np.array(DSL) * .9)], k * 90)
    return o + [pb((0, -8.6, 0), (6, .3, 6), "slab", (.05, .05, .055))] + [beam_((r.uniform(-2, 2), -8.4, r.uniform(-2, 2)), (r.uniform(-2.4, 2.4), -6.6 + r.uniform(-.6, .8), r.uniform(-2.4, 2.4)), .07, "bone", (.36, .33, .27)) for _ in range(9)]
@prop(h=.1)
def wy_slag():
    """the same, with what they poured away in it"""
    r = RN(503); o = []
    for k in range(4): o += rot_all([pb((x, -.55 - j * .8, -3.0), (1.46, .78, .5), "stone", np.array((.2, .16, .15)) * (1.1 + j * .5)) for j in range(2) for x in (-2.25, -.75, .75, 2.25)] + [pb((0, -.17, -2.86), (6, .34, .34), "slab", (.17, .14, .14))], k * 90)
    return o + [pb((0, -1.6, 0), (6, .3, 6), "ember", (1.0, .34, .06))] + [org(noise(ell((r.uniform(-2.2, 2.2), -1.42, r.uniform(-2.2, 2.2)), (r.uniform(.4, .9), .1, r.uniform(.3, .8))), .05, 5, i), (-3, -1.7, -3), (3, -1.1, 3), .14, 60, "rock", (.12, .09, .09)) for i in range(7)]
@prop(h=6)
def wy_bars():
    o = [lat([(.045, 0), (.045, 5.3), (.001, 5.3)], "iron", IRONC, 6, (x, 0, 0)) for x in np.arange(-2.2, 2.21, .4)]
    return o + [bx((0, y, 0), (4.9, .12, .1), "iron", IRONC, bev=.01) for y in (.35, 1.9, 3.5)] + [bx((0, 1.9, .07), (.34, .5, .08), "iron", np.array(IRONC) * 1.5, bev=.02)]
@prop(h=6)
def wy_pane():
    """one sheet of old glass, as tall as the arch, with a saint in it who has a finger to her lips"""
    r = RN(504); o = [bx((0, 2.55, 0), (4.7, 5.1, .07), "ice", (.55, .75, .95), bev=.01)] + [bx((x, 2.55, 0), (.05, 5.1, .11), "iron", IRONC, bev=.005) for x in (-2.3, -.8, .8, 2.3)] + [bx((0, y, 0), (4.7, .05, .11), "iron", IRONC, bev=.005) for y in (.05, 1.7, 3.4, 5.05)]
    return o + [bx((0, 2.0, .06), (.7, 2.4, .02), "holy", (.6, .75, 1.0), bev=.0, taper=.7), org(ell((0, 3.55, .06), (.24, .3, .03)), (-.35, 3.1, 0), (.35, 4.0, .12), .05, 90, "holy", (.8, .85, 1.0))]
@prop(h=6)
def wy_weak():
    """somebody bricked it up in a hurry"""
    r = RN(505); o = []; y = 0.0; j = 0
    while y < 5.2:
        h = r.uniform(.42, .56); x = -2.45 + (j % 2) * .3
        while x < 2.4: w = r.uniform(.6, 1.0); w = min(w, 2.45 - x); o.append(pb((x + w / 2, y + h / 2, r.uniform(-.09, .09)), (w - .05, h - .05, .62), "stone", np.array((.62, .5, .42)) * r.uniform(.7, 1.05), (r.normal() * 1.2, r.normal() * 2, r.normal() * 1.4))); x += w
        y += h; j += 1
    return o + [beam_((-.2, .4, .36), (.35, 1.9, .36), .05, "void", (.01, .01, .01)), beam_((.35, 1.9, .36), (-.15, 3.2, .36), .06, "void", (.01, .01, .01)), beam_((-.15, 3.2, .36), (.6, 4.4, .36), .04, "void", (.01, .01, .01)), beam_((.35, 1.9, .36), (1.2, 2.4, .36), .04, "void", (.01, .01, .01))]
@prop(h=.3)
def wy_bridge(): return [bx((r_ * .62, 0, 0), (.56, .16, 6.7), "planks", np.array(WOOD) * (.62 + .1 * (i % 2)), bev=.02, jit=.012, seed=i) for i, r_ in enumerate((-2, -1, 0, 1, 2))] + [bx((0, -.13, z), (3.3, .14, .26), "planks", DWOOD, bev=.02) for z in (-2.7, 0, 2.7)] + [bx((s * 1.3, .1, 3.1), (.14, .1, .3), "iron", IRONC, bev=.01) for s in (1, -1)]
@prop(h=.1)
def wy_rope():
    """what is holding it up"""
    return rope((0, 0, 0), (0, 5.0, 0), .05) + [org(lambda p: np.hypot(np.hypot(p[..., 0], p[..., 1] + .3) - .28, p[..., 2]) - .06, (-.45, -.75, -.12), (.45, .15, .12), .045, 260, "gold", GOLD), org(ell((0, -.3, 0), (.14, .14, .05)), (-.2, -.5, -.1), (.2, -.1, .1), .04, 70, "cloth", MARI[0])]
@prop(h=.1)
def wy_ring():
    """an iron wheel of candles, and it is a good deal heavier than it looks"""
    o = [org(lambda p: np.hypot(np.hypot(p[..., 0], p[..., 2]) - 1.35, p[..., 1]) - .085, (-1.6, -.2, -1.6), (1.6, .2, 1.6), .085, 420, "iron", IRONC)] + [beam_((np.sin(a) * 1.35, 0, np.cos(a) * 1.35), (0, 1.3, 0), .035, "iron", IRONC) for a in np.arange(4) * np.pi / 2] + [bx((0, 0, 0), (2.7, .07, .07), "iron", IRONC, bev=.01), bx((0, 0, 0), (.07, .07, 2.7), "iron", IRONC, bev=.01)]
    for i in range(10): a = i * .628; x, z = np.sin(a) * 1.35, np.cos(a) * 1.35; o += candle_(x, z, .26, .040, RN(80 + i), True, .05)
    return o
@prop(circles=((0, 0, .5),), h=3)
def wy_bell():
    """it rings by itself, when anybody like you comes near, and then you wish it had not"""
    return [bx((0, .12, 0), (.9, .24, .9), "stone", np.array(DST) * 1.2, bev=.04)] + [bx((s * .42, 1.3, 0), (.09, 2.3, .09), "gold", GOLD, bev=.01) for s in (1, -1)] + [bx((0, 2.42, 0), (1.05, .1, .12), "gold", GOLD, bev=.01), lat([(.001, 2.3), (.1, 2.28), (.17, 2.1), (.2, 1.75), (.32, 1.5), (.3, 1.48), (.17, 1.72), (.001, 1.9)], "holy", (1, .84, .5), 16), org(sph((0, 1.5, 0), .07), (-.1, 1.4, -.1), (.1, 1.6, .1), .04, 50, "gold", GOLD)]
@prop((0, 0, 1.7, 1.1, 0), h=1.1)
def wy_plinth():
    r = RN(506); return [bx((0, .2, 0), (3.6, .4, 2.4), "marble", np.array(WHITE) * .72, bev=.05), bx((0, .62, 0), (3.1, .5, 1.9), "marble", np.array(WHITE) * .8, bev=.05), bx((0, .93, 0), (3.4, .14, 2.2), "marble", np.array(WHITE) * .9, bev=.03)] + flowers__(r, 54, 1.6, 1.0, 1.0) + flowers__(r, 30, 2.1, 1.5, .0) + [p for x, z, h in ((-1.5, .8, .3), (1.5, .85, .22), (-1.55, -.7, .2), (1.5, -.8, .34)) for p in candle_(x, z, h, .052, r, True, 1.0)]
@prop(h=.3)
def wy_flowers(): return flowers__(RN(507), 46, .9, .9)
@prop(circles=((0, 0, .75),), h=5)
def wy_pin():
    """an iron post, as thick as a man, holding a mould shut"""
    return [lat([(.7, 0), (.7, .3), (.42, .5), (.4, 4.2), (.62, 4.4), (.62, 4.9), (.001, 4.9)], "iron", np.array(IRONC) * 1.2, 9, flat=True), bx((0, 2.6, 0), (1.3, .5, .5), "iron", IRONC, bev=.04), bx((0, 1.3, 0), (.5, .4, 1.3), "iron", IRONC, bev=.04)] + [pb((0, 2.0, .41), (.1, 1.4, .02), "ember", (1, .4, .1))]
@prop((0, 0, 3.6, 2.2, 0), h=4)
def wy_mould():
    """they were going to cast her a new set, in iron, so that the old ones could rest"""
    r = RN(508); return [bx((0, .5, 0), (7.4, 1.0, 4.6), "iron", (.2, .19, .2), bev=.1), bx((-3.4, 1.9, 0), (.5, 2.0, 4.6), "iron", (.22, .21, .22), bev=.06), bx((3.4, 1.9, 0), (.5, 2.0, 4.6), "iron", (.22, .21, .22), bev=.06), bx((0, 1.9, -2.1), (7.0, 2.0, .4), "iron", (.2, .19, .2), bev=.06)] + [bx((x, 3.0, 0), (.3, .26, 4.8), "iron", IRONC, bev=.03) for x in (-2, 0, 2)] + [pb((r.uniform(-3, 3), 1.03, r.uniform(-1.6, 1.8)), (r.uniform(.3, 1.1), .04, r.uniform(.2, .7)), "ember", (1, .4, .1)) for _ in range(9)]
@prop(circles=((0, 0, 1.9),), h=3.0)
def wy_post():
    """a platform, a turntable, and somebody looking up"""
    o = [beam_((s * 1.7, 0, z * 1.7), (s * 1.35, 2.5, z * 1.35), .2, col=np.array(WOOD) * .7) for s in (1, -1) for z in (1, -1)] + [bx((i * .5, 2.6, 0), (.48, .12, 3.3), "planks", np.array(WOOD) * (.72 + .08 * (i % 2)), bev=.015, jit=.01, seed=i + 9) for i in range(-3, 4)] + [beam_((s * 1.6, .7, 1.6), (s * 1.4, 2.2, -1.4), .1, col=DWOOD) for s in (1, -1)] + [beam_((-1.5, .7, z * 1.6), (1.4, 2.2, z * 1.4), .1, col=DWOOD) for z in (1, -1)]
    o += [bx((x, 3.1, z), (.08, .95, .08), "planks", DWOOD) for x in (-1.65, 1.65) for z in (-1.6, 1.6)] + [bx((0, 3.5, s * 1.6), (3.4, .07, .06), "planks", DWOOD) for s in (1, -1)] + [bx((1.9, .8 + i * .42, 0), (.06, .05, .62), "planks", WOOD) for i in range(5)] + [bx((1.95, 1.5, s * .3), (.07, 3.0, .07), "planks", DWOOD, (0, 0, 4)) for s in (1, -1)]
    return o + [bx((-1.6, 4.8, -1.6), (.08, 3.4, .08), "planks", DWOOD), sh(*K.solid(np.array([(-1.6 + i * .32, 6.3 - .1 * np.sin(i) - j * .75, -1.6 + .09 * np.sin(i * 1.7)) for i in range(6) for j in range(2)]), K.quads(K.grid(6, 2, False)), .02), "banner", MARI[0]), lat([(.7, 2.66), (.7, 2.78), (.2, 2.8), (.2, 3.0), (.001, 3.0)], "iron", IRONC, 14)]
def _bag(R_, H_, y0, cols, n=16, seed=0):
    """gores of silk, alternate colours, with a mouth at the bottom"""
    o = []; pr = [(0.0, .16), (.08, .3), (.2, .55), (.36, .84), (.52, .98), (.66, 1.0), (.8, .9), (.9, .68), (.97, .36), (1.0, .02)]
    for g_ in range(n):
        a0, a1 = g_ * 2 * np.pi / n, (g_ + 1) * 2 * np.pi / n; V = []
        for t, r_ in pr:
            for k in range(4): a = a0 + (a1 - a0) * k / 3; rr = R_ * r_ * (1 + .045 * np.sin(k / 3 * np.pi)); V.append((np.sin(a) * rr, y0 + t * H_, np.cos(a) * rr))
        T = K.quads(K.grid(len(pr), 4, False)); p = sh(np.array(V), T, "cloth", cols[g_ % len(cols)], False); o.append(fixn(p, (0, y0 + H_ * .5, 0)))
    return o
def _basket(w, d, y=0.0):
    r = RN(511); o = [bx((0, y + .08, 0), (w, .14, d), "planks", DWOOD, bev=.02)]
    for s in (1, -1):
        for i in range(5): o += [bx((0, y + .25 + i * .2, s * d / 2), (w, .17, .09), "thatch", np.array((.72, .52, .3)) * (.85 + .1 * (i % 2)), bev=.03), bx((s * w / 2, y + .25 + i * .2, 0), (.09, .17, d), "thatch", np.array((.72, .52, .3)) * (.95 - .1 * (i % 2)), bev=.03)]
        o += [bx((0, y + 1.25, s * d / 2), (w + .14, .1, .16), "leather", (.4, .24, .14), bev=.03), bx((s * w / 2, y + 1.25, 0), (.16, .1, d + .14), "leather", (.4, .24, .14), bev=.03)]
    return o + [org(noise(ell((sx * (w / 2 + .12), y + .5, sz * d * .3), (.15, .24, .15)), .015, 9), (sx * (w / 2 + .12) - .25, y + .15, sz * d * .3 - .25), (sx * (w / 2 + .12) + .25, y + .85, sz * d * .3 + .25), .07, 70, "cloth", (.62, .54, .4)) for sx in (1, -1) for sz in (1, -1)]
@prop(h=1)
def wy_balloon():
    """the College built six of them to look at the weather with"""
    o = _basket(1.9, 1.5) + _bag(4.6, 10.4, 4.0, [(.93, .86, .7), (.95, .56, .16)])
    for a in np.arange(8) * np.pi / 4: o += [beam_((np.sign(np.sin(a + .39)) * .9, 1.28, np.sign(np.cos(a + .39)) * .7), (np.sin(a) * .8, 4.0, np.cos(a) * .8), .025, "leather", (.5, .4, .26))]
    return o + [lat([(.24, 2.2), (.3, 2.3), (.26, 2.7), (.001, 2.7)], "iron", IRONC, 10), pb((0, 2.95, 0), (.14, .6, .14), "ember", (1, .6, .2), (0, 45, 0))] + rot_all([bx((0, 11.4, 4.72), (2.2, 2.2, .05), "cloth", (.98, .9, .6), bev=.0)], 0)
@prop(h=1)
def wy_second():
    """the Second Wind. There was a first one"""
    o = _basket(4.4, 2.2) + _bag(7.6, 17.0, 6.6, [(.36, .14, .12), (.95, .78, .36), (.36, .14, .12), (.93, .88, .76)], 20)
    for a in np.arange(12) * np.pi / 6: o += [beam_((np.sign(np.sin(a + .2)) * 2.15 * (1 if abs(np.sin(a + .2)) > .3 else .4), 1.28, np.sign(np.cos(a + .2)) * 1.05), (np.sin(a) * 1.3, 6.6, np.cos(a) * 1.3), .035, "leather", (.5, .4, .26))]
    o += [lat([(.34, 2.8), (.42, 2.95), (.36, 3.5), (.001, 3.5)], "iron", IRONC, 10, (x, 0, 0)) for x in (-1.1, 1.1)] + [pb((x, 3.9, 0), (.2, .8, .2), "ember", (1, .6, .2), (0, 45, 0)) for x in (-1.1, 1.1)]
    o += [beam_((s * 2.3, .9, 0), (s * 4.6, 1.5, 0), .1, col=WOOD) for s in (1, -1)] + [sh(*K.solid(np.array([(s * (2.5 + i * .45), 1.05 + i * .13 - j * (.9 - .1 * i), .06 * np.sin(i)) for i in range(5) for j in range(2)]), K.quads(K.grid(5, 2, False)), .02), "banner", MARI[1]) for s in (1, -1)]
    return o + [org(uni(path([(0, .5, 1.1), (0, .9, 1.9), (0, 1.5, 2.3)], [.16, .13, .09]), ell((0, 1.7, 2.45), (.16, .16, .26)), k=.08), (-.4, .2, .9), (.4, 2.1, 2.9), .06, 260, "gold", GOLD)]
CUTS = "CUTS" in os.environ  # write only what fine() below has something to do on
SCALE = {"stone": .33, "marble": .22, "plaster": .3, "planks": .55, "shingle": .4, "thatch": .5, "bark": .6, "rock": .22, "dirt": .5, "slab": .5, "hay": .8}
def first_(p):
    """for each corner, the first one that stands in the same place: faces that do not share their corners still share the shade there"""
    if not getattr(p, "apart", False): return np.arange(len(p.v))
    _, a, b = np.unique(np.round(p.v, 5), axis=0, return_index=True, return_inverse=True); return a[b.ravel()]
def fine(ps, reach):
    """the shade in the corners is worked out at the corners of things only. On a wall, those are under the eaves and against the ground,
    and the whole wall came out as dark as they are. So: wherever the middle of an edge ought to look different from its ends, cut it there"""
    import bpy
    from mathutils.bvhtree import BVHTree
    from mathutils import Vector
    solid = [p for p in ps if p.mat not in ("leaf", "needle", "needle_snow", "fire", "pool", "fall")]; cut = 0; o = 0; T = []
    if not solid: return 0
    V = np.concatenate([p.v for p in solid])
    for p in solid: T.append(p.t + o); o += len(p.v)
    bv = BVHTree.FromPolygons(V.tolist(), np.concatenate(T).tolist()); D = np.random.default_rng(0).normal(size=(16, 3)); D /= np.linalg.norm(D, axis=1, keepdims=True)
    def look(P, N):
        out = np.zeros(len(P))
        for i in range(len(P)):
            q = Vector(P[i] + N[i] * .004); s = 0
            for d in D:
                h = bv.ray_cast(q, Vector(d + N[i] * 1.02), reach)
                if h[0] is not None: s += 1 - h[3] / reach
            out[i] = s / 16
        return np.clip(1 - out * 1.25, .12, 1)
    unit = lambda n: n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    for p in solid:
        if not getattr(p, "flat", False) or hasattr(p, "win") or p.mat in ("lit", "glass", "holy", "soul", "ember", "day", "ice", "cloth", "banner", "rock", "bark"): continue
        for turn in range(8):
            wide = np.linalg.norm(np.cross(p.v[p.t[:, 1]] - p.v[p.t[:, 0]], p.v[p.t[:, 2]] - p.v[p.t[:, 0]]), axis=1)
            if turn == 0 and wide.max() < .7: break  # beams are thin, and may stay as they are
            big = p.t[wide > .25]  # but on a wall every piece counts: a long sliver with two dark ends is a dark streak
            E = np.sort(np.concatenate([big[:, [0, 1]], big[:, [1, 2]], big[:, [2, 0]]]), 1); E = np.unique(E, axis=0); L = np.linalg.norm(p.v[E[:, 0]] - p.v[E[:, 1]], axis=1)
            if turn == 0 and L.max() < 1.6: break
            E = E[L > .9]
            if len(E) == 0: break
            k1 = first_(p); N = unit(normals(p.v, k1[p.t]))[k1]; used = np.unique(E); A = np.ones(len(p.v)); A[used] = look(p.v[used], N[used]); go = np.zeros(len(E), bool); far = L[L > .9] > 2.2
            for g in (.5, .25, .75, .125, .375, .625, .875):  # the middle of a long wall may be as dark as its ends, and the rest of it not
                k = ~go & (far | (g == .5)) & ((L[L > .9] > 6) | (g * 4 % 1 == 0)); e = E[k]
                if len(e): go[np.where(k)[0]] = np.abs(look(p.v[e[:, 0]] * (1 - g) + p.v[e[:, 1]] * g, unit(N[e[:, 0]] + N[e[:, 1]])) - A[e[:, 0]] * (1 - g) - A[e[:, 1]] * g) > .17
            mid = p.t[wide > 1.0]  # and a gable is in the dark all along its edges, while the middle of it is out in the open
            if len(mid):
                P_ = p.v[mid]; off = np.abs(look(P_.mean(1), unit(N[mid].mean(1))) - A[mid].mean(1)) > .17; at = {(int(x), int(y)): i for i, (x, y) in enumerate(E)}
                for t in mid[off]: x, y = max(((t[0], t[1]), (t[1], t[2]), (t[2], t[0])), key=lambda q: np.linalg.norm(p.v[q[0]] - p.v[q[1]])); i = at.get((int(min(x, y)), int(max(x, y)))); go[i if i is not None else 0] |= i is not None
            E = E[go]
            if len(E) == 0: break
            k = {(int(a), int(b)): len(p.v) + i for i, (a, b) in enumerate(E)}
            for at_ in ("v", "c", "uv", "n", "uvb"):
                q = getattr(p, at_, None)
                if q is not None and len(q) == len(N): setattr(p, at_, np.concatenate([q, (np.asarray(q)[E[:, 0]] + np.asarray(q)[E[:, 1]]) / 2]))
            out = []
            for a, b, c in p.t.tolist():
                m = [k.get((min(x, y), max(x, y))) for x, y in ((a, b), (b, c), (c, a))]; n = sum(x is not None for x in m)
                if n == 0: out.append((a, b, c)); continue
                if n == 3: out += [(a, m[0], m[2]), (m[0], b, m[1]), (m[2], m[1], c), (m[0], m[1], m[2])]; continue
                while m[0] is None or (n == 2 and m[1] is None): a, b, c = b, c, a; m = m[1:] + m[:1]
                out += [(a, m[0], c), (m[0], b, c)] if n == 1 else [(m[0], b, m[1]), (a, m[0], m[1]), (a, m[1], c)]
            p.t = np.array(out); cut += len(E)
    return cut
# ---- what makes one cellar different from the next: underfoot, in the corners, and from the beam
def rug_(ground, border, mark, other):
    """woven, so everything on it goes in steps. Worn through in the middle, and somebody has caught a foot in the corner of it"""
    r = RN(441); w, h, q = 34, 22, .1; V, C = [], []
    def at(x, z): k = max(0.0, (x - 1.28) / .42 + (z - .72) / .38 - .75); y = .012 + .006 * np.sin(x * 5 + z * 3) + .004 * np.sin(z * 9) + .085 * k ** 1.6; return [x - .10 * k ** 1.8, y, z - .09 * k ** 1.8]
    for i in range(w):
        for j in range(h):
            x, z = (i + .5 - w / 2) * q, (j + .5 - h / 2) * q; e = min(i, w - 1 - i, j, h - 1 - j); u = (i % 11) - 5 if 0 <= i < 33 else 6; d = abs(u) + abs(j + .5 - h / 2) * 1.0; c = ground
            if e in (0, 3): c = border
            elif e in (1, 2): c = mark if ((i + j) // 2) % 3 else other
            elif d < 1.6: c = other
            elif d < 3.6: c = border
            elif d < 4.6: c = mark
            elif 6.4 < d < 7.4: c = other
            wear = 1 - .34 * np.exp(-((x - .3) ** 2 + (z + .1) ** 2 * 2) / .5); b = len(V); V += [at(x - q / 2, z - q / 2), at(x + q / 2, z - q / 2), at(x + q / 2, z + q / 2), at(x - q / 2, z + q / 2)]; C += [np.clip(np.array(c) * wear * r.uniform(.9, 1.08) + (1 - wear) * np.array((.22, .19, .16)), 0, 1)] * 4
    T = [[b + k for k in t] for b in range(0, len(V), 4) for t in ((0, 2, 1), (0, 3, 2))]; p = two(sh(np.array(V), np.array(T), "cloth", (1, 1, 1), False)); p.c = np.concatenate([np.array(C)] * 2); o = [p]
    for s_ in (1, -1):
        for i in range(28): z = -1.07 + i * .079; a, b = np.array(at(s_ * 1.7, z)), np.array(at(s_ * 1.7, z)) + [s_ * r.uniform(.09, .13), -.004, r.uniform(-.02, .02)]; n = np.array([0, 0, .009]); o.append(two(sh(np.array([a - n, a + n, b + n, b - n]), np.array([[0, 1, 2], [0, 2, 3]]), "cloth", (.72, .66, .52))))
    return o
@prop(h=.1)
def cl_rug(): return rug_((.44, .09, .08), (.13, .09, .10), (.70, .52, .24), (.12, .22, .30))
@prop(h=.1)
def cl_rug2(): return rug_((.10, .19, .33), (.06, .07, .13), (.66, .60, .46), (.46, .12, .10))
@prop(h=.2)
def cl_straw():
    """for the animals, and later for whoever slept here after the animals"""
    r = RN(442); g = 23; V = []; rim = lambda a: .62 + .10 * np.sin(a * 3 + 1) + .07 * np.sin(a * 5 + 2.3) + .05 * np.sin(a * 11)
    for i in range(g):
        for j in range(g): x, z = i / (g - 1) * 2 - 1, j / (g - 1) * 2 - 1; q = np.hypot(x, z); k = rim(np.arctan2(x, z)) - q; V.append([x * 1.5, (.075 * min(1, k / .45) ** .7 if k > 0 else -.03) + .02 * np.sin(x * 11 + z * 7) * max(0, min(1, k * 4)), z * 1.35])
    o = [fixn(sh(np.array(V), quads(grid(g, g, False)), "hay", (.80, .72, .58), False), [0, -3, 0])]
    for n_ in range(420):
        a = r.uniform(0, 6.283); R = rim(a); d = R * (r.uniform(.75, 1.25) if n_ % 5 else r.uniform(.1, 2.1)) * 1.45; x, z = np.sin(a) * d, np.cos(a) * d * .93; b, l = r.uniform(0, 6.283), r.uniform(.12, .30); u = np.array([np.sin(b), 0, np.cos(b)]) * l; w = np.array([np.cos(b), 0, -np.sin(b)]) * .0065; y = .012 + .06 * max(0, 1 - d / (R * 1.45)) + r.uniform(0, .018)
        q = np.array([[x, y, z] - w, [x, y, z] + w, np.array([x, y + r.uniform(0, .05), z]) + u]); m = np.cross(q[1] - q[0], q[2] - q[0]); o.append(sh(q, np.array([[0, 1, 2] if m[1] > 0 else [0, 2, 1]]), "leather", np.array((.74, .58, .28)) * r.uniform(.6, 1.05)))
    return o
@prop(h=1)
def cl_web():
    """hung in a corner, from the top of it: the corner is behind and to both sides"""
    r = RN(443); o = []; T_ = np.linspace(.12, 1.45, 8); tips = [np.array([np.cos(t) * R, -.10 - .75 * np.sin(t * 2) * .55 - .16 * i % .2, np.sin(t) * R]) for i, (t, R) in enumerate(zip(T_, (1.25, 1.1, 1.2, 1.0, 1.05, 1.15, 1.0, 1.2)))]; o_ = np.array([.02, -.02, .02])
    def thread(a, b, w=.0035): d = b - a; n = np.cross(d, [0, 1, 0]); n = n / max(np.linalg.norm(n), 1e-6) * w; q = np.array([a - n, a + n, b + n, b - n]); o.append(two(sh(q, np.array([[0, 1, 2], [0, 2, 3]]), "cloth", (.62, .63, .64))))
    for t in tips: thread(o_, t)
    for k in np.linspace(.22, .95, 8):
        for a, b in zip(tips, tips[1:]): p, q = o_ + (a - o_) * (k + r.uniform(-.02, .02)), o_ + (b - o_) * (k + r.uniform(-.02, .02)); m = (p + q) / 2 + [0, -.035 * k, 0] - (p + q) / 2 * [.05, 0, .05]; thread(p, m, .0025); thread(m, q, .0025)
    return o
@prop(h=4)
def cl_lamp():
    """a stable lantern, on a chain from the beam"""
    A = np.array((.16, .15, .15)); o = [bx((0, 1.62 - k * .09, 0), (.012, .075, .04) if k % 2 else (.04, .075, .012), "iron", A, bev=.004) for k in range(15)] + [bx((0, 0, 0), (.17, .24, .17), "lit", (1, .72, .34), bev=.01), lat([(.135, .135), (.12, .17), (.045, .25), (.02, .30), (.001, .30)], "iron", A, 10, flat=True), lat([(.001, -.16), (.13, -.16), (.135, -.125), (.001, -.125)], "iron", A, 10, flat=True)]
    return o + [bx((x * .095, 0, z * .095), (.016, .27, .016), "iron", A, bev=.003) for x in (1, -1) for z in (1, -1)] + [bx((0, .02, s * .10), (.19, .012, .01), "iron", A, bev=.002) for s in (1, -1)] + [bx((s * .10, .02, 0), (.01, .012, .19), "iron", A, bev=.002) for s in (1, -1)]
def tuck(ps):
    """walls, posts and plates are built up to the top of the roof, and wherever it sags they come through it. Their upper edges go down into it"""
    rf = [p for p in ps if p.mat in ("thatch", "shingle") and np.ptp(p.v, 0)[[0, 2]].min() > 1.2 and np.ptp(p.v, 0)[1] > .6]; T = []
    for r in rf: q = r.v[r.t]; m = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]); l = np.linalg.norm(m, axis=1); T.append(q[(m[:, 1] > .25 * l) & (m[:, 1] < .985 * l)])
    if not T: return
    a, b, c = np.concatenate(T).transpose(1, 0, 2)
    def top(x, z):
        d = (b[:, 2] - c[:, 2]) * (a[:, 0] - c[:, 0]) + (c[:, 0] - b[:, 0]) * (a[:, 2] - c[:, 2]); d = np.where(np.abs(d) < 1e-9, 1e-9, d); u = ((b[:, 2] - c[:, 2]) * (x - c[:, 0]) + (c[:, 0] - b[:, 0]) * (z - c[:, 2])) / d; v = ((c[:, 2] - a[:, 2]) * (x - c[:, 0]) + (a[:, 0] - c[:, 0]) * (z - c[:, 2])) / d; k = (u >= -1e-6) & (v >= -1e-6) & (u + v <= 1 + 1e-6)
        return (u * a[:, 1] + v * b[:, 1] + (1 - u - v) * c[:, 1])[k].max() if k.any() else np.inf
    for p in ps:
        if p.mat not in ("planks", "plaster", "stone", "marble") or any(p is r for r in rf): continue
        S = p.v[p.t]; Q = np.concatenate([p.v, S.mean(1), (S[:, 0] + S[:, 1]) / 2, (S[:, 1] + S[:, 2]) / 2]); h = Q[:, 1] - np.array([top(x, z) for x, _, z in Q])
        if not 0 < h.max() < .25: continue
        p.uvb = getattr(p, "uvb", p.v); p.v = p.v.copy(); E = np.ptp(p.v, 0); lim = lambda: np.array([top(x, z) - .12 for x, _, z in p.v])
        if E[1] < .4 and E[2] > 1.2 and E[0] < .5: p.v[:, 1] -= max(0, (p.v[:, 1] - lim()).max())  # a plate along the side: lower, all of it
        elif E[1] < .4 and E[0] > 1.2:  # a beam across: not so long
            for _ in range(60):
                k = p.v[:, 1] > lim()
                if not k.any(): break
                p.v[k, 0] *= 1 - .012
        else: p.v[:, 1] = np.minimum(p.v[:, 1], lim())
SAGS = ("house_a", "house_b", "house_c", "cityhouse_a", "cityhouse_b", "barn", "town_row", "sawmill", "keeper_hut", "tc_skyline", "tc_house_a", "tc_house_b", "tc_house_c")
def export(name):
    ps = P[name](); size = np.ptp(np.concatenate([p.v for p in ps]), 0).max()
    if name in SAGS: tuck(ps)
    cut = fine(ps, np.clip(size * .12, .25, 2.5)) if size > 2.2 else 0
    if CUTS and not cut: return name, 0
    V = np.concatenate([p.v for p in ps]); o = 0; Ts = []
    One = []
    for p in ps: k1 = first_(p); One.append(k1 + o); Ts.append(k1[p.t] + o); o += len(p.v)
    One = np.concatenate(One); size = np.ptp(V, 0).max(); foliage = {"leaf", "needle", "needle_snow"}; TT = np.concatenate([t for t, p in zip(Ts, ps) if p.mat not in foliage | {"fire", "pool", "fall"}] or Ts); A = np.ones(len(V))
    if not (len(ps) == 1 and ps[0].mat in foliage): A = np.clip(ao(V, TT, 16, np.clip(size * .12, .25, 2.5)) * 1.05, 0, 1)[One]
    A = np.where(V[:, 1] < .5, A * np.clip(.6 + V[:, 1] * .8, .55, 1), A) if size > 2 else A
    g = GLB(); by = {}; o = 0; tris = 0
    for p in ps: p.A = A[o:o + len(p.v)]; o += len(p.v); by.setdefault(p.mat, []).append(p)
    pr = []
    for m, q in by.items():
        D = {k: [] for k in ("pos", "nrm", "uv", "col", "idx")}; o = 0
        for p in q:
            v, t, c, a = p.v, p.t, p.c, p.A; ub = getattr(p, "uvb", p.v); ub = ub if len(ub) == len(v) else v; uv = p.uv; n = getattr(p, "n", None)
            if m in ("room", "hall", "stained"): D.setdefault("uv2", []).append(p.win[t.ravel()])
            if m in ("fire", "pool", "fall"): D.setdefault("uv2", []).append(p.win)  # where on the pane this is, so that the shader can put a room behind it
            if uv is None and hasattr(p, "wrap") and len(p.wrap) == len(t):
                n = normals(v, t) if n is None else n; i = t.ravel(); w = p.wrap.reshape(-1, 2); _, a0, t = np.unique(np.column_stack([i, np.round(w * 4096)]), axis=0, return_index=True, return_inverse=True); i = i[a0]; uv = w[a0]; v, c, a, n = v[i], c[i], a[i], n[i]; t = t.reshape(-1, 3)
            elif getattr(p, "flat", False):
                i = t.ravel(); v, c, a, ub = v[i], c[i], a[i], ub[i]; uv = uv[i] if uv is not None else None; t = np.arange(len(i)).reshape(-1, 3); n = normals(v, t)
                fn = np.repeat(normals(ub, t)[::3], 3, 0) if uv is None else n
            elif uv is None and (m == "hay" or getattr(p, "large", False)):  # round, but each face has the cloth laid on it from its own side: otherwise it is stretched wherever two sides meet
                i = t.ravel(); n = (normals(v, t) if n is None else n)[i]; fn = np.repeat(normals(v[i], np.arange(len(i)).reshape(-1, 3))[::3], 3, 0); v, c, a, ub = v[i], c[i], a[i], ub[i]; t = np.arange(len(i)).reshape(-1, 3)
            else: n = normals(v, t) if n is None else n; fn = n
            if uv is None: k = np.abs(fn).argmax(1); uv = np.where((k == 0)[:, None], np.stack([ub[:, 2], -ub[:, 1]], 1), np.where((k == 1)[:, None], ub[:, [0, 2]], np.stack([ub[:, 0], -ub[:, 1]], 1))) * SCALE.get(m, .8)
            if uv.shape == (len(v), 2) and p.uv is None and not hasattr(p, "wrap") and m in ("planks", "bark"):  # the grain goes the long way of a beam, whichever way that lies
                E = np.ptp(ub, 0) if not getattr(p, "flat", False) else np.ptp(getattr(p, "uvb", p.v), 0); k = np.abs(fn).argmax(1); long = np.array([E[2] / max(E[1], 1e-3), E[0] / max(E[2], 1e-3), E[0] / max(E[1], 1e-3)])[k]  # how much longer it is across the picture than up it
                turn = long > 1.7 if m == "planks" else long < 1 / 1.7; uv = np.where(turn[:, None], uv[:, ::-1], uv)
            D["pos"].append(v); D["nrm"].append(n); D["uv"].append(uv); D["col"].append(np.concatenate([np.clip(c, 0, 1), a[:, None]], 1)); D["idx"].append(t + o); o += len(v); tris += len(t)
        pr.append({**{k: np.concatenate(x) for k, x in D.items()}, "mat": g.material(m, double=m in foliage | {"cloth", "banner"})})
    g.save(f"{sys.argv[1]}/{name}.glb", [g.mesh(name, pr)]); q = f"{sys.argv[1]}/{name}.glb"; lost = strip(q)[1]
    if cut: print("CUT", name, cut, flush=True)  # these belong in data/walls.txt
    return name, tris - lost
if __name__ == "__main__":
    only = sys.argv[2].split(",") if len(sys.argv) > 2 else list(P)
    with Pool(4) as pool:
        r = dict(pool.imap_unordered(export, only, 1)); print(r, sum(r.values()))
    json.dump(FOOT, open(f"{sys.argv[1]}/../footprints.json", "w"))

"""Pieces for building skinned characters: body parts, clothing shells, robes, armour, bones."""
import functools
import numpy as np
from scipy.spatial import cKDTree
import mhbody as mh, sdf
from sdf import U, sph, ell, cap, box, path, uni, sub, mirror, mesh
from glb import GLB

NAMES = mh.rig()[1]; IX = {n: i for i, n in enumerate(NAMES)}; PAR = mh.parents(); NB = len(NAMES)
BV, BUV, BF, BFUV, BG = mh.base()
WT = mh.weights()


class Piece:
    def __init__(s, v, t, w, mat, col=(1, 1, 1), uv=None, uvmode="box", ao=1.0):
        s.v = np.asarray(v, float); s.t = np.asarray(t, int); s.mat = mat; s.ao = ao
        w = np.asarray(w, float)
        s.w = np.tile(w, (len(s.v), 1)) if w.ndim == 1 else w
        c = np.asarray(col, float); s.c = np.tile(c, (len(s.v), 1)) if c.ndim == 1 else c
        s.uv = uv; s.uvmode = uvmode
    def moved(s, d): s.v = s.v + np.asarray(d, float); return s


def one(bone):
    w = np.zeros(NB); w[IX[bone]] = 1; return w
def mixw(**k):
    w = np.zeros(NB)
    for b, x in k.items(): w[IX[b]] = x
    return w / w.sum()


def quads(q):
    t = np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]]); return t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]


def smooth(v, t, n, lam=0.5, pin=None):
    v = v.copy(); N = len(v)
    e = np.unique(np.sort(np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), 1), axis=0)
    deg = np.bincount(e.ravel(), minlength=N).clip(1)[:, None]
    for _ in range(n):
        s = np.zeros_like(v); np.add.at(s, e[:, 0], v[e[:, 1]]); np.add.at(s, e[:, 1], v[e[:, 0]])
        nv = v + (s / deg - v) * lam
        if pin is not None: nv[pin] = v[pin]
        v = nv
    return v


def normals(v, t):
    n = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); o = np.zeros_like(v)
    for k in range(3): np.add.at(o, t[:, k], n)
    return o / np.maximum(np.linalg.norm(o, axis=1, keepdims=True), 1e-12)


def boundary(t):
    e = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]); s = np.sort(e, 1)
    u, i, c = np.unique(s, axis=0, return_index=True, return_counts=True); return e[i[c == 1]]


def compact(v, t, *arr):
    u, inv = np.unique(t, return_inverse=True); return (v[u], inv.reshape(t.shape), *[a[u] for a in arr])


def shell(body, faces, off=0.01, sm=4, thick=0.006, mat="cloth", col=(1, 1, 1), sharp=0, fn=None, keepw=None):
    """clothing: a smoothed, offset copy of part of the body with a rolled edge"""
    t = quads(BF[faces]); v, t, w = compact(body, t, WT)
    b = boundary(t); n = normals(v, t)
    o = off(v) if callable(off) else off
    v2 = v + n * np.asarray(o).reshape(-1, 1) if np.ndim(o) else v + n * o
    v2 = smooth(v2, t, sm)
    n2 = normals(v2, t); d = np.einsum("ij,ij->i", v2 - v, n); need = np.clip((o if np.ndim(o) == 0 else np.asarray(o)) * .75 - d, 0, None)
    v2 = v2 + n * need[:, None]
    if sm > 8: v2 = smooth(v2, t, 4)
    if fn is not None: v2 = fn(v2)
    if len(b) and mat != "hair":
        L = loops(b); near = np.zeros((len(v2), 3)); cnt = np.zeros(len(v2)); was = v2.copy()
        for l in L:
            if len(l) < 5: continue
            q = v2[l]
            for _ in range(14): q = q * .5 + (np.roll(q, 1, 0) + np.roll(q, -1, 0)) * .25
            v2[l] = q
        e = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]); on = np.zeros(len(v2), bool); on[np.unique(b)] = True; mv = v2 - was  # and the row next to it goes half of the way
        for x, y in (e.T, e.T[::-1]): k = on[x] & ~on[y]; np.add.at(near, y[k], mv[x[k]]); np.add.at(cnt, y[k], 1)
        v2 = v2 + near / np.maximum(cnt, 1)[:, None] * .5
    if len(b):
        inner = {i: k + len(v2) for k, i in enumerate(np.unique(b))}
        bi = np.array(list(inner)); n2 = normals(v2, t)
        v2 = np.concatenate([v2, v2[bi] - n2[bi] * thick * 2.0]); w = np.concatenate([w, w[bi]])
        side = np.array([[a, inner[a], inner[c], c] for a, c in b]); t = np.concatenate([t, quads(side)])
    p = Piece(v2, t, keepw if keepw is not None else w, mat, col)
    if len(b) and mat in ("cloth", "leather", "quilt"): p.edges = [l for l in L if len(l) >= 8]; p.hems = [(v2[l], p.w[l]) for l in p.edges]
    p.rim = bi if len(b) else np.zeros(0, int); return p


def loops(b):
    """edges, put one after the other: every way round that there is"""
    nx = {}
    for x, y in b: nx.setdefault(int(x), []).append(int(y))
    out = []
    while nx:
        s = next(iter(nx)); l = [s]; c = s
        while c in nx:
            y = nx[c].pop()
            if not nx[c]: del nx[c]
            if y == s: break
            l.append(y); c = y
        out.append(np.array(l))
    return out


def clear(ps, body):
    """what is worn over something else is clear of it, everywhere, and so are its edges. Two coats a finger apart went in and out of each other"""
    f = quads(BF[BG["body"]]); k = np.unique(f); B_, N_ = body[k], normals(body, f)[k]; kb = cKDTree(B_); S = []
    for p in ps:
        if not hasattr(p, "rim") or p.mat not in ("cloth", "leather", "quilt", "mail") or len(p.v) < 60: continue
        n = len(p.v) - len(p.rim); b = kb.query(p.v[:n])[1]; S.append((float(np.mean(np.einsum("ij,ij->i", p.v[:n] - B_[b], N_[b]))), p, n, b))
    S.sort(key=lambda q: q[0])
    for i, (_, p, n, b) in enumerate(S):
        if i == 0: continue
        E = np.concatenate([np.concatenate([q.v, q.v[q.t].mean(1)]) for _, q, _, _ in S[:i]]); ke = cKDTree(E); need = np.zeros(n); near = ke.query_ball_point(p.v[:n], .042)
        for j, c in enumerate(near):
            if not c: continue
            q = E[c] - B_[b[j]]; nn = N_[b[j]]; h = q @ nn; side = np.linalg.norm(q - (p.v[j] - B_[b[j]]) - np.outer((q - (p.v[j] - B_[b[j]])) @ nn, nn), axis=1); h = h[side < .020]
            if len(h): need[j] = np.clip(h.max() + .010 - (p.v[j] - B_[b[j]]) @ nn, 0, .045)
        t = p.t[(p.t < n).all(1)]; e = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]])
        for _ in range(3): a = np.zeros(n); c = np.zeros(n); np.add.at(a, e[:, 0], need[e[:, 1]]); np.add.at(a, e[:, 1], need[e[:, 0]]); np.add.at(c, e[:, 0], 1); np.add.at(c, e[:, 1], 1); need = np.maximum(need, a / np.maximum(c, 1) * .95)
        mv = N_[b] * need[:, None]; p.v = p.v + np.concatenate([mv, mv[p.rim]])
        if hasattr(p, "edges"): p.hems = [(p.v[l], p.w[l]) for l in p.edges]
    return ps
def hemmed(ps, J):
    """every edge of cloth that can be seen gets a rolled hem: necks, cuffs, and the ends of trousers. What is under a belt does without"""
    wy = J[0][IX["LowerBack"]][1]; out = []
    for p in ps:
        for q, w in getattr(p, "hems", ()):
            if abs(q[:, 1].mean() - wy) < .13 and np.ptp(q[:, 1]) < .12 and abs(q[:, 0].mean()) < .10: continue
            d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(np.vstack([q, q[:1]]), axis=0), axis=1))]; k = int(np.clip(d[-1] / .022, 8, 30)); i = np.searchsorted(d, np.arange(k) / k * d[-1], "right") - 1; f = ((np.arange(k) / k * d[-1]) - d[i]) / np.maximum(d[i + 1] - d[i], 1e-9); j = (i + 1) % len(q)
            out.append(roll(q[i] * (1 - f)[:, None] + q[j] * f[:, None], p, w[i], np.tile(np.asarray(p.c[0]) * .88, (k, 1)), .0052, True))
    return ps + out


def lighten(p, ratio, floor=500):
    """decimate a piece in Blender and carry weights and colours over from the nearest original vertex that looks the same way: a lining is not the cloth"""
    if len(p.t) < floor or p.uv is not None: return p
    v, t = sdf.decimate(p.v, p.t, int(len(p.t) * ratio)); i = cKDTree(np.c_[p.v, normals(p.v, p.t) * .03]).query(np.c_[v, normals(v, t) * .03])[1]; p.w, p.c = p.w[i], p.c[i]
    if hasattr(p, "hem"): p.hem = p.hem[i]
    p.v, p.t = v, t; return p


def laid(p, n, scale):
    """the pattern of the cloth, laid on straight from the side that each face looks to. A corner where two of those meet is there twice: with one between them, the weave was smeared across the face"""
    f = np.cross(p.v[p.t[:, 1]] - p.v[p.t[:, 0]], p.v[p.t[:, 2]] - p.v[p.t[:, 0]]); m = n[p.t].sum(1); k = np.abs(f / np.maximum(np.linalg.norm(f, axis=1, keepdims=True), 1e-12) + m / np.maximum(np.linalg.norm(m, axis=1, keepdims=True), 1e-12)).argmax(1)
    e = np.sort(np.concatenate([p.t[:, [0, 1]], p.t[:, [1, 2]], p.t[:, [2, 0]]]), 1); o = np.lexsort((e[:, 1], e[:, 0])); q = np.tile(np.arange(len(p.t)), 3)[o]; s = np.flatnonzero((e[o][1:] == e[o][:-1]).all(1)); A, B = q[s], q[s + 1]
    for _ in range(3):  # one face alone among others goes with them
        v = np.zeros((len(p.t), 3)); np.add.at(v, (A, k[B]), 1); np.add.at(v, (B, k[A]), 1); b = v.argmax(1); k = np.where((v.max(1) >= 2) & (v[np.arange(len(k)), k] == 0), b, k)
    key = p.t * 3 + k[:, None]; u, inv = np.unique(key, return_inverse=True); i, k = u // 3, u % 3; m = len(p.v); p.t = inv.reshape(p.t.shape)
    for a in ("v", "w", "c", "A", "uv2", "hem"):
        x = getattr(p, a, None)
        if isinstance(x, np.ndarray) and len(x) == m: setattr(p, a, x[i])
    return n[i], np.where((k == 0)[:, None], p.v[:, [2, 1]], np.where((k == 1)[:, None], p.v[:, [0, 2]], p.v[:, [0, 1]])) * scale


def around(p, J, tile, wide):
    """the pattern of a quilted coat or a shirt of mail goes round the body and round each arm, and hangs down them, as it was made. wide: how much of the pattern goes round the body and round an arm. It has to be whole tubes, or whole rings"""
    h = J[0]; n = normals(p.v, p.t); mid = np.array([0, 0, h[IX["LowerBack"]][2]]); on = [p.w[:, [IX[S + b] for b in ("Arm", "ForeArm", "Hand")]].sum(1) for S in ("Left", "Right")]; k = np.stack([np.full(len(p.v), .5), *on], 1)[p.t].sum(1).argmax(1); mid[2] = (p.v[:, 2].min() + p.v[:, 2].max()) / 2 if not (k > 0).any() else np.median(p.v[np.unique(p.t[k == 0]), 2]) if (k == 0).any() else mid[2]; T = np.zeros((len(p.v), 3)); L = np.zeros((len(p.v), 3))
    q = p.v - mid; T[:, 0] = np.arctan2(q[:, 0], q[:, 2]); L[:, 0] = q[:, 1] - .8 * np.hypot(q[:, 0], q[:, 2])
    for i, S in ((1, "Left"), (2, "Right")):
        a, e, c = h[IX[S + "Arm"]], h[IX[S + "ForeArm"]], h[IX[S + "Hand"]]; d = U(c - a); s = (p.v - a) @ d; se, sc = (e - a) @ d, (c - a) @ d; ce = np.where((s < se)[:, None], a + (e - a) * (s / se)[:, None], e + (c - e) * ((s - se) / (sc - se))[:, None]); x = U(np.cross(d, [0, 0, 1.0])); x = x if x[1] > 0 else -x; z = np.cross(d, x); r = p.v - ce; T[:, i] = np.arctan2(r @ z, r @ x); L[:, i] = -s
    f = np.arange(len(p.t)); t = T[p.t, k[:, None]]; turn = np.round((t - t[:, :1]) / (2 * np.pi)).astype(int); key = p.t * 27 + k[:, None] * 9 + turn + 1; u, inv = np.unique(key, return_inverse=True); i = u // 27; g = u % 27 // 9; w = u % 9 - 1; m = len(p.v); p.t = inv.reshape(p.t.shape); round_ = np.array([wide[0], wide[1], wide[1]])[g]
    uv = np.stack([(T[i, g] / (2 * np.pi) - w) * round_, L[i, g] * 2.2 * tile], 1) / tile
    for a in ("v", "w", "c", "A", "uv2", "hem"):
        x = getattr(p, a, None)
        if isinstance(x, np.ndarray) and len(x) == m: setattr(p, a, x[i])
    p.n = n[i]; p.uv = uv


def centroid(body): return body[BF].mean(1)
def fweights(): return WT[BF].mean(1)
_FW = None
def region(body, bones, names=("body",), thr=.5, test=None):
    global _FW
    if _FW is None: _FW = fweights()
    f = mh.group_faces(*names); s = _FW[f][:, [IX[b] for b in bones]].sum(1); m = s > thr
    if test is not None: m &= test(centroid(body)[f])
    return f[m]


TORSO = ["Hips", "LHipJoint", "RHipJoint", "LowerBack", "Spine", "Spine1", "LeftShoulder", "RightShoulder"]
ARMU = ["LeftArm", "RightArm"]; ARML = ["LeftForeArm", "RightForeArm"]; HAND = [b for b in NAMES if "Hand" in b or "Finger" in b or "Thumb" in b]
LEGU = ["LeftUpLeg", "RightUpLeg"]; LEGL = ["LeftLeg", "RightLeg"]; FOOT = ["LeftFoot", "RightFoot", "LeftToeBase", "RightToeBase"]
HEAD = ["Head", "Neck1"]; NECK = ["Neck", "Neck1"]


def grid(rows, cols, closed=True):
    q = []
    for r in range(rows - 1):
        for c in range(cols if closed else cols - 1):
            a, b = r * cols + c, r * cols + (c + 1) % cols; q.append([a, b, b + cols, a + cols])
    return np.array(q)


def legw(v, J, top, bot, sway=.75):
    """skirt weights: hips at the waist easing into whichever thigh and shin is nearest"""
    h, _ = J; w = np.zeros((len(v), NB)); hip = h[IX["LeftUpLeg"]][1]; kn = h[IX["LeftLeg"]][1]
    side = 1 / (1 + np.exp(-v[:, 0] / .035)); f = np.clip((top - v[:, 1]) / max(top - kn, .01), 0, 1) ** .8 * sway
    s = np.clip((kn - v[:, 1]) / max(kn, .01), 0, 1) * .6 * sway
    w[:, IX["Hips"]] = 1 - f
    w[:, IX["LeftUpLeg"]] = f * side * (1 - s); w[:, IX["RightUpLeg"]] = f * (1 - side) * (1 - s)
    w[:, IX["LeftLeg"]] = f * side * s; w[:, IX["RightLeg"]] = f * (1 - side) * s
    return w


def ring_at(body, y, off=0.02, seg=40, bones=None, names=("body",)):
    """radius profile of the torso and legs at a height"""
    b = region(body, TORSO + LEGU + (bones or []), names, .5); v = body[np.unique(BF[b])]
    m = np.abs(v[:, 1] - y) < .03; p = v[m][:, [0, 2]]; c = np.array([0, p[:, 1].mean()]); d = p - c; a = np.arctan2(d[:, 0], d[:, 1]); r = np.linalg.norm(d, axis=1)
    th = np.linspace(-np.pi, np.pi, seg, endpoint=False); out = []
    for k in th:
        da = np.abs((a - k + np.pi) % (2 * np.pi) - np.pi); s = da < .35; out.append(r[s].max() if s.any() else r.max())
    out = np.array(out); out = (np.roll(out, 1) + out * 2 + np.roll(out, -1)) / 4
    return c, th, out + off


def skirt(body, J, top, bot, flare=.16, off=.022, seg=40, rows=12, mat="cloth", col=(1, 1, 1), folds=.018, nf=9, openf=0.0, tatter=0.0, seed=0, sway=.75, back=0.0):
    """a hanging skirt or robe bottom with folds. openf: half angle cut out at the front"""
    r = np.random.default_rng(seed); hipy = J[0][IX["LeftUpLeg"]][1]
    c, th, r0 = ring_at(body, top, off, seg); _, _, r1 = ring_at(body, min(top - .12, hipy - .03), off + .012, seg)
    th = th + 0
    if openf > 0: th = np.linspace(openf, 2 * np.pi - openf, seg); r0 = np.interp(th % (2 * np.pi), np.linspace(-np.pi, np.pi, seg, endpoint=False) % (2 * np.pi), r0, period=2 * np.pi); r1 = np.interp(th, np.linspace(-np.pi, np.pi, seg, endpoint=False) % (2 * np.pi), r1, period=2 * np.pi)
    ph = r.uniform(0, 6.28, 3); V, tt = [], []
    for i in range(rows):
        t = i / (rows - 1); y = top + (bot - top) * t; a = min(1, t * 2.4)
        rad = (r0 * (1 - a) + np.maximum(r1, r0) * a) + flare * t ** 1.25
        f = folds * t ** .7 * (np.sin(th * nf + ph[0] + t * .6) + .5 * np.sin(th * (nf * 2 + 1) + ph[1]) + .4 * np.sin(th * 4 + ph[2]))
        rad = rad + f; bz = back * t * np.clip(-np.cos(th), 0, 1)
        yy = np.full(seg, y)
        if i == rows - 1: yy = y + tatter * (np.abs(np.sin(th * 7 + ph[1])) * .6 + r.uniform(0, 1, seg) * .6)
        V.append(np.stack([c[0] + np.sin(th) * rad, yy, c[1] + np.cos(th) * rad - bz], 1)); tt.append(np.full(seg, t))
    V = np.concatenate(V); q = grid(rows, seg, openf == 0); T = quads(q)[:, ::-1]
    p = Piece(V, T, legw(V, J, top, bot, sway), mat, col); t = np.concatenate(tt)
    p.c = np.tile(np.array(col, float), (len(V), 1)) * (1 - .35 * t[:, None] ** 3)
    p.uv = np.stack([np.tile(th / (2 * np.pi) * 6, rows), t * (top - bot) * 2.2], 1); p.hem = t; p.skirt = True
    return p


def capew(v, J, top, bot):
    """capes hang from the upper back; spring bones in the engine do the rest"""
    w = np.zeros((len(v), NB)); t = np.clip((top - v[:, 1]) / (top - bot), 0, 1)
    side = 1 / (1 + np.exp(-v[:, 0] / .08)); a = np.clip(1 - t * 2.2, 0, 1); h = np.clip((t - .35) / .5, 0, 1)
    w[:, IX["Spine1"]] = a; w[:, IX["Hips"]] = (1 - a) * (1 - h * .55); w[:, IX["LeftUpLeg"]] = (1 - a) * h * .55 * side; w[:, IX["RightUpLeg"]] = (1 - a) * h * .55 * (1 - side)
    return w


def cape(body, J, bot=.12, width=.62, mat="cape", col=(1, 1, 1), seed=0, tatter=0.0, seg=26, rows=16, gap=.07, drop=0.0):
    """from round the neck, over the shoulders, and down the back in folds. fit() lays it over whatever else is worn"""
    r = np.random.default_rng(seed); h, _ = J; sh = h[IX["LeftArm"]]; nk = h[IX["Neck"]]; top = sh[1] + .020 - drop; V, tt, uu = [], [], []; YO = 5
    back = body[np.unique(BF[region(body, TORSO)])]; zb = back[np.abs(back[:, 1] - (sh[1] - .12)) < .05][:, 2].min()
    ph = r.uniform(0, 6.28, 3); u = np.linspace(-1, 1, seg)
    def row(t):
        y = top + (bot - top) * t; wd = (sh[0] + .022) * (1 - t) + width * .5 * t; a = u * (1.25 - .5 * min(1, t * 2)); x = np.sin(a) / np.sin(a[-1]) * wd; z0 = zb - gap - .05 * t
        z = z0 + (1 - np.cos(a)) / (1 - np.cos(a[-1])) * (abs(z0) * max(0, 1 - t * 3.0) + .06); fo = .026 * t ** .6 * (np.sin(u * 9 + ph[0]) + .5 * np.sin(u * 17 + ph[1] + t)); z = z - fo - .07 * t * t; return np.stack([x, np.full(seg, y), z], 1)
    th = u * 2.05; ring = np.stack([np.sin(th) * .079, nk[1] + .026 - .030 * (1 - np.cos(th)), nk[2] + .004 - np.cos(th) * .080], 1); over = row(0.0); over[:, 1] -= .012 * u * u; over[:, 2] = np.minimum(over[:, 2], nk[2] + .045)
    for i in range(YO): f = i / YO; V.append(ring * (1 - f) + over * f + [0, .016 * np.sin(np.pi * f), 0]); tt.append(np.full(seg, 0.0)); uu.append(u)
    for i in range(rows):
        t = i / (rows - 1); q = row(t) if i else over.copy()
        if i == rows - 1: q[:, 1] += tatter * (r.uniform(0, 1, seg) * .8 + .5 * np.abs(np.sin(u * 11)))
        V.append(q); tt.append(np.full(seg, t)); uu.append(u)
    n = rows + YO; V = np.concatenate(V); T = quads(grid(n, seg, False)); t = np.concatenate(tt)
    p = Piece(V, T, capew(V, J, top, bot), mat, col); p.c = np.tile(np.array(col, float), (len(V), 1)) * (1 - .3 * t[:, None] ** 3)
    d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(V.reshape(n, seg, 3)[:, seg // 2], axis=0), axis=1))]; p.uv = np.stack([np.concatenate(uu) * .5 * 4, np.repeat(d, seg) * 2.6], 1); p.hem = t; p.cape = (n, seg, YO); p.keep = True; return p


def roll(R, p, w, col, r=.0085, closed=False, K=6):
    """a rolled edge along those points, so that cloth does not end like paper"""
    m = len(R); g = np.arange(K) * 2 * np.pi / K; T = U_v(np.roll(R, -1, 0) - np.roll(R, 1, 0) if closed else np.gradient(R, axis=0)); A = U_v(np.cross(T, (0, 1.0, .01))); B = np.cross(A, T); k = np.ones(m) if closed else np.clip(np.minimum(np.arange(m), np.arange(m)[::-1]) / 1.0, .35, 1)
    W = R[:, None] + (A[:, None] * np.cos(g)[None, :, None] + B[:, None] * np.sin(g)[None, :, None]) * (r * k)[:, None, None]; n = m if closed else m - 1
    t = np.array([[a * K + b, a * K + (b + 1) % K, (a + 1) % m * K + (b + 1) % K, (a + 1) % m * K + b] for a in range(n) for b in range(K)]); z = Piece(W.reshape(-1, 3), quads(t), np.repeat(w, K, 0), p.mat, np.repeat(np.asarray(col), K, 0)); z.keep = True
    f = np.cross(z.v[z.t[:, 1]] - z.v[z.t[:, 0]], z.v[z.t[:, 2]] - z.v[z.t[:, 0]]); c = np.repeat(R[:n], 2 * K, 0); z.t = z.t if np.einsum("ij,ij->i", f, z.v[z.t].mean(1) - c).sum() > 0 else z.t[:, ::-1]; return z


def spread(need, wrap):
    """whoever moves takes the neighbours along"""
    for _ in range(6):
        a = np.pad(need, 1, mode="edge")
        if wrap: a[:, 0], a[:, -1] = a[:, -2], a[:, 1]
        need = np.maximum(need, (a[:-2, 1:-1] + a[2:, 1:-1] + a[1:-1, :-2] + a[1:-1, 2:]) / 4 * .98)
    return need


def rest(ps):
    """a beard lies on whatever is under the chin"""
    H = [p for p in ps if hasattr(p, "beard")]
    if not H: return ps
    E = np.concatenate([np.concatenate([p.v, p.v[p.t].mean(1), (p.v[p.t[:, 0]] + p.v[p.t[:, 1]]) / 2]) for p in ps if p.mat not in ("hair", "eye", "skin") and np.ptp(p.v[:, 1]) > .02]); E = E[E[:, 2] > 0]; k = cKDTree(E[:, :2])
    for p in H:
        low = p.v[:, 1] < p.v[:, 1].max() - .055
        for i in np.flatnonzero(low):
            z = E[k.query_ball_point(p.v[i, :2], .016), 2]
            if len(z): p.v[i, 2] = max(p.v[i, 2], z.max() + .007)
    return ps


def fit(ps, body):
    """tabards and aprons, then capes, then the mantles of hoods, and then collars of fur: each goes out until it is clear of whatever is worn underneath"""
    F = [p for p in ps if hasattr(p, "panel")]; C, M = [p for p in ps if hasattr(p, "cape")], [p for p in ps if hasattr(p, "mantle")]
    if not C and not M and not F: return ps
    f = quads(BF[BG["body"]]); k = np.unique(f); B_, N_ = body[k], normals(body, f)[k]; kb = cKDTree(B_)
    plain = lambda p: not hasattr(p, "cape") and not hasattr(p, "mantle") and not hasattr(p, "cowl") and p.mat not in ("hair", "eye", "soul", "holy", "ghost", "fur") and not (p.mat in ("metal", "bone", "leather") and np.abs(p.v[:, 0]).min() > .07 and p.v[:, 1].mean() > .95)
    if F: E = np.concatenate([np.concatenate([p.v, p.v[p.t].mean(1)]) for p in ps if plain(p) and not hasattr(p, "panel") and not hasattr(p, "belt") and not hasattr(p, "clasp") and np.ptp(p.v[:, 1]) > .10] + [B_]); k2 = cKDTree(E[:, :2])
    for p in F:
        n, m, s = p.panel; V = p.v[:n * m]; need = np.zeros(n * m)
        for i, v in enumerate(V):
            z = E[k2.query_ball_point(v[:2], .034), 2] * s; z = z[z > 0]
            if len(z): need[i] = np.clip(z.max() + (.034 if np.ptp(V[:, 0]) < .22 else .020) - v[2] * s, 0, .25)
        p.v = p.v + np.tile(spread(need.reshape(n, m), False).ravel() * s, 2)[:, None] * [0, 0, 1.0]
        w = p.w[:n * m].copy(); rest_ = [q for q in ps if hasattr(q, "skirt")] or [p]; Q = np.concatenate([q.v for q in rest_]); QW = np.concatenate([q.w for q in rest_]); k3 = cKDTree(Q[:, :2]); own = np.zeros(n * m)  # and whatever it lies on, it moves with that, or a stride would put the skirt through it
        for i, v in enumerate(p.v[:n * m]):
            c = [x for x in k3.query_ball_point(v[:2], .045) if Q[x, 2] * s > 0]
            if c: z = Q[c, 2] * s; top = np.asarray(c)[z > z.max() - .02]; w[i] = QW[top].mean(0); own[i] = 1
        G = np.where(own[:, None] > 0, w, p.w[:n * m]).reshape(n, m, -1)
        for _ in range(3): g_ = np.pad(G, ((1, 1), (1, 1), (0, 0)), mode="edge"); G = G * .5 + (g_[:-2, 1:-1] + g_[2:, 1:-1] + g_[1:-1, :-2] + g_[1:-1, 2:]) * .125
        if np.ptp(V[:, 0]) < .22: G = G * .55 + G.mean(1, keepdims=True) * .45  # a strip is too narrow for one half to go with each leg
        G = G.reshape(n * m, -1); p.w = np.concatenate([G, G]) / np.maximum(np.concatenate([G, G]).sum(1, keepdims=True), 1e-9)
    for g in [p for p in ps if hasattr(p, "belt")] if F else []:  # and a belt goes round all of that, not under it
        need = np.zeros(36); at = g.v.reshape(-1, 36, 3)
        for p in F:
            n, m, s = p.panel; q = np.concatenate([p.v[:n * m], p.v[p.t].mean(1)]); q = q[np.abs(q[:, 1] - at[..., 1].mean()) < np.ptp(at[..., 1]) / 2 + .012]
            for i in range(36):
                e = at[2:4, i].mean(0); k = q[np.abs(q[:, 0] - e[0]) < .024]
                if len(k) and e[2] * s > 0: need[i] = max(need[i], (k[:, 2] * s).max() + .007 - e[2] * s)
        need = np.maximum(need, 0); wide = np.maximum(need, np.maximum(np.roll(need, 1), np.roll(need, -1)))
        for _ in range(3): wide = np.maximum(need, (np.roll(wide, 1) + wide * 2 + np.roll(wide, -1)) / 4)
        g.v = g.v + (np.array([0, 1, 1, 1, 1, 0])[:, None] * (wide * np.sign(at[2, :, 2]))[None]).ravel()[:, None] * [0, 0, 1.0]; front = float(np.max(np.where((np.abs(at[2, :, 0]) < .10) & (at[2, :, 2] > 0), wide, 0)))
        for p in ps:
            if hasattr(p, "clasp"): p.v = p.v + [0, 0, front]
    if not C and not M: return ps
    E = np.concatenate([np.concatenate([p.v, p.v[p.t].mean(1)]) for p in ps if plain(p)] + [B_]); ke, k2 = cKDTree(E), cKDTree(E[:, :2])
    def off(v, E, ke, gap):
        b = kb.query(v)[1]; nn = N_[b]; q = E[ke.query_ball_point(v, .055)]; h = max([.030] + list(((q - B_[b]) @ nn)[np.linalg.norm(np.cross(q - B_[b], nn), axis=1) < .030])) + gap; return np.clip(h - (v - B_[b]) @ nn, 0, .12), nn
    for p in C:
        n, m, yo = p.cape; V = p.v.reshape(n, m, 3); need = np.zeros((n, m)); dirs = np.zeros((n, m, 3)); dirs[..., 2] = -1
        for i in range(n):
            for j in range(m):
                v = V[i, j]
                if i <= yo: need[i, j], dirs[i, j] = off(v, E, ke, .010)
                else:
                    q = E[k2.query_ball_point(v[:2], .034), 2]; q = q[q < .03]
                    if len(q): need[i, j] = np.clip(v[2] - (q.min() - .016), 0, .30)
        V = V + dirs * spread(need, False)[..., None]; V[1:yo + 2] = (V[1:yo + 2] * 2 + V[:yo + 1] + V[2:yo + 3]) / 4; p.v = V.reshape(-1, 3)
        if p.mat != "ghost": ps.append(roll(V[0], p, p.w[:m], p.c[:m] * .86))
    if M: E = np.concatenate([E] + [np.concatenate([p.v, p.v[p.t].mean(1)]) for p in C]); ke = cKDTree(E)
    for p in M:
        n, m, chin = p.mantle; V = p.v.reshape(n, m, 3); need = np.zeros((n, m)); dirs = np.zeros((n, m, 3)); e = E[(E[:, 1] < chin) & (np.abs(E[:, 0]) < .23)]; kt = cKDTree(e[:, [0, 2]])
        for i in range(n):  # out from the chest, or up from the shoulder, whichever is nearer. Never up the face
            c = V[i].mean(0); ring = e[(np.abs(e[:, 1] - c[1]) < .034) & (np.abs(e[:, 0]) < .20)] - c; ra, rd = np.arctan2(ring[:, 0], ring[:, 2]), np.hypot(ring[:, 0], ring[:, 2])
            for j in range(m):
                v = V[i, j]; o = U_v((v - c) * [1, 0, 1]); q = rd[np.abs((ra - np.arctan2(o[0], o[2]) + np.pi) % (2 * np.pi) - np.pi) < .16]; out = q.max() + (.012 if i < 3 else .024) - np.linalg.norm((v - c)[[0, 2]]) if len(q) else 0
                q = e[kt.query_ball_point(v[[0, 2]], .030), 1]; up = q.max() + .014 - v[1] if len(q) and abs(v[0]) > .075 else 9
                need[i, j], dirs[i, j] = (max(up, 0), (0, 1.0, 0)) if up < out else (np.clip(out, 0, .12), o)
        for _ in range(2): dirs = U_v(dirs * 2 + np.roll(dirs, 1, 1) + np.roll(dirs, -1, 1))
        V = V + dirs * spread(need, True)[..., None]; p.v = V.reshape(-1, 3)
        if p.mat != "ghost": ps.append(roll(V[-1], p, p.w[-m:], np.tile(p.c[0] * .86, (m, 1)), .0065, True))
    kc = cKDTree(np.concatenate([p.v for p in C + M]))
    for p in ps:
        if p.mat == "fur" and not hasattr(p, "cape") and not hasattr(p, "collar"): d = kc.query(p.v)[0]; p.v = p.v + N_[kb.query(p.v)[1]] * (.024 * np.clip(1 - d / .10, 0, 1) ** .5)[:, None]
    return ps
def collars(ps):
    """a collar of fur lies on whatever is on the shoulders, all the way round: out from the chest, or up from the shoulder, whichever is nearer"""
    H = [p for p in ps if hasattr(p, "collar")]
    if not H: return ps
    C, rb = H[0].collar; mid = C.mean(0); E = np.concatenate([np.concatenate([p.v, p.v[p.t].mean(1)]) for p in ps if p.mat not in ("hair", "eye", "soul", "holy", "ghost") and not hasattr(p, "collar") and not (p.mat in ("metal", "bone") and np.abs(p.v[:, 0]).min() > .07)]); E = E[(np.abs(E[:, 1] - mid[1]) < .16) & (np.abs(E[:, 0]) < .24)]; k = cKDTree(E[:, [0, 2]]); m = len(C); D = np.zeros((m, 3)); ea, er = np.arctan2(E[:, 0] - mid[0], E[:, 2] - mid[2]), np.hypot(E[:, 0] - mid[0], E[:, 2] - mid[2])
    for i, c in enumerate(C):
        o = U((c - mid) * [1, 0, 1]); a = np.arctan2(o[0], o[2]); q = er[(np.abs(E[:, 1] - c[1]) < .022) & (np.abs((ea - a + np.pi) % (2 * np.pi) - np.pi) < .14)]; out = max(0, q.max() + rb * .55 - (c - mid) @ o) if len(q) else 0
        q = E[k.query_ball_point(c[[0, 2]], .030), 1]; up = max(0, q.max() + rb * .55 - c[1]) if len(q) else 0; D[i] = np.array([0, up, 0]) if up < out else o * min(out, .10)
    for _ in range(4): D = D * .5 + (np.roll(D, 1, 0) + np.roll(D, -1, 0)) * .25
    for p in H: i = np.floor(p.st).astype(int) % m; f = (p.st - np.floor(p.st))[:, None]; p.v = p.v + D[i] * (1 - f) + D[(i + 1) % m] * f
    return ps
def U_v(x): return x / np.maximum(np.linalg.norm(x, axis=-1, keepdims=True), 1e-9)


def cuirass(b, J, col, y0, off=.028, seg=48, n=13, neck=.012, ridge=.018):
    """breast and back: one piece round the trunk, cut out for the arms and the neck, with its edges turned over so that a blade slides off them"""
    h = J[0]; sh = h[IX["LeftArm"]]; own = np.unique(BF[BG["body"]]); wt = WT[own][:, [IX[k] for k in ("Hips", "LowerBack", "Spine", "Spine1", "LeftShoulder", "RightShoulder", "Neck", "Neck1") if k in IX]].sum(1); pts = b[own][wt > .55]; pw = WT[own][wt > .55]; w = np.abs(pts[:, 1] - (y0 + sh[1]) / 2) < .1; mid = np.array([0, 0, (pts[w, 2].min() + pts[w, 2].max()) / 2]); q = pts - mid; fa, fr = np.arctan2(q[:, 0], q[:, 2]), np.hypot(q[:, 0], q[:, 2]); th = np.arange(seg) / seg * 2 * np.pi
    u = np.abs(np.arcsin(np.clip(np.sin(th), -1, 1))); k = np.clip((u - .42) / (1.18 - .42), 0, 1); k = k * k * (3 - 2 * k); top = (sh[1] + np.where(np.cos(th) > 0, neck, neck + .03)) * (1 - k) + (sh[1] - .088) * k; Y = y0 + (top - y0)[None] * np.linspace(0, 1, n)[:, None]; R = np.full((n, seg), np.nan)
    for i in range(n):
        for j in range(seg):
            m = (np.abs(q[:, 1] - Y[i, j]) < .024) & (np.abs((fa - th[j] + np.pi) % (2 * np.pi) - np.pi) < .15)
            if m.any(): R[i, j] = fr[m].max()
        bad = np.isnan(R[i]); R[i, bad] = np.interp(th[bad], th[~bad], R[i, ~bad], period=2 * np.pi) if bad.any() and not bad.all() else R[i, bad]
    for _ in range(4): R = R * .5 + (np.roll(R, 1, 1) + np.roll(R, -1, 1)) * .25; R[1:-1] = R[1:-1] * .5 + (R[:-2] + R[2:]) * .25
    R = R + off + .006 * np.clip(1 - np.linspace(0, 1, n) / .12, 0, 1)[:, None]; P_ = np.stack([np.sin(th)[None] * R, Y, np.cos(th)[None] * R + mid[2]], -1); P_[..., 2] += np.where(P_[..., 2] > mid[2], ridge * np.exp(-(P_[..., 0] / .05) ** 2) * np.clip((Y - y0) / .1, 0, 1), 0); V = P_.reshape(-1, 3); W = pw[cKDTree(pts).query(V, 6)[1]].mean(1)
    for S in ("Left", "Right"):
        for x in ("Arm", "ForeArm", "Hand"): W[:, IX[S + x]] = 0
    W = W / np.maximum(W.sum(1, keepdims=True), 1e-9); t = quads(grid(n, seg)); t = t if np.einsum("ij,ij->i", normals(V, t), (V - mid) * [1, 0, 1]).sum() > 0 else t[:, ::-1]; p = Piece(V, t, W, "metal", col); p.keep = True; wrapped(p, n, seg, np.linspace(0, float(np.mean(top) - y0), n), "metal"); p.uv[:, 1] = p.v[:, 1] * 2.2; o = [p]; edge = np.tile(np.asarray(col, float) * .85, (seg, 1))
    for i in (0, n - 1):
        o.append(roll(V[i * seg:(i + 1) * seg], p, W[i * seg:(i + 1) * seg], edge, .006, True)); I_ = V[i * seg:(i + 1) * seg] - (V[i * seg:(i + 1) * seg] - mid) * [1, 0, 1] * (off * .95 / R[i])[:, None] + [0, .012 if i == 0 else -.012, 0]; e = np.concatenate([V[i * seg:(i + 1) * seg], I_]); g = quads(grid(2, seg)); f = np.cross(e[g[:, 1]] - e[g[:, 0]], e[g[:, 2]] - e[g[:, 0]])[:, 1].sum(); z = Piece(e, g if (f > 0) == (i > 0) else g[:, ::-1], np.concatenate([W[i * seg:(i + 1) * seg]] * 2), "metal", np.asarray(col, float) * .4); z.keep = True; o.append(z)
    return o
def wrapped(p, n, seg, along, mat, cut=None):
    """what goes round goes round in one piece: its pattern meets itself once, on the side that nobody sees"""
    tile = {"leather": 1.4, "metal": 1.0, "fur": 1.9, "cloth": 1.6, "cape": 1.6}.get(mat, 1.0); N = normals(p.v, p.t); g = np.arange(n * seg).reshape(n, seg); cut = seg // 2 if cut is None else cut; order = [(cut + k) % seg for k in range(seg + 1)]; i = g[:, order].ravel(); turn = np.ptp(p.v.reshape(n, seg, 3), 1).max() * np.pi * .8; q = max(1, round(turn * 2.2 * tile)) / tile
    out = np.sum(np.cross(p.v[p.t[:, 1]] - p.v[p.t[:, 0]], p.v[p.t[:, 2]] - p.v[p.t[:, 0]]) * N[p.t].sum(1), 1).sum(); t = quads(grid(n, seg + 1, False)); p.v, p.w, p.c = p.v[i], p.w[i], p.c[i]; f = np.sum(np.cross(p.v[t[:, 1]] - p.v[t[:, 0]], p.v[t[:, 2]] - p.v[t[:, 0]]) * N[i][t].sum(1), 1).sum(); p.t = t if f * out > 0 else t[:, ::-1]; p.n = N[i]
    p.uv = np.stack([np.tile(np.arange(seg + 1) / seg * q, n), np.repeat(np.asarray(along) * 2.2, seg + 1)], 1)
def girth(b, J, S, bone, T, th):
    """how thick a limb is: the furthest that its skin comes from the bone, at each T along it (0 to 1) and for each angle"""
    h = J[0]; F_, H_ = IX[S + bone[0]], IX[S + bone[1]]; G_ = IX[S + bone[2]] if S + bone[2] in IX else IX[bone[2]]; a, c = h[F_], h[H_]; L = np.linalg.norm(c - a); A = axis(c - a); w_ = WT[:, F_] + WT[:, H_] + (WT[:, G_] if bone[2] != "Hips" else 0)
    w_ = np.where(np.isin(np.arange(len(b)), np.unique(BF[BG["body"]])), w_, 0); q = (b[w_ > .6] - a) @ A; fa = np.arctan2(q[:, 0], q[:, 2]); fr = np.hypot(q[:, 0], q[:, 2]); R = np.zeros((len(T), len(th)))
    for i, t in enumerate(T):
        near = np.abs(q[:, 1] - t * L) < .022
        for k, g in enumerate(th): m = near & (np.abs((fa - g + np.pi) % (2 * np.pi) - np.pi) < .42); R[i, k] = fr[m].max() if m.any() else np.nan
        R[i] = np.where(np.isnan(R[i]), np.nanmean(R[i]) if not np.isnan(R[i]).all() else np.nan, R[i])
    ok = ~np.isnan(R[:, 0]); R = np.stack([np.interp(T, np.asarray(T)[ok], R[ok, k]) for k in range(len(th))], 1)
    for _ in range(3): R = R * .5 + (np.roll(R, 1, 1) + np.roll(R, -1, 1)) * .25
    return R, a, A, L, F_, G_
def bracer(b, J, S, col, mat="leather", off=.013, t0=.16, t1=.92, lace=None, seg=22, n=9, flare=0.0, bone=("ForeArm", "Hand", "Arm"), ends=(0, 1)):
    """a piece of leather or steel rolled round a forearm, as wide as that forearm is. The ends are turned over, and on the inside it is laced. bone: the limb it is on, the one after it, and the one before. ends: which of the two can be seen"""
    th = np.arange(seg) / seg * 2 * np.pi; T = np.linspace(t0, t1, n); R, a, A, L, F_, G_ = girth(b, J, S, bone, T, th)
    R[1:-1] = R[1:-1] * .5 + (R[:-2] + R[2:]) * .25; bare = R + .001; R = R + off + .007 * np.clip(1 - (T - t0) / .10, 0, 1)[:, None] ** 2 + flare * np.clip(1 - (T - t0) / .24, 0, 1)[:, None] ** 1.4; P_ = np.stack([np.sin(th)[None] * R, np.repeat((T * L)[:, None], seg, 1), np.cos(th)[None] * R], -1); V = (P_ @ A.T + a).reshape(-1, 3); W = np.zeros((len(V), NB)); up = np.repeat(np.clip(1 - T / .25, 0, 1) * .30, seg); W[:, F_] = 1 - up; W[:, G_] = up
    t = quads(grid(n, seg)); t = t if np.einsum("ij,ij->i", normals(V, t), V - np.repeat(a + np.outer(T * L, A[:, 1]), seg, 0)).sum() > 0 else t[:, ::-1]; p = Piece(V, t, W, mat, col); p.keep = True; wrapped(p, n, seg, L * T, mat); o = [p]; dark = np.tile(np.asarray(col, float) * .8, (seg, 1))
    for i, j in [((0, 2), (n - 1, n - 3))[k] for k in ends]:  # and from the end one sees the inside of it, not through it
        I_ = (np.stack([np.sin(th) * bare[j], np.full(seg, T[j] * L), np.cos(th) * bare[j]], -1) @ A.T + a); e = np.concatenate([V[i * seg:(i + 1) * seg], I_]); g = quads(grid(2, seg)); m_ = np.einsum("ij,ij->i", np.cross(e[g[:, 1]] - e[g[:, 0]], e[g[:, 2]] - e[g[:, 0]]), np.repeat((A[:, 1] * (-1 if i == 0 else 1))[None], len(g), 0)).sum() + np.einsum("ij,ij->i", np.cross(e[g[:, 1]] - e[g[:, 0]], e[g[:, 2]] - e[g[:, 0]]), (a + np.outer((e[g].mean(1) - a) @ A[:, 1], A[:, 1])) - e[g].mean(1)).sum() * 8
        z = Piece(e, g if m_ > 0 else g[:, ::-1], np.concatenate([W[i * seg:(i + 1) * seg]] * 2), mat, np.asarray(col, float) * .45); z.keep = True; o.append(z)
    for i in [(0, n - 1)[k] for k in ends]: o.append(roll(V[i * seg:(i + 1) * seg], p, W[i * seg:(i + 1) * seg], dark, .0055, True, 4))
    if lace is not None:  # crossed cords, on the side that lies against the body
        side = A.T @ np.array([-1.0 if S == "Left" else 1.0, 0, .55]); g0 = np.arctan2(side[0], side[2]); at = lambda t, g: a + A @ np.array([np.sin(g), 0, np.cos(g)]) * (np.interp(t, T, [np.interp(g % (2 * np.pi), th, R[i], period=2 * np.pi) for i in range(n)]) + .003) + A[:, 1] * t * L; K_ = 6; ts = np.linspace(t0 + .07, t1 - .07, K_)
        for i in range(K_ - 1):
            for s_ in (1, -1):
                e = np.array([at(ts[i] + (ts[i + 1] - ts[i]) * u, g0 + s_ * (.34 - .68 * u)) for u in (0, .33, .67, 1)]); w1 = np.zeros((4, NB)); w1[:, F_] = 1; o.append(roll(e, p, w1, np.tile(np.asarray(lace, float), (4, 1)), .0034, False, 4)); o[-1].mat = "leather"
    return o
def lathe(prof, seg=28, axis="y", arc=None, sx=1.0, sz=1.0):
    """prof: [(radius, height)]"""
    th = np.linspace(-np.pi, np.pi, seg, endpoint=False) if arc is None else np.linspace(arc[0], arc[1], seg)
    V = np.concatenate([np.stack([np.sin(th) * r * sx, np.full(seg, y), np.cos(th) * r * sz], 1) for r, y in prof])
    return V, quads(grid(len(prof), seg, arc is None))


def solid(v, t, th):
    """give a sheet thickness"""
    n = normals(v, t); b = boundary(t); N = len(v)
    side = np.array([[a, a + N, c + N, c] for a, c in b]) if len(b) else np.zeros((0, 4), int)
    T = [t, t[:, ::-1] + N] + ([quads(side)] if len(side) else []); return np.concatenate([v, v - n * th]), np.concatenate(T)


def helmet(J, kind="kettle", mat="metal", col=(.75, .75, .78)):
    c = headc(J); P_ = []; w = one("Head")
    if kind == "kettle":
        v, t = lathe([(.118, .0), (.121, .035), (.112, .075), (.088, .11), (.05, .132), (.0005, .14)][::1], 28, sz=1.14); P_.append((v + c + [0, .035, -.012], t))
        v, t = lathe([(.112, .012), (.15, .002), (.19, -.022), (.192, -.027), (.15, -.004), (.112, .004)], 28, sz=1.12); P_.append((v + c + [0, .04, -.012], t))
        v, t = mesh(path([(0, .0, .128), (0, .09, .1), (0, .137, .0), (0, .09, -.12), (0, 0, -.14)], [.007] * 5), (-.02, -.02, -.16), (.02, .16, .15), .005, 260); P_.append((v + c + [0, .038, -.006], t))
    elif kind == "great":
        v, t = lathe([(.1, -.155), (.118, -.12), (.124, -.02), (.124, .055), (.112, .1), (.07, .135), (.0005, .15)], 30, sz=1.16)
        P_.append((v + c + [0, .01, .0], t))
        out = [Piece(v, t, w, mat, col) for v, t in P_]
        def band(y0, y1, a0, a1, r, m, cc, n=14):
            V = np.concatenate([np.stack([np.sin(th_) * (np.interp(y, [-.155, -.12, -.02, .055, .1], [.1, .118, .124, .124, .112]) + r), np.full(n, y), np.cos(th_) * (np.interp(y, [-.155, -.12, -.02, .055, .1], [.1, .118, .124, .124, .112]) + r) * 1.16], 1) for y in np.linspace(y0, y1, 5) for th_ in [np.linspace(a0, a1, n)]])
            return Piece(V + c + [0, .01, 0], quads(grid(5, n, False)), w, m, cc)
        G = (.8, .6, .28); out += [band(-.14, .1, -.075, .075, .006, "metal", G, 5), band(.032, .05, -1.0, 1.0, .006, "metal", G), band(-.002, .014, -1.0, 1.0, .006, "metal", G), band(.0135, .0325, -.95, -.08, .0035, "void", (.01, .01, .01)), band(.0135, .0325, .08, .95, .0035, "void", (.01, .01, .01))]
        for i in range(4):
            for s in (1, -1): out.append(band(-.095 + i * .02, -.088 + i * .02, s * .22 - .09, s * .22 + .09, .0025, "void", (.01, .01, .01), 4))
        return out
    elif kind == "sallet":
        def tail(v): v = v.copy(); k = np.clip(-v[:, 2] / .13, 0, 1) * np.clip((.06 - v[:, 1]) / .06, 0, 1); v[:, 2] -= k * .06; v[:, 1] -= k * .035; return v
        v, t = lathe([(.128, -.018), (.121, .0), (.119, .035), (.11, .07), (.088, .102), (.05, .124), (.0005, .131)], 32, sz=1.14); v = tail(v); P_.append((v + c + [0, .036, -.01], t))
        v, t = mesh(path([(0, .03, .135), (0, .1, .1), (0, .146, .0), (0, .09, -.13), (0, .0, -.19)], [.006, .008, .009, .008, .005]), (-.02, -.03, -.22), (.02, .17, .16), .005, 260); P_.append((v + c + [0, .036, -.006], t))
    elif kind == "skullcap":
        v, t = lathe([(.112, .0), (.115, .03), (.107, .07), (.085, .105), (.048, .128), (.0005, .135)], 26, sz=1.16); P_.append((v + c + [0, .04, -.012], t))
        v, t = mesh(uni(cap((0, .045, .127), (0, -.035, .134), .008, .011), cap((-.075, .038, .102), (.075, .038, .102), .006), k=.01), (-.1, -.06, .08), (.1, .07, .16), .005, 300); P_.append((v + c, t))
    elif kind == "crown":
        v, t = lathe([(.112, .0), (.112, .03)], 32, sz=1.14); v, t = solid(v, t, .006); P_.append((v + c + [0, .055, -.012], t))
        for k in range(11):
            a = k / 11 * 6.283; d = np.array([np.sin(a), 0, np.cos(a) * 1.14]); h = .11 if k % 2 == 0 else .06
            v, t = mesh(cap(d * .112 + [0, .02, 0], d * .125 + [0, .03 + h, 0], .01, .0015), np.minimum(d * .09, d * .15) - [.02, .0, .02], np.maximum(d * .09, d * .15) + [.02, .16, .02], .006, 60); P_.append((v + c + [0, .055, -.012], t))
    return [Piece(v, t, w, mat, col) for v, t in P_]


def headc(J):
    h, t = J; return np.array([0, h[IX["Head"]][1] + .052, h[IX["Head"]][2] + .018])


def pauldron(J, side, size=1.0, mat="metal", col=(.75, .75, .78), layers=3, spike=0, up=.02):
    """a cup over the shoulder, and plates under it that follow the arm, each a little way over the next. They go round the outside of the arm and are open on the inside, where there is no room for them"""
    h, _ = J; s = 1 if side == "L" else -1; b = "LeftArm" if side == "L" else "RightArm"; c = h[IX[b]] + [s * .012, up - .01, 0]; out = []; col = np.asarray(col, float); edge = col * .8
    w = mixw(**{b: .55, ("LeftShoulder" if side == "L" else "RightShoulder"): .45}); d = U(h[IX["LeftForeArm" if side == "L" else "RightForeArm"]] - h[IX[b]])
    r = .094 * size; seg = 24; prof = [(.0005, r * 1.02), (r * .34, r * .97), (r * .64, r * .78), (r * .88, r * .48), (r * 1.0, r * .12), (r * 1.05, -r * .20)]; v, t = lathe(prof, seg); A = axis([s * .75, .66, 0]); v = v @ A.T + c; p = Piece(v, t, w, mat, col); f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); p.t = t if np.einsum("ij,ij->i", f, v[t].mean(1) - c).sum() > 0 else t[:, ::-1]; p.keep = True; out.append(p)
    out.append(roll(v[-seg:], p, np.tile(w, (seg, 1)), np.tile(edge, (seg, 1)), .0055, True, 4)); inner = Piece(np.concatenate([v[-seg:], (v[-seg:] - c) * .72 + c + A[:, 1] * r * .16]), quads(grid(2, seg)), w, mat, col * .4); g = np.cross(inner.v[inner.t[:, 1]] - inner.v[inner.t[:, 0]], inner.v[inner.t[:, 2]] - inner.v[inner.t[:, 0]]) @ A[:, 1]; inner.t = inner.t if g.sum() < 0 else inner.t[:, ::-1]; inner.keep = True; out.append(inner)
    o = np.array([s * 1.0, .55, 0]); o = U(o - d * (o @ d)); z = np.cross(d, o); m = 15; w1 = mixw(**{b: 1.0})
    for k in range(1, layers):
        reach = np.linspace(-1, 1, m) * (1.95 - k * .16); R0, R1 = (.090 - k * .0035) * size, (.0955 - k * .0035) * size; t0, t1 = (.018 + .036 * k) * size, (.066 + .036 * k) * size; pts = []
        for q in (0, .34, .68, 1): R = R0 + (R1 - R0) * q; tip = 1 - .28 * np.abs(reach / 1.95) ** 3; at = t0 + (t1 - t0) * q * tip + (1 - tip) * .012; pts.append(c + np.outer(at, d) + R * (np.outer(np.cos(reach), o) + np.outer(np.sin(reach), z)))
        v = np.concatenate(pts); t = quads(grid(4, m, False)); f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); mid = c + np.outer((v[t].mean(1) - c) @ d, d); t = t if np.einsum("ij,ij->i", f, v[t].mean(1) - mid).sum() > 0 else t[:, ::-1]; v2, t2 = solid(v, t, .004); p = Piece(v2, t2, w1, mat, col * (1 - .03 * k)); fixout(p, c + d * (t0 + t1) / 2); p.keep = True; out.append(p); out.append(roll(pts[-1], p, np.tile(w1, (m, 1)), np.tile(edge, (m, 1)), .005, False, 4))
    for k in range(spike):
        a = (k - (spike - 1) / 2) * .55; q = U([s * .62, .78, np.sin(a) * .8]); v, t = mesh(path([c + q * .08 * size, c + q * .15 * size, c + q * .2 * size + [s * -.012, .03, 0]], [.018, .011, .001]), c - .3, c + .3, .008, 70)
        out.append(Piece(v, t, w, "bone", (.8, .76, .66)))
    return out


def axis(y):
    y = U(y); x = U(np.cross([0, 0, 1], y) if abs(y[2]) < .9 else np.cross([1, 0, 0], y)); return np.stack([x, y, np.cross(x, y)], 1)
def fixout(p, c):
    n = len(p.v) // 2; o = normals(p.v, p.t)[:n]
    if np.einsum("ij,ij->i", o, p.v[:n] - c).sum() < 0: p.t = p.t[:, ::-1]


def belt(body, y, mat="leather", col=(.3, .2, .12), h=.028, off=.024, buckle=True, metal=(.7, .6, .35)):
    lip = 0
    if mat == "cloth" and off > .03: off = .033; lip = -.024  # strings, tied: they end against whoever wears them
    c, th, r = ring_at(body, y, off, 36); V = np.concatenate([np.stack([c[0] + np.sin(th) * (r + e), np.full(36, y + k), c[1] + np.cos(th) * (r + e)], 1) for k, e in ((-h * .8, -off * .9), (-h, lip), (-h * .8, .006), (h * .8, .006), (h, lip), (h * .8, -off * .9))])
    out = [Piece(V, quads(grid(6, 36)), mixw(Hips=.6, LowerBack=.4), mat, col)]; out[0].belt = True
    if buckle:
        z = c[1] + r[18] + .012; k = np.array([(-.030, -.024), (-.030, .024), (-.022, .033), (.022, .033), (.030, .024), (.030, -.024), (.022, -.033), (-.022, -.033)]) * min(1.0, h / .028) ** .5; bk = Piece(np.zeros((1, 3)), np.zeros((0, 3), int), mixw(Hips=.6, LowerBack=.4), "metal", metal); w1 = lambda n: np.tile(mixw(Hips=.6, LowerBack=.4), (n, 1)); shade = lambda n: np.tile(np.asarray(metal, float), (n, 1))
        ends = np.array([(-.030, .0, .003), (-.008, .001, .004), (.014, .001, .003), (.034, .0, .005)]); out += [roll(np.c_[k[:, 0], k[:, 1] + y, np.full(8, z)], bk, w1(8), shade(8), .0058, True), roll(ends + [0, y, z], bk, w1(4), shade(4) * .9, .0036)]
        for q in out[-2:]: q.clasp = True
    return out


def rigid(f, lo, hi, res, tris, bone, mat, col=(1, 1, 1)):
    v, t = mesh(f, lo, hi, res, tris); return Piece(v, t, one(bone) if isinstance(bone, str) else bone, mat, col)


def hood(J, mat="cloth", col=(1, 1, 1), size=1.0, deep=.05, mantle=.2, seed=0, peak=.03):
    """deep cowl with a mantle over the shoulders"""
    c = headc(J); h, _ = J; seg = 26; rows = []; W = []
    ph = np.random.default_rng(seed).uniform(0, 6.28, 2)
    # cowl: arcs from the face opening to the back of the head
    for i in range(12):
        t = i / 11; z = (.105 + deep) * (1 - t) - .15 * t; sc = np.sqrt(max(1 - ((t - .42) / .585) ** 2, .012)) if t > .42 else 1 - (.42 - t) * .22
        hw_ = 2.35 + (np.pi - 2.35) * np.clip((t - .3) / .25, 0, 1); a = np.linspace(-hw_, hw_, seg); rx = .118 * size * sc * (i < 11); ry = .142 * size * sc
        x = np.sin(a) * rx; y = np.cos(a) * ry; y = np.where(np.abs(a) > 1.7, y - (np.abs(a) - 1.7) * .12, y) + peak * np.exp(-(a / .5) ** 2) * (1 - t)
        rows.append(np.stack([x, y + .012 - .02 * t, np.full(seg, z) - .03 * (np.abs(a) / hw_) ** 2 * (1 - t)], 1) + c); W.append(np.tile(one("Head"), (seg, 1)))
    V = np.concatenate(rows); T = quads(grid(12, seg, False)); W = np.concatenate(W)
    v, t = solid(V, T, -.008); p = Piece(v, t, np.concatenate([W, W]), mat, col)
    n = normals(p.v, p.t)[:len(V)]
    if np.einsum("ij,ij->i", n, V - c).sum() < 0: p.t = p.t[:, ::-1]
    half = np.arange(len(p.v)) >= len(V); lining = half if np.linalg.norm(p.v[half] - c, axis=1).mean() < np.linalg.norm(V - c, axis=1).mean() else ~half; p.c = p.c.copy(); deep_ = np.tile(np.arange(len(V)) // seg, 2) / 11; p.c[lining] *= np.interp(deep_[lining], (0, .25, .7, 1), (.95, .80, .58, .46))[:, None]; p.keep = True  # there is light in the front of a hood
    if mat != "ghost": e = roll(V[:seg], p, W[:seg], np.tile(np.asarray(col, float) * .88, (seg, 1)), .0050, False, 4); e = Piece(np.concatenate([p.v, e.v]), np.concatenate([p.t, e.t + len(p.v)]), np.concatenate([p.w, e.w]), mat, np.concatenate([p.c, e.c])); e.keep = True; p = e
    out = [p]
    # mantle
    sh = h[IX["LeftArm"]]; th = np.linspace(-np.pi, np.pi, 40, endpoint=False); V, W = [], []
    ny = h[IX["Neck"]][1]
    for i in range(8):
        t = i / 7; y = ny + .06 - (ny + .06 - (sh[1] - mantle + .06)) * t ** 1.35; rx = .085 + (sh[0] + .055 - .085) * min(1, t * 1.7) ** .8 + .03 * t; rz = .1 + .075 * min(1, t * 1.6) + .015 * t
        f = .012 * t * (np.sin(th * 8 + ph[0]) + .6 * np.sin(th * 15 + ph[1])); yy = y - .035 * t * np.abs(np.cos(th)) - .038 * np.clip(np.cos(th), 0, 1) ** 2 * (1 - t) ** 2  # lower under the chin
        V.append(np.stack([np.sin(th) * (rx + f), yy, np.cos(th) * (rz + f) + h[IX["Neck"]][2] - .012], 1))
        w = np.zeros((40, NB)); s = np.clip(np.sin(th) * t * 1.1, -1, 1); w[:, IX["LeftArm"]] = np.clip(s, 0, 1) * .38; w[:, IX["RightArm"]] = np.clip(-s, 0, 1) * .38; w[:, IX["Neck"]] = (1 - t) * .5; w[:, IX["Spine1"]] = 1 - w.sum(1); W.append(w)
    V = np.concatenate(V); q = Piece(V, quads(grid(8, 40))[:, ::-1], np.concatenate(W), mat, col); q.mantle = (8, 40, ny + .055); q.keep = True; p.cowl = True; p.lit = .58; out.append(q); return out


# ------------------------------------------------------------------ skeleton
@functools.lru_cache(None)
def skull_cached(): return sdf.skull(.003, 1900)


def bones(J, gore=False):
    """a full articulated skeleton fitted to a body's joints"""
    h, t = J; H = lambda n: h[IX[n]]; T = lambda n: t[IX[n]]; out = []; BC = (.80, .74, .60)
    def add(v, tr, b, c=BC): out.append(Piece(v, tr, one(b) if isinstance(b, str) else b, "bone", c))
    (sv, st), (jv, jt) = skull_cached(); c = headc(J); add(sv * 1.02 + c, st, "Head"); add(jv * 1.02 + c, jt, "Head", (.76, .69, .54))
    for s, S, L in ((1, "Left", "L"), (-1, "Right", "R")):
        for a, b, bn, r in ((H(S + "Arm") + [s * -.004, 0, 0], H(S + "ForeArm"), S + "Arm", .0155), (H(S + "UpLeg") + [s * .012, 0, 0], H(S + "Leg"), S + "UpLeg", .0205)):
            add(*sdf.longbone(a, b, r), bn)
        a, b = H(S + "ForeArm"), H(S + "Hand"); d = U(b - a); q = U(np.cross(d, [0, 1, 0])) * .012
        add(*sdf.longbone(a + q, b + q * .9, .0102), S + "ForeArm"); add(*sdf.longbone(a - q, b - q * .9, .0092), S + "ForeArm")
        a, b = H(S + "Leg"), H(S + "Foot"); add(*sdf.longbone(a, b, .018), S + "Leg"); add(*sdf.longbone(a + [s * .026, -.02, -.01], b + [s * .018, .01, -.01], .007), S + "Leg")
        add(*mesh(ell(H(S + "Leg") + [0, .012, .03], (.02, .023, .012)), H(S + "Leg") - .06, H(S + "Leg") + .08, .007, 60), S + "UpLeg")
        # clavicle, scapula
        add(*mesh(path([H(S + "Shoulder") + [s * -.005, .006, .045], H(S + "Shoulder") * .5 + H(S + "Arm") * .5 + [0, .03, .03], H(S + "Arm") + [s * -.01, .026, 0]], [.009, .0065, .009]), np.minimum(H(S + "Shoulder"), H(S + "Arm")) - .05, np.maximum(H(S + "Shoulder"), H(S + "Arm")) + [.05, .06, .07], .006, 120), S + "Shoulder")
        sc = H(S + "Arm") * [.62, 1, 1] + [0, -.06, -.085]; add(*mesh(uni(ell(sc, (.046, .075, .007)), cap(sc + [s * -.04, .03, -.012], sc + [s * .055, .07, .02], .007), k=.012), sc - .11, sc + .11, .007, 160), S + "Shoulder")
        # hand: metacarpals and fingers
        hd, K0, M0 = H(S + "Hand"), H(S + "FingerBase"), H(S + "HandFinger1"); d = U(M0 - K0); th = T(L + "Thumb") - hd; th = U(th - d * (th @ d)); n_ = np.cross(d, th); th = U(th - n_ * (th @ n_)); kl = np.linalg.norm(M0 - K0)
        P0 = hd + d * .012; fs = []
        for k in range(4):
            o = th * (.024 - k * .0165); K = K0 + d * (-.002, .003, 0, -.007)[k] + o; add(*mesh(uni(cap(P0 + o * .55, K, .0055, .005), sph(K, .0078), k=.005), np.minimum(P0, K) - .03, np.maximum(P0, K) + .03, .0045, 60), S + "Hand", BC)
            ln = (.9, 1.0, .96, .78)[k]; m = K + d * kl * ln; e = m + d * kl * ln * .95
            add(*mesh(uni(cap(K, m, .0048), sph(m, .0064), k=.004), np.minimum(K, m) - .02, np.maximum(K, m) + .02, .0045, 44), S + "FingerBase", BC); add(*mesh(uni(cap(m, e, .0046, .0026), sph(m + (e - m) * .52, .0052), k=.004), np.minimum(m, e) - .02, np.maximum(m, e) + .02, .0045, 44), S + "HandFinger1", BC)
        a = P0 + th * .012; b = a + th * .035 + d * .035; e = b + d * .034 + th * .008; add(*mesh(uni(cap(a, b, .0056), sph(b, .0072), cap(b, e, .005, .003), k=.004), np.minimum(a, e) - .02, np.maximum(a, e) + .02, .0045, 70), L + "Thumb", BC)
        add(*mesh(ell(hd + d * .008, (.024, .017, .02)), hd - .05, hd + .06, .006, 70), S + "Hand")
        # foot
        an = H(S + "Foot"); to = T(S + "ToeBase") + [0, .0, .03]
        ft = [ell(an + [0, -.03, -.045], (.019, .026, .034)), ell(an + [0, -.01, .02], (.024, .022, .035))] + [path([an + [(k - 2) * .008, -.018, .035], np.array([an[0] + s * .012 + (k - 2) * .016, .022, an[2] + .115]), np.array([an[0] + s * .014 + (k - 2) * .0185, .01, an[2] + .175 - abs(k - (1.2 if s > 0 else 2.8)) * .012])], [.0075, .0075, .005]) for k in range(5)]
        add(*mesh(uni(*ft, k=.007), an - [.07, .09, .1], an + [.07, .04, .22], .006, 420), S + "Foot")
    # spine
    P_ = [H("Hips") + [0, .02, -.035], H("LowerBack") + [0, 0, -.03], H("Spine") + [0, 0, -.035], H("Spine1") + [0, 0, -.045], H("Neck") + [0, -.02, -.035], H("Neck1") + [0, 0, -.022], H("Head") + [0, .01, -.01]]
    BN = ["Hips", "LowerBack", "Spine", "Spine1", "Neck", "Neck1"]; N = [2, 4, 4, 6, 2, 2]
    for i, n in enumerate(N):
        for k in range(n):
            p = P_[i] * (1 - k / n) + P_[i + 1] * (k / n); r = .0245 - .0011 * (i * 2 + k * .3); hh = np.linalg.norm(P_[i + 1] - P_[i]) / n * .47
            f = uni(ell(p, (r, hh, r * .9)), cap(p, p + [0, -.016, -.042], .0065, .0045), mirror(cap(p + [0, 0, -.012], p + [.032, .002, -.02], .0055, .0035)), k=.006); add(*mesh(f, p - .06, p + .05, .0065, 90), BN[i])
    # ribs
    s1, sn = H("Spine")[1] + .0, H("Neck")[1] - .045; stz = H("Spine1")[2] + .125
    for i in range(10):
        q = i / 9; y = sn - (sn - s1 + .035) * q; w_ = .075 + .072 * np.sin(min(1, q * 1.5 + .12) * np.pi * .62); dp = .07 + .045 * np.sin(min(1, q * 1.3) * np.pi * .7); zc = H("Spine1")[2] + .012
        dr = .035 + .04 * q; en = .93 if i < 7 else .78 - (i - 7) * .11; a = np.linspace(.16, np.pi * en, 9)
        pts = [np.array([np.sin(x) * w_, y - dr * (1 - np.cos(x)) * .7 + (.02 * max(0, x - 2.2)), zc - np.cos(x) * dp]) for x in a]; f = path(pts, [.0075] * 9)
        b = "Spine1" if i < 6 else "Spine"
        for m in (1, -1):
            Q = [p * [m, 1, 1] for p in pts]; v, tr = mesh(path(Q, [.009, .0085] + [.0078] * 7), np.min(Q, 0) - .012, np.max(Q, 0) + .012, .0058, 130); add(v, tr, b)
    add(*mesh(uni(box((0, sn - .1, stz + .004), (.017, .085, .006), .005), box((0, sn - .012, stz - .014), (.028, .022, .007), .006), k=.012), (-.05, sn - .23, stz - .05), (.05, sn + .03, stz + .04), .007, 150), "Spine1")
    # pelvis
    p = H("Hips") + [0, .03, -.01]; f = mirror(uni(sub(ell(p + [.075, .02, -.012], (.062, .078, .05), np.array([[.88, .25, -.4], [-.2, .97, .1], [.42, 0, .9]])), ell(p + [.045, .05, .035], (.075, .085, .055)), k=.008), path([p + [.09, -.055, .0], p + [.045, -.085, .045], p + [0, -.075, .055]], [.02, .012, .012]), path([p + [.09, -.055, -.01], p + [.05, -.115, -.015], p + [.03, -.1, .03]], [.018, .013, .009]), k=.014)); f = uni(f, ell(p + [0, .0, -.05], (.036, .062, .018)), k=.02)
    add(*mesh(f, p - [.17, .15, .11], p + [.17, .13, .1], .0065, 1000), "Hips")
    return out

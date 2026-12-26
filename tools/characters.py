"""The cast. Each function returns the pieces of one character."""
import sys, os
from multiprocessing import Pool
import numpy as np
import charkit as K, mhbody as mh, sdf, hairdo as HD
from coat import coat
from charkit import *
from glb import GLB

GOLD, STEEL, IRON, DARK = (.85, .62, .25), (.72, .74, .78), (.42, .42, .44), (.17, .17, .2)
R_ = np.random.default_rng


def eyes(b, col=(.35, .5, .6), glow=False):
    out = []
    for s in "lr":
        f = BG[f"helper-{s}-eye"]; v, t, uv = compact(b, quads(BF[f]), BUV) if False else (*compact(b, quads(BF[f])), None); c = v.mean(0); r = np.linalg.norm(v - c, axis=1).max()
        p = Piece(v, t, one("Head"), "eye", col); p.uv = (v - c)[:, :2] / r * .5 + .5; front = (v - c)[:, 2] > 0; p.uv[~front] = 0; out.append(p)
    return out


def eyepos(b): return b[np.unique(BF[BG["helper-l-eye"]])].mean(0)


def _no_head(g): return fweights()[g][:, [IX[n] for n in ("Head", "Neck", "Neck1", "Spine1", "Spine")]].sum(1) < .3
def skin(b, parts, tone, extra_hide=None):
    f = region(b, parts)
    if parts is FACE:
        ny = mh.joints(b)[0][IX["Neck"]][1]; g = mh.group_faces("body"); ct = centroid(b)[g]; f = np.union1d(f, g[(ct[:, 1] > ny - .075) & (np.abs(ct[:, 0]) < .13)])
    else:  # a hand goes on for a bit inside its sleeve
        g = mh.group_faces("body"); g = g[_no_head(g)]
        for _ in range(3): on = np.zeros(len(b), bool); on[BF[f]] = True; f = np.union1d(f, g[on[BF[g]].any(1)])
    if extra_hide is not None: f = f[~extra_hide(centroid(b)[f])]
    # split vertices on uv seams
    q = BF[f]; qu = BFUV[f]; T = np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]]); TU = np.concatenate([qu[:, [0, 1, 2]], qu[:, [0, 2, 3]]])
    ok = (T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 0] != T[:, 2]); T, TU = T[ok], TU[ok]
    key = T.astype(np.int64) * 100000 + TU; u, inv = np.unique(key, return_inverse=True); vi, ui = u // 100000, u % 100000
    p = Piece(b[vi], inv.reshape(T.shape), WT[vi], "skin", tone); p.uv = np.stack([BUV[ui][:, 0], 1 - BUV[ui][:, 1]], 1); n = normals(b, quads(BF[BG["body"]])); p.n = n[vi]; return p


CARVED = False  # in stone, for the statues: hair in one piece
def carved(b, J, col, length, layers, beard, long, scalp, cut):
    e = eyepos(b); hd = J[0][IX["Head"]]; out = []; ec = np.array([0, e[1], 0])
    def sc(c): return ((c[:, 1] > e[1] + .062 + cut) | ((c[:, 2] < e[2] - .085 - cut) & (c[:, 1] > e[1] - .055))) & ~((np.abs(c[:, 0]) > .071) & (c[:, 1] < e[1] + .02) & (c[:, 2] > e[2] - .115))
    def bd(c):
        m = (c[:, 2] > e[2] - .075) & (c[:, 1] < e[1] - .042) & (c[:, 1] > e[1] - .135); mouth = (np.abs(c[:, 0]) < .027) & (np.abs(c[:, 1] - (e[1] - .071)) < .009) & (c[:, 2] > e[2] - .02)
        nose = (np.abs(c[:, 0]) < .022) & (c[:, 1] > e[1] - .054) & (c[:, 2] > e[2]); cheek = (c[:, 1] > e[1] - .06) & (np.abs(c[:, 0]) > .028) & (np.abs(c[:, 0]) < .056); return m & ~mouth & ~nose & ~cheek
    for on, ln, test, n in ((scalp, length, sc, layers), (beard > 0, beard, bd, 5)):
        if not on: continue
        f = region(b, ["Head", "Neck1", "Neck"], test=test)
        for k in range(n):
            q = (k + .4) / n; p = shell(b, f, ln * q, 1, .0, "hair", col); m = len(p.v)
            if test is bd: p.v = p.v + np.array([0, -.9, .28]) * (ln * q) * np.clip((e[1] - .06 - p.v[:, 1]) / .05, 0, 1)[:, None] * 1.4
            else: p.v[:, 1] -= ln * q * .35 * np.clip((e[1] + .05 - p.v[:, 1]) / .05, 0, 1)
            p.uv = np.stack([np.arctan2(p.v[:, 0], p.v[:, 2] - e[2] + .09) * 2.2, p.v[:, 1] * 3], 1); bd_ = np.unique(boundary(p.t)) if len(p.t) else np.zeros(0, int); dist = np.full(m, 9.0); dist[bd_] = 0
            for _ in range(4):
                for i_, j_ in ((0, 1), (1, 2), (2, 0)): np.minimum.at(dist, p.t[:, i_], dist[p.t[:, j_]] + 1); np.minimum.at(dist, p.t[:, j_], dist[p.t[:, i_]] + 1)
            p.uv2 = np.stack([q + np.interp(dist, [0, 1, 2, 3, 4], [1.5, .8, .38, .14, 0]), np.zeros(m)], 1); out.append(p)
    if long:
        hc = np.array([0, e[1] + .02, e[2] - .085]); sg, n = 30, 16; bk = b[np.unique(BF[region(b, TORSO)])]
        for k in range(3):
            A = np.linspace(-2.25 + k * .1, 2.25 - k * .1, sg); V, W, tt = [], [], []; ph = R_(k).uniform(0, 6.28, 3)
            A0 = A
            for i in range(n):
                t = i / (n - 1); g = .012 + k * .007; A = A0 * (1 + .397 * np.clip(1 - max(0, t - .12) / .3, 0, 1))
                if t < .42:
                    q = t / .42 * np.pi * .5; rr = np.sin(q); y = np.full(sg, hc[1] + (.1 + g) * np.cos(q)); rx, rz = (.08 + g) * rr, (.1 + g) * rr
                else:
                    q = (t - .42) / .58; y = hc[1] - q * .42 - .02 * np.cos(A * 6 + ph[0]) * q; rx, rz = .08 + g + .035 * q, .1 + g - .02 * q
                f = .006 * np.sin(A * 13 + ph[1] + t * 3) * t; x = np.sin(A) * (rx + f); z_ = hc[2] - np.cos(A) * (rz + f)
                if t > .42:
                    for m in range(sg):
                        s_ = (np.abs(bk[:, 1] - y[m]) < .03) & (np.abs(bk[:, 0] - x[m]) < .03)
                        if s_.any() and y[m] < J[0][IX["Neck"]][1] + .05:
                            if np.cos(A[m]) > 0: z_[m] = min(z_[m], bk[s_][:, 2].min() - .022 - k * .006)
                            else: z_[m] = max(z_[m], bk[s_][:, 2].max() + .022 + k * .006)
                V.append(np.stack([x, y, z_], 1)); w = np.zeros((sg, NB)); q = max(0, (t - .5) / .5); w[:, IX["Head"]] = 1 - q; w[:, IX["Spine1"]] = q; W.append(w); tt.append(np.full(sg, t))
            V = np.concatenate(V); T = quads(grid(n, sg, False)); nn = normals(V, T)
            if np.einsum("ij,ij->i", nn, V - hc).sum() < 0: T = T[:, ::-1]
            t = np.concatenate(tt); p = Piece(V, T, np.concatenate(W), "hair", np.array(col) * (1 - .12 * (2 - k))); p.uv = np.stack([np.tile(A * 1.6, n), t * 1.2], 1); p.uv2 = np.stack([np.clip(.12 + k * .16 + np.clip(t - .75, 0, 1) * 1.8, 0, 1), np.zeros(len(t))], 1); out.append(p)
    return out


def bun_(c, at, r, col):
    """wound up and pinned"""
    q = c + np.array(at); return [rigid(sph(q, r * .90), q - r * 1.2, q + r * 1.2, .011, 160, "Head", "hair", np.array(col) * .7)] + ([] if CARVED else [HD.bun(q, r, np.array(at), col, 7)])


def hair(b, J, col=(.2, .13, .08), length=.016, layers=3, beard=0.0, long=False, scalp=True, cut=0.0, style=""):
    if CARVED: return carved(b, J, col, length, layers, beard, long, scalp, cut)
    e = eyepos(b); hd = J[0][IX["Head"]]; out = []; ec = np.array([0, e[1], 0])
    def sc(c):
        x, y, z = np.abs(c[:, 0]), c[:, 1] - e[1], c[:, 2] - e[2]; brow = y > .018 + .044 * np.clip((z + .058) / .044, 0, 1) + cut; behind = (z < -.085 - cut) & (y > -.055); side = (beard > 0) & (x > .058) & (np.abs(z + .066) < .011) & (y > -.05); ear = (x > .071) & (y < .02) & (z > -.115) & ~side; return (brow | behind | side) & ~ear
    def bd(c):
        m = (c[:, 2] > e[2] - .075) & (c[:, 1] < e[1] - .042) & (c[:, 1] > e[1] - .135); mouth = (np.abs(c[:, 0]) < .027) & (np.abs(c[:, 1] - (e[1] - .071)) < .009) & (c[:, 2] > e[2] - .02)
        nose = (np.abs(c[:, 0]) < .022) & (c[:, 1] > e[1] - .054) & (c[:, 2] > e[2]); cheek = (c[:, 1] > e[1] - .06) & (np.abs(c[:, 0]) > .028) & (np.abs(c[:, 0]) < .056); return m & ~mouth & ~nose & ~cheek
    for on, ln, test, n in ((scalp, min(length, .009), sc, 1), (beard > 0, .006, bd, 1)):
        if not on: continue
        f = region(b, ["Head", "Neck1", "Neck"], test=test)
        for k in range(n):
            q = (k + .4) / n; p = shell(b, f, ln * q, 1, .0, "hair", np.array(col) * .84); m = len(p.v)
            if test is bd: p.v = p.v + np.array([0, -.9, .28]) * (ln * q) * np.clip((e[1] - .06 - p.v[:, 1]) / .05, 0, 1)[:, None] * 1.4
            else: p.v[:, 1] -= ln * q * .35 * np.clip((e[1] + .05 - p.v[:, 1]) / .05, 0, 1)
            p.uv = np.stack([np.arctan2(p.v[:, 0], p.v[:, 2] - e[2] + .09) * 2.2, p.v[:, 1] * 3], 1); bd_ = np.unique(boundary(p.t)) if len(p.t) else np.zeros(0, int); dist = np.full(m, 9.0); dist[bd_] = 0
            for _ in range(4):
                for i_, j_ in ((0, 1), (1, 2), (2, 0)): np.minimum.at(dist, p.t[:, i_], dist[p.t[:, j_]] + 1); np.minimum.at(dist, p.t[:, j_], dist[p.t[:, i_]] + 1)
            p.uv2 = np.stack([q + np.interp(dist, [0, 1, 2, 3, 4], [1.5, .8, .38, .14, 0]), np.zeros(m)], 1); out.append(p)
    sk = HD.Skull(b, J); seed = int(abs(np.sum(np.array(col) * (131, 977, 3571))) * 100 + length * 9e4 + beard * 5e4) % 99991
    if scalp:
        f = region(b, ["Head", "Neck1", "Neck"], test=sc)
        if long: out.append(HD.fall(b, J, sk, f, e, col, J[0][IX["Neck"]][1] - .19, seed, (0, .016, -.016)[seed % 3]))
        else: out.append(HD.crop(b, J, sk, f, e, col, length * 2.2 + .020, style or ("crop", "back", "part", "back", "left")[seed % 5], seed))
    if beard > 0: out.append(HD.beard(b, J, sk, region(b, ["Head", "Neck1", "Neck"], test=bd), e, col, beard, seed + 1))
    return out


def sleeves(b, J, mat="cloth", col=(1, 1, 1), flare=.075, length=1.0, start=.0, tatter=0.0, seed=0):
    """wide sleeves from the elbow down, over whatever is on the arm. The lining is a piece by itself: as one with the outside, it came through to it when the engine made the model simpler for the distance"""
    out = []; r = R_(seed)
    for s, S in ((1, "Left"), (-1, "Right")):
        n = 9; sg = 20; th = np.linspace(-np.pi, np.pi, sg, endpoint=False); R, a, A, L, _, _ = girth(b, J, S, ("ForeArm", "Hand", "Arm"), np.linspace(0, .9, n), th); d = A[:, 1]; a0 = a + d * start; V, W, tt = [], [], []; dn = A.T @ np.array([0, -.3, -1.]); dn[1] = 0; dn = U(dn)
        for i in range(n):
            t = i / (n - 1); under = np.clip((np.sin(th) * dn[0] + np.cos(th) * dn[2]) * .5 + .5, 0, 1); rr = np.maximum(.040 + .010 * min(1, t * 4), R[i] + .0205 + .0085 * min(1, t * 4) - .012 * t) + flare * t ** 1.6 * (.12 + .88 * under ** 1.5) + .006 * np.sin(th * 5 + i * .3) * t; p = np.stack([np.sin(th) * rr, np.full(sg, t * L * length), np.cos(th) * rr], 1)
            w_ = np.clip((np.sin(th) * dn[0] + np.cos(th) * dn[2]), 0, 1) * t ** 1.5 * flare * 1.9; p[:, 0] += dn[0] * w_; p[:, 2] += dn[2] * w_
            if i == n - 1: p[:, 1] += tatter * r.uniform(-.2, 1, sg)
            V.append(p @ A.T + a0); w = np.zeros((sg, NB)); w[:, IX[S + "ForeArm"]] = 1; e = max(0, .25 - t) * 2; w[:, IX[S + "Arm"]] = e; w[:, IX[S + "ForeArm"]] = 1 - e; W.append(w); tt.append(np.full(sg, t))
        V = np.concatenate(V); T = quads(grid(n, sg)); ray = V - (a + d * ((V - a) @ d)[:, None]); T = T if np.einsum("ij,ij->i", normals(V, T), ray).sum() > 0 else T[:, ::-1]; W = np.concatenate(W); p = Piece(V, T, W, mat, col); p.keep = True; p.hem = np.concatenate(tt); q = Piece(V - normals(V, T) * .007, T[:, ::-1], W, mat, np.asarray(col, float) * .5); q.keep = True; q.hem = np.concatenate(tt); out += [p, q]
        for i in (0, n - 1): e = roll(V[i * sg:(i + 1) * sg] - normals(V, T)[i * sg:(i + 1) * sg] * .0035, p, W[i * sg:(i + 1) * sg], np.tile(np.asarray(col, float) * (.9 if i else 1.0), (sg, 1)), .0055 if i else .003, True, 4); e.hem = np.full(len(e.v), float(i > 0)); out.append(e)
    return out


def limb(b, bones, off=.012, sm=3, mat="cloth", col=(1, 1, 1), names=("body",), test=None, thick=.006, thr=.5):
    return shell(b, region(b, bones, names, thr, test), off, sm, thick, mat, col)


def boots(b, J, col=(.2, .13, .09), top=.62, mat="leather"):
    kn = J[0][IX["LeftLeg"]][1]; ay = J[0][IX["LeftFoot"]][1]; out = []; t0 = max(.03, (kn - kn * top) / (kn - ay))
    if kn * top > ay + .03:
        for S in ("Left", "Right"): out += bracer(b, J, S, col, mat, .021, t0, .98, seg=18, n=max(4, int(round((1 - t0) * 9))), flare=.005, bone=("Leg", "Foot", "UpLeg"), ends=(0,))
    for s, S in ((1, "Left"), (-1, "Right")):
        an = J[0][IX[S + "Foot"]]; ax, az = an[0], an[2]; f = uni(ell((ax, .05, az - .03), (.045, .058, .055)), ell((ax + s * .004, .036, az + .06), (.047, .042, .085)), ell((ax + s * .01, .03, az + .135), (.05, .033, .065)), cap((ax, .05, az - .01), (ax - s * .003, ay + .05, az - .012), .052, .05), k=.03)
        f = sub(f, box((ax, -.05, az), (.3, .05, .5)), k=.003); v, t = mesh(f, (ax - .1, -.01, az - .12), (ax + .1, ay + .13, az + .23), .0105, 420); out.append(Piece(v, t, mixw(**{S + "Foot": 1}), mat, col)); w = np.clip((v[:, 1] - ay) / .05, 0, 1)[:, None]; out[-1].w = one(S + "Foot") * (1 - w) + one(S + "Leg") * w
        q = np.clip((v[:, 2] - az - .12) / .04, 0, 1)[:, None]; out[-1].w = out[-1].w * (1 - q) + one(S + "ToeBase") * q
        e = v[v[:, 1] < .05][:, [0, 2]]; c = e.mean(0); g = np.arange(18) / 18 * 2 * np.pi; D = np.stack([np.sin(g), np.cos(g)], 1); L_ = np.array([np.max((e - c) @ x) for x in D]); P2 = []  # the sole: the outline of the shoe, a finger's breadth wider
        for k in range(18): x, y = D[k], D[(k + 1) % 18]; P2.append(c + np.linalg.solve(np.array([x, y]), np.array([L_[k], L_[(k + 1) % 18]]) + .002))
        P2 = np.array(P2); B_ = np.concatenate([np.c_[P2[:, 0], np.full(18, y), P2[:, 1]] for y in (-.001, .013)] + [np.c_[c[0] + (P2[:, 0] - c[0]) * .8, np.full(18, .017), c[1] + (P2[:, 1] - c[1]) * .8]]); T_ = np.concatenate([quads(grid(3, 18)), np.array([(0, k + 1, k) for k in range(1, 17)])]); f = np.cross(B_[T_[:, 1]] - B_[T_[:, 0]], B_[T_[:, 2]] - B_[T_[:, 0]]); m = np.array([c[0], .006, c[1]]); T_ = np.where((np.einsum("ij,ij->i", f, B_[T_].mean(1) - m) > 0)[:, None], T_, T_[:, ::-1])
        w = np.clip((B_[:, 2] - az - .12) / .04, 0, 1)[:, None]; p = Piece(B_, T_, one(S + "Foot") * (1 - w) + one(S + "ToeBase") * w, mat, np.array(col) * .5); p.keep = True; out.append(p)
    return out


def tabard(b, J, col, bot=.5, w=.17, mat="cloth", emblem=True, tatter=0.0, seed=0, sides=(1, -1), topy=None, slope=.42):
    """front and back panel over the torso"""
    h, _ = J; out = []; r = R_(seed); f = region(b, TORSO + LEGU); vv = b[np.unique(BF[f])]; top = h[IX["Neck"]][1] - .035 if topy is None else topy; wy = h[IX["Hips"]][1]
    for s in sides:
        n = 18; m = 9; V, W, tt = [], [], []; u = np.linspace(-1, 1, m); prev = None
        for i in range(n):
            t = i / (n - 1); y = top + (bot - top) * t; ww = w * (.62 + .38 * min(1, t * 3)) + .03 * max(0, t - .5); x = u * ww; z = []
            for q in x:
                k = (np.abs(vv[:, 1] - y) < .035) & (np.abs(vv[:, 0] - q) < .035); z.append((vv[k][:, 2] * s).max() if k.any() else np.nan)
            z = np.array(z); z = np.where(np.isnan(z), np.nanmax(z) if (~np.isnan(z)).any() else 0, z)
            z = z + .056
            if y < wy: z = np.maximum(z, prev - .004) if prev is not None else z; z = z * .3 + z.max() * .7
            prev = z; z = z + max(0, wy - y) * slope; yy = np.full(m, y)
            if i == n - 1: yy = yy + tatter * r.uniform(0, 1, m)
            V.append(np.stack([x, yy, z * s], 1)); wt = np.zeros((m, NB)); yc = (y - wy)
            if y >= wy:
                k = np.clip(yc / (h[IX["Spine1"]][1] - wy), 0, 1); wt[:, IX["Hips"]] = np.clip(1 - k * 3, 0, 1); wt[:, IX["LowerBack"]] = np.clip(1 - abs(k - .33) * 3, 0, 1); wt[:, IX["Spine"]] = np.clip(1 - abs(k - .66) * 3, 0, 1); wt[:, IX["Spine1"]] = np.clip((k - .66) * 3, 0, 1)
            else: wt = legw(V[-1], J, wy, bot, .55)
            W.append(wt); tt.append(np.full(m, t))
        V = np.concatenate(V); V = smooth(V, quads(grid(n, m, False)), 2); T = quads(grid(n, m, False)); T = T if s < 0 else T[:, ::-1]; v, t = solid(V, T, .004); t_ = np.concatenate(tt * 2)
        p = Piece(v, t, np.concatenate([*W, *W]), mat, col)
        nn = normals(p.v, p.t)[:len(V)]
        if (nn[:, 2] * s).sum() < 0: p.t = p.t[:, ::-1]
        p.uv = np.tile(np.stack([np.tile(u, n) * .5 + .5, np.repeat(np.linspace(0, 1, n), m) * (top - bot) / (2 * w)], 1), (2, 1)); p.hem = t_; p.flag = 1.0 if emblem else 0.0; p.panel = (n, m, s); out.append(p)
    return out


def plate(b, J, col=STEEL, trim=GOLD, arms=True, legs=True, helm=None, pauld=1.0, spike=0, gaunt=True):
    out = []; h, _ = J; sh = h[IX["LeftArm"]]; wy = h[IX["LowerBack"]][1]
    out += cuirass(b, J, col, wy + .015)
    for k in range(3):
        y = wy + .01 - k * .042; c, th, r = ring_at(b, y, .034 + k * .013, 36); V = np.concatenate([np.stack([c[0] + np.sin(th) * (r + e), np.full(36, y + q), c[1] + np.cos(th) * (r + e)], 1) for q, e in ((.012, -.030 - k * .012), (.02, -.004), (.012, .0), (-.03, .006), (-.034, .001), (-.026, -.030 - k * .012))]); w = mixw(Hips=.75, LowerBack=.25); out.append(Piece(V, quads(grid(6, 36))[:, ::-1], w, "metal", np.array(col) * (.96 - k * .05)))
    for s, S in ((1, "L"), (-1, "R")): out += pauldron(J, S, pauld, "metal", col, 3, spike)
    if arms:
        for S in ("Left", "Right"): out += bracer(b, J, S, col, "metal", .016, .10, .90) + bracer(b, J, S, col, "metal", .016, .22, .86, n=7, bone=("Arm", "ForeArm", "Shoulder"))
        for S in ("Left", "Right"): c = h[IX[S + "ForeArm"]]; v, t = mesh(ell(c, (.053, .053, .053)), c - .07, c + .07, .014, 160); out.append(Piece(v, t, one(S + "ForeArm"), "metal", col))
    ny = h[IX["Neck"]][1]; out.append(shell(b, region(b, TORSO + NECK + ARMU, thr=.4, test=lambda c: (c[:, 1] > sh[1] - .09) & (c[:, 1] < ny + .035) & (np.abs(c[:, 0]) < sh[0] + .03)), .014, 4, .006, "mail", (.5, .5, .53)))
    if gaunt:
        out.append(limb(b, HAND, .0065, 2, "leather", DARK))
        for S in ("Left", "Right"): out += bracer(b, J, S, np.array(col) * .9, "metal", .024, .72, 1.03, n=7, flare=.020)
    if legs:
        for S in ("Left", "Right"): out += bracer(b, J, S, col, "metal", .015, .12, .90, seg=26, bone=("Leg", "Foot", "UpLeg")) + bracer(b, J, S, col, "metal", .015, .26, .90, seg=28, bone=("UpLeg", "Leg", "Hips"))
        for S in ("Left", "Right"): c = h[IX[S + "Leg"]] + [0, .01, .018]; v, t = mesh(uni(ell(c, (.06, .062, .06)), cap(c + [0, .02, .05], c + [0, -.03, .056], .014), k=.02), c - .09, c + .1, .014, 200); out.append(Piece(v, t, one(S + "Leg"), "metal", col))
        out += boots(b, J, np.array(col) * .85, .1, "metal")
    v, t = lathe([(.125, -.05), (.095, -.012), (.09, .02), (.085, .055)], 26, sz=1.1); v, t = solid(v, t[:, ::-1], .006); c = h[IX["Neck"]]; out.append(Piece(v + c + [0, -.005, -.008], t, mixw(Spine1=.6, Neck=.4), "metal", trim)); fixout(out[-1], c)
    if helm: out += helmet(J, helm, "metal", col)
    return out


def tunic(b, J, col, bot=.62, mat="cloth", sleeve=ARMU, seed=0, off=.017, flare=.09, tatter=0.0, low=.06):
    h, _ = J; off = off + .004; wy = h[IX["LowerBack"]][1]; ny = h[IX["Neck"]][1]
    return [shell(b, region(b, TORSO + (sleeve or ARMU), thr=.62, test=lambda c: (c[:, 1] > wy - low) & (c[:, 1] < ny + .02) & (len(sleeve) > 0 or np.abs(c[:, 0]) < np.abs(h[IX["LeftArm"]][0]) * np.where(c[:, 1] > h[IX["LeftArm"]][1] - .02, .86, .95))), off, 13, .008, mat, col),
            skirt(b, J, wy + .005, bot, flare, off + .004, 32, 8, mat, col, .012, 7, tatter=tatter, seed=seed)]


def greaves(b, J, col):
    """a plate rolled round each shin, and a cup over the knee"""
    out = []; h = J[0]
    for S in ("Left", "Right"):
        c = h[IX[S + "Leg"]] + [0, .01, .018]; v, t = mesh(uni(ell(c, (.064, .062, .062)), cap(c + [0, .02, .05], c + [0, -.03, .056], .014), k=.02), c - .09, c + .1, .014, 200); out += [Piece(v, t, one(S + "Leg"), "metal", col)] + bracer(b, J, S, col, "metal", .031, .12, .86, seg=26, bone=("Leg", "Foot", "UpLeg"))
    return out
def trousers(b, col): return [limb(b, LEGU + LEGL, .012, 5, "cloth", col, thr=.45), limb(b, ["Hips", "LHipJoint", "RHipJoint"], .011, 5, "cloth", col, thr=.4)]


def fur(b, J, col=(.3, .22, .15), size=1.0, n=60, seed=3):
    """a collar of fur: a roll of pelt round the shoulders, and the hair on it, lock by lock, combed outwards and down. White fur has the black tails in it that say what it cost"""
    r = R_(seed); h, _ = J; sh = h[IX["LeftArm"]]; ny = h[IX["Neck"]]; m = 40; g = 10; A = np.arange(m) / m * 2 * np.pi; sa, ca = np.sin(A), np.cos(A)
    C = ny + np.stack([sa * (sh[0] - .022) * size, -.022 - .034 * np.abs(sa) ** 1.5 - .030 * np.clip(ca, 0, 1), ca * .108 * size - .012], 1); out_ = U(np.stack([sa * .13, 0 * sa, ca * (sh[0])], 1)); up = np.array([0, 1.0, 0]); ra, rb = .046 * size, .026 * size
    ph = np.arange(g) / g * 2 * np.pi; tilt = .75; e1 = out_ * np.cos(tilt) - up * np.sin(tilt); e2 = out_ * np.sin(tilt) + up * np.cos(tilt); at = lambda i, q: C[i] + e1[i] * (np.cos(q) * ra)[:, None] + e2[i] * (np.sin(q) * rb)[:, None]; nor = lambda i, q: U(e1[i] * (np.cos(q) / ra)[:, None] + e2[i] * (np.sin(q) / rb)[:, None])
    def wt(i): s = sa[i]; w = np.zeros((len(i), NB)); w[:, IX["LeftShoulder"]] = np.maximum(0, s) * .7; w[:, IX["RightShoulder"]] = np.maximum(0, -s) * .7; w[:, IX["Spine1"]] = 1 - w.sum(1); return w
    I_, Q_ = np.repeat(np.arange(m), g), np.tile(ph, m); V = at(I_, Q_); t = quads(grid(m, g)); t = np.concatenate([t, quads(np.array([((m - 1) * g + k, (m - 1) * g + (k + 1) % g, (k + 1) % g, k) for k in range(g)]))]); f = np.cross(V[t[:, 1]] - V[t[:, 0]], V[t[:, 2]] - V[t[:, 0]]); t = np.where((np.einsum("ij,ij->i", f, nor(I_, Q_)[t[:, 0]]) > 0)[:, None], t, t[:, ::-1])
    base = Piece(V, t, wt(I_), "fur", np.asarray(col, float) * .62); base.keep = True; base.collar = (C, rb); base.st = I_.astype(float)
    rows = np.radians([158, 136, 114, 92, 70, 48, 26, 4, -18]); k = int(n * 1.75); i0 = np.concatenate([(np.arange(k) + .5 * (j % 2) + r.uniform(-.3, .3, k)) / k * m for j in range(len(rows))]) % m; q0 = np.repeat(rows, k) + r.normal(0, .10, len(rows) * k); lo = np.floor(i0).astype(int) % m; hi = (lo + 1) % m; fr = (i0 - np.floor(i0))[:, None]
    O0 = U(out_[lo] * (1 - fr) + out_[hi] * fr); L = r.uniform(.038, .066, len(q0)) * size; Ps, Ns = [], []; wob = r.normal(0, .20, (len(q0), 3)); np_ = 4
    for j in range(np_):  # over the roll, a little way off it, and past the lower edge straight down
        t_ = j / (np_ - 1); go = q0 - t_ * L / (.036 * size); q = np.maximum(go, np.radians(-35)); P = at(lo, q) * (1 - fr) + at(hi, q) * fr; N_ = U(nor(lo, q) * (1 - fr) + nor(hi, q) * fr); free = ((q - go) * .036 * size)[:, None]
        Ps.append(P + N_ * (.0005 + (.010 * t_ + .005 * np.sin(t_ * 3.1)) * size) - up * free * .85 + O0 * free * .35 + wob * (L * t_ ** 1.3)[:, None]); Ns.append(U(N_ + O0 * .25))
    tint = np.tile(np.asarray(col, float) * 1.05, (len(q0), 1))
    if np.mean(col) > .75: tint[r.random(len(q0)) < .06] = (.05, .045, .045)
    hair_ = HD.strips(np.stack(Ps, 1), np.stack(Ns, 1), .0185 * size * r.uniform(.8, 1.3, len(q0)), r.integers(0, 4, len(q0)), np.repeat(wt(lo)[:, None], np_, 1), tint, r, .5); hair_.collar = (C, rb); hair_.st = np.repeat(i0, 2 * np_)
    return [base, hair_]


def small_skull(c, s, bone, turn=0.0, col=(.78, .72, .6)):
    (v, t), (jv, jt) = small(); a = np.array([[np.cos(turn), 0, np.sin(turn)], [0, 1, 0], [-np.sin(turn), 0, np.cos(turn)]]); w = one(bone) if isinstance(bone, str) else bone
    return Piece(v @ a.T * s + c, t, w, "bone", col)
@functools.lru_cache(None)
def small(): return sdf.skull(.0042, 520)


def halo(J, col=(1., .8, .4)):
    c = headc(J) + [0, .04, -.16]; th = np.linspace(0, 6.283, 48, endpoint=False); V = np.concatenate([np.stack([np.sin(th) * r, np.cos(th) * r, np.full(48, z)], 1) for r, z in ((.2, 0), (.215, .004), (.23, 0), (.215, -.004))] ); q = grid(4, 48); q = np.concatenate([q, np.stack([np.arange(48) + 144, (np.arange(48) + 1) % 48 + 144, (np.arange(48) + 1) % 48, np.arange(48)], 1)])
    out = [Piece(V + c, quads(q), one("Head"), "holy", col)]
    for k in range(12):
        a = k / 12 * 6.283; L = .12 if k % 2 == 0 else .06; d = np.array([np.sin(a), np.cos(a), 0]); x = np.array([np.cos(a), -np.sin(a), 0]) * .011; out.append(Piece(np.array([d * .235 - x, d * .235 + x, d * (.235 + L), d * .235 + [0, 0, .006]]) + c, [[0, 2, 1], [0, 1, 3], [1, 2, 3], [2, 0, 3]], one("Head"), "holy", col))
    return out


# ------------------------------------------------------------------ cast
CAST = {}
def cast(f): CAST[f.__name__] = f; return f
FACE = ["Head", "Neck1", "Neck"]
TONES = [(.82, .62, .5), (.74, .53, .41), (.6, .41, .3), (.88, .7, .6)]


def headless_hands(b, tone): return [skin(b, FACE, tone), skin(b, HAND, tone)]


@cast
def necromancer():
    b = mh.body(1, .45, .45, .3, .6); J = mh.joints(b); h, _ = J; BLK, PUR = (.115, .105, .125), (.16, .085, .2); wy = h[IX["LowerBack"]][1]; e = eyepos(b); o = [skin(b, FACE, (.66, .64, .62), lambda c: c[:, 1] > e[1] - .058)]
    o += tunic(b, J, BLK, .7, sleeve=ARMU + ARML, off=.018); o += sleeves(b, J, "cloth", BLK, .085, 1.02, .06, .05, 1); o.append(limb(b, HAND, .005, 2, "leather", (.1, .09, .1)))
    o.append(skirt(b, J, wy + .01, .05, .2, .034, 48, 14, "cloth", BLK, .024, 9, .34, .12, 2, back=.1)); o.append(skirt(b, J, wy - .02, .09, .1, .02, 40, 10, "cloth", PUR, .014, 7, 0, .06, 3))
    o += tabard(b, J, (.2, .11, .25), .2, .085, "rune", False, .08, 4, (1,)); o += belt(b, wy + .01, "leather", (.13, .1, .09), .034, .046, True, (.5, .47, .4))
    o += hood(J, "cloth", BLK, 1.08, .055, .13, 5, .035); o.append(cape(b, J, .1, .8, "cape", (.09, .08, .1), 6, .14, 30, 18, .075))
    # skull mask with swept horns
    (sv, st), _ = sdf.skull(.0026, 2200); c = headc(J) + [0, -.012, .012]; v, t = sv * [1.12, 1.06, 1.1] + c, st; o.append(Piece(v, t, one("Head"), "bone", (.8, .75, .62)))
    for s in (1, -1):
        o.append(rigid(sph(c + [s * .034, -.008, .075], .011), c + [s * .034, -.008, .075] - .02, c + [s * .034, -.008, .075] + .02, .005, 60, "Head", "soul", (.3, 1, .7)))
        p = [c + [s * .05, .07, .07], c + [s * .085, .13, .06], c + [s * .1, .19, .02], c + [s * .09, .235, -.03]]; o.append(rigid(sdf.noise(path(p, [.017, .014, .009, .0015]), .0015, 190), np.min(p, 0) - .03, np.max(p, 0) + .03, .0055, 240, "Head", "bone", (.42, .37, .3)))
    # rib armour and shoulders
    for p in bones(J):
        if p.w[0][IX["Spine1"]] + p.w[0][IX["Spine"]] > .9 and p.v[:, 1].max() < h[IX["Neck"]][1] - .03 and p.v[:, 2].max() > h[IX["Spine1"]][2] + .03:
            q = h[IX["Spine1"]] + [0, -.08, .0]; p.v = (p.v - q) * [1.42, 1.0, 1.62] + q; kk = p.v[p.t].mean(1)[:, 2] > q[2] - .02; p.v, p.t, p.w = compact(p.v, p.t[kk], p.w); p.c = np.tile((.74, .68, .55), (len(p.v), 1)); o.append(p)
    o += pauldron(J, "L", 1.12, "bone", (.7, .64, .52), 3, 3, .035) + pauldron(J, "R", 1.12, "bone", (.7, .64, .52), 3, 3, .035); a = h[IX["LeftArm"]]
    o.append(small_skull(a + [.05, .045, .075], .72, "LeftShoulder", .5)); o.append(small_skull(a * [-1, 1, 1] + [-.05, .045, .075], .72, "RightShoulder", -.5))
    cz = ring_at(b, wy, .06, 36); [o.append(small_skull(np.array([np.sin(x) * .175, wy - .05, np.cos(x) * .165 + .01]), .42, "Hips", x)) for x in (-.9, .9)]
    o.append(rigid(uni(box((.2, wy - .1, .06), (.022, .075, .055), .008), box((.2, wy - .1, .06), (.026, .02, .058), .004), k=.003), (.14, wy - .2, -.02), (.25, wy, .14), .009, 200, "Hips", "leather", (.28, .12, .1)))
    return b, J, o + boots(b, J, (.12, .09, .08), .8)


def militia(male, seed, tone, cloth, trous, hat, hcol):
    b = mh.body(1. if male else 0., .55, .55, .5 if male else .4, .5 if male else .45); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; o = [skin(b, FACE, tone), skin(b, HAND + ARML, tone)] + eyes(b)
    if male: o += tunic(b, J, cloth, .66, seed=seed) + trousers(b, trous)
    else: o += tunic(b, J, cloth, .7, seed=seed) + [skirt(b, J, wy, .14, .2, .026, 40, 12, "cloth", np.array(cloth) * .8, .022, 8, seed=seed)] + tabard(b, J, (.75, .7, .6), .45, .12, "cloth", False, 0, 1, (1,), wy + .02)
    o += belt(b, wy + .005, col=(.25, .16, .1)) + boots(b, J, (.24, .16, .1), .7); o += hair(b, J, hcol, .02, beard=.022 if male and seed % 2 else 0, long=not male)
    if hat == "straw":
        v, t = lathe([(.095, .1), (.1, .05), (.11, .012), (.2, -.01), (.215, -.018), (.2, -.014), (.105, .005)], 26, sz=1.1); v2, t2 = lathe([(.0005, .115), (.07, .112), (.095, .1)], 26, sz=1.1); c = headc(J) + [0, .055, -.012]; o += [Piece(v + c, t[:, ::-1], one("Head"), "straw", (.75, .6, .32)), Piece(v2 + c, t2[:, ::-1], one("Head"), "straw", (.75, .6, .32))]
        for p in o[-2:]:
            if normals(p.v, p.t)[:26, 1].sum() < 0: p.t = p.t[:, ::-1]
    elif hat == "hood": o += hood(J, "cloth", np.array(cloth) * .7, 1.0, .0, .16, seed, .01)
    return b, J, o
@cast
def peasant(): return militia(True, 1, TONES[0], (.45, .33, .2), (.28, .24, .2), "straw", (.3, .18, .09))
@cast
def peasant2(): return militia(True, 2, TONES[1], (.3, .34, .24), (.25, .2, .16), "hood", (.12, .08, .06))
@cast
def woman(): return militia(False, 3, TONES[3], (.42, .22, .2), (.3, .3, .3), "", (.42, .22, .1))


@cast
def guard():
    b = mh.body(1, .5, .65, .5, .55); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; o = [skin(b, FACE, TONES[0])] + eyes(b) + tunic(b, J, (.55, .5, .42), .6, "quilt", ARMU + ARML, 1, .021, .08) + trousers(b, (.3, .28, .27))
    o += tabard(b, J, (.62, .16, .12), .52, .17); o += belt(b, wy, col=(.25, .16, .1), off=.05); o.append(limb(b, HAND, .007, 2, "leather", (.25, .16, .1)))
    o.append(limb(b, ["Head", "Neck1", "Neck"], .024, 9, "mail", (.6, .6, .63), test=lambda c: ((c[:, 2] < eyepos(b)[2] - .055) | (c[:, 1] < eyepos(b)[1] - .11)) & (c[:, 1] < eyepos(b)[1] + .09)))
    m = hood(J, "mail", (.6, .6, .63), 1, 0, .13, 2)[1]; o.append(m); o += helmet(J, "kettle", col=STEEL)
    for S in "LR": o += pauldron(J, S, .92, "metal", STEEL, 2)
    return b, J, o + greaves(b, J, STEEL) + boots(b, J, (.2, .13, .09), .4)


@cast
def archer():
    b = mh.body(1, .5, .5, .35, .55); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; h = J[0]; G = (.2, .27, .16); o = [skin(b, FACE, TONES[1]), skin(b, HAND, TONES[1])] + eyes(b) + hair(b, J, (.2, .12, .07), .012, 4, .012, scalp=False)
    o += tunic(b, J, G, .58, "cloth", ARMU + ARML, 1, .016) + trousers(b, (.3, .23, .16)); o.append(limb(b, TORSO, .026, 9, "leather", (.3, .2, .12), test=lambda c: (c[:, 1] > wy - .02) & (np.abs(c[:, 0]) < .15) & (c[:, 1] < h[IX["LeftArm"]][1] + .02)))
    o += hood(J, "cloth", np.array(G) * .8, 1.0, .018, .19, 3, .03) + belt(b, wy, off=.04) + boots(b, J, (.24, .16, .1), .85); o += [q for S in ("Left", "Right") for q in bracer(b, J, S, (.27, .18, .1), lace=(.50, .40, .26))]
    q0, q1 = np.array([.06, 1.12, -.17]), np.array([-.12, 1.5, -.2]); f = sub(cap(q0, q1, .043, .05), cap(q0 + (q1 - q0) * .2, q1 * 1.4 - q0 * .4, .037, .043), k=.002); o.append(rigid(f, (-.22, 1.04, -.3), (.14, 1.58, -.1), .011, 340, "Spine1", "leather", (.32, .2, .12)))
    for k in range(6): p = q1 + np.array([np.cos(k) * .025, 0, np.sin(k) * .025]); d = U(q1 - q0); o.append(rigid(uni(cap(p, p + d * .11, .004), box(p + d * .09, (.012, .024, .0025), 0, axis(d)), k=.001), p - .06, p + .17, .009, 50, "Spine1", "cloth", (.8, .78, .7)))
    return b, J, o


@cast
def priest():
    b = mh.body(1, .7, .4, .5, .55); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; W = (.86, .82, .72); o = [skin(b, FACE, TONES[3]), skin(b, HAND, TONES[3])] + eyes(b) + hair(b, J, (.6, .57, .52), .012, 4, .03, scalp=False)
    o += tunic(b, J, W, .7, sleeve=ARMU + ARML, off=.022) + sleeves(b, J, "cloth", W, .07, 1.0, .05) + [skirt(b, J, wy + .01, .05, .19, .03, 44, 14, "cloth", W, .022, 9, seed=4)]; o += tabard(b, J, (.8, .6, .22), .18, .1, "cloth", True) + hood(J, "cloth", W, 1.0, .02, .18, 4, .05) + belt(b, wy, "metal", GOLD, .016, .05)
    return b, J, o + boots(b, J)


@cast
def knight():
    b = mh.body(1, .5, .8, .5, .7); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; o = plate(b, J, STEEL, GOLD, helm="great", pauld=1.15); o += tabard(b, J, (.88, .84, .76), .42, .15, topy=wy - .055, sides=(1,)) + [cape(b, J, .16, .66, "cape", (.85, .8, .7), 2, 0)] + [limb(b, TORSO + LEGU, .009, 6, "mail", (.5, .5, .53))]
    c = headc(J); o.append(rigid(path([c + [0, .15, .05], c + [0, .25, .0], c + [0, .23, -.1], c + [0, .12, -.17]], [.012, .03, .028, .008]), c + [-.06, .1, -.24], c + [.06, .32, .1], .012, 220, "Head", "fur", (.75, .14, .1)))
    return b, J, o


@cast
def mage():
    b = mh.body(0, .6, .4, .4, .5); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; B, W = (.13, .2, .42), (.75, .72, .66); o = [skin(b, FACE, TONES[0]), skin(b, HAND, TONES[0])] + eyes(b) + hair(b, J, (.35, .2, .12), .014, long=True)
    o += tunic(b, J, B, .7, sleeve=ARMU + ARML, off=.02) + sleeves(b, J, "cloth", B, .1, 1.08, .05) + [skirt(b, J, wy + .01, .05, .2, .034, 44, 14, "cloth", B, .022, 9, .3, seed=4), skirt(b, J, wy, .07, .12, .024, 36, 10, "cloth", W, .014, 7)]
    o += tabard(b, J, (.8, .62, .28), .25, .075, "cloth", True) + hood(J, "cloth", B, 1.02, .0, .22, 7, .06) + belt(b, wy, "metal", GOLD, .018, .055)
    return b, J, o + boots(b, J)


@cast
def tobias():
    b = mh.body(1, .95, .4, .55, .45); J = mh.joints(b); h = J[0]; wy = h[IX["LowerBack"]][1]; BR = (.24, .19, .15); o = [skin(b, FACE, TONES[0]), skin(b, HAND, TONES[0])] + eyes(b, (.4, .55, .65)) + hair(b, J, (.68, .66, .62), .02, 5, .05)
    o += trousers(b, (.22, .2, .18)) + tunic(b, J, (.5, .45, .36), .75, sleeve=ARMU + ARML, off=.014); o += tunic(b, J, BR, .42, "cloth", ARMU + ARML, 5, .027, .13, .03) + belt(b, wy, off=.052); o += boots(b, J, (.17, .12, .08), .8)
    v, t = lathe([(.1, .1), (.103, .05), (.112, .015), (.2, -.012), (.21, -.02), (.2, -.022), (.105, .0)], 28, sz=1.12); v2, t2 = lathe([(.0005, .118), (.06, .125), (.1, .1)], 28, sz=1.12); c = headc(J) + [0, .062, -.014]
    for a, d in ((v, t), (v2, t2)):
        p = Piece(a + c, d, one("Head"), "straw", (.17, .13, .1)); o.append(p)
        if normals(p.v, p.t)[:, 1].sum() < 0 and a is v2: p.t = p.t[:, ::-1]
    if normals(o[-2].v, o[-2].t)[28 * 3:28 * 4, 1].sum() < 0: o[-2].t = o[-2].t[:, ::-1]
    o.append(cape(b, J, .75, .5, "cloth", (.33, .27, .2), 3, .03, 22, 10, .06)); return b, J, o


@cast
def hale():
    b = mh.body(1, .65, .85, .6, .72); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; o = [skin(b, FACE, TONES[1])] + eyes(b) + hair(b, J, (.32, .2, .12), .022, 5, .045); o += plate(b, J, (.55, .56, .6), (.6, .45, .25), pauld=1.25)
    o += tabard(b, J, (.62, .16, .12), .4, .17, topy=wy - .055, sides=(1,)) + [cape(b, J, .14, .74, "cape", (.5, .1, .08), 2, .02), limb(b, TORSO + LEGU, .009, 6, "mail", (.45, .45, .48))] + fur(b, J, (.25, .18, .13), 1.0, 46) + belt(b, wy, off=.055, h=.034); return b, J, o


@cast
def elowen():
    b = mh.body(0, .5, .5, .35, .55); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; W = (.92, .9, .84); h = J[0]; o = [skin(b, FACE, TONES[3]), skin(b, HAND, TONES[3])] + eyes(b, (.4, .6, .4)) + hair(b, J, (.8, .6, .3), .016, long=True)
    o += tunic(b, J, W, wy - .05, sleeve=ARMU + ARML, off=.013, flare=.0) + sleeves(b, J, "cloth", W, .11, 1.12, .03, 0) + [skirt(b, J, wy + .02, .02, .27, .022, 48, 15, "cloth", W, .03, 9, seed=9, back=.2), skirt(b, J, wy + .02, .3, .2, .032, 40, 10, "cloth", (.86, .7, .4), .022, 8, .5, seed=5)]
    o += cuirass(b, J, GOLD, wy + .015, off=.030, neck=-.022) + belt(b, wy + .01, "metal", GOLD, .018, .035) + halo(J) + [cape(b, J, .04, .8, "cape", (.93, .9, .82), 5, 0)]
    for S in "LR": o += pauldron(J, S, .82, "metal", GOLD, 2)
    return b, J, o + boots(b, J, (.8, .7, .5))


@cast
def bram():
    b = mh.body(1, .7, .95, .72, .85); J = mh.joints(b); h = J[0]; wy = h[IX["LowerBack"]][1]; L = (.27, .18, .11); o = [skin(b, FACE, TONES[1]), skin(b, HAND + ARML + ARMU + ["LeftShoulder", "RightShoulder"], TONES[1])] + eyes(b) + hair(b, J, (.22, .11, .06), .03, 6, .075)
    o += tunic(b, J, (.3, .24, .17), .5, "leather", [], 3, .024, .1) + trousers(b, (.25, .2, .15)) + fur(b, J, (.3, .21, .14), 1.18, 80) + belt(b, wy, off=.045, h=.045) + boots(b, J, L, .95) + [q for S in ("Left", "Right") for q in bracer(b, J, S, L, off=.015, lace=(.46, .36, .22))]; o.append(cape(b, J, .3, .85, "fur", (.26, .19, .13), 3, .1, 28, 14, .09)); c = headc(J)
    o += helmet(J, "skullcap", col=(.5, .45, .38))
    for s in (1, -1):
        p = [c + [s * .08, .13, .0], c + [s * .17, .21, .0], c + [s * .22, .34, .03], c + [s * .19, .47, .08]]; o.append(rigid(uni(path(p, [.02, .017, .013, .003]), cap(p[1], p[1] + [s * .06, .1, .09], .012, .002), cap(p[2], p[2] + [s * .11, .08, -.02], .011, .002), k=.01), np.min(p, 0) - .14, np.max(p, 0) + .14, .011, 420, "Head", "bone", (.62, .54, .42)))
    return b, J, o


@cast
def ysolde():
    b = mh.body(0, .85, .4, .35, .6); J = mh.joints(b); h = J[0]; wy = h[IX["LowerBack"]][1]; B, G = (.1, .13, .34), (.82, .64, .3); o = [skin(b, FACE, TONES[3]), skin(b, HAND, TONES[3])] + eyes(b, (.3, .5, .8)) + hair(b, J, (.82, .82, .85), .015, long=True)
    o += tunic(b, J, B, .7, sleeve=ARMU + ARML, off=.018) + sleeves(b, J, "cloth", B, .15, 1.2, .03) + [skirt(b, J, wy + .01, .03, .26, .034, 48, 15, "cloth", B, .028, 9, .32, seed=4, back=.16), skirt(b, J, wy, .05, .16, .022, 40, 12, "cloth", (.8, .78, .82), .018, 8)] + tabard(b, J, G, .15, .075, "cloth", True) + belt(b, wy, "metal", GOLD, .022, .05)
    V, T = lathe([(.1, 0), (.13, .1), (.2, .24)], 30, arc=(np.pi * .32, np.pi * 1.68)); v, t = solid(V, T, .005); p = Piece(v + h[IX["Neck"]] + [0, -.04, .0], t, one("Spine1"), "cloth", B); p.v[:, 2] = p.v[:, 2]; o.append(p); o += helmet(J, "crown", "metal", GOLD) + [cape(b, J, .05, .8, "cape", B, 8, 0)]
    for S in "LR": o += pauldron(J, S, .9, "metal", GOLD, 2)
    return b, J, o + boots(b, J)


@cast
def cassian():
    b = mh.body(1, .5, .85, .45, .78); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; o = [skin(b, FACE, TONES[0])] + eyes(b, (.35, .55, .7)) + hair(b, J, (.36, .23, .13), .026, 6); P_ = (.9, .86, .76)
    o += plate(b, J, P_, GOLD, pauld=1.35); o += tabard(b, J, (.93, .9, .84), .32, .16, topy=wy - .055, sides=(1,)) + [cape(b, J, .05, .9, "cape", (.95, .92, .86), 2, 0, 32, 18), limb(b, TORSO + LEGU, .009, 6, "mail", (.6, .58, .52))] + belt(b, wy, "metal", GOLD, .024, .06)
    c = J[0][IX["Spine1"]] + [0, .02, .165]; th = np.linspace(0, 6.283, 16, endpoint=False); V = [np.zeros(3)] + [np.array([np.sin(a), np.cos(a), 0]) * (.07 if k % 2 == 0 else .032) for k, a in enumerate(th)]; V = np.array(V); V[0, 2] = .018; o.append(Piece(V + c, [[0, 1 + (k + 1) % 16, 1 + k] for k in range(16)], one("Spine1"), "holy", (1, .8, .4))); return b, J, o


# ---- the dead
def bony(gear, tint=(1, 1, 1)):
    b = mh.body(1, .5, .5, .4, .55); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; o = bones(J)
    for p in o: p.c = p.c * np.array(tint)
    c = headc(J)
    for s in (1, -1): q = c + [s * .031, -.008, .066]; o.append(rigid(sph(q, .0095), q - .017, q + .017, .005, 50, "Head", "soul", (.3, 1, .7)))
    return b, J, o + gear(b, J, wy)
@cast
def skeleton():
    return bony(lambda b, J, wy: helmet(J, "kettle", col=(.4, .33, .27)) + tabard(b, J, (.34, .11, .09), .55, .15, tatter=.2, seed=2) + belt(b, wy - .03, off=.02) + pauldron(J, "L", .95, "metal", (.38, .32, .27), 2) + [skirt(b, J, wy - .02, .62, .06, .012, 32, 7, "cloth", (.22, .18, .15), .02, 6, tatter=.16, seed=3)])
@cast
def skeleton_archer():
    return bony(lambda b, J, wy: hood(J, "cloth", (.13, .16, .11), 1.02, .02, .22, 3) + belt(b, wy - .03, off=.02) + [skirt(b, J, wy - .02, .5, .08, .012, 32, 8, "cloth", (.16, .16, .11), .022, 6, tatter=.2, seed=6), cape(b, J, .6, .5, "cape", (.13, .15, .11), 4, .25, 22, 10, .05)], (.92, .9, .84))
@cast
def colossus():
    def g(b, J, wy):
        o = pauldron(J, "L", 1.5, "bone", (.6, .54, .44), 3, 4, .03) + pauldron(J, "R", 1.5, "bone", (.6, .54, .44), 3, 4, .03); c = headc(J)
        for s in (1, -1): p = [c + [s * .06, .08, .03], c + [s * .15, .12, .05], c + [s * .2, .2, .12], c + [s * .17, .28, .2]]; o.append(rigid(path(p, [.025, .021, .014, .002]), np.min(p, 0) - .04, np.max(p, 0) + .04, .008, 260, "Head", "bone", (.35, .3, .25)))
        q = J[0][IX["Spine1"]] + [0, -.03, .02]; return o + [rigid(sdf.noise(ell(q, (.05, .06, .05)), .008, 60), q - .09, q + .09, .01, 300, "Spine1", "soul", (.3, 1, .7)), skirt(b, J, wy - .02, .45, .1, .02, 32, 8, "cloth", (.12, .1, .12), .022, 6, tatter=.25, seed=6)]
    return bony(g, (.85, .82, .78))


@cast
def wraith():
    b = mh.body(1, .5, .2, .1, .6); J = mh.joints(b); h = J[0]; wy = h[IX["LowerBack"]][1]; C = (.2, .26, .3); bo = bones(J); o = [p for p in bo if any(x in NAMES[int(p.w[0].argmax())] for x in ("Hand", "Finger", "Thumb", "ForeArm"))]
    for p in o: p.c = p.c * [.6, .75, .75]
    c = headc(J); o += hood(J, "ghost", C, 1.08, .06, .26, 3, .05) + tunic(b, J, C, .7, "ghost", ARMU + ARML, 1, .015) + sleeves(b, J, "ghost", C, .13, 1.15, .03, .15, 3); o.append(skirt(b, J, wy + .02, -.12, .2, .022, 44, 18, "ghost", C, .035, 8, 0, .45, 4, .5, .35)); o.append(skirt(b, J, wy + .03, .1, .26, .03, 40, 14, "ghost", C, .04, 7, .5, .4, 7, .4, .3)); o.append(cape(b, J, .0, .9, "ghost", C, 5, .4, 28, 16))
    f = ell(c + [0, -.01, .03], (.075, .1, .08)); v, t = mesh(f, c - .14, c + .14, .014, 300); o.append(Piece(v, t, one("Head"), "void", (.01, .012, .015)))
    for s in (1, -1): q = c + [s * .03, .008, .105]; o.append(rigid(ell(q, (.013, .008, .01)), q - .02, q + .02, .005, 50, "Head", "soul", (.4, .85, 1.)))
    return b, J, o


@cast
def mother():
    """the Pale Mother"""
    b, J, _ = b_, J_, o_ = (lambda b: (b, mh.joints(b), []))(mh.body(0, .5, .35, .15, .9)); h = J[0]; wy = h[IX["LowerBack"]][1]; C = (.62, .66, .72); D = (.12, .1, .15); o = [skin(b, FACE + HAND + ARML + ARMU + ["LeftShoulder", "RightShoulder", "Spine1"], (.75, .78, .84))] + hair(b, J, (.75, .78, .85), .02, long=True); c = headc(J)
    o += tunic(b, J, D, .7, "cloth", [], 1, .012) + sleeves(b, J, "ghost", C, .2, 1.5, .02, .3, 3) + [skirt(b, J, wy + .02, -.3, .5, .022, 52, 20, "cloth", D, .05, 9, 0, .3, 4, .4, .5), skirt(b, J, wy + .03, -.2, .6, .04, 48, 18, "ghost", C, .06, 8, .5, .5, 7, .4, .6), cape(b, J, -.3, 1.5, "ghost", C, 5, .5, 32, 20)]
    for p in bones(J):
        if p.w[0][IX["Spine1"]] + p.w[0][IX["Spine"]] > .9 and p.v[:, 1].max() < h[IX["Neck"]][1] - .03 and p.v[:, 2].max() > h[IX["Spine1"]][2] + .03: q = h[IX["Spine1"]] + [0, -.08, 0]; p.v = (p.v - q) * [1.12, 1, 1.28] + q; o.append(p)
    for k in range(9):
        a = (k - 4) * .3; L = .34 - abs(k - 4) * .035; d = U([np.sin(a), np.cos(a), -.15]); p = [c + d * .09 + [0, .02, -.02], c + d * (.1 + L * .5) + [0, .02, -.05], c + d * (.1 + L) + [0, .02, -.02]]; o.append(rigid(path(p, [.012, .009, .001]), np.min(p, 0) - .03, np.max(p, 0) + .03, .007, 90, "Head", "bone", (.5, .46, .42)))
    e = eyepos(b)
    for s in (1, -1): q = e * [s, 1, 1] + [0, 0, .004]; o.append(rigid(ell(q, (.0155, .0095, .0135)), q - .025, q + .025, .005, 60, "Head", "soul", (.75, .5, 1.)))
    return b, J, o


@cast
def abomination():
    b = mh.body(1, .6, 1., 1., .8, extra={"head/head-scale-vert-decr": .6}); J = mh.joints(b); h = J[0]; wy = h[IX["LowerBack"]][1]; S = (.5, .5, .4); r = R_(4); K_ = np.array([[31, 7, 12], [9, 27, 15], [14, 11, 33.]])
    n = np.sin(b @ K_.T).sum(1) * .008 + np.sin(b @ (K_ * 2.3).T).sum(1) * .004; bb = b + normals(b, quads(BF[BG["body"]])) * n[:, None]; o = [skin(bb, [x for x in NAMES], S)] + eyes(b); o += trousers(b, (.2, .16, .13)) + belt(b, wy - .02, off=.03, h=.06, metal=(.35, .28, .22)) + pauldron(J, "R", 1.5, "metal", (.36, .29, .24), 3, 0) + [skirt(b, J, wy - .03, .5, .1, .03, 32, 8, "leather", (.24, .15, .1), .02, 6, tatter=.2, seed=6)]
    # extra head and arms sewn on, iron stitches
    hd = region(b, ["Head", "Neck1"]); a = h[IX["LeftArm"]]
    for (dx, rot, sc, bn) in (((.2, -.13, -.02), -.75, .8, "LeftShoulder"), ((-.12, -.2, -.17), 2.5, .75, "Spine1")):
        v, t = compact(b, quads(BF[hd])); c = headc(J); q = (v - c) * sc; A = np.array([[np.cos(rot), -np.sin(rot), 0], [np.sin(rot), np.cos(rot), 0], [0, 0, 1]]); o.append(Piece(q @ A.T + c + np.array(dx), t, one(bn), "flesh", (.45, .4, .34)))
    for k, (S2, dx, rt) in enumerate((("LeftArm", (-.05, .08, -.2), 1.1), ("RightArm", (.03, -.1, -.22), -.9))):
        f = region(b, [S2, S2.replace("Arm", "ForeArm")] + [x for x in HAND if x.startswith(S2[:4])]); v, t = compact(b, quads(BF[f])); c = h[IX[S2]]; A = np.array([[np.cos(rt), -np.sin(rt), 0], [np.sin(rt), np.cos(rt), 0], [0, 0, 1]]); q = (v - c) * [.8, .8, -.8]; o.append(Piece(q @ A.T + c + np.array(dx), t[:, ::-1], one("Spine1"), "flesh", (.5, .43, .36)))
    vt = b[np.unique(BF[region(b, TORSO + ARMU)])]; nt = normals(b, quads(BF[BG["body"]]))
    for line in (lambda t: (np.array([.12 - .22 * t, wy + .05 + .33 * t, 1]), 1), lambda t: (np.array([-.2 + .1 * t, wy + .28 - .3 * t, 1]), 1), lambda t: (np.array([.15 - .1 * t, wy + .32 - .3 * t, -1]), -1)):
        for k in range(9):
            p, s = line(k / 8); m = np.argmin(np.abs(vt[:, 0] - p[0]) + np.abs(vt[:, 1] - p[1]) + (vt[:, 2] * s < 0) * 9); q = vt[m]; o.append(rigid(cap(q + [-.024, .012, .012 * s], q + [.024, -.012, .012 * s], .0065), q - .045, q + .045, .007, 40, "Spine1", "metal", (.25, .2, .17)))
    for k in range(7): q = h[IX["Spine1"]] + [r.uniform(-.17, .17), r.uniform(-.1, .14), -.15]; d = U([r.uniform(-.6, .6), .6, -1]); o.append(rigid(cap(q, q + d * r.uniform(.12, .24), .018, .002), q - .1, q + .28, .013, 60, "Spine1", "bone", (.7, .63, .5)))
    return bb, J, o


# ------------------------------------------------------------------ export
@cast
def golem():
    """a walking reliquary: blocks of chapel stone round a saint's light"""
    import props as PR; b = mh.body(); J = mh.joints(b); h = J[0]; o = []; ST, GD = (.8, .77, .7), (.85, .62, .25); r = R_(8)
    def put(p, bone, mat=None): v = p.v[p.t.ravel()]; o.append(Piece(v, np.arange(len(v)).reshape(-1, 3), one(bone), mat or p.mat, p.c[p.t.ravel()]))
    def limb(bone, p, q, w, d, n=1, gap=.02, col=ST):
        p, q = np.array(p, float), np.array(q, float); u = q - p; L = np.linalg.norm(u); u /= L; x = np.cross(u, [0, 0, 1.0]); x /= np.linalg.norm(x); z = np.cross(x, u); M = np.stack([x, u, z], 1)
        for i in range(n): k = PR.bx((0, 0, 0), (w * r.uniform(.94, 1.06), L / n - gap, d * r.uniform(.94, 1.06)), "bone", np.array(col) * r.uniform(.86, 1.08), bev=.022, jit=.006, seed=i + int(L * 99)); k.v = k.v @ M.T + p + u * L * (i + .5) / n; put(k, bone)
    j = lambda n: h[IX[n]]; box_ = lambda bone, c, sz, col=ST, mat="bone", rot=None, bev=.03: put(PR.bx(c, sz, mat, col, rot, bev=bev, jit=.005, seed=int(abs(c[1]) * 77)), bone)
    hy = j("Hips")[1]; box_("Hips", (0, hy - .02, 0), (.44, .2, .32)); box_("LowerBack", (0, hy + .13, 0), (.36, .11, .27), GD, "metal"); c1 = j("Spine1") + [0, .06, 0]
    for x in (1, -1): box_("Spine1", (x * .24, c1[1] + .02, .0), (.2, .42, .42)); limb(("Left" if x > 0 else "Right") + "Arm", j("LeftArm" if x > 0 else "RightArm") + [x * -.03, .05, 0], j("LeftForeArm" if x > 0 else "RightForeArm"), .23, .25, 2); limb(("Left" if x > 0 else "Right") + "ForeArm", j("LeftForeArm" if x > 0 else "RightForeArm"), j("LeftHand" if x > 0 else "RightHand"), .25, .27, 2)
    for S in ("Left", "Right"):
        x = 1 if S == "Left" else -1; H = j(S + "Hand"); E_ = j(S + "ForeArm"); u = (H - E_) / np.linalg.norm(H - E_); limb(S + "Hand", H, H + u * .24, .27, .29); limb(S + "ForeArm", H - u * .05, H - u * .005, .3, .32, 1, 0, GD); o[-1].mat = "metal"
        limb(S + "UpLeg", j(S + "UpLeg") - [0, .02, 0], j(S + "Leg") + [0, .02, 0], .21, .24, 2); limb(S + "Leg", j(S + "Leg"), j(S + "Foot") + [0, .02, 0], .23, .26, 2); f = j(S + "Foot"); box_(S + "Foot", (f[0], .06, f[2] + .07), (.24, .13, .38)); limb(S + "Leg", j(S + "Leg") + [0, .03, .0], j(S + "Leg") - [0, .03, 0], .26, .29, 1, 0, GD); o[-1].mat = "metal"
        box_(S + "Shoulder", j(S + "Arm") + [x * .02, .12, 0], (.34, .17, .4), rot=(0, 0, x * -12)); box_(S + "Shoulder", j(S + "Arm") + [x * .02, .215, 0], (.24, .05, .3), GD, "metal", (0, 0, x * -12))
    box_("Spine1", (0, c1[1] + .02, -.13), (.36, .42, .16)); box_("Spine1", (0, c1[1] + .25, 0), (.6, .12, .4)); box_("Spine1", (0, c1[1] - .2, 0), (.5, .1, .38)); q = c1 + [0, .02, .06]
    put(PR.bx(q, (.17, .26, .14), "soul", (.3, 1, .7), (0, 45, 0), bev=.03), "Spine1", "soul")
    for x in (-.09, 0, .09): put(PR.pb(q + [x, 0, .13], (.022, .34, .03), "metal", GD), "Spine1", "metal")
    for y in (-.08, .08): put(PR.pb(q + [0, y, .135], (.28, .022, .03), "metal", GD), "Spine1", "metal")
    n = j("Head") + [0, .07, .02]; box_("Neck", (0, n[1] - .09, 0), (.18, .12, .18)); box_("Head", n + [0, .04, 0], (.21, .3, .24), (.9, .86, .78)); box_("Head", n + [0, .03, .125], (.05, .13, .05), (.9, .86, .78), bev=.012); box_("Head", n + [0, .1, .125], (.19, .035, .04), (.9, .86, .78), bev=.01)
    for x in (1, -1): put(PR.pb(n + [x * .052, .055, .124], (.05, .018, .012), "soul", (.3, 1, .7)), "Head", "soul")
    for k in range(9): a = (k - 4) * .36; d = np.array([np.sin(a), np.cos(a), 0]); put(PR.pb(n + [0, .06, -.1] + d * .25, (.022, .13, .02), "metal", GD, (0, 0, -np.degrees(a))), "Head", "metal")
    return b, J, o


def crown_(J, col=GOLD, r=.092, n=9, up=.075, size=1.0):
    c = headc(J) + [0, up, -.012]; v, t = lathe([(r, -.014), (r + .004, -.01), (r + .004, .012), (r, .016), (r - .004, .012), (r - .004, -.01), (r, -.014)], 28, sz=1.14); o = [Piece(v + c, t, one("Head"), "metal", col)]
    if np.einsum("ij,ij->i", normals(o[0].v, o[0].t), o[0].v - c).sum() < 0: o[0].t = o[0].t[:, ::-1]
    for i in range(n): a = i / n * 6.283; p = c + np.array([np.sin(a) * r, .014, np.cos(a) * r * 1.14]); q = p + np.array([np.sin(a) * .012, (.052 if i % 3 == 0 else .032) * size, np.cos(a) * .012]); f = uni(cap(p, q, .009, .002), sph(q, .006), k=.004); v, t = mesh(f, np.minimum(p, q) - .014, np.maximum(p, q) + .014, .006, 50); o.append(Piece(v, t, one("Head"), "metal", col))
    return o
def hat_(J, prof, col, mat="cloth", up=.062, bend=None):
    v, t = lathe(prof, 32, sz=1.12); v = v if bend is None else bend(v); p = Piece(v + headc(J) + [0, up, -.014], t, one("Head"), mat, col); return [p]


@cast
def captain():
    """Maren Voss, of the Halcyon"""
    b = mh.body(0, .62, .62, .5, .6); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; C = (.1, .16, .27); o = [skin(b, FACE, TONES[1]), skin(b, HAND, TONES[1])] + eyes(b, (.35, .5, .55)) + hair(b, J, (.46, .4, .36), .015, long=True)
    o += trousers(b, (.3, .27, .24)) + tunic(b, J, C, .8, "cloth", ARMU + ARML, 3, .026, .05) + [skirt(b, J, wy + .02, .3, .17, .036, 40, 12, "cloth", C, .02, 7, .55, .02, 6)]
    o += belt(b, wy + .01, "leather", (.24, .14, .08), .03, .05, True, GOLD) + boots(b, J, (.14, .1, .08), 1.0); o += fur(b, J, (.42, .38, .34), .85, 44, 5)
    def cocked(v): a = np.arctan2(v[:, 0], v[:, 2]); r = np.hypot(v[:, 0], v[:, 2]); k = np.clip((r - .11) / .1, 0, 1); v = v.copy(); u = .62 + .38 * np.cos(3 * a); v[:, 1] += k * (.105 - .085 * u); v[:, [0, 2]] *= (1 - k * .34 * (1 - u))[:, None]; return v
    o += hat_(J, [(.1, .0), (.16, .0), (.215, .004), (.22, .01), (.165, .012), (.108, .012), (.106, .05), (.09, .1), (.05, .118), (.0005, .12)], (.09, .1, .13), bend=cocked)
    return b, J, o


@cast
def nan():
    """Nan Oxley, eleven years unbeaten"""
    b = mh.body(0, .5, .95, .82, .78); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; o = [skin(b, FACE, TONES[0]), skin(b, HAND + ARML, TONES[0])] + eyes(b, (.45, .4, .25)) + hair(b, J, (.55, .27, .11), .02, long=True)
    o += trousers(b, (.33, .27, .2)) + tunic(b, J, (.74, .68, .54), .66, "cloth", ARMU, 4, .018, .07); o += tabard(b, J, (.62, .17, .12), .5, .17, "cloth", True, topy=wy + .01, sides=(1,)) + belt(b, wy, "leather", (.3, .17, .09), .05, .046, False) + boots(b, J, (.24, .15, .1), .8)
    c = J[0][IX["LowerBack"]]; bk = b[np.unique(BF)]; z = bk[(np.abs(bk[:, 1] - wy) < .03) & (np.abs(bk[:, 0]) < .05)][:, 2].max() + .06; f = uni(ell((0, wy, z), (.085, .062, .016)), *[ell((s * .12, wy, z - .02), (.036, .045, .014)) for s in (1, -1)], k=.01); v, t = mesh(f, (-.18, wy - .08, z - .06), (.18, wy + .08, z + .03), .008, 420); o.append(Piece(v, t, one("LowerBack"), "metal", GOLD)); o[-1].clasp = True
    for S in ("Left", "Right"): o += bracer(b, J, S, (.3, .18, .1), t0=.62, t1=.97, off=.010, n=6)
    return b, J, o


@cast
def queen():
    """Rosamund, second of that name"""
    b = mh.body(0, .72, .4, .42, .6); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; h = J[0]; C, W = (.42, .07, .09), (.93, .89, .8); o = [skin(b, FACE, TONES[3]), skin(b, HAND, TONES[3])] + eyes(b, (.3, .42, .36)) + hair(b, J, (.72, .7, .66), .016, long=True)
    o += tunic(b, J, C, .7, sleeve=ARMU + ARML, off=.014) + sleeves(b, J, "cloth", C, .1, 1.08, .03) + [skirt(b, J, wy + .02, .015, .3, .022, 48, 15, "cloth", C, .03, 9, seed=11, back=.28), skirt(b, J, wy + .025, .03, .22, .03, 40, 12, "cloth", W, .02, 7, 2.55, seed=8)]
    o += tabard(b, J, (.8, .62, .28), .1, .06, "cloth", False, topy=wy + .02, sides=(1,)) + belt(b, wy + .015, "metal", GOLD, .016, .036) + [cape(b, J, .03, .84, "cape", (.36, .06, .09), 6, 0)] + fur(b, J, (.9, .88, .84), .8, 52, 7) + crown_(J); return b, J, o + boots(b, J, (.4, .1, .1))


@cast
def wren():
    """Edda's boy. He kept growing for a while, and then he stopped"""
    b = mh.body(1, .3, .35, .35, .45); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; C = (.52, .38, .13); o = [skin(b, FACE, (.92, .84, .78)), skin(b, HAND, (.86, .8, .74))] + eyes(b, (1, .85, .5), True) + hair(b, J, (.62, .5, .32), .02, 5)
    o += trousers(b, (.25, .25, .27)) + tunic(b, J, C, .4, "cloth", ARMU + ARML, 7, .028, .12, .01) + belt(b, wy, "leather", (.22, .16, .1), .024, .054) + boots(b, J, (.15, .13, .12), .9)
    def brim(v): v = v.copy(); r = np.hypot(v[:, 0], v[:, 2]); k = np.clip((r - .11) / .09, 0, 1); v[:, 1] -= k * (.03 + .05 * np.clip(-v[:, 2] * 6, 0, 1)); v[:, 2] -= k * .03; return v
    return b, J, o + hat_(J, [(.104, .0), (.16, -.002), (.2, -.006), (.202, .0), (.16, .008), (.11, .012), (.104, .05), (.085, .092), (.045, .112), (.0005, .116)], C, bend=brim)


@cast
def tamsin():
    """Tamsin Candlewick, who finds things"""
    b = mh.body(0, .52, .5, .42, .62); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; C = (.5, .24, .1); o = [skin(b, FACE, TONES[0]), skin(b, HAND, TONES[0])] + eyes(b, (.3, .45, .25)) + hair(b, J, (.6, .24, .08), .02, long=True)
    o += trousers(b, (.24, .22, .2)) + [limb(b, ARMU + ARML, .013, 5, "cloth", (.78, .72, .58), thr=.4)] + tunic(b, J, C, .6, "leather", ARMU, 6, .027, .07) + [skirt(b, J, wy + .015, .42, .15, .034, 40, 11, "leather", C, .016, 6, .6, .03, 9)]
    o += belt(b, wy + .01, "leather", (.2, .12, .07), .03, .052, True, GOLD) + boots(b, J, (.17, .11, .08), 1.05) + [limb(b, HAND, .006, 2, "leather", (.2, .13, .09))]
    def droop(v): v = v.copy(); r = np.hypot(v[:, 0], v[:, 2]); k = np.clip((r - .11) / .12, 0, 1); a = np.arctan2(v[:, 0], v[:, 2]); v[:, 1] += k * (.022 * np.sin(a * 2 + .5) - .012); return v
    o += hat_(J, [(.104, .0), (.17, -.002), (.232, -.004), (.236, .004), (.17, .01), (.11, .012), (.1, .06), (.085, .105), (.05, .124), (.0005, .122)], (.19, .13, .1), bend=droop); c = headc(J) + [0, .062, -.014]; r_ = np.random.default_rng(4)
    for i, a in enumerate((-1.25, -.62, .1, .74, 1.4, 2.5, -2.4)):
        q = c + np.array([np.sin(a) * .168, .006 + .022 * np.sin(a * 2 + .5) * .5, np.cos(a) * .185]); H = r_.uniform(.035, .085); w = uni(cap(q, q + [0, H, 0], .0125, .011), ell(q + [0, .004, 0], (.022, .009, .022)), k=.008); o.append(rigid(w, q - .03, q + [.03, H + .03, .03], .0065, 110, "Head", "bone", (.86, .78, .6)))
        f = q + [0, H + .024, 0]; o.append(rigid(ell(f + [0, .004, 0], (.0095, .023, .0095)), f - .024, f + .032, .0065, 60, "Head", "holy", (1., .36, .05)))
    k0 = J[0][IX["LeftUpLeg"]] + [.09, -.1, .03]; o.append(rigid(uni(box(k0, (.032, .05, .032), .008), cap(k0 + [0, .05, 0], k0 + [0, .075, 0], .02, .008), k=.006), k0 - .07, k0 + .1, .009, 170, "LeftUpLeg", "metal", (.45, .34, .18))); return b, J, o


@cast
def nock():
    """Brother Nock, who thought that somebody ought to"""
    b = mh.body(1, .62, .55, .95, .42); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; C = (.33, .33, .44); o = [skin(b, FACE, TONES[2]), skin(b, HAND, TONES[2])] + eyes(b, (.25, .17, .1)) + hair(b, J, (.5, .48, .46), .014, 4, .035, scalp=False)
    o += tunic(b, J, C, .7, sleeve=ARMU + ARML, off=.024) + sleeves(b, J, "cloth", C, .085, 1.0, .05) + [skirt(b, J, wy + .01, .06, .2, .036, 44, 14, "cloth", C, .022, 9, seed=12)] + tabard(b, J, (.2, .19, .24), .2, .13, "cloth", False, .02, 5)
    o += hood(J, "cloth", np.array(C) * .8, 1.06, .03, .2, 6, .05) + belt(b, wy, "cloth", (.78, .7, .52), .014, .056, False) + boots(b, J, (.24, .16, .1), .3); h = J[0]
    q = [h[IX["Hips"]] + [.13, .02, .19], h[IX["Hips"]] + [.145, -.16, .21], h[IX["Hips"]] + [.15, -.34, .2]]; o.append(rigid(uni(path(q, [.011, .01, .013]), sph(q[2], .02), k=.01), np.min(q, 0) - .04, np.max(q, 0) + .04, .009, 150, "Hips", "cloth", (.78, .7, .52)))
    n = h[IX["Spine1"]] + [0, -.08, .19]; o.append(rigid(uni(box(n, (.009, .042, .007), .002), box(n + [0, .014, 0], (.026, .008, .007), .002), k=.002), n - .06, n + .06, .006, 70, "Spine1", "metal", GOLD)); return b, J, o


@cast
def bray():
    """Gaffer Bray, and his other leg"""
    b = mh.body(1, .96, .45, .5, .5); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; C = (.3, .34, .44); o = [skin(b, FACE, (.86, .62, .52)), skin(b, HAND, (.86, .62, .52))] + eyes(b, (.4, .55, .65)) + hair(b, J, (.86, .84, .8), .024, 6, .085)
    o += [limb(b, LEGU + ["LeftLeg"], .012, 5, "cloth", (.36, .3, .22), thr=.45), limb(b, ["Hips", "LHipJoint", "RHipJoint"], .011, 5, "cloth", (.36, .3, .22), thr=.4)] + tunic(b, J, C, .56, "quilt", ARMU + ARML, 8, .024, .08) + belt(b, wy, "leather", (.28, .17, .1), .03, .05) + [p for p in boots(b, J, (.2, .13, .09), .95) if p.v[:, 0].mean() > 0]; o.append(limb(b, TORSO, .034, 9, "metal", (.5, .46, .42), test=lambda c: (c[:, 1] > wy + .04) & (np.abs(c[:, 0]) < .17) & (c[:, 2] > -.02) & (c[:, 1] < J[0][IX["LeftArm"]][1] - .01)))
    o += helmet(J, "kettle", col=(.52, .47, .42)) + [cape(b, J, .55, .4, "cloth", (.42, .16, .12), 9, .05, 22, 9, .05)] + pauldron(J, "L", .95, "metal", (.5, .46, .42), 2); k = J[0]
    s, t = k[IX["RightLeg"]], k[IX["RightFoot"]] * [1, 0, 1]; o.append(rigid(uni(cap(s + [0, .02, 0], s - [0, .09, 0], .072, .062), cap(s - [0, .08, 0], t + [0, .03, 0], .036, .024), cap(t + [0, .035, 0], t + [0, .012, 0], .034, .036), k=.012), np.minimum(s, t) - [.09, .0, .09], np.maximum(s, t) + .1, .012, 330, "RightLeg", "planks", (.55, .37, .21)))
    return b, J, o


def cap_(J, col, seed=0):
    """a soft cloth cap"""
    def sag(v): v = v.copy(); k = np.clip((v[:, 1] - .03) / .08, 0, 1); a = np.arctan2(v[:, 0], v[:, 2]); v[:, [0, 2]] *= (1 + .05 * np.sin(a * 5 + seed) * k)[:, None]; v[:, 2] -= k * .025; return v
    return hat_(J, [(.093, -.012), (.099, -.008), (.1, .006), (.108, .03), (.106, .062), (.082, .092), (.04, .106), (.0005, .108)], col, "cloth", .05, sag)
def apron_(b, J, wy, col=(.84, .8, .7), low=.34, w=.15): return tabard(b, J, col, low, w, "cloth", False, 0, 3, (1,), wy + .2, .46)


@cast
def abel():
    """Abel Crook, who does the round"""
    b = mh.body(1, .92, .4, .42, .52); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; C = (.2, .23, .3); o = [skin(b, FACE, TONES[0]), skin(b, HAND, TONES[0])] + eyes(b, (.82, .84, .86)) + hair(b, J, (.7, .69, .66), .013, 5, .022)
    o += trousers(b, (.23, .21, .2)) + tunic(b, J, C, .42, "cloth", ARMU + ARML, 4, .03, .11, .0) + belt(b, wy, "leather", (.24, .15, .09), .028, .056) + boots(b, J, (.17, .12, .09), .8)
    o += cap_(J, (.26, .2, .17), 2) + [cape(b, J, .72, .5, "cloth", (.24, .25, .3), 5, .0, 22, 10, .07)] + hood(J, "cloth", (.42, .17, .12), 1.0, .0, .1, 5, .02)[1:]; return b, J, o


@cast
def posy():
    """Posy, who is not it"""
    b = mh.body(0, .5, .5, .5, .5, child=1.0); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; C = (.68, .5, .2); o = [skin(b, FACE, TONES[3]), skin(b, HAND, TONES[3])] + eyes(b, (.35, .5, .6)) + hair(b, J, (.7, .5, .26), .014, long=True)
    o += trousers(b, (.36, .33, .3)) + tunic(b, J, C, wy - .05, "cloth", ARMU + ARML, 6, .014, .0) + [skirt(b, J, wy + .02, .22, .13, .022, 34, 10, "cloth", C, .014, 7, seed=6)] + tabard(b, J, (.84, .8, .7), .42, .1, "cloth", False, 0, 3, (1,), wy + .13) + belt(b, wy + .005, "cloth", (.6, .22, .16), .014, .034, False) + boots(b, J, (.26, .17, .1), .6); return b, J, o


@cast
def wenna():
    """Wenna, whose good knife it is"""
    b = mh.body(0, .55, .62, .42, .58); J = mh.joints(b); h = J[0]; wy = h[IX["LowerBack"]][1]; G = (.19, .26, .2); o = [skin(b, FACE, TONES[1]), skin(b, HAND, TONES[1])] + eyes(b, (.35, .3, .18)) + hair(b, J, (.17, .11, .08), .014, long=True)
    o += trousers(b, (.32, .25, .18)) + tunic(b, J, G, .6, "cloth", ARMU + ARML, 5, .016, .06) + belt(b, wy, "leather", (.27, .17, .1), .026, .044) + boots(b, J, (.22, .15, .1), 1.0); o.append(limb(b, TORSO, .024, 9, "leather", (.34, .22, .13), test=lambda c: (c[:, 1] > wy - .02) & (np.abs(c[:, 0]) < .15) & (c[:, 1] < h[IX["LeftArm"]][1] + .02)))
    o += hood(J, "cloth", (.27, .18, .14), 1.02, .0, .17, 4, .03)[1:] + [cape(b, J, .5, .62, "cloth", (.25, .2, .15), 7, .04, 24, 12, .06)] + [q for S in ("Left", "Right") for q in bracer(b, J, S, (.27, .18, .1), lace=(.50, .40, .26))]
    q = h[IX["RightUpLeg"]] + [-.1, -.1, .03]; o.append(rigid(uni(box(q, (.013, .1, .024), .005), k=.002), q - .13, q + .13, .008, 90, "RightUpLeg", "leather", (.3, .18, .1))); return b, J, o


@cast
def hester():
    """Hester Vane, whose ovens have never been out"""
    b = mh.body(0, .74, .5, .85, .42); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; C = (.36, .24, .34); o = [skin(b, FACE, (.88, .62, .52)), skin(b, HAND + ARML, (.88, .66, .56))] + eyes(b, (.3, .25, .18)) + hair(b, J, (.56, .5, .46), .016, long=False)
    o += tunic(b, J, C, wy - .05, "cloth", ARMU, 5, .012, .0) + [skirt(b, J, wy + .008, .07, .2, .024, 44, 13, "cloth", C, .022, 9, seed=9)] + apron_(b, J, wy, low=.24, w=.17) + belt(b, wy + .01, "cloth", (.8, .76, .66), .012, .044, False) + boots(b, J, (.22, .15, .1), .4); return b, J, o + cap_(J, (.86, .82, .74), 4)


@cast
def maud():
    """Sister Maud, who has put down two thousand and eleven"""
    b = mh.body(0, .68, .75, .55, .66); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; W = (.62, .58, .5); o = [skin(b, FACE, TONES[2]), skin(b, HAND, TONES[2])] + eyes(b, (.25, .2, .14)) + hair(b, J, (.42, .4, .38), .012, 4)
    o += tunic(b, J, (.4, .38, .36), .66, "mail", ARMU + ARML, 2, .018, .06) + trousers(b, (.27, .24, .21)) + tabard(b, J, W, .3, .17, "cloth", True, .05, 6, (1, -1)) + belt(b, wy, "leather", (.3, .19, .11), .032, .05) + boots(b, J, (.25, .19, .14), 1.0)
    o += hood(J, "cloth", (.3, .29, .3), 1.0, .0, .2, 6, .05) + pauldron(J, "L", .95, "metal", (.45, .43, .42), 2) + [q for S in ("Left", "Right") for q in bracer(b, J, S, (.3, .2, .12), off=.030, lace=(.50, .40, .26))]; return b, J, o


@cast
def odile():
    """Precentor Odile, who has never once missed"""
    b = mh.body(0, .84, .4, .38, .64); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; C, W = (.36, .07, .1), (.92, .89, .82); o = [skin(b, FACE, TONES[0]), skin(b, HAND, TONES[0])] + eyes(b, (.35, .42, .5)) + hair(b, J, (.6, .59, .57), .015, long=True)
    o += tunic(b, J, C, wy - .05, sleeve=ARMU + ARML, off=.015, flare=.0, low=-.01)[:1] + [skirt(b, J, wy + .01, .03, .19, .022, 46, 14, "cloth", C, .024, 9, seed=15, back=.1), skirt(b, J, wy + .02, .46, .14, .040, 42, 11, "cloth", W, .02, 10, seed=16)] + sleeves(b, J, "cloth", W, .12, 1.0, .02) + belt(b, wy + .030, "cape", np.array(C) * 1.1, .036, .048, False) + [limb(b, TORSO + ARMU, .029, 13, "cloth", W, thr=.62, test=lambda c: (c[:, 1] > wy - .03) & (c[:, 1] < J[0][IX["Neck"]][1] - .02))]
    o += tabard(b, J, (.78, .58, .2), .5, .055, "cloth", False, 0, 5, (1,)) + [cape(b, J, .05, .7, "cape", (.5, .1, .13), 7, 0, 30, 16)] + boots(b, J, (.2, .12, .1), .3)
    n = J[0][IX["Spine1"]] + [0, -.1, .2]; o.append(rigid(uni(*[cap(n + [np.cos(a) * .0, np.sin(a) * .0, 0], n + [np.cos(a) * .045, np.sin(a) * .045, 0], .007, .003) for a in np.arange(8) * np.pi / 4], sph(n, .018), k=.004), n - .07, n + .07, .006, 120, "Spine1", "metal", GOLD)); return b, J, o


def singer(male, seed, tone, hcol):
    b = mh.body(1. if male else 0., .5 + .1 * seed, .45, .5, .5); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; C, W = (.4, .08, .1), (.9, .87, .8); o = [skin(b, FACE, tone), skin(b, HAND, tone)] + eyes(b) + hair(b, J, hcol, .016, beard=.03 if male else 0, long=not male)
    o += tunic(b, J, C, wy - .05, sleeve=ARMU + ARML, off=.014, flare=.0, low=-.01)[:1] + [skirt(b, J, wy + .01, .06, .17, .022, 40, 12, "cloth", C, .02, 8, seed=seed), skirt(b, J, wy + .02, .56, .12, .038, 38, 9, "cloth", W, .016, 9, seed=seed + 4)] + sleeves(b, J, "cloth", W, .08, .9, .02) + belt(b, wy + .030, "cape", np.array(C) * 1.1, .036, .048, False) + [limb(b, TORSO + ARMU, .029, 13, "cloth", W, thr=.62, test=lambda c: (c[:, 1] > wy - .03) & (c[:, 1] < J[0][IX["Neck"]][1] - .02))]
    return b, J, o + boots(b, J, (.2, .13, .1), .3)
@cast
def alto(): return singer(False, 1, TONES[2], (.18, .12, .08))
@cast
def tenor(): return singer(True, 2, TONES[1], (.4, .26, .14))


@cast
def vesper():
    """a sister of the lamps"""
    b = mh.body(0, .45, .45, .42, .56); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; N, W = (.15, .17, .3), (.9, .87, .8); o = [skin(b, FACE, TONES[3]), skin(b, HAND, TONES[3])] + eyes(b, (.3, .4, .45))
    o += tunic(b, J, N, wy - .05, sleeve=ARMU + ARML, off=.016, flare=.0) + sleeves(b, J, "cloth", N, .11, 1.0, .04) + [skirt(b, J, wy + .01, .035, .18, .024, 46, 14, "cloth", N, .024, 9, seed=21, back=.05)]
    o += tabard(b, J, W, .3, .08, "cloth", True, 0, 6, (1,), None, .5) + [hood(J, "cloth", W, .97, .0, .09, 5, .0)[1], hood(J, "cloth", N, 1.05, -.03, .1, 9, .05)[0]] + [limb(b, ["Head"], .011, 4, "cloth", W, test=lambda c: (c[:, 1] > eyepos(b)[1] + .036) | (c[:, 2] < eyepos(b)[2] - .05))] + belt(b, wy, "leather", (.3, .18, .1), .015, .05) + boots(b, J, (.2, .13, .1), .3)
    k = J[0][IX["LeftUpLeg"]] + [.12, .02, .06]; o.append(rigid(uni(*[sph(k + [np.sin(a) * .02, -.05 * i, 0], .012) for i, a in enumerate(np.arange(7) * .8)], k=.004), k - [.07, .36, .07], k + .06, .007, 200, "Hips", "metal", GOLD)); return b, J, o


@cast
def halberdier():
    """the Gate Guard of Dawnhold"""
    b = mh.body(1, .5, .75, .45, .78); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; R, G = (.5, .1, .09), (.82, .64, .28); o = [skin(b, FACE, TONES[1])] + eyes(b) + tunic(b, J, R, .58, "quilt", ARMU + ARML, 5, .008, .15) + trousers(b, np.array(R) * .8)
    o += plate(b, J, STEEL, G, arms=False, legs=False, helm=None, pauld=.01, gaunt=False) + belt(b, wy, "leather", (.25, .15, .1), .026, .062)
    for S in "LR": o += pauldron(J, S, 1.12, "metal", STEEL, 3)
    o += [q for S in ("Left", "Right") for q in bracer(b, J, S, STEEL, "metal", .032, t1=1.0)] + [limb(b, HAND, .008, 2, "leather", (.25, .16, .1))] + greaves(b, J, STEEL) + boots(b, J, (.18, .12, .09), .45)
    o.append(limb(b, ["Head", "Neck1", "Neck"], .02, 9, "mail", (.6, .6, .63), test=lambda c: ((c[:, 2] < eyepos(b)[2] - .055) | (c[:, 1] < eyepos(b)[1] - .1)) & (c[:, 1] < eyepos(b)[1] + .09))); o += helmet(J, "sallet", col=STEEL) + [cape(b, J, .5, .4, "cape", R, 6, 0, 24, 12, .03)]
    c = headc(J); o.append(rigid(path([c + [0, .165, .04], c + [0, .24, .0], c + [0, .25, -.09], c + [0, .16, -.2], c + [0, .03, -.24]], [.012, .03, .034, .026, .006]), c + [-.06, -.02, -.3], c + [.06, .32, .1], .012, 260, "Head", "fur", (.86, .8, .7))); return b, J, o


@cast
def arbalest():
    """a crossbow of the last line, and the woman who carries it"""
    b = mh.body(0, .5, .62, .45, .6); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; C, D = (.36, .27, .2), (.45, .2, .12); o = [skin(b, FACE, TONES[2]), skin(b, HAND, TONES[2])] + eyes(b, (.3, .24, .16)) + tunic(b, J, C, .6, "quilt", ARMU + ARML, 7, .02, .09) + trousers(b, (.24, .2, .18))
    o.append(limb(b, TORSO, .03, 9, "leather", (.27, .16, .1), test=lambda c: (c[:, 1] > wy - .03) & (c[:, 1] < J[0][IX["LeftArm"]][1] - .06))); o += belt(b, wy, off=.055, h=.03) + boots(b, J, (.2, .13, .09), .9) + [hood(J, "cloth", D, 1.0, .0, .1, 4, .0)[1], limb(b, ["Head"], .012, 5, "cloth", D, test=lambda c: c[:, 2] < eyepos(b)[2] - .06)] + helmet(J, "kettle", col=(.5, .46, .42)) + pauldron(J, "L", .95, "metal", (.5, .46, .42), 2)
    o += [q for S in ("Left", "Right") for q in bracer(b, J, S, (.24, .15, .1), off=.030, lace=(.46, .36, .22))]; o += scarf_(b, J, D) + board_(J, (.42, .33, .24), (.62, .52, .38), "planks") + quiver_(J); return b, J, o


def scarf_(b, J, col): return [limb(b, ["Head", "Neck1", "Neck"], .017, 6, "cloth", col, test=lambda c: (c[:, 1] < eyepos(b)[1] - .038) & (c[:, 1] > eyepos(b)[1] - .16))]
def board_(J, col, rim, mat="planks"):
    """a big board to stand behind, slung on the back"""
    q = J[0][IX["Spine1"]] + [0, -.08, -.235]; o = []
    for i in range(5): x = (i - 2) * .115; o.append(rigid(box(q + [x, .02 * (i % 2), -.012 - .9 * x * x * -1], (.054, .5 + .02 * (i % 3), .014), .006), q + [x - .08, -.6, -.06], q + [x + .08, .62, .09], .015, 90, "Spine1", mat, np.array(col) * (.9 + .1 * (i % 3))))
    for y in (-.3, .3): o.append(rigid(path([q + [-.28, y, .055], q + [0, y, -.03], q + [.28, y, .055]], [.017] * 3), q + [-.33, y - .05, -.07], q + [.33, y + .05, .1], .012, 160, "Spine1", "metal", rim))
    return o
def quiver_(J):
    q = J[0][IX["RightUpLeg"]] + [-.13, -.02, -.02]; o = [rigid(box(q, (.032, .13, .055), .01), q - [.07, .18, .1], q + [.07, .18, .1], .011, 160, "RightUpLeg", "leather", (.3, .18, .1))]
    for k in range(5): p = q + [(-1) ** k * .012, .1, -.035 + k * .017]; o.append(rigid(cap(p, p + [0, .1, 0], .006), p - .03, p + [.03, .13, .03], .008, 40, "RightUpLeg", "cloth", (.8, .74, .62)))
    return o


@cast
def stoker():
    """he kept the engines warm at the Yard. They found him something else to keep warm"""
    b = mh.body(1, .62, .95, .82, .5); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; L = (.27, .16, .1); o = [skin(b, FACE, TONES[1]), skin(b, ARMU + ["LeftShoulder", "RightShoulder"], TONES[1])] + eyes(b, (.3, .3, .28)) + hair(b, J, (.16, .12, .1), .02, 5, .05) + tunic(b, J, (.4, .34, .28), .66, "cloth", [], 9, .014, .05) + trousers(b, (.2, .17, .16))
    o += tabard(b, J, np.array(L) * 1.2, .3, .16, "leather", False, 0, 3, (1,), wy + .33, .4) + belt(b, wy, "leather", (.18, .11, .07), .034, .06) + [limb(b, HAND, .012, 3, "leather", np.array(L) * .9)] + [q for S in ("Left", "Right") for q in bracer(b, J, S, np.array(L) * .9, off=.026, lace=(.46, .36, .22))] + boots(b, J, (.15, .1, .08), .8); o[-1].flag = 0.
    e = eyepos(b); o += [rigid(uni(*[(lambda p, s=s: np.hypot(np.hypot(p[..., 0] - s * .034, p[..., 1] - e[1]) - .024, p[..., 2] - e[2] - .022) - .007) for s in (1, -1)], k=.004), e + [-.09, -.05, -.01], e + [.09, .05, .06], .005, 260, "Head", "metal", (.62, .45, .22)), limb(b, ["Head"], .012, 3, "leather", L, test=lambda c: (np.abs(c[:, 1] - e[1]) < .014) & (c[:, 2] < e[2] - .01))]
    q = J[0][IX["Spine1"]] + [0, -.08, -.29]; v, t = lathe([(.0005, -.3), (.1, -.29), (.155, -.23), (.165, 0), (.155, .2), (.1, .28), (.045, .31), (.045, .38), (.0005, .385)], 26); o.append(Piece(v + q, t, one("Spine1"), "metal", (.46, .3, .2)))
    for y in (-.2, -.02, .17): v, t = lathe([(.158, -.016), (.176, -.014), (.176, .014), (.158, .016)], 26); o.append(Piece(v + q + [0, y, 0], t, one("Spine1"), "metal", (.28, .26, .25)))
    for a in (-.5, .0, .5): p = q + [np.sin(np.pi + a) * .164, -.11, np.cos(np.pi + a) * .164]; o.append(rigid(box(p, (.017, .055, .017), .006), p - [.04, .08, .04], p + [.04, .08, .04], .008, 60, "Spine1", "soul", (1., .42, .1)))
    o.append(rigid(path([q + [.03, .3, 0], q + [-.1, .4, .04], q + [-.22, .3, .1], q + [-.27, .1, .16]], [.022] * 4), q + [-.33, .04, -.05], q + [.08, .46, .22], .014, 220, "Spine1", "leather", (.16, .11, .09)))
    for s in (1, -1): o.append(rigid(path([q + [s * .13, .2, .1], J[0][IX["Spine1"]] + [s * .13, .13, .1], J[0][IX["Spine1"]] + [s * .12, -.12, .16]], [.017] * 3), q + [min(0, s * .22) - .03, -.12, .02], q + [max(0, s * .22) + .03, .36, .55], .013, 180, "Spine1", "leather", L))
    return b, J, o


@cast
def skeleton_arbalest():
    return bony(lambda b, J, wy: helmet(J, "sallet", col=(.4, .34, .29)) + board_(J, (.3, .24, .19), (.42, .34, .28)) + quiver_(J) + belt(b, wy - .03, off=.02) + [skirt(b, J, wy - .02, .5, .08, .012, 32, 8, "cloth", (.28, .13, .09), .022, 6, tatter=.2, seed=12)] + tabard(b, J, (.28, .13, .09), .6, .12, tatter=.2, seed=4, sides=(1,), emblem=False), (.95, .9, .82))


@cast
def quill():
    """Perpetua Quill, who has not needed to look anything up for thirty years"""
    b = mh.body(0, .97, .35, .42, .5); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; C, W = (.17, .24, .2), (.8, .76, .66); o = [skin(b, FACE, TONES[3]), skin(b, HAND, TONES[3])] + eyes(b, (.8, .83, .85)) + hair(b, J, (.86, .85, .82), .016, 5, style="up")
    o += tunic(b, J, C, wy - .05, sleeve=ARMU + ARML, off=.016, flare=.0) + [skirt(b, J, wy + .01, .05, .16, .024, 44, 13, "cloth", C, .022, 9, seed=31)] + sleeves(b, J, "cloth", C, .06, .95, .03) + [cape(b, J, .88, .46, "cloth", (.42, .32, .24), 8, .05, 22, 8, .02)]
    o += tabard(b, J, W, .34, .12, "cloth", False, 0, 3, (1,), wy + .02) + belt(b, wy, "leather", (.25, .16, .1), .014, .05) + boots(b, J, (.18, .12, .1), .3); c = headc(J); o += bun_(c, [0, .09, -.1], .050, (.86, .85, .82))
    k = J[0][IX["RightUpLeg"]] + [-.12, .02, .06]; o.append(rigid(uni(*[cap(k + [i * .012, 0, 0], k + [i * .02 - .02, -.13 - .02 * (i % 2), .01], .0055) for i in range(4)], sph(k, .02), k=.004), k - [.06, .2, .05], k + .06, .006, 160, "Hips", "metal", (.5, .46, .4))); return b, J, o


@cast
def porter():
    """a night porter of the College, in a coat that was cut for somebody else"""
    b = mh.body(1, .72, .4, .6, .55); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; C = (.13, .16, .26); o = [skin(b, FACE, TONES[1]), skin(b, HAND, TONES[1])] + eyes(b, (.35, .3, .24)) + hair(b, J, (.42, .38, .34), .015, 5, .04)
    o += tunic(b, J, C, .34, "cloth", ARMU + ARML, 13, .024, .1) + trousers(b, (.2, .19, .2)) + belt(b, wy, "leather", (.2, .13, .09), .024, .058) + boots(b, J, (.14, .1, .08), .5) + cap_(J, np.array(C) * .8, 4) + [cape(b, J, .92, .44, "cloth", np.array(C) * .85, 10, 0, 22, 7, .01)]
    n = J[0][IX["Spine1"]] + [0, -.02, .15]; o += [rigid(ell(n - [0, .085 * i, -.004 * i], (.014, .014, .008)), n - [.03, .085 * i + .03, .03], n + [.03, .03 - .085 * i, .04], .006, 30, "Spine1" if i < 2 else "LowerBack", "metal", GOLD) for i in range(4)]; return b, J, o


@cast
def marshal():
    """Marshal Oda Renn, who taught most of the ones on that hill how to stand on a hill"""
    b = mh.body(0, .78, .66, .42, .68); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; R, G = (.46, .09, .08), (.74, .56, .26); o = [skin(b, FACE, TONES[1])] + eyes(b, (.36, .42, .4)) + hair(b, J, (.5, .47, .44), .015, long=True) + tunic(b, J, R, .56, "quilt", ARMU + ARML, 9, .01, .14) + trousers(b, np.array(R) * .7)
    o += plate(b, J, (.62, .62, .64), G, arms=False, legs=False, helm=None, pauld=.01, gaunt=False) + belt(b, wy, "leather", (.25, .15, .1), .03, .064) + pauldron(J, "L", 1.2, "metal", (.62, .62, .64), 4) + pauldron(J, "R", 1.0, "metal", (.62, .62, .64), 3)
    o += [q for S in ("Left", "Right") for q in bracer(b, J, S, (.62, .62, .64), "metal", .030, t1=1.0)] + [limb(b, HAND, .008, 2, "leather", (.25, .16, .1))] + greaves(b, J, (.6, .6, .62)) + boots(b, J, (.18, .12, .09), .5)
    o += [limb(b, ["Neck1", "Neck"], .022, 7, "mail", (.6, .6, .63))] + tabard(b, J, (.88, .83, .72), .42, .13, "cloth", True, .05, 6, (1,), wy + .02) + [cape(b, J, .06, .8, "cape", R, 12, 0, 30, 16)]
    c = headc(J); CARVED or o.append(HD.plait([c + [.0, .035, -.118], c + [.012, -.03, -.150], c + [.03, -.11, -.158], c + [.055, -.19, -.168], c + [.075, -.27, -.176]], (.027, .026, .024, .021, .012), (.52, .49, .46), 5)); return b, J, o


# ---- the same trades, and other people in them
def watch(male, age, mus, wei, hei, tone, hcol, head, long=False, beard=0., iris=(.35, .3, .24), seed=1):
    """somebody else in the coat of the watch"""
    b = mh.body(1. if male else 0., age, mus, wei, hei); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; o = [skin(b, FACE, tone)] + eyes(b, iris) + hair(b, J, hcol, .017, 5, beard=beard, long=long, scalp=head != "sallet") + tunic(b, J, (.52, .47, .39), .6, "quilt", ARMU + ARML, seed, .021, .08) + trousers(b, (.3, .28, .27))
    o += tabard(b, J, (.62, .16, .12), .52, .17) + belt(b, wy, col=(.25, .16, .1), off=.05) + [limb(b, HAND, .007, 2, "leather", (.25, .16, .1))]
    if head == "sallet": o += [limb(b, ["Head", "Neck1", "Neck"], .02, 9, "mail", (.6, .6, .63), test=lambda c: ((c[:, 2] < eyepos(b)[2] - .055) | (c[:, 1] < eyepos(b)[1] - .1)) & (c[:, 1] < eyepos(b)[1] + .09))] + helmet(J, "sallet", col=STEEL)
    else: o += [limb(b, ["Neck1", "Neck"], .02, 7, "mail", (.6, .6, .63))] + (helmet(J, "kettle", col=STEEL) if head == "kettle" else [])
    for S in "LR": o += pauldron(J, S, .92, "metal", STEEL, 2)
    return b, J, o + greaves(b, J, STEEL) + boots(b, J, (.2, .13, .09), .4)
@cast
def guard_b(): return watch(True, .8, .72, .82, .46, TONES[1], (.5, .47, .43), "bare", beard=.03, iris=(.3, .36, .42), seed=21)
@cast
def guard_c(): return watch(False, .5, .55, .44, .52, TONES[3], (.44, .22, .1), "kettle", True, iris=(.3, .42, .3), seed=22)
@cast
def guard_d(): return watch(True, .5, .45, .3, .74, TONES[2], (.12, .08, .06), "sallet", seed=23)
@cast
def archer_b():
    """a ranger who has lost her hood"""
    b = mh.body(0, .5, .5, .36, .5); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; h = J[0]; G = (.27, .24, .15); o = [skin(b, FACE, TONES[0]), skin(b, HAND, TONES[0])] + eyes(b, (.3, .4, .34)) + hair(b, J, (.5, .2, .08), .018, long=True) + tunic(b, J, G, .62, "cloth", ARMU + ARML, 25, .016) + trousers(b, (.24, .2, .16))
    o.append(limb(b, TORSO, .026, 9, "leather", (.3, .2, .12), test=lambda c: (c[:, 1] > wy - .02) & (np.abs(c[:, 0]) < .15) & (c[:, 1] < h[IX["LeftArm"]][1] + .02))); o += [cape(b, J, .5, .34, "cloth", (.17, .22, .14), 7, .06, 24, 10, .02)] + belt(b, wy, off=.04) + boots(b, J, (.24, .16, .1), .85) + [q for S in ("Left", "Right") for q in bracer(b, J, S, (.27, .18, .1), off=.026, lace=(.50, .40, .26))]
    return b, J, o + scarf_(b, J, (.17, .22, .14)) + quiver_(J)
@cast
def knight_b():
    """a crusader who likes to see what he is doing"""
    b = mh.body(1, .66, .82, .58, .66); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; o = [skin(b, FACE, TONES[1])] + eyes(b, (.32, .36, .42)) + hair(b, J, (.3, .2, .12), .016, 5, beard=.026, scalp=False) + plate(b, J, STEEL, GOLD, helm=None, pauld=1.2) + tabard(b, J, (.88, .84, .76), .42, .15, topy=wy - .055, sides=(1,)) + [cape(b, J, .16, .66, "cape", (.85, .8, .7), 6, 0)] + [limb(b, TORSO + LEGU, .009, 6, "mail", (.5, .5, .53))]
    return b, J, o + [limb(b, ["Head", "Neck1", "Neck"], .02, 9, "mail", (.6, .6, .63), test=lambda c: ((c[:, 2] < eyepos(b)[2] - .055) | (c[:, 1] < eyepos(b)[1] - .14)) & (c[:, 1] < eyepos(b)[1] + .09))] + helmet(J, "sallet", col=STEEL)
@cast
def peasant3():
    """somebody's grandfather"""
    b = mh.body(1, .97, .4, .62, .42); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; C = (.38, .34, .4); o = [skin(b, FACE, TONES[0]), skin(b, HAND, TONES[0])] + eyes(b, (.36, .44, .5)) + hair(b, J, (.8, .78, .74), .018, 5, beard=.036) + tunic(b, J, C, .56, "cloth", ARMU + ARML, 26, .022, .1) + trousers(b, (.27, .24, .22)) + belt(b, wy, col=(.24, .16, .1), off=.05)
    return b, J, o + [cape(b, J, .8, .42, "cloth", (.3, .26, .22), 11, .05, 24, 8, .02)] + neck_(b, J, (.46, .2, .14)) + boots(b, J, (.22, .15, .1), .5)
@cast
def woman2():
    """a widow, with her sleeves rolled"""
    b = mh.body(0, .84, .5, .74, .42); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; C = (.24, .28, .38); o = [skin(b, FACE, TONES[1]), skin(b, HAND + ARML, TONES[1])] + eyes(b) + hair(b, J, (.44, .4, .37), .014, 4) + tunic(b, J, C, .7, seed=27) + [skirt(b, J, wy, .08, .22, .028, 42, 12, "cloth", np.array(C) * .85, .024, 8, seed=27)] + tabard(b, J, (.82, .78, .7), .3, .15, "cloth", False, 0, 3, (1,), wy + .02)
    return b, J, o + belt(b, wy + .005, col=(.25, .16, .1)) + boots(b, J, (.2, .14, .1), .4) + [hood(J, "cloth", (.78, .74, .66), 1.0, .0, .08, 6, .0)[1]]
@cast
def woman3():
    """the miller's eldest"""
    b = mh.body(0, .5, .42, .36, .58); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; C = (.5, .4, .2); o = [skin(b, FACE, TONES[3]), skin(b, HAND + ARML, TONES[3])] + eyes(b, (.28, .42, .5)) + hair(b, J, (.78, .56, .28), .02, long=True) + tunic(b, J, (.8, .76, .68), .7, seed=28) + [limb(b, TORSO, .031, 8, "cloth", C, test=lambda c: (c[:, 1] > wy - .03) & (c[:, 1] < J[0][IX["LeftArm"]][1] - .03) & (np.abs(c[:, 0]) < .16)), skirt(b, J, wy, .12, .2, .026, 40, 12, "cloth", C, .022, 8, seed=28)]
    return b, J, o + belt(b, wy + .012, col=(.3, .2, .12), off=.040) + boots(b, J, (.24, .16, .1), .6)

# ------------------------------------------------------------------ the people who live in the villages
STRAW = [(.104, .0), (.17, -.004), (.215, -.012), (.217, -.006), (.17, .004), (.11, .01), (.1, .06), (.08, .098), (.0005, .104)]
def neck_(b, J, col): e = eyepos(b)[1]; n = J[0][IX["Neck"]][1]; return [limb(b, ["Neck1", "Neck", "Spine1"], .02, 6, "cloth", col, test=lambda c: (c[:, 1] < e - .135) & (c[:, 1] > n - .035) & (np.abs(c[:, 0]) < .105), thr=.2)]
def waistcoat_(b, J, wy, col, mat="cloth"):
    """over the shoulders, open in front as far as it goes, and no sleeves"""
    h = J[0]; ny, nz = h[IX["Neck"]][1], h[IX["Neck"]][2]; sx, sy = np.abs(h[IX["LeftArm"]][0]), h[IX["LeftArm"]][1]; x_ = lambda c: np.abs(c[:, 0]); v_ = lambda c: .01 + (sx * .50 - .01) * np.clip((c[:, 1] - wy - .08) / (sy - wy - .08), 0, 1)
    return limb(b, TORSO + ARMU, .025, 9, mat, col, thr=.6, test=lambda c: (c[:, 1] > wy - .06) & (x_(c) < sx * np.where(c[:, 1] > sy - .02, .84, .93)) & (c[:, 1] < ny + .03) & ~((np.hypot(c[:, 0], c[:, 2] - nz) < sx * .48) & (c[:, 1] > ny - .045)) & ~((x_(c) < v_(c)) & (c[:, 2] > nz) & (c[:, 1] > wy + .06)))
@cast
def smith():
    """Will Harker, who has done every hinge in Dunmere twice"""
    b = mh.body(1, .62, .95, .66, .66); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; o = [skin(b, FACE, TONES[1]), skin(b, HAND + ARML, TONES[1])] + eyes(b, (.3, .24, .16)) + hair(b, J, (.16, .11, .08), .012, 4, .03) + tunic(b, J, (.56, .5, .4), .68, "cloth", ARMU, 41, .016) + trousers(b, (.2, .18, .17))
    o += tabard(b, J, (.24, .14, .08), .3, .19, "leather", False, .01, 4, (1,), J[0][IX["Spine1"]][1] + .04, .3); o += belt(b, wy, "leather", (.16, .1, .07), .026, .058) + boots(b, J, (.14, .1, .08), .9)
    return b, J, o + bracer(b, J, "Right", (.2, .12, .08), lace=(.44, .34, .2)) + bracer(b, J, "Left", (.2, .12, .08), lace=(.44, .34, .2))
@cast
def granny():
    """Bet Amory, who puts out two cups"""
    b = mh.body(0, 1.0, .3, .5, .24); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; C = (.3, .22, .3); o = [skin(b, FACE, TONES[3]), skin(b, HAND, TONES[3])] + eyes(b, (.4, .5, .55)) + hair(b, J, (.9, .89, .87), .014, 4, style="up") + tunic(b, J, C, wy - .05, sleeve=ARMU + ARML, off=.018, flare=.0)
    o += [skirt(b, J, wy + .01, .05, .2, .026, 44, 13, "cloth", C, .024, 9, seed=42)] + tabard(b, J, (.74, .7, .62), .22, .14, "cloth", False, 0, 3, (1,), wy + .02) + belt(b, wy, "cloth", (.6, .56, .5), .012, .046, False) + [cape(b, J, .74, .52, "cloth", (.52, .24, .2), 43, .05, 24, 9, .03)] + boots(b, J, (.2, .14, .11), .3)
    c = headc(J); o += bun_(c, [0, .055, -.115], .042, (.9, .89, .87)); return b, J, o + neck_(b, J, (.6, .5, .4))
@cast
def stout():
    """somebody who has been eleven years on the parish council"""
    b = mh.body(1, .78, .45, 1.0, .42); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; o = [skin(b, FACE, (.88, .62, .52)), skin(b, HAND, (.88, .62, .52))] + eyes(b, (.32, .4, .44)) + hair(b, J, (.62, .56, .48), .014, 4, .026) + tunic(b, J, (.8, .76, .66), .7, "cloth", ARMU + ARML, 44, .016) + trousers(b, (.3, .26, .2))
    o += [waistcoat_(b, J, wy, (.42, .26, .12))] + belt(b, wy - .02, "leather", (.22, .14, .09), .02, .05) + boots(b, J, (.2, .13, .09), .75) + neck_(b, J, (.62, .3, .16))
    def brim(v): v = v.copy(); r = np.hypot(v[:, 0], v[:, 2]); k = np.clip((r - .11) / .08, 0, 1); a = np.arctan2(v[:, 0], v[:, 2]); v[:, 1] += k * .012 * np.cos(a * 2); return v
    return b, J, o + hat_(J, [(.104, .0), (.15, -.002), (.186, -.004), (.188, .004), (.15, .008), (.11, .012), (.108, .07), (.095, .1), (.0005, .104)], (.24, .17, .12), bend=brim)
@cast
def lad():
    """Jem Pask, who has got eleven shillings"""
    b = mh.body(1, .42, .5, .34, .6); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; o = [skin(b, FACE, TONES[0]), skin(b, HAND + ARML, TONES[0])] + eyes(b, (.3, .42, .3)) + hair(b, J, (.46, .26, .12), .026, 6) + tunic(b, J, (.78, .74, .64), .68, "cloth", ARMU, 45, .016) + trousers(b, (.33, .27, .18))
    return b, J, o + [waistcoat_(b, J, wy, (.22, .32, .26))] + neck_(b, J, (.68, .26, .14)) + belt(b, wy, "leather", (.24, .15, .09), .02, .046) + boots(b, J, (.22, .14, .09), .85)
@cast
def maid():
    """Rosie Bell, who has said no twice, and was kind about it"""
    b = mh.body(0, .45, .45, .46, .46); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; C = (.24, .38, .42); o = [skin(b, FACE, TONES[0]), skin(b, HAND + ARML, TONES[0])] + eyes(b, (.34, .24, .14)) + hair(b, J, (.24, .13, .07), .018, long=True) + tunic(b, J, (.84, .8, .72), .7, seed=46)
    o += [waistcoat_(b, J, wy, C), skirt(b, J, wy, .1, .23, .028, 44, 13, "cloth", C, .026, 9, seed=46)] + tabard(b, J, (.86, .82, .74), .36, .13, "cloth", False, 0, 3, (1,), wy + .02) + belt(b, wy + .005, "cloth", (.8, .76, .68), .012, .05, False) + boots(b, J, (.24, .16, .11), .4)
    return b, J, o + cap_(J, (.84, .78, .66), 7)
@cast
def dame():
    """Dame Philippa Roe, who used to dance"""
    b = mh.body(0, .88, .3, .42, .58); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; C, W = (.32, .16, .38), (.86, .8, .7); o = [skin(b, FACE, TONES[3]), skin(b, HAND, TONES[3])] + eyes(b, (.36, .46, .5)) + hair(b, J, (.82, .8, .78), .018, 5, style="up") + tunic(b, J, C, .7, sleeve=ARMU + ARML, off=.014) + sleeves(b, J, "cloth", C, .09, 1.0, .03)
    o += [skirt(b, J, wy + .02, .02, .3, .022, 48, 15, "cloth", C, .03, 10, seed=47, back=.12)] + tabard(b, J, W, .12, .05, "cloth", False, 0, 4, (1,), wy + .02) + belt(b, wy + .015, "metal", GOLD, .014, .034) + fur(b, J, (.7, .64, .58), .7, 46, 9) + boots(b, J, (.3, .16, .2), .3)
    c = headc(J); o += bun_(c, [0, .1, -.07], .058, (.82, .8, .78)); return b, J, o + hat_(J, [(.104, .0), (.15, -.004), (.172, -.006), (.174, .001), (.14, .008), (.11, .012), (.104, .05), (.085, .072), (.0005, .078)], C, up=.066)
@cast
def clerk():
    """Master Ambrose Thole, who writes the replies as well"""
    b = mh.body(1, .84, .3, .3, .5); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; C = (.16, .2, .24); o = [skin(b, FACE, TONES[3]), skin(b, HAND, TONES[3])] + eyes(b, (.36, .4, .4)) + hair(b, J, (.68, .66, .63), .014, 5) + tunic(b, J, C, .36, "cloth", ARMU + ARML, 48, .024, .08) + trousers(b, (.18, .17, .18)) + belt(b, wy, "leather", (.2, .13, .09), .016, .056)
    o += tabard(b, J, (.84, .8, .72), .8, .05, "cloth", False, 0, 4, (1,), J[0][IX["Spine1"]][1] + .1) + boots(b, J, (.13, .1, .08), .4); c = headc(J); e = eyepos(b)
    for s in (1, -1): q = np.array([s * .033, e[1] - .004, e[2] + .036]); o.append(rigid(uni(lambda p, q=q: np.hypot(np.hypot(p[..., 0] - q[0], p[..., 1] - q[1]) - .021, p[..., 2] - q[2]) - .0028, k=.001), q - .034, q + .034, .0042, 150, "Head", "metal", GOLD))
    o.append(rigid(cap(c * [0, 0, 0] + [-.013, e[1], e[2] + .04], [.013, e[1], e[2] + .04], .0026, .0026), [-.03, e[1] - .02, e[2] + .02], [.03, e[1] + .02, e[2] + .06], .004, 40, "Head", "metal", GOLD)); return b, J, o + cap_(J, (.1, .1, .12), 9)
@cast
def logger():
    """Ennis Dray, who sleeps with the lantern lit"""
    b = mh.body(1, .55, 1.0, .82, .98); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; o = [skin(b, FACE, TONES[1]), skin(b, HAND, TONES[1])] + eyes(b, (.28, .36, .42)) + hair(b, J, (.42, .2, .08), .018, 5, .034) + tunic(b, J, (.4, .16, .12), .64, "cloth", ARMU + ARML, 49, .018, .04) + trousers(b, (.26, .22, .17))
    o += [waistcoat_(b, J, wy, (.3, .21, .13), "leather")] + fur(b, J, (.34, .25, .17), 1.0, 60, 5) + belt(b, wy, "leather", (.2, .13, .08), .034, .056) + boots(b, J, (.18, .12, .08), 1.05); return b, J, o + [q for S in ("Left", "Right") for q in bracer(b, J, S, (.36, .27, .18), "fur", .028)]
@cast
def minstrel():
    """Simon Orchard, who has never once danced"""
    b = mh.body(1, .6, .4, .4, .56); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; C = (.16, .34, .3); o = [skin(b, FACE, TONES[2]), skin(b, HAND, TONES[2])] + eyes(b, (.3, .22, .14)) + hair(b, J, (.13, .09, .07), .022, 6, .014) + tunic(b, J, C, .58, "cloth", ARMU + ARML, 50, .018, .07) + trousers(b, (.44, .28, .14)) + belt(b, wy, "leather", (.3, .19, .1), .018, .052)
    o += [cape(b, J, .7, .4, "cloth", (.62, .4, .14), 51, .0, 22, 9, .02)] + boots(b, J, (.26, .16, .1), .9)
    def tip(v): v = v.copy(); r = np.hypot(v[:, 0], v[:, 2]); k = np.clip((r - .11) / .09, 0, 1); v[:, 1] += k * (.035 * np.clip(v[:, 0] * 8, -.3, 1)); return v
    o += hat_(J, [(.104, .0), (.16, -.002), (.2, -.004), (.202, .003), (.16, .008), (.11, .012), (.1, .05), (.07, .085), (.0005, .092)], C, bend=tip); c = headc(J) + [.1, .09, -.03]; Q = [c, c + [.03, .07, -.05], c + [.03, .12, -.13]]; o.append(rigid(path(Q, [.006, .015, .002]), np.min(Q, 0) - .02, np.max(Q, 0) + .02, .007, 90, "Head", "cloth", (.82, .3, .14))); return b, J, o
@cast
def boy():
    """Kit, whose hens they are"""
    b = mh.body(1, .5, .5, .5, .5, child=1.0); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; o = [skin(b, FACE, TONES[1]), skin(b, HAND, TONES[1])] + eyes(b, (.3, .24, .16)) + hair(b, J, (.24, .15, .09), .018, 6) + trousers(b, (.3, .26, .2)) + tunic(b, J, (.44, .5, .54), .36, "cloth", ARMU + ARML, 52, .016, .05)
    return b, J, o + belt(b, wy, "leather", (.3, .2, .12), .014, .036, False) + boots(b, J, (.24, .16, .1), .6) + neck_(b, J, (.66, .24, .14)) + [waistcoat_(b, J, wy, (.34, .24, .15))] + cap_(J, (.36, .28, .2), 6)
@cast
def stranger():
    """you, with your hood up"""
    b = mh.body(1, .7, .4, .42, .62); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; C = (.36, .27, .18); o = [skin(b, FACE, (.5, .48, .44)), skin(b, HAND, (.7, .66, .58))] + eyes(b, (.3, .36, .3)) + tunic(b, J, (.42, .34, .24), .5, "cloth", ARMU + ARML, 53, .024, .06) + trousers(b, (.24, .2, .17)) + [skirt(b, J, wy + .01, .12, .18, .032, 44, 13, "cloth", C, .024, 9, .35, .03, 54)]
    o += sleeves(b, J, "cloth", C, .06, 1.08, .04) + [cape(b, J, .1, .7, "cape", C, 55, .02, 28, 16)] + hood(J, "cloth", C, 1.06, .085, .24, 56, .05) + belt(b, wy, "cloth", (.5, .42, .3), .016, .058, False) + boots(b, J, (.18, .13, .1), .8); return b, J, o + [limb(b, HAND, .007, 2, "cloth", (.46, .4, .32))]


# ------------------------------------------------------------------ Tallowcross, and others who had been left alone until now
def beak_(J, col=(.3, .2, .13), lens=(.75, .5, .2), long=1.0):
    """a leather face with a beak on it, stuffed with lavender"""
    c = headc(J); f = uni(ell(c + [0, -.012, .022], (.082, .108, .092)), path([c + [0, -.005, .095], c + [0, -.016, .17], c + [0, -.05, .17 + .085 * long], c + [0, -.1, .17 + .125 * long]], [.047, .036, .021, .004]), k=.03)
    o = [rigid(f, c - [.11, .15, .09], c + [.11, .12, .36], .0085, 900, "Head", "leather", col)]
    for s in (1, -1):
        q = c + [s * .036, .018, .098]; o.append(rigid(uni(lambda p, q=q: np.hypot(np.hypot(p[..., 0] - q[0], p[..., 1] - q[1]) - .021, p[..., 2] - q[2] - .004) - .006, k=.002), q - .04, q + .04, .005, 170, "Head", "metal", (.62, .47, .24))); o.append(rigid(ell(q, (.02, .02, .009)), q - .03, q + .03, .005, 70, "Head", "holy", np.array(lens) * .55))
    for y in (-.03, .05): o.append(rigid(sdf.sub(ell(c + [0, y, -.004], (.092, .011, .1)), ell(c + [0, y, -.004], (.084, .03, .092)), k=.001), c + [-.11, y - .03, -.13], c + [.11, y + .03, .11], .008, 170, "Head", "leather", np.array(col) * .6))
    return o
def kerchief_(b, J, col):
    """a cloth over the nose and mouth, tied behind"""
    c = headc(J); y = eyepos(b)[1] - .02; o = rigid(sdf.noise(lambda p: np.maximum(ell(c + [0, -.055, .012], (.091, .1, .114))(p), p[..., 1] - y - .06 * np.clip(-(p[..., 2] - c[2]), 0, .1)), .0015, 60), c + [-.12, -.19, -.13], c + [.12, .06, .15], .0085, 520, "Head", "cloth", col); return [o]
def cross_(b, J, y, col=(.62, .07, .05), s=1.0):
    """red paint, put on in a hurry"""
    z = J[0][IX["Spine1"]][2]; f = lambda c, h: rigid(lambda p: box(c, h, .003)(p + np.stack([p[..., 0] * 0, p[..., 0] * 0, p[..., 0] ** 2 * 2.2], -1)), np.array(c) - h - .03, np.array(c) + h + .03, .008, 160, "Spine1", "cloth", col); return [f((0, y, z + .198), np.array((.021 * s, .115 * s, .005))), f((0, y + .035 * s, z + .2), np.array((.08 * s, .02 * s, .005)))]


@cast
def doctor():
    """he comes round twice a day, and does not take the mask off"""
    b = mh.body(1, .55, .42, .3, .72); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; C = (.13, .115, .11); o = [skin(b, HAND, TONES[3])] + trousers(b, (.11, .1, .1))
    o += tunic(b, J, C, .72, "leather", ARMU + ARML, 4, .024, .06) + [skirt(b, J, wy + .015, .1, .2, .036, 44, 13, "leather", C, .02, 8, .4, .03, 7)] + sleeves(b, J, "leather", C, .06, 1.0, .05) + [limb(b, HAND, .008, 3, "leather", (.27, .17, .1))]
    o += beak_(J) + hood(J, "leather", np.array(C) * .85, 1.05, -.005, .2, 7, .0) + hat_(J, [(.108, .0), (.17, -.004), (.225, -.006), (.23, .004), (.17, .01), (.114, .014), (.108, .06), (.1, .082), (.0005, .088)], (.1, .085, .08), "leather", .085)
    o += belt(b, wy, "leather", (.3, .19, .1), .03, .05); k = J[0][IX["LeftUpLeg"]] + [.12, .0, .04]; o.append(rigid(uni(box(k, (.034, .06, .05), .012), box(k + [0, .045, .0], (.037, .018, .053), .008), k=.004), k - .1, k + .1, .011, 190, "Hips", "leather", (.33, .2, .11)))
    gc, gt, gr = ring_at(b, wy, .068, 36)
    for i, a in enumerate((-.92, -.62, -.34)): k = np.interp(a, gt, gr); q = np.array([gc[0] + np.sin(a) * k, wy - .045, gc[1] + np.cos(a) * k]); o.append(rigid(uni(ell(q, (.014, .026, .014)), cap(q, q + [0, .038, 0], .006), k=.006), q - .04, q + .055, .007, 70, "Hips", "soul", ((.55, .9, .3), (.95, .6, .2), (.4, .75, .95))[i]))
    return b, J, o + boots(b, J, (.12, .09, .07), .9)


@cast
def carter():
    """whoever is left to push it"""
    b = mh.body(1, .7, .9, .78, .5); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; C = (.34, .29, .22); o = [skin(b, FACE, TONES[1]), skin(b, HAND, TONES[1])] + eyes(b, (.3, .28, .22)) + []
    o += trousers(b, (.21, .19, .17)) + tunic(b, J, C, .56, "cloth", ARMU, 11, .028, .1, .05) + [limb(b, ARML, .02, 5, "cloth", (.62, .56, .44), thr=.5)] + tabard(b, J, (.5, .44, .33), .32, .17, "cloth", False, .06, 8, (1,), wy + .32, .42) + kerchief_(b, J, (.6, .55, .45))
    o += hood(J, "cloth", (.2, .18, .15), 1.1, .035, .24, 9, .02) + belt(b, wy, "cloth", (.45, .36, .22), .02, .05, False) + boots(b, J, (.16, .11, .08), .85) + [limb(b, HAND, .009, 3, "leather", (.24, .16, .1))]
    n = J[0][IX["Spine1"]] + [0, -.02, .19]; o.append(rigid(path([n + [-.09, .13, -.06], n + [0, -.02, .015], n + [.09, .13, -.06]], [.006] * 3), n - [.14, .08, .12], n + [.14, .2, .06], .008, 140, "Spine1", "cloth", (.5, .4, .25))); v, t = lathe([(.0005, .03), (.014, .026), (.02, -.005), (.034, -.03), (.03, -.032), (.0005, -.01)], 16); o.append(Piece(v + n + [0, -.05, .012], t, one("Spine1"), "metal", (.7, .52, .25)))
    return b, J, o


@cast
def flagel():
    """one of the ones who think that it is their fault"""
    b = mh.body(1, .5, .62, .16, .6); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; T = (.78, .6, .5); C = (.5, .45, .36); o = [skin(b, FACE + TORSO + ARMU + ARML + HAND, T)]
    o += [skirt(b, J, wy + .02, .1, .17, .026, 40, 12, "cloth", C, .024, 8, tatter=.14, seed=21)] + belt(b, wy + .01, "cloth", (.4, .31, .19), .018, .04, False) + trousers(b, C); c = headc(J)
    o += eyes(b, (.4, .4, .34)) + hair(b, J, (.34, .27, .2), .005, 2, .03, cut=.004); o.append(rigid(uni(*[path([c + [np.sin(a) * .1, .07 + .012 * np.sin(a * 5 + k), np.cos(a) * .115 - .01] for a in np.linspace(0, 6.283, 22)], [.0075] * 22) for k in (0, 2.4)], *[cap(c + [np.sin(a) * .1, .07, np.cos(a) * .115 - .01], c + [np.sin(a + .1) * .135, .07 + (.035 if i % 2 else -.012), np.cos(a + .1) * .15 - .01], .005, .0008) for i, a in enumerate(np.linspace(0, 5.98, 20))], k=.002), c + [-.15, .02, -.17], c + [.15, .13, .16], .0055, 900, "Head", "wood", (.25, .17, .1)))
    o.append(hood(J, "cloth", (.5, .45, .36), 1.0, .0, .1, 5, .02)[1])
    r = np.random.default_rng(3); bk = J[0][IX["Spine1"]]
    for i in range(9): a = r.uniform(-.5, .5); p = bk + [r.uniform(-.1, .1), r.uniform(-.2, .1), 0]; f = region(b, TORSO, test=lambda c, p=p, a=a: (c[:, 2] < 0) & (np.abs((c[:, 0] - p[0]) * np.sin(a) + (c[:, 1] - p[1]) * np.cos(a)) < .007) & (np.abs(c[:, 0] - p[0]) < .09)); o += [shell(b, f, .004, 2, .002, "flesh", (.5, .06, .05))] if len(f) > 2 else []
    for s in ("Left", "Right"): w = J[0][IX[s + "Hand"]]; e = J[0][IX[s + "ForeArm"]]; m = w * .86 + e * .14; o.append(limb(b, [s + "ForeArm"], .013, 3, "metal", (.36, .33, .3), test=lambda c, m=m: np.linalg.norm(c - m, axis=1) < .055))
    return b, J, o


@cast
def limer():
    """quicklime. It does not matter how careful he is"""
    b = mh.body(1, .45, .7, .62, .44); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; W = (.76, .74, .69); e = eyepos(b); o = [skin(b, FACE, TONES[0]), skin(b, HAND, TONES[0])] + eyes(b) + trousers(b, np.array(W) * .8)
    o += tunic(b, J, W, .6, "quilt", ARMU + ARML, 5, .03, .1, .02) + tabard(b, J, (.5, .42, .33), .3, .16, "leather", False, 0, 3, (1,), wy + .33, .4) + belt(b, wy, "leather", (.33, .24, .16), .03, .062) + [limb(b, HAND, .013, 3, "leather", (.55, .48, .4))] + boots(b, J, (.42, .37, .31), .95)
    o += hood(J, "cloth", np.array(W) * .92, 1.08, .0, .2, 4, .0) + kerchief_(b, J, (.86, .84, .78)); o.append(rigid(uni(*[(lambda p, s=s: np.hypot(np.hypot(p[..., 0] - s * .034, p[..., 1] - e[1]) - .025, p[..., 2] - e[2] - .024) - .008) for s in (1, -1)], k=.004), e + [-.09, -.05, -.01], e + [.09, .05, .06], .0055, 260, "Head", "leather", (.3, .2, .13)))
    q = J[0][IX["Spine1"]] + [-.02, -.12, -.25]; o.append(rigid(sdf.noise(uni(ell(q, (.16, .19, .11)), ell(q + [0, .2, 0], (.06, .05, .045)), k=.05), .008, 22), q - [.22, .26, .18], q + [.22, .32, .18], .017, 520, "Spine1", "cloth", (.7, .66, .56)))
    for s in (1, -1): o.append(rigid(path([q + [s * .1, .16, .06], J[0][IX["Spine1"]] + [s * .12, .13, .1], J[0][IX["Spine1"]] + [s * .12, -.12, .18]], [.014] * 3), q + [min(0, s * .22) - .03, -.12, .02], q + [max(0, s * .22) + .03, .4, .55], .013, 170, "Spine1", "leather", (.33, .24, .16)))
    return b, J, o


@cast
def ratter():
    """paid by the tail"""
    b = mh.body(1, .74, .34, .22, .66); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; C = (.3, .19, .13); o = [skin(b, FACE, TONES[2]), skin(b, HAND, TONES[2])] + eyes(b, (.4, .36, .2)) + hair(b, J, (.4, .37, .33), .022, 5, .03, long=False)
    o += trousers(b, (.27, .27, .2)) + tunic(b, J, C, .7, "cloth", ARMU + ARML, 13, .025, .06) + [skirt(b, J, wy + .02, .3, .16, .034, 40, 12, "cloth", C, .02, 7, .55, .1, 13)] + belt(b, wy, "leather", (.2, .13, .08), .026, .05) + boots(b, J, (.15, .11, .08), 1.05)
    def lean(v): v = v.copy(); k = np.clip(v[:, 1] / .2, 0, 1); v[:, 0] += k * k * .03; v[:, 2] -= k * .02; return v
    o += hat_(J, [(.104, .0), (.15, -.002), (.168, .004), (.15, .012), (.11, .014), (.103, .08), (.108, .16), (.112, .2), (.1, .205), (.0005, .2)], (.15, .12, .1), "cloth", .07, lean); h = J[0][IX["Hips"]]
    for i, a in enumerate((-1.3, -.8, .75, 1.25)): p = h + [np.sin(a) * .185, .02, np.cos(a) * .17]; d = p - [0, .2 + .03 * (i % 2), -.0]; o.append(rigid(uni(path([p, p * .5 + d * .5, d], [.004, .005, .012]), ell(d - [0, .05, 0], (.026, .058, .024)), sph(d - [0, .115, 0], .019), k=.014), d - [.07, .19, .07], p + .05, .009, 200, "Hips", "fur", ((.2, .17, .15), (.31, .25, .2))[i % 2]))
    return b, J, o


@cast
def cordon():
    """nobody in, and nobody out"""
    b = mh.body(1, .42, .78, .5, .62); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; o = [skin(b, FACE, TONES[1]), skin(b, HAND, TONES[1])] + eyes(b, (.3, .38, .42)) + hair(b, J, (.2, .14, .1), .012)
    o += trousers(b, (.25, .23, .22)) + tunic(b, J, (.42, .4, .36), .6, "quilt", ARMU + ARML, 6, .024, .08) + tabard(b, J, (.72, .69, .6), .42, .165, "cloth", False, .02, 6, (1, -1)) + cross_(b, J, J[0][IX["Spine1"]][1] - .03, s=1.25) + belt(b, wy, "leather", (.22, .14, .09), .03, .055)
    o += helmet(J, "kettle", col=(.5, .5, .52)) + kerchief_(b, J, (.8, .77, .68)) + pauldron(J, "L", .95, "metal", (.52, .52, .54), 2) + pauldron(J, "R", .95, "metal", (.52, .52, .54), 2) + [limb(b, HAND, .009, 3, "leather", (.24, .16, .1))] + boots(b, J, (.16, .11, .08), .95)
    return b, J, o


@cast
def surgeon():
    """he also does teeth"""
    b = mh.body(1, .5, .6, .36, .58); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; W = (.8, .77, .69); o = [skin(b, FACE, TONES[3]), skin(b, HAND + ARML, TONES[3])] + eyes(b, (.36, .46, .5)) + hair(b, J, (.16, .11, .08), .014, 4)
    o += trousers(b, (.2, .19, .2)) + tunic(b, J, W, .62, "cloth", ARMU, 15, .02, .05) + tabard(b, J, (.62, .5, .42), .22, .17, "leather", False, 0, 4, (1,), wy + .34, .42) + tabard(b, J, (.38, .06, .05), .4, .1, "leather", False, .12, 11, (1,), wy + .16, .3)[:1] + belt(b, wy, "leather", (.26, .16, .1), .034, .06)
    o[-3].v = o[-3].v + [.02, 0, .006]; o += cap_(J, (.3, .2, .13), 4) + kerchief_(b, J, (.7, .66, .57)) + boots(b, J, (.14, .1, .08), .8) + [q for S in ("Left", "Right") for q in bracer(b, J, S, (.45, .2, .16), off=.014, lace=(.62, .55, .42))]
    e = eyepos(b); q = e + [.034, 0, .028]; o.append(rigid(uni(lambda p: np.maximum(np.abs(np.hypot(p[..., 0] - q[0], p[..., 1] - q[1]) - .02) - .004, np.abs(p[..., 2] - q[2]) - .014), k=.001), q - .04, q + .04, .005, 200, "Head", "metal", (.7, .55, .28))); return b, J, [p for p in o if len(p.t)]


@cast
def falconer():
    """she had them all from the egg"""
    b = mh.body(0, .42, .55, .4, .6); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; C = (.2, .29, .17); o = [skin(b, FACE, TONES[1]), skin(b, HAND, TONES[1])] + eyes(b, (.35, .4, .25)) + hair(b, J, (.28, .16, .08), .016, long=True)
    o += trousers(b, (.36, .29, .2)) + [limb(b, ARMU + ARML, .013, 5, "cloth", (.7, .64, .5), thr=.4)] + tunic(b, J, C, .64, "leather", ARMU, 16, .026, .07) + [skirt(b, J, wy + .015, .42, .15, .034, 40, 11, "leather", C, .016, 6, .5, .03, 9)] + belt(b, wy, "leather", (.3, .18, .1), .03, .05, True, GOLD) + boots(b, J, (.24, .15, .09), 1.05)
    o += [limb(b, [x for x in HAND if x[0] == "L"], .011, 3, "leather", (.45, .28, .15)), *bracer(b, J, "Left", (.45, .28, .15), off=.030, t0=.10, t1=1.0, lace=(.62, .5, .3)), cape(b, J, .62, .5, "cloth", (.33, .24, .15), 8, .03, 22, 10, .06)]; c = headc(J)
    def tilt(v): v = v.copy(); v[:, 1] += v[:, 0] * .16; return v
    o += hat_(J, [(.1, .0), (.13, -.002), (.138, .006), (.112, .014), (.104, .05), (.08, .078), (.0005, .088)], (.28, .17, .1), "leather", .062, tilt); p = [c + [.1, .1, .02], c + [.16, .2, -.05], c + [.17, .29, -.14]]; o.append(rigid(uni(path(p, [.006, .02, .003]), k=.001), np.min(p, 0) - .04, np.max(p, 0) + .04, .008, 160, "Head", "fur", (.62, .42, .24)))
    return b, J, o


@cast
def fencer():
    """he has asked everybody he ever killed what they thought of it"""
    b = mh.body(1, .4, .6, .24, .7); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; C = (.44, .07, .1); o = [skin(b, FACE, TONES[2]), skin(b, HAND, TONES[2])] + eyes(b, (.28, .2, .12)) + hair(b, J, (.08, .06, .05), .018, 5, .016, long=True)
    o += trousers(b, (.12, .11, .13)) + [limb(b, ARMU + ARML, .016, 5, "cloth", (.85, .82, .74), thr=.4)] + tunic(b, J, C, .7, "quilt", [], 17, .024, .05) + sleeves(b, J, "cloth", (.85, .82, .74), .06, .98, .04) + [skirt(b, J, wy + .01, .56, .13, .032, 40, 9, "cloth", C, .016, 6, .5, .0, 9)]
    o += [cape(b, J, .6, .42, "cape", (.12, .1, .13), 7, .0, 22, 12, .06)] + belt(b, wy + .022, "cape", (.86, .66, .24), .038, .056, False) + boots(b, J, (.11, .08, .07), 1.12) + [limb(b, HAND, .007, 2, "leather", (.8, .74, .62))] + pauldron(J, "R", .9, "metal", (.75, .62, .34), 2); return b, J, o


@cast
def sorrel():
    """Doctor Amity Sorrel, Physician-General of Tallowcross. She stayed"""
    b = mh.body(0, .68, .45, .42, .66); J = mh.joints(b); wy = J[0][IX["LowerBack"]][1]; W, G = (.88, .85, .77), (.72, .54, .24); e = eyepos(b); o = [skin(b, FACE, TONES[2]), skin(b, HAND, TONES[2])] + eyes(b, (.3, .22, .14)) + hair(b, J, (.5, .48, .47), .016, 5, style="up")
    o += tunic(b, J, (.24, .3, .27), wy - .05, sleeve=ARMU + ARML, off=.014, seed=5, flare=.0) + [skirt(b, J, wy + .01, .05, .17, .028, 44, 13, "cloth", (.24, .3, .27), .02, 9, seed=5)] + tunic(b, J, W, wy - .05, "cloth", ARMU, 6, .030, .0) + sleeves(b, J, "cloth", W, .055, .96, .05) + [skirt(b, J, wy + .02, .14, .2, .042, 48, 14, "cloth", W, .022, 8, .7, .02, 6), cape(b, J, .3, .5, "cape", W, 4, .02, 24, 14, .06)]
    o += tabard(b, J, W, .3, .09, "cloth", True)[:1] + belt(b, wy, "leather", (.34, .2, .11), .034, .06, True, GOLD) + boots(b, J, (.2, .13, .09), .7) + [limb(b, HAND, .006, 2, "leather", (.42, .26, .16))]; c = headc(J)
    o += bun_(c, [0, .095, -.115], .052, (.5, .48, .47))
    o.append(rigid(uni(*[(lambda p, s=s: np.hypot(np.hypot(p[..., 0] - s * .034, p[..., 1] - e[1]) - .022, p[..., 2] - e[2] - .026) - .0028) for s in (1, -1)], cap(e + [-.012, 0, .026], e + [.012, 0, .026], .0024), *[cap(e + [s * .056, .004, .024], e + [s * .075, .008, -.07], .0022) for s in (1, -1)], k=.002), e + [-.09, -.04, -.09], e + [.09, .04, .045], .0036, 520, "Head", "metal", (.9, .7, .34)))
    gc, gt, gr = ring_at(b, wy, .072, 36)
    for i in range(6): a = -.95 + i * .38; k = np.interp(a, gt, gr); q = np.array([gc[0] + np.sin(a) * k, wy - .055, gc[1] + np.cos(a) * k]); o.append(rigid(uni(ell(q, (.013, .03, .013)), cap(q, q + [0, .042, 0], .0055), k=.006), q - .045, q + .06, .007, 70, "Hips", "holy", ((1, .75, .35), (.95, .9, .6), (.7, .95, .5))[i % 3]))
    n = J[0][IX["Spine1"]] + [.07, -.02, .19]; o.append(rigid(uni(box(n, (.008, .034, .006), .002), box(n + [0, .01, 0], (.024, .008, .006), .002), k=.002), n - .05, n + .05, .006, 70, "Spine1", "cloth", (.65, .08, .06))); return b, J, o


def ao(V, T, n=22, dist=.22):
    import bpy  # registers mathutils
    from mathutils.bvhtree import BVHTree
    from mathutils import Vector
    bv = BVHTree.FromPolygons(V.tolist(), T.tolist()); N = normals(V, T); r = R_(0); D = r.normal(size=(n, 3)); D /= np.linalg.norm(D, axis=1, keepdims=True); occ = np.zeros(len(V))
    for i in range(len(V)):
        nn = N[i]; p = Vector(V[i] + nn * .004); s = 0
        for d in D:
            e = d + nn * 1.02; h = bv.ray_cast(p, Vector(e), dist)
            if h[0] is not None: s += 1 - h[3] / dist
        occ[i] = s / n
    return np.clip(1 - occ * 1.25, .12, 1)


def export(name, b, J, pieces, path):
    g = GLB(); ids = g.skeleton(NAMES, PAR, J[0]); by = {}; off = 0; Vs, Ts = [], []
    for p in pieces: Vs.append(p.v); Ts.append(p.t + off); off += len(p.v)
    A = ao(np.concatenate(Vs), np.concatenate(Ts)); off = 0
    for p in pieces:
        p.A = A[off:off + len(p.v)].copy(); off += len(p.v); by.setdefault(p.mat, []).append(p)
        if p.mat not in ("skin", "hair", "eye"):  # a hem that is rolled in lies in the dark, but the face that leads there is not black
            top = p.A.copy()
            for i, j in ((0, 1), (1, 2), (2, 0)): np.maximum.at(top, p.t[:, i], p.A[p.t[:, j]]); np.maximum.at(top, p.t[:, j], p.A[p.t[:, i]])
            p.A = np.maximum(np.maximum(p.A, top * .62), getattr(p, "lit", 0))
    prims = []; tris = 0
    for m, ps in by.items():
        P_, N_, U_, U2, C_, J4, W4, I_ = [], [], [], [], [], [], [], []; o = 0
        for p in ps:
            n = getattr(p, "n", None); n = normals(p.v, p.t) if n is None else n; uv = p.uv
            if uv is None: n, uv = laid(p, n, 2.2)
            u2 = getattr(p, "uv2", None)
            if u2 is None: hm = getattr(p, "hem", None); u2 = np.stack([hm if hm is not None else np.zeros(len(p.v)), np.full(len(p.v), getattr(p, "flag", 0.0))], 1)
            j = np.argsort(-p.w, 1)[:, :4]; w = np.take_along_axis(p.w, j, 1); w = np.maximum(w, 0); w = w / np.maximum(w.sum(1, keepdims=True), 1e-9)
            P_.append(p.v); N_.append(n); U_.append(uv); U2.append(u2); C_.append(np.concatenate([np.clip(p.c, 0, 1), p.A[:, None]], 1)); J4.append(j); W4.append(w); I_.append(p.t + o); o += len(p.v); tris += len(p.t)
        prims.append(dict(pos=np.concatenate(P_), nrm=np.concatenate(N_), uv=np.concatenate(U_), uv2=np.concatenate(U2), col=np.concatenate(C_), joints=np.concatenate(J4), weights=np.concatenate(W4), idx=np.concatenate(I_), mat=g.material(m, double=m in ("cape", "ghost", "cloth", "hair", "fur"))))
    me = g.mesh("Body", prims, 0); root = g.node(name="Armature", children=[ids[0], me]); g.save(f"{path}/{name}.glb", [root]); coat(f"{path}/{name}.glb"); return tris


HERO = ("necromancer", "hale", "elowen", "bram", "ysolde", "cassian", "tobias", "mother", "abomination", "colossus", "captain", "nan", "queen", "wren", "sorrel")


def job(a):
    n, path, shot = a; b, J, ps = CAST[n](); ps = rest(hemmed(collars(fit(clear(ps, b), b)), J)); [wrapped(p, p.mantle[0], p.mantle[1], np.linspace(0, .34, p.mantle[0]), p.mat, 0) for p in ps if hasattr(p, "mantle") and p.mat in ("cloth", "cape", "leather") and p.uv is None]; ps = [lighten(p, .6 if n in HERO else .38) if p.mat not in ("bone", "skin", "eye", "soul", "holy", "fur", "rune") and not hasattr(p, "keep") else p for p in ps]; tones = [p for p in ps if p.mat == "skin"]
    for p in ps:
        if p.mat == "eye" and tones: p.flag = float(np.mean(tones[0].c[:, 0])) if np.ndim(tones[0].c) > 1 else float(tones[0].c[0])  # what colour the eyelids are
        if (p.mat in ("quilt", "mail") or hasattr(p, "round")) and p.uv is None: around(p, J, *{"quilt": (.8, (20 / 11, 8 / 11)), "mail": (2.6, (6, 2)), "metal": (1.0, (2, 1))}[p.mat])
    r = [(p.v.copy(), p.t.copy(), p.c.copy()) for p in ps]; t = export(n, b, J, ps, path)
    if shot:
        import rast; c = headc(J)
        rast.render(r, f"{shot}/c_{n}.png", ((.45, .08), (2.7, .08)), 480, (0, .95, 0), 2.35); rast.render(r, f"{shot}/f_{n}.png", ((.35, .05),), 480, c, .62)
    return n, t


if __name__ == "__main__":
    out, shot = sys.argv[1], (sys.argv[2] if len(sys.argv) > 2 and sys.argv[2] != "-" else None); only = sys.argv[3].split(",") if len(sys.argv) > 3 else list(CAST)
    with Pool(4) as p:
        for n, t in p.imap_unordered(job, [(n, out, shot) for n in only], 1): print(n, t, flush=True)

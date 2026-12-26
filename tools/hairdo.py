"""Hair, a lock at a time. Each lock is a narrow strip that grows out of the skin, follows it, and falls when there is nothing left to follow."""
import numpy as np
import mhbody as mh
from charkit import *
from scipy.spatial import cKDTree
R_ = np.random.default_rng
def U(v): return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
def ease(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


class Skull:
    """the body that the hair has to stay outside of"""
    def __init__(s, b, J):
        f = quads(BF[BG["body"]]); n = normals(b, f); u = np.unique(f); s.v, s.n, s.w = b[u], n[u], WT[u]; s.k = cKDTree(s.v); s.neck = J[0][IX["Neck"]][1]; s.b, s.J = b, J
    def near(s, p, m=5):
        d, i = s.k.query(p, k=m); w = 1 / (d + 1e-3) ** 2; w /= w.sum(-1, keepdims=True); return (s.v[i] * w[..., None]).sum(-2), U((s.n[i] * w[..., None]).sum(-2)), i[..., 0]
    def out(s, p, off):
        """moved, if it has to be, until it is that far outside"""
        q, n, i = s.near(p); d = np.einsum("...i,...i", p - q, n); return p + n * np.clip(off - d, 0, None)[..., None], n, d


def roots(b, faces, gap, r, most=2000):
    """places on those faces, no two of them nearer than gap"""
    t = quads(BF[faces]); A, B, C = b[t[:, 0]], b[t[:, 1]], b[t[:, 2]]; a = np.linalg.norm(np.cross(B - A, C - A), axis=1); i = r.choice(len(t), 16000, p=a / a.sum()); u = r.random((16000, 2)); u = np.where(u.sum(1, keepdims=True) > 1, 1 - u, u); p = A[i] + (B - A)[i] * u[:, :1] + (C - A)[i] * u[:, 1:]
    g = gap(p) if callable(gap) else np.full(len(p), gap); k = cKDTree(p); dead = np.zeros(len(p), bool); out = []
    for j in range(len(p)):
        if dead[j]: continue
        out.append(j); dead[k.query_ball_point(p[j], g[j])] = True
        if len(out) >= most: break
    return p[out]


def strips(P, N, w, lane, W, col, r, tip=.55):
    """P: every lock's points, N: which way is out at each. w: how wide. lane: which picture"""
    m, n = P.shape[:2]; T = U(np.gradient(P, axis=1)); S = U(np.cross(T, N)); t = np.linspace(0, 1, n); prof = np.interp(t, (0, .22, .6, 1), (.55, 1, .95, tip)); h = (np.broadcast_to(np.asarray(w, float), (m,))[:, None] * prof / 2)[..., None]
    V = np.stack([P - S * h, P + S * h], 2).reshape(m, -1, 3); i = np.arange(n - 1) * 2; q = np.stack([np.stack([i, i + 1, i + 3], 1), np.stack([i, i + 3, i + 2], 1)], 1).reshape(-1, 3); F = (q[None] + (np.arange(m) * 2 * n)[:, None, None]).reshape(-1, 3)
    flip = r.random(m) < .5; u0 = (lane + np.where(flip, .955, .045)) / 8; u1 = (lane + np.where(flip, .045, .955)) / 8; uv = np.stack([np.stack([np.repeat(u0[:, None], n, 1), np.repeat(u1[:, None], n, 1)], 2), np.broadcast_to(t[None, :, None] * .985 + .008, (m, n, 2))], -1).reshape(-1, 2)
    c = np.asarray(col, float) * np.clip(r.normal(1, .065, (m, 1)), .84, 1.18) * (1 + r.normal(0, .010, (m, 3))); p = Piece(V.reshape(-1, 3), F, np.repeat(W.reshape(m * n, -1), 2, 0), "hair", np.repeat(np.clip(c, 0, 1), 2 * n, 0)); side = S * .14; p.n = U(np.stack([N - side, N + side], 2)).reshape(-1, 3)
    p.uv = uv; p.uv2 = np.stack([np.broadcast_to(np.repeat(t, 2), (m, 2 * n)).ravel(), np.ones(2 * m * n)], 1); p.keep = True; return p


def comb(sk, P0, flow, L, n, off, r, down=0.0, lift=0.0):
    """from each root, along flow(p, normal, how far), for L metres. off: how far from the skin it lies, at the root and at the tip"""
    m = len(P0); p = P0.copy(); q, N, _ = sk.near(p); p = q + N * off[0]; Ps, Ns = [p], [N]; L = np.broadcast_to(L, (m,)); wob = r.normal(0, .16, (m, 3)); gone = np.zeros(m)
    for k in range(1, n):
        ds = (L / (n - 1))[:, None]; d = flow(p, N, gone) + wob; d = U(d - N * np.einsum("ij,ij->i", d, N)[:, None]) if down == 0 else U(d); p = p + d * ds; gone = gone + ds[:, 0]; t = k / (n - 1); o = off[0] + (off[1] - off[0]) * t + lift * np.sin(np.pi * t); p, N2, dd = sk.out(p, o)
        if down == 0: p = p - N2 * np.clip(dd - o, 0, None)[:, None] * .85  # it lies on the head
        N = N2; Ps.append(p); Ns.append(N)
    return np.stack(Ps, 1), np.stack(Ns, 1)


def head_w(P):
    w = np.zeros((*P.shape[:2], NB)); w[..., IX["Head"]] = 1; return w


def crop(b, J, sk, faces, e, col, L, style, seed):
    """short hair: over the skull from the crown, one way or another"""
    r = R_(seed); top = b[np.unique(BF[faces])]; K = np.array([.012, top[:, 1].max(), e[2] - .115]); P0 = roots(b, faces, .0092, r); ear = np.abs(P0[:, 0]) > .055; m = len(P0); px = {"part": .034, "left": -.034}.get(style, 0)
    def flow(p, n, gone):
        if style == "up": return U(np.array([0, e[1] + .100, e[2] - .175]) - p) * 1.0
        side = ease(.35, .8, np.abs(n[:, 0]))[:, None]; behind = ease(.1, .7, -n[:, 2])[:, None]; low = np.array([0, -1.0, -.42])
        if style == "back": d = np.array([0, .10, -1.0]) + np.stack([p[:, 0] * 2.0, 0 * p[:, 0], 0 * p[:, 0]], 1); d = d * (1 - side * .75) + low * side * .95
        elif style in ("part", "left"): s_ = np.sign(p[:, 0] - px); s_[s_ == 0] = 1; d = np.stack([s_ * 1.0, 0 * s_ - .25, 0 * s_ + .30], 1); d = d * (1 - side) + np.array([0, -1.0, -.12]) * side
        else: d = U(p - K) + np.array([0, -.10, .10]); d = d * (1 - side * .6) + low * side * .6
        return d * (1 - behind) + np.array([0, -1.0, -.05]) * behind
    L = L * (1.35 if style == "up" else 1); fringe = ease(e[2] - .05, e[2] - .01, P0[:, 2]) * (style in ("crop", "part", "left")); l = L * (1 - .42 * fringe) * np.where(ear, .62, 1.0) * np.where(P0[:, 1] < e[1] - .01, .7, 1.0) * r.uniform(.78, 1.18, m); P, N = comb(sk, P0, flow, l, 4, (.0015, .0085), r, lift={"back": .006, "crop": .001}.get(style, .004))
    return strips(P, N, .0158 * r.uniform(.8, 1.2, m), r.integers(0, 4, m), head_w(P), col, r)


def fall(b, J, sk, faces, e, col, end, seed, part=.0):
    """long hair: from a parting, over the skull, straight down past the ears, and over the shoulders, some of it in front and most of it behind"""
    r = R_(seed); P0 = roots(b, faces, .0138, r); m = len(P0); n = 16; front = P0[:, 2] > e[2] - .072; ahead = front | (P0[:, 2] > e[2] - .098) & (r.random(m) < .35); lay = r.random(m) ** 1.3; fan = r.uniform(-1, 1, m); wob = r.normal(0, .09, (m, 3))
    bust = b[np.unique(BF[region(b, TORSO)])]; bust = bust[bust[:, 1] < sk.neck + .11]; k2 = cKDTree(bust[:, :2]); L = (P0[:, 1] - end + .05) * np.where(front, r.uniform(.72, .98, m), r.uniform(.88, 1.06, m)); L = np.maximum(L, .12)
    p = P0.copy(); _, N, _ = sk.near(p); s_ = np.sign(p[:, 0] - part + r.normal(0, .003, m)); s_[s_ == 0] = 1; p = p + N * .002; Ps, Ns = [p], [N]; step = np.interp(np.arange(1, n), (1, 6, n - 1), (.50, .75, 1.30)); step /= step.sum(); gone = np.zeros(m); hang = s_ * (.054 + .015 * lay + .006 * fan); c = np.array([0, 0, e[2] - .085])
    for k in range(1, n):
        ds = (L * step[k - 1])[:, None]; gone += ds[:, 0]; up = ease(.15, .75, N[:, 1])[:, None]; face = ease(e[2] - .055, e[2] + .01, p[:, 2])[:, None] * ease(.088, .050, np.abs(p[:, 0]))[:, None]; top = np.maximum(up, face); neck = ease(e[1] - .025, e[1] - .11, p[:, 1])
        over = np.stack([s_ * 1.0, 0 * s_ - .12, np.where(front, -.34, -.22)], 1); fallen = np.stack([(hang - p[:, 0]) * 4.5 * neck * np.where(ahead, 1, np.abs(p[:, 0]) > .05), 0 * s_ - 1.0, np.where(ahead, (e[2] - .045 - p[:, 2]) * 4.0, (e[2] - .165 - p[:, 2]) * 3.0) * neck], 1)
        d = over * top + fallen * (1 - top) * 1.1 + wob; d = d - N * np.minimum(np.einsum("ij,ij->i", d, N), 0)[:, None] * (1 - neck)[:, None]; p = p + U(d) * ds; low = p[:, 1] < sk.neck + .085
        o = (.003 + .007 * lay) * ease(0, .08, gone) + .002; q, N2, _ = sk.out(p, o); p = np.where(low[:, None], p, q); N = np.where(low[:, None], U((p - c) * [1, 0, 1]), N2)
        for i in np.flatnonzero(low):
            z = bust[k2.query_ball_point(p[i, :2], .028), 2]
            if len(z): p[i, 2] = max(p[i, 2], z.max() + .020 + .008 * lay[i]) if ahead[i] else min(p[i, 2], z.min() - .020 - .008 * lay[i])
        Ps.append(p); Ns.append(N)
    P, Nn = np.stack(Ps, 1), np.stack(Ns, 1)
    for _ in range(3): P[:, 3:] = (P[:, 3:] * 2 + P[:, 2:-1] + np.concatenate([P[:, 4:], P[:, -1:] * 2 - P[:, -2:-1]], 1)) / 4
    w = np.zeros((m, n, NB)); q = ease(sk.neck + .05, sk.neck - .13, P[..., 1]) * .92; w[..., IX["Head"]] = 1 - q; w[..., IX["Spine1"]] = q; O = U((P - c) * [1, 0, 1]); Nn = U(Nn * .55 + O * .6); return strips(P, Nn, .0285 * r.uniform(.8, 1.2, m), r.integers(4, 7, m), w, col, r, .8)


def bun(c, R, axis, col, seed):
    """long hair, wound round itself on the head"""
    r = R_(seed); m, n = 64, 9; ax = U(np.array(axis, float)); a = U(np.cross(ax, (.2, .1, 1.0))); b = np.cross(ax, a); t = np.linspace(0, 1, n)[None]; th = r.uniform(.05, .55, (m, 1)) + t * r.uniform(1.1, 1.9, (m, 1)); ph = r.uniform(0, 6.28, (m, 1)) + t * r.uniform(1.9, 2.8, (m, 1)); k = R * (1 + r.uniform(-.03, .07, (m, 1)))
    N = (ax * np.cos(th)[..., None] + a * (np.sin(th) * np.cos(ph))[..., None] + b * (np.sin(th) * np.sin(ph))[..., None]); P = c + N * k[..., None]; return strips(P, N, R * .46 * r.uniform(.8, 1.2, m), r.integers(4, 7, m), head_w(P), col, r, .75)


def plait(pts, rad, col, turns):
    """three strands, over and under"""
    r = R_(9); n = 34; t = np.linspace(0, 1, n); u = np.linspace(0, 1, len(pts)); C = np.stack([np.interp(t, u, np.array(pts)[:, k]) for k in range(3)], 1); R = np.interp(t, u, rad)
    for _ in range(3): C[1:-1] = (C[:-2] + C[1:-1] * 2 + C[2:]) / 4
    T = U(np.gradient(C, axis=0)); X = U(np.cross(T, (0, 0, 1.0))); Z = np.cross(X, T); P, N, W = [], [], []
    for k in range(3):
        f = t * turns * 6.2832 + k * 2.0944; c = C + X * (R * .62 * np.sin(f))[:, None] + Z * (R * .40 * np.sin(2 * f))[:, None]; D = U(np.gradient(c, axis=0)); A = U(np.cross(D, Z)); B = np.cross(A, D)
        for q in np.arange(5) * 1.2566: o = A * np.cos(q) + B * np.sin(q); P.append(c + o * (R * .46)[:, None]); N.append(o); W.append(R[0] * .92)
    P, N = np.array(P), np.array(N); w = np.zeros((*P.shape[:2], NB)); q = ease(P[0, 0, 1] - .10, P[0, 0, 1] - .24, P[..., 1]) * .8; w[..., IX["Head"]] = 1 - q; w[..., IX["Spine1"]] = q; return strips(P, N, np.array(W), r.integers(4, 7, len(P)), w, col, r, .7)


def beard(b, J, sk, faces, e, col, L, seed):
    """down from the jaw, and round the mouth from under the nose"""
    r = R_(seed); P0 = roots(b, faces, lambda p: np.where((p[:, 1] > e[1] - .073) & (np.abs(p[:, 0]) < .034) & (p[:, 2] > e[2] - .012), .0050, .0068), r); m = len(P0); lip = (P0[:, 1] > e[1] - .073) & (np.abs(P0[:, 0]) < .034) & (P0[:, 2] > e[2] - .012); jaw = ease(e[1] - .055, e[1] - .10, P0[:, 1]); far = np.clip((e[2] - .012 - P0[:, 2]) / .05, 0, 1); s_ = np.sign(P0[:, 0] + r.normal(0, .002, m)); s_[s_ == 0] = 1
    l = np.where(lip, .021 + L * .22, (.013 + L * 1.55 * (.35 + .65 * jaw)) * (1 - .45 * far)) * r.uniform(.78, 1.2, m); n = 5; p = P0.copy(); _, N, _ = sk.near(p); Ps, Ns = [p + N * .0008], [N]; wob = r.normal(0, .13, (m, 3)); p = Ps[0]; N0 = N
    for k in range(1, n):
        t = k / (n - 1); d = np.stack([-P0[:, 0] * 3.0 * jaw * t, 0 * jaw - 1.0, .16 + .16 * jaw - .5 * far], 1) + N0 * .62 * (1 - t) ** 1.5
        d = np.where(lip[:, None], np.stack([s_ * (1.0 - .45 * t), -.42 - .55 * t + 0 * s_, 0 * s_ - .05 - .25 * t], 1) + N0 * .20, d) + wob; p = p + U(d) * (l / (n - 1))[:, None]; p, N, _ = sk.out(p, .002 + .006 * t); Ps.append(p); Ns.append(U(N * .6 + N0 * .5))
    P = np.stack(Ps, 1); q = strips(P, np.stack(Ns, 1), .0118 * r.uniform(.8, 1.2, m) * np.where(lip, .66, 1.0), r.integers(0, 4, m), head_w(P), col, r); q.beard = True; return q

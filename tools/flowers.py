"""Flowers: petals round a heart, on a stalk with leaves. Everything that blooms in the game comes from here."""
import numpy as np
from charkit import Piece, one
B0 = one("Hips"); GREEN = np.array((.22, .36, .13))
# rings of petals: how many, how far they lean up (degrees), how long, how wide, how wide at the tip, how far they curl over, and how light. Then the heart: how wide, how high, and what colour
KINDS = {
    "daisy": ([(12, 6, 1.0, .15, .55, .10, 1.0)], (.27, .13, (.98, .74, .14))),
    "poppy": ([(3, 24, 1.0, .74, .8, .10, 1.0), (3, 40, .86, .66, .8, .04, .86)], (.20, .20, (.07, .06, .05))),
    "rose": ([(5, 30, 1.0, .50, .8, .22, 1.0), (5, 52, .90, .44, .85, .12, .95), (4, 68, .80, .38, .85, .05, .86), (4, 80, .70, .24, .85, .02, .74)], (.14, .50, None)),
    "marigold": ([(11, 4, 1.0, .20, .85, .12, 1.0), (9, 30, .82, .20, .85, .08, .95), (7, 56, .62, .19, .85, .0, .88)], (.20, .40, None)),
    "buttercup": ([(5, 26, 1.0, .50, .75, -.08, 1.0)], (.24, .16, (.80, .70, .10))),
    "cornflower": ([(9, 26, 1.0, .13, 1.5, .06, 1.0), (6, 58, .58, .11, 1.3, .0, .80)], (.18, .18, (.20, .12, .34))),
    "bell": ([(6, 70, 1.0, .40, .30, .34, 1.0)], (.10, .55, (.95, .92, .75))),
    "sun": ([(17, 6, 1.0, .11, .0, .10, 1.0), (16, 18, .88, .11, .0, .04, .90)], (.46, .16, (.24, .13, .06))),
    "pink": ([(9, 8, 1.0, .30, .95, .10, .88), (7, 38, .82, .32, .95, .0, 1.0), (5, 66, .60, .32, .95, .0, 1.08)], (.18, .42, (.98, .82, .88))),
    "cabbage": ([(7, 14, 1.0, .46, .85, .16, .80), (6, 40, .84, .44, .90, .0, .95), (5, 64, .72, .40, .90, -.10, 1.10)], (.52, .66, (.66, .80, .44))),
    "star": ([(6, 16, 1.0, .24, .0, .14, 1.0)], (.14, .12, (.98, .8, .3))),
}
def U(v): return v / max(np.linalg.norm(v), 1e-9)
class Bunch:
    """stalks, leaves and petals, gathered into one piece. Every petal is one face, drawn from both sides. far: the same plants in the same places, as they need to be from a dozen paces off.
    free: how far the wind may move the next thing that is added, in metres. Nothing moves until something grows"""
    def __init__(s, seed=0, far=False): s.far = far; s.free = s.beat = 0.0; s.F = []; s.V, s.T, s.C, s.N, s.n, s.r = [], [], [], [], 0, np.random.default_rng(seed)
    def add(s, v, t, c, n, f=None): s.F.append(np.column_stack([np.full(len(v), s.beat), np.full(len(v), s.free) if f is None else f])); s.V.append(v); s.T.append(np.asarray(t) + s.n); s.C.append(c); s.N.append(n); s.n += len(v)
    def petal(s, c, d, up, lean, L, w, tip, curl, col, rows=(0, .40, .70, .90, 1.0), base=.35, fold=0.0, skip=False):
        if skip: return
        """from c towards d. A tip of nothing is a point"""
        if s.far: rows, base, tip = (0, .58, 1.0), 0, 0
        e = np.radians(lean); side = np.cross(up, d); t = np.array(rows); k = np.interp(t, (0, .40, .55, .70, .90, 1.0), (base, .88, 1.0, .98, .38 + .56 * tip, tip * .50)) * w
        mid = c + np.outer(t * np.cos(e) * L, d) + np.outer((t * np.sin(e) - curl * t * t) * L, up); sh = np.interp(t, (0, .5, 1), (.55, .95, 1.10)); n = len(t); V, C, ix = [], [], []
        for i in range(n):
            if k[i] < 1e-6: ix.append((len(V), len(V))); V.append(mid[i]); C.append(col * sh[i]); continue
            ix.append((len(V), len(V) + 1)); V += [mid[i] - side * k[i] + up * fold * k[i], mid[i] + side * k[i] + up * fold * k[i]]; C += [col * sh[i]] * 2
        T = []
        for (a, b), (e_, f) in zip(ix, ix[1:]): T += [[a, b, f]] + ([[a, f, e_]] if e_ != f else [])
        s.add(np.array(V), np.array(T)[:, ::-1], np.array(C), np.tile(U(up * (.45 if up[1] > -.2 else -.2) + d * (.3 if up[1] > -.2 else .8) + [0, .7, 0]), (len(V), 1)))  # a petal lets the light through: the back of one is not dark
    def head(s, c, up, R, kind, col):
        c = np.array(c, float); up = U(np.array(up, float)); col = np.array(col, float); rings, (hr, hh, hc) = KINDS[kind]; a1 = U(np.cross(up, (.31, .2, .93))); a2 = np.cross(up, a1); o = s.r.uniform(0, 6.28)
        for j, (n, lean, L, w, tip, curl, sh) in enumerate(rings):
            for i in range(n):
                a = o + (i + .5 * (j % 2)) * 6.2832 / n + s.r.normal() * .05; s.petal(c, a1 * np.cos(a) + a2 * np.sin(a), up, lean + s.r.normal() * 4, L * R * s.r.uniform(.92, 1.07), w * R, tip, curl, col * sh * s.r.uniform(.94, 1.05), skip=s.far and (kind != "sun" or j > 0))
        q = col * .62 if hc is None else np.array(hc); m = 5 if s.far else 9; g = np.arange(m) * 6.2832 / m; ring = lambda k, h: c + (np.outer(np.cos(g), a1) + np.outer(np.sin(g), a2)) * hr * R * k + up * hh * R * h; out = np.outer(np.cos(g), a1) + np.outer(np.sin(g), a2); i = np.arange(m); j = (i + 1) % m
        if s.far and kind != "sun":  # one round thing, light at the rim
            n, lean, L, w, tip, curl, sh = rings[0]; e = np.radians(np.clip(lean, 0, 60)); g = np.arange(6) * 1.0472 + o; out = np.outer(np.cos(g), a1) + np.outer(np.sin(g), a2); T = np.array([[6, a, (a + 1) % 6] for a in range(6)]); k = .92 if n * w > 1.5 else .80
            s.add(np.vstack([c + (out * np.cos(e) + up * (np.sin(e) - curl)) * L * R * k, c]), T, np.vstack([np.tile(col * .98, (6, 1)), col * .5 + q * .35]), np.tile(U(up * (.45 if up[1] > -.2 else -.2) + [0, .8, 0]), (7, 1))); return
        if s.far: s.add(np.vstack([ring(1, .15), c + up * hh * R]), [[a, b, m] for a, b in zip(i, j)], np.vstack([np.tile(q * .8, (m, 1)), q * 1.1]), np.vstack([out * .5 + up, up])); return
        s.add(np.vstack([ring(1, .1), ring(.68, .78), c + up * hh * R]), [[a, b, b + m] for a, b in zip(i, j)] + [[a, b + m, a + m] for a, b in zip(i, j)] + [[a + m, b + m, 2 * m] for a, b in zip(i, j)], np.vstack([np.tile(q * .62, (m, 1)), np.tile(q, (m, 1)), q * 1.12]), np.vstack([out + up * .3, out * .4 + up, up]))
    def stalk(s, pts, r0, r1, col=GREEN, sides=4):
        n = len(pts)
        P = np.array(pts, float); at = np.arange(n) / (n - 1); keep = ([0, -1] if n < 4 else [0, n // 2, -1]) if s.far else slice(None); P, at = P[keep], at[keep]; sides = 2 if s.far else sides; D = np.gradient(P, axis=0); r = np.linspace(r0, r1, len(P)); g = np.arange(sides) * 6.2832 / sides; V, N, T = [], [], []
        for i, p in enumerate(P): d = U(D[i]); a = U(np.cross(d, (.2, .1, 1.0))); b = np.cross(d, a); k = np.outer(np.cos(g), a) + np.outer(np.sin(g), b); V.append(p + k * r[i]); N.append(k)
        for i in range(len(P) - 1):
            for q in range(sides): a, b = i * sides + q, i * sides + (q + 1) % sides; T += [[a, b, b + sides], [a, b + sides, a + sides]]
        V = np.concatenate(V); N = np.concatenate(N); T = np.array(T); h = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]); T = T if (h * N[T].mean(1)).sum() > 0 else T[:, ::-1]
        s.add(V, T, np.repeat(np.array(col) * np.linspace(.62, 1.05, len(P))[:, None], sides, 0), N, np.repeat(at * at * s.free, sides))
    def bud(s, c, d, L, w, col):
        """a floret not open yet: three sides and a point"""
        d = U(np.array(d, float)); a = U(np.cross(d, (.3, .9, .2))); b = np.cross(d, a); g = np.arange(3) * 2.0944; k = np.outer(np.cos(g), a) + np.outer(np.sin(g), b); V = np.vstack([c + k * w + d * L * .25, c + d * L]); T = np.array([[0, 1, 3], [1, 2, 3], [2, 0, 3]])
        s.add(V, T, np.vstack([np.tile(col * .72, (3, 1)), col * 1.12]), np.vstack([k * .6 + d * .3 + [0, .6, 0], d + [0, .5, 0]]))
    def leaf(s, c, a, L, w, lean=35, curl=.45, col=GREEN, skip=False): s.petal(np.array(c, float), np.array([np.sin(a), 0, np.cos(a)]), np.array([0, 1.0, 0]), lean, L, w, 0, curl, np.array(col, float), (0, .3, .62, .86, 1.0), .15, .25, skip)
    def plant(s, at, h, R, kind, col, bend=.10, thick=.006, leaves=2, green=GREEN):
        """one of them, growing: a stalk with a lean on it, leaves, and the flower looking more or less up"""
        r = s.r; at = np.array(at, float); l = np.array([r.normal(), 0, r.normal()]) * bend * h; t = np.array((0, .6, 1.0) if s.far else (0, .35, .7, 1.0)); P = at + np.outer(t * t, l) + np.outer(t * h, (0, 1, 0)); d = U(P[-1] - P[-2]); s.free = h; s.beat = r.random()
        up = U(d + np.array([r.normal(), 0, r.normal()]) * .28); s.stalk(P, thick, thick * .7, green, 5)
        if kind == "bell": s.head(P[-1], U(l * 2 + [r.normal() * .3 * h, -.55 * h, r.normal() * .3 * h]), R, kind, col)
        else: s.head(P[-1], up, R, kind, col)
        for i in range(leaves): k = r.uniform(.0, .5); s.free = h * k * k; s.leaf(at + l * k * k + [0, h * k, 0], r.uniform(0, 6.28), h * r.uniform(.22, .36), h * r.uniform(.035, .055), r.uniform(25, 60), .4, green * r.uniform(.85, 1.2), skip=s.far and i > 0)
        s.free = 0.0
    def piece(s, mat="petal"):
        p = Piece(np.concatenate(s.V), np.concatenate(s.T), B0, mat, np.clip(np.concatenate(s.C), 0, 1)); n = np.concatenate(s.N); p.n = n / np.linalg.norm(n, axis=1, keepdims=True); p.uv = np.concatenate(s.F); p.flat = False; return p

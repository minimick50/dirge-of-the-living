"""Farm animals, the cat and the rat. Each stands on bones of its own: the names and the clips are the hound's, the lengths are not.
    python herd.py OUTDIR [names]"""
import sys
import numpy as np
from scipy.spatial import cKDTree
from scipy.spatial.transform import Rotation as R
import sdf, hound as H, charkit as K
from sdf import *
from hound import BN, IX, hw, eyes_of
THICK = {"Root": .13, "Belly": .15, "Chest": .14, "Neck": .08, "Head": .07, "Tail1": .012, "Tail2": .008, "1": .045, "2": .024, "3": .018}


def stand(lie, root, belly, chest, neck, head, nose, tail, f, b):
    """lie: how high the spine is when it lies on its side. f and b: a leg as four points, outside of the shoulder or the hip, down to the toe. Everything that hound.py works out from its bones, it now works out from these"""
    J = {"Root": root, "Belly": belly, "Chest": chest, "Neck": neck, "Head": head, "Jaw": tuple(np.add(head, (0, -.05, .04))), "Tail1": tail[0], "Tail2": tail[1]}; S = {"Root": (np.add(root, (0, 0, -.08)), np.add(root, (0, 0, .16))), "Belly": (belly, np.add(chest, (0, 0, -.06))), "Chest": (chest, neck), "Neck": (neck, head), "Head": (head, nose), "Tail1": (tail[0], tail[1]), "Tail2": (tail[1], tail[2])}
    for s, m in (("L", 1), ("R", -1)):
        for p, q in (("F", f), ("B", b)):
            Q = [np.array(x, float) * (m, 1, 1) for x in q]
            for k in range(3): J[p + s + str(k + 1)] = tuple(Q[k]); S[p + s + str(k + 1)] = (tuple(Q[k]), tuple(Q[k + 1]))
    H.HEADS[:] = [J[n] for n in BN]; H.SEG.clear(); H.SEG.update(S); H.LIE[0] = lie


def weights(v, t):
    """nearest bone, less how thick the flesh is on it; legs keep to their own side and do not pull at the belly. Then evened out along the skin"""
    W = np.zeros((len(v), len(BN)))
    for n, (p, q) in H.SEG.items():
        leg = n[-1] in "123" and n[0] in "FB" and n != "Belly" and len(n) == 3; d = cap(p, q, 0.0)(v) - THICK[n[-1] if leg else n]
        if leg: side = 1 if n[1] == "L" else -1; d = d + np.clip(-v[:, 0] * side + .02, 0, 1) * 4 + (np.clip(v[:, 1] - p[1] - .02, 0, 1) * 1.6 if n[-1] == "1" else 0)
        W[:, IX[n]] = np.maximum(d, .012) ** -4.0
    W /= W.sum(1, keepdims=True); e = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]); e = np.concatenate([e, e[:, ::-1]]); c = np.bincount(e[:, 0], minlength=len(v))[:, None]
    for _ in range(5): N = np.zeros_like(W); np.add.at(N, e[:, 0], W[e[:, 1]]); W = W * .5 + N / np.maximum(c, 1) * .5
    return W / W.sum(1, keepdims=True)


def turn(f, at, deg):
    M = R.from_euler("xyz", deg, degrees=True).as_matrix(); return lambda p: f((p - np.array(at)) @ M)
def legs(f, r, k=.05):
    """r: thickness at the four points of the foreleg, then the hind leg"""
    for s in "LR":
        for q, p in enumerate("FB"):
            for n in range(3): a, b = H.SEG[p + s + str(n + 1)]; f = uni(f, cap(a, b, r[q * 4 + n], r[q * 4 + n + 1]), k=k if n == 0 else .02)
    return f
def hooves(w, h, l, col=(.13, .1, .085)):
    """cloven, and the two small ones behind"""
    o = []
    for p in ("FL", "FR", "BL", "BR"):
        a, e = np.array(H.SEG[p + "3"][0]), np.array(H.SEG[p + "3"][1]); g = uni(*[sub(turn(ell((0, h * .42, l * .22), (w * .52, h, l)), (e[0] + s * w * .5, 0, e[2]), (0, s * 7, 0)), box((e[0], -h, e[2]), (.3, h, .3)), k=.004) for s in (1, -1)], k=.002); up = a + (e - a) * .25
        g = uni(g, *[ell((e[0] + s * w * .55, up[1], up[2] - l * .75), (w * .22, h * .32, l * .24)) for s in (1, -1)], k=.002); v, t = mesh(g, (e[0] - w * 2, -.004, e[2] - l * 2.2), (e[0] + w * 2, up[1] + h, e[2] + l * 2), w * .2, 420); o.append(K.Piece(v, t, hw(p + "3"), "bone", col))
    return o
def flesh(f, lo, hi, step, n, mat, col, keep=None):
    v, t = mesh(f, lo, hi, step, n); return K.Piece(v, t, weights(v, t) if keep is None else hw(keep), mat, col(v) if callable(col) else col)
def mix(a, b, k): k = np.clip(k, 0, 1)[:, None]; return np.asarray(a) * (1 - k) + np.asarray(b) * k
def bar(P, r, mat, col, bone, step=.006, n=300): P = np.array(P, float); r = list(r); m = max(r) + .012; v, t = mesh(path(P, r), P.min(0) - m, P.max(0) + m, step, n); return K.Piece(v, t, hw(bone), mat, col)
def ears(root, tip, up, w, mat, col, inner, cup=.35, blunt=.5, n=9, m=7):
    """a pair of them, each a leaf from root to tip. up: which way its back looks. w: half as wide as it gets. cup: how hollow. blunt: 0 a point, 1 round"""
    o = []; root, tip = np.array(root, float), np.array(tip, float); d = tip - root; L = np.linalg.norm(d); d /= L; b = np.array(up, float); b -= d * (b @ d); b /= np.linalg.norm(b); a = np.cross(d, b); t = np.linspace(0, 1, n); s = np.linspace(-1, 1, m)
    wide = w * (np.sin(np.pi * np.clip(t * .80 + .20, 0, 1)) ** (.75 - .4 * blunt)) * (1 - (1 - blunt) * .45 * t); wide[-1] = w * (.05 + .25 * blunt); P = np.array([[root + d * L * q + a * x * z - b * cup * w * (1 - x * x) * -1 * (1 - .5 * q) - b * cup * w * .9 for x in s] for q, z in zip(t, wide)]); T = K.quads(K.grid(n, m, False))
    for k in (1, -1):
        v = P.reshape(-1, 3) * (k, 1, 1); f = T if k == 1 else T[:, ::-1]; nr = K.normals(v, f); back = nr @ (b * (k, 1, 1)) > 0
        if back.mean() < .5: f = f[:, ::-1]; nr = -nr
        c = np.tile(np.array(col, float), (n * m, 1)); rim = np.r_[np.arange(m), np.arange(m) + (n - 1) * m, np.arange(n) * m, np.arange(n) * m + m - 1]; thick = np.full(n * m, .0065); thick[rim] = .003; v2 = np.concatenate([v, v - nr * thick[:, None]]); e = K.boundary(f); q = n * m
        side = np.array([(x, y, x + q) for x, y in e] + [(y, y + q, x + q) for x, y in e])[:, ::-1]; o.append(K.Piece(v2, np.concatenate([f, f[:, ::-1] + q, side]), hw("Head"), mat, np.concatenate([c, np.tile(np.array(inner, float), (q, 1))])))
    return o
def gaze(at, r, out, col, lid, slit=(1.12, .66), wide=.27):
    """eyes: a dark ball that is nearly all iris, in a lid. out: which way the right-hand one looks"""
    o = []; out = np.array(out, float); out /= np.linalg.norm(out)
    for m in (1, -1):
        q = np.array(at, float) * (m, 1, 1); d = out * (m, 1, 1); side = np.cross((0, 1, 0), d); side /= np.linalg.norm(side); up = np.cross(d, side); M = np.stack([side, up, d], 1); v, t = mesh(sph(q, r), q - r * 1.6, q + r * 1.6, r * .36, 150); p = K.Piece(v, t, hw("Head"), "eye", col); p.uv = np.stack([(v - q) @ side, (v - q) @ up], 1) / r * wide + .5; o.append(p)
        l = lambda x: sub(sph((0, 0, 0), r * 1.24), ell((0, 0, r * 1.15), (r * slit[0], r * slit[1], r * 1.1)), k=r * .16)(x); v, t = mesh(l, (-r * 1.6,) * 3, (r * 1.6,) * 3, r * .19, 420); k = v[:, 2] > -r * .4; f = t[k[t].all(1)]; i = np.unique(f); g = np.zeros(len(v), int); g[i] = np.arange(len(i)); o.append(K.Piece(v[i] @ M.T + q, g[f], hw("Head"), "skin", lid))
    return o


def tufts_(f, n, size, seed):
    """f, with n tufts growing on it, each about as far from the next"""
    from scipy.spatial import cKDTree
    r = np.random.default_rng(seed); q = r.uniform((-.3, .4, -.6), (.3, 1.05, .5), (400000, 3)); d = np.concatenate([f(x) for x in np.array_split(q, 40)]); q = q[np.abs(d) < .008]; q = q[r.permutation(len(q))]; gap = .092; L = []
    while len(L) < n and gap > .02:
        for p in q[:6000]:
            if len(L) < n and all(((p - o) ** 2).sum() > gap * gap for o in L): L.append(p)
        gap *= .9
    C = np.array(L); S = r.uniform(*size, len(C)); T = cKDTree(C)
    def g(p):
        a = p.reshape(-1, 3); e, i = T.query(a, 5); h = np.clip(e - S[i], -.2, .2); k = .006; m = -k * np.log(np.exp(-h / k).sum(1) + 1e-30); return sdf.smin(f(p), m.reshape(p.shape[:-1]), .006)
    return g


def pig():
    """Lord Mayor"""
    stand(.19, (0, .53, -.36), (0, .52, -.12), (0, .53, .14), (0, .57, .33), (0, .61, .48), (0, .55, .74), ((0, .66, -.6), (0, .69, -.65), (0, .66, -.7)), [(.115, .42, .2), (.12, .25, .185), (.12, .1, .2), (.12, .03, .215)], [(.115, .46, -.38), (.125, .29, -.33), (.125, .175, -.43), (.125, .03, -.4)])
    f = uni(ell((0, .54, .14), (.195, .235, .26)), ell((0, .505, -.12), (.215, .235, .33)), ell((0, .55, -.4), (.2, .22, .2)), cap((0, .56, .3), (0, .585, .47), .185, .145), k=.09); f = uni(f, ell((0, .62, .53), (.125, .125, .13)), mirror(ell((.07, .53, .5), (.065, .07, .09))), k=.05); f = uni(f, cap((0, .595, .6), (0, .558, .735), .084, .06), k=.04)
    f = uni(f, ell((0, .557, .768), (.064, .056, .017)), k=.006); f = sub(f, mirror(ell((.023, .562, .79), (.0115, .017, .018))), k=.004); f = sub(f, mirror(path([(0, .508, .775), (.04, .506, .74), (.07, .512, .66), (.095, .535, .6)], [.0055, .006, .006, .003])), k=.006); f = legs(f, (.105, .068, .043, .038, .135, .078, .044, .038), .07)
    f = sdf.noise(f, .003, 40)
    S = [((.17, .66, -.2), .125), ((-.18, .6, .14), .11), ((.02, .78, -.42), .1), ((-.12, .72, -.14), .07), ((.12, .62, .56), .05)]
    def col(v):
        sp = np.min([np.linalg.norm((v - q) * [1, 1.2, .85], axis=1) - s_ + .012 * np.sin(v[:, 2] * 60) * np.sin(v[:, 1] * 53) for q, s_ in S], 0); c = mix((.80, .585, .49), (.17, .115, .1), -sp / .012); c = mix(c, (.80, .45, .41), (v[:, 2] - .70) / .06)
        return mix(c, (.25, .185, .13), (.24 + .045 * np.sin(v[:, 2] * 19 + v[:, 0] * 23) - v[:, 1]) / .13)
    o = [flesh(f, (-.32, -.01, -.75), (.32, .95, .86), .0125, 7800, "fur2", col)] + hooves(.032, .042, .036) + gaze((.0935, .642, .612), .0145, (.8, .1, .55), (.2, .13, .08), (.72, .5, .43)) + ears((.062, .725, .50), (.172, .618, .625), (.75, .75, .25), .07, "fur2", (.78, .55, .47), (.74, .42, .38), .3, .35); a = np.linspace(0, 8.4, 16)
    return o + [bar([(np.sin(x) * .026 * min(1, x), .655 + .02 * np.cos(x) * min(1, x), -.585 - .0085 * x) for x in a], np.linspace(.013, .005, 16), "skin", (.78, .56, .48), "Tail1")]


def cow():
    """Duchess, who has seen worse"""
    stand(.18, (0, .64, -.36), (0, .62, -.12), (0, .64, .16), (0, .73, .33), (0, .86, .5), (0, .74, .76), ((0, .8, -.58), (0, .56, -.645), (0, .28, -.64)), [(.115, .5, .235), (.115, .3, .22), (.112, .105, .235), (.112, .035, .25)], [(.12, .58, -.4), (.135, .4, -.34), (.125, .27, -.48), (.12, .035, -.445)])
    f = uni(ell((0, .62, .18), (.165, .235, .24)), ell((0, .585, -.1), (.205, .23, .33)), ell((0, .675, -.42), (.165, .165, .165)), cap((0, .82, .2), (0, .815, -.44), .05, .06), k=.09); f = uni(f, mirror(ell((.115, .795, -.36), (.05, .034, .06))), mirror(ell((.12, .68, .2), (.055, .14, .09))), k=.05); f = uni(f, cap((0, .72, .28), (0, .85, .47), .125, .085), k=.07); f = uni(f, path([(0, .47, .28), (0, .53, .4), (0, .66, .47), (0, .77, .55)], [.035, .032, .024, .02]), k=.05)
    f = uni(f, ell((0, .895, .53), (.07, .066, .075)), cap((0, .87, .565), (0, .762, .735), .07, .054), mirror(ell((.044, .825, .6), (.034, .056, .075))), k=.035); f = uni(f, ell((0, .748, .765), (.063, .05, .047)), k=.02); f = sub(f, mirror(path([(.03, .772, .806), (.044, .762, .8)], [.0105, .008])), k=.006); f = sub(f, mirror(path([(0, .718, .81), (.04, .722, .775), (.062, .75, .7)], [.005, .0055, .002])), k=.005); f = uni(f, mirror(ell((.056, .892, .585), (.02, .015, .03))), k=.014)
    f = legs(f, (.075, .046, .03, .03, .115, .062, .033, .031), .05); f = uni(f, *[ell(q, (.034, .036, .034)) for q in [(s * .115, .3, .225) for s in (1, -1)]], k=.02); f = uni(f, ell((0, .4, -.3), (.1, .085, .12)), k=.035); f = uni(f, *[cap((s * .04, .33, z), (s * .046, .285, z), .015, .011) for s in (1, -1) for z in (-.25, -.34)], k=.01); f = sdf.noise(f, .003, 36)
    def col(v):
        n = np.sin(v[:, 0] * 9 + 1.3) + np.sin(v[:, 1] * 8 + v[:, 2] * 7) + np.sin(v[:, 2] * 11 + 2); c = mix((.3, .155, .08), (.84, .8, .72), (n - .35) / .1); c = mix(c, (.84, .8, .72), (.026 - np.abs(v[:, 0])) / .01 * (v[:, 2] > .55)); c = mix(c, (.70, .49, .43), np.maximum((v[:, 2] - .755) / .02, (.40 - v[:, 1]) / .04 * (np.abs(v[:, 0]) < .09) * (np.abs(v[:, 2] + .3) < .13)))
        return mix(c, (.27, .21, .15), (.17 + .03 * np.sin(v[:, 2] * 21 + v[:, 0] * 17) - v[:, 1]) / .12)
    o = [flesh(f, (-.3, -.01, -.7), (.3, 1.05, .88), .0125, 8200, "fur2", col)] + hooves(.03, .05, .04) + gaze((.0625, .870, .598), .0145, (.88, .05, .42), (.11, .07, .05), (.2, .12, .08)) + ears((.058, .9, .5), (.205, .872, .515), (0, .5, -1), .04, "fur2", (.32, .165, .085), (.66, .47, .4), .5, .45)
    for s in (1, -1): o.append(bar([(s * .045, .945, .505), (s * .1, .965, .505), (s * .15, 1.0, .535), (s * .165, 1.05, .56)], (.021, .018, .012, .003), "bone", (.74, .68, .55), "Head"))
    P = np.array([(0, .8, -.565), (0, .74, -.62), (0, .56, -.645), (0, .38, -.64), (0, .32, -.638), (0, .22, -.63)]); g = path(P, [.02, .015, .011, .01, .026, .006]); p = flesh(g, P.min(0) - .04, P.max(0) + .04, .0085, 500, "fur2", lambda v: mix((.3, .155, .08), (.8, .75, .66), (.42 - v[:, 1]) / .06)); k = np.clip((.6 - p.v[:, 1]) / .1, 0, 1); p.w = np.zeros((len(p.v), len(BN))); p.w[:, IX["Tail1"]] = 1 - k; p.w[:, IX["Tail2"]] = k; return o + [p]


def sheep():
    """one of eleven, all of whom are called Margaret"""
    stand(.18, (0, .64, -.36), (0, .64, -.12), (0, .64, .14), (0, .72, .32), (0, .83, .5), (0, .75, .74), ((0, .72, -.52), (0, .6, -.58), (0, .48, -.59)), [(.09, .48, .22), (.09, .285, .205), (.088, .095, .22), (.088, .03, .235)], [(.095, .5, -.36), (.105, .34, -.31), (.098, .215, -.43), (.095, .03, -.4)])
    w = tufts_(uni(ell((0, .63, .15), (.18, .19, .21)), ell((0, .635, -.12), (.205, .215, .25)), ell((0, .63, -.37), (.175, .19, .15)), ell((0, .75, .32), (.1, .115, .1)), ell((0, .87, .47), (.056, .04, .06)), k=.09), 230, (.05, .064), 3)
    v, t = mesh(w, (-.36, .28, -.74), (.36, 1.08, .62), .0155, 6200); W = weights(v, t); L = [IX[b] for b in BN if b[-1] in "23"]; W[:, L] = 0; W /= W.sum(1, keepdims=True); under = np.clip((.5 - v[:, 1]) / .08, 0, 1); o = [K.Piece(v, t, W, "wool", mix((.8, .76, .67), (.52, .45, .35), under))]
    f = uni(cap((0, .765, .4), (0, .83, .5), .04, .062), ell((0, .85, .53), (.062, .064, .07)), cap((0, .845, .56), (0, .765, .7), .06, .04), mirror(ell((.036, .8, .58), (.028, .045, .06))), k=.03); f = uni(f, ell((0, .757, .715), (.04, .036, .036)), k=.016); f = sub(f, mirror(path([(.014, .772, .752), (.024, .776, .742)], [.006, .005])), k=.004); f = sub(f, mirror(path([(0, .738, .752), (.03, .738, .72), (.044, .755, .67)], [.004, .0045, .002])), k=.004)
    f = uni(f, mirror(ell((.05, .858, .578), (.016, .012, .024))), k=.012); f = legs(f, (.06, .037, .026, .026, .08, .044, .027, .026), .03); f = uni(f, *[ell((s * .09, .285, .212), (.029, .032, .03)) for s in (1, -1)], k=.015); f = uni(f, cap((0, .68, -.5), (0, .52, -.575), .034, .022), k=.02)
    o.append(flesh(sdf.noise(f, .002, 60), (-.24, -.01, -.7), (.24, 1.0, .82), .012, 4600, "fur2", lambda v: mix((.085, .07, .064), (.2, .16, .12), (.13 - v[:, 1]) / .1))); return o + hooves(.025, .04, .032) + gaze((.0535, .842, .590), .013, (.88, .1, .42), (.62, .44, .14), (.06, .05, .045), (1.12, .62), .33) + ears((.046, .872, .49), (.178, .835, .5), (0, .6, -1), .034, "fur2", (.085, .07, .064), (.3, .2, .18), .5, .5)


def cat():
    """she is nobody's, and has a name in every house"""
    stand(.09, (0, .5, -.34), (0, .5, -.12), (0, .5, .13), (0, .55, .3), (0, .65, .43), (0, .67, .58), ((0, .56, -.5), (0, .68, -.68), (0, .92, -.72)), [(.062, .45, .235), (.066, .27, .19), (.066, .085, .225), (.066, .035, .25)], [(.066, .47, -.35), (.08, .3, -.24), (.074, .15, -.43), (.072, .035, -.385)])
    f = uni(ell((0, .5, .18), (.09, .12, .17)), ell((0, .485, -.08), (.094, .112, .25)), ell((0, .5, -.35), (.098, .122, .14)), cap((0, .54, .28), (0, .64, .42), .082, .07), k=.06); f = uni(f, ell((0, .69, .48), (.099, .084, .088)), mirror(ell((.046, .658, .52), (.042, .042, .044))), k=.03); f = uni(f, mirror(ell((.018, .652, .565), (.026, .021, .024))), ell((0, .672, .565), (.02, .018, .022)), ell((0, .632, .55), (.022, .015, .024)), k=.012); f = sub(f, mirror(path([(0, .645, .592), (.018, .638, .588), (.036, .646, .572)], [.003, .003, .0015])), k=.003)
    e_ = lambda p: sub(cap((.052, .745, .475), (.078, .845, .468), .043, .003), ell((.066, .772, .51), (.026, .05, .022)), k=.006)(p); f = uni(f, mirror(e_), k=.012); f = legs(f, (.056, .036, .026, .024, .074, .046, .024, .024), .06)
    for p in ("FL", "FR", "BL", "BR"): e = np.array(H.SEG[p + "3"][1]); f = uni(f, ell((e[0], .024, e[2] + .012), (.031, .023, .042)), *[ell((e[0] + k * .015, .018, e[2] + .045), (.0095, .015, .018)) for k in (-1.4, -.45, .45, 1.4)], k=.01)
    f = uni(f, path([(0, .555, -.46), (0, .6, -.6), (.01, .72, -.7), (.03, .86, -.72), (.06, .95, -.68)], [.032, .028, .026, .023, .014]), k=.025)
    def col(v): st = np.sin(v[:, 2] * 44 + np.sin(v[:, 1] * 14 + np.abs(v[:, 0]) * 20) * 1.2); c = mix((.52, .31, .15), (.27, .15, .075), (st - .25) / .3); w = np.maximum(np.maximum((.2 - v[:, 1]) / .03, (v[:, 2] - .535) / .015 * (v[:, 1] < .68)), (.42 - v[:, 1]) / .03 * (np.abs(v[:, 0]) < .05)); w = np.maximum(w, (v[:, 2] - .3) / .04 * (v[:, 1] < .56)); c = mix(c, (.84, .8, .74), w); return mix(c, (.78, .46, .42), np.clip((.013 - np.linalg.norm((v - [0, .678, .588]) * [1, 1.2, 1], axis=1)) / .004, 0, 1))
    o = [flesh(sdf.noise(f, .002, 50), (-.2, -.01, -.8), (.2, 1.05, .66), .0095, 6400, "fur2", col)]
    o += gaze((.0415, .694, .5445), .0185, (.36, .03, 1), (.42, .6, .15), (.12, .07, .045), (1.08, .8), .36)
    return o


def rat():
    """there is never one"""
    stand(.14, (0, .31, -.32), (0, .3, -.12), (0, .28, .1), (0, .29, .28), (0, .32, .42), (0, .27, .7), ((0, .24, -.5), (.02, .1, -.76), (.05, .035, -1.16)), [(.08, .2, .19), (.092, .115, .145), (.09, .045, .19), (.09, .02, .225)], [(.1, .24, -.3), (.135, .14, -.17), (.12, .05, -.33), (.12, .02, -.22)])
    f = uni(ell((0, .275, .12), (.115, .135, .2)), ell((0, .295, -.17), (.155, .19, .27)), cap((0, .29, .26), (0, .32, .42), .11, .086), k=.07); f = uni(f, cap((0, .32, .45), (0, .272, .67), .078, .026), mirror(ell((.036, .285, .55), (.03, .034, .06))), k=.03); f = uni(f, ell((0, .272, .695), (.014, .012, .012)), k=.006); f = legs(f, (.055, .036, .022, .018, .1, .056, .026, .02), .045); f = sdf.noise(f, .005, 46)
    o = [flesh(f, (-.26, -.01, -.52), (.26, .6, .74), .0125, 5000, "fur2", lambda v: mix(mix((.17, .135, .115), (.34, .28, .24), (.2 - v[:, 1]) / .1), (.62, .44, .4), np.maximum((v[:, 1] - .39) / .02 * (v[:, 2] > .3), (v[:, 2] - .665) / .02)))] + eyes_of(f, (.0505, .348, .53), .0125, (1, .3, .15), "holy")
    for p in ("FL", "FR", "BL", "BR"):
        a, e = np.array(H.SEG[p + "3"][0]), np.array(H.SEG[p + "3"][1]); g = cap(a, e, .017, .016)
        for k in (-1.5, -.5, .5, 1.5): q = np.array([e[0] + k * .011, .013, e[2] + .012]); g = uni(g, cap(q, q + [k * .008, -.003, .042 - abs(k) * .005], .008, .003), k=.004)
        o.append(flesh(g, np.minimum(a, e) - .05, np.maximum(a, e) + .08, .006, 260, "skin", (.66, .45, .4), p + "3"))
    o += ears((.055, .372, .415), (.098, .475, .395), (-.3, .1, -1), .046, "skin", (.5, .35, .31), (.68, .45, .41), .35, 1.0)
    P = [(0, .24, -.4), (0, .16, -.56), (.02, .085, -.72), (.06, .04, -.9), (.03, .028, -1.08), (-.03, .02, -1.24)]; v, t = mesh(path(P, [.04, .028, .022, .016, .011, .004]), (-.1, -.01, -1.28), (.13, .3, -.34), .0095, 700); W = np.zeros((len(v), len(BN))); k = np.clip((-.66 - v[:, 2]) / .12, 0, 1); W[:, IX["Tail1"]] = 1 - k; W[:, IX["Tail2"]] = k; o.append(K.Piece(v, t, W, "flesh", (.58, .4, .36))); return o


ALL = {"pig": pig, "cow": cow, "sheep": sheep, "cat": cat, "rat": rat}
def build(n):
    """the parts alone; the hound's bones are put back afterwards"""
    h, s, l = H.HEADS.copy(), dict(H.SEG), H.LIE[0]; o = ALL[n](); H.HEADS[:] = h; H.SEG.clear(); H.SEG.update(s); H.LIE[0] = l; return o


if __name__ == "__main__":
    for n in (sys.argv[2].split(",") if len(sys.argv) > 2 else ALL): print(n, H.export(n, ALL[n](), sys.argv[1]))

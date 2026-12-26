"""The bone steed: the hound's machinery with a horse's proportions, and its own gaits."""
import sys
import numpy as np
from scipy.spatial.transform import Rotation as R
import hound as H, charkit as K
from hound import BN, IX
from sdf import *

Hd = {"Root": (0, 1.3, -.55), "Belly": (0, 1.3, -.2), "Chest": (0, 1.32, .25), "Neck": (0, 1.46, .55), "Head": (0, 2.02, .95), "Jaw": (0, 1.96, .97), "Tail1": (0, 1.36, -.74), "Tail2": (0, 1.05, -.98)}
for s, x in (("L", .17), ("R", -.17)):
    Hd["F" + s + "1"] = (x, 1.16, .5); Hd["F" + s + "2"] = (x * 1.02, .72, .5); Hd["F" + s + "3"] = (x * 1.02, .26, .48)
    Hd["B" + s + "1"] = (x, 1.22, -.58); Hd["B" + s + "2"] = (x * 1.08, .8, -.44); Hd["B" + s + "3"] = (x * 1.08, .44, -.74)
SEG = {"Root": ((0, 1.3, -.7), (0, 1.3, -.25)), "Belly": ((0, 1.3, -.2), (0, 1.3, .2)), "Chest": ((0, 1.3, .22), (0, 1.38, .5)), "Neck": ((0, 1.46, .55), (0, 1.95, .88)), "Head": ((0, 2.02, .95), (0, 1.75, 1.4)), "Tail1": ((0, 1.36, -.74), (0, 1.08, -.96)), "Tail2": ((0, 1.05, -.98), (0, .6, -1.1))}
for s in "LR":
    for p, z in (("F", .5), ("B", -.72)): SEG[p + s + "1"] = (Hd[p + s + "1"], Hd[p + s + "2"]); SEG[p + s + "2"] = (Hd[p + s + "2"], Hd[p + s + "3"]); SEG[p + s + "3"] = (Hd[p + s + "3"], (Hd[p + s + "3"][0], .07, z + .03))
H.Hd, H.SEG, H.HEADS = Hd, SEG, np.array([Hd[b] for b in BN], float)

def horse():
    out = []; C = (.76, .7, .56); r = np.random.default_rng(3)
    def add(vt, b, c=C, mat="bone"): out.append(K.Piece(vt[0], vt[1], H.hw(b), mat, c))
    def tube(P, rad, b, tris, c=C, mat="bone", res=None): P = np.array(P, float); add(mesh(path(list(P), list(rad)), P.min(0) - max(rad) * 1.8, P.max(0) + max(rad) * 1.8, res or max(.012, min(rad) * .9), tris), b, c, mat)
    for s in "LR":
        for p in "FB":
            for n in "123":
                b = p + s + n; a, e = np.array(SEG[b][0]), np.array(SEG[b][1]); add(longbone(a, e, {"1": .036, "2": .029, "3": .024}[n]), b)
                if n == "3": add(mesh(uni(cap(e + [0, .05, 0], e + [0, -.02, .02], .034, .05), ell(e + [0, -.035, .03], (.058, .035, .075)), k=.02), e - .1, e + [.1, .1, .13], .017, 120), b, (.13, .12, .12))
                if n == "1": sh_ = np.array(SEG[b][0]); tube([sh_ + [0, .24 if p == "F" else .16, -.13 if p == "F" else .16], sh_ + [0, .1, -.05 if p == "F" else .06], sh_], [.045, .05, .034], "Chest" if p == "F" else "Root", 90)
    sp = [(0, 1.42, -.76), (0, 1.47, -.4), (0, 1.45, 0), (0, 1.5, .4), (0, 1.62, .62), (0, 1.95, .86)]; cnt = [4, 6, 6, 4, 6]
    for i, (n, bn) in enumerate(zip(cnt, ("Root", "Belly", "Chest", "Chest", "Neck"))):
        for k in range(n): q = np.array(sp[i]) * (1 - k / n) + np.array(sp[i + 1]) * k / n; add(mesh(uni(ell(q, (.036, .036, .042)), cap(q, q + [0, .13 if i in (2, 3) else .065, -.02], .014, .007), mirror(cap(q, q + [.06, .004, 0], .012, .006)), k=.014), q - [.1, .06, .08], q + [.1, .17, .08], .017, 80), bn)
    for i in range(12):
        z = .46 - i * .065; w = .15 + .075 * np.sin(min(1, (i + 1) / 7) * 1.57); d = .3 + .12 * np.sin(min(1, i / 6) * 1.57) - max(0, i - 8) * .03
        for m in (1, -1): a = np.linspace(.1, 2.8 if i < 8 else 2.15, 8); tube([(m * np.sin(x) * w, 1.24 + .2 * np.cos(x) - max(0, x - 1.57) * (d - .2) * .62, z - .05 * x) for x in a], [.0145] * 8, "Chest" if i < 6 else "Belly", 84, res=.0125)
    c = np.array([0, 2.03, .97]); M = R.from_euler("x", 31, degrees=True).as_matrix()
    f = lambda p: (lambda q: sub(uni(ell((0, .0, .0), (.095, .1, .13)), path([(0, .0, .1), (0, -.01, .27), (0, -.022, .47)], [.075, .056, .043]), mirror(path([(.075, -.02, .1), (.095, -.025, .02), (.07, 0, -.07)], [.016, .015, .015])), k=.03), mirror(ell((.075, .012, .085), (.034, .034, .04))), mirror(ell((.022, .012, .49), (.014, .016, .05))), k=.008)(q))((p - c) @ M)
    add(mesh(f, c + [-.14, -.38, -.18], c + [.14, .16, .52], .0125, 1500), "Head")
    j = lambda p: uni(mirror(path([(.075, -.05, 0), (.055, -.13, .1), (.022, -.1, .45)], [.018, .021, .015])), cap((0, -.1, .45), (0, -.095, .47), .02), *[mirror(cap((.024, -.075, .43 - i * .035), (.026, -.045, .43 - i * .035), .009, .006)) for i in range(5)], k=.012)((p - c) @ M)
    add(mesh(j, c + [-.12, -.45, -.12], c + [.12, .04, .5], .0125, 520), "Jaw")
    for m in (1, -1): q = c + M @ np.array([m * .07, .012, .085]); v, t = mesh(sph(q, .02), q - .03, q + .03, .011, 50); out.append(K.Piece(v, t, H.hw("Head"), "soul", (.3, 1, .7)))
    G = (.12, .46, .32)
    for i in range(9): k = i / 8; q = np.array([0, 1.66, .62]) * (1 - k) + np.array([0, 2.13, .9]) * k; tube([q, q + [r.normal() * .03, .11, -.12], q + [r.normal() * .06, .1 + r.uniform(0, .1), -.3]], [.034, .026, .004], "Neck" if i < 7 else "Head", 60, G, "soul", .017)
    for i in range(5): x = (i - 2) * .025; tube([(x, 1.4, -.78), (x * 2, 1.24, -.94), (x * 3, .92, -1.06)], [.03, .034, .02], "Tail1", 60, G, "soul", .017); tube([(x * 3, .94, -1.05), (x * 4, .68, -1.12), (x * 5, .4 + r.uniform(0, .15), -1.08)], [.022, .02, .003], "Tail2", 50, G, "soul", .015)
    # a pall off somebody's hearse, and a saddle nobody should look at closely
    n, m = 12, 15; V = []
    for i in range(n):
        z = .34 - i * .078
        for u in np.linspace(-1, 1, m): t = abs(u); a = min(t / .4, 1) * 1.45; q = max(0, t - .4) / .6; V.append([np.sign(u) * (np.sin(a) * .255 + q * .03), 1.33 + np.cos(a) * .235 - q * (.42 + .13 * np.sin(i * 1.9 + (u > 0))), z])
    v, t = K.solid(np.array(V), K.quads(K.grid(n, m, False)), .01); q = K.Piece(v, t, H.weights(v) * np.isin(np.arange(len(BN)), [IX["Belly"], IX["Chest"], IX["Root"]]) + 1e-9, "cloth", (.1, .1, .12)); q.w = q.w / q.w.sum(1, keepdims=True); out.append(q)
    add(mesh(uni(ell((0, 1.6, .02), (.17, .05, .26)), ell((0, 1.66, -.2), (.15, .09, .05)), cap((0, 1.6, .24), (0, 1.74, .27), .045, .035), k=.04), (-.22, 1.5, -.32), (.22, 1.82, .36), .026, 420), "Belly", (.2, .1, .09), "leather")
    return out

def warhorse():
    """the same animal while it was still alive, dressed for war"""
    out = []; r = np.random.default_rng(5); COAT, DARK = (.3, .2, .13), (.07, .055, .05)
    f = uni(ell((0, 1.3, .2), (.25, .31, .42)), ell((0, 1.29, -.18), (.26, .29, .45)), ell((0, 1.33, -.56), (.25, .3, .33)), cap((0, 1.42, .42), (0, 1.93, .82), .185, .115), k=.1)
    c = np.array([0, 2.03, .97]); M = R.from_euler("x", 31, degrees=True).as_matrix(); q_ = lambda p: c + M @ np.array(p, float)
    f = uni(f, ell(tuple(q_((0, .0, .02))), (.1, .12, .14)), path([q_((0, .0, .08)), q_((0, -.03, .26)), q_((0, -.045, .46))], [.095, .072, .062]), k=.05); f = uni(f, mirror(path([q_((.05, .1, -.02)), q_((.06, .19, -.05)), q_((.055, .235, -.03))], [.026, .022, .004])), k=.014)
    for s in "LR":
        for p, w in (("F", (.088, .055, .05, .036, .036, .045)), ("B", (.125, .068, .06, .042, .038, .046))):
            for n in "123": a, e = SEG[p + s + n]; i = (int(n) - 1) * 2; f = uni(f, path([a, e], [w[i], w[i + 1]]), k=.045)
    f = sub(f, mirror(sph(q_((.082, .035, .1)), .018)), k=.008); v, t = mesh(sdf_noise(f), (-.42, .0, -1.0), (.42, 2.42, 1.62), .022, 4200); W = H.weights(v); col = np.where((v[:, 1] < .62)[:, None], DARK, COAT); out.append(K.Piece(v, t, W, "fur2", col))
    def add(vt, b, col, mat): out.append(K.Piece(vt[0], vt[1], H.hw(b), mat, col))
    for s in "LR":
        for p in "FB": e = np.array(SEG[p + s + "3"][1]); add(mesh(uni(cap(e + [0, .03, .0], e + [0, -.03, .02], .046, .062), ell(e + [0, -.04, .03], (.064, .036, .08)), k=.02), e - .13, e + [.13, .12, .15], .018, 130), p + s + "3", DARK, "leather")
    for m in (1, -1): q = q_((m * .086, .035, .1)); add(mesh(sph(q, .02), q - .03, q + .03, .01, 60), "Head", (.05, .03, .02), "leather")
    for i in range(13): k = i / 12; q = np.array([0, 1.62, .42]) * (1 - k) + np.array([0, 2.17, .86]) * k; P = np.array([q, q + [.05 + r.normal() * .02, .05, -.05], q + [.14 + r.normal() * .02, -.05, -.06], q + [.17, -.22 - r.uniform(0, .1), -.03]]); add(mesh(path(list(P), [.04, .036, .03, .005]), P.min(0) - .06, P.max(0) + .06, .02, 70), "Neck" if i < 9 else "Head", DARK, "fur")
    for i in range(6): x = (i - 2.5) * .022; P = np.array([(x, 1.42, -.82), (x * 2, 1.25, -.98), (x * 3, .9, -1.08)]); add(mesh(path(list(P), [.032, .045, .036]), P.min(0) - .07, P.max(0) + .07, .02, 80), "Tail1", DARK, "fur"); P = np.array([(x * 3, .95, -1.07), (x * 4, .65, -1.13), (x * 4, .32 + r.uniform(0, .1), -1.1)]); add(mesh(path(list(P), [.036, .032, .004]), P.min(0) - .06, P.max(0) + .06, .018, 70), "Tail2", DARK, "fur")
    # the cloth: down to the knee, with a gap to kick through
    def sheet(z0, z1, n, drop, wd, top, keep):
        m = 21; V = []
        for i in range(n):
            z = z0 + (z1 - z0) * i / (n - 1)
            for u in np.linspace(-1, 1, m): t = abs(u); a = min(t / .38, 1) * 1.5; q = max(0, t - .38) / .62; V.append([np.sign(u) * (np.sin(a) * wd + q * .05 + .012 * np.sin(z * 26 + q * 4) * q), top - .02 + np.cos(a) * .1 - q * (drop + .05 * np.sin(z * 17 + (u > 0) * 2)), z])
        v, t = K.solid(np.array(V), K.quads(K.grid(n, m, False)), .012); w = H.weights(v) * np.isin(np.arange(len(BN)), [IX[x] for x in keep]) + 1e-9; q = K.Piece(v, t, w / w.sum(1, keepdims=True), "cloth", (.62, .16, .12)); q.hem = np.clip((top - v[:, 1]) / 1.0, 0, 1); out.append(q)
    sheet(.56, .02, 9, .78, .31, 1.58, ("Chest", "Belly")); sheet(-.3, -.92, 10, .74, .315, 1.57, ("Root", "Belly"))
    add(mesh(uni(ell((0, 1.63, -.1), (.19, .055, .28)), ell((0, 1.72, -.34), (.17, .11, .05)), cap((0, 1.62, .14), (0, 1.78, .18), .05, .038), k=.04), (-.25, 1.52, -.46), (.25, 1.88, .3), .024, 520), "Belly", (.26, .14, .08), "leather")
    g = uni(ell(tuple(q_((0, .075, .06))), (.075, .05, .1)), path([q_((0, .085, .1)), q_((0, .045, .28)), q_((0, .02, .42))], [.06, .045, .035]), k=.03); add(mesh(g, q_((0, 0, .2)) - .32, q_((0, 0, .2)) + .32, .014, 700), "Head", (.62, .62, .66), "metal"); s0 = q_((0, .12, .08)); add(mesh(cap(s0, s0 + M @ np.array([0, .16, .06]), .018, .002), s0 - .04, s0 + .24, .011, 90), "Head", (.7, .55, .25), "metal")
    for m in (1, -1): add(mesh(path([q_((m * .07, -.02, .42)), q_((m * .13, -.15, .1)), np.array([m * .17, 1.72, .45]), np.array([m * .06, 1.75, .2])], [.009] * 4), (-.3, 1.4, .1), (.3, 2.2, 1.5), .013, 160), "Neck", (.2, .1, .06), "leather")
    return out
def hart():
    """older than the wood. It has never been anybody's"""
    out = []; r = np.random.default_rng(11); COAT, DARK, HORN = (.9, .9, .86), (.34, .33, .33), (.62, .55, .44)
    f = uni(ell((0, 1.36, .24), (.2, .28, .38)), ell((0, 1.34, -.16), (.185, .22, .44)), ell((0, 1.36, -.56), (.2, .25, .3)), cap((0, 1.46, .42), (0, 1.97, .8), .155, .085), k=.1)
    c = np.array([0, 2.03, .97]); M = R.from_euler("x", 31, degrees=True).as_matrix(); q_ = lambda p: c + M @ np.array(p, float)
    f = uni(f, ell(tuple(q_((0, .0, .02))), (.082, .1, .13)), path([q_((0, .0, .08)), q_((0, -.03, .24)), q_((0, -.04, .4))], [.076, .054, .042]), k=.05); f = uni(f, mirror(path([q_((.06, .06, -.04)), q_((.15, .1, -.1)), q_((.21, .1, -.16))], [.022, .034, .006])), k=.014)
    for s in "LR":
        for p, w in (("F", (.072, .042, .038, .026, .026, .032)), ("B", (.105, .052, .046, .03, .028, .034))):
            for n in "123": a, e = SEG[p + s + n]; i = (int(n) - 1) * 2; f = uni(f, path([a, e], [w[i], w[i + 1]]), k=.045)
    f = sub(f, mirror(sph(q_((.068, .03, .1)), .016)), k=.008); v, t = mesh(sdf_noise(f), (-.42, .0, -1.0), (.42, 2.42, 1.62), .02, 4200); W = H.weights(v); out.append(K.Piece(v, t, W, "fur2", np.where((v[:, 1] < .46)[:, None], DARK, COAT)))
    def add(vt, b, col, mat): out.append(K.Piece(vt[0], vt[1], H.hw(b), mat, col))
    for s in "LR":
        for p in "FB": e = np.array(SEG[p + s + "3"][1]); add(mesh(uni(cap(e + [0, .03, .0], e + [0, -.03, .02], .032, .042), ell(e + [0, -.04, .03], (.042, .032, .062)), k=.02), e - .12, e + [.12, .12, .14], .015, 120), p + s + "3", (.1, .09, .09), "leather")
    for m in (1, -1): q = q_((m * .07, .03, .1)); add(mesh(sph(q, .019), q - .03, q + .03, .01, 60), "Head", (.5, .85, 1.0), "soul")
    # the crown: two beams, and every year of its life on them
    for m in (1, -1):
        B = [q_((m * .045, .1, -.02)), q_((m * .16, .24, -.12)), q_((m * .34, .42, -.2)), q_((m * .5, .66, -.2)), q_((m * .56, .94, -.12)), q_((m * .5, 1.2, .02))]; P = np.array(B); add(mesh(sdf_noise(path(B, [.034, .032, .029, .026, .022, .008])), P.min(0) - .08, P.max(0) + .08, .017, 420), "Head", HORN, "wood")
        for k, L, up in ((0.5, .34, .5), (1.4, .42, .7), (2.2, .46, .8), (3.1, .42, .7), (3.7, .36, .6), (4.3, .28, .5)):
            i = int(k); a = P[i] + (P[i + 1] - P[i]) * (k - i); d = np.array([m * (.25 if k > 2 else -.05), up, .75 - .12 * k]); d /= np.linalg.norm(d); Q = [a, a + d * L * .55 + [0, .02, 0], a + d * L + [0, .09, -.02]]; q = np.array(Q); add(mesh(path(Q, [.024, .017, .004]), q.min(0) - .05, q.max(0) + .05, .014, 90), "Head", HORN, "wood")
        for k in range(7):  # moss, and what has started to grow in it
            u = r.uniform(.8, 4.6); i = int(u); a = P[i] + (P[i + 1] - P[i]) * (u - i); L = r.uniform(.16, .44); Q = [a, a + [r.normal() * .02, -L * .5, r.normal() * .03], a + [r.normal() * .04, -L, r.normal() * .05]]; q = np.array(Q); add(mesh(path(Q, [.026, .02, .004]), q.min(0) - .05, q.max(0) + .05, .016, 60), "Head", (.34, .42, .26), "fur")
        for k in range(3): u = 1.2 + k * 1.3; i = int(u); a = P[i] + (P[i + 1] - P[i]) * (u - i) + [0, .03, 0]; add(mesh(ell(tuple(a), (.034, .026, .034)), a - .05, a + .05, .014, 50), "Head", (.5, .85, 1.0), "soul")
    for i in range(20):  # a great ragged throat, and a mane
        k = i / 19; q = np.array([0, 1.34, .6]) * (1 - k) + np.array([0, 1.9, .9]) * k; x = r.uniform(-.09, .09); P = [q + [x, 0, 0], q + [x * 1.5, -.14, .05], q + [x * 1.7, -.3 - r.uniform(0, .12), .03]]; Q = np.array(P); add(mesh(path(P, [.05, .042, .006]), Q.min(0) - .08, Q.max(0) + .08, .022, 70), "Neck" if i > 5 else "Chest", (.8, .8, .77), "fur")
    P = np.array([(0, 1.46, -.8), (0, 1.38, -.95), (0, 1.22, -1.0)]); add(mesh(path(list(P), [.05, .055, .012]), P.min(0) - .08, P.max(0) + .08, .02, 90), "Tail1", COAT, "fur"); return out
def sdf_noise(f): import sdf; return sdf.noise(f, .004, 22)

def clips():
    s = np.sin; P2 = 2 * np.pi; C = {}; cl = lambda x: float(np.clip(x, 0, 1)); ez = lambda t: t * t * (3 - 2 * t)
    def clip(n, T, f, fps=30):
        N = int(T * fps) + 1; rot = np.zeros((N, len(BN), 4)); pos = np.zeros((N, 3))
        for i in range(N):
            t = i / fps; r, p = f(t, t / T); pos[i] = H.HEADS[0] + p
            for k, b in enumerate(BN): rot[i, k] = R.from_euler("xyz", r.get(b, (0, 0, 0)), degrees=True).as_quat()
        for k in range(len(BN)):
            for i in range(1, N):
                if rot[i, k] @ rot[i - 1, k] < 0: rot[i, k] *= -1
        C[n] = (rot, pos, fps)
    def gait(amp, bob, ph, nod, lift_):
        def f(t, u):
            r = {}
            for b, o in ph.items():
                x = P2 * (u + o); sw = s(x) * amp; li = max(0, np.cos(x)) * lift_
                if b[0] == "F": r[b + "1"] = (-sw - li * .25, 0, 0); r[b + "2"] = (li * 1.35, 0, 0); r[b + "3"] = (li * .8, 0, 0)
                else: r[b + "1"] = (-sw * .9 - li * .2, 0, 0); r[b + "2"] = (li * .95, 0, 0); r[b + "3"] = (-li * .55, 0, 0)
            q = s(P2 * u); r.update({"Root": (q * amp * .12, 0, 0), "Belly": (-q * amp * .1, 0, 0), "Chest": (-q * amp * .1, 0, 0), "Neck": (nod * s(P2 * u + .6) + (12 if amp > 30 else 2), 0, 0), "Head": (-nod * .5 * s(P2 * u + .6), 0, 0), "Jaw": (4 if amp < 30 else 13, 0, 0), "Tail1": ((-34 if amp > 30 else -6) + 6 * q, 5 * s(P2 * u), 0), "Tail2": (-12 + 8 * s(P2 * u - .8), 0, 0)}); return r, np.array([0, bob * s(P2 * u * (1 if amp > 30 else 2)), 0])
        return f
    clip("idle", 3.2, lambda t, u: ({"Neck": (4 + 4 * s(P2 * u), 7 * s(P2 * u), 0), "Head": (3 * s(P2 * u + 1), 5 * s(P2 * u), 0), "Jaw": (3 + 3 * s(P2 * u * 2), 0, 0), "Tail1": (4, 11 * s(P2 * u * 2), 0), "Tail2": (6, 9 * s(P2 * u * 2 - .7), 0), "FR1": (-10 * max(0, s(P2 * u)) ** 3, 0, 0), "FR2": (26 * max(0, s(P2 * u)) ** 3, 0, 0)}, np.array([0, -.006 * s(P2 * u), 0])))
    clip("walk", 1.1, gait(17, .012, {"FL": 0, "FR": .5, "BL": .25, "BR": .75}, 4, 24)); clip("run", .56, gait(43, .075, {"FL": .0, "FR": .13, "BL": .47, "BR": .6}, 9, 52))
    def rear(t, u): a = ez(cl(t / .45)) * (1 - ez(cl((t - 1.05) / .5))); w = s(t * 13) * a; return {"Root": (-40 * a, 0, 0), "Neck": (18 * a, 0, 0), "Head": (14 * a, 0, 0), "Jaw": (26 * a, 0, 0), "FL1": (-50 * a + 14 * w, 0, 0), "FR1": (-42 * a - 14 * w, 0, 0), "FL2": (70 * a, 0, 0), "FR2": (62 * a, 0, 0), "BL1": (34 * a, 0, 0), "BR1": (34 * a, 0, 0), "Tail1": (-26 * a, 0, 0)}, np.array([0, .16 * a, -.1 * a])
    clip("roar", 1.6, rear); return C
H.clips = clips
if __name__ == "__main__":
    ps = warhorse(); print(H.export("warhorse", ps, sys.argv[1]))
    if "hart" in sys.argv: ps = hart(); print(H.export("hart", ps, sys.argv[1]))
    if "both" in sys.argv: ps = horse(); print(H.export("steed", ps, sys.argv[1]))
    if len(sys.argv) > 2 and sys.argv[2] not in ("both", "hart"): import rast; rast.render([(p.v, p.t, p.c) for p in ps], sys.argv[2], ((1.2, .1), (.35, .15)), 700, (0, 1.1, 0), 3.2)

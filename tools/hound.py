"""War hound and bone hound: own rig, own clips."""
import sys, json
import numpy as np
from scipy.spatial.transform import Rotation as R
import sdf
from sdf import *
from glb import GLB
import charkit as K
from characters import ao

BN = ["Root", "Belly", "Chest", "Neck", "Head", "Jaw", "Tail1", "Tail2"] + [s + p for s in ("FL", "FR", "BL", "BR") for p in ("1", "2", "3")]
PR = [-1, 0, 1, 2, 3, 4, 0, 6] + [2, 8, 9, 2, 11, 12, 0, 14, 15, 0, 17, 18]
Hd = {"Root": (0, .66, -.36), "Belly": (0, .66, -.12), "Chest": (0, .68, .16), "Neck": (0, .76, .34), "Head": (0, .9, .5), "Jaw": (0, .87, .53), "Tail1": (0, .7, -.46), "Tail2": (0, .62, -.68)}
for s, x in (("L", .1), ("R", -.1)):
    Hd["F" + s + "1"] = (x, .6, .27); Hd["F" + s + "2"] = (x * 1.05, .36, .22); Hd["F" + s + "3"] = (x * 1.05, .08, .26)
    Hd["B" + s + "1"] = (x, .62, -.38); Hd["B" + s + "2"] = (x * 1.1, .38, -.3); Hd["B" + s + "3"] = (x * 1.1, .24, -.5)
HEADS = np.array([Hd[b] for b in BN], float); LIE = [.12]; IX = {b: i for i, b in enumerate(BN)}
SEG = {"Root": ((0, .66, -.42), (0, .66, -.18)), "Belly": ((0, .66, -.12), (0, .66, .1)), "Chest": ((0, .67, .14), (0, .7, .32)), "Neck": ((0, .76, .34), (0, .88, .46)), "Head": ((0, .92, .5), (0, .9, .72)), "Tail1": ((0, .7, -.48), (0, .62, -.66)), "Tail2": ((0, .61, -.7), (0, .56, -.86))}
for s in "LR":
    h = lambda n: Hd[n]
    SEG["F" + s + "1"] = (h("F" + s + "1"), h("F" + s + "2")); SEG["F" + s + "2"] = (h("F" + s + "2"), h("F" + s + "3")); SEG["F" + s + "3"] = (h("F" + s + "3"), (h("F" + s + "3")[0], .02, .33))
    SEG["B" + s + "1"] = (h("B" + s + "1"), h("B" + s + "2")); SEG["B" + s + "2"] = (h("B" + s + "2"), h("B" + s + "3")); SEG["B" + s + "3"] = (h("B" + s + "3"), (h("B" + s + "3")[0], .02, -.42))


def weights(v):
    W = np.zeros((len(v), len(BN)))
    for b, (p, q) in SEG.items(): d = np.maximum(cap(p, q, .0)(v), .004); d = d * (1.6 if b[0] in "FB" and b[1] in "LR" and False else 1); W[:, IX[b]] = d ** -5.0
    return W / W.sum(1, keepdims=True)


def living():
    f = uni(ell((0, .66, .2), (.135, .175, .2)), ell((0, .67, -.1), (.105, .125, .26)), ell((0, .66, -.38), (.12, .14, .14)), cap((0, .74, .3), (0, .89, .48), .1, .078), ell((0, .93, .54), (.072, .07, .09)), cap((0, .905, .58), (0, .885, .74), .046, .034), k=.05)
    f = uni(f, cap((0, .855, .56), (0, .85, .7), .024, .018), k=.012); f = uni(f, mirror(ell((.034, .955, .6), (.022, .012, .03))), k=.02); f = sub(f, mirror(sph((.043, .932, .616), .0135)), k=.006); f = uni(f, sph((0, .9, .772), .018), k=.01)
    f = uni(f, mirror(path([(.05, .985, .5), (.066, 1.04, .485), (.062, 1.075, .5)], [.022, .015, .004])), k=.012)
    L = lambda b: path([SEG[b][0], SEG[b][1]], (([.052, .034]) if b[2] == "1" and b[0] == "F" else [.075, .042] if b[2] == "1" else [.032, .022] if b[2] == "2" and b[0] == "F" else [.036, .023] if b[2] == "2" else [.023, .026]))
    for s in "LR":
        for p in ("F", "B"):
            for n in "123": f = uni(f, L(p + s + n), k=.028)
            e = SEG[p + s + "3"][1]; f = uni(f, ell((e[0], .022, e[2] + .015), (.036, .024, .05)), k=.015)
    f = uni(f, path([(0, .71, -.47), (0, .63, -.66), (0, .58, -.87)], [.035, .026, .008]), k=.03); f = sdf.noise(f, .003, 60)
    v, t = mesh(f, (-.2, -.01, -.95), (.2, 1.1, .82), .0135, 5200); c = np.where((v[:, 1] < .58)[:, None], (.36, .27, .2), (.2, .15, .12)); W = weights(v); out = [K.Piece(v, t, W, "fur2", c)]
    for s in (1, -1): q = np.array([s * .04, .934, .618]); vv, tt = mesh(sph(q, .0125), q - .02, q + .02, .006, 60); p = K.Piece(vv, tt, hw("Head"), "eye", (.7, .5, .2)); p.uv = (vv - q)[:, :2] / .0125 * .5 + .5; out.append(p)
    v, t = K.lathe([(.108, -.03), (.115, 0), (.108, .03)], 22); v = v @ R.from_euler("x", 45, degrees=True).as_matrix().T + [0, .79, .37]; v, t = K.solid(v, t[:, ::-1], .008); out.append(K.Piece(v, t, hw("Neck"), "leather", (.45, .12, .1)))
    for a in np.arange(8) * .785: d = R.from_euler("x", 45, degrees=True).apply([np.sin(a), 0, np.cos(a)]); p = np.array([0, .79, .37]) + d * .112; vv, tt = mesh(cap(p, p + d * .045, .012, .001), p - .06, p + .06, .008, 40); out.append(K.Piece(vv, tt, hw("Neck"), "metal", (.7, .7, .72)))
    return out
def hw(b): w = np.zeros(len(BN)); w[IX[b]] = 1; return w


def dead():
    out = []; C = (.78, .72, .58)
    def add(vt, b, c=C): out.append(K.Piece(vt[0], vt[1], hw(b), "bone", c))
    for s in "LR":
        for p in ("F", "B"):
            for n in "123":
                b = p + s + n; a, e = np.array(SEG[b][0], float), np.array(SEG[b][1], float)
                if n != "3": add(longbone(a, e, .019 if n == "1" else .013), b)
                else:
                    for k in (-1, 0, 1): add(mesh(uni(cap(a, e + [k * .013, .01, 0], .008), cap(e + [k * .013, .01, 0], e + [k * .02, -.008, .055], .0085, .003), k=.005), np.minimum(a, e) - .05, np.maximum(a, e) + .08, .0075, 90), b)
    pts = [(0, .72, -.5), (0, .76, -.36), (0, .77, -.12), (0, .79, .14), (0, .82, .32), (0, .94, .47)]; bn = ["Root", "Root", "Belly", "Chest", "Neck"]; cnt = [3, 5, 6, 4, 4]
    for i, n in enumerate(cnt):
        for k in range(n): p = np.array(pts[i]) * (1 - k / n) + np.array(pts[i + 1]) * k / n; add(mesh(uni(ell(p, (.021, .021, .024)), cap(p, p + [0, .062 if i in (2, 3) else .035, -.012], .008, .004), mirror(cap(p, p + [.035, .004, 0], .007, .004)), k=.008), p - [.05, .04, .05], p + [.05, .08, .05], .0085, 90), bn[i])
    for k in range(9): p = np.array([0, .7, -.5]) * (1 - k / 9) + np.array([0, .56, -.88]) * k / 9; add(mesh(ell(p, (.013 - k * .0009, .013 - k * .0009, .021)), p - .03, p + .03, .008, 50), "Tail1" if k < 5 else "Tail2")
    for i in range(9):
        z = .3 - i * .05; h = .135 + .05 * np.sin(min(1, i / 5) * 1.57) - max(0, i - 5) * .014; w = .075 + .045 * np.sin(min(1, (i + 1) / 6) * 1.57)
        for m in (1, -1): a = np.linspace(.12, 2.75 if i < 7 else 2.2, 8); P = [np.array([m * np.sin(x) * w, .665 + .11 * np.cos(x) - max(0, x - 1.57) * (h - .11) * .6, z - .03 * x]) for x in a]; add(mesh(path(P, [.0085] * 8), np.min(P, 0) - .015, np.max(P, 0) + .015, .0072, 130), "Chest" if i < 5 else "Belly")
    add(mesh(mirror(uni(sub(ell((.06, .72, -.42), (.05, .06, .09)), ell((.02, .72, -.42), (.05, .05, .08)), k=.006), path([(.075, .7, -.38), (.05, .62, -.42), (0, .6, -.4)], [.016, .012, .012]), k=.014)), (-.14, .55, -.56), (.14, .82, -.28), .009, 500), "Root")
    c = np.array([0, .93, .54]); s = uni(ell((0, .02, -.01), (.058, .052, .075)), path([(0, .0, .05), (0, -.012, .13), (0, -.022, .2)], [.043, .033, .026]), mirror(path([(.045, -.015, .07), (.062, -.012, .02), (.05, 0, -.04)], [.01, .009, .01])), k=.018); s = uni(s, cap((0, .06, -.06), (0, .055, .02), .008), k=.012); s = sub(s, mirror(ell((.036, .012, .068), (.018, .017, .024))), sph((0, -.012, .222), .015), k=.005)
    s = uni(s, *[mirror(cap((.024 - i * .001, -.03, .205 - i * .025), (.025 - i * .001, -.03 - (.034 if i == 1 else .015), .207 - i * .025), .006, .001)) for i in range(6)], k=.003); v, t = mesh(s, (-.08, -.09, -.1), (.08, .09, .25), .0052, 1500); add((v + c, t), "Head")
    j = uni(mirror(path([(.045, -.03, -.0), (.036, -.062, .06), (.012, -.066, .19)], [.011, .012, .01])), *[mirror(cap((.022 - i * .0005, -.058, .19 - i * .025), (.022, -.058 + (.03 if i == 0 else .013), .192 - i * .025), .0055, .001)) for i in range(6)], k=.004); v, t = mesh(j, (-.07, -.09, -.03), (.07, -.01, .22), .0052, 700); add((v + c, t), "Jaw")
    for m in (1, -1): q = c + [m * .035, .012, .058]; v, t = mesh(sph(q * 1., .011), q - .018, q + .018, .006, 50); out.append(K.Piece(v, t, hw("Head"), "soul", (.3, 1, .7)))
    return out


def clips():
    C = {}
    def clip(n, T, f, fps=30):
        N = int(T * fps) + 1; rot = np.zeros((N, len(BN), 4)); pos = np.zeros((N, 3))
        for i in range(N):
            t = i / fps; r, p = f(t, t / T); pos[i] = HEADS[0] + p
            for k, b in enumerate(BN): rot[i, k] = R.from_euler("xyz", r.get(b, (0, 0, 0)), degrees=True).as_quat()
        for k in range(len(BN)):
            for i in range(1, N):
                if rot[i, k] @ rot[i - 1, k] < 0: rot[i, k] *= -1
        C[n] = (rot, pos, fps)
    s = np.sin; P2 = 2 * np.pi; ez = lambda t: t * t * (3 - 2 * t); cl = lambda x: float(np.clip(x, 0, 1))
    clip("idle_guard", 2.4, lambda t, u: ({"Chest": (2 * s(P2 * u), 0, 0), "Neck": (6 + 3 * s(P2 * u), 6 * s(P2 * u), 0), "Head": (4 + 2 * s(2 * P2 * u), 0, 5 * s(P2 * u)), "Jaw": (8 + 6 * s(4 * P2 * u), 0, 0), "Tail1": (10, 12 * s(3 * P2 * u), 0), "Tail2": (6, 16 * s(3 * P2 * u - .8), 0)}, np.array([0, -.012 + .006 * s(P2 * u), 0])))
    def gait(amp, bob, T, ph):
        def f(t, u):
            r = {}
            for b, o in ph.items():
                x = P2 * (u + o); sw = s(x) * amp; lift = max(0, np.cos(x)) * amp
                if b[0] == "F": r[b + "1"] = (-sw, 0, 0); r[b + "2"] = (lift * 1.1 - amp * .1, 0, 0); r[b + "3"] = (lift * .9, 0, 0)
                else: r[b + "1"] = (-sw * .95, 0, 0); r[b + "2"] = (lift * 1.0, 0, 0); r[b + "3"] = (-lift * .9, 0, 0)
            q = s(P2 * u); r.update({"Root": (q * amp * .22, 0, 0), "Belly": (-q * amp * .3, 0, 0), "Chest": (-q * amp * .2, 0, 0), "Neck": (q * amp * .2 + 12, 0, 0), "Head": (q * amp * .1 - 4, 0, 0), "Jaw": (14, 0, 0), "Tail1": (22 + q * amp * .3, 0, 0), "Tail2": (8 + s(P2 * u - 1) * amp * .3, 0, 0)}); return r, np.array([0, bob * s(P2 * u + .6) - .02, 0])
        return f
    clip("run", .5, gait(46, .05, .5, {"FL": 0, "FR": .12, "BL": .5, "BR": .62})); clip("walk", 1.0, gait(20, .012, 1., {"FL": 0, "FR": .5, "BL": .25, "BR": .75}))
    def bite(t, u):
        a = ez(cl(t / .22)) * (1 - ez(cl((t - .22) / .12))); b = ez(cl((t - .22) / .12)) * (1 - ez(cl((t - .45) / .4)))
        return {"Root": (10 * a - 14 * b, 0, 0), "Chest": (8 * a - 10 * b, 0, 0), "Neck": (-22 * a + 26 * b, 0, 0), "Head": (-10 * a + 6 * b, 0, 14 * b), "Jaw": (44 * a - 2 * b, 0, 0), "FL1": (20 * a - 34 * b, 0, 0), "FR1": (24 * a - 28 * b, 0, 0), "BL1": (-14 * a + 26 * b, 0, 0), "BR1": (-14 * a + 26 * b, 0, 0), "Tail1": (20, 0, 0)}, np.array([0, -.08 * a + .04 * b, -.12 * a + .3 * b])
    clip("claw1", .85, bite); clip("claw2", .85, bite)
    clip("hit", .4, lambda t, u: ({"Chest": (0, 14 * s(np.pi * u), 8 * s(np.pi * u)), "Neck": (-14 * s(np.pi * u), 22 * s(np.pi * u), 0), "Jaw": (24 * s(np.pi * u), 0, 0)}, np.array([0, -.05 * s(np.pi * u), -.08 * s(np.pi * u)])))
    def die(t, u):
        a = ez(cl(t / .7)); b = 1 - (1 - cl((t - .25) / .5)) ** 2 if t > .25 else 0; b = ez(cl((t - .2) / .5)); k = 1 - a * .0
        return {"Root": (0, 0, 88 * b), "Neck": (18 * a, 0, -14 * b), "Head": (10 * a, 0, -8 * b), "Jaw": (22 * a, 0, 0), "FL1": (-30 * a, 0, 6 * b), "FR1": (-12 * a, 0, -4 * b), "FL2": (34 * a, 0, 0), "FR2": (22 * a, 0, 0), "BL1": (24 * a, 0, 6 * b), "BR1": (10 * a, 0, -4 * b), "BL2": (20 * a, 0, 0), "BR2": (14 * a, 0, 0), "Tail1": (-14 * a, 20 * b, 0)}, np.array([.12 * b, (LIE[0] - HEADS[0][1]) * b, 0])
    clip("death_back", 1.0, die)
    def rise(t, u):
        r, p = die((1 - ez(cl((t - .5) / 1.3))) * 1.0, 0); j = (1 if .15 < t < 1.6 else 0) * 5; q = np.sin(t * 47) * j; r = {k: (v[0] + q, v[1] - q * .6, v[2] + q * .5) for k, v in r.items()}; r["Root"] = (0, 0, r["Root"][2]); return r, p
    clip("rise_back", 2.1, rise); clip("roar", 1.6, lambda t, u: ({"Neck": (-34 * s(np.pi * u) ** .6, 0, 0), "Head": (-30 * s(np.pi * u) ** .6, 0, 0), "Jaw": (30 * s(np.pi * u) ** .5 + 3 * s(t * 40), 0, 0), "Chest": (-6 * s(np.pi * u), 0, 0)}, np.array([0, -.02, 0])))
    return C


def export(name, ps, path):
    old = (K.NB,); g = GLB(); ids = g.skeleton(BN, PR, HEADS); o = 0; Ts = []
    for p in ps: Ts.append(p.t + o); o += len(p.v)
    A = ao(np.concatenate([p.v for p in ps]), np.concatenate(Ts), 18, .2); o = 0; by = {}; tris = 0
    for p in ps: p.A = A[o:o + len(p.v)]; o += len(p.v); by.setdefault(p.mat, []).append(p)
    pr = []
    for m, q in by.items():
        D = {k: [] for k in ("pos", "nrm", "uv", "uv2", "col", "joints", "weights", "idx")}; o = 0
        for p in q:
            n = K.normals(p.v, p.t); uv = p.uv
            if uv is None: n, uv = K.laid(p, n, 2.2) if p.mat not in ("fur2", "wool") else (n, p.v[:, :2])
            j = np.argsort(-p.w, 1)[:, :4]; w = np.take_along_axis(p.w, j, 1); w /= w.sum(1, keepdims=True); D["pos"].append(p.v); D["nrm"].append(n); D["uv"].append(uv); D["uv2"].append(np.zeros((len(n), 2))); D["col"].append(np.concatenate([p.c, p.A[:, None]], 1)); D["joints"].append(j); D["weights"].append(w); D["idx"].append(p.t + o); o += len(n); tris += len(p.t)
        pr.append({**{k: np.concatenate(x) for k, x in D.items()}, "mat": g.material(m)})
    me = g.mesh("Body", pr, 0); root = g.node(name="Armature", children=[ids[0], me])
    for n, (r, p, fps) in clips().items(): g.animation(n, fps, r, p)
    g.save(f"{path}/{name}.glb", [root]); from coat import coat; coat(f"{path}/{name}.glb"); return tris
def limbs_(f, r, k=.04, foot=(.05, .03, .06)):
    """legs along the same bones, as thick as r says: (front upper, lower, foot, back upper, lower, foot)"""
    for s in "LR":
        for q, p in enumerate("FB"):
            for n in range(3): a, b = SEG[p + s + str(n + 1)]; w = r[q * 3 + n]; f = uni(f, cap(a, b, w[0], w[1]), k=k if n == 0 else min(k, .03 if k > .07 else k))
            e = SEG[p + s + "3"][1]; f = uni(f, ell((e[0], .03, e[2] + .02), foot), k=.02)
    return f
def eyes_of(f, at, r, col, mat="eye"):
    o = []
    for m in (1, -1):
        q = np.array([m * at[0], at[1], at[2]]); v, t = mesh(sph(q, r), q - r * 1.6, q + r * 1.6, r * .5, 60); p = K.Piece(v, t, hw("Head"), mat, col); p.uv = (v - q)[:, :2] / r * .5 + .5 if mat == "eye" else None; o.append(p)
    return o
def bear_(tat=False):
    """something from the Reach, that had been asleep"""
    f = uni(ell((0, .62, .2), (.2, .25, .25)), ell((0, .62, -.12), (.2, .23, .3)), ell((0, .64, -.4), (.19, .22, .17)), ell((0, .84, .2), (.12, .1, .16)), cap((0, .74, .3), (0, .86, .5), .15, .115), ell((0, .9, .55), (.112, .105, .11)), cap((0, .87, .62), (0, .845, .77), .06, .045), k=.07)
    f = uni(f, cap((0, .81, .58), (0, .8, .75), .036, .026), k=.014); f = uni(f, mirror(ell((.088, .995, .5), (.036, .036, .018))), k=.014); f = uni(f, sph((0, .865, .812), .024), k=.012)
    f = limbs_(f, ((.095, .066), (.07, .056), (.056, .055), (.12, .08), (.075, .058), (.056, .055)), .05, (.062, .034, .075)); f = uni(f, ell((0, .7, -.56), (.04, .04, .05)), k=.03); f = sdf.noise(f, .007, 42); C, D = (.26, .17, .11), (.17, .11, .075)
    if tat:
        r = np.random.default_rng(8); H = [(.2, .66, -.02, .13), (-.19, .6, .16, .12), (.17, .56, .24, .09), (-.2, .7, -.26, .12), (0, .42, .05, .15), (.13, .2, .25, .08), (-.12, .4, -.36, .1), (.1, .93, .6, .06), (0, .87, .0, .09), (.16, .5, -.42, .1)]; f = sdf.sub(f, *[sdf.noise(sph(h[:3], h[3]), .03, 22, i) for i, h in enumerate(H)], k=.01); C, D = (.2, .17, .16), (.14, .12, .12)
    v, t = mesh(f, (-.32, -.01, -.75), (.32, 1.1, .88), .0165, 6500); out = [K.Piece(v, t, weights(v), "fur2", np.where((v[:, 1] < .5)[:, None], D, C))]
    if not tat: out += eyes_of(f, (.05, .925, .645), .0135, (.35, .2, .1))
    for s in "LR":
        for p in "FB":
            e = SEG[p + s + "3"][1]
            for k in range(4): x = (k - 1.5) * .026; q = np.array([e[0] + x, .035, e[2] + .075]); w = q + [x * .3, -.028, .05]; vv, tt = mesh(cap(q, w, .01, .001), np.minimum(q, w) - .02, np.maximum(q, w) + .02, .007, 40); out.append(K.Piece(vv, tt, hw(p + s + "3"), "bone", (.2, .17, .14) if not tat else (.78, .72, .58)))
    if tat:
        for p in dead():
            if p.w[0][IX["Tail1"]] + p.w[0][IX["Tail2"]] > .5: continue
            q = p.v.copy(); b = int(p.w[0].argmax()); q[:, 0] *= 1.55
            if BN[b] in ("Head", "Jaw"): q = (q - HEADS[IX["Head"]]) * [.95, 1.3, 1.12] + HEADS[IX["Head"]] + [0, -.03, .01]
            p.v = q; out.append(p)
    return out
def bear(): return bear_()
def bear_dead(): return bear_(True)
MORE = {"bear": bear, "bear_dead": bear_dead}


if __name__ == "__main__" and len(sys.argv) > 3:
    import rast
    for n in sys.argv[3].split(","): a = MORE[n](); rast.render([(p.v, p.t, p.c) for p in a], sys.argv[2] + f"/b_{n}.png", ((.9, .1), (.2, .1)), 500, (0, .55, 0), 1.9); print(n, export(n, a, sys.argv[1]))
elif __name__ == "__main__":
    a, b = living(), dead()
    if len(sys.argv) > 2:
        import rast; rast.render([(p.v, p.t, p.c) for p in a], sys.argv[2] + "/h1.png", ((.9, .1),), 500, (0, .55, 0), 1.7); rast.render([(p.v, p.t, p.c) for p in b], sys.argv[2] + "/h2.png", ((.9, .1),), 500, (0, .55, 0), 1.7)
    print(export("hound", a, sys.argv[1]), export("bone_hound", b, sys.argv[1]))

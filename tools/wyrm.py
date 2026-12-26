"""Old Marigold, or what is left of her: her own bones, and her own way of moving. Metres, Y up, facing +Z.
wyrm.py OUTDIR            writes wyrm.glb
wyrm.py OUTDIR parts      writes the pieces of her as props: wy_claws, wy_tail, wy_wing, wy_ribs, wy_skull"""
import sys, json
import numpy as np
from scipy.spatial.transform import Rotation as R
import hound as H, charkit as K
from sdf import *

BN = ["Root", "Belly", "Chest", "N1", "N2", "N3", "N4", "Head", "Jaw", "T1", "T2", "T3", "T4", "T5", "T6"]
PR = [-1, 0, 1, 2, 3, 4, 5, 6, 7, 0, 9, 10, 11, 12, 13]
Hd = {"Root": (0, 2.6, -1.2), "Belly": (0, 2.68, -.2), "Chest": (0, 2.78, .9), "N1": (0, 3.0, 1.9), "N2": (0, 3.24, 2.75), "N3": (0, 3.4, 3.6), "N4": (0, 3.46, 4.45), "Head": (0, 3.42, 5.25), "Jaw": (0, 3.22, 5.4),
      "T1": (0, 2.52, -2.0), "T2": (0, 2.38, -3.2), "T3": (0, 2.26, -4.5), "T4": (0, 2.18, -5.8), "T5": (0, 2.12, -7.05), "T6": (0, 2.08, -8.2)}
END = {"Head": (0, 3.2, 7.1), "Jaw": (0, 3.0, 6.95), "T6": (0, 2.02, -9.6)}
CH = {"Root": "Belly", "Belly": "Chest", "Chest": "N1", "N1": "N2", "N2": "N3", "N3": "N4", "N4": "Head", "T1": "T2", "T2": "T3", "T3": "T4", "T4": "T5", "T5": "T6"}
for s, m in (("L", 1), ("R", -1)):
    W = {"W1": ((.55, 3.05, 1.15), (2.7, 3.45, .45)), "W2": ((2.7, 3.45, .45), (5.5, 3.65, 1.55)), "F1": ((5.5, 3.65, 1.55), (8.6, 3.62, 1.15)), "G1": ((8.6, 3.62, 1.15), (11.4, 3.45, -.1)), "F2": ((5.5, 3.65, 1.55), (7.8, 3.55, -.9)), "G2": ((7.8, 3.55, -.9), (9.1, 3.35, -3.1)),
         "F3": ((5.5, 3.65, 1.55), (6.0, 3.5, -1.2)), "G3": ((6.0, 3.5, -1.2), (5.7, 3.3, -3.6)), "H1": ((.5, 2.5, -1.3), (.95, 1.5, -.45)), "H2": ((.95, 1.5, -.45), (.95, .72, -1.35)), "H3": ((.95, .72, -1.35), (1.0, .1, -.75))}
    par = {"W1": "Chest", "W2": s + "W1", "F1": s + "W2", "G1": s + "F1", "F2": s + "W2", "G2": s + "F2", "F3": s + "W2", "G3": s + "F3", "H1": "Root", "H2": s + "H1", "H3": s + "H2"}
    for b, (a, e) in W.items(): Hd[s + b] = (a[0] * m, a[1], a[2]); END[s + b] = (e[0] * m, e[1], e[2]); BN.append(s + b); PR.append(BN.index(par[b]))
IX = {b: i for i, b in enumerate(BN)}; HEADS = np.array([Hd[b] for b in BN], float)
SEG = {b: (Hd[b], END.get(b, Hd.get(CH.get(b)))) for b in BN}
H.BN, H.PR, H.Hd, H.HEADS, H.IX, H.SEG = BN, PR, Hd, HEADS, IX, SEG
BONE = np.array((.8, .74, .6)); hw = lambda b: np.eye(len(BN))[IX[b]]

def body():
    """a list of (which part of her it is, piece)"""
    out = []; r = np.random.default_rng(4)
    def add(part, vt, b, c=BONE, mat="bone", uv=None): p = K.Piece(vt[0], vt[1], hw(b) if isinstance(b, str) else b, mat, c); p.uv = uv; out.append((part, p)); return p
    def tube(part, P, rad, b, tris, c=BONE, mat="bone", res=None): P = np.array(P, float); return add(part, mesh(path(list(P), list(rad)), P.min(0) - max(rad) * 1.8, P.max(0) + max(rad) * 1.8, res or max(.03, min(rad) * .9), tris), b, c, mat)
    def vert(part, q, z, s, b, spine, wing=.5):
        """one bone out of a back: a barrel, a blade on top, and a wing to each side"""
        q = np.array(q, float); z = U(z); up = U(np.array([0, 1, 0]) - z * z[1]); x = np.cross(up, z); M = np.stack([x, up, z], 1); loc = lambda f: (lambda p: f((p - q) @ M))
        f = loc(uni(cap((0, 0, -s * .5), (0, 0, s * .5), s * .42), cap((0, s * .2, 0), (0, spine, -spine * .35), s * .2, s * .06), mirror(cap((s * .2, .02, 0), (s * (.4 + wing), s * .1, -s * .25), s * .16, s * .07)), k=s * .16)); e = max(spine, s * (1 + wing)) + .1
        add(part, mesh(f, q - e, q + e, max(s * .15, .03), 110), b, BONE * r.uniform(.88, 1.06))
    def along(part, names, n, s0, s1, sp, wing=.5):
        P = [np.array(Hd[b]) for b in names] + [np.array(END.get(names[-1], Hd.get(CH.get(names[-1], ""), (0, 0, 0))))]; L = np.cumsum([0] + [np.linalg.norm(b - a) for a, b in zip(P, P[1:])])
        for i in range(n):
            d = (i + .5) / n * L[-1]; k = min(np.searchsorted(L, d) - 1, len(names) - 1); k = max(k, 0); t = (d - L[k]) / (L[k + 1] - L[k]); u = i / (n - 1); vert(part, P[k] * (1 - t) + P[k + 1] * t, P[k + 1] - P[k], s0 + (s1 - s0) * u, names[k], sp(u), wing * (1 - .5 * u))
    along("ribs", ["Root", "Belly", "Chest"], 11, .33, .36, lambda u: .42 + .25 * np.sin(u * 3.1)); along("ribs", ["N1", "N2", "N3", "N4"], 13, .34, .24, lambda u: .44 - .22 * u, .55); along("tail", ["T1", "T2", "T3", "T4", "T5", "T6"], 27, .33, .1, lambda u: .42 * (1 - u) + .04, .7)
    for i in range(10):  # the great basket of her
        z = 1.55 - i * .27; k = np.sin(min(1, (i + 1.6) / 6) * 1.57); w = .52 + .5 * k; d = .8 + .75 * k - max(0, i - 6) * .2; b = "Chest" if i < 4 else ("Belly" if i < 8 else "Root")
        for m in (1, -1): a = np.linspace(.12, 2.72 if i < 7 else 2.2, 9); tube("ribs", [(m * np.sin(x) * w, 2.72 + .2 * np.cos(x) - max(0, x - 1.3) * (d - .1) * .62, z - .2 * x) for x in a], [.075, .07, .066, .06, .056, .05, .045, .04, .03], b, 116, BONE * r.uniform(.9, 1.05), res=.05)
    tube("ribs", [(0, 1.56, 1.5), (0, 1.22, .9), (0, 1.12, .1), (0, 1.32, -.5)], [.09, .15, .13, .05], "Chest", 150)
    add("ribs", mesh(mirror(uni(sub(ell((.34, 2.6, -1.4), (.3, .42, .62)), ell((.1, 2.6, -1.4), (.32, .36, .56)), k=.03), path([(.5, 2.45, -1.2), (.34, 2.0, -1.5), (.02, 1.86, -1.35)], [.12, .09, .07]), k=.08)), (-.8, 1.6, -2.2), (.8, 3.2, -.6), .055, 700), "Root")
    for s, m in (("L", 1), ("R", -1)):
        lb = lambda part, b, rad, tris=190: add(part, longbone(np.array(SEG[s + b][0], float), np.array(SEG[s + b][1], float), rad, 1.9, max(rad * .42, .03), tris), s + b, BONE * r.uniform(.94, 1.04))
        tube("ribs", [(m * .12, 3.1, 1.6), (m * .52, 3.12, 1.2), (m * .6, 2.6, .5), (m * .42, 2.3, -.1)], [.08, .15, .12, .05], "Chest", 170)
        lb("wing" + s, "W1", .15); a, e = np.array(SEG[s + "W2"][0], float), np.array(SEG[s + "W2"][1], float); add("wing" + s, longbone(a, e, .1, 1.7, .05, 170), s + "W2"); add("wing" + s, longbone(a + [0, -.05, -.17], e + [0, -.04, -.12], .06, 1.7, .036, 120), s + "W2")
        for f, g, ra in (("F1", "G1", .085), ("F2", "G2", .07), ("F3", "G3", .06)):
            lb("wing" + s, f, ra, 130); q = np.array(SEG[s + g][0], float); w = np.array(SEG[s + g][1], float); tube("wing" + s, [q, q * .5 + w * .5 + [0, .05, 0], w], [ra * .85, ra * .6, .012], s + g, 90, res=.03)
        q = np.array(SEG[s + "W2"][1], float); tube("wing" + s, [q, q + [m * .1, .12, .42], q + [m * .06, -.08, .72]], [.08, .06, .008], s + "W2", 70, (.22, .19, .17), res=.03)
        lb("claws", "H1", .13); lb("claws", "H2", .1); lb("claws", "H3", .085, 130); t = np.array(SEG[s + "H3"][1], float)
        for k, (dx, L) in enumerate(((-.3, .62), (0, .72), (.3, .62), (.1, -.42))): d = np.array([dx, 0, 1.0 if L > 0 else -1.0]); d /= np.linalg.norm(d); L = abs(L); tube("claws", [t, t + d * L * .5 + [0, .1, 0], t + d * L + [0, -.02, 0]], [.075, .066, .05], s + "H3", 60, res=.034); tube("claws", [t + d * L + [0, -.01, 0], t + d * (L + .2) + [0, .02, 0], t + d * (L + .36) + [0, -.09, 0]], [.055, .042, .006], s + "H3", 54, (.2, .17, .15), res=.024)
    # the head: long, and rather kind
    c = np.array(Hd["Head"]); M = R.from_euler("x", 7, degrees=True).as_matrix(); q_ = lambda p: c + M @ np.array(p, float); lo, hi = c + [-.75, -.75, -.6], c + [.75, 1.0, 2.05]
    f = uni(ell((0, .06, .1), (.36, .33, .46)), path([(0, .08, .35), (0, -.02, .95), (0, -.1, 1.55)], [.27, .2, .15]), mirror(path([(.3, -.06, .75), (.4, -.02, .3), (.3, .04, -.2)], [.06, .075, .07])), mirror(path([(.16, .26, .42), (.26, .27, .2), (.27, .2, -.05)], [.06, .07, .05])), ell((0, .06, 1.62), (.14, .11, .14)), k=.09)
    f = sub(f, mirror(ell((.27, .1, .3), (.15, .13, .16))), mirror(ell((.09, .08, 1.62), (.045, .05, .1))), mirror(ell((.2, -.02, .82), (.06, .08, .2))), ell((0, -.2, .6), (.17, .1, .85)), k=.03); g = sdf_n(f, .012, 9)
    add("skull", mesh(lambda p: g((p - c) @ M), lo, hi, .042, 2300), "Head")
    for i in range(9):
        for m in (1, -1): z = .62 + i * .125; x = .19 - i * .009; L = (.17 if i in (6, 7) else .11) + .02 * (i % 2); P = [q_((m * x, -.13 - i * .006, z)), q_((m * x * 1.02, -.15 - L * .6, z + .01)), q_((m * x, -.15 - L, z - .02))]; tube("skull", P, [.036, .026, .004], "Head", 34, (.88, .84, .74), res=.02)
    for m in (1, -1):
        tube("skull", [q_((m * .24, .24, -.06)), q_((m * .42, .5, -.4)), q_((m * .5, .62, -.95)), q_((m * .4, .82, -1.45))], [.12, .1, .07, .01], "Head", 230, (.3, .25, .2), res=.045); tube("skull", [q_((m * .34, .02, -.12)), q_((m * .54, .06, -.45)), q_((m * .6, .2, -.8))], [.075, .055, .008], "Head", 100, (.32, .27, .22), res=.036)
        q = q_((m * .26, .1, .3)); add("skull", mesh(sph(q, .075), q - .12, q + .12, .036, 90), "Head", (.3, 1, .7), "soul")
    j = uni(mirror(path([(.31, -.2, .1), (.27, -.38, .45), (.15, -.34, 1.1), (.06, -.3, 1.56)], [.07, .085, .07, .06])), cap((0, -.3, 1.52), (0, -.27, 1.62), .09), k=.06); add("skull", mesh(lambda p: j((p - c) @ M), lo - [0, .3, 0], hi, .042, 700), "Jaw")
    for i in range(8):
        for m in (1, -1): z = .7 + i * .118; x = .2 - i * .013; tube("skull", [q_((m * x, -.31, z)), q_((m * x, -.24 + .02 * (i % 2), z)), q_((m * x, -.17 + (.03 if i == 6 else 0), z - .01))], [.032, .022, .004], "Jaw", 32, (.88, .84, .74), res=.02)
    return out
def sdf_n(f, a, k): return noise(f, a, k)

def skins():
    """what she has for wings now. Each sheet is stretched between two of her bones, and torn along the back"""
    out = []; n, m = 13, 9
    for s, sg in (("L", 1), ("R", -1)):
        L = lambda *b: [np.array(SEG[s + x][i], float) for x in b for i in (0, 1)]
        f1, f2, f3 = L("F1", "G1"), L("F2", "G2"), L("F3", "G3"); arm = [np.array(SEG[s + "W2"][1], float), np.array(SEG[s + "W2"][0], float), np.array(SEG[s + "W1"][0], float)]; side = [np.array(SEG[s + "W2"][1], float)] + [np.array((sg * .45, 2.8, -.2)), np.array((sg * .4, 2.6, -2.2))]
        def at(P, t): P = [P[0]] + [P[i] for i in range(1, len(P)) if np.linalg.norm(P[i] - P[i - 1]) > 1e-6]; Q = np.cumsum([0] + [np.linalg.norm(b - a) for a, b in zip(P, P[1:])]); d = t * Q[-1]; k = min(max(np.searchsorted(Q, d) - 1, 0), len(P) - 2); u = (d - Q[k]) / (Q[k + 1] - Q[k]); return P[k] * (1 - u) + P[k + 1] * u, k
        def sheet(A, B, wa, wb, sag, n=n, m=m):
            V, UV, UV2, WT = [], [], [], []
            for i in range(n):
                t = i / (n - 1)
                for j_ in range(m):
                    u = j_ / (m - 1); a, ka = at(A, t); b, kb = at(B, t); p = a * (1 - u) + b * u; k = np.sin(u * np.pi); c_ = 1 - .2 * k * t * t; base = A[0] * (1 - u) + B[0] * u; p = base + (p - base) * c_ - np.array([0, sag * k * t, 0]); V.append(p); UV.append((p[0] * .21, p[2] * .21)); UV2.append((max(0.0, (t - .35) / .65) * (.72 + .28 * k), 0.0)); w = np.zeros(len(BN)); w[IX[wa[min(ka, len(wa) - 1)]]] += 1 - u; w[IX[wb[min(kb, len(wb) - 1)]]] += u; WT.append(w)
            v, t_ = np.array(V), K.quads(K.grid(n, m, False)); p = K.Piece(np.concatenate([v, v]), np.concatenate([t_, t_[:, ::-1] + len(v)]), np.array(WT + WT), "ghost", (.16, .5, .4)); p.uv = np.array(UV + UV); p.u2 = np.array(UV2 + UV2); p.skin = True; out.append(("wing" + s, p))
        sheet(f1, f2, [s + "F1", s + "G1"], [s + "F2", s + "G2"], .5); sheet(f2, f3, [s + "F2", s + "G2"], [s + "F3", s + "G3"], .45)
        root = [np.array(SEG[s + "W2"][1], float), np.array(SEG[s + "W2"][0], float), np.array(SEG[s + "W1"][0], float)]
        # from the last finger in to her side: across between the arm in front and nothing behind
        V, UV, UV2, WT = [], [], [], []; N, Mm = 15, 9
        for i in range(N):
            u = i / (N - 1); a, ka = at(root, u); e = np.array(SEG[s + "G3"][1], float) * (1 - u) + np.array((sg * .42, 2.55, -2.3)) * u; q = np.array(SEG[s + "G3"][0], float)
            for j_ in range(Mm):
                t = j_ / (Mm - 1); p = a * (1 - t) + e * t
                if u < .001: p = at(f3, t)[0]
                k = np.sin(u * np.pi); p = p + np.array([0, -.38 * k * np.sin(t * np.pi * .7), .75 * k * t * t]); V.append(p); UV.append((p[0] * .21, p[2] * .21)); UV2.append((max(0.0, (t - .35) / .65) * (.72 + .28 * k), 0.0)); w = np.zeros(len(BN)); arm_b = s + "W2" if ka == 0 else s + "W1"; back = 1 - u
                w[IX[arm_b]] += (1 - t) if u > .001 else 0; f_ = t if u > .001 else 1.0; w[IX[s + ("F3" if t < .5 else "G3")]] += f_ * back; w[IX["Root" if u > .6 else "Belly"]] += f_ * (1 - back); WT.append(w)
        v, t_ = np.array(V), K.quads(K.grid(N, Mm, False)); p = K.Piece(np.concatenate([v, v]), np.concatenate([t_, t_[:, ::-1] + len(v)]), np.array(WT + WT), "ghost", (.16, .5, .4)); p.uv = np.array(UV + UV); p.u2 = np.array(UV2 + UV2); p.skin = True; out.append(("wing" + s, p))
    return out

def clips():
    C = {}; s = np.sin; P2 = 2 * np.pi; cl = lambda x: float(np.clip(x, 0, 1)); ez = lambda t: t * t * (3 - 2 * t)
    def clip(n, T, f, fps=30):
        N = int(round(T * fps)) + 1; rot = np.zeros((N, len(BN), 4)); pos = np.zeros((N, 3))
        for i in range(N):
            t = i / fps; r, p = f(t, i / (N - 1)); pos[i] = HEADS[0] + p
            for k, b in enumerate(BN): rot[i, k] = R.from_euler("xyz", r.get(b, (0, 0, 0)), degrees=True).as_quat()
        for k in range(len(BN)):
            for i in range(1, N):
                if rot[i, k] @ rot[i - 1, k] < 0: rot[i, k] *= -1
        C[n] = (rot, pos, fps)
    def wings(r, up, out_=0.0, bend=0.0, tip=0.0, fold=0.0, twist=0.0):
        """up: how high the arm is lifted; bend: at the elbow and wrist; tip: how far the fingers trail; fold: nought is spread, one is put away"""
        for d, m in (("L", 1), ("R", -1)):
            F = fold; r[d + "W1"] = (twist, m * (58 * F + out_), m * (up + 34 * F)); r[d + "W2"] = (-twist * .5, m * -128 * F, m * (bend - 10 * F)); r[d + "F1"] = (0, m * (150 * F), m * (tip * .6)); r[d + "G1"] = (0, m * 6 * F, m * tip * .8); r[d + "F2"] = (0, m * 104 * F, m * tip * .55); r[d + "G2"] = (0, m * 14 * F, m * tip * .7); r[d + "F3"] = (0, m * 58 * F, m * tip * .5); r[d + "G3"] = (0, m * 10 * F, m * tip * .6)
    def tuck(r, a=1.0):
        for d in "LR": r[d + "H1"] = (62 * a, 0, 0); r[d + "H2"] = (-38 * a, 0, 0); r[d + "H3"] = (52 * a, 0, 0)
    def neck(r, x, y=0.0, head=0.0, jaw=0.0): r["N1"] = (x, y, 0); r["N2"] = (x * .8, y, 0); r["N3"] = (x * .5, y, 0); r["N4"] = (x * .2, y, 0); r["Head"] = (head, y * .5, 0); r["Jaw"] = (jaw, 0, 0)
    def tail(r, x, amp, ph, sway=0.0):
        for i in range(6): r["T%d" % (i + 1)] = (x * (1 - i * .1) + amp * s(ph - i * .7), sway * s(ph * .5 - i * .6), 0)
    def flap(amp, drop, fire):
        def f(t, u):
            r = {}; a = s(P2 * u); b = s(P2 * u - .9); wings(r, 14 + amp * a, 0, -.45 * amp * b * (1.25 if b > 0 else .6), -.42 * amp * s(P2 * u - 1.5), .10 * max(0, -np.cos(P2 * u)) if amp > 20 else 0, 7 * np.cos(P2 * u)); tuck(r)
            neck(r, (3 + 2.5 * a) if not fire else 10 + 2 * a, 0, -5 - 2 * a if not fire else 6 + 1.5 * s(t * 34), 5 if not fire else 34 + 3 * s(t * 41)); tail(r, 1.5, 4.5, P2 * u - 1.2); r["Chest"] = (-2 * a, 0, 0); r["Root"] = (3 * a, 0, 0); return r, np.array([0, -drop * a, 0])
        return f
    clip("fly", 1.2, flap(40, .5, False)); clip("fly_fire", 1.2, flap(36, .42, True)); clip("glide", 3.2, flap(3.2, .1, False)); clip("glide_fire", 3.2, flap(3.0, .08, True))
    def hov(fire):
        def f(t, u):
            r, p = flap(47, .62, fire)(t, u); a = s(P2 * u); r["Root"] = (-38 + 4 * a, 0, 0); r["LH1"] = r["RH1"] = (20 + 4 * a, 0, 0); r["LH2"] = r["RH2"] = (-24, 0, 0); r["LH3"] = r["RH3"] = (30, 0, 0); neck(r, 15, 0, 14 if not fire else 24 + 1.5 * s(t * 34), 6 if not fire else 34 + 3 * s(t * 41)); tail(r, 9, 6, P2 * u - 1.2); return r, p
        return f
    clip("hover", 1.05, hov(False)); clip("hover_fire", 1.05, hov(True))
    def dive(t, u): r = {}; wings(r, 6 + 1.5 * s(P2 * u * 3), 24, -6, -4 + 2 * s(P2 * u * 4), .44); tuck(r, 1.15); neck(r, -2, 0, 2, 3 + 2 * s(P2 * u * 5)); tail(r, -1, 2.2, P2 * u * 2); return r, np.zeros(3)
    clip("dive", 1.6, dive)
    SIT = lambda r, b: (wings(r, 10 + 2 * b, 0, 0, 0, .96), r.update({"LH1": (-6 - 2 * b, 0, 4), "RH1": (-6 - 2 * b, 0, -4), "LH2": (10 + 3 * b, 0, 0), "RH2": (10 + 3 * b, 0, 0), "LH3": (-2, 0, 0), "RH3": (-2, 0, 0)}))
    def idle(t, u): r = {}; b = s(P2 * u); SIT(r, b); neck(r, -13 + 2 * b, 7 * s(P2 * u - .4), 24 + 3 * b, 4 + 3 * max(0, s(P2 * u * 2))); tail(r, 4, 2.5, P2 * u, 7); r["T1"] = (13, 5 * s(P2 * u), 0); r["Belly"] = (1.2 * b, 0, 0); return r, np.array([0, -.03 * b - .05, 0])
    clip("idle", 5.0, idle)
    def roar(t, u): r = {}; a = ez(cl(t / .7)) * (1 - ez(cl((t - 2.3) / .7))); SIT(r, 0); o = ez(cl(t / .9)) * (1 - ez(cl((t - 2.2) / .8))); w = {}; wings(w, 10 + 32 * o, 0, -14 * o, 12 * o, .96 * (1 - o)); r.update(w); neck(r, -13 - 9 * a, 9 * s(t * 5) * a, 24 - 30 * a, 4 + 32 * a + 3 * a * s(t * 39)); tail(r, 4 + 3 * a, 3, t * 5, 9 * a); r["T1"] = (13, 0, 0); r["Root"] = (-13 * a, 0, 0); return r, np.array([0, .16 * a, 0])
    clip("roar", 3.0, roar)
    def rise(t, u):
        """she comes together where they laid her, and then she stands up"""
        a = 1 - ez(cl((t - 1.6) / 2.6)); r, p = idle(0, 0); q = lambda k: s(t * 31 + k * 2.1) * 3.5 * (1 if t < 3.4 else max(0, 1 - (t - 3.4) * 2)) * cl(t / .5); w = {}; o = 1 - a; wings(w, -14 * a + 10 + 26 * s(np.pi * cl((t - 3.4) / 2.4)), 0, 0, 0, .12 * a + .96 * o * (1 - s(np.pi * cl((t - 3.4) / 2.4)) * .95)); r.update(w); neck(r, 13 * a - 13 * o, 6 * a, -6 * a + 24 * o, 5 + 24 * s(np.pi * cl((t - 3.8) / 1.8))); tail(r, 4 * o, 2, t * 2, 9); r["T1"] = (13 * o - 7 * a, 0, 0)
        for d, m in (("L", 1), ("R", -1)): r[d + "H1"] = (-6 - 62 * a, 0, m * (4 + 24 * a)); r[d + "H2"] = (10 + 74 * a, 0, 0); r[d + "H3"] = (-2 - 30 * a, 0, 0)
        for k, b in enumerate(BN): v = r.get(b, (0, 0, 0)); r[b] = (v[0] + q(k) * .6, v[1] + q(k + 1) * .6, v[2] + q(k + 2) * .4)
        return r, np.array([0, -1.32 * a - .05, 0])
    clip("rise", 6.0, rise)
    def land(t, u): a = 1 - ez(cl(t / 1.1)); r, p = idle(0, 0); w = {}; wings(w, 30 * a + 10, 0, -12 * a, 14 * a, .96 * ez(cl((t - .35) / .75))); r.update(w); b = s(np.pi * cl((t - .1) / .8)); r["LH1"] = (-6 - 22 * b, 0, 4); r["RH1"] = (-6 - 22 * b, 0, -4); r["LH2"] = r["RH2"] = (10 + 34 * b, 0, 0); r["LH3"] = r["RH3"] = (-2 - 14 * b, 0, 0); r["Root"] = (-26 * a, 0, 0); return r, np.array([0, -.42 * b - .05, 0])
    clip("land", 1.2, land); return C
H.clips = clips

def export(ps, path):
    """as the hound's, with a second set of numbers on the wings to say where they are torn"""
    from glb import GLB
    g = GLB(); ids = g.skeleton(BN, PR, HEADS); solid = [p for p in ps if not getattr(p, "skin", False)]; o = 0; Ts = []
    for p in solid: Ts.append(p.t + o); o += len(p.v)
    A = H.ao(np.concatenate([p.v for p in solid]), np.concatenate(Ts), 18, .9); o = 0; by = {}; tris = 0
    for p in solid: p.A = A[o:o + len(p.v)]; o += len(p.v)
    for p in ps:
        if getattr(p, "skin", False): p.A = np.ones(len(p.v))
        by.setdefault(p.mat, []).append(p)
    pr = []
    for m, q in by.items():
        D = {k: [] for k in ("pos", "nrm", "uv", "uv2", "col", "joints", "weights", "idx")}; o = 0
        for p in q:
            n = K.normals(p.v, p.t); uv = p.uv
            if uv is None: n, uv = K.laid(p, n, .62)
            j = np.argsort(-p.w, 1)[:, :4]; w = np.take_along_axis(p.w, j, 1); w = w / w.sum(1, keepdims=True); D["pos"].append(p.v); D["nrm"].append(n); D["uv"].append(uv); D["uv2"].append(getattr(p, "u2", np.zeros((len(n), 2)))); D["col"].append(np.concatenate([p.c, p.A[:, None]], 1)); D["joints"].append(j); D["weights"].append(w); D["idx"].append(p.t + o); o += len(n); tris += len(p.t)
        pr.append({**{k: np.concatenate(x) for k, x in D.items()}, "mat": g.material(m)})
    me = g.mesh("Body", pr, 0); root = g.node(name="Armature", children=[ids[0], me])
    for n, (r, p, fps) in clips().items(): g.animation(n, fps, r, p)
    g.save(f"{path}/wyrm.glb", [root]); return tris
if __name__ == "__main__":
    B = body(); S = skins(); ps = [p for _, p in B + S]; print("triangles", export(ps, sys.argv[1]))
    import pickle; pickle.dump([(k, p.v, p.t, p.mat, p.c) for k, p in B], open("" + sys.argv[1] + "/../../../build/wyrm_parts.pkl", "wb"))
    if len(sys.argv) > 2: import rast; rast.render([(p.v, p.t, p.c) for p in ps], sys.argv[2], ((1.2, .25), (.2, .35), (0.0, 1.45)), 700, (0, 2.6, -1), 22.0)

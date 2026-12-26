"""Mocap retargeting and authored animation. All rotations are world-aligned (rest = identity)."""
import re
import numpy as np
from scipy.spatial.transform import Rotation as R, Slerp
import mhbody as mh

NAMES = mh.rig()[1]
PAR = mh.parents()
IX = {n: i for i, n in enumerate(NAMES)}
BODY = mh.body()
H, T = mh.joints(BODY)
MOCAP = "/opt/mocap"
FPS = 30


def unit(v):
    v = np.asarray(v, float)
    return v / max(np.linalg.norm(v), 1e-9)


def align(a, b):
    a, b = unit(a), unit(b)
    c = np.cross(a, b); d = a @ b
    if d < -0.99999:
        return R.from_rotvec(np.pi * unit(np.cross(a, [0.3, 1, 0.2])))
    n = np.linalg.norm(c)
    return R.identity() if n < 1e-9 else R.from_rotvec(c / n * np.arctan2(n, d))


def frame(x, y):
    x = unit(x); y = unit(np.asarray(y, float) - x * (x @ np.asarray(y, float)))
    return R.from_matrix(np.stack([x, y, np.cross(x, y)], 1))


# --------------------------------------------------------------- mocap
def load_bvh(path):
    txt = open(path).read()
    head, mot = txt.split("MOTION")
    names, par, off, stack = [], [], [], []
    end = False
    ends = {}
    for l in head.splitlines():
        p = l.split()
        if not p:
            continue
        if p[0] in ("ROOT", "JOINT"):
            names.append(p[1]); par.append(stack[-1] if stack else -1); cur = len(names) - 1; end = False
            off.append(None)
        elif p[0] == "End":
            end = True
        elif p[0] == "{":
            stack.append(-9 if end else cur)
        elif p[0] == "}":
            stack.pop(); end = False
        elif p[0] == "OFFSET":
            o = np.array([float(x) for x in p[1:4]])
            if end:
                ends[cur] = o
            else:
                off[cur] = o
    rows = mot.strip().splitlines()[2:]
    data = np.array([[float(x) for x in r.split()] for r in rows if r.strip()])
    pos = data[:, :3]
    ang = data[:, 3:].reshape(len(data), -1, 3)
    return names, par, np.array(off), ends, pos, ang


def bone_dir_mh(n):
    kids = {"Spine1": "Neck", "LeftHand": "LeftFingerBase", "RightHand": "RightFingerBase"}
    i = IX[n]
    return T[i] - H[i]


def retarget(clip, start=0, stop=None):
    names, par, off, ends, pos, ang = load_bvh(f"{MOCAP}/{clip}.bvh")
    pos, ang = pos[1:][start:stop][::4], ang[1:][start:stop][::4]
    F = len(pos)
    W = {}
    for i, n in enumerate(names):
        loc = R.from_euler("ZYX", ang[:, i], degrees=True)
        W[i] = loc if par[i] < 0 else W[par[i]] * loc
    kids = {}
    for i, p in enumerate(par):
        kids.setdefault(p, []).append(i)
    ni = {n: i for i, n in enumerate(names)}
    leg_b = sum(np.linalg.norm(off[ni[k]]) for k in ("LeftLeg", "LeftFoot"))
    leg_m = np.linalg.norm(H[IX["LeftLeg"]] - H[IX["LeftUpLeg"]]) + np.linalg.norm(H[IX["LeftFoot"]] - H[IX["LeftLeg"]])
    wr = np.zeros((F, len(NAMES), 4))
    main = {"LeftUpLeg": "LeftLeg", "LeftLeg": "LeftFoot", "RightUpLeg": "RightLeg", "RightLeg": "RightFoot",
            "LeftArm": "LeftForeArm", "LeftForeArm": "LeftHand", "RightArm": "RightForeArm", "RightForeArm": "RightHand"}
    for i, n in enumerate(NAMES):
        if n not in ni:
            wr[:, i] = wr[:, PAR[i]]; continue
        b = ni[n]
        if n in main:
            C = align(H[IX[main[n]]] - H[i], off[ni[main[n]]])
        elif n in ("LeftHand", "RightHand", "LeftFingerBase", "RightFingerBase", "LeftHandFinger1", "RightHandFinger1", "LThumb", "RThumb"):
            s = "Left" if n[0] == "L" else "Right"
            C = align(H[IX[s + "Hand"]] - H[IX[s + "ForeArm"]], off[ni[s + "Hand"]])
            b = ni[s + "Hand"]
            if not n.endswith("Hand"):  # nobody walks about with their fingers straight
                d_, t_ = GRIP[n[0]]; g = np.radians((62 if s == "Right" else 48) * {"e": 1, "1": 2, "b": .3}[n[-1]]); C = C * R.from_rotvec(t_ * g * (1 if s == "Right" else -1))
        else:
            C = R.identity()
        wr[:, i] = (W[b] * C).as_quat()
    return wr, pos * leg_m / leg_b


def heading(wr):
    f = R.from_quat(wr[:, 0]).apply([0, 0, 1])
    m = f.mean(0); return np.arctan2(m[0], m[2])


def turn(wr, pos, yaw):
    q = R.from_euler("y", yaw)
    F, B = wr.shape[:2]
    w = (q * R.from_quat(wr.reshape(-1, 4))).as_quat().reshape(F, B, 4)
    return w, q.apply(pos)


def to_local(wr):
    F, B = wr.shape[:2]
    out = np.zeros_like(wr)
    for i in range(B):
        w = R.from_quat(wr[:, i])
        out[:, i] = (w if PAR[i] < 0 else R.from_quat(wr[:, PAR[i]]).inv() * w).as_quat()
    for b in range(B):
        for f in range(1, F):
            if out[f, b] @ out[f - 1, b] < 0:
                out[f, b] *= -1
    return out


def fk(loc, pos):
    """world positions of heads and tails for one frame of local rotations"""
    P = np.zeros((len(NAMES), 3)); W = [None] * len(NAMES); Tt = np.zeros((len(NAMES), 3))
    for i, p in enumerate(PAR):
        q = R.from_quat(loc[i])
        if p < 0:
            W[i] = q; P[i] = pos
        else:
            W[i] = W[p] * q; P[i] = P[p] + W[p].apply(H[i] - H[p])
        Tt[i] = P[i] + W[i].apply(T[i] - H[i])
    return P, Tt, W


def ground(loc, pos, pct=8):
    """shift vertically so the lowest foot touches y=0"""
    lows = []
    for f in range(0, len(loc), max(1, len(loc) // 40)):
        P, Tt, _ = fk(loc[f], pos[f])
        lows.append(min(P[:, 1].min(), Tt[:, 1].min()))
    pos = pos.copy(); pos[:, 1] -= np.percentile(lows, pct) - 0.02
    return pos


def slerp_seq(a, b, w):
    out = np.zeros_like(a)
    for i in range(a.shape[0]):
        qb = b[i] if a[i] @ b[i] >= 0 else -b[i]
        q = a[i] * (1 - w) + qb * w
        out[i] = q / np.linalg.norm(q)
    return out


def loop_clip(clip, lo, hi, start=0, stop=None, inplace=True, blend=5, face=True):
    """Finds the best loop between lo and hi seconds long, removes travel, returns clip and speed."""
    wr, pos = retarget(clip, start, stop)
    loc = to_local(wr)
    F = len(loc); lo, hi = int(lo * FPS), int(hi * FPS)
    key = [IX[k] for k in ("LeftUpLeg", "RightUpLeg", "LeftLeg", "RightLeg", "LeftArm", "RightArm", "Spine", "LeftForeArm", "RightForeArm")]
    best = (1e9, 0, lo)
    for i in range(3, F - lo - 3, 2):
        for n in range(lo, min(hi, F - i - 3), 1):
            d = 0
            for o in (-2, 0, 2):
                d += (1 - np.abs((loc[i + o, key] * loc[i + n + o, key]).sum(1))).sum()
            if d < best[0]:
                best = (d, i, n)
    _, i, n = best
    seg, sp = loc[i:i + n + 1].copy(), pos[i:i + n + 1].copy()
    for k in range(blend):
        w = (k + 1) / (blend + 1)
        seg[n - blend + 1 + k] = slerp_seq(seg[n - blend + 1 + k], loc[i - blend + 1 + k] if i - blend + 1 + k >= 0 else loc[i], w)
    seg[-1] = seg[0]
    dv = sp[-1] - sp[0]; speed = np.hypot(dv[0], dv[2]) / (n / FPS)
    if inplace:
        t = np.linspace(0, 1, len(sp))[:, None]
        sp = sp - dv * t
        sp[:, [0, 2]] -= sp[:, [0, 2]].mean(0)
        sp[:, [0, 2]] *= 0.6
    yaw = np.arctan2(dv[0], dv[2]) if speed > 0.25 else heading(wr[i:i + n])
    root = (R.from_euler("y", -yaw) * R.from_quat(seg[:, 0])).as_quat(); seg[:, 0] = root
    sp = R.from_euler("y", -yaw).apply(sp)
    return seg, ground(seg, sp), speed


def cut_clip(clip, a, b, rate=1.0, travel=0.0, faceat=0.0):
    wr, pos = retarget(clip, int(a * 120), int(b * 120))
    loc = to_local(wr)
    k = max(0, int(faceat * (len(loc) - 1)))
    yaw = heading(wr[k:k + 3])
    loc[:, 0] = (R.from_euler("y", -yaw) * R.from_quat(loc[:, 0])).as_quat()
    pos = R.from_euler("y", -yaw).apply(pos - pos[0] * [1, 0, 1])
    pos[:, [0, 2]] *= travel
    if rate != 1.0:
        n = max(2, int(len(loc) / rate)); s = np.linspace(0, len(loc) - 1, n)
        lo = np.floor(s).astype(int); hi = np.minimum(lo + 1, len(loc) - 1); w = s - lo
        loc = np.stack([slerp_seq(loc[lo[j]], loc[hi[j]], w[j]) for j in range(n)])
        pos = pos[lo] * (1 - w[:, None]) + pos[hi] * w[:, None]
    return loc, ground(loc, pos)


# --------------------------------------------------------------- authored
def _grip(side):
    q = mh.hand(BODY, side); return q["d"], q["t"]


GRIP = {k: _grip(k) for k in "LR"}
HIP_Y = H[0][1]
STAND = dict(hips=(0, -0.02, 0), hipr=(0, 0, 0), spine=(2, 0, 0), head=(0, 0, 0),
             RA=(-0.35, -1, 0.02), RF=(-0.22, -1, 0.3), LA=(0.35, -1, 0.02), LF=(0.22, -1, 0.3),
             RL=(-0.12, 0.0, 0), LL=(0.12, 0.0, 0), grip=(35, 35), foot=(8, 8), pitch=(0, 0))


def P(base=None, **k):
    d = dict(base or STAND); d.update(k); return d


def eul(e):
    """pitch forward+, yaw left+, roll to the right+"""
    return R.from_euler("YXZ", [e[1], e[0], e[2]], degrees=True)


def solve(p):
    """pose spec -> world rotations and hip position"""
    W = [R.identity()] * len(NAMES)
    hr = eul(p["hipr"]); W[0] = hr
    hip = np.array([0, HIP_Y, H[0][2]]) + p["hips"]
    s = np.array(p["spine"], float)
    b = hr
    for n in ("LowerBack", "Spine", "Spine1"):
        b = b * eul(s / 3); W[IX[n]] = b
    chest = b
    h = np.array(p["head"], float)
    for n in ("Neck", "Neck1", "Head"):
        b = b * eul(h / 3); W[IX[n]] = b
    for sd, s_ in (("R", "Right"), ("L", "Left")):
        ua, fa, ha = IX[s_ + "Arm"], IX[s_ + "ForeArm"], IX[s_ + "Hand"]
        u0, f0 = H[fa] - H[ua], H[ha] - H[fa]
        u = unit(p[sd + "A"]); f = unit(p[sd + "F"])
        if np.linalg.norm(np.cross(u, f)) < 0.08:
            f = unit(f + np.array([0.0, 0.05, 0.12]))
        hg0, hg = np.cross(u0, f0), np.cross(u, f)
        lift = np.clip(u[1], -0.2, 1.0) * 14
        sh = chest * R.from_euler("z", lift if sd == "L" else -lift, degrees=True)
        W[IX[s_ + "Shoulder"]] = sh
        W[ua] = chest * frame(u, hg) * frame(u0, hg0).inv()
        W[fa] = chest * frame(f, hg) * frame(f0, hg0).inv()
        fr, tr = GRIP[sd]
        if p.get(sd + "W") is not None:
            t = unit(p[sd + "W"]); fd = f - t * (f @ t)
            if np.linalg.norm(fd) < 0.2:
                fd = fd + np.array([0, -0.3, 0.3])
            W[ha] = chest * frame(t, fd) * frame(tr, fr).inv()
        elif p.get(sd + "H") is not None:
            W[ha] = chest * align(R.from_matrix((frame(f, hg) * frame(f0, hg0).inv()).as_matrix()).apply(fr), p[sd + "H"]) * (frame(f, hg) * frame(f0, hg0).inv())
        else:
            W[ha] = W[fa]
        c = p["grip"][0 if sd == "R" else 1]
        ax = np.cross(fr, tr) if sd == "R" else -np.cross(fr, tr)
        ax = np.cross(ax, fr)
        q = W[ha] * R.from_rotvec(np.radians(c) * unit(ax))
        W[IX[s_ + "FingerBase"]] = q
        W[IX[s_ + "HandFinger1"]] = q * R.from_rotvec(np.radians(c) * unit(ax))
        W[IX[sd + "Thumb"]] = W[ha] * R.from_rotvec(np.radians(c * 0.55) * fr * (1 if sd == "R" else -1)) * R.from_rotvec(np.radians(c * 0.3) * unit(ax))
        # legs
        ul, ll, ft = IX[s_ + "UpLeg"], IX[s_ + "Leg"], IX[s_ + "Foot"]
        W[IX[sd + "HipJoint"]] = hr
        root = hip + hr.apply(H[ul] - H[0])
        x, z, y = p[sd + "L"]
        goal = np.array([x, H[ft][1] + y, z + H[ft][2]])
        l1, l2 = np.linalg.norm(H[ll] - H[ul]), np.linalg.norm(H[ft] - H[ll])
        d = goal - root; L = min(np.linalg.norm(d), (l1 + l2) * 0.999); d = unit(d)
        a = np.arccos(np.clip((l1 * l1 + L * L - l2 * l2) / (2 * l1 * L), -1, 1))
        out = np.array([0.18 if sd == "L" else -0.18, 0, 1.0])
        kn = p.get(sd + "K"); out = np.array(kn, float) if kn is not None else hr.apply(out)
        side = unit(np.cross(d, out)); fwd = np.cross(side, d)
        knee = root + (d * np.cos(a) + fwd * np.sin(a)) * l1
        W[ul] = frame(knee - root, side) * frame(H[ll] - H[ul], [-1, 0, 0]).inv()
        W[ll] = frame(root + d * L - knee, side) * frame(H[ft] - H[ll], [-1, 0, 0]).inv()
        fo = p["foot"][0 if sd == "R" else 1]; pi = p["pitch"][0 if sd == "R" else 1]
        W[ft] = R.from_euler("YX", [fo * (1 if sd == "L" else -1) + p["hipr"][1] * 0.5, pi], degrees=True)
        W[IX[s_ + "ToeBase"]] = W[ft]
    loc = np.array([(W[i] if PAR[i] < 0 else W[PAR[i]].inv() * W[i]).as_quat() for i in range(len(NAMES))])
    return loc, hip


EASE = {"lin": lambda t: t, "io": lambda t: t * t * (3 - 2 * t), "in": lambda t: t * t * t, "out": lambda t: 1 - (1 - t) ** 3,
        "snap": lambda t: 1 - (1 - t) ** 5}


def keys(ks, noise=0.0, seed=1):
    """ks: [(time, pose, ease-into-this-key)]"""
    sol = [(k[0], *solve(k[1]), k[2] if len(k) > 2 else "io") for k in ks]
    n = int(round(sol[-1][0] * FPS)) + 1
    loc = np.zeros((n, len(NAMES), 4)); pos = np.zeros((n, 3))
    for f in range(n):
        t = f / FPS
        j = 0
        while j < len(sol) - 2 and t > sol[j + 1][0]:
            j += 1
        a, b = sol[j], sol[j + 1]
        w = EASE[b[3]](np.clip((t - a[0]) / max(b[0] - a[0], 1e-6), 0, 1))
        loc[f] = slerp_seq(a[1], b[1], w); pos[f] = a[2] * (1 - w) + b[2] * w
    if noise:
        r = np.random.default_rng(seed); tt = np.arange(n) / max(n - 1, 1) * 2 * np.pi
        for b in ("Spine", "Spine1", "Head", "RightArm", "LeftArm", "Neck"):
            e = np.stack([sum(np.sin(tt * k + r.uniform(0, 6.28)) * r.normal() for k in (1, 2, 3)) for _ in range(3)], 1) * noise
            loc[:, IX[b]] = (R.from_quat(loc[:, IX[b]]) * R.from_euler("xyz", e, degrees=True)).as_quat()
    for b in range(len(NAMES)):
        for f in range(1, n):
            if loc[f, b] @ loc[f - 1, b] < 0:
                loc[f, b] *= -1
    return loc, pos

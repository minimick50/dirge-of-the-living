"""Builds human bodies from the CC0 MakeHuman/MPFB base mesh. Y up, facing +Z, metres."""
import gzip, json, os
from functools import lru_cache
import numpy as np

DATA = os.environ.get("MPFB_DATA", "/opt/src/mpfb2/src/mpfb/data")


@lru_cache(None)
def base():
    verts, uvs, faces, fuv, groups = [], [], [], [], {}
    cur = None
    for line in open(f"{DATA}/3dobjs/base.obj"):
        p = line.split()
        if not p:
            continue
        if p[0] == "v":
            verts.append([float(x) for x in p[1:4]])
        elif p[0] == "vt":
            uvs.append([float(x) for x in p[1:3]])
        elif p[0] == "g":
            cur = p[1]
            groups.setdefault(cur, [])
        elif p[0] == "f":
            idx = [tuple(int(a) if a else 0 for a in q.split("/")[:2]) for q in p[1:]]
            groups[cur].append(len(faces))
            f = [i[0] - 1 for i in idx]
            u = [i[1] - 1 if len(i) > 1 else 0 for i in idx]
            if len(f) == 3:
                f.append(f[2]); u.append(u[2])
            faces.append(f); fuv.append(u)
    return (np.array(verts), np.array(uvs), np.array(faces), np.array(fuv),
            {k: np.array(v) for k, v in groups.items()})


@lru_cache(None)
def target(path):
    p = f"{DATA}/targets/{path}.target.gz"
    if not os.path.exists(p):
        raise FileNotFoundError(p)
    rows = [l.split() for l in gzip.open(p, "rt") if l.strip() and not l.startswith("#")]
    if not rows:
        return np.zeros(0, int), np.zeros((0, 3))
    return (np.array([int(r[0]) for r in rows]),
            np.array([[float(x) for x in r[1:4]] for r in rows]))


def blend(v, lo, mid, hi):
    if v < 0.5:
        return {lo: 1 - v * 2, mid: v * 2}
    return {mid: 1 - (v - 0.5) * 2, hi: (v - 0.5) * 2}


def body(gender=1.0, age=0.5, muscle=0.6, weight=0.5, height=0.5, race="caucasian", extra=None, child=0.0):
    """gender 0 female..1 male; age .5 young..1 old. Returns vertices in metres, feet on y=0."""
    v = base()[0].copy()

    def add(path, w):
        if abs(w) < 1e-4:
            return
        try:
            i, d = target(path)
        except FileNotFoundError:
            return
        v[i] += d * w
    g = {"female": 1 - gender, "male": gender}
    a = {"young": (1 - max(0, (age - 0.5) * 2)) * (1 - child), "old": max(0, (age - 0.5) * 2)}
    if child: a["child"] = child
    m = blend(muscle, "minmuscle", "averagemuscle", "maxmuscle")
    w = blend(weight, "minweight", "averageweight", "maxweight")
    for gk, gw in g.items():
        for ak, aw in a.items():
            add(f"macrodetails/{race}-{gk}-{ak}", gw * aw)
            for mk, mw in m.items():
                for wk, ww in w.items():
                    k = gw * aw * mw * ww
                    add(f"macrodetails/universal-{gk}-{ak}-{mk}-{wk}", k)
                    if height > 0.5:
                        add(f"macrodetails/height/{gk}-{ak}-{mk}-{wk}-maxheight", k * (height - 0.5) * 2)
                    else:
                        add(f"macrodetails/height/{gk}-{ak}-{mk}-{wk}-minheight", k * (0.5 - height) * 2)
    for k, w_ in (extra or {}).items():
        add(k, w_)
    v *= 0.1
    bf = base()[2][base()[4]["body"]]
    v[:, 1] -= v[np.unique(bf)][:, 1].min()
    return v


@lru_cache(None)
def rig():
    r = json.load(open(f"{DATA}/rigs/standard/rig.cmu_mb.json"))
    r = r.get("bones", r)
    names, order = [], []
    def rec(p):
        for n in sorted(r):
            if r[n]["parent"] == p:
                order.append(n); rec(n)
    rec("")
    return r, order


@lru_cache(None)
def hand_verts(side):
    """vertices of the palm and fingers, and of the thumb, on the body itself"""
    W = raw_weights(); order = rig()[1]; S = "Left" if side == "L" else "Right"; own = np.zeros(len(W), bool); own[np.unique(base()[2][base()[4]["body"]])] = True
    f = W[:, [order.index(S + k) for k in ("Hand", "FingerBase", "HandFinger1")]].sum(1); t = W[:, order.index(side + "Thumb")]
    return np.where(own & (f > .5))[0], np.where(own & (t > .6))[0]


def hand(v, side):
    """how a hand lies: fingers d, thumb side t, palm p, then wrist, knuckles, middle joints, tips, root of the thumb"""
    r, _ = rig(); S = "Left" if side == "L" else "Right"; spec = r[S + "Hand"]["head"]; sg = -1 if side == "L" else 1
    f, th = hand_verts(side); wr = v[np.unique(base()[2][base()[4][spec["cube_name"]]])].mean(0) if spec["strategy"] == "CUBE" else v[spec["vertex_indices"]].mean(0) if spec["strategy"] == "MEAN" else v[spec["vertex_index"]]
    P = v[f] - wr; far = np.linalg.norm(P, axis=1); Q = P[far > np.quantile(far, .35)]; n = np.linalg.svd(Q - Q.mean(0), full_matrices=False)[2][2]; p = n * np.sign(n[0] * sg)
    d = P[far > np.quantile(far, .9)].mean(0); d -= p * (d @ p); d /= np.linalg.norm(d); t = np.cross(d, p) * sg
    s = P @ d; L = np.quantile(s, .995)
    def at(k): m = P[np.abs(s - k * L) < .035 * L]; return wr + d * k * L + t * ((m @ t).min() + (m @ t).max()) / 2 + p * ((m @ p).min() + (m @ p).max()) / 2
    q = v[th] - wr; root = wr + q[np.linalg.norm(q, axis=1) < np.quantile(np.linalg.norm(q, axis=1), .12)].mean(0)
    return dict(d=d, t=t, p=p, wrist=wr, knuckle=at(.52), mid=at(.75), tip=wr + d * L + (at(.75) - wr) @ t * t, thumb=root, thumbtip=v[th][np.argmax(np.linalg.norm(q, axis=1))], L=L)


@lru_cache(None)
def weights():
    """the hand bones are given back to the parts of the hand that they ought to move"""
    W = raw_weights().copy(); order = rig()[1]; v = body(1, .5, .5, .5, .5)
    for side, S in (("L", "Left"), ("R", "Right")):
        h = hand(v, side); I = [order.index(S + k) for k in ("Hand", "FingerBase", "HandFinger1")]; w = W[:, I].sum(1); s = (v - h["wrist"]) @ h["d"]
        ss = lambda a, b: (lambda x: x * x * (3 - 2 * x))(np.clip((s - a) / (b - a), 0, 1)); L = h["L"]; a = ss(.47 * L, .57 * L); b = ss(.71 * L, .79 * L)
        W[:, I[0]] = w * (1 - a); W[:, I[1]] = w * a * (1 - b); W[:, I[2]] = w * a * b
    return W


@lru_cache(None)
def raw_weights():
    w = json.load(open(f"{DATA}/rigs/standard/weights.cmu_mb.json"))["weights"]
    order = rig()[1]
    W = np.zeros((len(base()[0]), len(order)))
    for bi, b in enumerate(order):
        for i, x in w.get(b, []):
            W[i, bi] = x
    s = W.sum(1, keepdims=True)
    return np.where(s > 0, W / np.maximum(s, 1e-9), 0)


def joints(v):
    """head and tail of each bone for a given body."""
    r, order = rig()
    groups = base()[4]; faces = base()[2]
    def pos(spec):
        if spec["strategy"] == "CUBE":
            f = faces[groups[spec["cube_name"]]]
            return v[np.unique(f)].mean(0)
        if spec["strategy"] == "MEAN":
            return v[spec["vertex_indices"]].mean(0)
        if spec["strategy"] == "VERTEX":
            return v[spec["vertex_index"]]
        raise ValueError(spec)
    hd, tl = np.array([pos(r[b]["head"]) for b in order]), np.array([pos(r[b]["tail"]) for b in order])
    for side, S in (("L", "Left"), ("R", "Right")):
        q = hand(v, side); i, j, k = order.index(S + "FingerBase"), order.index(S + "HandFinger1"), order.index(side + "Thumb")
        hd[i], tl[i], hd[j], tl[j], hd[k], tl[k] = q["knuckle"], q["mid"], q["mid"], q["tip"], q["thumb"], q["thumbtip"]
    return hd, tl


def parents():
    r, order = rig()
    return [order.index(r[b]["parent"]) if r[b]["parent"] else -1 for b in order]


def group_faces(*names):
    g = base()[4]
    return np.concatenate([g[n] for n in names])

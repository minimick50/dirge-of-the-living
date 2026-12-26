"""Terrain, roads, settlements, forests, camps. Everything the engine needs to build the world."""
import json, sys
import numpy as np
from scipy.ndimage import gaussian_filter, zoom
from scipy.spatial import cKDTree
from PIL import Image
from mountains import ranges
OUT = sys.argv[1]
W, N = 1280.0, 1025
CELL = W / (N - 1); ax = np.linspace(-W / 2, W / 2, N); X, Z = np.meshgrid(ax, ax); RAD = np.hypot(X, Z); ANG = np.degrees(np.arctan2(Z, X)) % 360
RN = np.random.default_rng(11)
FOOT = json.load(open(OUT + "/../assets/footprints.json"))


def noise(beta, lo, hi, seed, n=N):
    r = np.random.default_rng(seed); f = np.hypot(*np.meshgrid(np.fft.fftfreq(n) * n, np.fft.fftfreq(n) * n)); a = np.where((f >= lo) & (f <= hi), np.maximum(f, 1e-9) ** (-beta / 2), 0); x = np.fft.ifft2(np.fft.fft2(r.normal(size=(n, n))) * a).real; return x / x.std()
def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def pol(r, a): return np.array([np.cos(np.radians(a)) * r, np.sin(np.radians(a)) * r])
def adiff(a, b): return (a - b + 180) % 360 - 180

R = [dict(id=0, name="Gravemoor", ang=90, base=10, amp=3.0, lv=[1, 5]), dict(id=1, name="Harrowfield", ang=150, base=13, amp=2.6, lv=[5, 10]), dict(id=2, name="Blackpine Reach", ang=210, base=24, amp=7, lv=[10, 15]),
     dict(id=3, name="Frostspire", ang=270, base=62, amp=10, lv=[15, 20]), dict(id=4, name="Dawnhold", ang=330, base=26, amp=4, lv=[20, 25]), dict(id=5, name="The Ashfields", ang=30, base=12, amp=5, lv=[12, 18])]
wn = noise(3.0, 2, 24, 1); ANGW = ANG + wn * 1.6 * ss(14, 60, np.abs(RAD - 400))
wts = np.stack([np.clip(1.5 - np.abs(adiff(ANGW, r["ang"])) / 24, 0, 1) for r in R]); wts = wts ** 1.5; wts /= np.maximum(wts.sum(0), 1e-6); REG = wts.argmax(0)
big, mid, fine = noise(3.2, 3, 26, 2), noise(2.6, 14, 90, 3), noise(2.0, 60, 400, 4)
H = sum(w * (r["base"] + r["amp"] * (big * .7 + mid * .4)) for w, r in zip(wts, R)) + fine * .12
# Frostspire climbs outwards, Dawnhold sits on a hill
H += wts[3] * ss(230, 560, RAD) * 46
C5 = pol(425, 335); dc = np.hypot(X - C5[0], Z - C5[1]); H += wts[4] * 24 * ss(230, 105, dc)
# lake
sr = RAD + noise(2.8, 3, 40, 5) * 9; shore = ss(158, 235, sr); H = -14 + (H + 14) * shore ** .8 + 0 * H; H = np.where(sr < 120, np.minimum(H, -9), H)
# ridges between regions
WARDS = [dict(id="w1", a=120, r=400, to=1, frm=0, level=5), dict(id="w2", a=180, r=400, to=2, frm=1, level=10), dict(id="w3", a=240, r=400, to=3, frm=2, level=15), dict(id="w4", a=300, r=400, to=4, frm=3, level=20), dict(id="w6", a=60, r=400, to=5, frm=0, level=12)]
rn = noise(2.2, 10, 160, 6); RID = np.zeros_like(H)
for b in range(0, 360, 60):
    d = RAD * np.sin(np.radians(np.clip(np.abs(adiff(ANGW, b)), 0, 89))); d = np.where(np.abs(adiff(ANGW, b)) > 85, 999, d); ht = 25 + 35 * ss(150, 330, RAD); ht = ht + (30 if b in (240, 300) else 0) * ss(240, 420, RAD); gap = 1.0 if b == 0 else ss(8.5, 27, np.abs(RAD - 400)); wd = 27 + 9 * rn * .4
    RID = np.maximum(RID, ht * gap * np.exp(-(d / wd) ** 2 * 1.6) * ss(84, 100, RAD))
RANGE = RID; RID = RID * (1 + rn * .16)
rim = ss(560, 640, np.maximum(RAD, np.maximum(np.abs(X), np.abs(Z)) * .98)); pk = pol(590, 268); PEAK = 95 * np.exp(-(np.hypot(X - pk[0], Z - pk[1]) / 74) ** 1.5)
MTN = ranges(np.maximum(rim * (72 + 22 * big), 0) * (1 + 1.2 * wts[3]) + PEAK + RANGE, CELL); H = H + MTN + ss(4, 26, MTN) * (rn * 1.5 + fine * .35)

def hat(p, A=None): A = H if A is None else A; u = np.clip((np.asarray(p)[..., 0] + W / 2) / CELL, 0, N - 1.001); v = np.clip((np.asarray(p)[..., 1] + W / 2) / CELL, 0, N - 1.001); i, j = v.astype(int), u.astype(int); a, b = v - i, u - j; return A[i, j] * (1 - a) * (1 - b) + A[i + 1, j] * a * (1 - b) + A[i, j + 1] * (1 - a) * b + A[i + 1, j + 1] * a * b

# ------------------------------------------------------------------ places
PADS, POI = [], {}
def pad(p, r0, r1, h=None): PADS.append((np.array(p), r0, r1, h))
def poi(k, p, name="", kind="place", r=20, reg=0, **kw): POI[k] = dict(id=k, name=name, x=float(p[0]), z=float(p[1]), kind=kind, r=r, region=reg, **kw); return np.array(p, float)
start = poi("start", pol(505, 91), "The Paupers' Field", r=34); crypt_ = poi("crypt", pol(538, 91), "The Ossuary", "hub", 16)
dun = poi("dunmere", pol(395, 82), "Dunmere", "village", 42); keep = poi("keep", pol(258, 97), "Dunmere Keep", "boss", 34); ruin = poi("oldchapel", pol(430, 107), "The Drowned Chapel", r=22); chk = poi("toll", pol(468, 71), "The Toll Bridge", r=18)
har = poi("harrow", pol(425, 151), "Harrow", "village", 52, 1); cha = poi("chapel", pol(288, 160), "Chapel of the Dawn", "boss", 34, 1); mills = [poi(f"mill{i}", pol(*q), n, r=16, reg=1) for i, (q, n) in enumerate((((505, 138), "Aldous Mill"), ((318, 137), "Lakeside Mill"), ((515, 165), "Widow's Mill")))]
trp = poi("trapper", pol(478, 197), "Trappers' Hollow", r=20, reg=2); den = poi("kennels", pol(318, 196), "The Kennels", r=20, reg=2); out_ = poi("outpost", pol(500, 224), "Ranger Outpost", r=22, reg=2); sto = poi("stones", pol(405, 212), "The Listening Stones", r=20, reg=2); lod = poi("lodge", pol(290, 222), "Thornes' Lodge", "boss", 34, 2)
lens = [poi(f"lens{i}", pol(*q), n, r=16, reg=3) for i, (q, n) in enumerate((((330, 257), "Lens of Morning"), ((505, 256), "Lens of Noon"), ((345, 285), "Lens of Evening")))]; col = poi("college", pol(440, 271), "College of the Dawn", "village", 46, 3); obs = poi("observatory", pol(520, 283), "The Observatory", "boss", 32, 3)
wdir = pol(400, 300) - C5; wdir /= np.linalg.norm(wdir); gate = poi("gate", C5 + wdir * 118, "The Dawn Gate", r=22, reg=4); cath = poi("cathedral", C5 - wdir * 46, "Cathedral of the First Light", "boss", 44, 4); plaza = poi("plaza", C5 + wdir * 12, "Plaza of the Pyre", r=30, reg=4); brk = poi("barracks", pol(505, 313), "Crusader Barracks", r=26, reg=4); vil5 = poi("vineyard", pol(300, 318), "The Lightfields", r=26, reg=4)
tit = poi("titan", pol(425, 31), "The Fallen Titan", "titan", 30, 5); bones = [poi(f"bone{i}", pol(*q), n, r=17, reg=5) for i, (q, n) in enumerate((((330, 44), "Crusader Camp: The Skull"), ((520, 38), "Crusader Camp: The Spine"), ((345, 14), "Crusader Camp: The Heart")))]
WS = [poi("ws0", pol(485, 95), "Paupers' Field", "waystone", 6, 0), poi("ws1", pol(395, 128), "Harrowfield Pass", "waystone", 6, 1), poi("ws2", pol(415, 187.5), "Blackpine Pass", "waystone", 6, 2), poi("ws3", pol(385, 246.5), "Frostspire Pass", "waystone", 6, 3), poi("ws4", pol(410, 306), "Dawnhold Road", "waystone", 6, 4), poi("ws5", pol(390, 53), "Ashfield Pass", "waystone", 6, 5)]
pad(start, 30, 52, 12); pad(crypt_, 10, 24, 13); pad(dun, 40, 66, 11.5); pad(keep, 27, 46, 13); pad(ruin, 16, 32); pad(chk, 12, 26); pad(har, 48, 80, 14); pad(cha, 27, 48, 13); [pad(m, 12, 28) for m in mills]
pad(trp, 14, 28); pad(den, 15, 30); pad(out_, 16, 32); pad(sto, 17, 32); pad(lod, 28, 48); pad(col, 34, 66, 96); [pad(l, 12, 28) for l in lens]; pad(obs, 27, 46, 118); pad(C5, 124, 168, 48); pad(brk, 20, 38); pad(vil5, 20, 40); pad(tit, 22, 44); [pad(b, 14, 30) for b in bones]; [pad(w, 5, 14) for w in WS]
# seven shores: one for each land, reached by its own road, and one in the middle of the lake reached by nobody living
weir = poi("weir", pol(222, 77), "Low Weir", "shore", 34); fair = poi("fair", pol(238, 144), "The Harvest Fair", "shore", 36, 1); saw = poi("sawyer", pol(236, 207), "Sawyer's End", "shore", 32, 2); harb = poi("harbour", pol(197, 271), "The Halcyon", "shore", 40, 3); kings = poi("kings", pol(240, 338), "The Kings' Rest", "shore", 34, 4); eng = poi("engine", pol(242, 30), "The Engine Yard", "shore", 34, 5); isle = poi("isle", np.array([0.0, 0.0]), "The Last Lamp", "isle", 46)
SHORES = [(weir, 27, 50, -.5), (fair, 30, 48, 5.0), (saw, 27, 46, 5.0), (harb, 38, 92, .32), (kings, 30, 50, 6.5), (eng, 29, 48, 5.0)]
for p, r0, r1, h in SHORES: pad(p, r0, r1, h)
di = np.hypot(X, Z) + mid * 3 + big * 4; H = np.maximum(H, -13 + 21.5 * ss(64, 24, di) + ss(60, 20, di) * mid * .8); pad(isle, 13, 26, 9.0)
JET = []  # a tongue of ground under each jetty, so that what looks like planks can be walked on
for p, r0, r1, h in SHORES + [(isle, 24, 0, 0)]:
    JET.append(dict(p=p, u=-p / np.linalg.norm(p) if np.hypot(*p) > 1 else np.array([0.0, 1.0]), t0=r0 - 5 if h != .32 else r0 + 2, L=26 if np.hypot(*p) > 1 else 32))
for w in WARDS: w["p"] = pol(w["r"], w["a"]); pad(w["p"], 7, 24)
HG = gaussian_filter(H, 8); WH = {q["id"]: float(hat(q["p"], HG)) for q in WARDS}
for i, wid in ((1, "w1"), (2, "w2"), (3, "w3"), (4, "w4"), (5, "w6")):
    for k, (p, r0, r1, h) in enumerate(PADS):
        if np.allclose(p, WS[i]): PADS[k] = (p, r0, 26, WH[wid] + float(np.clip(hat(p, HG) - WH[wid], -.2, .2) * 0 + np.clip(hat(p, HG) - WH[wid], -11, 11)))
for p, r0, r1, h in PADS: h = float(hat(p, gaussian_filter(H, 8))) if h is None else h; d = np.hypot(X - p[0], Z - p[1]); k = 1 - ss(r0, r1, d); H = H * (1 - k) + (h + fine * .05) * k

# ------------------------------------------------------------------ roads
w = {q["id"]: q["p"] for q in WARDS}
ROADS = [[crypt_, start, WS[0], dun], [dun, pol(330, 90), keep], [dun, chk, pol(432, 64), w["w6"]], [WS[0], pol(455, 103), ruin, pol(412, 114), w["w1"]], [dun, pol(405, 98), pol(425, 104), ruin], [w["w1"], WS[1], pol(430, 137), har], [pol(430, 137), mills[0]], [WS[1], pol(345, 132), mills[1], pol(300, 148), cha], [har, pol(350, 156), cha], [har, mills[2]], [har, pol(440, 168), pol(410, 174), w["w2"]],
         [w["w2"], WS[2], pol(440, 193), trp], [WS[2], pol(360, 192), den], [WS[2], pol(400, 200), sto, pol(350, 219), lod], [sto, pol(460, 218), out_], [sto, pol(415, 226), pol(410, 234), w["w3"]], [w["w3"], WS[3], pol(355, 251), lens[0]], [WS[3], pol(440, 252), lens[1], pol(480, 262), col], [lens[0], pol(385, 264), col], [col, pol(395, 281), lens[2]], [col, pol(480, 278), obs], [col, pol(410, 286), pol(400, 293), w["w4"]],
         [w["w4"], WS[4], pol(395, 313), gate, plaza, C5 - wdir * 14], [WS[4], pol(470, 309), brk], [pol(395, 313), pol(340, 314), vil5], [w["w6"], WS[5], pol(400, 43), tit], [WS[5], pol(355, 49), bones[0]], [tit, pol(480, 36), bones[1]], [tit, pol(380, 20), bones[2]],
         [pol(330, 90), pol(282, 83), weir], [pol(300, 148), fair], [den, pol(284, 203), saw], [lens[0], pol(305, 263), pol(292, 274), pol(266, 279), pol(248, 272), harb], [vil5, pol(270, 328), kings], [bones[0], pol(292, 37), eng]]
def spline(P, step=2.0):
    P = np.array(P); Q = np.concatenate([[2 * P[0] - P[1]], P, [2 * P[-1] - P[-2]]]); o = []
    for i in range(1, len(Q) - 2):
        n = max(2, int(np.linalg.norm(Q[i + 1] - Q[i]) / step)); t = np.linspace(0, 1, n, endpoint=False)[:, None]; o.append(.5 * (2 * Q[i] + (Q[i + 1] - Q[i - 1]) * t + (2 * Q[i - 1] - 5 * Q[i] + 4 * Q[i + 1] - Q[i + 2]) * t ** 2 + (3 * Q[i] - Q[i - 1] - 3 * Q[i + 1] + Q[i + 2]) * t ** 3))
    return np.concatenate(o + [P[-1:]])
RP, RH = [], []; HS = gaussian_filter(H, 5)
for rd in ROADS:
    s = spline(rd); wob = np.cumsum(RN.normal(size=len(s))); wob = gaussian_filter(wob - np.linspace(wob[0], wob[-1], len(s)), 8); d = np.gradient(s, axis=0); nrm = np.stack([-d[:, 1], d[:, 0]], 1) / np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-6); e = np.minimum(np.arange(len(s)), np.arange(len(s))[::-1]); s = s + nrm * (np.clip(wob, -4, 4) * ss(4, 25, e))[:, None]
    hh = hat(s, HS); k = np.pad(hh, 40, mode="edge"); hh2 = gaussian_filter(k, 11)[40:-40]; e = ss(0, 14, e); hr = hh * (1 - e) + hh2 * e; ds = np.r_[0, np.linalg.norm(np.diff(s, axis=0), axis=1)]; e0, e1 = hat(s[0]), hat(s[-1]); pin = np.zeros(len(s), bool); pin[[0, -1]] = True
    for p_, r0_, r1_, h_ in PADS: pin |= np.hypot(s[:, 0] - p_[0], s[:, 1] - p_[1]) < r0_ * 1.1
    fixed = hat(s); hr[pin] = fixed[pin]
    for _ in range(1500):  # no road climbs faster than a person can walk
        g = np.diff(hr); lim = .55 * ds[1:]; ex = np.sign(g) * np.maximum(np.abs(g) - lim, 0) * .5; hr[:-1] += ex; hr[1:] -= ex; hr[pin] = fixed[pin]
        if np.abs(ex).max() < .004: break
    RP.append(s); RH.append(hr)
RA = np.concatenate(RP); tree = cKDTree(RA); RHA = np.concatenate(RH); G = np.stack([X, Z], -1).reshape(-1, 2); dd, ii = tree.query(G, k=4); wt = 1 / (dd + .3) ** 2; rh = (RHA[ii] * wt).sum(1) / wt.sum(1); RD = dd[:, 0].reshape(N, N); rh = rh.reshape(N, N); inpad = np.zeros_like(H)
for p, r0, r1, h in PADS: inpad = np.maximum(inpad, 1 - ss(r0 * .7, r0 * 1.05, np.hypot(X - p[0], Z - p[1])))
k = (1 - ss(3.4, 17, RD)) * (1 - inpad); H = H * (1 - k) + rh * k
H = gaussian_filter(H, .7)
for q in JET:
    while hat(q["p"] + q["u"] * q["t0"]) > .9: q["t0"] += .5  # it starts where the bank ends
    q["a"] = q["p"] + q["u"] * (q["t0"] - 1.5); t = (X - q["a"][0]) * q["u"][0] + (Z - q["a"][1]) * q["u"][1]; o = np.abs((X - q["a"][0]) * q["u"][1] - (Z - q["a"][1]) * q["u"][0]); k = (1 - ss(1.9, 3.3, o)) * (t > -1) * (1 - ss(q["L"] - .5, q["L"] + 1.5, t)); y = .62; q["y"] = y; H = np.where(H < y, H * (1 - k) + y * k, H)
gz, gx = np.gradient(H, CELL); SL = np.hypot(gx, gz)

# ------------------------------------------------------------------ ground cover
road = 1 - ss(1.7, 3.4, RD + mid * .35); rock = ss(.62, 1.05, SL + mid * .06); vill = np.zeros_like(H); cob = np.zeros_like(H)
for p, r, c in ((dun, 26, .55), (har, 34, .6), (keep, 26, .8), (cha, 22, .7), (col, 34, 1), (obs, 25, 1), (C5, 116, 1), (crypt_, 9, .8), (sto, 8, .5), (kings, 24, 1), (weir, 15, .7), (isle, 9, .8)): cob = np.maximum(cob, c * (1 - ss(r * .72, r, np.hypot(X - p[0], Z - p[1]) + mid * 3)))
for p, r in ((dun, 40), (har, 50), (trp, 17), (den, 18), (out_, 19), (lod, 27), (brk, 25), (vil5, 14), *[(m, 12) for m in mills], *[(b, 16) for b in bones], (chk, 15), (tit, 14), (fair, 27), (saw, 27), (eng, 27)): vill = np.maximum(vill, .75 * (1 - ss(r * .5, r, np.hypot(X - p[0], Z - p[1]) + mid * 4)))
snow = np.clip(wts[3] * 1.35 * ss(20, 62, H + big * 6) + ss(95, 135, H + rn * 8), 0, 1) * (1 - ss(1.1, 1.7, SL) * .8); beach = (1 - ss(1.0, 3.0, H + fine * .3)); dirt = np.clip(np.maximum(np.maximum(road, vill), beach) + ss(.9, 1.6, mid) * .4, 0, 1); ash = np.clip(wts[5] * 1.3 - .1, 0, 1) * ss(70, 100, RAD); snow = np.maximum(snow * ss(70, 100, RAD), 1 - ss(33, 40, np.hypot(X - harb[0], Z - harb[1]) + mid * 2)); beach *= 1 - snow
wheat = np.zeros_like(H); fields = []
for i in range(16):
    for _ in range(60):
        c = pol(RN.uniform(265, 540), RN.uniform(125, 175)); r = RN.uniform(20, 34)
        if all(np.hypot(*(c - f[0])) > (r + f[1]) * .92 for f in fields) and np.hypot(*(c - har)) > 46 + r and np.hypot(*(c - cha)) > 26 + r and all(np.hypot(*(c - m)) > 12 + r for m in mills) and hat(c, SL) < .3: fields.append((c, r, RN.uniform(0, 180))); break
for c, r, a in fields: q = np.radians(a); u = (X - c[0]) * np.cos(q) + (Z - c[1]) * np.sin(q); v = -(X - c[0]) * np.sin(q) + (Z - c[1]) * np.cos(q); wheat = np.maximum(wheat, (1 - ss(r - 2, r, np.abs(u))) * (1 - ss(r * .7 - 2, r * .7, np.abs(v))))
wheat *= (1 - ss(2, 5, 8 - RD)) * (1 - rock)
TINT = np.array([(.62, .66, .52), (1.05, .98, .55), (.5, .62, .45), (.7, .8, .75), (.85, 1.0, .5), (.5, .46, .42)]); tint = np.einsum("khw,kc->hwc", wts, TINT) * (1 + big[..., None] * .06); dens = np.einsum("khw,k->hw", wts, [.95, .8, .7, .35, 1.0, .12]) * (1 - np.clip(dirt * 1.3 + rock * 1.5 + cob * 1.6 + snow * .9 + wheat, 0, 1)); fl = wts[2] * .9
def pack(n, a, q):  # floats rounded to 1/q (heights to 4 mm), which is what lets them compress
    import zstandard; open(f"{OUT}/{n}.zst", "wb").write(zstandard.ZstdCompressor(level=22).compress((np.round(np.asarray(a, float) * q) / q).astype("<f4").tobytes()))
def img(n, a): Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype("uint8")).save(f"{OUT}/{n}.webp", lossless=True, quality=100, method=4, exact=True)
def cover8(a):  # any growth within 2 m of each 8 m square
    from scipy.ndimage import maximum_filter
    e = np.linspace(0, len(a) - 1, 161).astype(int)[:-1]; return (np.add.reduceat(np.add.reduceat(maximum_filter(a.astype("uint8"), 5).astype(int), e, 0), e, 1) > 0).ravel()
pack("height", H, 128)

# ------------------------------------------------------------------ placing things
INST, BLOCK = {}, []
def put(n, x, z, yaw=0, s=1.0, dy=0.0, tilt=(0, 0)): INST.setdefault(n, []).append([x, float(hat((x, z))) + dy, z, np.radians(yaw), s, tilt[0], tilt[1]])
def face(p, q): d = np.array(q) - np.array(p); return np.degrees(np.arctan2(d[0], d[1]))
def free(p, r):
    p = np.asarray(p); return tree.query(p)[0] > r + 2.2 and all(np.hypot(*(p - b[:2])) > r + b[2] for b in BLOCK) and hat(p, SL) < .5 and hat(p) > 1.5
def big_(n, p, yaw, s=1.0, r=5, dy=0.0): put(n, p[0], p[1], yaw, s, dy); BLOCK.append((p[0], p[1], r))
def ring(c, r, items, a0=0, lookat=True, jit=6):
    for i, (n, rr) in enumerate(items):
        for t in range(40):
            a = a0 + i / len(items) * 360 + (0 if t == 0 else RN.uniform(-1, 1) * jit * (1 + t * .4)); p = np.array(c) + pol(r + RN.uniform(-2, 2) + t * .25, a)
            if free(p, rr): big_(n, p, face(p, c) + RN.normal() * 6 if lookat else RN.uniform(0, 360), 1, rr); break
def clutter(c, r0, r1, items, n):
    for _ in range(n):
        for t in range(20):
            p = np.array(c) + pol(RN.uniform(r0, r1), RN.uniform(0, 360)); q = items[RN.integers(len(items))]
            if free(p, .9): put(q, p[0], p[1], RN.uniform(0, 360), RN.uniform(.9, 1.1)); BLOCK.append((p[0], p[1], 1.0)); break
# the Paupers' Field
big_("crypt", crypt_, face(crypt_, start), 1.25, 7)
GR = start + np.array([-3.0, -3.0]); BLOCK.append((GR[0], GR[1], 3.5))
for i in range(-6, 7):
    for j in range(-5, 6):
        p = start + np.array([i * 4.3 + (j % 2) * 1.4, j * 5.0]) + RN.normal(size=2) * .45
        if np.hypot(*(p - start)) < 30 and tree.query(p)[0] > 2.6 and np.hypot(*(p - GR)) > 3.2 and RN.random() < .84: put(f"grave{RN.choice(4, p=[.42, .33, .13, .12])}", p[0], p[1], RN.normal() * 7 + 180 * 0, RN.uniform(.9, 1.15), -.04, tuple(RN.normal(size=2) * .06)); BLOCK.append((p[0], p[1], .8))
for i in range(64):
    p = start + pol(33.5, i / 64 * 360)
    if tree.query(p)[0] > 2.6: put("iron_fence", p[0], p[1], -(i / 64 * 360) + 90, 1.03, -.05)
ring(start, 26, [("deadtree0", 1.5), ("deadtree2", 1.5), ("deadtree1", 1.5), ("statue", 2)], 40); ring(crypt_, 11, [("bone_pile", 1), ("lamp_post", .5), ("lamp_post", .5)], 200)
big_("altar", crypt_ + (start - crypt_) / np.linalg.norm(start - crypt_) * 12 + [7, 0], face(crypt_, start), 1.0, 2); big_("bone_throne", crypt_ + [-9.5, -4], face(crypt_ + [-9.5, -4], start), 1.0, 2.5)
# Dunmere
big_("well", dun + [3, 5], 0, 1, 2); ring(dun, 21, [("house_a", 5), ("house_b", 5.4), ("house_c", 4.5), ("house_a", 5), ("house_b", 5.4), ("house_a", 5), ("house_c", 4.5)], 18); ring(dun, 34, [("barn", 8), ("house_a", 5), ("house_c", 4.5), ("house_a", 5), ("watchtower", 3)], 50); ring(dun, 10, [("stall", 2), ("bell_frame", 1.6), ("cart", 2), ("stall", 2)], 70); clutter(dun, 8, 38, ["barrel", "crate", "haybale", "lamp_post", "fence", "barrel", "crate"], 34)
# keep
kd = (pol(330, 90) - keep); kd /= np.linalg.norm(kd); big_("keep_tower", keep - kd * 15, face(keep - kd * 15, keep), 1.25, 7); ring(keep, 24, [("tent", 2.6), ("tent", 2.6), ("watchtower", 3), ("tent", 2.6), ("watchtower", 3)], 20); ring(keep, 14, [("banner_pole", 1), ("brazier", 1), ("banner_pole", 1), ("brazier", 1), ("brazier", 1), ("banner_pole", 1)], 10)
for i in range(26):
    p = keep + pol(30.5, i / 26 * 360)
    if tree.query(p)[0] > 5.2 and np.hypot(*(p - (keep - kd * 15))) > 11: put("keep_wall_broken" if i % 4 == 2 else "keep_wall", p[0], p[1], -(i / 26 * 360) + 90, 1.03); BLOCK.append((p[0], p[1], 3.6))
    elif tree.query(p)[0] > 3.4: put("barricade", p[0], p[1], -(i / 26 * 360) + 90, 1.15)
big_("ruin_arch", ruin + [0, 9], 0, 1.3, 4); ring(ruin, 12, [("ruin_wall", 3), ("ruin_pillar", 1), ("ruin_wall", 3), ("ruin_pillar", 1), ("ruin_pillar", 1), ("ruin_wall", 3), ("statue", 2)], 15, False); ring(chk, 10, [("tent", 2.6), ("barricade", 1.5), ("campfire", 1), ("cart", 2), ("banner_pole", 1), ("barricade", 1.5)], 30); big_("gibbet", pol(452, 90), 40, 1, 1); big_("gibbet", pol(360, 94), 200, 1, 1)
# Harrowfield
big_("statue", har + [4, 4], face(har, cha), 1.15, 2.4); ring(har, 23, [("house_b", 5.4), ("house_a", 5), ("house_b", 5.4), ("house_a", 5), ("house_c", 4.5), ("house_b", 5.4), ("house_a", 5), ("house_a", 5)], 0); ring(har, 40, [("barn", 8), ("house_a", 5), ("house_b", 5.4), ("barn", 8), ("house_a", 5), ("house_c", 4.5), ("house_a", 5), ("house_b", 5.4), ("barn", 8)], 20); ring(har, 12, [("stall", 2), ("well", 2), ("stall", 2), ("cart", 2), ("bell_frame", 1.6), ("stall", 2)], 30); clutter(har, 8, 48, ["barrel", "crate", "haybale", "haystack", "lamp_post", "fence", "haybale", "cart"], 60)
for i, m in enumerate(mills): big_("windmill", m, face(m, har), 1.0, 5); clutter(m, 6, 15, ["haybale", "haystack", "crate", "cart", "barrel"], 9)
cdr = (pol(350, 156) - cha); cdr /= np.linalg.norm(cdr); big_("chapel", cha - cdr * 17, face(cha - cdr * 17, cha), 1.15, 12); ring(cha, 22, [("shrine", 1.5), ("lamp_post", 1), ("lamp_post", 1), ("oak0", 2), ("oak1", 2), ("lamp_post", 1), ("oak0", 2)], 25); 
for c, r, a in fields:
    if RN.random() < .75: p = c + RN.normal(size=2) * 5; big_("scarecrow", p, RN.uniform(0, 360), 1, .8)
    for k in range(5): p = c + pol(r * 1.02, RN.uniform(0, 360)); put("haybale" if RN.random() < .6 else "haystack", p[0], p[1], RN.uniform(0, 360)) if free(p, 1.4) else None
# Blackpine
ring(trp, 12, [("tent", 2.6), ("campfire", 1), ("tent", 2.6), ("cart", 2), ("tent", 2.6), ("crate", 1)], 10); ring(den, 13, [("barricade", 1.5), ("tent", 2.6), ("barricade", 1.5), ("bone_pile", 1), ("watchtower", 3), ("barricade", 1.5), ("campfire", 1)], 30); ring(out_, 14, [("watchtower", 3), ("tent", 2.6), ("house_c", 4.5), ("tent", 2.6), ("watchtower", 3), ("campfire", 1), ("barricade", 1.5)], 0)
for i in range(9): p = sto + pol(12, i * 40 + 8); (big_("standing_stone", p, face(p, sto), RN.uniform(.8, 1.25), 1.4) if tree.query(p)[0] > 2.6 else None)
big_("altar", sto + [1.5, -4], 0, 1, 2); ld = (pol(350, 219) - lod); ld /= np.linalg.norm(ld); big_("lodge", lod - ld * 17, face(lod - ld * 17, lod), 1.35, 9); ring(lod, 23, [("tent", 2.6), ("tent", 2.6), ("brazier", 1), ("brazier", 1), ("bone_pile", 1), ("tent", 2.6), ("banner_pole", 1), ("bone_pile", 1)], 15); clutter(lod, 15, 26, ["crate", "barrel", "barricade"], 10)
for i in range(52):  # the hunters live behind a fence of sharpened logs, with ways through it
    p = lod + pol(29.5, i / 52 * 360)
    if tree.query(p)[0] > 3.6 and i % 7 and np.hypot(*(p - (lod - ld * 17))) > 13.5: put("palisade", p[0], p[1], -(i / 52 * 360) + 90, 1.02); BLOCK.append((p[0], p[1], 1.8))
for i in range(34):
    p = cha + pol(28, i / 34 * 360)
    if tree.query(p)[0] > 3.8 and i % 6 and np.hypot(*(p - (cha - cdr * 17))) > 14.5: put("low_wall", p[0], p[1], -(i / 34 * 360) + 90, 1.02); BLOCK.append((p[0], p[1], 2.6))
# Frostspire
cf = pol(385, 264) - col; cf /= np.linalg.norm(cf); ob = pol(480, 262) - col; big_("college", col + pol(24, 60), face(col + pol(24, 60), col), 1.35, 13); big_("college", col + pol(25, 190), face(col + pol(25, 190), col), 1.1, 12); big_("statue", col + [2, -4], 180, 1.5, 3); ring(col, 17, [("shrine", 1.5), ("lamp_post", 1), ("brazier", 1), ("lamp_post", 1), ("brazier", 1), ("lamp_post", 1)], 15); [big_("sun_lens", l, face(l, obs), 1.2, 2.5) for l in lens]; [ring(l, 10, [("brazier", 1), ("ruin_pillar", 1), ("tent", 2.6), ("ruin_pillar", 1)], 20 + 30 * i) for i, l in enumerate(lens)]
od = pol(480, 278) - obs; od /= np.linalg.norm(od); big_("observatory", obs - od * 18, face(obs - od * 18, obs), 1.15, 11); ring(obs, 23, [("ruin_pillar", 1), ("brazier", 1)] * 5, 12)
# Dawnhold
ga = np.degrees(np.arctan2(wdir[1], wdir[0])); big_("city_gate", gate, face(C5, gate), 1.25, 0.1); put("gate_door", gate[0] + wdir[0] * .2, gate[1] + wdir[1] * .2, face(C5, gate), 1.25); circ = 118; nw = 32
for i in range(nw):
    a = ga + 360 / nw * i; p = C5 + pol(circ, a)
    if i != 0: big_("city_wall", p, -a + 90, 1.17, 9)
    if i % 4 == 2 or i in (1, nw - 1) and False: q = C5 + pol(circ, a + 180 / nw); big_("city_tower", q, -a + 90, 1.1, 5)
for a in (ga + 7.4, ga - 7.4): q = C5 + pol(circ, a); big_("city_tower", q, 0, 1.1, 5)
big_("cathedral", C5 - wdir * 62, face(C5, gate), 1.0, 34); BLOCK += [(p[0], p[1], 24) for p in (C5 - wdir * 40, C5 - wdir * 84)]; big_("pyre", plaza + pol(4, ga + 90), 0, 1.2, 3)
for s in (1, -1):
    sd = np.array([-wdir[1], wdir[0]]) * s
    for i in range(5): p = C5 + wdir * (96 - i * 17) + sd * 13.5; big_("cityhouse_a" if i % 2 else "cityhouse_b", p, face(p, p - sd), 1.05, 5.5) if i < 4 else None
    for i in range(6): p = C5 + wdir * (78 - i * 22) + sd * (38 + (i % 2) * 3); big_("cityhouse_b" if i % 2 else "cityhouse_a", p, face(p, C5), 1.05, 5.5)
    for i in range(6): p = C5 + wdir * (62 - i * 23) + sd * 64; big_("cityhouse_a" if i % 2 else "house_b", p, face(p, C5), 1.05, 5.5)
    for i in range(5): p = C5 + wdir * (40 - i * 23) + sd * 88; big_("cityhouse_b", p, face(p, C5), 1.0, 5.5)
    for i in range(6): p = C5 + wdir * (100 - i * 15) + sd * 6.2; put("lamp_post", p[0], p[1], face(p, p - sd) - 90); BLOCK.append((p[0], p[1], .6))
    big_("statue", C5 + wdir * 26 + sd * 11, face(C5 + sd * 11, C5), 1.6, 2.5); big_("statue", C5 - wdir * 22 + sd * 11, face(C5 + sd * 11, C5), 1.6, 2.5); big_("shrine", C5 + wdir * 2 + sd * 22, 0, 1.3, 2)
clutter(C5, 20, 105, ["barrel", "crate", "stall", "lamp_post", "banner_pole", "crate", "cart"], 60); ring(brk, 17, [("tent", 2.6)] * 5 + [("watchtower", 3), ("banner_pole", 1), ("campfire", 1), ("tent", 2.6)], 10); ring(vil5, 18, [("house_b", 5.4), ("house_a", 5), ("barn", 8), ("well", 2)], 40); clutter(vil5, 6, 24, ["haybale", "cart", "barrel", "crate"], 14)
# Ashfields
big_("titan_ribs", tit, 62, 1.5, 4); q = tit + pol(27, 5); big_("titan_skull", q, face(q, tit) + 20, 1.35, 6); big_("altar", tit + pol(5, 200), 0, 1.3, 2); [ring(b, 11, [("tent", 2.6), ("banner_pole", 1), ("campfire", 1), ("barricade", 1.5), ("tent", 2.6), ("barricade", 1.5)], 30 * i) for i, b in enumerate(bones)]
for i in range(120):
    p = pol(RN.uniform(230, 560), RN.uniform(4, 56))
    if free(p, 2): n = RN.choice(["bone_pile", "ruin_wall", "banner_pole", "barricade", "ruin_pillar", "gibbet"], p=[.4, .12, .1, .25, .08, .05]); big_(n, p, RN.uniform(0, 360), RN.uniform(.8, 1.3), 1.5)
# ------------------------------------------------------------------ the seven shores, dressed. x runs along the shore, z toward the water
SR = np.random.default_rng(808)
class Shore:
    def __init__(s, p, u): s.p = np.array(p, float); s.u = np.array(u, float); s.r = np.array([s.u[1], -s.u[0]]); s.yaw = np.degrees(np.arctan2(u[0], u[1]))
    def at(s, x, z): return s.p + s.r * x + s.u * z
    def put(s, n, x, z, yaw=0, k=1.0, dy=0.0, tilt=(0, 0), r=0.0):
        q = s.at(x, z); put(n, q[0], q[1], s.yaw + yaw, k, dy, tilt)
        if r: BLOCK.append((q[0], q[1], r))
    def some(s, items, n, r0, r1, k=(.85, 1.15), wet=False, gap=1.2, arc=360, a0=0):
        c = 0; o = np.array([b[:3] for b in BLOCK]); o = o[np.hypot(o[:, 0] - s.p[0], o[:, 1] - s.p[1]) < 70]
        for _ in range(n * 30):
            if c >= n: break
            a = np.radians(a0 + SR.uniform(-arc / 2, arc / 2)); d = SR.uniform(r0, r1); q = s.at(np.sin(a) * d, np.cos(a) * d); h = hat(q)
            if tree.query(q)[0] < 2.6 or (np.hypot(o[:, 0] - q[0], o[:, 1] - q[1]) < o[:, 2] + gap * .5).any() or (not wet and h < .3) or h < -.8: continue
            put(items[SR.integers(len(items))], q[0], q[1], SR.uniform(0, 360), SR.uniform(*k), 0); BLOCK.append((q[0], q[1], gap)); o = np.vstack([o, (q[0], q[1], gap)]); c += 1
def jetty(s, q):
    for i in range(int(q["L"] // 7.9)): e = q["a"] + q["u"] * (.5 + i * 7.9); put("jetty", *e, np.degrees(np.arctan2(*q["u"])), 1.0, q["y"] + .06 - float(hat(e)))
W_, F_, S_, B_, K_, E_, I_ = [Shore(q["p"], q["u"]) for q in [dict(p=p, u=j["u"]) for p, j in zip((weir, fair, saw, harb, kings, eng, isle), JET)]]
for s, j in zip((W_, F_, S_, B_, K_, E_, I_), JET):
    BLOCK.extend((*(j["a"] + j["u"] * t), 3.6) for t in np.arange(-8, j["L"], 3)); jetty(s, j); s.j = j; s.put("lamp_post", 2.9, j["L"] * 0 + np.hypot(*(j["a"] - s.p)) + 1.5, 90, 1.0)
# Low Weir: they let the water in themselves
W_.put("drowned_spire", 13, -7, 12, 1.0, -1.1, (.05, -.07), 4.5); W_.put("drowned_bell", -3, 7, 8, 1.0, 0, r=2.5); W_.put("sluice", 21, 9, 62, 1.0, 0, r=4)
for n, x, z, y, dy, t in (("house_c", -14, -8, 70, -1.5, (.05, .06)), ("house_a", -17, 5, 100, -1.9, (-.07, .03)), ("house_b", 3, -18, 5, -2.2, (.03, -.09)), ("house_a", 18, -19, -30, -1.4, (.04, .1)), ("barn", -9, -23, 24, -2.6, (.0, .08)), ("house_c", 24, -4, -80, -1.8, (-.1, 0))): W_.put(n, x, z, y, 1.0, dy, t, 5)
W_.put("rowboat", -7, 13, 60, 1, .1, r=2); W_.put("rowboat", 8, 14, -40, 1, .1, (.0, .2), 2); W_.put("net_rack", -11, 14, 20, 1, r=1.5); W_.put("net_rack", 9, 5, 100, 1, r=1.5); W_.put("cart", 5, -8, 40, 1, -.3, (.0, .3), 2); W_.put("fence", -6, -13, 10, 1, -.4); W_.put("fence", 9, -13, -20, 1, -.5); W_.some(["grave0", "grave1", "grave0"], 13, 8, 14, (.9, 1.1), True, 1.6, 90, 118); W_.some(["reeds"], 90, 8, 44, (.7, 1.35), True, .5); W_.some(["barrel", "crate"], 7, 6, 20, (.9, 1.05), True, 1)
# the Harvest Fair: nobody had the heart to cancel it
F_.put("big_tent", -15, -10, 60, 1.0, r=8); F_.put("maypole", 13, -10, 0, 1.0, r=4); F_.put("booth", 4, -20, 10, 1.1, r=2.5); F_.put("stall", 20, 0, -75, 1, r=2.5); F_.put("stall", 21, 7, -90, 1, r=2.5); F_.put("stall", -20, 6, 95, 1, r=2.5); F_.put("stall", -19, 12, 80, 1, r=2.5)
for x, z, y in ((-6, -15, 20), (12, -18, -15), (19, -8, 80), (-22, 1, 90), (4, 14, 0)): F_.put("bunting", x, z, y, 1.0)
for i in range(14): a = i / 14 * 6.283 + .2; (F_.put("fence", np.sin(a) * 7.6, 3 + np.cos(a) * 7.6, np.degrees(a), 1.05) if i not in (0, 7) else None)
for i in range(6): a = i * 1.05 + .5; F_.put("haybale", np.sin(a) * 10.4, 3 + np.cos(a) * 10.4, SR.uniform(0, 180), .9, r=1.3)
BLOCK.append((*F_.at(0, 3), 8)); F_.some(["barrel", "crate", "haybale"], 9, 12, 25, (.85, 1), False, 1.2); F_.some(["flowers0", "flowers2", "flowers0"], 46, 12, 42, (.9, 1.5), False, .5)
# Sawyer's End
S_.put("sawmill", 14, 4, -90, 1.1, r=7); S_.put("log_pile", 5, -5, 20, 1, r=3); S_.put("log_pile", 9, -11, 80, 1.1, r=3); S_.put("house_c", -13, 9, 120, 1, r=4.5); S_.put("cart", -1, 12, 70, 1, r=2); S_.put("hanging_tree", -14, -12, 40, 1.0, r=2)
for i, (x, z, y) in enumerate(((-9, -19, 10), (-19, -16, 60), (-21, -8, 100), (-8, -9, 330), (-15, -21, 30), (-3, -21, -10), (-22, -1, 90))): S_.put("gallows", x, z, y, 1.0, r=1.3)
S_.some(["stump"], 34, 9, 40, (.7, 1.3), False, 1.5); S_.some(["log"], 9, 12, 34, (.8, 1.2), False, 3); S_.some(["fern", "mushrooms"], 26, 14, 38, (.9, 1.5), False, .6); S_.some(["crate", "barrel"], 6, 6, 18, (.9, 1), False, 1.1)
# the harbour, and the ship that has been there for three winters
B_.put("halcyon", 6, 18, 74, 1.0, -.55, (.02, .07), 6); BLOCK += [(*B_.at(6 + d * .95, 18 + d * .28), 5.5) for d in (-11, -5, 5, 11)]
for x, z, y in ((-14, -8, 130), (-17, 2, 100), (-9, -16, 160)): B_.put("tent", x, z, y, 1, r=2.8)
B_.put("campfire", -9, -5, 0, 1, r=1.2); B_.put("house_c", 17, -15, -40, 1, r=4.5); B_.put("net_rack", -3, -14, 20, 1, r=1.5); B_.put("rowboat", -7, 9, 35, 1, .05, (.0, .15), 2); B_.put("rowboat", 22, 2, 100, 1, .05, r=2); B_.some(["crate", "barrel", "crate"], 14, 6, 22, (.9, 1.05), False, 1.1); B_.some(["ice_shard"], 26, 14, 37, (.5, 1.4), True, 2.0); B_.some(["drift"], 16, 10, 36, (.7, 1.3), True, 2.5)
# the Kings' Rest
K_.put("mausoleum", 0, -20, 0, 1.15, r=7.5); K_.put("mausoleum", -20, -4, 90, .82, r=6); K_.put("mausoleum", 20, -4, -90, .82, r=6); K_.put("fountain", 0, 1, 0, .8, r=4)
for s_ in (1, -1):
    for i in range(4): K_.put("cypress", s_ * 6.5, -12 + i * 6.2 + (3 if i > 1 else 0), 40 * i, 1 + .06 * (i % 2), r=.9)
    for i in range(4): K_.put("hedge", s_ * (9.6 + i * 3.25), 11.5, 0, 1, r=1.2)
    K_.put("statue", s_ * 6.5, 15.5, 0, 1.0, r=1.8); K_.put("sarcophagus", s_ * 11.5, -13.5, 90 * s_, 1.05, r=1.8); K_.put("sarcophagus", s_ * 11.5, 4.6, 90 * s_, 1.05, r=1.8); K_.put("lamp_post", s_ * 3.2, 9.5, 90 - 90 * s_, 1.05, r=.6)
K_.some(["flowers2", "flowers1"], 30, 14, 40, (.9, 1.4), False, .6)
# the Engine Yard
E_.put("trebuchet", 0, 2, 0, 1.15, r=5.2); E_.put("trebuchet", -17, -4, 24, .95, r=4.6); E_.put("treb_arm", -17, -4, 24, .95, 6.25 * .95); E_.put("war_wreck", 16, -3, 30, 1.2, r=2.4); E_.put("war_wreck", 21, 9, 120, 1.0, r=2.2); E_.put("ballista", 9, 14, 170, 1.1, r=1.8); E_.put("ballista", -9, 15, 190, 1.1, r=1.8)
for x, z in ((4.8, 6), (-5, 5), (-12, 1)): E_.put("shot_pile", x, z, SR.uniform(0, 360), 1.0, r=1.3)
E_.some(["tent"], 4, 15, 22, (1, 1), False, 2.8, 150, 180); E_.some(["barricade", "crate", "barrel", "brazier"], 14, 9, 25, (.9, 1.1), False, 1.3); E_.some(["war_wreck", "bone_pile"], 12, 28, 60, (.7, 1.1), False, 2.5, 220, 180)
# the last lamp
I_.put("lighthouse", 0, -3, 0, 1.0, r=7); I_.put("keeper_hut", 11.5, -1, -70, 1.0, r=4); I_.put("well", -9, 4, 0, .9, r=1.6); I_.put("rowboat", 7, 16, 70, 1, .05, r=2); I_.put("net_rack", 13, 7, 80, 1, r=1.5); I_.put("fence", -8, -9, 40, 1); I_.put("fence", -11, -6.5, 60, 1)
for i in range(6): I_.put("grave%d" % (i % 2), -13 + (i % 3) * 2.2, -2.5 - (i // 3) * 2.8, 5 * i, .95, r=.9)
I_.some(["flowers1", "flowers2"], 34, 7, 30, (.9, 1.5), False, .5); I_.some(["rock1", "rock2", "rock0"], 34, 27, 48, (.8, 1.9), True, 2.0)
# the College, round its quad
Q_ = Shore(col, -col / np.linalg.norm(col)); wide = lambda q, r: tree.query(q)[0] > r and all(np.hypot(q[0] - b[0], q[1] - b[1]) > b[2] + r for b in BLOCK)
def near_(q, r, reach=14):
    """the nearest place with room for it"""
    for k in range(500):
        p = np.array(q) + pol(reach * np.sqrt(k / 500), k * 137.5)
        if wide(p, r) and hat(p, SL) < .32: return p
for k in range(20):
    a = k / 20 * 360; p = col + pol(28.5, a)
    if tree.query(p)[0] > 5.4 and all(np.hypot(p[0] - b[0], p[1] - b[1]) > b[2] + 3.2 for b in BLOCK) and abs(hat(p + pol(4.2, a + 90)) - hat(p - pol(4.2, a + 90))) < 1.0: big_("cloister", p, face(p, col), 1.0, 3.4)
for n, a, r, y, rr in (("orrery", 300, 9, 0, 3.0), ("star_tower", 128, 40, 0, 6.0), ("statue", 210, 15, 40, 2.2), ("statue", 95, 14, 200, 2.2), ("book_cart", 20, 12, 30, 1.4), ("book_cart", 160, 20, 110, 1.4), ("cypress", 330, 21, 0, 1.2), ("cypress", 285, 22, 0, 1.2)):
    p = near_(col + pol(r, a), rr); (big_("snowpine1" if n == "cypress" else n, p, face(p, col) if n == "star_tower" else y, 1.0 if n != "cypress" else .7, rr) if p is not None else print("no room for", n))
# Dawnhold, where there are still gaps in it: terraces under the wall, and in the bald places between
n_ = 0
for k in range(46):
    a = ga + k / 46 * 360; p = C5 + pol(100, a)
    if abs(adiff(a, ga)) > 16 and wide(p, 8.4): big_("town_row", p, face(p, C5), 1.0, 8.4); n_ += 1
for k in range(400):
    p = C5 + pol(30 + 58 * np.sqrt(k / 400), k * 137.5)
    if wide(p, 8.8) and np.hypot(*(p - plaza)) > 34 and n_ < 26: big_("town_row", p, face(p, C5), 1.0, 8.4); n_ += 1
print("terraces", n_)
# Dawnhold has a square worth crossing
for s_ in (1, -1):
    sd = np.array([-wdir[1], wdir[0]]) * s_; yw = face(C5, C5 + wdir)
    big_("fountain", C5 + wdir * 26 + sd * 24, yw, 1.0, 4.6)
    for i in range(5): p = C5 + wdir * (34 - i * 10.5) + sd * 13.6; big_("cypress", p, i * 50, .95, .8)
    for i in range(6): p = C5 + wdir * (30 - i * 9.4) + sd * 17.2; big_("hedge", p, yw + 90, 1.15, 1.2) if i != 3 else None
    for i in range(3): p = C5 + wdir * (88 - i * 17); put("bunting", p[0], p[1], yw, 1.35, 1.2) if s_ > 0 else None
for wsp in WS: big_("waystone", wsp + np.array([4.2, 1.0]) * (1 if tree.query(wsp + [4.2, 1.0])[0] > 2.5 else -1), face(wsp, wsp + [0, 1]), 1, 2)
# sun shrines to desecrate, chests, keepsakes
SHR = []; CH = []
def find(reg, r0, r1, rr=3, sl=.35):
    for _ in range(4000):
        p = pol(RN.uniform(r0, r1), R[reg]["ang"] + RN.uniform(-25, 25))
        if free(p, rr) and hat(p, SL) < sl and tree.query(p)[0] > 14 and all(np.hypot(p[0] - q["x"], p[1] - q["z"]) > 38 for q in SHR + CH) and (reg != 4 or np.hypot(*(p - C5)) > 135): return p
    return None
for g in range(6):
    for i in range(3): p = find(g, 235, 545); big_("shrine", p, RN.uniform(0, 360), 1.25, 2.5); SHR.append(dict(id=f"shrine{g}_{i}", x=p[0], z=p[1], region=g)); put("ruin_wall", *(p + [4.5, 3]), 40, .8); put("ruin_pillar", *(p + [-4, 2.5]), 0, .8)
    for i in range(5): p = find(g, 215, 555, 1.5, .5); CH.append(dict(id=f"chest{g}_{i}", x=p[0], z=p[1], region=g, yaw=RN.uniform(0, 6.28))); BLOCK.append((p[0], p[1], 1.2)); put("rock1", *(p + pol(2.3, RN.uniform(0, 360))), RN.uniform(0, 360)); put(RN.choice(["ruin_wall", "deadtree1", "ruin_pillar", "rock2"]), *(p + pol(4.6, RN.uniform(0, 360))), RN.uniform(0, 360), .9)
# ------------------------------------------------------------------ small scenes beside the road, each with a line of its own in Data.SIGHTS
# prop, right, toward the road, turn, scale, lift, tilt
def cairn(x, z, s=1.0): return [("rock1", x, z, 20, .5 * s, -.05), ("rock1", x + .05, z, 140, .34 * s, .5 * s), ("rock1", x - .03, z + .04, 260, .22 * s, .86 * s)]
SCENES = {
    "plot": [("iron_fence", -1.7, -3, 0, 1), ("iron_fence", 1.7, -3, 0, 1), ("iron_fence", -3.4, -1.3, 90, 1), ("iron_fence", 3.4, -1.3, 90, 1), ("grave1", -1.5, -1.6, 0, 1.1), ("grave0", .2, -1.7, 4, 1.1), ("grave0", 1.6, -1.4, -5, .6), ("deadtree1", 4.6, -3.8, 0, .9)],
    "gallows": [("gibbet", -1.6, -1, 20, 1), ("gibbet", 2.2, -2.2, 200, 1.05), ("bone_pile", .4, .6, 0, .7), ("rock1", -3.6, -2.6, 0, .8)],
    "wreck": [("cart", 0, -.6, 65, 1, .1, (.0, .5)), ("crate", 2.4, .5, 30, 1), ("crate", 2.9, -1, 70, .9), ("barrel", -2.3, .9, 0, 1), ("haybale", -2.8, -1.6, 40, .9)],
    "vigil": [("lamp_post", -1.8, -.6, 180, 1), ("grave1", 0, -1.8, 0, 1.1), ("crate", .9, .3, 15, .8), ("crate", -.7, .5, 60, .7)],
    "arch": [("ruin_arch", 0, -1.5, 0, .85), ("ruin_pillar", 4.6, -2.4, 0, .9), ("ruin_wall", -5, -2.6, 25, .9)],
    "orchard": [("oak0", x, z, 40 * i, .42) for i, (x, z) in enumerate([(-4, -1.5), (0, -1.4), (4, -1.6), (-4, -5), (0, -5.2), (4, -5)])] + [("crate", 1.9, .6, 10, .9), ("crate", 2.9, .4, 50, .9), ("barrel", -2, .8, 0, .9)],
    "pasture": [("fence", -3, -.4, 0, 1), ("fence", 3, -.4, 0, 1), ("fence", -4.6, -2, 90, 1), ("fence", 4.6, -2, 90, 1), ("fence", -4.6, -5, 90, 1), ("fence", 4.6, -5, 90, 1), ("haybale", 1.4, -3.6, 30, 1), ("barrel", -2.6, -2.2, 0, .9)],
    "picnic": [("cart", 0, -1.8, 90, 1), ("haybale", -2.2, .4, 80, .9), ("haybale", 2, .7, 110, .9), ("barrel", 3.4, -1.4, 0, 1), ("lamp_post", -3.6, -1.6, 90, 1)],
    "homestead": [("house_c", 0, -4.5, 0, 1), ("fence", -4.6, 0, 0, 1), ("fence", 4.6, 0, 0, 1), ("haystack", 5.2, -4, 0, .8), ("barrel", -3.7, -2.2, 0, 1), ("lamp_post", 1.9, .2, 180, 1)],
    "scare": [("scarecrow", 1.9 * np.sin(a), -1.6 + 1.9 * np.cos(a), np.degrees(a) + 180, .95) for a in (.2, 2.3, 4.4)],
    "fairy": [("mushrooms", 2.7 * np.sin(a), -2 + 2.7 * np.cos(a), a * 90, 1.1) for a in np.linspace(0, 5.6, 9)] + [("standing_stone", 0, -2, 10, .45)],
    "hide": [("watchtower", 0, -2.5, 0, .9), ("crate", 2.9, -.6, 20, 1), ("barrel", -2.8, -1, 0, 1), ("bush", 3.6, -3.4, 0, 1.2)],
    "snares": [("gibbet", 0, -1.8, 90, .8), ("bone_pile", -2, -.4, 0, .6), ("bone_pile", 2.3, -1.4, 80, .55), ("barricade", 3.6, -3, 30, 1)],
    "charcoal": [("tent", -2.6, -2.6, 35, 1), ("campfire", .8, -.6, 0, 1), ("crate", 2.8, -1.8, 20, 1), ("crate", 3, -.6, 60, .8), ("deadtree2", 1, -4.4, 0, .8, .4, (1.35, 0))],
    "cairn": cairn(0, -1.4, 1.5) + cairn(2.4, -2.6, 1.0) + [("fern", -2, -2, 0, 1.2), ("fern", 1.4, -3.8, 90, 1.1)],
    "way": [("ruin_pillar", x, z, 30 * x, .95) for x in (-4.4, -1.5, 1.5, 4.4) for z in (-1.2,)] + [("brazier", 0, -3.4, 0, 1), ("ruin_wall", 0, -5, 0, .9)],
    "snowcamp": [("tent", -3, -2.4, 110, 1), ("tent", 3, -2.6, -110, 1), ("campfire", 0, -1, 0, 1), ("crate", .8, -3.6, 25, 1)],
    "watchers": [("statue", -3.2, -2, 90, .85), ("statue", 3.2, -2, -90, .85), ("lamp_post", 0, -3.6, 0, 1)],
    "books": [("cart", 0, -1.4, 70, 1, .05, (.12, .2)), ("crate", 2.4, .2, 10, 1), ("crate", 2.5, .2, 40, .8, .82), ("crate", -2.4, -.4, 65, 1), ("rock1", -3.4, -2.6, 0, .9)],
    "cairns": cairn(-3.4, -1.2, 1.3) + cairn(3.4, -1.4, 1.3) + [("lamp_post", 0, -1.6, 180, 1)] + cairn(.9, -2, .9),
    "mile": [("statue", 0, -2.2, 0, .9), ("lamp_post", -2.4, -.8, 180, 1), ("lamp_post", 2.4, -.8, 180, 1), ("bush", -2.6, -3, 0, .9), ("bush", 2.7, -3.1, 90, .9)],
    "vines": [("fence", x, z, 0, 1) for z in (-1, -3.4, -5.8) for x in (-3.2, 0, 3.2)] + [("bush", x, z, 60 * x, .6) for z in (-1.5, -3.9, -6.3) for x in (-3.6, -1.4, 1.2, 3.4)] + [("barrel", 5.4, -.8, 0, 1)],
    "stallroad": [("stall", 0, -1.4, 0, 1), ("crate", 2.5, -.4, 15, 1), ("crate", 2.6, -1.6, 50, .9), ("barrel", -2.4, -.7, 0, 1), ("cart", -4.6, -2.8, 40, 1)],
    "banners": [("banner_pole", x, -1.4, 0, 1) for x in (-4.5, -1.5, 1.5, 4.5)] + [("brazier", 0, -2.8, 0, 1)],
    "wellrest": [("well", 0, -2, 0, 1), ("lamp_post", 2.4, -1, 180, 1), ("fence", -3.6, -2.6, 70, 1), ("barrel", 1.9, -3, 0, .9)],
    "beast": [("titan_ribs", 0, -4, 70, .34), ("titan_skull", 3.8, -.9, 150, .3)],
    "lastline": [("barricade", 3.6 * np.sin(a), -4.4 + 3.6 * np.cos(a), np.degrees(a), 1.1) for a in (-.9, -.3, .3, .9)] + [("banner_pole", .6, -3.4, 20, 1, 0, (.16, .1)), ("bone_pile", -1.2, -3, 0, .8), ("bone_pile", 1.8, -4.4, 90, .7)],
    "carts": [("cart", -2.4, -1.6, 30, 1, .1, (0, .5)), ("cart", 2.6, -2.2, 100, 1), ("crate", .2, -.4, 20, 1), ("crate", .7, -3.4, 70, .9), ("barrel", 4.6, -.6, 0, 1)],
    "pyre": [("pyre", 0, -2.6, 0, .8), ("bone_pile", 2.4, -1, 0, .7), ("bone_pile", -2.2, -1.4, 60, .8)],
    "sixgraves": [("grave%d" % (i % 4), (i % 3 - 1) * 2.1, -1.2 - (i // 3) * 2.6, 0, 1.05) for i in range(6)] + [("ruin_pillar", 4.4, -2.6, 0, .8)]}
BYLAND = [["plot", "gallows", "wreck", "vigil", "arch"], ["orchard", "pasture", "picnic", "homestead", "scare"], ["fairy", "hide", "snares", "charcoal", "cairn"], ["way", "snowcamp", "watchers", "books", "cairns"], ["mile", "vines", "stallroad", "banners", "wellrest"], ["beast", "lastline", "carts", "pyre", "sixgraves"]]
VR = np.random.default_rng(77); SIGHTS = []; NAT = ("pine", "snowpine", "oak", "rock", "deadtree", "bush", "fern", "mush", "flowers", "log", "stump", "drift", "reeds")
made = lambda: cKDTree(np.array([[v[0], v[2]] for k, q in INST.items() if not k.startswith(NAT) for v in q]))
def land(p): return int(np.argmin([abs((np.degrees(np.arctan2(p[1], p[0])) - r["ang"] + 180) % 360 - 180) for r in R]))
def stage_ok(p, yaw, sc):
    c, s = np.cos(np.radians(yaw)), np.sin(np.radians(yaw)); q = np.array([[p[0] + e[1] * c + e[2] * s, p[1] - e[1] * s + e[2] * c] for e in sc]); hs = hat(q)
    return (hat(q, SL) < .42).all() and (tree.query(q)[0] > 2.7).all() and np.ptp(hs) < 2.2 and hs.min() > 1.5 and (hat(q, wheat) < .25).all()
def set_scene(p, yaw, k):
    sc = SCENES[k]; c, s = np.cos(np.radians(yaw)), np.sin(np.radians(yaw)); g = land(p); n = sum(1 for q in SIGHTS if q["k"] == k)
    for e in sc: x, z = p[0] + e[1] * c + e[2] * s, p[1] - e[1] * s + e[2] * c; put(e[0], x, z, yaw + e[3], e[4], e[5] if len(e) > 5 else 0, e[6] if len(e) > 6 else (0, 0)); BLOCK.append((x, z, 1.3))
    BLOCK.extend((p[0] + s * t, p[1] + c * t, 3.4) for t in (2.5, 6.5))  # no tree grows between the scene and whoever is meant to see it
    SIGHTS.append(dict(x=float(p[0] + s * .2), z=float(p[1] + c * .2), k=k, n=n, a=float(np.radians(yaw))))
deck = [[], [], [], [], [], []]
def deal(g):
    if not deck[g]: deck[g] = list(VR.permutation(BYLAND[g]))
    return deck[g].pop()
for lone, gap, limit in ((False, 27, 48), (True, 46, 14)):  # first along the roads, then out in the open for those who wander
    pts = np.concatenate(RP)[::3] if not lone else np.stack([VR.uniform(-545, 545, 5000), VR.uniform(-545, 545, 5000)], 1); VR.shuffle(pts); placed = 0; T = made()
    for q in pts:
        if placed >= limit or not 205 < np.hypot(*q) < 548 or np.hypot(*(q - C5)) < 140 or T.query(q)[0] < gap or any(np.hypot(q[0] - s["x"], q[1] - s["z"]) < (44 if not lone else 60) for s in SIGHTS) or any(np.hypot(*(q - z["p"])) < 34 for z in WARDS): continue
        g = land(q); k = deal(g); ok = False
        for t in range(26):
            if lone: p = q + VR.normal(size=2) * 6; yaw = VR.uniform(0, 360)
            else: a = VR.uniform(0, 360); p = q + pol(VR.uniform(7, 11), a); yaw = face(p, RA[tree.query(p)[1]])
            if (lone and tree.query(p)[0] < 26) or not free(p, 4.5) or not stage_ok(p, yaw, SCENES[k]): continue
            set_scene(p, yaw, k); placed += 1; ok = True; break
        if not ok: deck[g].append(k); VR.shuffle(deck[g])
    print("scenes", "in the open" if lone else "by the road", placed)
# signposts: every named place is announced on the road that leads to it
SIGNS = []
for rd, path in zip(ROADS, RP):
    for end, way in ((rd[-1], path[::-1]), (rd[0], path)):
        nm = [q for q in POI.values() if np.hypot(q["x"] - end[0], q["z"] - end[1]) < 3 and not q["id"].startswith("ws")]
        if not nm or any(s["n"] == nm[0]["name"] for s in SIGNS): continue
        for i in range(12, min(len(way) - 1, 26)):
            d = way[i - 1] - way[i]; d = d / np.linalg.norm(d); p = way[i] + np.array([-d[1], d[0]]) * 3.7
            if tree.query(p)[0] > 3.2 and free(p, .8): put("signpost", p[0], p[1], np.degrees(np.arctan2(-d[1], d[0])), 1.05); BLOCK.append((p[0], p[1], .8)); SIGNS.append(dict(x=float(p[0]), z=float(p[1]), yaw=float(np.arctan2(-d[1], d[0])), n=nm[0]["name"])); break
print("signs", len(SIGNS), [s["n"] for s in SIGNS]); print("sights", [sum(land((s["x"], s["z"])) == g for s in SIGHTS) for g in range(6)])
# six plots round the crypt where the necropolis is raised. Chosen without the shared dice so the rest of the world stays put
PLOTS = []; hub = crypt_ + (start - crypt_) / np.linalg.norm(start - crypt_) * 9
for k, off in (("well", (-46, 12)), ("pit", (-60, -2)), ("forge", (-44, 36)), ("library", (46, -4)), ("hall", (62, 14)), ("wall", (44, 34))):
    best = None
    for dx in np.arange(-10, 10.1, 2.5):
        for dz in np.arange(-10, 10.1, 2.5):
            p = start + np.array(off) + (dx, dz); g = np.stack(np.meshgrid(np.arange(-6, 6.1, 3), np.arange(-6, 6.1, 3)), -1).reshape(-1, 2) + p
            if tree.query(p)[0] < 11 or np.hypot(*(p - start)) < 42 or hat(p) < 2 or any(np.hypot(p[0] - s["x"], p[1] - s["z"]) < 13 for s in SIGHTS) or any(np.hypot(*(p - q["p"])) < 14 for q in PLOTS): continue
            c = np.ptp(hat(g)) + .03 * np.hypot(dx, dz)
            if best is None or c < best[0]: best = (c, p)
    PLOTS.append(dict(k=k, p=best[1], drop=float(best[0])))
print("plots", [(q["k"], [round(float(v)) for v in q["p"]], round(q["drop"], 1)) for q in PLOTS])
# six doors into the ground, one to a land. Placed without the shared dice, on open ground a short walk from a road
BARROWS = []
for r_, (ang, rad) in enumerate(((104, 425), (146, 392), (206, 420), (262, 408), (322, 398), (38, 402))):
    best = None
    for da in np.arange(-16, 16.1, 2.0):
        for dr in np.arange(-70, 70.1, 7):
            p = pol(rad + dr, ang + da); road = tree.query(p)[0]
            if road < 20 or road > 70 or hat(p) < 2.5 or any(np.hypot(p[0] - s["x"], p[1] - s["z"]) < 26 for s in SIGHTS) or any(np.hypot(*(p - np.array([q["x"], q["z"]]))) < q["r"] + 26 for q in POI.values()) or any(np.hypot(*(p - q["p"])) < 24 for q in PLOTS): continue
            g = np.stack(np.meshgrid(np.arange(-9, 9.1, 3), np.arange(-9, 9.1, 3)), -1).reshape(-1, 2) + p; c = np.ptp(hat(g)) + .012 * abs(road - 34)
            if best is None or c < best[0]: best = (c, p, tree.data[tree.query(p)[1]])
    c, p, rd = best; BARROWS.append(dict(p=p, yaw=float(np.radians(face(p, np.array(rd)))), drop=float(c)))
print("barrows", [([round(float(v)) for v in q["p"]], round(q["drop"], 1)) for q in BARROWS])
def seg(a, b): d = b - a; t = np.clip(((X - a[0]) * d[0] + (Z - a[1]) * d[1]) / (d @ d), 0, 1); return np.hypot(X - a[0] - d[0] * t, Z - a[1] - d[1] * t)
for q in PLOTS:
    worn = np.maximum(1 - ss(5.5, 8.5, np.hypot(X - q["p"][0], Z - q["p"][1]) + mid * .8), (1 - ss(1.1, 2.6, seg(hub + np.sign(q["p"][0] - hub[0]) * np.array([13, 0]), q["p"]) + mid * .7)) * .9); dens = dens * (1 - worn * .95); dirt = np.maximum(dirt, worn * .75 * (1 - rock))
for q in BARROWS:
    fw = np.array([np.sin(q["yaw"]), np.cos(q["yaw"])]); worn = 1 - ss(2.5, 6.5, np.hypot(X - q["p"][0] - fw[0] * 4, Z - q["p"][1] - fw[1] * 4) + mid * .9); dens = dens * (1 - np.maximum(worn, 1 - ss(5, 7.5, np.hypot(X - q["p"][0] + fw[0] * 3, Z - q["p"][1] + fw[1] * 3))) * .95); dirt = np.maximum(dirt, worn * .8 * (1 - rock))
# people have stood here: the grass is worn away around each scene and each sign
for s in SIGHTS + SIGNS:
    big = "k" in s; d = np.hypot(X - s["x"] + (np.sin(s["a"]) * 2.2 if big else 0), Z - s["z"] + (np.cos(s["a"]) * 2.2 if big else 0)) + mid * .7; worn = 1 - (ss(3.0, 5.6, d) if big else ss(.5, 1.6, d)); dens = dens * (1 - worn * .94); dirt = np.maximum(dirt, worn * .55 * (1 - snow) * (1 - cob) * (1 - rock))
COVER = "".join(str(int(a) + 2 * int(b)) for a, b in zip(cover8((np.clip(dens, 0, 1) > .02) & (H > .5)), cover8((wheat > .4) & (H > .5))))  # where grass (1) and wheat (2) grow, in 8 m squares
img("splat0", np.stack([dirt, rock, snow, cob], -1)); img("splat1", np.stack([ash, wheat, fl, np.ones_like(H)], -1)); img("biome", np.concatenate([np.clip(tint * .75, 0, 1), np.clip(dens, 0, 1)[..., None]], -1))
# forests and rocks
def scatter(names, n, mask, r, smin=.8, smax=1.25, sl=.75, gapr=1.0, sink=.1):
    bt = cKDTree(np.array([b[:2] for b in BLOCK])); br = np.array([b[2] for b in BLOCK]); P = RN.uniform(-W / 2 + 6, W / 2 - 6, (n * 26, 2)); m = hat(P, mask) > RN.random(len(P)); P = P[m]; P = P[(hat(P, SL) < sl) & (hat(P) > 1.2) & (tree.query(P)[0] > r + 2.4)]; near = bt.query_ball_point(P, 34); P = P[[all(np.hypot(*(p - BLOCK[j][:2])) > br[j] + r for j in q) for p, q in zip(P, near)]]; keep_ = []; t = {}
    for p in P:
        c = tuple((p // max(gapr, .5)).astype(int))
        if any((c[0] + i, c[1] + j) in t and np.hypot(*(t[(c[0] + i, c[1] + j)] - p)) < gapr for i in (-1, 0, 1) for j in (-1, 0, 1)): continue
        t[c] = p; keep_.append(p)
        if len(keep_) >= n: break
    for p in keep_: put(str(names[RN.integers(len(names))]), p[0], p[1], RN.uniform(0, 360), RN.uniform(smin, smax), -sink, tuple(RN.normal(size=2) * .03))
    return len(keep_)
clr = np.ones_like(H)
for p in (start, keep, cha, lod, obs, col, tit, sto, weir, fair, saw, harb, kings, eng): clr *= ss(30, 40, np.hypot(X - p[0], Z - p[1]))
clr *= ss(122, 130, dc); fo = np.clip(.5 + mid * .5, 0, 1); inr = (RAD > 190) & (rim < .75); cnt = {}
cnt["pine"] = scatter(["pine0", "pine1", "pine2"], 2700, wts[2] * clr * np.clip(fo + .35, 0, 1) * inr, 1.0, .8, 1.3, 1.15, 3.0); cnt["pine_rim"] = scatter(["pine0", "pine1", "pine2"], 1300, np.clip(wts[0] * .25 + wts[1] * .5 + wts[4] * .6, 0, 1) * ss(.2, .6, RID / 40 + rim) * clr, 1.0, .7, 1.2, 1.3, 3.4); cnt["snow"] = scatter(["snowpine0", "snowpine1"], 900, wts[3] * clr * fo * .8 * inr * ss(150, 125, H), 1.0, .8, 1.25, 1.0, 3.6)
cnt["dead"] = scatter(["deadtree0", "deadtree1", "deadtree2"], 620, (wts[0] * .55 * fo + wts[5] * .28 + wts[2] * .05) * clr * inr, 1.2, .7, 1.25, .8, 5); cnt["oak"] = scatter(["oak0", "oak1"], 560, (wts[1] * .3 * fo + wts[4] * .55 * fo + wts[0] * .06) * clr * inr * (1 - np.clip(wheat * 2, 0, 1)), 1.4, .8, 1.35, .7, 6); cnt["bush"] = scatter(["bush"], 1500, (wts[1] * .5 + wts[4] * .7 + wts[0] * .35 + wts[2] * .3) * fo * inr * (1 - wheat) * clr, .4, .7, 1.4, .8, 1.5); cnt["fern"] = scatter(["fern"], 2200, wts[2] * fo * inr, .2, .8, 1.5, .8, 1.0); cnt["mush"] = scatter(["mushrooms"], 320, (wts[2] * .4 + wts[0] * .35) * fo * inr, .3, .8, 1.6, .6, 3)
cnt["rock"] = scatter(["rock0", "rock1", "rock1", "rock2"], 1500, np.clip(.12 + rock * .8 + wts[3] * .25 + wts[5] * .3, 0, 1) * (RAD > 165) * clr, .8, .7, 1.4, 1.6, 2.6, .35); cnt["crag"] = scatter(["rock3", "rock2"], 460, np.clip(ss(8, 30, RID) + rim * .5, 0, 1), 2.4, .8, 1.7, 2.5, 6, 1.2)
cnt["poppy"] = scatter(["flowers0", "flowers2", "flowers2"], 900, (wts[1] * .8 + wts[4] * .9) * np.clip(-fo + .75, 0, 1) * inr * (1 - wheat) * (1 - cob), .2, .9, 1.7, .6, 1.4, 0); cnt["bell"] = scatter(["flowers1"], 420, (wts[0] * .6 + wts[2] * .7) * np.clip(-fo + .7, 0, 1) * inr * (1 - cob), .2, .9, 1.6, .6, 1.6, 0)
cnt["log"] = scatter(["log"], 90, wts[2] * inr * clr + wts[0] * .12 * inr * clr, 1.6, .8, 1.25, .5, 9, .05); cnt["stump"] = scatter(["stump"], 120, wts[2] * inr * clr, .8, .7, 1.2, .5, 7, .05); cnt["drift"] = scatter(["drift"], 240, wts[3] * inr * snow * clr, 1.2, .8, 1.8, .6, 5, .1); cnt["reeds"] = scatter(["reeds"], 700, (wts[0] + wts[1] * .5 + wts[2] * .5 + wts[4] * .3) * ss(6, 2, H) * (RAD > 70), .3, .7, 1.35, 1.0, 1.0, .05)
IN_TOWN = np.prod([ss(r_ - 3, r_, np.hypot(X - p[0], Z - p[1])) for p, r_ in ((dun, 30), (har, 38), (col, 36))], 0)
for k in list(INST):  # no boulder sits in a market square
    if k.startswith(("rock", "bush")): INST[k] = [v for v in INST[k] if hat((v[0], v[2]), IN_TOWN) > .5]
for k in list(INST):  # nothing wild is left growing on a plot or on the way to it
    if k.startswith(NAT): INST[k] = [v for v in INST[k] if all(np.hypot(v[0] - q["p"][0], v[2] - q["p"][1]) > (9.5 if "k" in q else 11.5) for q in PLOTS + BARROWS)]
def off(v, q): a = hub + np.sign(q["p"][0] - hub[0]) * np.array([13, 0]); d = q["p"] - a; w = np.array([v[0], v[2]]); return np.hypot(*(w - a - d * np.clip((w - a) @ d / (d @ d), 0, 1)))
INST["iron_fence"] = [v for v in INST["iron_fence"] if np.hypot(v[0] - start[0], v[2] - start[1]) > 36 or all(off(v, q) > 2.4 for q in PLOTS)]  # a way through the graveyard fence wherever a path crosses it
print(cnt, {k: len(v) for k, v in INST.items()})

# ------------------------------------------------------------------ enemy camps. t = types: p peasant q hooded w woman g guard a archer c cleric k knight m mage h hound
CAMPS = []
def camp(k, p, units, lv, reg, r=9, boss=None, tag=None): CAMPS.append(dict(id=k, x=float(p[0]), z=float(p[1]), units=units, lv=lv, region=reg, r=r, boss=boss, tag=tag or k))
camp("yard", start + [15, 6], "qp", 1, 0, 5); camp("road0", pol(450, 88), "pq", 1, 0, 5); camp("dun1", dun + [-12, 8], "pqw", 2, 0, 7); camp("dun2", dun + [12, -9], "pgw", 2, 0, 7); camp("dun3", dun + [0, 0], "ggap", 3, 0, 8); camp("toll", chk, "gga", 3, 0, 7); camp("oldchapel", ruin, "cgg", 4, 0, 7); camp("road1", pol(330, 88), "ga", 3, 0, 6); camp("keepyard", keep + kd * 12, "ggaa", 4, 0, 8); camp("pass1", pol(408, 114), "gghh", 4, 0, 7)
camp("har0", pol(425, 134), "ppq", 5, 1, 7); camp("mill0", mills[0], "ppqh", 5, 1, 8); camp("mill1", mills[1], "gpqa", 6, 1, 8); camp("har1", har + [-18, 6], "pqww", 6, 1, 8); camp("har2", har + [16, 10], "ggap", 7, 1, 8); camp("har3", har + [0, -14], "ggcaa", 7, 1, 9); camp("mill2", mills[2], "ggaq", 7, 1, 8); camp("chapelyard", cha + cdr * 14, "cggc", 8, 1, 9); camp("pass2", pol(412, 173), "gghhc", 9, 1, 8); camp("fields", pol(360, 167), "pphg", 7, 1, 8)
camp("bp0", pol(440, 190), "hhh", 10, 2, 7); camp("trapper", trp, "aagh", 10, 2, 8); camp("kennels", den, "hhhha", 11, 2, 9); camp("stones", sto, "caag", 12, 2, 8); camp("outpost", out_, "aagghk", 13, 2, 9); camp("bp1", pol(350, 208), "ahha", 12, 2, 8); camp("lodgeyard", lod + ld * 13, "aahhg", 13, 2, 9); camp("pass3", pol(408, 232), "kgaa", 14, 2, 8)
camp("fs0", pol(360, 250), "mgg", 15, 3, 7); camp("lens0", lens[0], "mmgg", 15, 3, 8); camp("lens1", lens[1], "mmka", 16, 3, 8); camp("lens2", lens[2], "mkgg", 17, 3, 8); camp("col1", col + [-8, 8], "mmkc", 17, 3, 9); camp("col2", col + [10, -6], "kkmc", 18, 3, 9); camp("obsyard", obs + od * 13, "mmkk", 18, 3, 8); camp("pass4", pol(402, 291), "kkcm", 19, 3, 8)
camp("dh0", pol(400, 312), "kkgg", 20, 4, 8); camp("barracks", brk, "kkkaac", 21, 4, 10); camp("light", vil5, "ppggcm", 20, 4, 9); camp("gate1", gate + wdir * 16, "kkggaa", 21, 4, 9); camp("street1", C5 + wdir * 82, "kkaac", 22, 4, 8); camp("street2", C5 + wdir * 50, "kkmcg", 22, 4, 8); camp("plaza", plaza - wdir * 6, "kkkmmc", 23, 4, 11)
camp("ash0", pol(395, 48), "ggh", 12, 5, 7); camp("bone0", bones[0], "kggc", 13, 5, 8); camp("bone1", bones[1], "kkaa", 15, 5, 8); camp("bone2", bones[2], "kkcm", 16, 5, 8); camp("titanwatch", tit + pol(17, 120), "kkcc", 17, 5, 8); camp("ash1", pol(470, 24), "kgah", 15, 5, 8)
camp("weir", weir * 1.06, "ggaap", 4, 0, 9); camp("fair", fair * 1.09, "gpqa", 8, 1, 9); camp("sawyer", saw * 1.04, "aggq", 13, 2, 9); camp("harbour", harb * 1.1, "jgajg", 17, 3, 10); camp("kings", kings * 1.06, "kkcgg", 22, 4, 9); camp("engine", eng * 1.05, "gkfag", 15, 5, 9)
BOSS = dict(hale=[*(keep - kd * 3)], elowen=[*(cha - cdr * 2)], bram=[*(lod - ld * 2)], ysolde=[*(obs - od * 2)], cassian=[*(C5 - wdir * 14)], mother=[*(C5 - wdir * 10)])
mp = lambda d: {k: ([float(x) for x in v] if isinstance(v, (list, np.ndarray)) else v) for k, v in d.items()}
print("barrow to nearest camp", [round(min(np.hypot(q["p"][0] - c["x"], q["p"][1] - c["z"]) for c in CAMPS)) for q in BARROWS])
json.dump(dict(size=W, n=N, cover=COVER, sights=SIGHTS, signs=SIGNS, barrows=[dict(x=float(q["p"][0]), z=float(q["p"][1]), yaw=q["yaw"]) for q in BARROWS], jetties=[dict(x=float(q["a"][0]), z=float(q["a"][1]), ux=float(q["u"][0]), uz=float(q["u"][1]), L=q["L"]) for q in JET], plots=[dict(k=q["k"], x=float(q["p"][0]), z=float(q["p"][1]), yaw=float(np.radians(face(q["p"], hub)))) for q in PLOTS], regions=R, pois=list(POI.values()), camps=CAMPS, shrines=[mp(s) for s in SHR], chests=[mp(c) for c in CH], wards=[dict(id=q["id"], x=float(q["p"][0]), z=float(q["p"][1]), yaw=float(np.radians(-q["a"])), to=q["to"], frm=q["frm"], level=q["level"]) for q in WARDS], bosses={k: [float(v[0]), float(v[1])] for k, v in BOSS.items()}, grave=[float(GR[0]), float(GR[1])], wdir=[float(wdir[0]), float(wdir[1])], c5=[float(C5[0]), float(C5[1])], roads=[[[round(float(a), 1), round(float(b), 1)] for a, b in s[::4]] for s in RP], inst={k: len(v) for k, v in INST.items()}), open(f"{OUT}/world.json", "w"))
pack("inst", np.concatenate([np.array(v, "<f4").ravel() for v in INST.values()]), 512)
# parchment map
lit = np.clip(.62 + (gx * .6 + gz * .8) * -.35, .2, 1.1); base = np.array((.72, .62, .45)); c = np.tile(base, (N, N, 1)) * lit[..., None]; c = c * (1 - .28 * (wts[2] * fo)[..., None]) ; c = c * (1 - snow[..., None] * .5) + np.array((.86, .84, .8)) * snow[..., None] * .5 * lit[..., None]; c = c * (1 - .35 * ash[..., None]); water = 1 - ss(-.3, .6, H); c = c * (1 - water[..., None]) + np.array((.3, .36, .38)) * water[..., None]; edge = np.abs(H) < .5; c[edge] *= .5; rl = (1 - ss(1.2, 2.6, RD)) * (1 - water); c = c * (1 - rl[..., None] * .62) + np.array((.3, .17, .1)) * rl[..., None] * .62; c = c + (noise(2, 4, 300, 9) * .02)[..., None]; v = np.clip(1.12 - (np.maximum(np.abs(X), np.abs(Z)) / 640) ** 6 * .7, 0, 1); img("map", c * v[..., None])
print("H", H.min(), H.max(), "max road slope", float(np.max(np.abs(np.gradient(np.concatenate(RH)))[np.r_[0:200]])), "camps", len(CAMPS), sum(len(q["units"]) for q in CAMPS))

mx = [float(np.max(np.abs(np.diff(hat(p[::2]))) / np.maximum(np.linalg.norm(np.diff(p[::2], axis=0), axis=1), .5))) for p in RP]; print("steepest slope on each road:", [round(m, 2) for m in mx])
import subprocess, shutil  # the mountains are roughened afterwards, on a finished world
os.makedirs(os.path.join(os.path.dirname(os.path.abspath(__file__)), "raw"), exist_ok=True)
for n in ("height", "inst"): shutil.copy(f"{OUT}/{n}.zst", os.path.join(os.path.dirname(os.path.abspath(__file__)), "raw", n + ".zst"))
subprocess.run([sys.executable, os.path.join(os.path.dirname(os.path.abspath(__file__)), "crags.py")], check=True)

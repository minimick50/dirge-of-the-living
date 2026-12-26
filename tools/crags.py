"""Crags. The mountains come out of mountains.py as rain would leave soft ground: true ridges, but smooth, and from far off plain cones.
This breaks them the way rock breaks: buttresses and gullies along the fall of the slope, ledges where the beds are hard, and torn tops.
Only where nobody can stand: whatever can be walked to from the grave you climbed out of is left as it is, to the millimetre, and so is
everything within a few paces of it. Works on the finished height map, and carries along whatever grows up there.
    python crags.py          writes data/height.zst and data/inst.zst from the untouched copies that world_gen.py leaves in tools/raw, and is run by it
    python crags.py look F   writes a before and after picture to F and nothing else"""
import sys, os, json, numpy as np, zstandard
from scipy.ndimage import label, distance_transform_edt, gaussian_filter, map_coordinates
HERE = os.path.dirname(os.path.abspath(__file__)); D = os.path.join(HERE, "..", "game", "data"); RAW = os.path.join(HERE, "raw")
W = json.load(open(f"{D}/world.json")); N, S = W["n"], float(W["size"]); CELL = S / (N - 1); STEEP = 1.12  # you slide off anything steeper than 1.02
def unpack(p): return np.frombuffer(zstandard.ZstdDecompressor().decompress(open(p, "rb").read(), max_output_size=1 << 27), "<f4").astype(float)
def pack(p, a, q): open(p, "wb").write(zstandard.ZstdCompressor(level=22).compress((np.round(np.asarray(a, float) * q) / q).astype("<f4").tobytes()))
PUSH, TOP = .5, 5.6  # pushed any harder, the rock folds over itself, and that leaves walls a hundred metres high between two points of the map
def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def at(A, x, z): return map_coordinates(A, [(np.asarray(z) / S + .5) * (N - 1), (np.asarray(x) / S + .5) * (N - 1)], order=1, mode="nearest")

def noise(x, z, wave, seed):
    """smooth, from -1 to 1, a hill about every `wave` metres; x and z may be bent beforehand"""
    n = int(S / wave) + 8; g = np.random.default_rng(seed).uniform(-1, 1, (n, n)); return map_coordinates(g, [z / wave % (n - 3) + 1, x / wave % (n - 3) + 1], order=3, mode="wrap").clip(-1.2, 1.2)
def ridge(x, z, wave, seed): return 1 - np.abs(noise(x, z, wave, seed)) * 1.6

def free(H):
    """metres to the nearest ground that you can walk to"""
    gz, gx = np.gradient(H, CELL); s = np.hypot(gx, gz); ok = s < STEEP; lab, _ = label(ok, np.ones((3, 3))); st = W["pois"][0]; k = lab[int(round((st["z"] / S + .5) * (N - 1))), int(round((st["x"] / S + .5) * (N - 1)))]
    return distance_transform_edt(lab != k) * CELL, s
def lean(A, k, may, turns=160):
    """no wall steeper than k (up over along), by cutting back from its foot: nothing is raised. A face that goes straight up has no room on it for ledges, light or grass, and looks like a hole cut in the sky"""
    A = np.pad(A, 1, constant_values=1e9); st = np.pad(k * CELL, 1); may = np.pad(may, 1)  # nothing lies beyond the edge of the map
    for i in range(turns):
        B = A.copy()
        for dz, dx in ((0, 1), (1, 0), (1, 1), (1, -1)):
            w = np.hypot(dz, dx)
            for g in (1, -1): q = np.roll(A, (dz * g, dx * g), (0, 1)); B = np.minimum(B, q + st * w)
        B = np.where(may, B, A)
        if np.abs(B - A).max() < .01: break
        A = B
    return A[1:-1, 1:-1]
def crags(H):
    d, s = free(H); X, Z = np.meshgrid((np.arange(N) / (N - 1) - .5) * S, (np.arange(N) / (N - 1) - .5) * S)
    m = ss(3, 17, d); far = ss(18, 60, d); out = np.zeros((2, N, N))
    for wave, push, sd in ((41, 8.5, 21), (19, 5.0, 23), (9, 2.4, 25), (5, 1.1, 27)):  # a wall this steep hardly shows a hump on it: it has to be pushed in and out
        for q in (0, 1): out[q] += (np.abs(noise(X, Z, wave, sd + q * 40)) * 2.4 - .8) * push * np.sign(noise(X, Z, 230, 31 + q) + 1e-6) if wave > 15 else noise(X, Z, wave, sd + q * 40) * push
    H0 = H; H = at(H, X + out[0] * m * PUSH, Z + out[1] * m * PUSH)
    wx = X + noise(X, Z, 70, 1) * 16 + noise(X, Z, 23, 2) * 5; wz = Z + noise(X, Z, 70, 3) * 16 + noise(X, Z, 23, 4) * 5
    big = ridge(wx, wz, 74, 5) * 15 * far; mid = ridge(wx, wz, 33, 6) * 6.5; low = ridge(wx, wz, 14.5, 7) * 2.7; fine = ridge(X + noise(X, Z, 9, 8) * 2, Z, 6.4, 9) * 1.1
    rough = .45 + .55 * ss(-.5, .5, noise(X, Z, 120, 10)); A = H + m * (big - 6.5 * far + (mid - 2.6 + low - 1.1) * rough + fine - .4)
    gap = 15 + 5 * noise(X, Z, 160, 11); tilt = X * .10 + Z * .06 + noise(X, Z, 48, 12) * 5; v = (A + tilt) / gap; f = v - np.floor(v); step = (np.floor(v) + ss(.42, .94, f)) * gap - tilt  # a hard bed every fifteen metres or so
    hard = m * ss(.55, 1.2, gaussian_filter(s, 2)) * (.30 + .30 * noise(X, Z, 90, 13)).clip(0, .6); A = A * (1 - hard) + step * hard; A = lean(A, TOP + 1.1 * noise(X, Z, 31, 53), m > 0)
    edge = np.minimum(np.minimum(X + S / 2, S / 2 - X), np.minimum(Z + S / 2, S / 2 - Z)); return np.where(d > 0, H0 + (A - H0) * ss(0, 6, edge), H0), d
def shade(H, l=(-.6, .55, -.58)): gz, gx = np.gradient(H, CELL); n = np.stack([-gx, np.ones_like(H), -gz], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True); return (n @ (np.array(l) / np.linalg.norm(l))).clip(0, 1)
if __name__ == "__main__":
    if not os.path.exists(f"{RAW}/height.zst"): sys.exit("The ground in data/ has its crags already. To make them again, run world_gen.py first.")
    H = unpack(f"{RAW}/height.zst").reshape(N, N); A, d = crags(H); print("can be walked to: %.1f%% of the land. Changed: %.1f%%. Highest before %.0f, after %.0f. Most added %.1f, most taken %.1f" % ((d == 0).mean() * 100, (np.abs(A - H) > .01).mean() * 100, H.max(), A.max(), (A - H).max(), (A - H).min()))
    if len(sys.argv) > 2:
        from PIL import Image
        Image.fromarray((np.concatenate([shade(H), shade(A), np.where(d == 0, .25, 1) * shade(H)], 1) * 255).astype("uint8")).save(sys.argv[2]); sys.exit()
    I = unpack(f"{RAW}/inst.zst").reshape(-1, 7); dy = at(A, I[:, 0], I[:, 2]) - at(H, I[:, 0], I[:, 2]); print("moved with the ground: %d of %d things" % ((np.abs(dy) > .01).sum(), len(I))); I[:, 1] += dy; pack(f"{D}/height.zst", A, 128); pack(f"{D}/inst.zst", I, 512)
    for n in ("height", "inst"): print(n, os.path.getsize(f"{RAW}/{n}.zst"), "->", os.path.getsize(f"{D}/{n}.zst"))

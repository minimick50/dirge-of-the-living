"""Seamless textures from filtered noise and voronoi cells, plus the face mask for skin."""
import sys
from multiprocessing import Pool
import numpy as np
from PIL import Image
from scipy.spatial import cKDTree
from scipy.ndimage import gaussian_filter, map_coordinates
OUT = sys.argv[1]


def fbm(n, beta=2.0, lo=1, hi=None, seed=0, ax=1.0, ay=1.0):
    """tileable fractal noise in 0..1; ax/ay stretch it"""
    r = np.random.default_rng(seed); fx = np.fft.fftfreq(n) * n * ax; fy = np.fft.fftfreq(n) * n * ay
    f = np.hypot(*np.meshgrid(fx, fy)); a = np.where((f >= lo) & (f <= (hi or n)), np.maximum(f, 1e-9) ** (-beta / 2), 0)
    x = np.fft.ifft2(np.fft.fft2(r.normal(size=(n, n))) * a).real; x = (x - x.mean()) / x.std(); return np.clip(x * .2 + .5, 0, 1)


def vor(n, cells, seed=0, jitter=1.0, sx=1, sy=1, k=2):
    r = np.random.default_rng(seed); gx, gy = cells * sx, cells * sy; p = np.stack(np.meshgrid(np.arange(gx), np.arange(gy)), -1).reshape(-1, 2) + .5 + (r.random((gx * gy, 2)) - .5) * jitter
    p = p / [gx, gy]; ids = np.arange(len(p)); P = np.concatenate([p + [a, b] for a in (-1, 0, 1) for b in (-1, 0, 1)]); I = np.tile(ids, 9); q = np.stack(np.meshgrid((np.arange(n) + .5) / n, (np.arange(n) + .5) / n), -1).reshape(-1, 2)
    s = np.array([gx, gy], float); d, i = cKDTree(P * s).query(q * s, k=k); return d[:, 0].reshape(n, n), d[:, 1].reshape(n, n), I[i[:, 0]].reshape(n, n), len(p)


def bricks(n, cols, rows, gap=.06, off=.5, seed=0, warp=0.0, rnd=.2):
    r = np.random.default_rng(seed); y, x = np.mgrid[0:n, 0:n] / n
    if warp: x = x + (fbm(n, 3, 1, 12, seed + 7) - .5) * warp; y = y + (fbm(n, 3, 1, 12, seed + 8) - .5) * warp
    v = y * rows; j = np.floor(v).astype(int) % rows; u = x * cols + (j % 2) * off + r.uniform(-rnd, rnd, rows)[j] * .5; i = np.floor(u).astype(int) % cols; fu, fv = u % 1, v % 1
    asp = (n / cols) / (n / rows); d = np.minimum(np.minimum(fu, 1 - fu) * asp, np.minimum(fv, 1 - fv)); h = np.clip(d / gap, 0, 1); h = h * h * (3 - 2 * h); return h, r.random((rows, cols))[j, i], r.random((rows, cols))[j, i] * 0 + r.random((rows, cols))[j, i], fu, fv


def normal(h, s):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * s; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * s; l = np.sqrt(gx * gx + gy * gy + 1); return np.stack([-gx / l, gy / l, 1 / l], -1) * .5 + .5


def lerp(a, b, t): t = np.asarray(t)[..., None]; return np.array(a) * (1 - t) + np.array(b) * t
def save(name, rgb, a=None):
    x = rgb if a is None else np.concatenate([rgb, np.clip(a, 0, 1)[..., None]], -1); Image.fromarray((np.clip(x, 0, 1) * 255 + .5).astype("uint8")).save(f"{OUT}/{name}.webp", lossless=True, quality=100, method=6, exact=True)
GROUND = ("grass", "dirt", "rock", "snow", "cobble", "ash")  # only ground blends by height, so only ground keeps height in alpha
def put(name, alb, h, rough, s=6.0, ao=1.0):
    """albedo, with height in alpha where the ground shader reads it; normal in red and green, with roughness in alpha where it varies.
    Blue is never read. A single roughness for the whole surface belongs in Mats.ROUGH, not in a million pixels."""
    c = np.clip(1 - np.clip(gaussian_filter(h, 6, mode="wrap") - h, 0, 1) * 2.6 * ao, .25, 1); save(name + "_a", alb * c[..., None], h if name in GROUND else None)
    n = normal(h, s * len(h) / 512); n[..., 2] = 1; save(name + "_n", n, rough if np.ndim(rough) else None)


T = {}
def tex(f): T[f.__name__] = f; return f
N = 1024
@tex
def noise():
    n = 512; a, b, i, k = vor(n, 9, 3); save("noise", np.stack([fbm(n, 2.4, 1, 60, 1), fbm(n, 1.4, 6, 200, 2), np.clip((b - a) * 2.2, 0, 1)], -1), fbm(n, 3.4, 1, 8, 5))
@tex
def cloth():
    n = 512; y, x = np.mgrid[0:n, 0:n] / n * 2 * np.pi; w = np.sin(x * 64) * np.where(np.sin(y * 32) > 0, 1, .4) * .5 + np.sin(y * 64) * np.where(np.sin(x * 32) > 0, .4, 1) * .5; h = w * .22 + fbm(n, 2.2, 2, 90, 4) * 1.1; save("cloth_n", normal(h, 2.2), .55 + fbm(n, 2, 2, 60, 5) * .4)
    # leather: a fine grain, larger where it has been stretched, and the creases that come of being worn
    a, b, i, k = vor(n, 74, 5); g = np.clip(b - a, 0, .42) * (.55 + .7 * fbm(n, 2.6, 1, 9, 61)); cr = sum(np.clip(1 - np.abs(fbm(n, 2.3, 2, 26, q) - .5) * 30, 0, 1) * np.clip(fbm(n, 2.8, 1, 6, q + 9) * 3 - 1.2, 0, 1) for q in (62, 63)); h = g * 1.35 + fbm(n, 2.2, 2, 40, 6) * 1.1 - np.clip(cr, 0, 1) * .42; save("leather_n", normal(gaussian_filter(h, .5, mode="wrap"), 2.6), np.clip(.42 + fbm(n, 2.2, 1, 40, 64) * .30 - g * .25 + cr * .15, 0, 1))
    h = fbm(n, 1.6, 8, 256, 7, 1, .04) * .5 + fbm(n, 2.6, 1, 40, 8) * .9; d = np.clip(fbm(n, 2.2, 3, 90, 9) * 3 - 1.75, 0, 1); save("metal_n", normal(h - d * .1, 1.8), .26 + d * .2 + fbm(n, 2, 2, 80, 10) * .22)
    a, b, i, k = vor(n, 40, 11); h = fbm(n, 2.4, 1, 120, 12) * 1.4 - np.clip(.18 - a, 0, 1) * 1.8 * (np.random.default_rng(1).random(k)[i] > .6); cr = np.clip(1 - np.abs(fbm(n, 2.2, 2, 30, 13) - .5) * 34, 0, 1) * (fbm(n, 3, 1, 8, 14) > .52); save("bone_n", normal(h - cr * .5, 3), .5 + fbm(n, 2, 2, 40, 3) * .35)
@tex
def quilt():
    """a padded coat: tubes from the neck down, stuffed, and sewn between. The seams pull the cloth into small folds"""
    n = 512; y, x = np.mgrid[0:n, 0:n] / n; m = 11; wob = (fbm(n, 2.6, 1, 6, 71) - .5) * .018; u = (x + wob) * m; q = np.abs(u - np.floor(u) - .5) * 2; k = np.floor(u).astype(int) % m; r = np.random.default_rng(72); fat = r.uniform(.8, 1.15, m)[k]; tube = np.sqrt(np.clip(1 - q ** 2.6, 0, 1)) * fat; near = np.clip((q - .35) / .65, 0, 1)
    pull = np.sin(y * 2 * np.pi * 46 + r.uniform(0, 6.28, m)[k] + np.sign(u - np.floor(u) - .5) * q * 1.6) * near * (1 - q ** 8) * .10; lump = (fbm(n, 2.4, 3, 22, 73) - .5) * .8; st = (np.abs(np.mod(y * 92, 1) - .5) < .28) & (q > .955); X, Y = x * 2 * np.pi, y * 2 * np.pi; w = np.sin(X * 128) * np.where(np.sin(Y * 64) > 0, 1, .4) * .5 + np.sin(Y * 128) * np.where(np.sin(X * 64) > 0, .4, 1) * .5
    h = tube * 6.2 + pull * 6 + lump + w * .10 + gaussian_filter(st.astype(float), .7, mode="wrap") * 1.0; save("quilt_n", normal(h, 1.15), np.clip(.80 - tube * .10 + near * .16, 0, 1))
@tex
def mail():
    """every ring goes through four others. Rows lean one way and the next the other"""
    n = 512; y, x = np.mgrid[0:n, 0:n] / n; C_, R_ = 11, 18; px, py = 1 / C_, 1 / R_; H = np.full((n, n), -.9); r = np.random.default_rng(74)
    for di in range(-2, 3):
        i = np.floor(y / py).astype(int) + di; odd = i % 2
        for dj in range(-1, 3):
            j = np.floor(x / px - .5 * odd).astype(int) + dj; cx, cy = (j + .5 * odd) * px, i * py; dx, dy = (x - cx) / px, (y - cy) / px; d = np.hypot(dx, dy * 1.06); t = d - .415; ring = np.sqrt(np.clip(1 - (t / .105) ** 2, 0, 1)); z = ring * .105 + dy * np.where(odd == 1, .30, -.30) + .02 * np.sin(j * 7.1 + i * 3.7); H = np.where(np.abs(t) < .105, np.maximum(H, z), H)
    hole = H < -.5; h = np.where(hole, H[~hole].min() - .06, H); h = gaussian_filter(h, .8, mode="wrap") * n / C_ * .55; rough = np.where(hole, 1.0, .34 + .12 * fbm(n, 2, 2, 40, 75)); save("mail_n", normal(h, .8), gaussian_filter(rough, .7, mode="wrap"))
@tex
def grass():
    a, b, i, k = vor(N, 60, 1, sx=1, sy=1); bl = fbm(N, 1.2, 20, 400, 2, 1, .25) * .6 + fbm(N, 1.2, 20, 400, 3, .3, 1) * .6; h = bl * .9 + fbm(N, 2.4, 2, 40, 4) * .3; c = lerp((.10, .13, .05), (.3, .34, .15), np.clip(h * 1.5 - .55, 0, 1)); c = c * (.75 + fbm(N, 2.6, 2, 20, 5)[..., None] * .5); put("grass", c, h, .93, 5)
@tex
def dirt():
    a, b, i, k = vor(N, 46, 6); r = np.random.default_rng(2).random(k)[i]; peb = np.clip(.36 - a, 0, 1) * 2.6 * (r > .72); h = fbm(N, 2.0, 2, 300, 7) * .8 + peb * .55; c = lerp((.15, .105, .075), (.33, .25, .18), fbm(N, 2.2, 2, 200, 8)); c = c * (1 - (peb > .1)[..., None]) + lerp((.20, .165, .13), (.31, .26, .205), r) * (peb > .1)[..., None]; put("dirt", c, h, .92, 7)
@tex
def rock():
    a, b, i, k = vor(N, 7, 8, sx=1, sy=2); r = np.random.default_rng(4).random(k)[i]; e = np.clip((b - a) * 3, 0, 1); st = fbm(N, 1.9, 3, 400, 9, .35, 1); h = st * .8 + r * .28 + e * .25; c = lerp((.13, .13, .14), (.4, .385, .37), np.clip(st * 1.3 - .15 + (r - .5) * .25, 0, 1)) * (.55 + .45 * e)[..., None]; put("rock", c, h, .85, 8)
@tex
def snow(): h = fbm(N, 2.8, 1, 200, 10) * .9 + fbm(N, 1, 60, 500, 11) * .12; put("snow", lerp((.7, .76, .86), (.93, .95, .98), np.clip(h * 1.4 - .2, 0, 1)), h, .55 + fbm(N, 1, 60, 500, 12) * .35, 4)
@tex
def cobble():
    a, b, i, k = vor(N, 13, 12, .75); r = np.random.default_rng(5).random(k)[i]; e = np.clip((b - a) * 2.4, 0, 1); dome = np.sqrt(np.clip(e, 0, 1)); h = dome * .7 + fbm(N, 2, 4, 200, 13) * .25 + r * .1; c = lerp((.2, .19, .18), (.46, .44, .41), r * .6 + fbm(N, 2, 3, 200, 14) * .5) * (.3 + .7 * dome)[..., None]; put("cobble", c, h, .72, 8)
@tex
def ash(): a, b, i, k = vor(N, 10, 15); cr = np.clip(1 - (b - a) * 11, 0, 1); h = fbm(N, 2.1, 2, 300, 16) * .8 - cr * .5; put("ash", lerp((.09, .085, .09), (.27, .255, .25), np.clip(h * 1.5 - .2, 0, 1)), h, .95, 7)
@tex
def stone():
    h, r, r2, u, v = bricks(N, 4, 7, .07, .5, 17, .02, .5); s = fbm(N, 1.9, 3, 400, 18); H = h * .6 + s * .42 + r * .12 * h; c = lerp((.22, .21, .2), (.46, .43, .39), np.clip(r * .55 + s * .6, 0, 1)); m = np.clip(fbm(N, 2.6, 2, 30, 19) * 3 - 1.7, 0, 1) * .5; c = lerp((.13, .12, .11), (1, 1, 1), h) * c; c = c * (1 - m[..., None]) + np.array((.16, .19, .1)) * m[..., None]; put("stone", c, H, .88, 8)
@tex
def marble():
    h, r, r2, u, v = bricks(N, 3, 6, .035, .5, 20, .0, .0); s = fbm(N, 2.4, 2, 300, 21); ve = np.clip(1 - np.abs(fbm(N, 2.6, 1, 60, 22) - .5) * 26, 0, 1); H = h * .5 + s * .12 + r * .05; c = lerp((.68, .65, .58), (.92, .9, .84), np.clip(r * .5 + s * .6, 0, 1)) * (1 - ve * .13)[..., None] * (.55 + .45 * h)[..., None]; put("marble", c, H, .5, 7)
@tex
def plaster():
    s = fbm(N, 2, 2, 300, 23); cr = np.clip(1 - np.abs(fbm(N, 3.1, 1, 60, 24) - .5) * 210, 0, 1) * np.clip(fbm(N, 3, 1, 8, 25) * 6 - 3.3, 0, 1); s = s * .55 + fbm(N, 2.6, 2, 60, 27) * .45; H = s * .55 - cr * .3; g = np.clip(fbm(N, 2.8, 1, 20, 26, 1, .3) * 2.4 - .9, 0, 1); put("plaster", lerp((.52, .46, .37), (.76, .71, .61), np.clip(s * .8 + g * .5, 0, 1)) * (1 - cr * .34)[..., None], H, .92, 1.1)
@tex
def planks():
    """seven sawn boards, standing. The grain runs up them, bends round a knot here and there, and makes the long pointed flames that a saw leaves"""
    n = 7; y, x = np.mgrid[0:N, 0:N] / N; u = x * n; j = np.floor(u).astype(int); f = u % 1; q = np.random.default_rng(27); r = q.random(n)[j]; q = np.random.default_rng(271)
    at = lambda G, X, Y: map_coordinates(G, [(Y % 1) * N, (X % 1) * N], order=1, mode="grid-wrap")
    sway = (fbm(N, 2.4, 1, 6, 281) - .5) * .05; knot = np.zeros((N, N)); W = np.zeros((N, N))  # how far the grain leans to the side at each point, in boards
    for k in range(n):
        for _ in range(q.integers(0, 3)):
            cx, cy, a = q.uniform(.25, .75), q.random(), q.uniform(.045, .085); dy = (y - cy + .5) % 1 - .5; dx = f - cx; d = np.hypot(dx, dy * n / 2.6); m = j == k
            W -= m * np.sign(dx) * a * 1.6 * np.exp(-(d / (a * 2.6)) ** 2) * (1 - np.exp(-(np.abs(dx) / a) ** 2) * .3); e = np.hypot(dx, dy * n / 1.35); knot = np.maximum(knot, m * np.clip(1.25 - e / a, 0, 1))
    F = fbm(N, 1.7, 3, 400, 28, .05, 1.0); X = x + (W + sway) / n; g = at(F, X, y + q.random(n)[j])
    c0, c1, lift = q.uniform(-.25, .25, n)[j], q.uniform(9, 20, n)[j], q.integers(2, 5, n)[j] * q.choice((-1, 1), n)[j]
    flame = .5 + .5 * np.sin(2 * np.pi * ((f - .5 + W + sway * 2 - c0) ** 2 * c1 + lift * y + (at(fbm(N, 2.2, 1, 12, 283), x, y) - .5) * 2.2)); g = g + (flame ** 3 - .3) * .20
    g = np.clip((g - g.mean()) / g.std() * .2 + .5, 0, 1); ring = .5 + .5 * np.cos(knot * 22); g = g * (1 - .85 * np.clip(knot * 1.6, 0, 1)) + np.clip(knot * 1.6, 0, 1) * .85 * (.10 + .22 * ring)
    e = np.clip(np.minimum(f, 1 - f) * 16, 0, 1); H = g * .5 + e * .5 + r * .1; put("planks", lerp((.13, .09, .06), (.38, .27, .18), np.clip(g * 1.1 - .1 + (r - .5) * .4, 0, 1)) * (.35 + .65 * e)[..., None], H, .82, 7)
@tex
def shingle():
    h, r, r2, u, v = bricks(N, 9, 11, .1, .5, 29, .006, .3); H = h * .35 + v * .75 + fbm(N, 2, 3, 300, 30) * .2; m = np.clip(fbm(N, 2.6, 2, 24, 31) * 3 - 1.6, 0, 1) * .55; c = lerp((.17, .13, .115), (.4, .27, .2), np.clip(r * .7 + fbm(N, 2, 3, 200, 32) * .4, 0, 1)) * (.35 + .65 * h * (.6 + .4 * v))[..., None]; put("shingle", c * (1 - m[..., None]) + np.array((.17, .2, .1)) * m[..., None], H, .85, 7)
@tex
def thatch():
    g = fbm(N, 1.2, 10, 500, 33, .05, 1); y = np.mgrid[0:N, 0:N][0] / N; b = (y * 5 + (fbm(N, 2.6, 2, 30, 34) - .5) * .25) % 1; H = g * .7 + b * .45; put("thatch", lerp((.18, .13, .07), (.58, .45, .25), np.clip(g * 1.3 - .25, 0, 1)) * (.45 + .55 * np.sqrt(b))[..., None], H, .95, 8)
@tex
def hay():
    """loose straw, laid down one stalk at a time"""
    from PIL import ImageDraw
    n = 512; k = 2; r = np.random.default_rng(330); S = n * k; T_ = Image.new("L", (S, S), 26); Hh = Image.new("L", (S, S), 10); dt, dh = ImageDraw.Draw(T_), ImageDraw.Draw(Hh); M = 5200
    for i in range(M):
        d = i / M; a = r.normal(0, .55) + (np.pi / 2 if r.random() < .12 else 0); L_ = r.uniform(26, 84) * k; x, y = r.random(2) * S; dx, dy = np.cos(a) * L_ / 2, np.sin(a) * L_ / 2; b = r.normal(0, .05); w = int(r.uniform(1.3, 2.9) * k); c = int(np.clip(40 + 150 * d ** .8 + r.normal(0, 26), 8, 255)); h = int(20 + 225 * d)
        for ox in (-S, 0, S):
            for oy in (-S, 0, S):
                if x + ox + L_ < 0 or x + ox - L_ > S or y + oy + L_ < 0 or y + oy - L_ > S: continue
                P_ = [(x + ox + dx * t - dy * b * (1 - t * t) * 4, y + oy + dy * t + dx * b * (1 - t * t) * 4) for t in (-1, -.5, 0, .5, 1)]; dt.line(P_, fill=c, width=w); dh.line(P_, fill=h, width=w)
    g = np.asarray(T_.resize((n, n), Image.BOX)).astype(float) / 255; H = gaussian_filter(np.asarray(Hh.resize((n, n), Image.BOX)).astype(float) / 255, .6, mode="wrap"); put("hay", lerp((.15, .10, .045), (.64, .50, .24), np.clip(g * 1.15, 0, 1)) * (.86 + .28 * fbm(n, 2.4, 1, 12, 331))[..., None], H, .95, 9)
@tex
def fur():
    """hair by hair, in locks. It lies down the picture. The slope of it, and in alpha how light it is: roots in the dark, tips in the sun"""
    from PIL import ImageDraw
    n = 512; k = 2; S = n * k; r = np.random.default_rng(340); I_ = Image.new("L", (S, S), 30); Hh = Image.new("L", (S, S), 10); di, dh = ImageDraw.Draw(I_), ImageDraw.Draw(Hh); swirl = fbm(n, 2.6, 1, 5, 341) - .5; lock = fbm(n, 1.4, 8, 40, 342, .45, 1.0); M = 9000
    for i in range(M):
        d = i / M; x, y = r.random(2) * S; xi, yi = int(x / k) % n, int(y / k) % n; a = swirl[yi, xi] * 1.5 + r.normal(0, .10) + (lock[yi, xi] - .5) * .9; L_ = r.uniform(30, 78) * k; dx, dy = np.sin(a), np.cos(a); b = r.normal(0, .10); c0 = 45 + 95 * d ** .7 + 90 * (lock[yi, xi] - .5) + r.normal(0, 14); pts = [(x + (dx * t - dy * b * t * t) * L_, y + (dy * t + dx * b * t * t) * L_) for t in np.linspace(0, 1, 6)]
        for ox in (-S, 0, S):
            for oy in (-S, 0, S):
                if not (-L_ < x + ox < S + L_ and -L_ < y + oy < S + L_): continue
                for q in range(5): t = q / 4; w = max(1, int(round((2.6 - 1.6 * t) * k * .62))); s_ = [(pts[q][0] + ox, pts[q][1] + oy), (pts[q + 1][0] + ox, pts[q + 1][1] + oy)]; di.line(s_, fill=int(np.clip(c0 * (.55 + .75 * t), 6, 255)), width=w); dh.line(s_, fill=int(np.clip(20 + 190 * d + 45 * t, 0, 255)), width=w)
    g = np.asarray(I_.resize((n, n), Image.BOX)).astype(float) / 255; H = gaussian_filter(np.asarray(Hh.resize((n, n), Image.BOX)).astype(float) / 255, .7, mode="wrap") + lock * .25; N_ = normal(H, 5.0); N_[..., 2] = 1; save("fur_n", N_, np.clip((g - g.mean()) / g.std() * .19 + .5, 0, 1))
@tex
def wool():
    """little curls, each wound up on itself, the later ones on top of the earlier. As with fur: the slope of it, and in alpha how light it is"""
    from PIL import ImageDraw
    n = 512; k = 2; S = n * k; r = np.random.default_rng(350); I_ = Image.new("L", (S, S), 40); Hh = Image.new("L", (S, S), 10); di, dh = ImageDraw.Draw(I_), ImageDraw.Draw(Hh); lock = fbm(n, 1.4, 5, 30, 351); M = 5200
    for i in range(M):
        d = i / M; x, y = r.random(2) * S; R0 = r.uniform(9, 19) * k; a0 = r.uniform(0, 6.28); way = r.choice((-1, 1)); turn = r.uniform(1.0, 1.7) * 2 * np.pi; c0 = 60 + 95 * d ** .7 + 80 * (lock[int(y / k) % n, int(x / k) % n] - .5) + r.normal(0, 12)
        t = np.linspace(0, 1, 15); a = a0 + way * turn * t; rad = R0 * (1 - .78 * t); P = np.stack([x + np.sin(a) * rad, y + np.cos(a) * rad], 1)
        for ox in (-S, 0, S):
            for oy in (-S, 0, S):
                if not (-R0 < x + ox < S + R0 and -R0 < y + oy < S + R0): continue
                for q in range(14): e = [tuple(P[q] + [ox, oy]), tuple(P[q + 1] + [ox, oy])]; w = int(round((4.6 - 2.2 * t[q]) * k * .5)); di.line(e, fill=int(np.clip(c0 * (.6 + .6 * t[q]), 6, 255)), width=w); dh.line(e, fill=int(np.clip(20 + 170 * d + 60 * t[q], 0, 255)), width=w)
    g = np.asarray(I_.resize((n, n), Image.BOX)).astype(float) / 255; H = gaussian_filter(np.asarray(Hh.resize((n, n), Image.BOX)).astype(float) / 255, .9, mode="wrap") + lock * .3; N_ = normal(H, 5.0); N_[..., 2] = 1; save("wool_n", N_, np.clip((g - g.mean()) / g.std() * .16 + .5, 0, 1))
@tex
def veins():
    """what the curse looks like in the ground. Grown, not drawn: every point that wants feeding pulls the nearest branch towards itself until it is reached, as in a leaf.
    Red: the vein. Green: how far it is from where it came up. Blue: the ground gone black beside it. Alpha: which of them this is"""
    from PIL import ImageDraw
    n = 1024; r = np.random.default_rng(360); want = fbm(256, 2.6, 1, 9, 361); q = r.random((60000, 2)); w_ = want[(q[:, 1] * 256).astype(int), (q[:, 0] * 256).astype(int)]; q = q[r.random(len(q)) < np.clip((w_ - .34) * 2.4, .015, 1)][:15000]
    roots = 9; P = [x for x in r.random((roots * 40, 2)) if want[int(x[1] * 256), int(x[0] * 256)] > .5][:roots]; par = [-1] * len(P); tree = list(range(len(P))); step, kill = .0042, .0082; live = q
    for it in range(900):
        N_ = np.array(P); d, i = cKDTree(N_ % 1.0, boxsize=1.0).query(live % 1.0); far = d > kill; live, d, i = live[far], d[far], i[far]
        if len(live) < 30: break
        near = d < .11; dv = live[near] - N_[i[near]]; dv -= np.round(dv); dv /= np.linalg.norm(dv, axis=1, keepdims=True); G = np.zeros((len(P), 2)); np.add.at(G, i[near], dv); L = np.linalg.norm(G, axis=1); grow = np.where(L > .25)[0]
        if not len(grow): break
        for k in grow: g = G[k] / L[k] + r.normal(0, .55, 2); P.append(P[k] + g / np.linalg.norm(g) * step); par.append(k); tree.append(tree[k])
        if len(P) > 60000: break
    P = np.array(P); par = np.array(par); m = np.ones(len(P)); run = np.zeros(len(P))
    for k in range(len(P) - 1, -1, -1):
        if par[k] >= 0: m[par[k]] += m[k]
    for k in range(len(P)):
        if par[k] >= 0: run[k] = run[par[k]] + step
    top = run.max(); fork = np.bincount(par[par >= 0], minlength=len(P)); w = np.clip(.40 * m ** .31, .55, 4.6); w[m < 4] *= .7; K_ = 3; S = n * K_; one = r.random(roots); print("veins:", len(P), "points,", it, "rounds, longest %.2f" % top)
    I_ = [Image.new("L", (S, S), 0) for _ in range(3)]; D_ = [ImageDraw.Draw(x) for x in I_]
    for k in np.argsort(m):
        if par[k] < 0: continue
        a, b = P[k] % 1.0 * S, (P[par[k]] - np.floor(P[k])) * S; v = (int(np.clip(110 + 24 * np.log(m[k]), 95, 255)), int(255 * run[k] / top), int(255 * one[tree[k]]))
        for ox in (-S, 0, S):
            for oy in (-S, 0, S):
                if not (-60 < a[0] + ox < S + 60 and -60 < a[1] + oy < S + 60): continue
                e = [(a[0] + ox, a[1] + oy), (b[0] + ox, b[1] + oy)]; h = w[k] * K_ / 2
                D_[0].line(e, fill=v[0], width=max(1, int(round(h * 2)))); D_[0].ellipse([e[0][0] - h, e[0][1] - h, e[0][0] + h, e[0][1] + h], fill=v[0])
                for c in (1, 2): D_[c].line(e, fill=v[c], width=int(h * 2) + 10 * K_)
    R, G_, A_ = [np.asarray(x.resize((n, n), Image.BOX)).astype(float) / 255 for x in I_]; B_ = np.clip(gaussian_filter(R, 3.5, mode="wrap") * 1.7 + gaussian_filter(R, 15.0, mode="wrap") * 2.9, 0, 1); save("veins_m", np.stack([R, G_, B_], -1), A_)
@tex
def cracks():
    """ground that has split, whether from fire or from frost. Red: the great cracks, brightest in the middle of them. Green: the lesser ones. Blue: which plate this is. Alpha: hairlines"""
    n = 1024; gy, gx = (np.mgrid[0:n, 0:n] + .5) / n; X = np.stack([gx, gy], -1); w1 = np.stack([fbm(n, 2.6, 2, 24, 380) - .5, fbm(n, 2.6, 2, 24, 381) - .5], -1); w2 = np.stack([fbm(n, 2.3, 14, 110, 382) - .5, fbm(n, 2.3, 14, 110, 383) - .5], -1); wide = fbm(n, 2.2, 2, 30, 384)
    def split(cells, seed, big, small, thick, gone):
        """how near the edge of a plate this is; each edge as wide as it is, and some of them closed again"""
        r = np.random.default_rng(seed); m = int(round(cells ** .5)); p = (np.stack(np.meshgrid(np.arange(m), np.arange(m)), -1).reshape(-1, 2) + .5 + (r.random((m * m, 2)) - .5) * 1.25) / m % 1.0; p = p[r.random(len(p)) > .16]; q = (X + w1 * big + w2 * small).reshape(-1, 2) % 1.0
        d, i = cKDTree(p, boxsize=1.0).query(q, 3); a, b = p[i[:, 0]], p[i[:, 1]]; ab = b - a; ab -= np.round(ab); e = (d[:, 1] ** 2 - d[:, 0] ** 2) / (2 * np.linalg.norm(ab, axis=1)); lo, hi = np.minimum(i[:, 0], i[:, 1]), np.maximum(i[:, 0], i[:, 1]); h = np.modf(np.abs(np.sin(lo * 12.9898 + hi * 78.233 + seed) * 43758.5453))[0]
        k = np.clip((h - gone) / (1 - gone), 0, 1) ** .8 * thick * (.45 + 1.1 * wide.ravel()); v = np.exp(-e / np.maximum(k, 1e-5)) * np.clip(k / (thick * .16), 0, 1); return v.reshape(n, n), i[:, 0].reshape(n, n), r.random(len(p))
    A, ia, ta = split(25, 390, .10, .016, .0088, .10); C, ic, tc = split(121, 391, .06, .012, .0040, .42); H_, ih, th = split(784, 392, .030, .008, .0017, .50); some = np.random.default_rng(393).random(len(ta))[ia] > .35
    save("cracks_m", np.stack([A, np.clip(C * np.where(some, 1, .25), 0, 1), np.clip(ta[ia] * .6 + tc[ic] * .28 + th[ih] * .12, 0, 1)], -1), H_)
@tex
def bark(): g = fbm(N, 1.8, 3, 400, 35, 1, .16); r = np.abs(fbm(N, 2.0, 2, 60, 36, 1, .22) - .5) * 4; H = np.clip(r, 0, 1) * .7 + g * .4; put("bark", lerp((.07, .055, .045), (.3, .24, .19), np.clip(H, 0, 1)), H, .93, 9)
@tex
def locks():
    """hair: eight locks side by side, root at the top. Four short ones that end in points, three long ones, and a few loose strands. How light each strand is, where there is one, and which way its side faces"""
    from PIL import ImageDraw
    r = np.random.default_rng(411); K = 4; W, H = 1024 * K, 1024 * K; L = W // 8; im = [Image.new("L", (W, H), v) for v in (0, 0, 128)]; d = [ImageDraw.Draw(i) for i in im]; y = np.linspace(0, 1, 41)
    for lane in range(8):
        long, loose = 4 <= lane < 7, lane == 7; n = 26 if loose else 92 if long else 74; tips = r.uniform(.16, .84, 2 if long else r.integers(3, 5)); tips = np.sort(tips); wave = r.uniform(0, 6.28, 3); S = []
        for i in range(n):
            x0 = r.uniform(.07, .93); c = tips[np.abs(tips - x0 - r.normal() * .10).argmin()] + r.normal() * (.045 if not loose else .16); pull = .55 if long else .92; e = np.clip(r.beta(5, 1.5) * 1.02, .42, .995) if not long else np.clip(r.beta(7, 1.1) * 1.02, .55, .995)
            x = x0 + (c - x0) * pull * np.clip(y / e, 0, 1) ** (1.7 if not long else 1.3) + (.018 if not loose else .05) * np.sin(y * r.uniform(4, 9) + r.uniform(0, 6.28)) * y + .035 * np.sin(y * 5 + wave[0]) * y * (0 if loose else 1); S.append((r.random(), np.clip(x, .035, .965), (e, abs(r.normal(0, .055)) + .10 * abs(x0 - .5) ** 1.5), r.uniform(7.5, 13.5) * (.72 if loose else 1.0), np.clip(r.normal(.60, .15), .22, .95)))
        for depth, x, e, w, g in sorted(S, key=lambda q: q[0]):
            g *= .42 + .58 * depth ** .7; e, e0 = e; Y = e0 + y * (e - e0); X = (lane + x) * L
            for a, b in zip(range(40), range(1, 41)):
                k = w * np.clip((1.02 - y[a]) / .30, .16, 1) ** .8 * np.interp(y[a], (0, .10), (.30, 1)); P = lambda o: [(X[a] + o, Y[a] * H), (X[b] + o, Y[b] * H + 1)]
                d[1].line(P(0), fill=255, width=max(1, int(round(k)))); d[0].line(P(0), fill=int(255 * g * .55), width=max(1, int(round(k)))); d[0].line(P(0), fill=int(255 * g * .82), width=max(1, int(round(k * .66)))); d[0].line(P(k * .08), fill=int(255 * g), width=max(1, int(round(k * .30))))
                d[2].line(P(0), fill=128, width=max(1, int(round(k)))); d[2].line(P(-k * .30), fill=62, width=max(1, int(round(k * .38)))); d[2].line(P(k * .30), fill=194, width=max(1, int(round(k * .38))))
    A = [np.asarray(i.resize((1024, 1024), Image.BOX)).astype(float) / 255 for i in im]; cov = A[1]; big = gaussian_filter(cov, (6, 2)); shade = np.where(cov > .02, A[0] / np.maximum(cov, .02), 0); m = gaussian_filter(A[0], (10, 4)) / np.maximum(gaussian_filter(cov, (10, 4)), 1e-3); shade = np.where(cov > .25, shade, m)
    save("locks", np.stack([shade, cov, np.where(cov > .25, .5 + (A[2] - 128 / 255) * 1.0, .5)], -1))
@tex
def skinmask():
    """red lips, green brows, blue stubble and scalp, alpha grime and pores - painted from the real face geometry"""
    sys.path.insert(0, "."); import mhbody as mh
    V, UV, F, FU, G = mh.base(); v = mh.body(); f = G["body"]; n = 1024; pos = np.zeros((n, n, 3)); hit = np.zeros((n, n), bool)
    for q, u in zip(F[f], FU[f]):
        for t in ((0, 1, 2), (0, 2, 3)):
            if q[t[0]] == q[t[1]] or q[t[1]] == q[t[2]] or q[t[0]] == q[t[2]]: continue
            P = UV[u[list(t)]] * [n, -n] + [0, n]; x0, y0 = np.floor(P.min(0)).astype(int) - 1; x1, y1 = np.ceil(P.max(0)).astype(int) + 1; gx, gy = np.meshgrid(np.arange(max(x0, 0), min(x1, n)), np.arange(max(y0, 0), min(y1, n))); d = (P[1, 1] - P[2, 1]) * (P[0, 0] - P[2, 0]) + (P[2, 0] - P[1, 0]) * (P[0, 1] - P[2, 1])
            if abs(d) < 1e-9 or gx.size == 0: continue
            a = ((P[1, 1] - P[2, 1]) * (gx + .5 - P[2, 0]) + (P[2, 0] - P[1, 0]) * (gy + .5 - P[2, 1])) / d; b = ((P[2, 1] - P[0, 1]) * (gx + .5 - P[2, 0]) + (P[0, 0] - P[2, 0]) * (gy + .5 - P[2, 1])) / d; m = (a > -.12) & (b > -.12) & (a + b < 1.12); w = v[q[list(t)]]; pos[gy[m], gx[m]] = a[m][:, None] * w[0] + b[m][:, None] * w[1] + (1 - a[m] - b[m])[:, None] * w[2]; hit[gy[m], gx[m]] = True
    e = v[np.unique(F[G["helper-l-eye"]])].mean(0); x, y, z = np.abs(pos[..., 0]), pos[..., 1] - e[1], pos[..., 2] - e[2]; g = lambda q, s: np.exp(-(q / s) ** 2); N_ = fbm(n, 1.2, 40, 500, 40); N2 = fbm(n, 2, 4, 200, 41)
    lips = np.array(Image.open("/opt/src/mpfb2/src/mpfb/data/textures/mpfb_lips.jpg").convert("L").resize((n, n))) / 255.
    brow = g(y - (.019 + .006 * np.clip((x - .012) / .035, 0, 1) - .009 * np.clip((x - .042) / .014, 0, 1)), .0042) * np.clip((x - .010) / .006, 0, 1) * np.clip((.058 - x) / .01, 0, 1) * (z > -.05); brow *= .55 + .9 * N_
    st = np.clip((-.043 - y) / .014, 0, 1) * np.clip((y + .135) / .02, 0, 1) * np.clip((z + .1) / .03, 0, 1) * (1 - lips) * (.55 + .7 * N_); scalp = np.clip(np.maximum((y - .064) / .008, np.minimum((-.088 - z) / .01, (y + .05) / .01)), 0, 1) * (pos[..., 1] > 1.55)
    sock = g(np.hypot(x - e[0], (y + .004) * 1.1), .021) * (z > -.04); nail = np.array(Image.open("/opt/src/mpfb2/src/mpfb/data/textures/mpfb_fingernails.jpg").convert("L").resize((n, n))) / 255.
    save("skin_m", np.stack([np.clip(lips + sock * .45 + nail * .2, 0, 1), np.clip(brow, 0, 1), np.clip(st * .8 + scalp, 0, 1)], -1) * hit[..., None], np.clip(.5 + (N2 - .5) * .8 - sock * .28, 0, 1)); save("skin_n", normal(fbm(n, 1.4, 60, 512, 42) * .5 + N2 * .5, 2.2))
@tex
def foliage():
    from PIL import ImageDraw
    r = np.random.default_rng(3); S = 1024
    def out(n, im, to=512): im = im.resize((to, to), Image.LANCZOS); a = np.array(im).astype(float) / 255; c = a[..., :3]; al = a[..., 3:]; m = (c * al).sum((0, 1)) / al.sum(); bl = gaussian_filter(c * al, (12, 12, 0)) / np.maximum(gaussian_filter(al, (12, 12, 0)), 1e-3); c = np.where(al > .02, c, np.where(gaussian_filter(al, (12, 12, 0)) > 1e-3, bl, m)); save(n, c, al[..., 0])
    # a spray of spruce, from the trunk (above) to its tip (below): twigs that fork, no two alike, and gaps where one has died
    r2 = np.random.default_rng(370); K_ = 3; Z = 1024 * K_; twigs = []
    def twig(p, a, L, k, age):
        n = max(3, int(L / (.012 * Z))); q = [np.array(p, float)]; bend = r2.normal(0, .22) - np.sign(np.sin(a)) * .28
        for i in range(n): a_ = a + bend * i / n; q.append(q[-1] + np.array([np.sin(a_), np.cos(a_)]) * L / n)
        twigs.append((np.array(q), k, age))
        if k < 2:
            side = r2.choice((-1, 1)); at = r2.uniform(.10, .2)
            while at < .9:
                i = int(at * n); twig(q[i], a + bend * at + side * r2.uniform(.62, .95), L * (1 - at) * r2.uniform(.30, .48) + .012 * Z, k + 1, age + at); side = -side; at += r2.uniform(.115, .19) * (1.0 if k == 0 else 1.5)
    y = .015; side = 1
    while y < .955:
        env = np.interp(y, [0, .12, .38, .7, 1], [.30, .72, 1.0, .94, .52])
        if r2.random() > .05: twig((Z / 2 + r2.normal(0, 3), y * Z), side * np.interp(y, [0, .5, 1], [1.16, 1.0, .62]) + r2.normal(0, .07), .55 * Z * env * r2.uniform(.84, 1.06), 0, y)
        side = -side; y += r2.uniform(.024, .039)
    twigs.append((np.array([[Z / 2 + np.sin(t * 5) * 8, t * Z * .975] for t in np.linspace(0, 1, 60)]), -1, 0.0))
    for nm, sn in (("needle", 0), ("needle_snow", 1)):
        im = Image.new("RGBA", (Z, Z), (0, 0, 0, 0)); d = ImageDraw.Draw(im); r2 = np.random.default_rng(371)
        for low in (True, False):  # those underneath, in the dark, and then those on top
            for q, k, age in sorted(twigs, key=lambda t: -t[1]):
                if low: d.line([tuple(x) for x in q], fill=(66, 50, 37, 255), width=int({-1: 13, 0: 6, 1: 4, 2: 3}[k] * K_ * .8))
                seg = np.linalg.norm(np.diff(q, axis=0), axis=1); run = np.r_[0, np.cumsum(seg)]; at = r2.uniform(0, 5) * K_; tone = r2.uniform(.68, 1.22)
                while at < run[-1]:
                    i = min(np.searchsorted(run, at, "right") - 1, len(seg) - 1); f = (at - run[i]) / seg[i]; p = q[i] * (1 - f) + q[i + 1] * f; t = (q[i + 1] - q[i]) / seg[i]; e = at / run[-1]; young = np.clip((e - .72) / .28, 0, 1) if k >= 0 else 0
                    for sd in (1, -1):
                        an = np.arctan2(t[1], t[0]) + sd * (r2.uniform(.50, 1.02) if not low else r2.uniform(.75, 1.35)) * (1 - .35 * e); l = r2.uniform(12, 19) * K_ * (1.10 - .45 * e) * (.8 if k < 0 else 1.0); g = tone * r2.uniform(.78, 1.16) * (.40 if low else 1.0)
                        c = np.array((56, 84, 52)) * (1 - young) + np.array((84, 108, 54)) * young; white = sn and not low and r2.random() < (.74 if t[0] * sd < 0 else .42); c = np.array((214, 224, 238)) * r2.uniform(.86, 1.04) if white else c * g; m = p + np.array([np.cos(an + .10 * sd), np.sin(an + .10 * sd)]) * l * .55
                        d.line([tuple(p), tuple(m), tuple(p + np.array([np.cos(an), np.sin(an)]) * l)], fill=tuple(int(np.clip(x, 0, 255)) for x in c) + (255,), width=int(K_ * (2.7 if white else 2.2)))
                    at += r2.uniform(3.4, 5.4) * K_ * (1.5 if low else 1.0)
        out(nm, im, 1024)
@tex
def oak():
    """a spray of oak, seen from outside the tree: twigs that come towards you from the middle, and leaves in tufts at their ends. Lobes, ribs, a lit half and a dark one, and the shadow of each on the next"""
    from PIL import ImageDraw, ImageFilter
    r = np.random.default_rng(12); K_ = 3; Z = 1024 * K_; im = Image.new("RGBA", (Z, Z), (0, 0, 0, 0)); d = ImageDraw.Draw(im); C = np.array((Z / 2, Z / 2)); P_ = [C]; gap = .0455 * Z; wob = r.uniform(0, 6.28, 3)
    edge = lambda a: Z * (.355 + .050 * np.sin(a * 3 + wob[0]) + .035 * np.sin(a * 5 + wob[1]) + .025 * np.sin(a * 8 + wob[2]))
    for _ in range(9000):  # leaves sit as far apart as they like to
        a = r.uniform(0, 6.283); q = C + np.array([np.cos(a), np.sin(a)]) * np.sqrt(r.random()) * edge(a)
        if min(np.linalg.norm(q - x) for x in P_) > gap: P_.append(q)
    P_ = np.array(P_); R_ = np.linalg.norm(P_ - C, axis=1); order = np.argsort(R_); P_, R_ = P_[order], R_[order]; up_ = np.zeros(len(P_), int); load = np.ones(len(P_))
    for i in range(1, len(P_)): e = np.linalg.norm(P_[:i] - P_[i], axis=1) + .85 * R_[:i] * (np.sum((P_[:i] - C) * (P_[i] - C), 1) < 0) + .30 * (R_[i] - R_[:i] < .02 * Z) * Z; up_[i] = int(np.argmin(e))  # each on the twig that is nearest, on the way out
    for i in range(len(P_) - 1, 0, -1): load[up_[i]] += load[i]
    t = np.linspace(0, 1, 34); out_ = np.sin(np.pi * t ** 1.25) ** .8 * (.62 + .52 * t) * (1 + .30 * np.sin(t * 2 * np.pi * 4.2 - .7) * np.sin(np.pi * t) ** .5); out_[0] = out_[-1] = 0
    def blade(p, a, L, tone, col, shade=False):
        """one leaf from p along a: outline by lobes, bent a little, foreshortened a little"""
        w = L * r.uniform(.25, .32); crook = r.normal(0, .16); x = t * L; y = np.sin(t * 2.2) * crook * L * .5; f = r.uniform(.72, 1.0); ca, sa = np.cos(a), np.sin(a); P = lambda u, v: np.stack([p[0] + u * ca - v * sa, p[1] + u * sa + v * ca], -1)
        up, lo, mid = P(x, y + out_ * w * f), P(x, y - out_ * w), P(x, y); tp = lambda q: [tuple(z) for z in q]
        if shade:  # it falls on what is there already, and on nothing else
            q = np.concatenate([up, lo[::-1]]) + np.array([4, 9]) * K_; b0 = np.maximum(q.min(0) - 9 * K_, 0).astype(int); b1 = np.minimum(q.max(0) + 9 * K_, Z).astype(int); m_ = Image.new("L", tuple(b1 - b0), 0); ImageDraw.Draw(m_).polygon(tp(q - b0), fill=125); m_ = m_.filter(ImageFilter.GaussianBlur(3 * K_)); o = im.crop((*b0, *b1)); k = 1 - np.asarray(m_, float)[..., None] / 255; z = np.asarray(o, float).copy(); z[..., :3] *= k; im.paste(Image.fromarray(z.astype("uint8"), "RGBA"), tuple(b0)); return
        c = np.array(col) * tone; lit = 1.0 if (sa * .45 - ca * .8) > 0 else -1.0; A, B_ = (1.16, .80) if lit > 0 else (.80, 1.16); q8 = lambda v: tuple(int(z) for z in np.clip(v, 0, 255)) + (255,)
        d.polygon(tp(np.concatenate([up, mid[::-1]])), fill=q8(c * A)); d.polygon(tp(np.concatenate([lo, mid[::-1]])), fill=q8(c * B_)); rib = q8(c * 1.42 + 14); d.line(tp(P(np.linspace(-.16, .97, 20) * L, np.sin(np.clip(np.linspace(-.16, .97, 20), 0, 1) * 2.2) * crook * L * .5)), fill=rib, width=int(1.7 * K_))
        for u in np.linspace(.18, .80, 5):
            k = int(u * 33); e = min(k + 5, 33)
            for sd, g in ((1, f), (-1, 1.0)): d.line(tp(P(np.array([x[k], x[e]]), np.array([y[k], y[e] + sd * out_[e] * w * g * .86]))), fill=q8(c * (A if sd > 0 else B_) * 1.26 + 6), width=int(1.0 * K_))
    for i in range(len(P_) - 1, 0, -1): d.line([tuple(P_[i]), tuple(P_[up_[i]])], fill=(74, 58, 42, 255), width=int((1.5 + 1.15 * np.sqrt(load[i])) * K_), joint="curve")
    order = []
    for i in range(1, len(P_)):
        v = P_[i] - P_[up_[i]]; a = np.arctan2(v[1], v[0]); tip = load[i] == 1
        for da in ((-.62, .1, .74) if tip else ((.85, -.8) if r.random() < .45 else (r.choice((-1, 1)) * r.uniform(.6, 1.1),))): order.append((r.random(), P_[i], a + da + r.normal(0, .2), Z * r.uniform(.056, .080) * (.94 if tip else 1.0)))
    order.sort(key=lambda o: -o[0]); m = len(order)
    for i, (_, p, a, L) in enumerate(order):  # those at the back first, and in the dark
        dep = i / m; blade(p, a, L, 1, (0, 0, 0), True); hue = r.random(); col = np.array((118, 134, 73)) * (1 - hue) + np.array((138, 146, 80)) * hue; blade(p, a, L, .58 + .52 * dep + r.normal(0, .06), col)
    im = im.resize((1024, 1024), Image.LANCZOS); a = np.array(im).astype(float) / 255; c = a[..., :3]; al = a[..., 3:]; bl = gaussian_filter(c * al, (12, 12, 0)) / np.maximum(gaussian_filter(al, (12, 12, 0)), 1e-3); mean = (c * al).sum((0, 1)) / al.sum()
    c = np.where(al > .02, c, np.where(gaussian_filter(al, (12, 12, 0)) > 1e-3, bl, mean)); save("leaf", c, al[..., 0])
@tex
def sprites():
    """four frames each of a soul with a face in it, a tongue of flame, and a puff of smoke"""
    m = 128; y, x = np.mgrid[0:m, 0:m] / (m - 1.); sg = lambda a, b, v: np.clip((v - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((v - a) / (b - a), 0, 1))
    def sheet_(name, fr):
        o = np.zeros((2 * m, 2 * m, 4)); o[..., :3] = 1
        for i in range(4): c, a = fr(i); e = np.minimum(np.minimum(x, 1 - x), np.minimum(y, 1 - y)); a = a * sg(0, .07, e); o[i // 2 * m:(i // 2 + 1) * m, i % 2 * m:(i % 2 + 1) * m] = np.concatenate([np.clip(c, 0, 1)[..., None].repeat(3, -1), np.clip(a, 0, 1)[..., None]], -1)
        save(name, o[..., :3], o[..., 3])
    def wisp(i):
        r = np.random.default_rng(60 + i); w = (fbm(m, 2.4, 1, 20, 70 + i) - .5) * .5; v = np.clip((y - .3) / .66, 0, 1); cx = .5 + (np.sin(v * 5 + i * 1.7) * .13 + w * .5) * v; hw = np.where(y < .3, np.sqrt(np.clip(1 - ((y - .3) / .2) ** 2, 0, 1)) * .19, .19 * (1 - v) ** .8); d = np.abs(x - cx) / np.maximum(hw, 1e-3); b = sg(1.15, .1, d) * (.35 + .65 * (1 - v)) * (1 - sg(.5, 1, v + (fbm(m, 2, 3, 40, 80 + i) - .5) * .9) * .8)
        for s in (1, -1): b *= 1 - .92 * sg(1.2, .5, np.hypot((x - .5 - s * .075) / .042, (y - .3) / .055))
        b *= 1 - .85 * sg(1.2, .5, np.hypot((x - .5) / .035, (y - .405) / (.03 + .02 * (i % 3)))); return .55 + .45 * b, b
    def fire(i):
        w = (fbm(m, 2.2, 1, 14, 90 + i) - .5); v = 1 - y; cx = .5 + (np.sin(v * 4 + i * 1.6) * .1 + w * .55) * v; hw = .34 * np.sqrt(np.clip(v * 5, 0, 1)) * np.clip(1 - v, 0, 1) ** (.75 + .15 * (i % 3)); d = np.abs(x - cx) / np.maximum(hw, 1e-3); b = sg(1.1, .25, d) * sg(.0, .12, v); n = fbm(m, 1.8, 3, 40, 95 + i, .5, 1.6); b *= sg(.18, .5, n + (1 - v) * .5); return .45 + .55 * b, b
    def smoke(i): n = fbm(m, 3.0, 1, 22, 100 + i); q = np.hypot(x - .5, y - .5) * 2 + (fbm(m, 2.6, 1, 8, 110 + i) - .5) * .7; return .55 + .6 * (n - .3), sg(.95, .15, q) * (.35 + .9 * np.clip(n - .15, 0, 1))
    sheet_("fx_wisp", wisp); sheet_("fx_flame", fire); sheet_("fx_smoke", smoke)
def run(k): T[k](); return k
if __name__ == "__main__":
    with Pool(4) as p: print(p.map(run, sys.argv[2].split(",") if len(sys.argv) > 2 else list(T), 1))

"""tiny software renderer for quick checks of meshes (numpy z-buffer)."""
import numpy as np
from PIL import Image
def render(parts, path, views=((0.5, 0.1), (2.2, 0.1)), size=520, center=(0, .9, 0), span=2.0):
    """parts: list of (v, tris, rgb or per-vertex rgb)"""
    ims = []
    for yaw, pit in views:
        cy, sy, cp, sp = np.cos(yaw), np.sin(yaw), np.cos(pit), np.sin(pit)
        M = np.array([[cy, 0, -sy], [0, 1, 0], [sy, 0, cy]]); M = np.array([[1, 0, 0], [0, cp, -sp], [0, sp, cp]]) @ M
        zb = np.full((size, size), -1e9); im = np.full((size, size, 3), 30.0)
        for v, t, c in parts:
            q = (v - np.array(center)) @ M.T; s = size / span
            x = size / 2 + q[:, 0] * s; y = size / 2 - q[:, 1] * s; z = q[:, 2]
            n = np.cross(q[t[:, 1]] - q[t[:, 0]], q[t[:, 2]] - q[t[:, 0]]); n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
            sh = np.clip(n @ np.array([.4, .6, .7]), 0, 1) * .8 + .2; back = n[:, 2] < 0
            c = np.asarray(c, float); cc = np.tile(c, (len(t), 1)) if c.ndim == 1 else c[t].mean(1)
            for k in np.where(~back)[0]:
                i = t[k]; X, Y = x[i], y[i]; x0, x1 = int(max(X.min(), 0)), int(min(X.max() + 1, size - 1)); y0, y1 = int(max(Y.min(), 0)), int(min(Y.max() + 1, size - 1))
                if x1 < x0 or y1 < y0: continue
                gx, gy = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
                d = (Y[1] - Y[2]) * (X[0] - X[2]) + (X[2] - X[1]) * (Y[0] - Y[2])
                if abs(d) < 1e-9: continue
                a = ((Y[1] - Y[2]) * (gx - X[2]) + (X[2] - X[1]) * (gy - Y[2])) / d; b = ((Y[2] - Y[0]) * (gx - X[2]) + (X[0] - X[2]) * (gy - Y[2])) / d
                m = (a >= -.01) & (b >= -.01) & (a + b <= 1.01)
                zz = a * z[i[0]] + b * z[i[1]] + (1 - a - b) * z[i[2]]; sub = zb[y0:y1 + 1, x0:x1 + 1]; m &= zz > sub
                sub[m] = zz[m]; im[y0:y1 + 1, x0:x1 + 1][m] = cc[k] * sh[k] * 255
        ims.append(im)
    Image.fromarray(np.clip(np.concatenate(ims, 1), 0, 255).astype("uint8")).save(path)

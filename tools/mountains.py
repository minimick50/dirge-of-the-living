"""Mountains cut by water. Ground is pushed up inside a range while every stream wears its own bed down, which is what gives
real ranges their branching ridges. Needs numba."""
import numpy as np
import numba as nb
from scipy.ndimage import gaussian_filter, zoom


@nb.njit(cache=True)
def carve(z, up, K, cell, steps, m, talus, soft):
    n0, n1 = z.shape; N = n0 * n1; z = z.ravel().copy(); up = up.ravel(); K = K.ravel()
    rec = np.empty(N, np.int64); dist = np.empty(N); don = np.zeros(N + 1, np.int64); lst = np.empty(N, np.int64); st = np.empty(N, np.int64); A = np.empty(N); q = np.empty(N, np.int64)
    for s in range(steps):
        for i in range(n0):  # water leaves each square by its steepest side
            for j in range(n1):
                k = i * n1 + j; b = 0.; r = k; dd = 1.
                if up[k] > 0:
                    for a in range(-1, 2):
                        for c in range(-1, 2):
                            ii = i + a; jj = j + c
                            if (a or c) and 0 <= ii < n0 and 0 <= jj < n1:
                                d = cell * (1.41421356 if a and c else 1.); g = (z[k] - z[ii * n1 + jj]) / d
                                if g > b: b = g; r = ii * n1 + jj; dd = d
                rec[k] = r; dist[k] = dd
        don[:] = 0
        for k in range(N):
            if rec[k] != k: don[rec[k] + 1] += 1
        for k in range(N): don[k + 1] += don[k]
        q[:] = don[:N]; o = 0
        for k in range(N):
            if rec[k] != k: lst[q[rec[k]]] = k; q[rec[k]] += 1
            else: st[o] = k; o += 1
        h = 0
        while h < o:
            k = st[h]; h += 1
            for x in range(don[k], don[k + 1]): st[o] = lst[x]; o += 1
        A[:] = cell * cell
        for h in range(o - 1, -1, -1):
            k = st[h]
            if rec[k] != k: A[rec[k]] += A[k]
        for h in range(o):
            k = st[h]; r = rec[k]
            if up[k] <= 0: continue
            z[k] += up[k]
            if r != k:
                f = K[k] * A[k] ** m / dist[k]; z[k] = (z[k] + f * z[r]) / (1 + f)
                if z[k] > z[r] + talus * dist[k]: z[k] = z[r] + talus * dist[k]
        for i in range(1, n0 - 1):
            for j in range(1, n1 - 1): k = i * n1 + j; A[k] = soft * (z[k - 1] + z[k + 1] + z[k - n1] + z[k + n1] - 4 * z[k]) if up[k] > 0 else 0.
        for i in range(1, n0 - 1):
            for j in range(1, n1 - 1): k = i * n1 + j; z[k] += A[k]
    return z.reshape(n0, n1)


def ranges(E, cell, seed=4, f=2, steps=300):
    """E is how high the ground should stand here, roughly. Returns mountains of about that height, zero where E is nothing"""
    N = len(E); r = np.random.default_rng(seed); e = E[::f, ::f]; n = len(e)
    up = np.where(e > 1.2, np.maximum(np.clip(e / 40, 0, 1.6), .12), 0.); w1 = gaussian_filter(r.normal(size=(n, n)), 5) * 18; w2 = gaussian_filter(r.normal(size=(n, n)), 1.2) * 4
    z = carve(np.where(up > 0, e * .3 + w2 * 1.5 + w1 * 2, 0.).clip(0), up * .34 * (1 + .25 * np.clip(w1, -2, 2)), .055 * (1 + .2 * np.clip(w2, -2, 2)), cell * f, steps, .45, 1.7, .075)
    g = np.clip(gaussian_filter(e, 16) / np.maximum(gaussian_filter(z, 16), 1), .3, 3); return zoom(z * g, N / n, order=3)[:N, :N].clip(0)

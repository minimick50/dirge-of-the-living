"""Take out of a model every triangle that has no size. They come from boxes whose edges are not bevelled, nobody can see them, and a
sliver of one that does get drawn has no direction to face in and lights up like a lamp. And make one point of any that are the same in
every respect: place, direction, colour and place on the picture. Everything else stays, to the last bit.
Only things made mostly of flat walls are welded. The engine makes simpler versions of a model for when it is far off, and to it a cut in
a flat wall is waste, though the shade under the eaves hangs on those: so what is named in data/walls.txt keeps all of itself twelve
times as far as other things do (Mats.bias).
    python strip.py folder [name ...]"""
import json, struct, sys, os, numpy as np
KIND = {5126: "<f4", 5123: "<u2", 5125: "<u4", 5121: "u1", 5122: "<i2", 5120: "i1"}; WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
def strip(path, least=2e-9):
    raw = open(path, "rb").read(); n = struct.unpack("<I", raw[12:16])[0]; J = json.loads(raw[20:20 + n]); blob = raw[28 + n:]; had = lost = welded = 0; A = []
    for a in J["accessors"]:
        v = J["bufferViews"][a["bufferView"]]; k = WIDE[a["type"]]; assert "byteStride" not in v and "sparse" not in a; A.append(np.frombuffer(blob, KIND[a["componentType"]], a["count"] * k, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, k))
    if J.get("skins") or J.get("animations"): return 0, 0, 0
    sides = [(len(A[q["indices"]]) // 3, J["accessors"][q["attributes"]["POSITION"]]["count"]) for m in J["meshes"] for q in m["primitives"]]; flat = sum(t for t, v in sides if v > 2.2 * t) >= .6 * sum(t for t, v in sides)
    for m in J["meshes"]:
        for q in m["primitives"]:
            t = A[q["indices"]].reshape(-1, 3); P = A[q["attributes"]["POSITION"]].astype(float); size = np.linalg.norm(np.cross(P[t[:, 1]] - P[t[:, 0]], P[t[:, 2]] - P[t[:, 0]]), axis=1); L = np.maximum(np.maximum(np.linalg.norm(P[t[:, 1]] - P[t[:, 0]], axis=1), np.linalg.norm(P[t[:, 2]] - P[t[:, 0]], axis=1)), 1e-9); ok = (size > least) & (size / L > 2e-6); had += len(t); lost += int((~ok).sum())
            t = t[ok]; keep = np.unique(t); to = np.zeros(len(P), np.int64); to[keep] = np.arange(len(keep)); A[q["indices"]] = to[t].reshape(-1, 1).astype(A[q["indices"]].dtype)
            for k in q["attributes"].values(): A[k] = A[k][keep]
            if not flat: continue
            rows = np.concatenate([np.ascontiguousarray(A[k]).view("u1").reshape(len(keep), -1) for k in q["attributes"].values()], 1); _, one, same = np.unique(rows.view([("", rows.dtype, rows.shape[1])]).ravel(), return_index=True, return_inverse=True)  # points that are the same in everything are one point
            if len(one) < len(keep):
                order = np.argsort(one); rank = np.empty_like(order); rank[order] = np.arange(len(order)); welded += len(keep) - len(one); A[q["indices"]] = rank[same.ravel()][A[q["indices"]].astype(np.int64)].reshape(-1, 1).astype(A[q["indices"]].dtype)
                for k in q["attributes"].values(): A[k] = A[k][one[order]]
    if not lost and not welded: return had, 0, 0
    out = b""
    for i, (a, d) in enumerate(zip(J["accessors"], A)):
        v = J["bufferViews"][a["bufferView"]]; out += b"\0" * (-len(out) % 4); v["byteOffset"] = len(out); b = d.tobytes(); v["byteLength"] = len(b); a.pop("byteOffset", None); a["count"] = len(d); out += b
        if "min" in a: a["min"], a["max"] = d.min(0).tolist(), d.max(0).tolist()
    assert len({a["bufferView"] for a in J["accessors"]}) == len(A) == len(J["bufferViews"]); out += b"\0" * (-len(out) % 4); J["buffers"][0]["byteLength"] = len(out); j = json.dumps(J, separators=(",", ":")).encode(); j += b" " * (-len(j) % 4)
    open(path, "wb").write(struct.pack("<4sIII4s", b"glTF", 2, 28 + len(j) + len(out), len(j), b"JSON") + j + struct.pack("<I4s", len(out), b"BIN\0") + out); return had, lost, welded
if __name__ == "__main__":
    H = L = W = 0; F = [n + ".glb" for n in sys.argv[2:]] or sorted(f for f in os.listdir(sys.argv[1]) if f.endswith(".glb"))
    for f in F: h, l, w = strip(os.path.join(sys.argv[1], f)); H += h; L += l; W += w
    print(len(F), "models,", H, "triangles, of which without any size:", L, "  points that were there twice:", W)

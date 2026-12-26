"""Where on the animal is this? The coat of a beast is laid on from three sides, and lies back along the body and down the legs, so the shader has
to know where each point was before the beast moved. That goes in place of the two sets of picture coordinates, which nothing else on a
coat uses: across and up in the first, along in the second, and with it how much of a leg it is.
    python coat.py model.glb ..."""
import sys, json, struct, re, numpy as np
KIND = {5126: "<f4", 5123: "<u2", 5121: "u1", 5125: "<u4"}; WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
def coat(path):
    raw = bytearray(open(path, "rb").read()); n = struct.unpack("<I", raw[12:16])[0]; J = json.loads(raw[20:20 + n]); base = 28 + n; done = 0
    def at(i): a = J["accessors"][i]; v = J["bufferViews"][a["bufferView"]]; assert "byteStride" not in v; return a, base + v.get("byteOffset", 0) + a.get("byteOffset", 0)
    def read(i): a, o = at(i); return np.frombuffer(raw, KIND[a["componentType"]], a["count"] * WIDE[a["type"]], o).reshape(-1, WIDE[a["type"]]).copy()
    if J["asset"].get("extras", {}).get("coat"): return 0
    leg = np.array([bool(re.fullmatch(r"[FB][LR][123]", J["nodes"][j].get("name", ""))) for j in J["skins"][0]["joints"]], float)
    for m in J["meshes"]:
        for q in m["primitives"]:
            if J["materials"][q["material"]]["name"] not in ("fur2", "wool"): continue
            A = q["attributes"]; P, j, w = read(A["POSITION"]), read(A["JOINTS_0"]).astype(int), read(A["WEIGHTS_0"]).astype(float); w /= np.maximum(w.sum(1, keepdims=True), 1e-9); k = (leg[j] * w).sum(1)
            for name, x in (("TEXCOORD_0", P[:, :2]), ("TEXCOORD_1", np.stack([P[:, 2], k], 1))):
                a, o = at(A[name]); assert a["componentType"] == 5126 and a["type"] == "VEC2" and a["count"] == len(P); b = x.astype("<f4").tobytes(); raw[o:o + len(b)] = b; a.pop("min", None); a.pop("max", None)
            done += len(P)
    if not done: return 0
    J["asset"].setdefault("extras", {})["coat"] = 1; t = json.dumps(J, separators=(",", ":")).encode(); t += b" " * (-len(t) % 4); body = raw[20 + n:]; out = raw[:12] + struct.pack("<I", len(t)) + raw[16:20] + t + body; out[8:12] = struct.pack("<I", len(out)); open(path, "wb").write(out); return done
if __name__ == "__main__":
    for f in sys.argv[1:]: print(f.split("/")[-1], coat(f), "points")

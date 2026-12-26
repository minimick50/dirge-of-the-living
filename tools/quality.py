#!/usr/bin/env python3
"""Nothing may get worse. Measures every model, picture, sound and drawing setting, and compares them with a record.
quality.py record FILE            write down how things are now
quality.py check FILE             compare with that; anything worse is listed, and the exit code is 1
quality.py accept FILE NAME WHY   take one file as it now is, after looking at both side by side"""
import json, os, re, struct, subprocess, sys, hashlib
from concurrent.futures import ThreadPoolExecutor
G = os.environ.get("GAME") or os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "game"))
def glb(p):
    b = open(p, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); A = j.get("accessors", []); t = v = 0
    import numpy as np
    def take(i): a = A[i]; w = j["bufferViews"][a["bufferView"]]; k = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}[a["type"]]; return np.frombuffer(b, {5126: "<f4", 5123: "<u2", 5125: "<u4", 5121: "u1"}[a["componentType"]], a["count"] * k, 28 + n + w.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, k)
    for m in j.get("meshes", []):  # only what has a size counts, and a point that is there twice counts once: neither is quality, and neither can be missed
        for q in m["primitives"]: P = take(q["attributes"]["POSITION"]).astype(float); T = take(q["indices"]).reshape(-1, 3) if "indices" in q else np.arange(len(P)).reshape(-1, 3); x, y = P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]; a = np.linalg.norm(np.cross(x, y), axis=1); T = T[(a > 2e-9) & (a / np.maximum(np.maximum(np.linalg.norm(x, axis=1), np.linalg.norm(y, axis=1)), 1e-9) > 2e-6)]; t += len(T); u = np.unique(T); R = np.concatenate([np.ascontiguousarray(take(c)[u]).view("u1").reshape(len(u), -1) for c in q["attributes"].values()], 1); v += len(np.unique(R.view([("", R.dtype, R.shape[1])])))
    k = sum(A[s["input"]]["count"] for a in j.get("animations", []) for s in a["samplers"])
    return {"triangles": t, "points": v, "bones": max([len(s["joints"]) for s in j.get("skins", [])] or [0]), "clips": len(j.get("animations", [])), "keys": k, "materials": len(j.get("materials", []))}
def pic(p):
    from PIL import Image
    i = Image.open(p); return {"width": i.width, "height": i.height, "channels": len(i.getbands())}
def ogg(p):
    b = open(p, "rb").read(); i = b.find(b"\x01vorbis"); ch, rate = struct.unpack("<BI", b[i + 11:i + 16]); e = b.rfind(b"OggS"); s = struct.unpack("<q", b[e + 6:e + 14])[0] / rate
    return {"channels": ch, "rate": rate, "seconds": round(s, 2), "kbps": round(len(b) * 8 / max(s, .01) / 1000, 1)}
def one(f):
    p = os.path.join(G, f); r = {"glb": glb, "png": pic, "webp": pic, "ogg": ogg}[f.rsplit(".", 1)[1]](p)
    if os.path.exists(p + ".import"):
        i = open(p + ".import").read().split("[params]")[-1]; r["import"] = hashlib.sha1(re.sub(r"meshes/generate_lods=\w+\n", "", i).encode()).hexdigest()[:12]
        if "generate_lods" in i: r["never simplified"] = int("generate_lods=false" in i)  # by the engine, a few steps away. More is better
    return f, r
def now():
    L = [os.path.relpath(os.path.join(d, n), G) for a in ("assets", "data") for d, _, fs in os.walk(os.path.join(G, a)) for n in fs if n.rsplit(".", 1)[-1] in ("glb", "png", "webp", "ogg")]
    with ThreadPoolExecutor(4) as x: R = dict(x.map(one, sorted(L)))
    s = open(os.path.join(G, "project.godot")).read(); R["project.godot [rendering]"] = {l.split("=", 1)[0]: l.split("=", 1)[1] for l in s.split("[rendering]")[1].split("\n[")[0].split("\n") if "=" in l}
    t = open(os.path.join(G, "src/settings.gd")).read(); R["what a new player starts with"] = {k: re.search(r"var %s := ([\w.]+)" % k, t).group(1) for k in ("quality", "grass", "scale")}
    return R
def main():
    how, f = sys.argv[1:3]
    if how == "record": R = now(); json.dump(R, open(f, "w"), indent=0, sort_keys=True); print(len(R), "things written down"); return 0
    W = json.load(open(f))
    if how == "accept": n = sys.argv[3]; W[n] = dict(now()[n], why=" ".join(sys.argv[4:]) or sys.exit("say why")); json.dump(W, open(f, "w"), indent=0, sort_keys=True); print("taken:", n); return 0
    R = now(); bad = []; up = 0
    for n, a in W.items():
        if n not in R: bad.append(f"{n}: gone"); continue
        for k, v in a.items():
            if k == "why": continue
            q = R[n].get(k)
            if isinstance(v, (int, float)): worse = q is None or q < v * (.97 if k == "kbps" else .995 if k == "seconds" else 1); up += int(q is not None and q > v)
            else: worse = q != v
            if worse: bad.append(f"{n}: {k} was {v}, is {q}")
    print("\n".join(bad[:60])); print(f"QUALITY {'WORSE' if bad else 'KEPT'}: {len(W)} compared, {len(bad)} worse, {up} better, {len(R) - len([n for n in R if n in W])} new"); return int(bool(bad))
if __name__ == "__main__": sys.exit(main())

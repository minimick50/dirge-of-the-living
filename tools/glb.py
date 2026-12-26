"""Minimal GLB writer: skinned or static meshes with materials, plus rotation-only animation clips."""
import json, struct
import numpy as np


class GLB:
    def __init__(self):
        self.j = {"asset": {"version": "2.0", "generator": "necromancer-tools"}, "scene": 0,
                  "scenes": [{"nodes": []}], "nodes": [], "meshes": [], "materials": [], "accessors": [],
                  "bufferViews": [], "buffers": [{}]}
        self.b = bytearray()
        self.mats = {}

    def acc(self, a, typ, target=None, minmax=False):
        a = np.ascontiguousarray(a)
        ct = {"float32": 5126, "uint32": 5125, "uint16": 5123, "uint8": 5121}[a.dtype.name]
        while len(self.b) % 4:
            self.b.append(0)
        bv = {"buffer": 0, "byteOffset": len(self.b), "byteLength": a.nbytes}
        if target:
            bv["target"] = target
        self.b += a.tobytes()
        self.j["bufferViews"].append(bv)
        ac = {"bufferView": len(self.j["bufferViews"]) - 1, "componentType": ct, "count": len(a), "type": typ}
        if minmax:
            ac["min"] = np.atleast_1d(a.min(0)).tolist(); ac["max"] = np.atleast_1d(a.max(0)).tolist()
        self.j["accessors"].append(ac)
        return len(self.j["accessors"]) - 1

    def material(self, name, color=(1, 1, 1), rough=0.8, metal=0.0, emit=None, double=False):
        if name in self.mats:
            return self.mats[name]
        m = {"name": name, "pbrMetallicRoughness": {"baseColorFactor": [*map(float, color), 1.0],
             "metallicFactor": float(metal), "roughnessFactor": float(rough)}, "doubleSided": bool(double)}
        if emit is not None:
            m["emissiveFactor"] = list(map(float, emit))
        self.j["materials"].append(m)
        self.mats[name] = len(self.j["materials"]) - 1
        return self.mats[name]

    def node(self, **kw):
        self.j["nodes"].append(kw)
        return len(self.j["nodes"]) - 1

    def prim(self, p):
        """p: dict pos,nrm,uv,col,joints,weights,idx,mat"""
        at = {"POSITION": self.acc(p["pos"].astype("float32"), "VEC3", 34962, True),
              "NORMAL": self.acc(p["nrm"].astype("float32"), "VEC3", 34962)}
        if p.get("uv") is not None:
            at["TEXCOORD_0"] = self.acc(p["uv"].astype("float32"), "VEC2", 34962)
        if p.get("uv2") is not None:
            at["TEXCOORD_1"] = self.acc(p["uv2"].astype("float32"), "VEC2", 34962)
        if p.get("col") is not None:
            c = p["col"]
            if c.shape[1] == 3:
                c = np.concatenate([c, np.ones((len(c), 1))], 1)
            at["COLOR_0"] = self.acc(c.astype("float32"), "VEC4", 34962)
        if p.get("joints") is not None:
            at["JOINTS_0"] = self.acc(p["joints"].astype("uint16"), "VEC4", 34962)
            at["WEIGHTS_0"] = self.acc(p["weights"].astype("float32"), "VEC4", 34962)
        return {"attributes": at, "indices": self.acc(p["idx"].astype("uint32").ravel(), "SCALAR", 34963), "material": p["mat"]}

    def skeleton(self, names, parents, heads):
        ids = []
        for i, n in enumerate(names):
            off = heads[i] - (heads[parents[i]] if parents[i] >= 0 else 0)
            ids.append(self.node(name=n, translation=[float(x) for x in off]))
        for i, p in enumerate(parents):
            if p >= 0:
                self.j["nodes"][ids[p]].setdefault("children", []).append(ids[i])
        ibm = np.tile(np.eye(4), (len(names), 1, 1))
        ibm[:, :3, 3] = -heads
        a = self.acc(ibm.transpose(0, 2, 1).reshape(-1, 16).astype("float32"), "MAT4")
        self.j.setdefault("skins", []).append({"joints": ids, "inverseBindMatrices": a, "skeleton": ids[0]})
        self.bones = ids
        return ids

    def mesh(self, name, prims, skin=None):
        self.j["meshes"].append({"name": name, "primitives": [self.prim(p) for p in prims]})
        n = {"name": name, "mesh": len(self.j["meshes"]) - 1}
        if skin is not None:
            n["skin"] = skin
        return self.node(**n)

    def animation(self, name, fps, rot, pos):
        """rot: frames x bones x 4 (xyzw), pos: frames x 3 for the root bone."""
        t = self.acc(np.arange(len(rot), dtype="float32") / fps, "SCALAR", None, True)
        an = {"name": name, "samplers": [], "channels": []}
        for b in range(rot.shape[1]):
            q = rot[:, b]
            if np.allclose(q, q[0], atol=1e-4):
                q = q[:1]; tt = self.t0()
            else:
                tt = t
            an["samplers"].append({"input": tt, "output": self.acc(q.astype("float32"), "VEC4"), "interpolation": "LINEAR"})
            an["channels"].append({"sampler": len(an["samplers"]) - 1, "target": {"node": self.bones[b], "path": "rotation"}})
        an["samplers"].append({"input": t, "output": self.acc(pos.astype("float32"), "VEC3"), "interpolation": "LINEAR"})
        an["channels"].append({"sampler": len(an["samplers"]) - 1, "target": {"node": self.bones[0], "path": "translation"}})
        self.j.setdefault("animations", []).append(an)

    def t0(self):
        if not hasattr(self, "_t0"):
            self._t0 = self.acc(np.zeros(1, "float32"), "SCALAR", None, True)
        return self._t0

    def save(self, path, roots):
        self.j["scenes"][0]["nodes"] = roots
        while len(self.b) % 4:
            self.b.append(0)
        self.j["buffers"][0]["byteLength"] = len(self.b)
        for k in ("materials", "meshes"):
            if not self.j[k]:
                del self.j[k]
        js = json.dumps(self.j, separators=(",", ":")).encode()
        js += b" " * (-len(js) % 4)
        with open(path, "wb") as f:
            f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(self.b)))
            f.write(struct.pack("<II", len(js), 0x4E4F534A)); f.write(js)
            f.write(struct.pack("<II", len(self.b), 0x004E4942)); f.write(self.b)

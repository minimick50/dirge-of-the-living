"""Finds the mesh arrays inside a Godot binary resource, so that bodtool can pack them by what they mean."""
import struct
FLOATS = {10: 2, 11: 4, 12: 3, 13: 4, 14: 4, 15: 6, 16: 9, 17: 12, 18: 6, 20: 4, 45: 2, 46: 4, 47: 3, 50: 4, 51: 4, 52: 16}
PACKED = {31: 1, 32: 4, 33: 4, 35: 8, 36: 12, 37: 16, 48: 8, 49: 8, 53: 16}
class Reader:
    """walks every value of a resource whose outer compression is already undone, and remembers where each one lies"""
    def __init__(s, b):
        s.b = b; s.o = 20; s.str(); s.o += 8; fl = s.u(); s.o += 8
        if fl & 8: s.str()
        s.o += 44; s.names = [s.str() for _ in range(s.u())]; s.ext = [(s.str(), s.str(), s.skip(8 if fl & 2 else 0)) for _ in range(s.u())]; s.inner = [(s.str(), s.u64()) for _ in range(s.u())]; s.found = []
        for i, (_, o) in enumerate(s.inner): s.o = o; t = s.str(); s.found.append((t, {s.sname(): s.var() for _ in range(s.u())}))
    def skip(s, n): s.o += n
    def u(s): r = struct.unpack_from("<I", s.b, s.o)[0]; s.o += 4; return r
    def u64(s): r = struct.unpack_from("<Q", s.b, s.o)[0]; s.o += 8; return r
    def str(s): n = s.u(); r = s.b[s.o:s.o + n]; s.o += n; return r.rstrip(b"\0").decode("utf8", "replace")
    def sname(s):
        i = s.u()
        if i & 0x80000000: n = i & 0x7fffffff; r = s.b[s.o:s.o + n]; s.o += n; return r.rstrip(b"\0").decode()
        return s.names[i]
    def var(s):
        t = s.u()
        if t == 1: return None
        if t in (2, 3, 23): return s.u()
        if t == 4: s.o += 4; return None
        if t == 40: return s.u64()
        if t == 41: s.o += 8; return None
        if t in (5, 44): return s.str()
        if t in FLOATS: o = s.o; s.o += 4 * FLOATS[t]; return ("at", o)
        if t == 22:
            nc, sc = struct.unpack_from("<HH", s.b, s.o); s.o += 4; [s.sname() for _ in range(nc + (sc & 0x7fff))]; return None
        if t == 24:
            k = s.u()
            if k == 1: s.str(); s.str(); return None
            return ("inner", s.u()) if k == 2 else (s.u() if k == 3 else None)
        if t == 26: return {(lambda k: k if isinstance(k, (str, int)) else str(s.o))(s.var()): s.var() for _ in range(s.u() & 0x7fffffff)}
        if t == 30: return [s.var() for _ in range(s.u() & 0x7fffffff)]
        if t in PACKED: n = s.u() * PACKED[t]; o = s.o; s.o += n + (-n) % 4; return ("bytes", o, n)
        if t == 34: return [s.str() for _ in range(s.u())]
        raise ValueError("value of type %d at %d" % (t, s.o))
def describe(b):
    """what bodtool needs to know about each surface, or None if there is nothing here that it understands"""
    r = Reader(b); rows = []; first = {}; shadow_of = {}
    for i, (t, d) in enumerate(r.found):
        if t == "ArrayMesh" and d.get("shadow_mesh"): shadow_of[d["shadow_mesh"][1]] = i
    for i, (t, d) in enumerate(r.found):
        if t != "ArrayMesh" or "_surfaces" not in d: continue
        first[i] = len(rows)
        for e in d["_surfaces"]:
            f = e["format"]; n = e["vertex_count"]; q = f >> 29 & 1; g = lambda k: e[k][1:] if e.get(k) else (0, 0); L = e.get("lods") or []; L = [x for x in (L.values() if isinstance(L, dict) else L) if isinstance(x, tuple)]
            has = (2 if q else 1) | (4 if f & 2 else 0) | (8 if f & 4 and not q else 0) | (16 if f & 8 else 0) | (32 if f & 16 else 0) | (64 if f & 32 else 0) | (128 if f & 1024 else 0)
            sizes = ((8 if q else 12) + (4 if f & 2 else 0) + (4 if f & 4 and not q else 0), (4 if f & 8 else 0) + (4 if q else 8) * (bool(f & 16) + bool(f & 32)), 16 if f & 1024 else 0); ni = e.get("index_count", 0)
            if e.get("primitive") != 3 or not ni or f & 0x3c0 or f >> 27 & 1 or [g(k)[1] for k in ("vertex_data", "attribute_data", "skin_data")] != [x * n for x in sizes] or (f & 2 and not f & 4) or (f & 2 and not f & 16): return None
            rows.append([has, n, g("index_data")[1] // ni, i, e["aabb"][1], e["uv_scale"][1] if e.get("uv_scale") else 0, g("vertex_data")[0], g("attribute_data")[0], g("skin_data")[0], 1 + len(L), *g("index_data"), *[y for x in L for y in x[1:]]])
            if q and not e.get("uv_scale") and f & 16: return None
    seen = {}
    for x in rows: i = x[3]; k = seen[i] = seen.get(i, -1) + 1; x[3] = first[shadow_of[i]] + k if i in shadow_of and shadow_of[i] in first else -1
    return "%d\n%s\n" % (len(rows), "\n".join(" ".join(map(str, x)) for x in rows)) if rows else None

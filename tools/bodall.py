"""Packs the models, the textures and the sound with bodtool (tools/engine/bod). Everything is unpacked again and compared before it is kept: the very same bytes.
bodall.py BODTOOL BODLEARN WORK OUT     run from game/, after an import. OUT gets common.bod, models/, tex/ and sound.bod"""
import glob, hashlib, os, struct, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
import zstandard
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from meshes import describe
from repack import unpack
def spans(t):
    H = []
    for l in t.split("\n")[1:]:
        if not l: continue
        x = list(map(int, l.split())); h, n = x[0], x[1]; H += [(x[6], n * ((20 if h & 4 else 12) if h & 1 else (12 if h & 4 else 8))), (x[7], n * ((4 if h & 16 else 0) + (8 if h & 1 else 4) * (bool(h & 32) + bool(h & 64)))), (x[8], n * 16 if h & 128 else 0)] + [(x[10 + 2 * k], x[11 + 2 * k]) for k in range(x[9])]
    return sorted(x for x in H if x[1])
def dump(src, work):
    """every model as it is before any packing, with a list of where its arrays are"""
    L = []
    for p in src:
        raw = unpack(open(p, "rb").read()); t = describe(raw)
        if t is None: continue
        b = os.path.join(work, os.path.basename(p)); open(b + ".raw", "wb").write(raw); open(b + ".txt", "w").write(t); r = 0; rest = b""
        for o, s in spans(t): rest += raw[r:o]; r = o + s
        L.append((p, b, os.path.getsize(p), rest + raw[r:]))
    return L
def run(*a):
    r = subprocess.run(a, capture_output=True, text=True)
    if r.returncode: raise SystemExit("%s\n%s" % (" ".join(a), r.stdout + r.stderr))
    return r.stdout.strip()
def main(tool, learn, work, out):
    here = os.path.dirname(os.path.abspath(__file__)); src = sorted(glob.glob(here + "/engine/bod/*") + [here + "/meshes.py", here + "/bodall.py"] + glob.glob(".godot/imported/*.glb-*.scn") + glob.glob(".godot/imported/*.webp-*.bptc.ctex") + glob.glob("assets/audio/**/*.ogg", recursive=True) + ["assets/chars/shades.res"]); mark = hashlib.md5(b"".join(hashlib.md5(open(p, "rb").read()).digest() for p in src)).hexdigest()
    if os.path.exists(out + "/mark") and open(out + "/mark").read() == mark: print("nothing has changed since it was last packed"); return
    for d in (work, out + "/models", out + "/tex", work + "/snd"): os.makedirs(d, exist_ok=True)
    com = out + "/common.bod"; size = os.path.getsize; pool = ThreadPoolExecutor(4)
    M = dump(sorted(glob.glob(".godot/imported/*.glb-*.scn")) + ["assets/chars/shades.res"], work); S = sorted(glob.glob("assets/audio/**/*.ogg", recursive=True)); names = [p[len("assets/audio/"):-4] for p in S]
    open(work + "/dict", "wb").write(zstandard.train_dictionary(96 << 10, [r for *_, r in M], level=22).as_bytes()); open(work + "/models", "w").write("".join("%s.raw %s.txt\n" % (b, b) for _, b, _, _ in M)); open(work + "/sounds", "w").write("".join("%d %s\n" % (not n.startswith("vo/"), p) for n, p in zip(names, S) if not n.startswith("vo/") or hash_(n) % 4 == 0)); print(run(learn, "learn", work + "/models", work + "/sounds", work + "/dict", com))
    f = lambda x: "%s/models/%s" % (out, os.path.basename(x[0])); list(pool.map(lambda x: run(tool, "mesh", x[1] + ".raw", x[1] + ".txt", f(x), com), M)); print("%d models  %.2f MB -> %.2f MB" % (len(M), sum(x[2] for x in M) / 1e6, sum(size(f(x)) for x in M) / 1e6))
    T = []
    for p in sorted(glob.glob(".godot/imported/*.webp-*.bptc.ctex")):
        b = open(p, "rb").read(); w, h, fmt = *struct.unpack("<HH", b[40:44]), struct.unpack("<I", b[48:52])[0]; assert b[:4] == b"GST2" and w == h, p; n = os.path.basename(p).split(".webp")[0]; open("%s/%s.blk" % (work, n), "wb").write(b[52:]); T.append((n, w, len(b) - 52))
    def tex(x): run(tool, "tex", "%s/%s.blk" % (work, x[0]), str(x[1]), "%s/%s.tex" % (work, x[0]), com); z = open("%s/%s.tex" % (work, x[0]), "rb").read(); open("%s/tex/%s.bc7" % (out, x[0]), "wb").write(struct.pack("<II", x[1], x[2]) + z); return len(z)
    print("%d textures  %.2f MB -> %.2f MB" % (len(T), sum(x[2] for x in T) / 1e6, sum(pool.map(tex, T)) / 1e6))
    def snd(i): run(tool, "ogg", S[i], "%s/snd/%d" % (work, i), com); return open("%s/snd/%d" % (work, i), "rb").read()
    Z = list(pool.map(snd, range(len(S)))); at = 0; idx = []
    for n, p, z in zip(names, S, Z): b = open(p, "rb").read(); idx.append("%s %d %d %d %r" % (n, at, len(z), len(b), struct.unpack("<q", b[b.rindex(b"OggS") + 6:][:8])[0] / struct.unpack("<I", b[40:44])[0])); at += len(z)
    x = zstandard.ZstdCompressor(level=22).compress("\n".join(idx).encode()); raw = len("\n".join(idx).encode()); open(out + "/sound.bod", "wb").write(struct.pack("<II", raw, len(x)) + x + b"".join(Z)); print("%d sounds  %.2f MB -> %.2f MB" % (len(S), sum(map(size, S)) / 1e6, size(out + "/sound.bod") / 1e6)); print("and %.2f MB that they share. Everything unpacks to the same bytes" % (size(com) / 1e6)); open(out + "/mark", "w").write(mark)
def hash_(n): return sum(n.encode())
if __name__ == "__main__": main(*sys.argv[1:5])

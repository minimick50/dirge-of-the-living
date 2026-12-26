"""Takes an exported .pck apart and writes it again as two, so that no single file is too big to host. On the way every model in it is
swapped for its packed self (see bodall.py), and pictures that are kept without loss are kept a little tighter. The game opens the
second file by itself (see Settings._init). Run it from game/, with a Python that has Pillow.
split.py BringOutTheDead.pck BringOutTheDead2.pck BOD   where BOD is what bodall.py made"""
import hashlib, io, os, re, struct, sys
from concurrent.futures import ThreadPoolExecutor
SRC, SND, BOD = sys.argv[1:4]; VILLAGE = {"smith", "granny", "stout", "lad", "maid", "dame", "clerk", "logger", "minstrel", "boy", "stranger", "sheep", "pig", "cat", "cow"}; PEOPLE = {f for f in os.listdir("assets/chars") if f.endswith(".glb") and f[:-4] not in VILLAGE}
def SECOND(p): m = re.search(r"imported/(.+\.glb)-[0-9a-f]+\.scn$", p); return m[1] not in PEOPLE if m else re.search(r"data/sound\.bod$|assets/tex/.*_n\.bc7$", p) is not None
b = open(SRC, "rb").read(); head = b[:112]; flags, base, at = struct.unpack("<IQQ", head[20:40]); n = struct.unpack("<I", b[at:at + 4])[0]; at += 4; files = []
assert head[:4] == b"GDPC" and flags & 2, "not the kind of pack this knows"  # offsets are counted from the file base
for _ in range(n):
    L = struct.unpack("<I", b[at:at + 4])[0]; name = b[at + 4:at + 4 + L]; at += 4 + L; off, size = struct.unpack("<QQ", b[at:at + 16]); files.append([name, b[base + off:base + off + size], b[at + 32:at + 36]]); at += 36
def tighter(d):
    """the same pixels, all of them, looked at for longer"""
    from PIL import Image
    i = d.find(b"RIFF", 0, 80)
    if d[:4] != b"GST2" or i < 0 or d[i + 12:i + 16] != b"VP8L" or struct.unpack("<I", d[i + 4:i + 8])[0] + 8 != len(d) - i or struct.unpack("<I", d[i - 4:i])[0] != len(d) - i: return d
    known = os.path.join(BOD, "webp", hashlib.md5(d).hexdigest())
    if os.path.exists(known): w = open(known, "rb").read()
    else: f = io.BytesIO(); im = Image.open(io.BytesIO(d[i:])); im.save(f, "WEBP", lossless=True, quality=100, method=5, exact=True); w = f.getvalue(); os.makedirs(os.path.dirname(known), exist_ok=True); open(known, "wb").write(w)
    old, new = (Image.open(io.BytesIO(x)) for x in (d[i:], w)); old.load(); new.load()
    return d[:i - 4] + struct.pack("<I", len(w)) + w if w[12:16] == b"VP8L" and len(w) < len(d) - i and new.mode == old.mode and new.tobytes() == old.tobytes() else d
def better(f):
    p = f[0].rstrip(b"\0").decode(); d = f[1]; q = os.path.join(BOD, "models", os.path.basename(p))
    if re.search(r"\.scn$|shades\.res$", p) and os.path.exists(q):
        raw = struct.unpack("<I", d[12:16])[0] if d[:4] == b"RSCC" else len(d); z = open(q, "rb").read(); return b"RSCC" + struct.pack("<IIII", 5, raw + 1, raw, len(z)) + z + b"RSCC"
    return tighter(d) if p.endswith(".ctex") else d
was = sum(len(f[1]) for f in files)
with ThreadPoolExecutor(4) as e:
    for f, d in zip(files, e.map(better, files)): f[1] = d
def write(path, keep):
    pad = lambda f: f.write(b"\0" * (-f.tell() % 32)); out = []
    with open(path, "wb") as f:
        f.write(head); pad(f); start = f.tell()
        for name, d, fl in keep: pad(f); out.append((name, f.tell() - start, len(d), hashlib.md5(d).digest(), fl)); f.write(d)
        pad(f); d = f.tell(); f.write(struct.pack("<I", len(out)))
        for name, off, size, md5, fl in out: f.write(struct.pack("<I", len(name)) + name + struct.pack("<QQ", off, size) + md5 + fl)
        f.seek(24); f.write(struct.pack("<QQ", start, d))
    return len(out)
snd = [f for f in files if SECOND(f[0].rstrip(b"\0").decode())]; rest = [f for f in files if f not in snd]; k = write(SND, snd), write(SRC, rest); m = lambda p: round(os.path.getsize(p) / 1e6, 1)
print("contents %.1f MB -> %.1f MB.  second: %d files, %s MB.  the rest: %d files, %s MB" % (was / 1e6, sum(len(f[1]) for f in files) / 1e6, k[0], m(SND), k[1], m(SRC)))

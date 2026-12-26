"""lists one-line blocks where a statement after an inner if/for would be captured by it"""
import re, sys, glob
def split(s):
    out, d, q, cur = [], 0, None, ""
    for ch in s:
        if q: cur += ch; q = None if ch == q else q; continue
        if ch in "\"'": q = ch
        if ch == "#": break
        if ch in "([{": d += 1
        if ch in ")]}": d -= 1
        if ch == ";" and d == 0: out.append(cur.strip()); cur = ""
        else: cur += ch
    out.append(cur.strip()); return out
for f in sys.argv[1:] or sorted(glob.glob("/home/user/necromancer/game/src/*.gd")):
    for n, l in enumerate(open(f), 1):
        body = l.strip()
        if re.match(r"(if|elif|else|for|while|match|func|static func)\b", body): body = re.sub(r"^", "", body)
        st = split(body)
        for i, s in enumerate(st[:-1]):
            if i > 0 and re.match(r"(if|for|while|elif|else)\b", s): print(f"{f.split('/')[-1]}:{n}: [{s[:60]}] captures [{'; '.join(st[i+1:])[:70]}]"); break
# a lambda assigned on a one-line statement list swallows everything after it
for f in sys.argv[1:] or sorted(glob.glob("/home/user/necromancer/game/src/*.gd")):
    for n, l in enumerate(open(f), 1):
        st = split(l.strip())
        for i, s in enumerate(st[:-1]):
            if re.search(r"(:?=)\s*func\(", s) and s.count("(") == s.count(")"): print(f"LAMBDA {f.split('/')[-1]}:{n}: [{s[:70]}] swallows [{'; '.join(st[i+1:])[:80]}]"); break

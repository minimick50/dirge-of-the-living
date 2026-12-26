"""Finds an else or elif that belongs to a different if than the layout suggests.
In GDScript, after a line such as `if a: if b: x`, an else on the next line answers `if b`, not `if a`."""
import glob, re, sys


def plain(s):
    """the line without its strings, its comment and whatever is inside brackets"""
    o, q, d, i = [], "", 0, 0
    while i < len(s):
        c = s[i]
        if q:
            if c == "\\": i += 1
            elif c == q: q = ""
        elif c in "\"'": q = c
        elif c == "#": break
        elif c in "([{": d += 1
        elif c in ")]}": d = max(0, d - 1)
        elif d == 0: o.append(c)
        i += 1
    return "".join(o)


bad = 0
for f in sys.argv[1:] or sorted(glob.glob("src/*.gd") + glob.glob("tests/*.gd")):
    L = open(f).read().split("\n")
    for i, a in enumerate(L):
        if not re.match(r"\t*(else|elif)\b", a): continue
        n = len(a) - len(a.lstrip("\t")); j = i - 1
        while j >= 0 and (not L[j].strip() or L[j].strip().startswith("#")): j -= 1
        b = L[j]
        if len(b) - len(b.lstrip("\t")) != n: continue
        k = len(re.findall(r"(?:^|[;:]\s*)(?:if|elif)\b[^;]*?:", re.sub(r"(;|:) ", r"\1", plain(b.strip())).replace(":", ": ").replace(";", "; ")))
        m = [x for x in re.split(r"(?<=[:;])\s*", plain(b.strip())) if re.match(r"(if|elif)\b", x)]
        if len(m) > 1: bad += 1; print(f"{f}:{j + 1}: {b.strip()[:140]}\n      {a.strip()[:100]}")
print(bad, "to look at"); sys.exit(bad > 0)

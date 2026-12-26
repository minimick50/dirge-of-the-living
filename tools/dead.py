"""lists functions, variables, constants, signals, shader uniforms and data keys that nothing uses"""
import re, glob, sys, os, collections
root = sys.argv[1] if len(sys.argv) > 1 else "../game"
src = {p: open(p).read() for p in glob.glob(root + "/src/*.gd")}; tst = "".join(open(p).read() for p in glob.glob(root + "/tests/*.gd")); sh = {p: open(p).read() for p in glob.glob(root + "/shaders/*")}
def strip(s): return re.sub(r"#(?![0-9a-fA-F]{6})[^\n\"']*$", "", s, flags=re.M)
allsrc = "\n".join(strip(s) for s in src.values()); words = collections.Counter(re.findall(r"[A-Za-z_]\w*", allsrc)); tw = collections.Counter(re.findall(r"[A-Za-z_]\w*", tst)); CB = {"_ready", "_process", "_input", "_unhandled_input", "_init", "_exit_tree", "_enter_tree", "_draw"}
for p, s in sorted(src.items()):
    s = strip(s); f = os.path.basename(p); out = []
    for kind, rx in (("func", r"^(?:static )?func (\w+)"), ("signal", r"^signal (\w+)"), ("const", r"^const (\w+)"), ("var", r"(?:^|; ?)(?:static )?var (\w+)")):
        for m in re.finditer(rx, s, re.M):
            n = m.group(1)
            if n in CB: continue
            line = s[s.rfind("\n", 0, m.start() + 1) + 1:]
            if kind == "var" and line.startswith("\t"):
                a = s.rfind("\nfunc ", 0, m.start()); a = max(a, s.rfind("\nstatic func ", 0, m.start())); b = s.find("\nfunc ", m.end()); body = s[a:b if b > 0 else None]
                if len(re.findall(r"\b%s\b" % n, body)) == 1: out.append(("local", n))
            elif words[n] == 1: out.append((kind + (" (tests only)" if tw[n] else ""), n))
    if out: print(f, "; ".join("%s %s" % o for o in out))
gl = allsrc + tst
for p, s in sorted(sh.items()):
    body = s; inc = "".join(sh[q] for q in sh if os.path.basename(q) in s and q != p); users = "".join(t for q, t in sh.items() if os.path.basename(p) in t); un = []
    for m in re.finditer(r"uniform \w+ (\w+)", s):
        n = m.group(1); used = len(re.findall(r"\b%s\b" % n, body + inc + users)); sets = n in gl
        if used < 2: un.append(n + " (never read)")
        elif not sets and not s[m.start() - 7:m.start()].strip().endswith("global") and "=" not in s[m.end():s.find(";", m.end())]: un.append(n + " (never set)")
    if un: print(os.path.basename(p), "uniforms:", ", ".join(un))
    b = os.path.basename(p)
    if b not in allsrc and not any(b in t for q, t in sh.items() if q != p): print("shader never loaded:", b)

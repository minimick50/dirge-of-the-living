import sys; sys.argv = ["x", "/tmp"]; sys.path.insert(0, "/home/user/necromancer/tools")
import icons, sdf, numpy as np; from PIL import Image
(sv, st), (jv, jt) = sdf.skull(.0032, 2400); P = [(sv, st, icons.BONE, False), (jv, jt, (.72, .66, .52), False)]
for s in (1, -1): v, t = sdf.mesh(sdf.sph((s * .031, -.008, .07), .014), (s * .031 - .02, -.03, .05), (s * .031 + .02, .015, .09), .006); P.append((v, t, icons.SOUL, True))
icons.OUT = "/tmp"; icons.comp("ico", [icons.ras(P, .25, .05, 0, .78)], icons.SOUL, 9); Image.open("/tmp/ico.png").resize((256, 256), Image.LANCZOS).save("/home/user/necromancer/game/icon.png")

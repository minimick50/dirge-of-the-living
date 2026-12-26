"""stick-figure contact sheets to check clips"""
import numpy as np
from PIL import Image, ImageDraw
import anim as A
def sheet(clips, path, cols=12, S=110):
    im = Image.new("RGB", (cols * S, len(clips) * S), (18, 18, 22)); d = ImageDraw.Draw(im)
    for r, (name, loc, pos) in enumerate(clips):
        for c in range(cols):
            f = int(round(c * (len(loc) - 1) / (cols - 1))); P, T, W = A.fk(loc[f], pos[f])
            th = np.radians(35); M = lambda p: (c * S + S / 2 + (p[0] * np.cos(th) + p[2] * np.sin(th)) * S * .46, r * S + S * .93 - p[1] * S * .46)
            d.line([c * S + 8, r * S + S * .93, c * S + S - 8, r * S + S * .93], fill=(60, 60, 60))
            for i, n in enumerate(A.NAMES):
                col = (90, 200, 255) if n[0] == "L" and n != "LowerBack" else (255, 140, 90) if n[0] == "R" else (230, 230, 230)
                d.line([M(P[i]), M(T[i])], fill=col, width=2)
            g = W[A.IX["RightHand"]].apply(A.GRIP["R"][1]); h = P[A.IX["RightHand"]]
            d.line([M(h), M(h + g * .5)], fill=(255, 255, 90))
        d.text((3, r * S + 2), f"{name} {len(loc)/30:.1f}s", fill=(255, 255, 0))
    im.save(path)

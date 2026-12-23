"""Bake backlit rock layers for the parallax shader using NumPy and Pillow."""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

W, H = 896, 480
# Outline the negative space. Each row is a group of openings in the same wall.
MOUTHS = [
    [[(185,249),(227,190),(296,154),(340,91),(393,81),(475,122),(531,137),
      (611,221),(673,237),(734,293),(560,282),(492,305),(402,302),(271,273)]],
    [[(151,292),(218,228),(249,159),(326,133),(359,161),(373,236),(345,285)],
     [(407,268),(445,159),(499,87),(573,109),(622,187),(646,252),(681,288),(529,310)]],
    [[(219,243),(265,207),(320,101),(391,70),(446,126),(474,198),(539,222),
      (600,192),(694,215),(732,264),(576,275),(522,299),(356,277),(317,251)]],
    [[(123,263),(173,204),(322,175),(369,125),(524,101),(609,143),(645,187),
      (594,243),(566,301),(491,298),(437,261),(367,255),(325,222),(210,264)]],
    [[(219,314),(271,243),(283,166),(378,107),(425,135),(490,124),(552,212),
      (608,253),(634,301),(477,282),(405,303),(333,273)],
     [(624,139),(672,126),(721,180),(716,235),(665,203)]],
    [[(161,235),(235,142),(285,128),(314,187),(283,270)],
     [(347,236),(395,112),(469,83),(547,123),(568,237),(518,278),(411,263)],
     [(576,281),(610,169),(660,112),(687,158),(684,212),(735,257)]],
    [[(184,215),(268,150),(306,96),(369,129),(420,108),(479,122),(508,180),
      (596,156),(651,219),(731,238),(692,276),(538,283),(424,251),(365,213),(303,252)]],
    [[(180,274),(208,170),(319,112),(366,176),(372,227),(416,201),(495,135),
      (536,77),(589,124),(615,228),(687,283),(523,297),(425,261),(288,305)]],
]


def wall(index, shapes):
    rng = np.random.default_rng(429 + index)
    y, x = np.indices((H, W))

    def noise(sx, sy):
        grid = rng.standard_normal((H // sy + 2, W // sx + 2)).astype("float32")
        return np.asarray(Image.fromarray(grid).resize((W, H), Image.Resampling.BICUBIC))

    window = Image.new("L", (W, H))
    for shape in shapes:
        ImageDraw.Draw(window).polygon(shape, fill=255)
    light = np.asarray(window.filter(ImageFilter.GaussianBlur(75))) / 255
    grain = noise(26, 58) + .55*noise(7, 24) + .33*noise(3, 7)
    facets = np.floor(np.clip(grain, -2, 2)*2.5)
    strata = np.floor((y+noise(52,49)*11+noise(6,13)*2)/9)
    cracks = ((strata % 4 < 1) & (grain < .35))*5
    result = np.full((H, W), 255)
    # Larger nearby layers overlap the distant rock in places, leaving
    # broken bands of reflected light.
    for layer in range(3):
        scale = .94 + .34*layer
        dx = 17*noise(54, 65) + 6*noise(14, 26) + 2*noise(4, 6)
        dy = 14*noise(70, 54) + 5*noise(17, 29) + 2*noise(4, 7)
        u = (W/2 + (x-W/2+dx)/scale).astype(int).clip(0,W-1)
        v = (208 + (y-208+dy)/scale).astype(int).clip(0,H-1)
        sky = Image.fromarray(np.asarray(window)[v,u])
        pen = ImageDraw.Draw(sky)
        rows = np.asarray(sky)
        for ceiling in [True, False]:
            for _ in range(49 if ceiling else 19):
                a = int(rng.integers(W))
                gaps = np.flatnonzero(rows[:,a])
                if not gaps.size:
                    continue
                b = int(gaps[0] if ceiling else gaps[-1])
                if b in (0,H-1):
                    continue
                length = int((6 + 40*rng.random()**3)*scale)
                width = int(length*rng.uniform(.07,.28))+1
                sign = 1 if ceiling else -1
                tip = b + sign*length
                if ceiling:
                    pen.polygon([(a-width,b-12),(a-2,tip-5),(a,tip),
                                 (a+2,tip-8),(a+width,b-12)],fill=0)
                else:
                    pen.polygon([(a-width*3,b+8),(a-width,tip+5),(a+width,tip),
                                 (a+width+2,tip+7),(a+width*3,b+6)],fill=0)
        edge = np.asarray(sky.filter(ImageFilter.GaussianBlur(8))) / 255
        rim = np.asarray(sky.filter(ImageFilter.MaxFilter(3))) > 0
        shade = (16 + 20*(2-layer) + facets*2.6 + light*(32-6*layer) - cracks
                 + edge*(39+grain*12) + rim*(7+facets*2))
        result = np.where(np.asarray(sky)>0,result,shade.clip(2,126))
    # Keep only stone connected to the cave wall, never floating fragments.
    connected = Image.fromarray((result < 255).astype("uint8")).copy()
    ImageDraw.floodfill(connected, (0, 0), 2)
    result[np.asarray(connected) == 1] = 255
    if not .05 < (result == 255).mean() < .45:
        raise ValueError(f"Invalid cave opening in panel {index}")
    return Image.fromarray(result.astype("uint8"))


if __name__ == "__main__":
    atlas = Image.new("L", (4*W, 2*H))
    for i, shapes in enumerate(MOUTHS):
        atlas.paste(wall(i, shapes), (i%4*W, i//4*H))
    atlas.save(Path(__file__).resolve().parents[1] / "godot/game/grottoes.png")

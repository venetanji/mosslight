"""Inspect the camp and regional enemy textures before exporting."""
import json
from pathlib import Path
from PIL import Image, ImageChops, ImageStat

ROOT = Path(__file__).resolve().parents[1] / "godot" / "game"
COLUMNS = 24
COUNTS = {"idle":120, "run":120, "windup":84, "strike":54, "stagger":30, "death":72}


def check(path, side, colors):
    with Image.open(path) as image:
        assert image.size == (side*COLUMNS, side*20), path
        assert image.mode == "P" and image.info.get("transparency") == 0, path
        assert len(image.getcolors()) <= colors+1, path
        start = 0
        for action, count in COUNTS.items():
            poses = set()
            for frame in range(start, start+count):
                x, y = frame % COLUMNS * side, frame // COLUMNS * side
                tile = image.crop((x, y, x+side, y+side))
                tag = (path.name, action, frame-start)
                box = tile.getbbox()
                assert box and min(box[:2]) > 0 and max(box[2:]) < side, tag
                assert tile.histogram()[0] < side**2-100, tag
                poses.add(tile.tobytes())
            # A one-shot can settle on its last pose. A looping gait should
            # have a fresh sample throughout its 120-frame cycle.
            threshold = count if action=="run" else .90*count
            assert len(poses) >= threshold, (path.name, action, len(poses))
            start += count
        assert start == COLUMNS*20


def check_hearth():
    forms = ["slime", "beetle", "cap", "moth", "crab", "bud"]
    with Image.open(ROOT / "hearth.png") as image:
        assert image.size == (64*COLUMNS, 64*6*len(forms))
        for row, form in enumerate(forms):
            poses, masks = set(), []
            for i in range(144):
                x, y = i % COLUMNS * 64, (row*6 + i//COLUMNS)*64
                tile = image.crop((x, y, x+64, y+64))
                mask = tile.getchannel("A")
                box = mask.getbbox()
                assert box and min(box[:2]) > 0 and max(box[2:]) < 64, (form, i)
                assert form == "moth" or box[3] == 56, (form, i, box)
                masks.append(mask)
                poses.add(tile.tobytes())
            assert len(poses) == 144, (form, len(poses))
            # Bound changes in silhouette, including the last-to-first seam.
            # Wing strokes cover more pixels than a breathing motion.
            for i, mask in enumerate(masks):
                delta = ImageChops.difference(mask, masks[i-1])
                change = ImageStat.Stat(delta).sum[0] / 255
                assert change <= (64 if form == "moth" else 16), (form, i, change)
    print("PASS camp poses, grounded feet and smooth loop boundaries")


def check_forms():
    lengths = dict(idle=144, run=72, strike=72, windup=120, guard=90, stagger=108, dive=72)
    total = 0
    for kind in ("slime", "bat", "beetle", "cap", "moth", "crab", "bud"):
        folder = ROOT / kind
        actions = json.loads((folder / "pack.json").read_text())["actions"]
        for move, clip in actions.items():
            count, columns = clip["poses"], clip["columns"]
            assert count == lengths[move] and count % columns == 0
            w, h = clip["cell"]
            with Image.open(folder / clip["atlas"]) as source:
                image = source.convert("RGBA")
            assert image.size == (columns*w, 12*count//columns*h)
            for name, cut in clip["clips"].items():
                if cut["flip"]: continue
                seen = set()
                for i in range(count):
                    x, y = i%columns*w, (cut["row"]+i//columns)*h
                    pose = image.crop((x, y, x+w, y+h))
                    box = pose.getbbox()
                    tag = (kind, move, name, i)
                    assert box and min(box[:2]) > 0 and box[2] < w and box[3] < h, tag
                    if kind not in ("bat","moth"):
                        assert box[3] == clip["pivot"][1], tag
                    assert pose.tobytes() not in seen, tag
                    seen.add(pose.tobytes())
                total += len(seen)
    print(f"PASS {total} distinct form poses across all clips, directions and palettes")


def check_combat():
    # Count actual drawings. Some downstrokes and settled falls hold a pose.
    def check_strip(atlas, size, start, count, minimum, rows=1):
        w,h=size
        columns=atlas.width//w
        poses=set()
        for n in range(count):
            i=start+n+(n//columns)*(rows-1)*columns
            x,y=i%columns*w,i//columns*h
            tile=atlas.crop((x,y,x+w,y+h))
            assert tile.getbbox(), (atlas.filename, start, n)
            poses.add(tile.tobytes())
        assert len(poses)>=minimum, (atlas.filename, start, len(poses))

    with Image.open(ROOT/"effects.png") as atlas:
        for row in range(9):
            check_strip(atlas,(32,32),row*48,144,138,9)
    for name,clips in [("swings",9),("pairs",6)]:
        with Image.open(ROOT/(name+".png")) as atlas:
            for clip in range(clips):
                check_strip(atlas,(102,100),clip*72,72,70)
    with Image.open(ROOT/"fall.png") as atlas:
        check_strip(atlas,(64,64),0,180,120)
        for clip in range(24):
            check_strip(atlas,(64,64),180+120*clip,120,100)
    print("PASS nine effects, 15 weapon arcs and 25 defeat clips")


def main():
    check_hearth()
    check_forms()
    check_combat()
    for library in ("motion", "pixel_c"):
        folder = ROOT / library
        files = [folder / f"{i}.png" for i in range(25)]
        assert set(folder.glob("*.png")) == set(files)
        for i, path in enumerate(files):
            side, colors = (112, 112) if library == "motion" else (100, 26) if i >= 20 else (56, 18)
            check(path, side, colors)
        print(f"PASS {library} {len(files)*sum(COUNTS.values())} framed poses, indexed transparency and unique travel loops")


if __name__ == "__main__":
    main()

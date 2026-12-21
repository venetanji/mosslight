"""Inspect every frame of the regional enemy textures before exporting."""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1] / "godot" / "game" / "motion"
CELL = 112
COLUMNS = 24
COUNTS = {"idle":120, "run":120, "windup":84, "strike":54, "stagger":30, "death":72}


def check(path):
    with Image.open(path) as image:
        assert image.size == (CELL*COLUMNS, CELL*20), path
        assert image.mode == "P" and image.info.get("transparency") == 0, path
        start = 0
        for action, count in COUNTS.items():
            poses = set()
            for frame in range(start, start+count):
                x, y = frame % COLUMNS * CELL, frame // COLUMNS * CELL
                tile = image.crop((x, y, x+CELL, y+CELL))
                tag = (path.name, action, frame-start)
                box = tile.getbbox()
                assert box and min(box[:2]) > 0 and max(box[2:]) < CELL, tag
                assert tile.histogram()[0] < CELL**2-100, tag
                poses.add(tile.tobytes())
            # A one-shot can settle on its last pose. A looping gait should
            # have a fresh sample throughout its 120-frame cycle.
            threshold = count if action=="run" else .90*count
            assert len(poses) >= threshold, (path.name, action, len(poses))
            start += count
        assert start == COLUMNS*20


def main():
    files = {ROOT / f"{i}.png" for i in range(22)}
    assert set(ROOT.glob("*.png")) == files
    for path in sorted(files):
        check(path)
    print(f"PASS {len(files)*sum(COUNTS.values())} framed poses, indexed transparency and unique travel loops")


if __name__ == "__main__":
    main()

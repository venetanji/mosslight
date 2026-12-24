"""Run one release check from a clean checkout and keep commit-specific evidence."""

import argparse
from collections import Counter
from functools import partial
from hashlib import sha256
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
from threading import Thread

from build_desktop import desktop

SEEDS = [1, 17, 93, 4826, 5, 42, 100, 2026, 5100, 731, 101, 387, 104729, 9999]


def write_json(path, data):
    path.write_text(json.dumps(data, indent=2, sort_keys=True) + "\n")


def digest(path):
    return sha256(path.read_bytes()).hexdigest()


def summarize(log, seeds):
    floors = [json.loads(line[6:]) for line in log.splitlines() if line.startswith("FLOOR ")]
    result, = [json.loads(line[11:]) for line in log.splitlines() if line.startswith("PASS audit ")]
    expected = [(s, d) for s in seeds for d in range(1, result["depths"] + 1)]
    rooms = [r for f in floors for r in f["rooms"]]
    if (not rooms or [(f["seed"], f["depth"]) for f in floors] != expected
            or result["climbs"] != len(rooms) or result["hops"] <= 0):
        raise RuntimeError("Incomplete floor or physics sample")
    result.update(seeds=seeds, floors=len(floors), fallbacks=sum(f["fallbacks"] for f in floors),
                  repairs=sum(f["overhead_repairs"] for f in floors),
                  loops_histogram=Counter(f["loops"] for f in floors))
    result["fallback_fraction"] = result["fallbacks"] / len(rooms)
    for name in ("ascent", "bank", "main_path"):
        counts = Counter(row[name] for row in (floors if name == "main_path" else rooms))
        result[name] = dict(distinct=len(counts), most_common=counts.most_common(6),
                            frequency_histogram=Counter(counts.values()))
    return result, floors


def web(out, run):
    from benchmark_web import benchmark

    run("web-build", "tools/build.sh")
    handler = partial(SimpleHTTPRequestHandler, directory="build")
    with ThreadingHTTPServer(("127.0.0.1", 0), handler) as server:
        Thread(target=server.serve_forever, daemon=True).start()
        url = f"http://127.0.0.1:{server.server_port}/"
        try:
            for name in ("web", "touch"):
                run(name, sys.executable, f"tools/test_{name}.py", url)
            timings = benchmark(url, out)
        finally:
            server.shutdown()
    for folder, shots in [("web", ["title", "platform", "overhead", "continued"]),
                          ("touch", ["play", "overhead"])]:
        for shot in shots:
            shutil.copyfile(f"work/{folder}/{shot}.png", out / f"{folder}-{shot}.png")
    write_json(out / "timings.json", timings)
    return dict(pack_sha256=digest(Path("build/index.pck")),
                **{k: v for k, v in timings.items() if k != "jump_raf_intervals_ms"})


def linux(run, headless):
    run("linux-build", "tools/build_linux.sh")
    archive = Path("work/linux/Mosslight-linux-x86_64.zip")
    # Also allow diagnostics on builders where X11 is unavailable.
    with tempfile.TemporaryDirectory(dir="work") as tmp:
        run("extract", "unzip", "-q", str(archive), "-d", tmp)
        root = Path(tmp) / "Mosslight"
        tag, expected, revision = (root / "release.txt").read_text().split()
        game = root / "Mosslight.x86_64"
        if revision != commit() or expected != digest(game):
            raise RuntimeError("Wrong Linux build receipt")
        for mode, entry, marker in [
            ("picker", [str(root / "launch.sh"), "--offline"], "Mosslight launcher |"),
            ("game", [str(game)], "Mosslight game | " + tag),
        ]:
            log = run(mode, *entry, "--headless", "--quit-after", "5")
            if marker not in log:
                raise RuntimeError(f"Missing {mode} banner")
    if not headless:
        run("linux", "tools/test_linux.sh")
    return dict(archive_sha256=digest(archive), binary_sha256=expected, window_test=not headless)


def commit():
    if subprocess.check_output(["git", "status", "--porcelain"]) or Path("godot/override.cfg").exists():
        raise SystemExit("Use a clean checkout without godot/override.cfg")
    return subprocess.check_output(["git", "rev-parse", "HEAD"], text=True).strip()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("check", choices=["routes", "linux", "linux-headless", "web", "desktop"])
    parser.add_argument("--seeds", nargs="+", type=int, default=SEEDS)
    args = parser.parse_args()
    if len(set(args.seeds)) != len(args.seeds) or not all(0 < s <= 2147483647 for s in args.seeds):
        parser.error("Use distinct positive 32-bit seeds")
    os.chdir(Path(__file__).resolve().parents[1])
    revision = commit()
    base = Path("work/acceptance") / revision
    base.mkdir(parents=True, exist_ok=True)
    out = Path(tempfile.mkdtemp(prefix=args.check + "-", dir=base))
    print("Evidence directory", out, flush=True)

    def run(name, *cmd):
        print("Checking", name, flush=True)
        log = out / (name + ".log")
        with log.open("w") as stream:
            proc = subprocess.run(cmd, stdout=stream, stderr=subprocess.STDOUT, timeout=600)
        text = log.read_text()
        if proc.returncode or any(error in text for error in ("SCRIPT ERROR", "ERROR:", "FAIL ")):
            raise SystemExit(f"Failed {name}. See {log}\n{text[-2000:]}")
        return text

    with tempfile.TemporaryDirectory(dir="work") as home:
        for kind in ("DATA", "CONFIG", "CACHE"):
            os.environ[f"XDG_{kind}_HOME"] = str(Path(home).resolve() / kind.lower())
        engine = subprocess.check_output(["godot", "--version"], text=True).strip()
        if not engine.startswith("4.8.stable"):
            raise SystemExit(f"Expected Godot 4.8 stable, found {engine}")
        if args.check == "routes":
            run("import", "godot", "--headless", "--path", "godot", "--import")
            audio = run("field-audio", "godot", "--headless", "--audio-driver", "Dummy", "--path", "godot",
                        "--script", "res://tests/test_field_audio.gd", "--", "--groves")
            if "PASS field audio teardown" not in audio:
                raise SystemExit("Incomplete field audio checks")
            log = run("routes", "godot", "--headless", "--fixed-fps", "60", "--path", "godot",
                      "--script", "res://tests/audit_routes.gd", "--", *map(str, args.seeds))
            result, floors = summarize(log, args.seeds)
            write_json(out / "floors.json", floors)
        elif args.check == "web":
            result = web(out, run)
        elif args.check == "desktop":
            archives = desktop(out, revision, run)
            result = {p.name: digest(p) for p in archives}
            (out / "SHA256SUMS").write_text("".join(f"{h}  {n}\n" for n, h in result.items()))
        else:
            result = linux(run, args.check == "linux-headless")
    if commit() != revision:
        raise SystemExit("HEAD changed during acceptance")
    report = dict(commit=revision, godot=engine, check=args.check, result=result)
    write_json(out / "report.json", report)
    print("PASS", json.dumps(report))


if __name__ == "__main__":
    main()

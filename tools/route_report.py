"""Summarize one or more logs from test_route_lab.gd using only the standard library."""
from collections import Counter
import fileinput
import re

rooms = {}
baseline = {}
fallbacks = set()
for line in fileinput.input():
    if "ERROR:" in line or "FAIL " in line:
        raise SystemExit(line)
    if line.startswith("BASE "):
        _, seed, room, path = line.split()
        baseline[int(seed), int(room)] = path
    if line.startswith("FALLBACK "):
        fallbacks.add(int(line.split()[1]))
    if not line.startswith("ROOM "):
        continue
    _, seed, room, retries, nodes, edges, loops, branches, path, bounds = line.split(maxsplit=9)
    seed = int(seed)
    if seed in rooms:
        raise SystemExit(f"Duplicate seed {seed}")
    dims = list(map(int, re.findall(r"(\d+)\.0", bounds)))
    if baseline and (seed, int(room)) not in baseline:
        raise SystemExit(f'Missing original for seed {seed}, room {room}')
    rooms[seed] = [*map(int, (retries, nodes, edges, loops, branches)), path, *dims]

if baseline:
    old = Counter(baseline.values())
    print(len(baseline), "original rooms,", len(old), "signatures,", sum(n for _, n in old.most_common(6)), "in top six")
paths = Counter(row[5] for row in rooms.values())
print(len(rooms), "rooms,", len(fallbacks), "fallbacks")
print(len(paths), "unique signatures,", sum(n for _, n in paths.most_common(6)), "in top six")
print(paths.most_common(6))
print("Directed movement checks on accepted graphs", 4 * sum(row[2] for row in rooms.values()))
print("Retry counts", sorted(Counter(row[0] for row in rooms.values()).items()))
print("Independent cycles", sorted(Counter(row[3] for row in rooms.values()).items()))
print("Rooms with branches", sum(row[4] > 0 for row in rooms.values()))
print("Rooms with both climbs and descents", sum("U" in row[5] and "D" in row[5] for row in rooms.values()))
print("First jump", Counter(row[5][:2] for row in rooms.values()))
for label, col in [("Landings", 1), ("Edges", 2), ("Branches", 4), ("Main jumps", 5),
                   ("Side width", 6), ("Side height", 7), ("Top width", 8), ("Top height", 9)]:
    values = [len(row[col]) // 2 if col == 5 else row[col] for row in rooms.values()]
    print(label, min(values), max(values))

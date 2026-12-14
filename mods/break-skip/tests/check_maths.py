"""Checks the Break Skip maths outside the game.

1. The mod's way of finding stretches without notes (sorted note starts, then
   holds pushing a stretch's start) gives the same stretches as the interval
   union in tools/charts/chart_gaps.py, for every chart of the game.
2. The run-forward curve never goes backwards, never runs slower than the song
   and ends exactly on its target.
3. Prints what a skip does in the two songs the mod was made for.

Run it from the workspace folder after changing the settings or the curve in
break_skip.gml (the numbers below mirror the settings there):

    python -B mods/break-skip/tests/check_maths.py tools/charts/chart_gaps.py "<game folder>/Charts"
"""
import importlib.util
import math
import sys
from pathlib import Path

tool, charts = Path(sys.argv[1]), Path(sys.argv[2])
spec = importlib.util.spec_from_file_location("chart_gaps", tool)
cg = importlib.util.module_from_spec(spec)
spec.loader.exec_module(cg)

MIN_BREAK, LEAD_IN, CLEARANCE, MIN_SAVED = 10.0, 0.6, 2.5, 3.0


def mod_breaks(notes, rate=1.0):
    """A line-by-line port of vsmod_break_skip_find_breaks (times in ms)."""
    minimum = MIN_BREAK * 1000 * max(rate, 0.01)
    starts, holds = [], []
    for n in notes:
        if n["type"] == 3:
            continue
        starts.append(n["time"])
        if n["type"] == 2:
            end = n["extra"].get(1)
            if isinstance(end, (int, float)) and end > n["time"]:
                holds.append((n["time"], end))
    starts.sort()
    found, start = [], 0
    for to in starts:
        if to - start >= minimum:
            found.append([start, to])
        start = max(start, to)
    for ms, end in holds:
        for br in found:
            if ms <= br[0] and end > br[0]:
                br[0] = min(end, br[1])
    return [br for br in found if br[1] - br[0] >= minimum]


def reference_breaks(notes):
    """Interval union, as chart_gaps.gaps but with the intro starting at 0."""
    spans = cg.note_spans(notes)
    found, reach = [], 0.0
    for start, end, _ in spans:
        if start - reach >= MIN_BREAK:
            found.append([reach * 1000, start * 1000])
        reach = max(reach, end)
    return found


def run_curve(start, to, rate, t, duration):
    t = min(t, duration)
    u = t / duration
    ease = u * u * u * (u * (u * 6 - 15) + 10)
    return start + rate * t + (to - start - rate * duration) * ease


files = sorted(charts.rglob("*.vsb"))
bad = total = with_breaks = 0
for f in files:
    try:
        notes, _ = cg.read_chart(f)
    except Exception:
        continue
    total += 1
    a, b = mod_breaks(notes), reference_breaks(notes)
    if a:
        with_breaks += 1
    if len(a) != len(b) or any(abs(x[0] - y[0]) > 1e-6 or abs(x[1] - y[1]) > 1e-6 for x, y in zip(a, b)):
        bad += 1
        print("DIFFERENT", f.parent.name, f.stem, a, b)
print(f"break finder: {total} charts read, {with_breaks} with a skippable stretch, {bad} differ from the reference")

worst_back = 0.0
slowest = math.inf
end_error = 0.0
for rate in (0.35, 1.0, 1.75):
    for distance in (3.0, 5.0, 20.0, 58.0, 75.0, 300.0):
        start, to = 100.0, 100.0 + distance * rate
        duration = min(max(0.7 + 0.012 * distance, 0.7), 1.4)
        for fps in (30, 60, 144, 1000):
            prev, t = start, 0.0
            while t < duration:
                t += 1 / fps
                p = run_curve(start, to, rate, t, duration)
                dt = min(t, duration) - min(t - 1 / fps, duration)
                worst_back = min(worst_back, p - prev)
                if dt > 1e-9:
                    slowest = min(slowest, (p - prev) / dt / rate)
                prev = p
            end_error = max(end_error, abs(prev - to))
print(f"run curve: largest step backwards {worst_back:.6f} s, slowest speed {slowest:.3f} x the song's, end error {end_error:.2e} s")

for folder, diff in (("plaudite", "FINALE"), ("n7", "FINALE")):
    path = charts / folder / f"{diff}.vsb"
    if not path.exists():
        path = sorted((charts / folder).glob("*.vsb"))[-1]
    notes, _ = cg.read_chart(path)
    print(f"{folder}/{path.stem}:")
    saved_total = 0.0
    for start, to in mod_breaks(notes):
        opens, target = start / 1000 + LEAD_IN, to / 1000 - CLEARANCE
        saved = target - opens
        distance = saved
        duration = min(max(0.7 + 0.012 * distance, 0.7), 1.4)
        saved_total += saved - duration - 0.15
        print(f"    {cg.clock(start / 1000)} -> {cg.clock(to / 1000)}: prompt from {cg.clock(opens)}, lands {cg.clock(target)}, "
              f"run {duration:.2f} s, saves up to {saved - duration - 0.15:.1f} s")
    print(f"    all skips together: up to {saved_total:.0f} s")

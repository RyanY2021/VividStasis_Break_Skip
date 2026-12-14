"""Lists the stretches without notes in vivid/stasis charts (.vsb files).

A mod that acts between notes (Break Skip) needs to know where a song has no
notes and for how long. This reads the charts the way the game's own reader
does (v1_chart_reader in the decompiled code) and prints every stretch without
notes that is at least --min seconds long: before the first note, between two
notes, and after the last one.

    python tools/charts/chart_gaps.py <game folder>/Charts [--min 8] [--song plaudite]
    python tools/charts/chart_gaps.py <one chart>.vsb --notes --mods

Times are song time in seconds. The length of a song's audio is not in the
chart, so the stretch after the last note is only marked "to the end".
"""

import argparse
import struct
import sys
from pathlib import Path

# Note types in a chart file (LoadSong in the decompiled code).
NOTE_TYPES = {0: "chip", 1: "bumper", 2: "hold", 3: "bpm", 6: "mine", 7: "bumper mine", 8: "timing bumper"}
# Value types of a note's extra fields -> struct format (type_to_buffer_type).
EXTRA_TYPES = {176: "<B", 177: "<b", 178: "<I", 179: "<i", 181: "<e", 182: "<f", 183: "<B", 184: "str"}


class Reader:
    def __init__(self, data: bytes):
        self.data = data
        self.at = 0

    def take(self, fmt: str):
        size = struct.calcsize(fmt)
        value = struct.unpack_from(fmt, self.data, self.at)[0]
        self.at += size
        return value

    def u8(self):
        return self.take("<B")

    def s8(self):
        return self.take("<b")

    def f32(self):
        return self.take("<f")

    def string(self):
        end = self.data.index(b"\0", self.at)
        value = self.data[self.at:end].decode("utf-8", "replace")
        self.at = end + 1
        return value


def read_chart(path: Path):
    """Returns (notes, mods): notes are dicts, mods is None or a dict."""
    r = Reader(path.read_bytes())
    if r.data[:3] != b"VSC" or r.data[3] != 1 or r.data[4] != 0:
        raise ValueError("not a version 1 chart")
    r.at = 5
    notes, mods = [], None
    while True:
        flag = r.u8()
        if flag == 192:  # notes
            while True:
                flag2 = r.u8()
                if flag2 == 160:
                    notes.append(read_note(r))
                elif flag2 == 193:
                    break
        elif flag == 224:  # gimmick events ("mods")
            mods = read_mods(r)
        elif flag == 255:
            break
    return notes, mods


def read_note(r: Reader):
    note = {"time": 0.0, "lane": 0, "type": 0, "extra": {}}
    while True:
        flag = r.u8()
        if flag == 162:
            note["type"] = r.u8()
        elif flag == 163:
            note["lane"] = r.u8()
        elif flag == 164:
            note["time"] = r.f32()
        elif flag == 166:
            while True:
                kind = r.u8()
                if kind == 167:
                    break
                key = r.u8()
                fmt = EXTRA_TYPES[kind]
                note["extra"][key] = r.string() if fmt == "str" else r.take(fmt)
        elif flag == 161:
            return note


def read_mods(r: Reader):
    mods = {"proxies": 1, "obj": "obj_base_gimmick", "events": [], "per_frame": []}
    while True:
        flag = r.u8()
        if flag == 228:
            mods["proxies"] = r.u8()
        elif flag == 229:
            mods["obj"] = r.string()
        elif flag == 226:
            while True:
                flag3 = r.u8()
                if flag3 == 233:
                    mods["events"].append({
                        "beat": r.f32(), "beats": r.f32(), "ease": r.u8(),
                        "from": r.f32(), "to": r.f32(), "mod": r.u8(), "proxy": r.s8(),
                    })
                elif flag3 == 236:
                    mods["per_frame"].append({"beat": r.f32(), "end": r.f32(), "func": r.string()})
                elif flag3 == 227:
                    break
        elif flag == 225:
            return mods


def note_spans(notes):
    """(start, end, type) in seconds for everything that is a note on a lane, by start."""
    spans = []
    for n in notes:
        if n["type"] == 3:  # a BPM change is not a note
            continue
        start = n["time"]
        end = n["extra"].get(1, start) if n["type"] == 2 else start
        spans.append((start / 1000, max(start, end) / 1000, n["type"]))
    return sorted(spans)


def gaps(notes, minimum):
    """Stretches without notes of at least `minimum` seconds: (start, end or None)."""
    spans = note_spans(notes)
    if not spans:
        return []
    found = []
    if spans[0][0] >= minimum:
        found.append((0.0, spans[0][0]))
    reach = spans[0][1]
    for start, end, _ in spans[1:]:
        if start - reach >= minimum:
            found.append((reach, start))
        reach = max(reach, end)
    found.append((reach, None))
    return found


def clock(seconds):
    return f"{int(seconds // 60)}:{seconds % 60:06.3f}"


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("path", type=Path, help="a Charts folder, a song's folder or one .vsb file")
    parser.add_argument("--min", type=float, default=8.0, help="shortest stretch to list, in seconds (default 8)")
    parser.add_argument("--song", help="only chart folders whose name contains this text")
    parser.add_argument("--notes", action="store_true", help="also list every note")
    parser.add_argument("--mods", action="store_true", help="also list the gimmick events (times in beats)")
    args = parser.parse_args()

    files = [args.path] if args.path.is_file() else sorted(args.path.rglob("*.vsb"))
    if args.song:
        files = [f for f in files if args.song.lower() in f.parent.name.lower()]
    if not files:
        sys.exit("no .vsb charts found")

    for file in files:
        try:
            notes, mods = read_chart(file)
        except Exception as error:  # a chart this reader does not understand
            print(f"{file.parent.name}/{file.stem}: unreadable ({error})")
            continue
        spans = note_spans(notes)
        found = gaps(notes, args.min)
        middle = [g for g in found if g[1] is not None]
        if not (middle or args.notes or args.mods or len(files) == 1):
            continue
        last = f"last note ends {clock(found[-1][0])}" if found else "no notes"
        gimmick = mods["obj"] if mods else "-"
        print(f"{file.parent.name}/{file.stem}: {len(spans)} notes, {last}, gimmick {gimmick}")
        for start, end in middle:
            print(f"    {clock(start)} -> {clock(end)}   {end - start:7.2f} s without notes")
        if args.notes:
            for start, end, kind in spans:
                tail = f" -> {clock(end)}" if end > start else ""
                print(f"    note {clock(start)}{tail}  {NOTE_TYPES.get(kind, kind)}")
        if args.mods and mods:
            for e in mods["events"]:
                print(f"    mod beat {e['beat']:9.3f} +{e['beats']:8.3f}  #{e['mod']:3d}  {e['from']:g} -> {e['to']:g}  ease {e['ease']} proxy {e['proxy']}")
            for e in mods["per_frame"]:
                print(f"    per-frame beat {e['beat']:9.3f} -> {e['end']:9.3f}  {e['func']}")


if __name__ == "__main__":
    main()

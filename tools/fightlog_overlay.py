#!/usr/bin/env python3
"""Overlay spec for tools/make_short.py from a fight log (docs/marketing.md, docs/fight_log.md).

Builds, on the Short's output timeline: an Integrity readout for both ships in the top band (names,
numbers, bars; straight from the log's 0.1 s samples, so it matches the game's HUD) and timed
captions in a UI-style card under the gameplay.

  python3 tools/fightlog_overlay.py LOG.json OUT.json --segments 12-17,37-52.45 --offset -0.15 \
      --hold 1.6 --captions captions.txt

--segments  the same source ranges given to make_short.py (source video seconds).
--offset    video time = log time + offset (sync on a hit: when the HUD number changes).
--captions  file, one per line: SOURCE_TIME DURATION TEXT (source video seconds; "end" as the
            duration runs to the end of the Short).
Layout matches make_short.py at --crop 1760 on 2560x1440 footage (gameplay band 518..1402).
"""
import argparse
import json
import os

from PIL import ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONT_BOLD = os.path.join(ROOT, "assets/fonts/Quantico-Bold.ttf")
# UiStyle colours (docs/ui_style.md).
TEXT_STRONG, TEXT_MUTED, ACCENT = "0xd8d5ca", "0x80847d", "0xff4500"
FRIENDLY, HOSTILE = "0x6d8aa3", "0xa8625b"
W = 1080
# Readout (top band, under a title at y 60): name, number, bar per ship.
NAME_Y, NUM_Y, BAR_Y, BAR_W, BAR_H = 205, 245, 382, 380, 10
SIDES = [(270, FRIENDLY), (810, HOSTILE)]
CAPTION_Y, CAPTION_SIZE = 1450, 48


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("log")
    ap.add_argument("output")
    ap.add_argument("--segments", required=True)
    ap.add_argument("--caption-y", type=int, default=None)
    ap.add_argument("--offset", type=float, default=0.0)
    ap.add_argument("--hold", type=float, default=0.0)
    ap.add_argument("--captions", default=None)
    ap.add_argument("--names", default="", help="player,enemy (default: HARROW and the log's opponent)")
    a = ap.parse_args()

    log = json.load(open(a.log))
    # The Short's timeline as pieces (output start, log start, log end, speed): source-video
    # segments (video = log + offset).
    pieces, o = [], 0.0
    for r in a.segments.split(","):
        s0, s1 = (float(v) for v in r.split("-"))
        pieces.append((o, s0 - a.offset, s1 - a.offset, 1.0))
        o += s1 - s0
    total = o + a.hold

    def to_out(lt, src=False):
        """First output time showing log time `lt` (a source-video time with src=True)."""
        if src:
            lt -= a.offset
        for st, l0, l1, sp in pieces:
            if l0 - 1e-6 <= lt <= l1 + 1e-6:
                return st + (lt - l0) / sp
        return None

    def to_log(ot):
        for st, l0, l1, sp in pieces:
            if ot <= st + (l1 - l0) / sp + 1e-6:
                return l0 + (max(ot - st, 0.0)) * sp
        return pieces[-1][2]  # the hold: the last moment

    names = a.names.split(",") if a.names else ["HARROW", log["header"]["opponents"][0]["name"].rsplit("-", 1)[0]]
    samples = log["samples"]
    first = samples[0]
    maxes = [first[1][9], first[2][9]]
    kill_t = log["duration"] if log.get("result") == "victory" else None

    def values(lt):
        # The last sample at or before log time lt; a won fight's enemy is 0 from the kill.
        k = min(max(int(lt / 0.1), 0), len(samples) - 1)
        while k > 0 and samples[k][0] > lt:
            k -= 1
        while k + 1 < len(samples) and samples[k + 1][0] <= lt:
            k += 1
        sm = samples[k]
        enemy = max(round(sm[2][9]), 0) if sm[2][10] else 0
        if kill_t is not None and lt >= kill_t:
            enemy = 0
        return (max(round(sm[1][9]), 0), enemy)

    # Integrity intervals on the output timeline, one per change of the shown values (sampled at
    # 60 fps of output).
    runs = []
    n = int(total * 60) + 1
    for f in range(n):
        ot = f / 60.0
        vals = values(to_log(ot))
        if runs and runs[-1][2] == vals:
            runs[-1][1] = ot
        else:
            if runs:
                runs[-1][1] = ot
            runs.append([ot, ot, vals])
    runs[-1][1] = total
    texts, boxes = [], []
    for i, ((cx, col), name) in enumerate(zip(SIDES, names)):
        texts.append({"text": name.upper(), "t0": 0, "t1": total, "cx": cx, "y": NAME_Y, "size": 28,
                      "color": TEXT_MUTED, "spacing": True})
        boxes.append({"t0": 0, "t1": total, "x": cx - BAR_W // 2, "y": BAR_Y, "w": BAR_W, "h": BAR_H,
                      "color": "0x2a2c2a"})
    texts.append({"text": "VS", "t0": 0, "t1": total, "cx": W // 2, "y": NUM_Y + 40, "size": 32,
                  "color": TEXT_MUTED, "bold": True})
    for t0, t1, vals in runs:
        for (cx, col), v, mx in zip(SIDES, vals, maxes):
            texts.append({"text": str(v), "t0": t0, "t1": t1, "cx": cx, "y": NUM_Y, "size": 112,
                          "color": TEXT_STRONG, "bold": True})
            w = round(BAR_W * min(v / mx, 1.0))
            if w > 0:
                boxes.append({"t0": t0, "t1": t1, "x": cx - BAR_W // 2, "y": BAR_Y, "w": w, "h": BAR_H,
                              "color": col})

    # Captions: a dark card with a 2 px ACCENT frame (the UI's warning cards).
    if a.captions:
        font = ImageFont.truetype(FONT_BOLD, CAPTION_SIZE)
        for line in open(a.captions):
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            src, dur, text = line.split(None, 2)
            t0 = to_out(float(src), src=True)
            if t0 is None:
                continue
            t1 = total if dur == "end" else min(t0 + float(dur), total)
            tw = font.getlength(text.upper())
            bw, bh = int(tw) + 56, CAPTION_SIZE + 36
            cy = a.caption_y if a.caption_y is not None else CAPTION_Y
            bx, by = (W - bw) // 2, cy - 18
            boxes.append({"t0": t0, "t1": t1, "x": bx, "y": by, "w": bw, "h": bh, "color": "0x140c08@0.92"})
            for x, y, w, h in [(bx, by, bw, 2), (bx, by + bh - 2, bw, 2), (bx, by, 2, bh), (bx + bw - 2, by, 2, bh)]:
                boxes.append({"t0": t0, "t1": t1, "x": x, "y": y, "w": w, "h": h, "color": ACCENT})
            texts.append({"text": text.upper(), "t0": t0, "t1": t1, "x": "center", "y": cy,
                          "size": CAPTION_SIZE, "color": TEXT_STRONG, "bold": True})
    json.dump({"texts": texts, "boxes": boxes}, open(a.output, "w"), indent=1)
    print(f"{len(runs)} readout steps, {len(texts)} texts, {len(boxes)} boxes, {total:.2f} s")


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Vertical Short (1080x1920, 60 fps) from horizontal gameplay footage (docs/marketing.md).

Layout: the gameplay, cropped to a CROP-wide window and scaled to the full 1080 width, centred
vertically over a dark, blurred copy of the frame. The crop window pans horizontally between
keyframes with eased (smoothstep) moves, so the viewer doesn't notice the camera moving.

  python3 tools/make_short.py IN.mp4 OUT.mp4 --keys 0:0,30:0,45:256 [--start 5 --end 50]

--keys  time:x pairs; x = the crop window's left edge in source pixels (0 .. source width - crop).
        Holds before the first and after the last key; eases between neighbours. Times are on
        the output timeline (after --start).
--crop  crop window width in source pixels (default 2048 of 2560: gameplay 25% larger than
        uncropped; 1440 = a square, 1.8x larger, if the action fits).
--bg    blur (default) or black.
--segments  cut and join source ranges, e.g. 12-17,37-55.8 (instead of --start / --end).
--title / --subtitle  text in the top band (--brackets: accent [ ] around it; --title-y moves it); --footer / --footer-sub in the bottom band (--footer-y)
        (Quantico, the project font; title in the UI's strong text colour, optional accent "[ ]" brackets).
--hold  freeze the last frame this many seconds (silence under it), e.g. for an end caption.
--overlay  JSON of timed texts and boxes on the output timeline (tools/fightlog_overlay.py builds
        one from a fight log: Integrity readout and captions):
        {"texts": [{"text", "t0", "t1", "x" (px, or "center"), "cx" (centre x, instead of x), "y",
                    "size", "color", "bold", "spacing"}],
         "boxes": [{"t0", "t1", "x", "y", "w", "h", "color"}]}
"""
import argparse
import json
import os
import subprocess
import sys
import tempfile

from PIL import ImageFont

W, H, FPS = 1080, 1920, 60
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONT_BOLD = os.path.join(ROOT, "assets/fonts/Quantico-Bold.ttf")
FONT = os.path.join(ROOT, "assets/fonts/Quantico-Regular.ttf")
# UiStyle colours (docs/ui_style.md).
TEXT_STRONG, TEXT_MUTED, ACCENT = "0xd8d5ca", "0x80847d", "0xff4500"


def esc(text):
    """Text for drawtext inside a filtergraph file."""
    return text.replace("\\", "\\\\").replace("'", "\\'").replace(":", "\\:").replace("%", "\\%")


def draw(label, font, size, color, y, spacing=0, x="(w-text_w)/2", enable=None):
    t = esc(" ".join(label) if spacing else label)
    en = f":enable='{enable}'" if enable else ""
    return (f"drawtext=fontfile='{font}':text='{t}':fontsize={size}:fontcolor={color}:"
            f"x={x}:y={y}{en}")


def overlay_filters(spec):
    """drawtext / drawbox filters for an --overlay spec (times on the output timeline)."""
    out = []
    for b in spec.get("boxes", []):
        out.append(f"drawbox=x={b['x']}:y={b['y']}:w={b['w']}:h={b['h']}:color={b['color']}:t=fill:"
                   f"enable='between(t,{b['t0']:.3f},{b['t1']:.3f})'")
    for t in spec.get("texts", []):
        if "cx" in t:
            x = f"{t['cx']}-text_w/2"
        elif t.get("x", "center") == "center":
            x = "(w-text_w)/2"
        else:
            x = str(t["x"])
        out.append(draw(t["text"], FONT_BOLD if t.get("bold") else FONT, t["size"], t["color"], t["y"],
                        spacing=t.get("spacing", False), x=x,
                        enable=f"between(t,{t['t0']:.3f},{t['t1']:.3f})"))
    return out


def probe(path):
    out = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries",
                          "stream=width,height", "-of", "json", path],
                         check=True, capture_output=True, text=True).stdout
    s = json.loads(out)["streams"][0]
    return int(s["width"]), int(s["height"])


def x_expr(keys, max_x):
    """Piecewise eased expression for the crop x from [(t, x), ...] (sorted)."""
    keys = [(t, min(max(x, 0), max_x)) for t, x in keys]
    expr = str(keys[-1][1])
    for (t0, x0), (t1, x1) in reversed(list(zip(keys, keys[1:]))):
        if x0 == x1:
            seg = str(x0)
        else:
            u = f"(t-{t0})/{t1 - t0}"
            seg = f"{x0}+({x1 - x0})*({u})*({u})*(3-2*({u}))"
        expr = f"if(lt(t,{t1}),{seg},{expr})"
    return f"if(lt(t,{keys[0][0]}),{keys[0][1]},{expr})"


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("input")
    ap.add_argument("output")
    ap.add_argument("--keys", default="0:0", help="time:x pairs, e.g. 0:0,30:0,45:256")
    ap.add_argument("--crop", type=int, default=2048)
    ap.add_argument("--start", type=float, default=None)
    ap.add_argument("--end", type=float, default=None)
    ap.add_argument("--segments", default=None, help="source ranges to join, e.g. 12-17,37-55.8")
    ap.add_argument("--bg", choices=["blur", "black"], default="blur")
    ap.add_argument("--title", default="")
    ap.add_argument("--subtitle", default="")
    ap.add_argument("--footer", default="")
    ap.add_argument("--footer-sub", default="")
    ap.add_argument("--brackets", action="store_true", help="accent [ ] brackets around the title")
    ap.add_argument("--title-y", type=int, default=None)
    ap.add_argument("--footer-y", type=int, default=None)
    ap.add_argument("--hold", type=float, default=0.0)
    ap.add_argument("--overlay", default=None)
    ap.add_argument("--crf", type=int, default=18)
    a = ap.parse_args()

    sw, sh = probe(a.input)
    cw = min(a.crop, sw) // 2 * 2
    fg_h = round(W * sh / cw / 2) * 2          # foreground height at full width
    fg_y = (H - fg_h) // 2
    keys = sorted((float(t), int(x)) for t, x in (k.split(":") for k in a.keys.split(",")))
    xe = x_expr(keys, sw - cw)

    # Inputs: one per segment (seeked), joined with short audio fades at the cuts (no clicks).
    if a.segments:
        segs = [tuple(float(v) for v in r.split("-")) for r in a.segments.split(",")]
    else:
        segs = [(a.start, a.end)]
    inputs, graph = [], ""
    for i, (s0, s1) in enumerate(segs):
        if s0 is not None:
            inputs += ["-ss", str(s0)]
        if s1 is not None:
            inputs += ["-to", str(s1)]
        inputs += ["-i", a.input]
    if len(segs) > 1:
        parts = ""
        for i, (s0, s1) in enumerate(segs):
            d = s1 - s0
            graph += f"[{i}:a]afade=t=in:d=0.03,afade=t=out:st={d - 0.03:.3f}:d=0.03[a{i}];"
            parts += f"[{i}:v][a{i}]"
        graph += f"{parts}concat=n={len(segs)}:v=1:a=1[cv][ca];"
    else:
        graph += "[0:v]null[cv];[0:a]anull[ca];"
    if a.hold > 0:
        graph += (f"[cv]tpad=stop_mode=clone:stop_duration={a.hold}[cvh];"
                  f"[ca]apad=pad_dur={a.hold}[cah];")
        vsrc, amap = "[cvh]", "[cah]"
    else:
        vsrc, amap = "[cv]", "[ca]"
    graph += f"{vsrc}split=2[sbg][sfg];"

    if a.bg == "blur":
        # A 9:16 slice from the centre, blurred at quarter size (same look, far cheaper than a
        # big boxblur at full size), desaturated and darkened by scaling (x0.35: a brightness offset
        # leaves the drive plume as a bright blob).
        bw = sh * 9 // 16 // 2 * 2
        graph += (f"[sbg]crop={bw}:{sh}:{(sw - bw) // 2}:0,scale=270:480,boxblur=6:2,"
                  f"scale={W}:{H}:flags=bicubic,eq=saturation=0.75,lutyuv=y=val*0.35[bg];")
    else:
        graph += f"[sbg]nullsink;color=black:s={W}x{H}:r={FPS}[bg];"
    graph += f"[sfg]crop={cw}:{sh}:x='{xe}':y=0,scale={W}:{fg_h}:flags=lanczos,setsar=1[fg];"
    out = f"[bg][fg]overlay=0:{fg_y}:shortest=1"
    # Text: title block centred in the top band, footer block in the bottom band.
    if a.title:
        ty = a.title_y if a.title_y is not None else fg_y // 2 - (70 if a.subtitle else 40)
        out += "," + draw(a.title.upper(), FONT_BOLD, 76, TEXT_STRONG, ty)
        if a.subtitle:
            out += "," + draw(a.subtitle.upper(), FONT, 38, TEXT_MUTED, ty + 112, spacing=1)
    if a.title and a.brackets:
        # ACCENT brackets "[ ]" around the title block, like the UI's cards (2026-12-20, user
        # picked a "[" over the first version's rule under the title, then had it mirrored on the
        # right; dropped from the default the same day, user: title and game name only).
        tw = ImageFont.truetype(FONT_BOLD, 76).getlength(a.title.upper())
        bx, by = int((W - tw) / 2) - 34, ty - 8
        rx = W - bx - 4                      # the mirror image about the centre
        bh = (112 + 46 if a.subtitle else 92)
        for x, y, w, h in [(bx, by, 4, bh), (bx, by, 20, 4), (bx, by + bh - 4, 20, 4),
                           (rx, by, 4, bh), (rx - 16, by, 20, 4), (rx - 16, by + bh - 4, 20, 4)]:
            out += f",drawbox=x={x}:y={y}:w={w}:h={h}:color={ACCENT}:t=fill"
    if a.footer:
        fy = a.footer_y if a.footer_y is not None else fg_y + fg_h + (H - fg_y - fg_h) // 2 - (50 if a.footer_sub else 25)
        out += "," + draw(a.footer.upper(), FONT_BOLD, 58, TEXT_STRONG, fy, spacing=1)
        if a.footer_sub:
            out += "," + draw(a.footer_sub.upper(), FONT, 30, TEXT_MUTED, fy + 84, spacing=1)
    if a.overlay:
        with open(a.overlay) as f:
            out += "," + ",".join(overlay_filters(json.load(f)))
    graph += out + f",fps={FPS},format=yuv420p,setsar=1[v]"

    with tempfile.NamedTemporaryFile("w", suffix=".txt", delete=False) as f:
        f.write(graph)
        script = f.name
    cmd = ["ffmpeg", "-hide_banner", "-y"] + inputs + ["-/filter_complex", script, "-map", "[v]", "-map", amap,
            "-c:v", "libx264", "-preset", "slow", "-crf", str(a.crf), "-profile:v", "high",
            "-c:a", "aac", "-b:a", "192k", "-ar", "48000", "-movflags", "+faststart", a.output]
    try:
        r = subprocess.run(cmd)
    finally:
        os.unlink(script)
    sys.exit(r.returncode)


if __name__ == "__main__":
    main()

"""Generates the Harrow's model_parts (data/hulls/harrow.tres). Run: python3 tools/harrow_model.py
Forward is -Z, up +Y, metres. Hardpoints (unchanged): spinal (0,-0.8,-30), dorsal turret (0,4.6,-7),
ventral turret (0,-4,3), cells (0,4,6); drive nozzle (0,0,26). See docs/ships.md "Harrow model".
Since 2026-12-26 in the flagship's style (scripts/ui/flagship_model.gd): stepped blocks with cut edges, layered plates
standing off them, dark gaps between the sections, thin orange bands."""
import re

HULL = (0.64, 0.65, 0.66)
MID = (0.47, 0.48, 0.5)
DARK = (0.23, 0.235, 0.25)
PIT = (0.1, 0.105, 0.115)
BELL = (0.3, 0.31, 0.33)
BAND = (0.72, 0.4, 0.1)
ORANGE = (0.95, 0.42, 0.1)
COOL = (0.5, 0.9, 1.0)
UP, DOWN = (0, 1, 0), (0, -1, 0)
parts = []

def v(x): return ("Vector2(%g, %g)" if len(x) == 2 else "Vector3(%g, %g, %g)") % tuple(x)
def c(x): return "Color(%g, %g, %g, 1)" % tuple(x)

def add(shape, color, **kw): parts.append(dict(shape=shape, color=color, **kw))
def box(size, pos, color, **kw): add("box", color, size=size, pos=pos, **kw)
def tube(front, back, length, pos, color, **kw): add("cylinder", color, size=(front, back, length), pos=pos, **kw)
def block(rings, color, **kw): add("block", color, rings=rings, **kw)
def slab(outline, thick, cut, pos, out, color, **kw): add("slab", color, outline=outline, thick=thick, cut=cut, pos=pos, out=out, **kw)
def grid(size, count, pitch, pos, out, color, **kw): add("grid", color, size=size, count=count, pitch=pitch, pos=pos, out=out, **kw)
def clutter(area, count, grain, seed, pos, out, color=MID, **kw): add("clutter", color, area=area, count=count, grain=grain, seed=seed, pos=pos, out=out, **kw)
def hoop(z, wide, w, h, cut, y, color, **kw): block([[z - wide / 2, w, h, cut, y], [z + wide / 2, w, h, cut, y]], color, **kw)

# --- the core, seen in the gaps between the sections
block([[-24, 2.7, 2.4, 0.8], [21, 2.7, 2.4, 0.8]], PIT)

# --- prow: two armoured jaws and side plates round the railgun
block([[-31.4, 0.85, 0.7, 0.3, -0.8], [-23, 1.1, 0.9, 0.3, -0.8]], DARK, cell=1.0)
tube(0.42, 0.42, 2.6, (0, -0.8, -32.2), BELL, metal=True, segments=12)
tube(0.62, 0.62, 0.5, (0, -0.8, -31.7), DARK, segments=8)
block([[-32.8, 1.1, 0.35, 0.2, 0.75], [-29.6, 2.2, 0.85, 0.45, 1.25], [-24.4, 3.3, 1.35, 0.7, 1.7]], HULL)
block([[-29.2, 1.3, 0.2, 0.12, 2.25], [-27.8, 1.7, 0.35, 0.2, 2.6], [-24.6, 1.9, 0.4, 0.2, 3.1]], MID, cell=1.2)
block([[-31.6, 1.0, 0.3, 0.2, -2.1], [-28.8, 2.0, 0.65, 0.4, -2.35], [-24.4, 3.1, 0.95, 0.5, -2.55]], HULL)
for s in (1, -1):
    block([[-30.2, 0.2, 0.5, 0.12, -0.45, 1.75 * s], [-27.6, 0.4, 0.95, 0.25, -0.5, 2.5 * s], [-24.4, 0.45, 1.15, 0.25, -0.5, 3.2 * s]], MID, cell=1.2)
hoop(-23.8, 1.4, 3.2, 2.9, 1.1, 0, DARK, cell=1.2)
tube(0.07, 0.07, 6.0, (1.3, 2.6, -31.0), MID, metal=True, segments=6)
tube(0.05, 0.05, 4.2, (-1.2, 2.5, -30.4), MID, metal=True, segments=6)
tube(0.05, 0.05, 3.2, (1.5, -2.9, -31.0), MID, metal=True, segments=6)

# --- forward section, the bridge stepped up on it
block([[-23.4, 3.4, 2.9, 1.2, 0.1], [-21.8, 4.0, 3.3, 1.3, 0.1], [-13.6, 4.2, 3.4, 1.3, 0.1], [-12.5, 3.7, 3.0, 1.2, 0.1]], HULL, cell=2.2)
hoop(-14.3, 0.26, 4.25, 3.45, 1.33, 0.1, BAND)
block([[-22.6, 1.4, 0.25, 0.2, 3.4], [-21.0, 2.2, 0.6, 0.35, 3.65], [-15.0, 2.3, 0.65, 0.35, 3.7], [-14.0, 1.7, 0.3, 0.2, 3.5]], MID)
block([[-20.6, 0.9, 0.2, 0.15, 4.25], [-19.6, 1.35, 0.4, 0.25, 4.45], [-16.0, 1.4, 0.4, 0.25, 4.45], [-15.2, 1.0, 0.2, 0.15, 4.3]], HULL, cell=1.2)
block([[-18.9, 0.8, 0.28, 0.14, 5.05], [-16.7, 0.9, 0.28, 0.14, 5.05]], DARK, cell=0.8)
grid((0.06, 0.24, 0.18), (1, 5), (1, 0.29), (0, 5.08, -18.92), UP, COOL, emit=2.0)
for s in (1, -1):
    grid((0.22, 0.16, 0.05), (6, 1), (0.32, 1), (0.87 * s, 5.08, -17.8), (s, 0, 0), COOL, emit=1.4)
    grid((0.18, 0.1, 0.05), (9, 2), (0.36, 0.26), (2.27 * s, 3.72, -18.4), (s, 0, 0), COOL, emit=1.0)
    slab([(-4.4, -0.8), (-3.2, -2.1), (3.2, -2.1), (4.0, -1.1), (4.0, 1.2), (3.0, 2.0), (-3.4, 2.0), (-4.4, 0.9)], 0.7, 0.3, (4.0 * s, 0.05, -18.2), (s, 0, 0), MID)
    slab([(-2.8, -0.5), (-2.0, -1.4), (2.2, -1.4), (2.2, 0.5), (1.4, 1.2), (-2.8, 1.2)], 0.4, 0.18, (4.65 * s, -0.1, -18.4), (s, 0, 0), HULL, cell=1.2)
    box((0.08, 0.2, 2.8), (5.05 * s, 0.55, -18.6), BAND)
    clutter((1.5, 3.0), 10, 0.45, 11 + s, (4.68 * s, 0.0, -15.3), (s, 0, 0), DARK)
    for (z, k) in [(-20.0, HULL), (-16.4, MID)]:  # plates on the cut edges
        slab([(-1.5, -0.6), (-1.1, -0.85), (1.5, -0.85), (1.5, 0.5), (1.1, 0.85), (-1.5, 0.85)], 0.35, 0.15, (3.5 * s, 2.82, z), (s, 1, 0), k, cell=1.2)
    slab([(-3.2, -0.6), (-2.8, -0.85), (3.2, -0.85), (3.2, 0.5), (2.8, 0.85), (-3.2, 0.85)], 0.35, 0.15, (3.5 * s, -2.62, -18.0), (s, -1, 0), MID, cell=1.2)
tube(0.05, 0.05, 3.4, (0.5, 6.6, -15.8), MID, metal=True, segments=5, rot=(86, 0, 0))
tube(0.04, 0.04, 2.4, (-0.4, 6.1, -15.5), MID, metal=True, segments=5, rot=(94, 0, 0))
hoop(-12.0, 1.6, 3.5, 3.0, 1.1, 0.1, DARK, cell=1.2)

# --- main section, the broadest
block([[-11.4, 3.9, 3.1, 1.4, 0.3], [-10.2, 4.5, 3.6, 1.6, 0.35], [2.6, 4.6, 3.7, 1.6, 0.35], [3.8, 4.0, 3.2, 1.4, 0.3]], HULL, cell=2.4)
for z in (-6.3, -1.3):
    hoop(z, 0.4, 4.68, 3.78, 1.64, 0.35, DARK, cell=1.0)
for s in (1, -1):
    slab([(-6.2, -1.2), (-4.8, -2.5), (5.0, -2.5), (6.0, -1.4), (6.0, 1.5), (4.8, 2.4), (-5.0, 2.4), (-6.2, 1.5)], 0.85, 0.35, (4.45 * s, 0.1, -3.9), (s, 0, 0), MID, cell=2.0)
    box((0.08, 0.2, 8.4), (5.3 * s, 1.55, -3.6), BAND)
    box((0.08, 0.7, 1.5), (5.3 * s, -1.05, 0.3), ORANGE, hazard=True)
    grid((0.16, 0.9, 0.12), (6, 1), (0.34, 1), (5.3 * s, -1.05, -8.0), (s, 0, 0), PIT)
    for (z, h, k) in [(-8.4, 1.7, MID), (-3.8, 2.1, HULL), (1.0, 1.9, MID)]:
        slab([(-h, -0.75), (-h + 0.5, -1.05), (h, -1.05), (h, 0.6), (h - 0.5, 1.05), (-h, 1.05)], 0.45, 0.18, (3.8 * s, 3.2, z), (s, 1, 0), k, cell=1.4)
        slab([(-h, -0.75), (-h + 0.5, -1.05), (h, -1.05), (h, 0.6), (h - 0.5, 1.05), (-h, 1.05)], 0.4, 0.18, (3.8 * s, -2.5, z), (s, -1, 0), DARK if k == MID else MID, cell=1.4)
    # Rails over the deck, the machinery between them; the dorsal turret sits in the gap.
    block([[-10.4, 0.5, 0.2, 0.12, 3.95, 2.1 * s], [-9.2, 0.7, 0.45, 0.25, 4.15, 2.1 * s], [1.4, 0.7, 0.45, 0.25, 4.2, 2.1 * s], [2.6, 0.5, 0.2, 0.12, 4.0, 2.1 * s]], HULL)
    grid((2.0, 0.8, 0.16), (3, 1), (3.3, 1), (2.1 * s, 4.68, -3.6), UP, MID)
box((2.4, 0.35, 3.0), (0, 4.1, -7.0), DARK)
clutter((6.6, 2.4), 26, 0.5, 5, (0, 4.05, -1.6), UP)
block([[-11.0, 1.5, 0.4, 0.25, -3.2], [-9.4, 2.2, 0.8, 0.4, -3.6], [-1.8, 2.2, 0.8, 0.4, -3.6], [-0.4, 1.5, 0.4, 0.25, -3.3]], MID)
slab([(-3.0, -0.9), (-2.4, -1.3), (3.0, -1.3), (3.0, 0.9), (2.4, 1.3), (-3.0, 1.3)], 0.35, 0.15, (0, -4.35, -5.8), DOWN, HULL)
box((2.6, 0.4, 3.0), (0, -3.5, 2.4), DARK)
hoop(4.2, 1.8, 3.4, 2.9, 1.1, 0.1, DARK, cell=1.2)

# --- aft section with the missile cells
block([[4.8, 3.6, 2.9, 1.2, 0.1], [5.8, 4.1, 3.3, 1.3, 0.1], [12.6, 4.1, 3.3, 1.3, 0.1], [13.6, 3.5, 2.8, 1.1, 0.1]], HULL, cell=2.2)
block([[4.9, 2.6, 0.25, 0.15, 3.45], [5.7, 3.0, 0.5, 0.25, 3.6], [11.4, 3.0, 0.5, 0.25, 3.6], [12.2, 2.6, 0.25, 0.15, 3.45]], MID)
grid((1.05, 1.1, 0.14), (4, 4), (1.35, 1.38), (0, 4.13, 8.5), UP, DARK)
grid((0.1, 0.5, 0.06), (4, 4), (1.35, 1.38), (0, 4.21, 8.95), UP, BAND)
for s in (1, -1):
    slab([(-3.4, -1.0), (-2.6, -1.9), (2.6, -1.9), (3.4, -1.0), (3.4, 1.0), (2.6, 1.9), (-2.6, 1.9), (-3.4, 1.0)], 0.6, 0.25, (4.0 * s, 0.1, 9.2), (s, 0, 0), MID)
    slab([(-2.8, -0.6), (-2.4, -0.85), (2.8, -0.85), (2.8, 0.5), (2.4, 0.85), (-2.8, 0.85)], 0.35, 0.15, (3.45 * s, -2.55, 9.0), (s, -1, 0), DARK, cell=1.2)
    box((0.08, 0.18, 4.4), (4.62 * s, 1.35, 9.2), BAND)
clutter((6.0, 3.6), 20, 0.55, 9, (0, -3.2, 9.4), DOWN)

# --- drive: a block of its own, the shroud's plates reaching over the bell
hoop(14.4, 2.2, 3.2, 2.8, 1.1, 0, DARK, cell=1.2)
for s in (1, -1):
    box((0.5, 0.5, 2.6), (3.3 * s, 0.9, 14.4), MID)
    box((0.5, 0.5, 2.6), (3.3 * s, -0.9, 14.4), MID)
block([[15.2, 3.4, 3.0, 1.2], [16.4, 4.2, 3.6, 1.5], [20.6, 4.2, 3.6, 1.5], [22.0, 3.6, 3.2, 1.3]], HULL, cell=2.0)
hoop(17.0, 0.24, 4.25, 3.65, 1.52, 0, BAND)
hoop(19.0, 0.5, 4.28, 3.68, 1.53, 0, DARK, cell=1.0)
for s in (1, -1):
    slab([(-2.6, -1.0), (-1.8, -1.7), (2.8, -1.7), (3.9, -0.8), (3.9, 0.8), (2.8, 1.7), (-1.8, 1.7), (-2.6, 1.0)], 0.6, 0.25, (4.1 * s, 0, 20.4), (s, 0, 0), MID)
    grid((0.16, 1.6, 0.1), (7, 1), (0.34, 1), (4.72 * s, 0, 20.0), (s, 0, 0), PIT)
    slab([(-2.6, -1.3), (-1.8, -2.0), (2.8, -2.0), (3.9, -1.0), (3.9, 1.0), (2.8, 2.0), (-1.8, 2.0), (-2.6, 1.3)], 0.55, 0.25, (0, 3.5 * s, 20.4), (0, s, 0), MID)
    grid((0.16, 2.0, 0.1), (7, 1), (0.34, 1), (0, 4.07 * s, 20.0), (0, s, 0), PIT)
tube(3.0, 3.0, 0.5, (0, 0, 22.1), DARK, segments=24)
tube(1.9, 3.35, 3.7, (0, 0, 24.1), BELL, metal=True, open=True, segments=32)
tube(3.4, 3.45, 0.3, (0, 0, 25.85), DARK, metal=True, open=True, segments=32)
tube(2.55, 2.65, 0.25, (0, 0, 23.6), DARK, metal=True, open=True, segments=32)
tube(1.4, 1.4, 0.1, (0, 0, 22.4), (0.45, 0.75, 1.0), segments=32, emit=0.9)
tube(0.6, 0.6, 0.12, (0, 0, 22.44), (0.85, 0.95, 1.0), segments=24, emit=1.6)

# --- radiators: heavy frames round the glowing panels, swept back
for s in (1, -1):
    m = lambda pts: [(z, x * s) for z, x in pts]
    out = (-0.09 * s, 1, 0)
    y = lambda x: 0.09 * (x - 5.0)
    box((2.2, 0.7, 5.4), (4.9 * s, 0, 9.0), DARK, cell=1.0)
    slab(m([(5.8, 0), (12.2, 0), (13.4, 8.4), (8.6, 8.4)]), 0.22, 0, (5.0 * s, -0.11, 0), out, DARK, cell=1.4)
    for k in range(4):
        a, b = 0.7 + k * 1.95, 2.35 + k * 1.95
        f = lambda r: 6.5 + r * 0.333
        g = lambda r: 11.8 + r * 0.143
        slab(m([(f(a), a), (g(a), a), (g(b), b), (f(b), b)]), 0.34, 0, (5.0 * s, -0.17, 0), out, (0.32, 0.32, 0.35), tag="radiator")
    slab(m([(5.2, -0.2), (6.3, -0.2), (9.1, 8.6), (8.2, 8.6)]), 0.6, 0.15, (5.0 * s, -0.3, 0), out, HULL, cell=1.4)
    slab(m([(11.9, -0.2), (12.6, -0.2), (13.9, 8.6), (13.2, 8.6)]), 0.45, 0.1, (5.0 * s, -0.22, 0), out, MID, cell=1.4)
    slab(m([(8.0, 8.3), (14.0, 8.3), (14.0, 9.1), (8.5, 9.1)]), 0.6, 0.15, (5.0 * s, -0.3, 0), out, HULL, cell=1.4)

# --- RCS thruster quads at the four corners, fore and aft (keep in sync with rcs_ports in harrow.tres)
for (x, y, z) in [(3.6, 2.7, -24.5), (3.6, -2.4, -24.5), (3.9, 2.7, 12.0), (3.9, -2.6, 12.0)]:
    for s in (1, -1):
        block([[z - 0.6, 0.4, 0.4, 0.15, y, x * s], [z - 0.3, 0.5, 0.5, 0.18, y, x * s], [z + 0.6, 0.5, 0.5, 0.18, y, x * s]], DARK, cell=0.8)
        box((0.35, 0.4, 0.4), ((x + 0.45) * s, y, z), MID)

# --- markings
for s in (1, -1):
    for (text, h, y, col) in [("HR-51", 1.5, 0.45, ORANGE), ("HARROW", 0.55, -0.85, (0.85, 0.85, 0.82))]:
        add("text", col, size=(h, 0, 0), pos=(5.34 * s, y, -3.9), text=text, rot=(0, 90 * s, 0))

def val(k, x):
    if k == "color": return c(x)
    if k == "rings": return "[" + ", ".join("[" + ", ".join("%g" % n for n in r) + "]" for r in x) + "]"
    if k == "outline": return "[" + ", ".join(v(p) for p in x) + "]"
    if isinstance(x, tuple): return v(x)
    if isinstance(x, bool): return "true" if x else "false"
    if isinstance(x, str): return '"%s"' % x
    return repr(x)

def fmt(d): return "{" + ", ".join('"%s": %s' % (k, val(k, x)) for k, x in d.items()) + "}"

p = "data/hulls/harrow.tres"
src = open(p).read()
line = "model_parts = [" + ", ".join(fmt(d) for d in parts) + "]"
src = re.sub(r"^model_parts = \[.*\]$", lambda _: line, src, flags=re.M)
open(p, "w").write(src)
print(len(parts), "parts")

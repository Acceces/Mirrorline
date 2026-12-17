#!/usr/bin/env python3
"""Fight log report (docs/fight_log.md): reads the logs the game writes to
~/.local/share/godot/app_userdata/TestHardScifi/fight_logs/ and prints, per fight and over all of
them, what decided it (ranges, intents, damage by weapon, railgun shots and dodges, gear), and
draws a picture of each fight: both ships' paths in the plane of the fight, range, Integrity and
events over time.

Run:  python3 tools/fight_report.py                 every log, pictures next to them
      python3 tools/fight_report.py LOG.json ...    those logs
      python3 tools/fight_report.py --last 5        the five newest
      --no-png                                      text only
Needs Pillow (PIL); no other packages.
"""
import glob
import json
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFont

LOG_DIR = os.path.expanduser("~/.local/share/godot/app_userdata/TestHardScifi/fight_logs")
FONT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "fonts", "Quantico-Regular.ttf")
RANGE_BINS = [(0, 5), (5, 10), (10, 20), (20, 30), (30, 1e9)]
INTENT_COL = {"HOLD": (120, 120, 120), "PRESS": (230, 120, 40), "BREAK": (90, 160, 230),
	"CLOSE": (230, 70, 70), "OPEN": (80, 200, 120)}
PLAYER_COL = (90, 170, 255)
ENEMY_COL = (255, 95, 80)

# Sample row per ship: [x, y, z, vx, vy, vz, fx, fy, fz, integrity, alive, main_drive, rail_charge, extra]


def load(path):
	with open(path) as f:
		return json.load(f)


def dist(a, b):
	return math.sqrt(sum((a[i] - b[i]) ** 2 for i in range(3)))


def sub(a, b):
	return [a[i] - b[i] for i in range(3)]


def dot(a, b):
	return sum(a[i] * b[i] for i in range(3))


def norm(a):
	n = math.sqrt(dot(a, a)) or 1.0
	return [x / n for x in a]


def fight_plane(points):
	"""Two orthonormal axes spanning the plane the positions spread over most (PCA by power
	iteration on the 3x3 covariance)."""
	n = len(points)
	c = [sum(p[i] for p in points) / n for i in range(3)]
	cov = [[sum((p[i] - c[i]) * (p[j] - c[j]) for p in points) / n for j in range(3)] for i in range(3)]

	def power(m, v):
		for _ in range(60):
			w = [sum(m[i][j] * v[j] for j in range(3)) for i in range(3)]
			v = norm(w)
		return v
	a = power(cov, [1.0, 0.3, 0.1])
	lam = dot(a, [sum(cov[i][j] * a[j] for j in range(3)) for i in range(3)])
	cov2 = [[cov[i][j] - lam * a[i] * a[j] for j in range(3)] for i in range(3)]
	b = power(cov2, [0.1, 1.0, 0.3])
	b = norm(sub(b, [a[i] * dot(a, b) for i in range(3)]))
	return c, a, b


def analyse(d):
	h = d["header"]
	pi = h["player_ship"]
	opp = h["opponents"][0] if h["opponents"] else {}
	ei = opp.get("ship", 1 - pi)
	S = d["samples"]
	dt = h.get("sample_dt", 0.1)
	out = {"opp": opp, "pi": pi, "ei": ei}
	# Time in range bins and per AI intent.
	bins = [0.0] * len(RANGE_BINS)
	intents = {}
	ranges = []
	closing = []
	for row in S:
		p, e = row[1 + pi], row[1 + ei]
		if not (p[10] and e[10]):
			continue
		r = dist(p, e) / 1000.0
		ranges.append(r)
		for k, (lo, hi) in enumerate(RANGE_BINS):
			if lo <= r < hi:
				bins[k] += dt
		it = e[13][0] if e[13] else "?"
		intents[it] = intents.get(it, 0.0) + dt
		los = norm(sub(e, p))
		closing.append(-dot(sub(e[3:6], p[3:6]), los))
	out["bins"] = bins
	out["intents"] = intents
	out["median_range"] = sorted(ranges)[len(ranges) // 2] if ranges else 0
	out["mean_closing"] = sum(closing) / len(closing) if closing else 0
	# Damage by weapon per side.
	dmg = {pi: {}, ei: {}}
	for ev in d["events"]:
		if ev["e"] == "hit" and ev["by"] in dmg:
			dmg[ev["by"]][ev["w"]] = dmg[ev["by"]].get(ev["w"], 0.0) + ev["dmg"]
	out["dmg"] = dmg
	# Railgun shots: hit rate and the target's state at the shot.
	hits_uid = {ev["uid"] for ev in d["events"] if ev["e"] == "hit"}
	rail = {pi: [], ei: []}
	times = [row[0] for row in S]
	for ev in d["events"]:
		if ev["e"] == "fire" and ev["w"] == "railgun" and ev["by"] in rail:
			k = min(range(len(times)), key=lambda i: abs(times[i] - ev["t"])) if times else 0
			tgt = ei if ev["by"] == pi else pi
			tr = S[k][1 + tgt] if times else None
			dodging = bool(tr and tr[13] and len(tr[13]) > 2 and tr[13][2]) if tgt == ei else None
			rail[ev["by"]].append({"t": ev["t"], "range": ev["range"], "odds": ev["odds"],
				"hit": ev["uid"] in hits_uid, "target_dodging": dodging})
	out["rail"] = rail
	gear = {pi: {}, ei: {}}
	for ev in d["events"]:
		if ev["e"] == "gear" and ev["by"] in gear:
			gear[ev["by"]][ev["id"]] = gear[ev["by"]].get(ev["id"], 0) + 1
	out["gear"] = gear
	last = S[-1] if S else None
	out["end_int"] = (last[1 + pi][9], last[1 + ei][9]) if last else (0, 0)
	return out


def text_report(path, d, a):
	h = d["header"]
	opp = a["opp"]
	pi, ei = a["pi"], a["ei"]
	lines = []
	lines.append("=" * 78)
	lines.append("%s  %s  (%s %s)  result %s after %.0f s" % (os.path.basename(path), h.get("date", ""),
		opp.get("skill", "?"), opp.get("personality", "?"), d["result"], d["duration"]))
	kit = opp.get("kit", {})
	lines.append("  AI kit: gear %s | modules %s | PD %s" % (kit.get("abilities"), kit.get("modules"), kit.get("pd_modes")))
	lines.append("  AI style: %s" % opp.get("style", ""))
	lines.append("  Player: modules %s | gear %s" % (h["player"].get("modules"), h["player"].get("gear")))
	lines.append("  End Integrity: player %.0f, AI %.0f" % a["end_int"])
	lines.append("  Range: median %.1f km, mean closing %+.0f m/s; time %s" % (a["median_range"], a["mean_closing"],
		", ".join("%s km %.0fs" % ("%g-%g" % (lo, hi) if hi < 1e8 else ">%g" % lo, t) for (lo, hi), t in zip(RANGE_BINS, a["bins"]) if t > 0)))
	lines.append("  AI intents: %s" % ", ".join("%s %.0fs" % (k, v) for k, v in sorted(a["intents"].items(), key=lambda kv: -kv[1])))
	for who, idx in (("Player", pi), ("AI", ei)):
		dm = a["dmg"][idx]
		rs = a["rail"][idx]
		hit = sum(1 for r in rs if r["hit"])
		lines.append("  %s damage: %s | railgun %d/%d hit%s | gear %s" % (who,
			", ".join("%s %.0f" % kv for kv in sorted(dm.items(), key=lambda kv: -kv[1])) or "none",
			hit, len(rs), (" (mean range %.1f km)" % (sum(r["range"] for r in rs) / len(rs) / 1000.0)) if rs else "",
			a["gear"][idx] or "none"))
	pr = a["rail"][pi]
	if pr:
		dod = [r for r in pr if r["target_dodging"]]
		lines.append("  Your railgun shots while the AI was dodging: %d (%d hit); not dodging: %d (%d hit)" % (
			len(dod), sum(1 for r in dod if r["hit"]), len(pr) - len(dod), sum(1 for r in pr if r["hit"] and not r["target_dodging"])))
	return "\n".join(lines)


def picture(path, d, a, out_png):
	h = d["header"]
	pi, ei = a["pi"], a["ei"]
	S = [row for row in d["samples"]]
	if len(S) < 2:
		return
	W, H = 1800, 1000
	img = Image.new("RGB", (W, H), (14, 15, 17))
	g = ImageDraw.Draw(img)
	try:
		f = ImageFont.truetype(FONT, 16)
		fs = ImageFont.truetype(FONT, 13)
	except OSError:
		f = fs = ImageFont.load_default()
	opp = a["opp"]
	g.text((20, 12), "%s   %s %s   %s after %.0f s   (blue = you, red = AI)" % (os.path.basename(path),
		opp.get("skill", "?").upper(), opp.get("personality", "?").upper(), d["result"].upper(), d["duration"]), fill=(220, 220, 220), font=f)
	# --- paths in the plane of the fight (left, square)
	pts = [row[1 + i][:3] for row in S for i in (pi, ei)]
	c, ax, bx = fight_plane(pts)
	proj = lambda p: (dot(sub(p, c), ax), dot(sub(p, c), bx))
	xy = [proj(p) for p in pts]
	span = max(max(abs(x) for x, _ in xy), max(abs(y) for _, y in xy), 1.0) * 1.08
	L, T, SZ = 30, 50, 920
	g.rectangle([L, T, L + SZ, T + SZ], outline=(50, 52, 56))
	to_px = lambda q: (L + SZ / 2 + q[0] / span * SZ / 2, T + SZ / 2 - q[1] / span * SZ / 2)
	# scale bar
	# A round length near a third of the half-width (1, 2 or 5 x 10^n metres).
	want = span / 3.0
	e10 = 10 ** math.floor(math.log10(max(want, 1)))
	km = max((m * e10 for m in (1, 2, 5) if m * e10 <= want), default=e10)
	bar = km / span * SZ / 2
	g.line([L + 20, T + SZ - 20, L + 20 + bar, T + SZ - 20], fill=(160, 160, 160), width=2)
	g.text((L + 20, T + SZ - 40), "%g km" % (km / 1000.0), fill=(160, 160, 160), font=fs)
	for idx, col in ((pi, PLAYER_COL), (ei, ENEMY_COL)):
		line = [to_px(proj(row[1 + idx][:3])) for row in S if row[1 + idx][10]]
		if len(line) > 1:
			g.line(line, fill=col, width=2)
		for k, row in enumerate(S):
			if k % 50 == 0 and row[1 + idx][10]:
				x, y = to_px(proj(row[1 + idx][:3]))
				g.ellipse([x - 3, y - 3, x + 3, y + 3], fill=col)
				g.text((x + 5, y - 7), "%ds" % row[0], fill=col, font=fs)
		x, y = to_px(proj(S[0][1 + idx][:3]))
		g.rectangle([x - 5, y - 5, x + 5, y + 5], outline=col, width=2)
	# hits on each ship (cross at the hit ship), railgun shots (ring at the shooter)
	times = [row[0] for row in S]
	def at(t):
		return min(range(len(times)), key=lambda i: abs(times[i] - t))
	hits_uid = {ev["uid"] for ev in d["events"] if ev["e"] == "hit"}
	for ev in d["events"]:
		if ev["e"] == "hit" and ev["w"] != "autocannon":
			row = S[at(ev["t"])]
			x, y = to_px(proj(row[1 + ev["on"]][:3]))
			col = ENEMY_COL if ev["on"] == pi else PLAYER_COL
			g.line([x - 6, y - 6, x + 6, y + 6], fill=col, width=2)
			g.line([x - 6, y + 6, x + 6, y - 6], fill=col, width=2)
		if ev["e"] == "fire" and ev["w"] == "railgun":
			row = S[at(ev["t"])]
			x, y = to_px(proj(row[1 + ev["by"]][:3]))
			col = PLAYER_COL if ev["by"] == pi else ENEMY_COL
			g.ellipse([x - 7, y - 7, x + 7, y + 7], outline=col, width=2 if ev["uid"] in hits_uid else 1)
	g.text((L + 10, T + 8), "PATHS (plane of the fight)  dot = 5 s, square = start, ring = railgun shot (thick: hit), x = hit (in the shooter's colour)",
		fill=(150, 150, 150), font=fs)
	# --- time charts (right)
	R0, RW = 990, W - 990 - 30
	T0 = S[0][0]
	T1 = S[-1][0]
	tx = lambda t: R0 + (t - T0) / max(T1 - T0, 0.1) * RW

	def chart(top, hgt, title, series, ymax, unit):
		g.rectangle([R0, top, R0 + RW, top + hgt], outline=(50, 52, 56))
		g.text((R0 + 6, top + 4), title, fill=(150, 150, 150), font=fs)
		for frac in (0.25, 0.5, 0.75, 1.0):
			yy = top + hgt - frac * hgt
			g.line([R0, yy, R0 + RW, yy], fill=(30, 32, 35))
			g.text((R0 + RW - 60, yy + 2), "%g%s" % (round(ymax * frac, 1), unit), fill=(90, 90, 90), font=fs)
		for pts_, col in series:
			pl = [(tx(t), top + hgt - min(v / ymax, 1.0) * hgt) for t, v in pts_]
			if len(pl) > 1:
				g.line(pl, fill=col, width=2)
	rng = [(row[0], dist(row[1 + pi], row[1 + ei]) / 1000.0) for row in S]
	chart(50, 300, "RANGE (km); band below: AI intent", [(rng, (220, 220, 220))], max(v for _, v in rng) * 1.1, "")
	for row in S:
		e = row[1 + ei]
		it = e[13][0] if e[13] else "?"
		x = tx(row[0])
		g.line([x, 352, x, 362], fill=INTENT_COL.get(it, (60, 60, 60)), width=3)
	lx = R0
	for k, col in INTENT_COL.items():
		g.rectangle([lx, 368, lx + 10, 378], fill=col)
		g.text((lx + 14, 365), k, fill=(150, 150, 150), font=fs)
		lx += 80
	mi = max(h["ships"][pi]["max_integrity"], h["ships"][ei]["max_integrity"])
	chart(400, 260, "INTEGRITY", [([(row[0], row[1 + pi][9]) for row in S], PLAYER_COL),
		([(row[0], row[1 + ei][9]) for row in S], ENEMY_COL)], mi, "")
	# closing speed (positive = closing)
	cl = []
	for row in S:
		p, e = row[1 + pi], row[1 + ei]
		los = norm(sub(e, p))
		cl.append((row[0], -dot(sub(e[3:6], p[3:6]), los)))
	cmax = max(max(abs(v) for _, v in cl), 50.0) * 1.1
	g.rectangle([R0, 690, R0 + RW, 850], outline=(50, 52, 56))
	g.text((R0 + 6, 694), "CLOSING SPEED (m/s, up = closing)", fill=(150, 150, 150), font=fs)
	mid = 770
	g.line([R0, mid, R0 + RW, mid], fill=(45, 47, 50))
	g.line([(tx(t), mid - v / cmax * 78) for t, v in cl], fill=(200, 200, 120), width=2)
	g.text((R0 + RW - 70, 694), "%+.0f" % cmax, fill=(90, 90, 90), font=fs)
	# event rows
	g.text((R0 + 6, 862), "EVENTS  top: you  bottom: AI   | railgun shot (tall = hit)   o missile   G gear", fill=(150, 150, 150), font=fs)
	for ev in d["events"]:
		if ev.get("by") not in (pi, ei):
			continue
		y0 = 885 if ev["by"] == pi else 935
		col = PLAYER_COL if ev["by"] == pi else ENEMY_COL
		x = tx(ev["t"])
		if ev["e"] == "fire" and ev["w"] == "railgun":
			hgt = 30 if ev["uid"] in hits_uid else 12
			g.line([x, y0 + 30 - hgt, x, y0 + 30], fill=col, width=2)
		elif ev["e"] == "fire":
			g.ellipse([x - 2, y0 + 24, x + 2, y0 + 28], outline=col)
		elif ev["e"] == "gear":
			g.text((x - 3, y0 + 2), "G", fill=col, font=fs)
	for t in range(int(T0), int(T1) + 1, 10):
		g.text((tx(t) - 6, 972), "%ds" % t, fill=(110, 110, 110), font=fs)
	img.save(out_png)


def main():
	args = sys.argv[1:]
	png = "--no-png" not in args
	args = [x for x in args if x != "--no-png"]
	if args and args[0] == "--last":
		n = int(args[1]) if len(args) > 1 else 5
		paths = sorted(glob.glob(os.path.join(LOG_DIR, "*.json")))[-n:]
	elif args:
		paths = args
	else:
		paths = sorted(glob.glob(os.path.join(LOG_DIR, "*.json")))
	if not paths:
		print("No fight logs in %s" % LOG_DIR)
		return
	totals = {"fights": 0, "wins": 0, "losses": 0, "p_rail": [0, 0], "a_rail": [0, 0], "bins": [0.0] * len(RANGE_BINS),
		"by_pers": {}}
	for path in paths:
		d = load(path)
		a = analyse(d)
		print(text_report(path, d, a))
		if png:
			out = path[:-5] + ".png"
			picture(path, d, a, out)
			print("  picture: %s" % out)
		totals["fights"] += 1
		totals["wins"] += d["result"] == "victory"
		totals["losses"] += d["result"] == "defeat"
		for k in range(len(RANGE_BINS)):
			totals["bins"][k] += a["bins"][k]
		for key, idx in (("p_rail", a["pi"]), ("a_rail", a["ei"])):
			totals[key][0] += sum(1 for r in a["rail"][idx] if r["hit"])
			totals[key][1] += len(a["rail"][idx])
		pk = "%s %s" % (a["opp"].get("skill", "?"), a["opp"].get("personality", "?"))
		bp = totals["by_pers"].setdefault(pk, [0, 0])
		bp[0] += 1
		bp[1] += d["result"] == "victory"
	if totals["fights"] > 1:
		print("=" * 78)
		print("ALL %d fights: you won %d, lost %d" % (totals["fights"], totals["wins"], totals["losses"]))
		print("  Your railgun %d/%d hit, the AI's %d/%d" % (*totals["p_rail"], *totals["a_rail"]))
		print("  Time by range: %s" % ", ".join("%s km %.0fs" % ("%g-%g" % (lo, hi) if hi < 1e8 else ">%g" % lo, t) for (lo, hi), t in zip(RANGE_BINS, totals["bins"])))
		print("  By opponent (fights, your wins): %s" % ", ".join("%s %d/%d" % (k, v[0], v[1]) for k, v in sorted(totals["by_pers"].items())))


if __name__ == "__main__":
	main()

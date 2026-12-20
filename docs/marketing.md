# Marketing and content

Promotion started 2026-12-19 (user). Tone: action-packed, Armored Core pace; never calm or
tactical. No music or key art yet: clips use the game's own sound; music only if licensed or CC0.

## Recording and editing
- OBS at 2560×1440, 60 fps. Edit in Kdenlive; render a project with Kdenlive's engine:
  `melt "Project.kdenlive" -consumer "avformat:out.mp4" vcodec=libx264 preset=slow crf=16
  pix_fmt=yuv420p g=30 bf=2 movflags=+faststart acodec=aac ab=384k ar=48000 channels=2 real_time=-4`
  (run from the project's folder: clip paths are relative to it). 1440p60 at ~20 Mb/s suits YouTube.

## Vertical Shorts (`tools/make_short.py`)
```bash
python3 tools/make_short.py IN.mp4 OUT.mp4 --keys 0:0,44:0,50:220 [--start S --end E | --segments 12-17,37-55.8]
    [--crop 2048] [--bg blur|black] [--title T --subtitle S --footer F --footer-sub FS]
```
`--segments` cuts and joins source ranges (hard cuts, 30 ms audio fades so they don't click).
`--title` / `--subtitle` sit in the top band (Quantico Bold in TEXT_STRONG, subtitle
letter-spaced in TEXT_MUTED, with `--brackets`, ACCENT "[ ]" brackets around the block like the UI's
cards; a "[" replaced a short rule under the title, was mirrored on the right, then dropped from
the default, 2026-12-20, user), `--footer` / `--footer-sub` in the bottom band.

Example (2026-12-19, "how you would make it"): `duel short v3.mp4`, 23.8 s from the 58 s duel cut:
`--segments 12-17,37-55.8 --crop 1760 --keys 0:200 --title "Railgun duel" --footer "Mirrorline"`
(the subtitle "vs Ace AI", the footer line "In development" and the title brackets were removed
2026-12-20, user: title and game name only). Choices: open on the biggest frame (a full burn
close to the camera), keep only the close-range exchange and the final run to the kill, end on the
result panel so the loop restarts on action; a 1760 window at x 200 makes the gameplay 45% larger
than uncropped and still holds the HUD (to x 1960) and the end panel; short title, game name at
the bottom.

1080×1920, 60 fps, original audio. The gameplay is cropped to a window `--crop` source pixels
wide (default 2048 of 2560), scaled to the full 1080 width and centred vertically over a dark,
blurred 9:16 slice of the same frame. `--keys` pans the window: `time:x` pairs, x = the window's
left edge in source pixels (0 .. source width − crop = 0..512 at 2048), eased (smoothstep) between
keys and held before the first and after the last. Times are on the output timeline.

Framing in this game's footage (2026-12-19 duel clip): the player's ship sits left of centre and
often reaches the left edge, the target overlay (HUD) spans about x 1020–1960, the end panel about
760–1780. So x = 0 with a 2048 window keeps ship and HUD; pan right only when the action moves
right. Everything needed spans ~2000 px, so a tighter crop (e.g. a 1440 square, gameplay 1.8x
larger) loses the ship or the HUD.

Built from a guide another AI wrote (2026-12-19, user: "be aware that the ai might have
overcomplicated some things or wrote some things down incorrectly"). Corrections:
- **Size:** a 2048 crop makes the gameplay **25%** larger than uncropped (2560/2048), not 33%.
- **Background:** a brightness offset (−0.25) left the drive plume as a bright, hard-edged blob
  above and below the gameplay; the script scales brightness (×0.35) instead. Space footage
  blurs to near black anyway, so `--bg black` is a fine alternative.
- **Blur cost:** `boxblur=18:8` at full size is slow; the script blurs a quarter-size copy
  (`boxblur=6:2`) and scales it up, which looks the same.
- **Pan range:** x is bounded (0..512 at 2048), not "larger values move farther right".
- **Moves:** linear ramps start and stop abruptly; the script eases them.
- **Filter syntax:** line breaks inside a filter's options (`crop=2048:1440:` then `x=` on the
  next line) are fragile in a shell; the script writes the filtergraph to a file
  (`-/filter_complex`).
- **HUD readability:** at 0.53× the HUD's small text is ~5 px on a phone, so the guide's "main
  HUD remains readable" check can't really pass. For Shorts the ship and effects carry the clip;
  put the hook in a caption or title text in the empty space above and below.

### Integrity readout and captions from a fight log (`tools/fightlog_overlay.py`)
Every battle writes a fight log (`docs/fight_log.md`); the one matching a recording (same date and
opponent, start time ≈ the recording's) gives exact hit times and both ships' Integrity every
0.1 s. `fightlog_overlay.py` turns it into an `--overlay` spec for `make_short.py`:
- **Readout** in the top band: both ships' names, Integrity numbers and bars (FRIENDLY / HOSTILE),
  changing exactly when the game's HUD does; a won fight ends at 0.
- **Captions** from a text file (`SOURCE_TIME DURATION TEXT`, source-video seconds, `end` = to the
  end): a dark card with a 2 px ACCENT frame under the gameplay, like the UI's warning cards.
- **Sync:** `--offset` = video time − log time. Find a hit in the log, step through the video at
  10 fps (`fps=10,crop=...,tile`) until the HUD number changes; −0.15 s for the 2026-12-19 duel.
- Write captions only from what the log shows (the 2026-12-19 kill was the player's missile swarm
  at 22 km, not the railgun; "Dodged" only because the enemy slug missed while the player burned
  sideways).

`make_short.py --hold SEC` freezes the last frame (silence under it) so an end caption can sit;
`--title-y` moves the title up to make room for the readout.

Version 4 of the duel Short (2026-12-20, user: "do all these changes": hook title, Integrity
readout, a better ending, timed captions), 22 s:
```bash
python3 tools/fightlog_overlay.py LOG.json "duel short overlay.json" --segments 12-17,37-52.45 \
    --offset -0.15 --hold 1.6 --captions "duel short captions.txt"
python3 tools/make_short.py "Mirrorline duel.mp4" "duel short v4.mp4" --segments 12-17,37-52.45 --hold 1.6 \
    --crop 1760 --keys 0:200 --title "Who breaks first?" --title-y 60 --footer "Mirrorline" \
    --overlay "duel short overlay.json"
```
The ending cuts 0.25 s after the kill (the camera's slow kill zoom-out is gone) and holds that
frame under TARGET DESTROYED for 1.6 s. Still to do: a close-up of a kill from the replay free
camera (needs new footage), which would make a far stronger last shot.

Checklist before posting: 1080×1920, 9:16, 60 fps, audio present and in sync, frames from the
start, middle and end look right, pans don't draw attention, under 3 minutes (the Shorts limit).

Ideas not built: recording natively in a portrait window for Shorts (Godot keeps the vertical field
of view, so the framing would need checking); title text in the top band; a capture mode
(HUD hidden, slow motion, free camera in live battles).

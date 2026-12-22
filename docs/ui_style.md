# UI style — "Field Console"

Adopted 2026-12-05 from the user's other project, **Riven Meridian**, by user request. Every
UI element must follow this. The checklist at the bottom is the quick test for new UI.

## Character
A serious, low-contrast military field console: calm, dense, precise, never playful. Dark,
slightly warm greys; soft off-white text (never pure white). Colour only where things must be
told apart (friend/foe, health), muted even there. **One** bright accent, orange-red, for what
is active, chosen or worth a second look. Square corners, no gradients, glows, shadows or pills.
1 px edges; structure from hairlines and small corner ticks.

## Where it lives in code
| File | Role |
|---|---|
| `scripts/ui/ui_style.gd` (`UiStyle`) | Colour tokens, metrics, motion timings, fonts, draw helpers (`draw_panel`, `draw_frame`, `draw_label`, `draw_title`, `draw_readouts_left/right`, `draw_bar`, `draw_card`, `draw_tag`, `draw_edge_line`), the Theme (`UiStyle.theme()`), `style_dropdown`, `make_red`, `fmt_int`, `fmt_mult`, `health_color` |
| `scripts/ui/tooltips.gd` (`Tooltips`) | Tooltip text format (`compose` with `[+]` / `[~]` / `[x]` lines) and the dotted underline (`attach` for Labels/Buttons, `underline` for drawn text) |
| `scripts/ui/tooltip_view.gd` (`TooltipView`) | Draws all tooltips (Godot's own are disabled with `gui/timers/tooltip_delay_sec=100000`) |
| `scripts/ui/console_panel.gd` | Panel container: body, 30 px header band, title, right tag, corner ticks |
| `scripts/ui/console_card.gd` | List row/card with a coloured "[" bracket on its left edge and hover |
| `scripts/ui/console_section.gd` | Section heading: caps label, caps count, hairline |
| `scripts/ui/hud_panel.gd` | Immediate-mode panel that opens with a sharp wipe and bright moving edge |
| `scripts/ui/screen_transition.gd` | Full-screen "signal acquired" tile reveal for view switches |
| `scripts/ui/info_text.gd` | Tooltip texts for weapons and enemies |

**Tooltip content rule (2026-12-09, user):** the gist that changes a decision, short. No
explanatory tails after a colon ("Can't be shot down", not "...: only dodged"), no numbers the
panel already shows (profile values, range, cooldown), no fitting / arc trivia, no exact
percentages or mechanism internals (motor acceleration, salvo counts).
| `assets/fonts/Quantico-*.ttf` | The font (SIL OFL, licence in `assets/fonts/OFL.txt`). Set as the project font |

**Theme gotcha:** theme inheritance stops at non-Control parents (`Main` is a Node, `Battle`
a Node3D), so each view's root Control sets `theme = UiStyle.theme()` itself (SkirmishMenu,
the HUD root). The tooltip panels get it via `TooltipView.setup`.

## UI scale
`display/window/size/viewport_width/height` (1920×1080) is the **UI design size**, not the
render resolution. The window is fullscreen (`mode=3`) and with `stretch/mode=canvas_items` the
3D view always renders at the screen's native resolution while the UI is scaled by
screen height / 1080 (1.33x on 2560×1440). Setting it to the screen resolution makes the UI
1.0x and far too small. Lower it (e.g. 1600×900) to make the UI bigger; Riven Meridian uses 1440×900.

Staying sharp when scaled:
- The Quantico `.ttf.import` files must keep `multichannel_signed_distance_field=true` (MSDF),
  as in Riven Meridian. Without it text is rasterised at its base size and stretched — blurry.
- Any SubViewport inside the UI (the telescope) must render at native pixels: size it to
  `UI size × get_viewport().get_final_transform().get_scale()` and draw it scaled back down
  (see `TargetingWindow._fit_resolution`), and divide `unproject_position` results by that scale.

## Colour tokens
Surfaces: PANEL, RIBBON, HEADER, CARD, CARD_HOVER, FRAME, TICK, RULE, TRACK, THUMB,
BACKGROUND (opaque full-screen), BAR_TRACK (black 35%).
Text: TEXT_STRONG `#d8d5ca`, TEXT `#b9b7ad`, TEXT_MUTED `#80847d`, TEXT_FAINT `#5a5e58`.
Meaning: ACCENT `#ff4500` / ACCENT_TEXT `#ff6a33` (active/selected only), GOOD `#87a07d`,
WARNING `#b98d55`, HOSTILE `#a8625b`, FRIENDLY `#6d8aa3`, INTERCEPTOR `#c8b35a` (interceptor missile markers), STAT `#d9b971` (changeable values),
COVER `#6aa2ea` (used here for point defense: the PD readout).
Team colours as interface text are blended 40% toward TEXT.

## Typography
Quantico everywhere. Titles: caps, +1 spacing, 13 px, TEXT_STRONG. Labels/captions: caps,
+2 spacing, 10 px, TEXT_MUTED, 1 px shadow at 35% black. Buttons: caps, +1, 12 px. Body and
values: normal case, 11–14 px (values 12). Thousands separators (`4,000`); parts of one line
separated by `  |  `.

## Anatomy
- **Panel:** PANEL fill, 1 px FRAME inside the rect, TICK L-brackets (5 px) at the corners,
  30 px HEADER band with a RULE hairline, caps title left, tag right. Padding 10, rows 26, gaps 4–8.
- **Sections:** caps label left, caps count right, RULE hairline. No boxes.
- **Field grid:** caption above value, three columns.
- **Inline readouts:** `CAPTION value  CAPTION value` (caption 10 px caps muted, value 12 px strong).
- **Cards:** CARD fill, 1 px FRAME, a coloured "[" bracket on the left edge for ownership/type
  (the full left edge plus 8 px arms along the top and bottom, 2 px thick, `UiStyle.CARD_TICK*`;
  corner ticks only for a moment the same day, then the gap filled at the user's request; FRIENDLY = own mounts, HOSTILE =
  enemies, ACCENT = active right now; a 3 px stripe down the left edge until 2026-12-19, user),
  optional 2 px progress bar at the bottom.
- **Buttons:** quiet until touched; pressed/on = accent-tinted fill and accent frame, never a
  solid bright block; disabled = faint, with the reason in the tooltip; no focus ring. Rows of
  buttons are equal size. Destructive buttons use `UiStyle.make_red`.
- **Tags** (`draw_tag`): small framed caps markers for toggles (DRIVE, TRACK, PD) — accent when on.
- **Dropdowns:** flat list, hovered row on CARD_HOVER, chosen item marked by a 3×12 accent bar.

## Tooltips
Panels show only what's needed at a glance; specifics live in tooltips. Never repeat what the
element already shows. Anything with a tooltip has a **dotted underline** (square 1 px dots one
dot apart, 60% of the text colour, 3 px under the baseline, snapped to screen pixels).
Panel: dark fill, 1 px border, square, padding 9/6, max width 340, text 12 px. Shows after 0.5 s,
fades in/out over 0.15 s, offset (14, 18) from the pointer, follows its anchor.
Structure: a ~10-word impersonal description, then `+` pros (green), `–` notes (grey),
`×` cons (red, also where a disabled reason goes). Multipliers are written `2.0x`.
Not ported yet: nested tooltip links (no linkable game terms exist yet).
Tooltips only appear while the mouse is free (menus, pause), not while it steers the ship.

**Writing style (2026-12-15, user; from the user's hand rewrite of every tooltip, commit 318bad9).**
Applies to names, descriptions, pros / notes / cons and any tooltip text:
- **Accelerations in g** (2026-12-20, user: "m/s vs g", chose g): the loadout profile shows main
  drive and RCS as `55 G` / `5.5 G` (capital G on screen, 2026-12-22, user) (`UiStyle.fmt_g`, 9.81 m/s² per g; whole g from 10 up), module
  changes in its tooltips too (`+19 G from Torch`); the Pulse drive as its average, `82 G pulsed`,
  with `800 m/s dash every 1 s` as a tooltip note (2026-12-22, user; it read `800 m/s dash / 1 s`). Speeds and speed changes stay in m/s (Kick 300
  m/s, Pulse dash), turning in degrees; data and docs keep m/s² internally.
- **Literal, not figurative** (2026-12-22, user: "after a quiet spell" was "way too confusing for a
  tooltip"): say exactly what happens, with the number where there is one; no idioms or vague
  phrases ("a quiet spell", "outside intense combat", "ripples out"). The pros and cons carry the
  numbers; the description names the thing plainly.
- **Multipliers, not percentages** (2026-12-20, user: easier to read): a change is `1.3x thrust`,
  `0.7x main drive`, `Up to 2x main drive`, `1.4x recharge time` (`UiStyle.fmt_x` drops trailing
  zeros). Shares of something keep percentages (`Below 50% Integrity`, `up to 70%`).
- **No play advice.** Say what a thing is or does, never how to play it ("Dodges by burning",
  "turn the nose and burn", "for a dodge build" were all cut).
- **Plain, neutral descriptions.** No flavour or real-world tech ("One big fusion torch" ->
  "Standard drive", "Spinal coil accelerator" -> "Magnetic accelerator", "flown by an ace" ->
  "with a premade loadout").
- **Short names without a category word** ("Drive", "Cluster", "Hull" dropped; Orion -> Pulse,
  Thin Hull -> Thin, Plating -> Standard).
- **No padding.** Cut lines that restate the mechanic or the obvious ("Needs a missile inbound",
  "Every hit does normal damage"); empty pros / cons are fine. No tooltips for unbuilt features.
- **Pros / cons as what it works against, without absolutes** ("Effective against ships close
  up", "Useless against ships at range"; "Longest reach" -> "Long reach"). Superlatives only
  for direct comparisons between options ("Strongest thrusters").
- **Everyday words, terse.** "forward", not "along the nose"; articles may go ("fires all");
  sentences instead of colon tails; game terms used literally ("PD target").
- **No colons and no "steady"** (2026-12-15, user): "Dash: an instant kick" -> "Instant dash",
  "Right-click: back to the default" -> "Right-click resets to the default", "Strong, steady main
  drive" -> "Strong main drive". Applies to the F1 controls list too.
- **"Gear", never "ability"** (2026-12-15, user): in-game texts call abilities gear ("Gear 1",
  "charge gear"); "ability" stays in code and docs only.

## Motion
Nothing appears or disappears in one frame. Fast (< 0.4 s), sharp-edged, ease-out at most.
| Motion | Time | Where |
|---|---|---|
| Panel / drawer wipe with bright moving edge | 0.15 s | `HudPanel`: F1 controls drawer, pause/result panel |
| Tooltip fade | 0.15 s | `TooltipView` |
| Warning card wipe-in (left→right, bright leading edge) / collapse out | 0.25 s / 0.15 s | HUD warnings |
| Target bracket sweep-in on target change | 0.15 s | HUD markers |
| View switch: tiles off centre→out 0.15 s, on edges→in 0.3 s, with jittering pixel blocks on the front | 0.3 s | `ScreenTransition` (menu ↔ battle) |

## Checklist for any new UI
- [ ] Square corners, 1 px frames, corner ticks on panels
- [ ] Only token colours; the accent only for active/selected
- [ ] Caps + letter-spaced labels; body text normal case
- [ ] Every tooltip-bearing element has a dotted underline
- [ ] Tooltip = description + pros / notes / cons; nothing duplicated from the panel
- [ ] Text follows the writing style under Tooltips (no play advice, plain, no padding)
- [ ] Buttons show action (+ cost when there is one); disabled with the reason in the tooltip
- [ ] Locked content hidden; temporarily unavailable content greyed
- [ ] Multipliers as "1.5x"
- [ ] Every appearance or change animated, < 0.4 s, sharp edges
- [ ] Equal-size buttons in a row or grid
- [ ] View root Controls set `theme = UiStyle.theme()`

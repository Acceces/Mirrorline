# Skirmish test bench

`scripts/ui/skirmish_menu.gd` (`SkirmishMenu`). A temporary front end while only the combat
layer exists (decision N). It will be replaced by the map layer's station refits and encounters.
Field Console style (`ui_style.md`).

## Layout (re-designed 2026-12-06: the ship is the centrepiece)
Full screen, 16 px margins, three columns. **No top ribbon** (removed 2026-12-08, user; it held
the title, a `< MAIN MENU (ESC)` button and HULL / OPPONENT readouts): **Esc** returns to the
main menu and keeps the configuration (`main_menu.md`).

- **Specification panel** (left, 400 px, full height), tag `PLAYER`: description, PROFILE
  field grid in two columns (integrity, main drive, turn accel, turn
  rate, radiators, heat sink), each value with a tooltip. HARDPOINTS section (`FILLED n / 4`)
  with one card per mount: mount name and size, e.g. `DORSAL M` (tooltip: mount type, what sizes
  it takes, arc), weapon dropdown listing only what fits (tooltip: description, pros, stats as
  notes — missile stats as scaled for that hardpoint — cons) and a **PD** toggle (accent when on; disabled with
  the reason in its tooltip for weapons without PD). ABILITIES section (`KEYS 1-3`, 2026-12-07):
  three slot cards (`SLOT n` and an ability dropdown, tooltip: description, pros, duration and
  cooldown, cons), saved as `config["abilities"]` (`abilities.md`).
- **Stage** (centre, fills all remaining space): the ship viewer (below).
- (The weapon groups panel under the stage was removed 2026-12-07 with fire groups; the stage
  takes the whole centre column.)
- **Opponent panel** (right, 380 px, full height): since 2026-12-17 (user) two pickers in a
  scrolling list, **SKILL** (Rookie, Regular, Veteran, Elite, Ace, Random) and **PERSONALITY**
  (Brawler, Bulwark, Dancer, Jouster, Marksman, Random), one card each showing only its name (a
  one-line description and a tooltip with the numbers were removed the same day, user). Click a card to pick it: accent stripe and `SELECTED`. Saved as
  `config["opponents"]` (`docs/ai.md` "Skill and personality").  Below them **LOCATION**
  (2026-12-26, user), a dropdown: Empty space (default), Random, every region of the map with its moons indented under it.
  It sets the battle's sky and light (`sky.md`), nothing else; saved as `config["location"]`. Footer: equal-size **CLEAR
  LOADOUT** and **LAUNCH** (its tooltip names the opponent). (Until then: one card per opponent,
  the Rival and the Wildcard, and LAUNCH greyed out until one was picked.) Multi-opponent fights
  remain only as a debug option (`--opponents=`).

### Ship viewer stage (`scripts/ui/ship_viewer.gd`, `ShipViewer`)
- The hull in 3D (own `World3D` in a native-resolution SubViewport, shadowed key light + cool
  rim light) over a dark stage with a faint drafting grid that fades from the centre.
- Title block top-left: hull name (26 px) and `CLASS | PLAYER`; top-right `MOUNTS n / 4`;
  bottom hint `Drag to turn | wheel to zoom | click a mount to fit it`.
- The model is framed from its real bounds so it fills the area
  between the callout columns, and turns slowly about its centre after 2 s idle. **Drag** turns
  it (yaw; pitch within ±70°), **mouse wheel** zooms (0.55–1.6x).
- Weapons have no models of their own; the callouts show what is fitted.
- Every hardpoint has a marker (filled square = weapon fitted, hollow = empty; dimmed when
  the mount faces away) and a leader line to a callout: mount name (with an accent `PD` tag
  when PD mode is on) over the weapon name (16 px). The mount name carries its size (`DORSAL  M`). Callouts stack in left and right columns
  along the stage edges, ordered by height and spread so they never overlap.
- **Click** a marker or callout to open a weapon picker (same choices as the card's dropdown,
  console dropdown style); picking updates the dropdown, PD toggle and the model.
  Hovering a mount brightens its hardpoint card; hovering a card highlights the mount.

**Starts with the hull's default kit** (`SkirmishMenu.default_config()`; since 2026-12-23, user:
railgun, two autocannons in PD mode and missiles; every mount empty before), the default gear, a Veteran of random personality picked (no opponent before 2026-12-17, with LAUNCH greyed out). After a battle,
the menu reopens with the previous configuration. `--autostart` uses `SkirmishMenu.test_config()`
instead: the hull's default loadout in a duel against an Ace of random personality.

## Trimmed (2026-12-09, user)
Removed: the `PLAYER` tag on the Specification header and `| Player` under the hull name, the
`DUEL` tag on the Opponent header, the `PICK ONE / <opponent>` section row, the pilot description
on each opponent card (still in its tooltip), `F1 in battle lists every control.`, and the viewer's
`Drag to turn | wheel to zoom | click a mount to fit it` hint.

## List order (2026-12-23, user)
Every module dropdown (Core, Engine, Damage control, Charge rack) lists the group's standard or
default option first (`ModuleDef.DEFAULTS`), then the rest by name (`GameDB.modules_in_group`).
New loadout lists follow the same rule.

## Gear slots (2026-12-23, user: categories merged)
One **GEAR** list of 4 slots (`GEAR 1`-`GEAR 4`, `HullDef.gear_slots`), each picker listing every gear
(`Ability.all_ids`); **each gear fits only once**: a gear fitted in another slot is greyed out in a
picker (`SkirmishMenu._refresh_all`). The category sub-headings (Cells, Countermeasures, Boosters)
went; a gear's tooltip names its category as a note (`Ability.category_label`). The slot tooltip
lists every gear and "Each gear fits only once"; the GEAR heading's adds "Any gear in any slot, each
gear once". `config["abilities"]` is an Array of ids in slot order (a category Dictionary before; old
ones are read by `Ability.gear_ids`). The sections below are history.

## Section groups (2026-12-23, user)
Modules and hardpoints got the gear group's look: each section's rows sit indented under its
heading with a hairline down their left in the section's card colour (modules green `GOOD`,
hardpoints blue `FRIENDLY`, gear orange `ACCENT`; `SkirmishMenu._group_box`).

## Gear group (2026-12-22, user: "make it clear that orange = gear")
The gear categories (Cells, Countermeasures, Boosters) sit together under one **GEAR** heading
(`FILLED n / 4`, all gear slots), inside a group marked by an orange hairline down its left
(`ConsoleSection.sub` category sub-headings: smaller, fainter, no rule, each with its own `n / m`).
Before, each category was a top-level section like MODULES and HARDPOINTS, so the orange rows read as
three more groups.

## Gear slot tooltips (2026-12-18, user)
Hovering a gear slot's name (`CELL 1`, `COUNTERMEASURE`, `BOOSTER`) shows its category's description
and the gear that fits it, listed from `Ability.DEFS` (`SkirmishMenu._slot_tooltip`); Cells add that
the same gear can fill several slots. It only said "In-battle gear slot" before. Category
descriptions (`Ability.CATEGORIES`): Cells "Missile gear for attack or defence.", Countermeasures
"Gear against incoming weapons." (was "Spoof or confuse incoming weapons.", before Reactive Plating),
Boosters "Bursts of extra thrust." (was "Strap-on rockets for one hard push.", before Thruster Overburn).

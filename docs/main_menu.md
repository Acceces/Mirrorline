# Main menu

`scripts/ui/main_menu.gd` (`MainMenu`), added 2026-12-06. The title screen the game opens on
(unless a debug flag such as `--autostart`, `--skirmish` or `--loadout` skips it).
Field Console style (`ui_style.md`).

## Layout
- Left: the `MIRRORLINE` title (`TESTHARDSCIFI` until the rename, 2026-12-18) (54 px; the `HARD SCI-FI SPACE COMBAT` caption above it and the
  accent rule under it were removed 2026-12-09, user), then three menu entries (440 x 64): a coloured stripe on the left, title (18 px caps)
  and a one-line caption.
  | Entry | State | Action |
  |---|---|---|
  | NEW GAME | enabled, focused by default (2026-12-23) | starts a run (`run.md`); greyed out until then |
  | LOAD GAME | greyed out, `NOT AVAILABLE YET` | none yet (no saves); tooltip says so |
  | SKIRMISH | enabled (focused by default until NEW GAME was enabled) | opens the skirmish setup: pick an opponent and duel (`skirmish.md`) |
  The enabled entry's stripe and title turn accent on hover/focus.
- Right: the Harrow with its default loadout turning slowly, drawn by `ShipViewer` in
  `showcase` mode (no frame, callouts or input), over a faint drafting grid.
- Captions (2026-12-09, user): NEW GAME "Start a campaign" ("Start a run of duels" since 2026-12-23), SKIRMISH "Duel an AI". The
  bottom-left `PROTOTYPE | COMBAT LAYER ONLY` line was removed.

## Flow (`Main`)
`show_main_menu()` → SKIRMISH → `show_skirmish()` ⇄ battle. The skirmish screen's
Esc returns here (the `< MAIN MENU (ESC)` ribbon button was removed with the ribbon, 2026-12-08), keeping the current loadout,
groups and opposition in `Main.config`. NEW GAME starts a run (`run.md`, 2026-12-23):
`start_run()` → solar map ⇄ duels and rewards → run end → back here. LOAD GAME waits for saves.

## View switching (`Main._swap`, fixed 2026-12-07)
Every view change (main menu, skirmish, battle, replay) goes through `Main._swap` behind the tile
transition. The transition keeps only the latest midpoint callback, so `_swap` tracks the view
actually in the tree (`_shown`) separately from the latest requested one (`_current`): the
midpoint frees whatever is shown and adds the latest view, and views superseded before they were
shown are freed. Bug it fixed: two swaps while a transition played (e.g. SKIRMISH triggered twice)
left the main menu in the tree, and it was drawn over the next battle. `Battle` also emits
`finished` only once now (Enter pressed again during the transition).

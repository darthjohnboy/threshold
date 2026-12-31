# Changelog

## v0.2.3 — 2026-12-30

- Command alias changed: `//th` collided with the TreasureHunter
  addon, so it is gone. Use `//threshold`, or the short alias
  `//thr` (e.g. `//thr color cyan`).

## v0.2.2 — 2026-12-30

- Fix colour not changing/syncing: the choice now saves to
  `%TEMP%\threshold_settings.txt` instead of `data/settings.txt` in
  the addon folder. Windower under Program Files often cannot create
  that file from inside the game, so the save (and cross-client sync)
  silently failed. Existing `data/settings.txt` is still read as a
  fallback.

## v0.2.1 — 2026-12-30

- Marker colour is now choosable: `//th color` lists the choices,
  `//th color <name>` picks a preset (red, orange, yellow, green,
  cyan, blue, purple, pink, white), and `//th color RRGGBB` sets any
  custom hex colour. The choice is saved in `data/settings.txt`,
  shared by all clients, and applies immediately.

## v0.2.0 — 2026-12-30

- Renamed to Threshold. Addon folder/file are now `threshold` /
  `threshold.lua`, load with `//lua load threshold`, commands are
  `//threshold` / `//th` (formerly `//zl`). Markers unchanged.

## v0.1.3 — 2026-12-30

- Markers a touch smaller (0.16 → 0.13 diameter).

## v0.1.2 — 2026-12-30

- Marker colour lightened to light red.
- Dots are now shaded spheres instead of flat discs, for a more 3D look.

## v0.1.1 — 2026-12-30

- Markers changed from green rectangular pillars to small round red dots.
- Circle-trigger rings red and slightly thinner.

## v0.1.0 — 2026-12-30

- First release. Zone-line markers only for Windower: dot rows along every
  zone transition in the current zone (846 lines / 198 zones), using
  ZoneLines data (SQLCommit, MIT) and ffxi_world_draw rendering (Genoxd,
  0BSD). Circle triggers draw a ring. Commands: toggle/on/off/
  status/redraw/here/help.

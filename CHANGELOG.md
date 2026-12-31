# Changelog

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

# Threshold

Zone-line markers for Windower: a row of small shaded sphere dots (light red by default)
along each zone transition in your current zone, hugging the terrain.
Depth-tested in the world, so walls hide them and they hold their place as
the camera moves. Markers only — no labels, signs, ship times or other
extras.

846 zone lines across 198 zones are included; there's nothing to set up
per zone. Markers rebuild on zone change, and if you cross to the other
side of a line, its dots move to the edge facing you.

## Install

Download the release zip, unzip it, and copy the `threshold` folder into
`Windower/addons/`, then:

```
//lua load threshold
```

The zip includes the two `libs/` DLLs the addon needs to draw in the
world. They hook Direct3D, and the daemon stays loaded for the session
once loaded, like ReShade.

## Commands

```
//threshold            toggle markers on/off
//threshold on|off     show / hide markers
//threshold status     zone, line and dot counts, library version
//threshold redraw     rebuild markers for the current zone
//threshold color      show current colour and choices
//threshold color <name|RRGGBB>
                       set marker colour: red orange yellow green cyan
                       blue purple pink white, or a hex code like 00FF88
//threshold here       test ring + pillar at your feet (checks the DLLs work)
//threshold help
```

`//thr` is the short alias for `//threshold` (`//th` is left to the
TreasureHunter addon), and `colour` works in place
of `color`. The colour choice is saved in `%TEMP%\threshold_settings.txt`
and shared by every client — change it on one and the others follow
within a few seconds, no reload needed.

## Credits

- Zone-line and terrain-height data from
  [ZoneLines](https://github.com/SQLCommit/ZoneLines) by SQLCommit
  (Ashita addon), MIT licensed — see `threshold/LICENSE-ZoneLines.txt`.
- World-space rendering by
  [ffxi_world_draw](https://github.com/Genoxd/ffxi_world_draw) by Genoxd,
  0BSD licensed — see `threshold/LICENSE-worlddraw.txt`.
- Built by Bruno at Darthjohnboy's direction.

See [CHANGELOG.md](CHANGELOG.md) for version history.

# Frostbound

Survival game on a snowy northern island (Alaska/Canada). Built with **Godot 4.6** (GL Compatibility renderer), so one project produces the browser, Windows and macOS versions.

## Playing

- **Browser:** open the web version (link from Claude), click the game window, play.
- **Windows:** double-click `Frostbound.exe`.
- **Mac:** unzip `Frostbound.zip`, then right-click `Frostbound.app` and choose "Open" the first time (the app is not signed by Apple).

## Controls

| Action | Keyboard / mouse | Controller |
|---|---|---|
| Move / sprint / crouch / jump | WASD / Shift / Ctrl or C / Space | Left stick / L3 / R3 / A |
| Hit, chop, shoot / aim | Left click / right click | RT / LT |
| Use, take (hold while building) | E | X |
| Backpack & crafting | Tab | Y |
| Build book | B | Select |
| Switch tool | 1–7, mouse wheel | LB / RB |
| Rotate blueprint / cancel | Q, R / X | D-pad / B |
| Quick eat / torch | F / T | D-pad up |
| Pause | Esc | Start |

## Project layout

```
scripts/
  game.gd, i18n.gd, items.gd, meshes.gd, sfx.gd   autoloads (state, DE/EN text, item db, procedural meshes, synthesized audio)
  main.gd                                          boot, menu, intro, ending, smoke test
  world/   terrain, sky/weather, forest, water, landmarks (ship, plane, temple, cave, bunker, camp), structures, aircraft
  player/  player controller + survival stats, builder (build book ghost placement)
  ai/      animals and temple creatures
  ui/      HUD, inventory, build book, menus
shaders/   terrain, water, sky, vegetation, grass, vignette
tools/     web packaging, screenshot and build helpers
```

All 3D models, textures and sounds are generated in code. There are no external asset files except fonts (OFL licensed, `assets/fonts`).

## Building

```bash
godot --headless --import
./tools/build_web.sh                       # web build -> build/web_pkg
godot --headless --export-release "Windows" build/windows/Frostbound.exe
godot --headless --export-release "macOS"   build/macos/Frostbound.zip
godot --headless -- --smoke                 # automated gameplay smoke test
```

## Roblox Edition

Eine Roblox-Fassung mit derselben Insel, Geschichte und denselben Zielen liegt in `roblox/` (Datei `roblox/Frostbound.rbxlx`, Anleitung in `roblox/README_ROBLOX.md`).

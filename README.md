# Frostbound

Survival game on a snowy northern island (Alaska/Canada). Built with **Godot 4.6** (Forward+ on desktop, Compatibility in the browser), so one project produces the browser, Windows and macOS versions.

## Playing

**Download:** [latest release](https://github.com/nsart-nq/frostbound/releases/latest) (Windows `.exe`, macOS `.zip`, Roblox `.rbxlx`).

- **Browser:** open the web version (link from Claude), click the game window, play.
- **Windows:** double-click `Frostbound-v0.1.0-Windows.exe`. The file is not code-signed, so the first time
  Windows SmartScreen shows "Windows protected your PC": click **More info → Run anyway**.
- **Mac:** unzip `Frostbound-v0.1.0-macOS.zip` and move `Frostbound.app` to Applications. The app is not notarized by Apple:
  open it once, then go to **System Settings → Privacy & Security → Open Anyway** (on older macOS: right-click → Open).
- Saves live in `%APPDATA%\Godot\app_userdata\Frostbound\saves` (Windows) or
  `~/Library/Application Support/Godot/app_userdata/Frostbound/saves` (Mac).

## Multiplayer (up to 8 players, Windows/Mac)

- **Host:** Main menu → *Multiplayer* → enter your name → *Host a new game* or *Host a saved game*. Your IP is shown when the game starts and in the pause menu.
- **Join:** Main menu → *Multiplayer* → enter the host's IP → *Join*.
- Same Wi-Fi works directly. Over the internet use a free virtual LAN (Radmin VPN, ZeroTier, Tailscale) or forward UDP port 24680 on the host's router.
- The host's save keeps the world and every guest's inventory and position. Guests save by sleeping (the save goes to the host).
- Synced: players, felled trees, pickups and drops, containers, solar panels, buildings and their state (fires, storage boxes...), bunker and hangar doors, animals (simulated by the host), time and weather.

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

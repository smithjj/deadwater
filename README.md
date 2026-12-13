# Deadwater

Deadwater is a single-player, top-down extraction shooter built with Godot 4.7.2. You have five minutes in Port 07. One yellow cargo case is enough to get out. Every third case brings reinforcements, and a boss bounty only pays if you make it back alive.

![A firefight on a striped bridge between two tugboats in the Dry Docks](docs/dry-docks.png)

## Play

Open [project.godot](project.godot) in Godot 4.7.2, let the assets import, then press **F5**. The repository includes the art and audio. You need a keyboard and mouse.

On Windows, you can also double-click [Play Deadwater.cmd](Play%20Deadwater.cmd). The launcher looks for `%USERPROFILE%\Downloads\Godot_v4.7.2-stable_win64.exe`, then tries `godot.exe` on your `PATH`. It imports assets on first launch.

## Your first raid

1. Choose a primary with **Left** or **Right** on the title screen. Press **Enter** to deploy.
2. Hold **Tab** to find a yellow case. Stand beside it and hold **E** to search it.
3. Follow the mint arrow to extraction, or keep searching. All nine cases together are worth **2,990 CR**. Expect reinforcements after cases three, six and nine and during the last minute.
4. Stay inside the mint circle for **3.5 seconds**. You can move and fire inside it. Leaving the circle resets the countdown.

Extraction banks your haul and advances the level. Dying, running out of time or abandoning a raid costs you that run’s cargo and bounty. You keep banked credits, purchased equipment and upgrades.

## Controls

| Input | Action |
| --- | --- |
| WASD / Shift | Move / sprint |
| Mouse | Aim |
| Left mouse | Fire. Hold for Kestrel, Wake-9 and Undertow. Click once per shot or burst for the others. |
| Right mouse | Hold to focus, tighten spread and see farther ahead |
| R | Reload. You can interrupt a reload by firing if you still have ammo loaded. |
| Q / mouse wheel / 1–2 | Switch between primary and sidearm |
| Space | Dodge in the direction of movement, or toward the cursor when stationary |
| F | Use a medkit to recover up to 60 HP |
| E | Hold to search a case |
| Tab | Hold to view the map |
| Esc / F11 | Pause or go back / toggle fullscreen |

The reticle widens as you move and fire. An amber ring shows where cover blocks your shot. Dodging gives you about **0.16 seconds of invulnerability** and cancels healing and reloading. Walk over blue drops to collect ammo and occasional medkits.

Patrols spot you farther away when you sprint in the open. A dashed red line tracks your movement before a burst. When it turns solid, the aim is locked. Change direction or get behind cover. Heavies briefly resist further stagger after the first hit.

## Threat

The threat meter on the title screen shows the danger at deployment. Threat starts at **1**, rises every two levels and caps at **5**. Every third case raises threat by one for the rest of the raid. Reinforcements still arrive at the cap.

Higher threat brings more patrols, quicker attacks and heavier hits. Enemy health stays the same. Medkits drop every third, fourth or fifth takedown depending on your starting threat. Bosses always drop one.

- **Threat 2** brings coordinated patrols. Approaching extraction with cargo alerts nearby guards before you reach the ring.
- **Threat 3** draws patrols to your first case and sends backup to the exit when the alert sounds. Regular enemies briefly resist repeated staggers.
- **Threat 4 and 5** add Hounds to incoming cargo and final-minute waves. Riggers can mark a second blast zone ahead of you.

## Locations and bosses

Each extraction moves you to the next location. Retries keep the layout, but patrols, case locations and the active exit can change.

| Levels | Location | Routes and cover |
| --- | --- | --- |
| 1, 5, 9… | Freight Yard | Start in the southwest and weave through teal and ochre container lanes. |
| 2, 6, 10… | Switchyard | Cross three rail lines using parked locomotives for cover. Both exits are to the south. |
| 3, 7, 11… | Dry Docks | Shots travel across the water. Use the striped bridges or follow the outer quays to cross on foot. |
| 4, 8, 12… | Refinery | Head west through clusters of storage tanks and pump stations. |

Watch for **Hounds** charging down orange lanes, **Deadeyes** tracking you with violet beams and **Riggers** marking green blast zones.

Every third level adds an optional boss marked by an orange crown. Each boss changes attack patterns at half health. Defeat one for a **1,250 CR** bounty. You still need at least one case to extract.

| Levels | Boss | What to watch for |
| --- | --- | --- |
| 3, 12, 21… | Brassjaw · South Yard | Sidestep the charge and clear the shockwave. Watch for a second rush in phase two. |
| 6, 15, 24… | Siren · North Pier | Move through gaps in the fan of bolts and dodge the three marked lanes. Volleys repeat in phase two. |
| 9, 18, 27… | Kiln · East Freight | Leave the marked blast zones and slip through the rings. Phase two adds more blasts and a second ring. |

## Armory and practice

Press **U** on the title screen to open the Armory. Use **Tab** to change categories, the **arrow keys** to select an item and **Enter** to buy or equip it.

- **Weapons** include six primaries and two sidearms. Press **T** to try a weapon before buying it.
- **Gear** has eight upgrade tracks with three ranks each. Upgrades affect health, supplies, search speed, dodging, healing, handling and accuracy recovery.
- **Modules** share one slot. Sonar reveals enemies, Siphon heals on takedowns, Volt draws reserve ammo into your magazine during a dodge, and Lifeline saves you from one lethal hit per raid.

| Unlock | Cost | How it plays |
| --- | ---: | --- |
| Trident | 1,250 CR | Fires a three-round burst per click. |
| Cinder | 1,750 CR | A sidearm with two close-range shots. |
| Marlin | 2,400 CR | A rail pulse hits enemies in a line until it reaches cover. |
| Undertow | 3,600 CR | Automatic fire builds speed over eight rounds. |

The **Firing range** offers all eight weapons on keys **1–8** with unlimited reserve ammo. Press **B** on the title screen for **Enemy intel**, then choose a specialist or boss and press **Enter** to practice a duel. Practice gives no rewards and leaves your raid level unchanged.

Progress, equipment and settings are saved in `user://locker.cfg`. On Windows, the file is at `%APPDATA%\Godot\app_userdata\Deadwater\locker.cfg`.

## Development

[main.tscn](main.tscn) loads [src/game.gd](src/game.gd), which handles input, raid state and saves. The simulation runs at 120 physics ticks per second.

| Files | Responsibility |
| --- | --- |
| [arsenal.gd](src/arsenal.gd) and [armory.gd](src/armory.gd) | Weapon behavior, upgrades, loadouts and save migration |
| [layouts.gd](src/layouts.gd) and [yard.gd](src/yard.gd) | Level data, scenery, collision, sightlines and navigation |
| [enemy.gd](src/enemy.gd) and [encounters.gd](src/encounters.gd) | Enemy behavior, patrols, boss rotation and bounties |
| [stage.gd](src/stage.gd), [hud.gd](src/hud.gd) and [sound.gd](src/sound.gd) | Combat effects, interface and audio |

### Run the tests

From the project root in PowerShell, set `$godot` to your Godot console executable and run the following commands.

```powershell
$godot = "$env:USERPROFILE\Downloads\Godot_v4.7.2-stable_win64_console.exe"
& $godot --path . --headless --import
& $godot --path . --headless --script tests/raid_test.gd
```

The [raid tests](tests/raid_test.gd) use a separate save under `build/`. They simulate extractions across all four locations and check movement, combat, boss encounters, purchases and save migration.

To capture the menus and raids, run `& $godot --path . --script tests/capture.gd`. This opens a game window and writes screenshots to `build/`.

### Assets

[Artwork notes](docs/art.md) include the generation prompts for the eight source images. To regenerate the included WAV files, run `python tools/sound_design.py` with Python 3. The [audio generator](tools/sound_design.py) uses only the standard library.

## License

Deadwater is released under the [MIT License](LICENSE.md). Copyright © 2026 Jesse Smith.

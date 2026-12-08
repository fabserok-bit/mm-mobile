# Racing Boss

An original 2D motorsport team-management game for Android, made with
[Godot 4](https://godotengine.org). You inherit a struggling racing team from
your uncle (now in jail for money laundering) and try to turn it into champions.

Working title. All names, teams, drivers, tracks and art are fictional.

## Status

Milestone 1 of 7: project skeleton, data model, game content, save/load and
unit tests. There is a simple placeholder menu; there is no racing yet.
See [CHANGELOG.md](CHANGELOG.md).

## Open and run the game on your computer

1. Start Godot 4.7 (the `Godot_v4.7...` file you unpacked).
2. In the Project Manager click **Import**, browse to this folder and pick
   `project.godot`, then click **Import** (or **Import & Edit**).
3. Press **F5** (or the ▶ play button at the top right) to run the game.

To get this folder onto your computer: on the GitHub page click the green
**Code** button, then **Download ZIP**, and unzip it. (Later you can install
[GitHub Desktop](https://desktop.github.com) to pull updates with one click.)

## Install on your Android phone

**Easiest way, no setup:** every push to GitHub builds a test APK automatically.

1. On GitHub open the **Actions** tab and click the newest green run.
2. Scroll down to **Artifacts** and download `racing-boss-debug-apk`.
3. Unzip it, copy `racing-boss-debug.apk` to your phone and open it there.
   Android will ask you to allow installs from this source; allow it once.

**Building the APK yourself in Godot** (needed later for the Play Store):

1. In Godot: **Editor > Manage Export Templates > Download and Install**.
2. Install [Android Studio](https://developer.android.com/studio) once, so you
   have the Android SDK and Java. Then in Godot set the paths under
   **Editor > Editor Settings > Export > Android** (`Android SDK Path` and
   `Java SDK Path`). Godot shows a debug keystore there too; the default works.
3. **Project > Export**, pick the **Android** preset, click **Export Project**
   and save the `.apk`.
4. Or plug the phone in with USB debugging on and click the Android icon at
   the top right of the editor to install and run it directly.

## Run the tests

From this folder, with Godot on your PATH:

```
godot --headless --path . --import
godot --headless --path . -s res://tests/run_tests.gd
```

The same tests run automatically on GitHub after every push (Actions tab).

## How the code is organised

```
data/            Game content as JSON: series, teams, drivers, tracks, parts, staff, sponsors, rules
src/core/        Pure game logic, no screens. Can run headless and is unit tested.
  models/        Data classes: Driver, Team, Track, Series, Staff, Sponsor, Career
  content/       ContentDB: loads and checks the JSON content (and mods)
  sim/           Simulation rules: points, injuries (race sim comes in milestone 2)
  save/          SaveSystem: career slots, backups, version upgrades
  util/          GameRng: seeded random numbers, so races can be replayed
src/services/    Game autoload: holds the current career and saves it
src/ui/          Screens
scenes/          Godot scene files
tests/           Test runner and unit tests
```

Rules for the code:

- `src/core` never touches nodes or screens. Screens read from and send
  commands to the core through `Game`.
- All randomness goes through `GameRng` with a seed, so the same seed and
  the same choices give the same race.
- Content lives in `data/`. To add a team, driver or track, add it to a JSON
  file there; no code change needed.

## Mods

Put a folder in the game's user data folder under `mods/<your mod>/`, using
the same layout as `data/` (for example `mods/my_mod/teams/teams.json`). Items
with an existing `id` replace the original, new ids are added.

## Licence

All rights reserved for now.

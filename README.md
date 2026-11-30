# Pixel Bubble: a Material 3 Expressive SDDM theme

First visual prototype (0.6). A very large Pixel-style bubble clock in the centre, a login panel on
the left, the wallpaper of the selected session behind it, colours from your own Matugen palette.
Scope is exactly that: no widgets, weather, music, notifications or power menu.

```
 ┌───────────────────────────────────────────────────────────────┐
 │  ┌─────────────┐                                              │
 │  │ morphing    │              ╭─╮ ╭─╮                         │
 │  │ profile     │              │ │ │ │      bubble digits      │
 │  │ [password ➜]│              ╰─╯ ╰─╯      (HH over MM)       │
 │  │ [account  ▾]│              ╭─╮ ╭─╮                         │
 │  │ [session  ▾]│              ╰─╯ ╰─╯                         │
 │  └─────────────┘            Monday · November 23               │
 └───────────────────────────────────────────────────────────────┘
```

## Requirements

Arch Linux, SDDM, and `python` (for the sync helper). The theme works with **either** SDDM greeter:

| Greeter | Needs | Optional |
|---|---|---|
| Qt 6 (`sddm-greeter-qt6`) | `qt6-declarative` 6.5+ (QtQuick, Shapes, Effects) | `qt6-wayland` for the preview on Niri; `qt6-imageformats` if a wallpaper is WebP |
| Qt 5 (`sddm-greeter`) | `qt5-declarative` 5.15 (QtQuick 2, Shapes) | `qt5-wayland` for the preview on Niri; `qt5-imageformats` if a wallpaper is WebP |

`install.sh` detects which greeter(s) you have and what is missing.

## Qt 5 and Qt 6 greeters (what went wrong in 0.1)

Version 0.1 was written for the Qt 6 greeter only (unversioned `import QtQuick`), because I could not
inspect your SDDM. On a greeter running the Qt 5 QML engine that fails immediately with
`Main.qml: Library import requires a version` and SDDM shows its own error page. 0.1's installer also
could not tell, because it only looked for QML errors that carry a line number.

0.2 ships the theme twice and chooses at run time, so it does not matter which greeter SDDM starts:

* `theme/Main.qml` only imports `QtQuick 2.15` (valid on both engines). It tries `v6/Main.qml`,
  and if that fails to load it tries `v5/Main.qml`.
* `v6/` is the source of truth. `v5/` is generated from it by `tools/make_v5.py` (the only differences:
  `QtQuick.Shapes 1.15` and a `ShaderEffect` avatar mask instead of `MultiEffect`; no extra package).
* If neither loads, you get a plain **emergency login** (user + password, no styling) instead of a blank
  screen, with the command to see why. You can always sign in.
* `install.sh` now loads the theme once per installed greeter and only activates it when the theme
  itself reports `loaded variant vN`; an import failure, a crash, or silence all mean "not activated".
* The theme logs which variant loaded: `journalctl -b -u sddm | grep pixel-bubble`.

## Changes in 0.6 (from your screenshots)

* **Black text: the real cause, finally.** In your latest screenshots nearly every `on*` colour was
  pure black in both schemes: the text on the tonal pills, the date, the toolbar icons, the loading
  shape, the digit outlines. The exception was `on_surface_variant`, and that is what gave it away: the
  properties were called `onSurface`, `onPrimary`, `onSecondaryContainer`, `onTint`, ... and QML treats a
  property named `on` + capital letter like a signal handler when the rest of the name is also a property
  of the same object (`surface`, `primary`, `tint`, ...). Such a property silently never receives its
  value and stays at its default, black. `onSurfaceVariant` escaped because there is no `surfaceVariant`
  property. Every earlier fix (palette repair, the QML contrast guard) was aimed at the wrong place.
  The properties are now `fgSurface`, `fgPrimary`, ..., `fgTint`, `fgAccent`, and `tests/check_qml.py`
  fails if anyone declares an `on<Capital>` property again. The helper's contrast repair from 0.5 stays:
  it is still the right thing to do for palettes that really have unreadable text roles.
* **The panel goes to the top-left corner**, not the vertical middle: it starts in the centre, then glides
  up and to the left. The account/session lists open into the space below it, and the number of rows is
  calculated from that space (instead of running off the bottom of the screen). Portrait screens keep
  the panel at the bottom.
* **Pictures in the account selector**: the header badge shows the selected user's picture inside the
  coloured ring, and every account tile in the list has its own picture (the first letter if there is
  none), taken from SDDM's user model.

## Changes in 0.5

* **Black text, second attempt (the cause was something else, see 0.6).** Measuring the pixels of your screenshots showed that texts using the
  palette's `on_surface`, `on_primary` and `on_secondary_container` were pure `#000000` in BOTH the light
  and the dark scheme, and that my 0.4 "guard" (colour maths in QML) had not helped. I could not tell from
  the screenshots why, so the maths no longer lives in QML at all: the sync helper now publishes
  **complete, already-checked schemes** (every role present, every text colour at least 4.5:1 on the
  surfaces it sits on; repairs are printed, e.g. `repaired: on_surface #000000 -> #e6e1e9`) and
  `Theme.qml` only reads finished colours. At start the theme logs the text colour it resolved and the
  value that was published (`journalctl -b -u sddm | grep pixel-bubble`), so if black text ever comes back,
  that line says whether the published value or the QML is at fault.
* **Day/night and power buttons** are now in a button group above the avatar. The day/night circle grows
  out of that button. The power button opens a small menu (Sleep, Restart, Shut down) that floats over the
  avatar: Sleep happens at once, Restart and Shut down need a second press within three seconds (a thin bar
  shows the time left). Actions SDDM reports as unavailable are dimmed. In preview/test mode none of
  them is available, so every row is dimmed there; they work at a real login.
* **Wallpaper comes from Quickshell.** The helper looks through the Quickshell config and state folders
  (End-4's `config.json` and `path.txt`, any JSON key that mentions "wallpaper", plain path files) and
  uses that wallpaper for every compositor; a `wallpaper_niri` / `wallpaper_hyprland` line in `sync.conf`
  still wins for that compositor, and `shared_fallback = never` brings back the per-compositor tool
  detection. `--dry-run -v` lists every candidate it found.
* **Design pass, in Material 3 Expressive terms** (the previous look was a translucent card with an
  outline and three identical grey pills, which is what makes a UI read as generated):
  * the card is an opaque tonal surface with very large corners; no outline, no glass;
  * rows are colour-coded instead of grey: account in the secondary container, session in the tertiary
    container, each with a strongly coloured badge;
  * options open as a **segmented list**: separate tiles with small gaps, big radii on the outer corners
    of the group and small ones between tiles; the selected tile springs into a full pill;
  * the toolbar is a **button group**: a pressed button widens and turns squarer while its neighbour
    gives way;
  * the password field is a Material **filled** field with an **active indicator** that grows out from
    the middle (no outline ring), and the busy state is the Material **loading indicator**, a shape that
    keeps morphing while it turns;
  * stronger type hierarchy (bold name, medium labels with tracking) and the date as a two-part tonal
    split pill (weekday | date | AM/PM badge).

## Changes in 0.4

* **Start-up sequence.** The panel first appears in the middle of the screen (it rises in, row by row),
  then glides to the left with an emphasized ease; as it leaves, the clock starts its own entrance
  (the digits form out of other digits) and the day/night button fades in.
* **Clock jiggle.** Moving the pointer onto the clock (or tapping it) makes the four digits wobble and
  squash like jelly, one after the other.
* **Day/night button** (since 0.5 in the panel, above the avatar). Press it and the other scheme is revealed inside a circle that grows
  out of the button, like Telegram's theme switch: the old look is frozen in a snapshot, the scheme
  changes underneath, and a growing circular hole in the snapshot shows the new one. The icon shows the
  scheme you can switch to (sun while dark, moon while light).
  * Where the second scheme comes from: Matugen-based setups only generate one scheme at a time, so
    the helper publishes an opposite scheme next to it. If your palette file contains both (e.g.
    `matugen --json hex`), they are used exactly. Otherwise it is **derived** from the published one:
    each colour keeps its hue and chroma and moves to the Material tone it has in the other scheme. For a
    teal seed this lands within a few units of Material's real light values, but it is not guaranteed to
    equal what Matugen itself would produce. `sddm-pixel-bubble-sync --dry-run` says which one you got.
  * The choice is not remembered: the greeter cannot write anywhere, so every login starts in the
    scheme your desktop currently uses.
  * Needs `QtQuick.Effects` (Qt 6) or a working ShaderEffect (Qt 5). Without them the scheme still
    switches, just without the animation (logged as "circular reveal unavailable").
* **Black text on dark** (0.4 attempt, replaced in 0.5, see above).

## Changes in 0.3 (from your screenshot)

* **Clock** now follows Pixel's Bubble style: very fat digits whose counters shrink to a slit (0) or a
  dot (6, 8, 9), each with a thin dark line and a wide light ring like a sticker, stacked 2x2 and
  overlapping, in four tones of your palette (primary, primary container, tertiary container,
  secondary). Digits still morph into each other when the time changes. (Pixel additionally shows the
  wallpaper inside a flower-shaped cut-out; that is not done here.)
* **`[object Object]`** under the clock was my bug (`Qt.locale().toString()` is not a date formatter in
  QML). The date now uses `Qt.formatDate()`.
* **Password typing**: every character is a bubble that pops in as a circle and morphs into a Material
  shape (cookie, clover, leaf, flower, pentagon ...); on every key press all bubbles move on to a new
  shape. Nothing animates while you are not typing. Colours cycle through primary/tertiary/secondary.
* **Avatar photo**: on a Qt 5 greeter the circular mask needed `qt5-graphicaleffects`, so without it
  you got the initial. It now uses a built-in shader instead and needs nothing extra.
* **Wallpaper**: the helper now also accepts `file://` paths, GIFs (as a still) and asks the running
  wallpaper tool (`awww`/`swww query`, hyprpaper, a running `swaybg`) what it shows. I could not tell
  from the screenshot why yours was not found; see "Wallpaper does not show" below. The theme now
  logs whether each wallpaper loaded or why not.

## The four things you asked for

```fish
# 1. Install (sudo is asked for once; SDDM is NOT restarted, your session is NOT touched)
bash ./install.sh

# 2. Preview without logging out (SDDM test mode, opens a normal window)
bash ./preview.sh            # the installed theme
bash ./preview.sh --dev      # straight from this folder, nothing installed

# 3. Close the preview
#    close its window, or Ctrl+C in its terminal, or:
bash ./preview.sh --stop

# 4. Apply at the next real login
#    install.sh already did it (drop-in /etc/sddm.conf.d/zz-pixel-bubble.conf). Just log out or reboot
#    whenever you like. To undo: sudo rm /etc/sddm.conf.d/zz-pixel-bubble.conf
```

(`bash ./…` works the same from fish, zsh and bash.) Extra options: `install.sh --dry-run` shows every
step without doing anything; `--take-over` is explained under Troubleshooting.

Under the hood the preview is exactly
`sddm-greeter-qt6 --test-mode --theme /usr/share/sddm/themes/pixel-bubble`; the script detects the
real greeter executable and theme path instead of assuming them.

## Preview is not a real login

| | Preview (test mode) | Real SDDM login |
|---|---|---|
| Layout, clock, colours, animations | real | real |
| User and session lists | read from the system | read from the system |
| Wallpaper per session, Matugen colours | real (same files) | real |
| Password check / PAM | **does nothing** | real |
| Session start | **does nothing** | the selected session starts |
| Shutdown / reboot | n/a (theme has none) | n/a |

In preview, pressing Enter shows the busy state and, after ~20 s with no answer, a notice. That is
expected: nothing is listening. Authentication and "the chosen session really starts" can only be
tested by logging in for real, so the first real login is the first real test of those two things.

## How the wallpaper and colours reach the login screen

SDDM's greeter runs as the `sddm` user. It cannot read your home directory and cannot see your
running compositor, so the theme never tries. Instead:

```
 your configs ──► sddm-pixel-bubble-sync (runs as YOU, no root, no daemon)
   Matugen palette                │ copies the two wallpapers, writes the palette
   Niri wallpaper                 ▼
   Hyprland wallpaper   /var/lib/sddm-pixel-bubble/        (owned by you, world-readable)
                          ├─ theme.conf.user              colours + wallpaper paths
                          └─ wallpapers/niri.png, hyprland.png
                                  ▲
 /usr/share/sddm/themes/pixel-bubble/theme.conf.user  ──symlink──┘   (SDDM applies it over theme.conf)
```

* **Palette.** Taken from the palette your setup already generates; the theme has no colours of its
  own and no second colour system. Detection order: `colors = …` in `sync.conf`; End-4's
  `~/.local/state/quickshell/user/generated/colors.json`; Caelestia's `scheme.json`; any `.json` that
  a template in `~/.config/matugen/config.toml` writes. Accepted formats: flat colour table,
  Caelestia scheme, `matugen --json hex` output. Light or dark is whatever that file contains; if it
  holds both, `mode = dark|light` picks. No palette found means a neutral grey fallback, never an
  invented accent colour.
* **Wallpapers.** In this order, per compositor:
  1. what you set in `sync.conf` for that compositor (`wallpaper_niri`, `wallpaper_hyprland`, or a
     `..._from_file` path file);
  2. **the wallpaper Quickshell shows**: the helper searches `~/.config/illogical-impulse`,
     `~/.config/quickshell` and `~/.local/state/quickshell` for JSON values under a key that mentions
     "wallpaper" (End-4: `background.wallpaperPath`) and for small `path.txt`-style files; the best
     match wins, and the same image is used for every compositor. Set `shared_fallback = never` to skip
     this step (for instance when Niri runs swaybg while Hyprland runs the shell);
  3. the compositor's own tool: Hyprland `hyprpaper.conf` or `exec`/`exec-once` lines, Niri
     `spawn-at-startup` lines in `config.kdl` (`swaybg`, `swww`/`awww`, `wbg`);
  4. what the running wallpaper tool reports, for the compositor you run the helper in.

  If none of that finds a usable image (a script with no recorded path, a video, an unreadable file),
  nothing is guessed: the helper prints why, publishes nothing for that compositor, and that session shows
  the plain palette backdrop. `sddm-pixel-bubble-sync --dry-run -v` shows every candidate it looked at.
* **Which session gets which wallpaper.** The selected session's `.desktop` file name or display name
  is matched against `niri` and `hyprland` (so "Hyprland (uwsm-managed)" counts as Hyprland).
  Sessions that match neither show the optional `wallpaper_default` or the plain backdrop.
* **Refreshing.** Automatic: `install.sh` installs a systemd *user* path unit
  (`~/.config/systemd/user/sddm-pixel-bubble-sync.path`) that watches End-4's `config.json`, `colors.json`
  and `wallpaper/path.txt` (and Caelestia's `path.txt`) with inotify, so it costs nothing while idle. When one
  changes, the service waits 4 s (the wallpaper switcher writes the wallpaper first and the Matugen colours a
  moment later), then runs `sddm-pixel-bubble-sync --quiet`. Check it with
  `systemctl --user status sddm-pixel-bubble-sync.path` and `journalctl --user -u sddm-pixel-bubble-sync`;
  stop it with `systemctl --user disable --now sddm-pixel-bubble-sync.path`; skip it at install time with
  `--no-autosync`. If your wallpaper switcher writes somewhere else, add a `PathChanged=` line to the `.path`
  unit, or call the helper from your own script / Matugen (`post_hook = "sddm-pixel-bubble-sync --quiet"`).
  Without the unit it is **not** live: the greeter reads the files when it starts, and the helper only knows
  what existed when it last ran. `--dry-run` shows what it would do.
  If several sources name a wallpaper, the one that changed **last** wins (an old `config.json` can no longer
  outrank a newer `path.txt`); `--dry-run -v` lists every candidate.
* **What becomes world-readable:** the two wallpaper copies and the palette values, nothing else.
  Wallpapers are copied, not linked, so no path into your home is exposed.

## Behaviour notes

* The clock is vector-drawn (no font needed on the system); digits morph into each other when the
  time changes. The 4's counter is narrower than the stroke, so a small window is drawn on top of it
  (`HOLE_RADIUS` / `HOLE_ROUND` in `Glyphs.js`). The stroke width, outline and overlap are constants at the top of `Glyphs.js` and in
  `PixelClock.qml`. The date is in the system font; `font_family` in `sync.conf` can set one.
* The profile shape never stops morphing (it rests `holdMs` = 900 ms between shapes, in `MorphShape.qml`, so the screen is idle part of the time). The avatar comes from SDDM's own user model; if there is no
  readable picture, the initial is shown (see Troubleshooting).
* One account / one session: the selector is shown as a plain row. Several: it expands in place;
  keyboard: Tab to move, Enter/Space/arrows to open and choose, Esc to close.
* An account that does not need a password can log in with an empty field; otherwise an empty
  Enter shakes the field and asks for the password.
* The password is held only in SDDM's masked text input, handed to `sddm.login()` and cleared. It is
  never logged or stored. The dots are drawn from the input's length only.
* Animations are transform/opacity driven except the profile morph (a 96-point polygon per frame)
  and the digit morph (only for ~0.8 s once a minute). The clock wakes once a minute, not every second.

## Troubleshooting

* **SDDM's own error page ("The current theme cannot be loaded ...").** That is what 0.1 showed on a
  Qt 5 greeter (`Library import requires a version`). Reinstall 0.2 (`bash ./install.sh`). Even if a
  future error appears, the theme itself falls back to the emergency login described above.
* **Black or broken login screen.** Switch to a text console (Ctrl+Alt+F3), log in, then
  `sudo rm /etc/sddm.conf.d/zz-pixel-bubble.conf && sudo systemctl restart sddm`.
* **Installed but SDDM still shows another theme.** Another config file sets `[Theme] Current=` and is
  read after ours (`/etc/sddm.conf`, or a drop-in whose name sorts after `zz-pixel-bubble.conf`).
  `install.sh` names the file and line. Fix it yourself, or `bash ./install.sh --take-over`, which
  changes only that one `Current=` line in place (no backup is made, as requested).
* **`install.sh` refused to activate (QML errors).** It loads the theme once in offscreen test mode
  and shows the errors. After you have looked at them: `bash ./install.sh --no-smoke-test`.
* **Grey colours / no wallpaper in preview.** Run `~/.local/bin/sddm-pixel-bubble-sync --dry-run`; it
  says exactly what it found or could not find. Then `sync.conf`. Note that the preview reads
  `/var/lib/sddm-pixel-bubble/theme.conf.user`; if colours show there but not at the real login, check
  that `/usr/share/sddm/themes/pixel-bubble/theme.conf.user` still points at it.
* **Preview does not open.** It needs a display: run it from a terminal inside your session. On Niri
  install `qt6-wayland` (or `qt5-wayland` for the Qt 5 greeter); Niri has no built-in XWayland. The script
  prints what is missing. With both greeters installed it uses the Qt 6 one; `--qt5` / `--qt6` choose.
* **Niri or Hyprland missing from the session selector.** The selector lists what SDDM finds in
  `/usr/share/wayland-sessions` and `/usr/share/xsessions`; a compositor without a `.desktop` file
  there is not listed (by design).
* **Wallpaper does not show.** Two different causes, and the logs tell them apart:
  1. *Nothing was published.* Run `~/.local/bin/sddm-pixel-bubble-sync --dry-run`. A line like
     `Hyprland : NOT RESOLVED - <reason>` says why (wallpaper set by a script, a video, a folder, a
     path that does not exist, a format Qt cannot read). Tell it explicitly in
     `~/.config/sddm-pixel-bubble/sync.conf`, e.g. `wallpaper_hyprland = ~/Pictures/x.png` or
     `wallpaper_hyprland_from_file = <file whose first line is the path>`, then run it again without
     `--dry-run`. Run it from a terminal inside the session so it can also ask the running wallpaper tool.
  2. *Published but not loaded.* The terminal of `bash ./preview.sh` (or `journalctl -b -u sddm | grep
     pixel-bubble`) shows `wallpaper hyprland loaded` or `wallpaper hyprland could not be loaded from ...`.
     WebP/AVIF need Qt image plugins (`qt6-imageformats`, or `qt5-imageformats`); PNG/JPEG always work.
* **Avatar shows the initial instead of the photo.** The log line `avatar picture loaded` / `could not be
  loaded from <path>` says which: the picture must exist at the path SDDM's user model reports
  (`/usr/share/sddm/faces/<user>.face.icon`, or a `~/.face.icon` the `sddm` user can read, which a
  private home directory prevents). `avatar mask shader failed` means the greeter renders in software.
* **Weak hardware.** There is no blur and no shader other than the avatar mask. If it is still slow,
  the profile morph is the one continuous animation (`MorphShape.qml`, `running`).
* Logs: `journalctl -b -u sddm` (the theme logs one line on start saying whether palette and
  wallpapers were published).

## What was tested, and what was not

I wrote this in a sandbox without SDDM, Qt, Niri, Hyprland or Arch. 0.1 was never loaded in SDDM, and the
first load on a real machine failed (see above), so treat everything marked "Not run" accordingly.

| | Status |
|---|---|
| Digit shapes and avatar-shape morphs (`Glyphs.js`, `MorphShapes.js`) | **Run** under Node and rendered to images; legible, no NaN |
| Sync helper: palette formats, wallpaper detection, publish/idempotency/cleanup | **Run**: `python3 tests/test_sync.py`, 35 tests on **synthetic** fixture configs (not your real files), including the derived opposite scheme |
| Scheme completion and contrast repair (`finalize_scheme` in the helper) | **Run**: black-on-dark palette repaired, missing roles filled with the right tones, good palettes left alone, published file checked for contrast |
| Lint for `on<Capital>` property names (the black-text cause) | **Run**: `tests/check_qml.py`, mutation-tested. That the black text is really gone is **not run** (needs a real greeter) |
| Circular day/night reveal, start-up sequence, clock jiggle, toolbar/power menu, segmented lists, filled field, loading indicator | **Not run** (QML only; needs a real Qt engine) |
| Bubble digits, new look | **Run** under Node and rendered to an image (compared with your Pixel screenshot); the QML that draws them is **not run** |
| `install.sh`, `preview.sh` | **Run** against stub `pacman`/`ldd`/greeters in temporary directories as root with a throwaway user: Qt 6-only, Qt 5-only and both greeters; install, rerun, upgrade from the 0.1 layout, dry-run, config precedence conflicts, `--take-over`, refusing to activate when no variant loads / Main.qml fails / a crash / a runtime QML error occurs, preview backend and greeter selection, `--dev` cleanup. **Not run** on a real Arch system, and the stub greeters only imitate what the real ones log |
| QML structure, both variants | **Static checks only**: `python3 tests/check_qml.py` (delimiters, import versions per variant, type names, `theme.*`/`root.*` members, properties set on components, JS import paths, `v5` identical to what `make_v5.py` generates). Mutation-tested. **Not parsed by Qt**, `qmllint` not run |
| The theme actually loads and renders (Qt 6 greeter) | **Not run** |
| The theme actually loads and renders (Qt 5 greeter) | **Not run**; the Qt 5 variant is generated and uses only Qt 5.15 features as far as I know, but it has never met a real Qt 5 engine |
| Variant fallback via `Loader` error status | **Not run**; relies on documented `Loader` behaviour |
| Shape-morphing password dots, animations, spring feel, MSAA edges, avatar mask (both variants, incl. the new shader mask) | **Not run** |
| Real authentication, wrong-password feedback, session actually launched, wallpaper per real session | **Not run** (needs a real login) |
| Wallpaper/palette detection against your real End-4/Caelestia/Niri/Hyprland files | **Not run**; use `sddm-pixel-bubble-sync --dry-run` |
| SDDM applying `theme.conf.user` through the symlink | **Not run**; confirmed if colours/wallpapers show in the preview |

First thing to do on your machine: `bash ./preview.sh --dev` and look for `pixel-bubble: loaded variant`
in the terminal.

## Layout of this folder

```
install.sh  preview.sh  README.md
theme/   Main.qml (loader + emergency login)  Glyphs.js  MorphShapes.js  theme.conf  metadata.desktop
         v6/  Main.qml Theme.qml Background.qml PixelClock.qml BubbleDigit.qml BubbleDot.qml LoginPanel.qml
              ProfileAvatar.qml MorphShape.qml AvatarMasked.qml PasswordField.qml Selector.qml
              SwapText.qml Icon.qml SegmentRect.qml ToolbarButton.qml PowerMenu.qml AvatarDisk.qml ThemeReveal.qml   (edit these)
         v5/  the same files for the Qt 5 greeter                 (generated, do not edit)
sync/    sddm-pixel-bubble-sync  sync.conf.example
tools/   make_v5.py             (regenerates theme/v5 from theme/v6)
tests/   test_sync.py  check_qml.py
```

Icons are 24×24 Material icon outlines (Apache-2.0) embedded as path data.

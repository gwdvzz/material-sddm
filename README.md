# Pixel Bubble

### A Material 3 Expressive SDDM Theme

A Pixel-inspired login screen with an expressive bubble clock, animated profile, dynamic wallpaper colors, and a Material 3 Expressive interface.

</div>

---

## Screenshots

### Light Mode

<p align="center">
  <img src="images/image1.png" alt="Pixel Bubble - Light Mode" width="100%">
</p>

### Dark Mode

<p align="center">
  <img src="images/image2.png" alt="Pixel Bubble - Dark Mode" width="100%">
</p>

---

## Features

- Material 3 Expressive-inspired design
- Large animated Pixel-style bubble clock
- Dynamic colors from your existing Matugen palette
- Wallpaper synchronization for supported desktop environments
- Light and dark appearance with animated switching
- Animated profile avatar and password input
- User and session selection
- Qt 5 and Qt 6 greeter support
- Automatic QML variant detection
- Emergency login fallback if the theme fails to load
- Preview the theme without logging out

## Installation

### Quick Install

Install the latest version directly from GitHub:

```bash
curl -fsSL https://raw.githubusercontent.com/gwdvzz/material-sddm/main/install-online.sh | bashct Object]`** under the clock was my bug (`Qt.locale().toString()` is not a date formatter in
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

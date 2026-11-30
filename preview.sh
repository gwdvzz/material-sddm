#!/usr/bin/env bash
#
# preview.sh - preview the Pixel Bubble theme from inside your running desktop session.
#
# It starts SDDM's greeter in TEST MODE as a normal window:
#     sddm-greeter-qt6 --test-mode --theme <theme dir>
# SDDM itself is not touched, your session keeps running, nothing needs a logout.
#
# Usage:  bash ./preview.sh            preview the installed theme
#         bash ./preview.sh --qt5      use the Qt 5 greeter  (only if both greeters are installed)
#         bash ./preview.sh --qt6      use the Qt 6 greeter  (only if both greeters are installed)
#         bash ./preview.sh --dev      preview the theme straight from this project folder
#                                      (nothing is installed; wallpapers/palette are published to a
#                                      temporary folder that is deleted again afterwards)
#         bash ./preview.sh --stop     close any preview window you started
#
# PREVIEW IS NOT A REAL LOGIN. Layout, colours, wallpapers, animations and the user/session lists
# are real; but test mode has no connection to the SDDM daemon, so logging in, shutting down and
# rebooting do nothing there. Authentication and session start can only be tested by a real login.

set -Eeuo pipefail

THEME_ID="pixel-bubble"
SRC_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
THEMES_DIR="${SDDM_THEMES_DIR:-/usr/share/sddm/themes}"
STATE_DIR="${PIXEL_BUBBLE_STATE_DIR:-/var/lib/sddm-pixel-bubble}"

MODE="installed"
WANT_QT=""

die() { printf 'error: %s\n' "$*" >&2; exit 1; }
usage() { sed -n '2,/^$/p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0; }

while (( $# )); do
    case "$1" in
        --dev) MODE="dev" ;;
        --stop) MODE="stop" ;;
        --qt5) WANT_QT=5 ;;
        --qt6) WANT_QT=6 ;;
        -h|--help) usage ;;
        *) die "unknown option: $1 (see --help)" ;;
    esac
    shift
done

if [[ "$MODE" == "stop" ]]; then
    # Only this user's test-mode greeters: the real login greeter runs as the sddm user and has no --test-mode.
    if pgrep -u "$(id -u)" -f 'sddm-greeter.* --test-mode' >/dev/null 2>&1; then
        pkill -u "$(id -u)" -f 'sddm-greeter.* --test-mode'
        echo "closed the preview."
    else
        echo "no preview is running."
    fi
    exit 0
fi

# ---- greeter -------------------------------------------------------------------------------
# SDDM may have a Qt 5 greeter (sddm-greeter), a Qt 6 greeter (sddm-greeter-qt6) or both. The theme
# works with either; the preview uses the Qt 6 one if both exist, unless --qt5/--qt6 says otherwise.
declare -A GREETER_PATH=()
for cand in sddm-greeter-qt6 sddm-greeter; do
    path="$(command -v "$cand" 2>/dev/null || true)"
    [[ -n "$path" ]] || continue
    qtlib="$(ldd "$path" 2>/dev/null | grep -oE 'libQt[56]Core' | head -n1 || true)"
    case "$qtlib" in
        libQt6Core) GREETER_PATH[6]="$path" ;;
        libQt5Core) GREETER_PATH[5]="$path" ;;
        *) if [[ "$cand" == *qt6 ]]; then GREETER_PATH[6]="$path"; else GREETER_PATH[5]="$path"; fi ;;
    esac
done
(( ${#GREETER_PATH[@]} )) || die "no SDDM greeter found (sddm-greeter-qt6 / sddm-greeter). Install SDDM:  sudo pacman -S sddm"
if [[ -n "$WANT_QT" ]]; then
    [[ -n "${GREETER_PATH[$WANT_QT]:-}" ]] || die "no Qt $WANT_QT greeter is installed (found: ${!GREETER_PATH[*]})."
    QT_MAJOR="$WANT_QT"
elif [[ -n "${GREETER_PATH[6]:-}" ]]; then
    QT_MAJOR=6
else
    QT_MAJOR=5
fi
GREETER="${GREETER_PATH[$QT_MAJOR]}"

# ---- display backend -------------------------------------------------------------------------
plugin_dir=""
if [[ "$QT_MAJOR" == 6 ]]; then
    command -v qtpaths6 >/dev/null 2>&1 && plugin_dir="$(qtpaths6 --query QT_INSTALL_PLUGINS 2>/dev/null || true)"
    [[ -n "$plugin_dir" && -d "$plugin_dir" ]] || plugin_dir="/usr/lib/qt6/plugins"
    wayland_pkg="qt6-wayland"; base_pkg="qt6-base"
else
    for tool in qtpaths qmake-qt5 qmake; do
        if command -v "$tool" >/dev/null 2>&1; then
            if [[ "$tool" == qtpaths ]]; then plugin_dir="$(qtpaths --query QT_INSTALL_PLUGINS 2>/dev/null || true)"
            else plugin_dir="$("$tool" -query QT_INSTALL_PLUGINS 2>/dev/null || true)"; fi
            [[ -d "$plugin_dir" ]] && break
        fi
    done
    [[ -n "$plugin_dir" && -d "$plugin_dir" ]] || plugin_dir="/usr/lib/qt/plugins"
    wayland_pkg="qt5-wayland"; base_pkg="qt5-base"
fi

have_plugin() { compgen -G "$plugin_dir/platforms/$1" >/dev/null; }

PLATFORM=""
if [[ -n "${WAYLAND_DISPLAY:-}" ]] && have_plugin 'libqwayland*.so'; then
    PLATFORM="wayland"
elif [[ -n "${DISPLAY:-}" ]] && have_plugin 'libqxcb.so'; then
    PLATFORM="xcb"
    if [[ -n "${WAYLAND_DISPLAY:-}" ]]; then
        echo "note: Qt's Wayland plugin is not installed, so the preview runs through XWayland." >&2
        echo "      (install it for a native window:  sudo pacman -S $wayland_pkg)" >&2
    fi
fi
if [[ -z "$PLATFORM" ]]; then
    if [[ -n "${WAYLAND_DISPLAY:-}" ]]; then
        die "Wayland session found, but Qt's Wayland plugin is missing and there is no usable X11 display.
       Install it with:  sudo pacman -S $wayland_pkg"
    elif [[ -n "${DISPLAY:-}" ]]; then
        die "X11 display found, but Qt's xcb plugin is missing from $plugin_dir/platforms.
       Install it with:  sudo pacman -S $base_pkg"
    else
        die "no display found (neither WAYLAND_DISPLAY nor DISPLAY is set).
       Run this from a terminal inside your Niri/Hyprland session; the preview cannot open from a bare TTY or over plain SSH."
    fi
fi

# ---- theme ---------------------------------------------------------------------------------------
TMP=""
cleanup() { [[ -z "$TMP" ]] || rm -rf "$TMP"; }
trap cleanup EXIT

if [[ "$MODE" == "dev" ]]; then
    [[ -f "$SRC_DIR/theme/Main.qml" ]] || die "theme source not found in $SRC_DIR/theme"
    TMP="$(mktemp -d)"
    mkdir -p "$TMP/theme" "$TMP/state/wallpapers"
    cp -r "$SRC_DIR"/theme/. "$TMP/theme/"
    echo "Publishing your palette and wallpapers to a temporary folder for the preview ..."
    if command -v python3 >/dev/null 2>&1; then
        python3 "$SRC_DIR/sync/sddm-pixel-bubble-sync" --state-dir "$TMP/state" || true
    else
        echo "warning: python3 not found; previewing without palette and wallpapers." >&2
    fi
    ln -sfn "$TMP/state/theme.conf.user" "$TMP/theme/theme.conf.user"
    THEME_DIR="$TMP/theme"
else
    THEME_DIR="$THEMES_DIR/$THEME_ID"
    [[ -f "$THEME_DIR/Main.qml" ]] || die "the theme is not installed in $THEME_DIR.
       Run  bash $SRC_DIR/install.sh   first, or preview straight from the project with  --dev."
    if [[ ! -s "$STATE_DIR/theme.conf.user" ]]; then
        echo "warning: $STATE_DIR/theme.conf.user does not exist yet, so the preview has no palette or wallpapers." >&2
        echo "         Run  ~/.local/bin/sddm-pixel-bubble-sync" >&2
    fi
fi

cat <<EOF

 PREVIEW (SDDM test mode) - this is not a real login.
   greeter : $GREETER (Qt $QT_MAJOR)
   theme   : $THEME_DIR
   display : $PLATFORM
   Login, shutdown and reboot do nothing in this mode. Pressing Enter will show the busy state and
   then a notice after about 20 s, because nothing answers.
   Watch this terminal: the theme prints "pixel-bubble: loaded variant ..." when it starts (and a
   warning if it could not load, in which case you get a plain emergency login screen).
   Close it with: the window's close button, Ctrl+C in this terminal, or  bash $SRC_DIR/preview.sh --stop

EOF

rc=0
QT_QPA_PLATFORM="$PLATFORM" "$GREETER" --test-mode --theme "$THEME_DIR" || rc=$?
if (( rc != 0 && rc != 130 && rc != 143 )); then
    echo "the greeter exited with status $rc" >&2
fi
exit 0

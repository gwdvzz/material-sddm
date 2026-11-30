#!/usr/bin/env bash
#
# install.sh - install the Pixel Bubble SDDM theme for your NEXT login.
#
# What it does
#   1. checks the system (Arch, SDDM, which Qt the greeter(s) use, the Qt Quick modules needed)
#   2. installs the theme to /usr/share/sddm/themes/pixel-bubble
#   3. creates /var/lib/sddm-pixel-bubble (owned by you, world-readable) where the
#      greeter finds your wallpapers and Matugen palette
#   4. installs the sync helper to ~/.local/bin and runs it once, plus a systemd USER path unit
#      that runs it again whenever your wallpaper or palette files change (inotify, no polling)
#   5. loads the theme once per greeter in SDDM test mode (offscreen) to catch QML errors
#   6. activates it with a drop-in: /etc/sddm.conf.d/zz-pixel-bubble.conf
#
# What it never does
#   - restart or stop SDDM, end your session, log you out or reboot
#   - edit sddm.conf or any other SDDM / desktop configuration (see --take-over)
#   - create backup files (.bak, .old, .orig, backup directories, snapshots)
#
# Usage:  bash ./install.sh [--dry-run] [--no-sync] [--no-autosync] [--no-smoke-test] [--take-over] [--user NAME]
#
# Run it as your normal user (sudo is used only for the few steps that need root).

set -Eeuo pipefail

THEME_ID="pixel-bubble"
SRC_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

# Locations. The environment overrides exist for packaging and for testing the script itself.
THEMES_DIR="${SDDM_THEMES_DIR:-/usr/share/sddm/themes}"
CONF_DIR="${SDDM_CONF_DIR:-/etc/sddm.conf.d}"
ETC_CONF="${SDDM_ETC_CONF:-/etc/sddm.conf}"
STATE_DIR="${PIXEL_BUBBLE_STATE_DIR:-/var/lib/sddm-pixel-bubble}"
OS_RELEASE_FILE="${OS_RELEASE_FILE:-/etc/os-release}"
DROPIN_NAME="zz-pixel-bubble.conf"   # sorts after typical distro/KDE drop-ins so ours wins

DRY_RUN=0
DO_SYNC=1
DO_AUTOSYNC=1
AUTOSYNC_ON=0
DO_SMOKE=1
TAKE_OVER=0
TARGET_USER=""
WARNINGS=0
ACTIVATE=1
OVERRIDDEN=0

if [[ -t 1 ]]; then
    C_OK=$'\e[32m'; C_WARN=$'\e[33m'; C_ERR=$'\e[31m'; C_DIM=$'\e[2m'; C_OFF=$'\e[0m'
else
    C_OK=""; C_WARN=""; C_ERR=""; C_DIM=""; C_OFF=""
fi

step() { printf '\n%s\n' "== $*"; }
ok()   { printf '  %s[ok]%s   %s\n' "$C_OK" "$C_OFF" "$*"; }
info() { printf '  %s\n' "$*"; }
# result of an action: "[ok]" normally, "[plan]" in a dry run (nothing was actually done)
did()  { if (( DRY_RUN )); then printf '  %s[plan]%s %s\n' "$C_DIM" "$C_OFF" "$*"; else ok "$*"; fi; }
warn() { printf '  %s[warn]%s %s\n' "$C_WARN" "$C_OFF" "$*" >&2; WARNINGS=$((WARNINGS + 1)); }
err()  { printf '  %s[error]%s %s\n' "$C_ERR" "$C_OFF" "$*" >&2; }
die()  { err "$*"; exit 1; }

trap 'err "unexpected failure at line $LINENO (exit status $?). Nothing was restarted or stopped."' ERR

usage() {
    sed -n '2,/^$/p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
    exit 0
}

# ------------------------------------------------------------------ privilege helpers

as_root() {
    if (( DRY_RUN )); then
        printf '  %s[dry-run]%s (root) %s\n' "$C_DIM" "$C_OFF" "$*"
    elif [[ $EUID -eq 0 ]]; then
        "$@"
    else
        sudo "$@"
    fi
}

as_user() {
    if (( DRY_RUN )); then
        printf '  %s[dry-run]%s (%s) %s\n' "$C_DIM" "$C_OFF" "$TARGET_USER" "$*"
    elif [[ $EUID -eq 0 ]]; then
        runuser -u "$TARGET_USER" -- "$@"
    else
        "$@"
    fi
}

# ------------------------------------------------------------------------- checks

# Finds every SDDM greeter executable and which Qt it is built on. SDDM decides which one runs
# a theme, so the theme must work with each greeter that is installed (it ships a Qt 5 and a
# Qt 6 variant and picks the matching one at runtime).
detect_greeters() {
    GREETERS=()
    local cand path qtlib major
    for cand in sddm-greeter-qt6 sddm-greeter; do
        path="$(command -v "$cand" 2>/dev/null || true)"
        [[ -n "$path" ]] || continue
        qtlib="$(ldd "$path" 2>/dev/null | grep -oE 'libQt[56]Core' | head -n1 || true)"
        case "$qtlib" in
            libQt6Core) major=6 ;;
            libQt5Core) major=5 ;;
            *)
                if [[ "$cand" == *qt6 ]]; then major=6; else major=5; fi
                warn "could not tell which Qt $path uses (ldd gave no answer); guessing Qt $major from its name."
                ;;
        esac
        GREETERS+=("$path|$major")
        ok "greeter: $path (Qt $major)"
    done
    (( ${#GREETERS[@]} )) || die "no SDDM greeter executable found (looked for sddm-greeter-qt6 and sddm-greeter). Is the sddm package complete?"
}

# Checks the Qt Quick modules one greeter generation needs. Returns 1 if a hard requirement is missing.
check_qt_modules() {
    local major="$1" qmldir="" tool pkg hard=() soft=() missing=() mod ver
    if [[ "$major" == 6 ]]; then
        for tool in qtpaths6 qmake6; do
            if command -v "$tool" >/dev/null 2>&1; then
                if [[ "$tool" == qtpaths6 ]]; then qmldir="$(qtpaths6 --query QT_INSTALL_QML 2>/dev/null || true)"; else qmldir="$(qmake6 -query QT_INSTALL_QML 2>/dev/null || true)"; fi
                [[ -n "$qmldir" ]] && break
            fi
        done
        [[ -n "$qmldir" && -d "$qmldir" ]] || qmldir="/usr/lib/qt6/qml"
        hard=(QtQuick/qmldir QtQuick/Shapes/qmldir)
        soft=(QtQuick/Effects/qmldir)
        pkg="qt6-declarative"
    else
        for tool in qtpaths qmake-qt5 qmake; do
            if command -v "$tool" >/dev/null 2>&1; then
                if [[ "$tool" == qtpaths ]]; then qmldir="$(qtpaths --query QT_INSTALL_QML 2>/dev/null || true)"; else qmldir="$("$tool" -query QT_INSTALL_QML 2>/dev/null || true)"; fi
                [[ -d "$qmldir" ]] && break
            fi
        done
        [[ -n "$qmldir" && -d "$qmldir" ]] || qmldir="/usr/lib/qt/qml"
        hard=(QtQuick.2/qmldir QtQuick/Shapes/qmldir)
        soft=()                                  # the Qt 5 variant needs nothing beyond qt5-declarative
        pkg="qt5-declarative"
    fi
    for mod in "${hard[@]}"; do
        [[ -f "$qmldir/$mod" ]] || missing+=("${mod%/qmldir}")
    done
    if (( ${#missing[@]} )); then
        err "Qt $major greeter: missing Qt Quick modules in $qmldir: ${missing[*]}"
        info "      install them with:  sudo pacman -S --needed $pkg"
        return 1
    fi
    ver="$(pacman -Q "$pkg" 2>/dev/null | awk '{print $2}' || true)"
    if [[ -n "$ver" ]]; then
        if [[ "$major" == 6 && "$(vercmp "$ver" 6.5.0)" -lt 0 ]]; then
            err "$pkg $ver is too old for the Qt 6 variant (Qt 6.5+ needed)."
            return 1
        fi
        if [[ "$major" == 5 && "$(vercmp "$ver" 5.15.0)" -lt 0 ]]; then
            err "$pkg $ver is too old for the Qt 5 variant (Qt 5.15 needed)."
            return 1
        fi
    fi
    ok "Qt $major modules present in $qmldir${ver:+ ($pkg $ver)}"
    missing=()
    for mod in "${soft[@]}"; do
        [[ -f "$qmldir/$mod" ]] || missing+=("${mod%/qmldir}")
    done
    if (( ${#missing[@]} )); then
        warn "Qt $major: ${missing[*]} not found; the avatar photo will fall back to the user's initial (sudo pacman -S --needed $pkg)."
    fi
    return 0
}

check_qt_modules_all() {
    local entry major usable=0 seen=" "
    for entry in "${GREETERS[@]}"; do
        major="${entry##*|}"
        [[ "$seen" == *" $major "* ]] && continue
        seen+="$major "
        if check_qt_modules "$major"; then usable=1; fi
    done
    (( usable )) || die "none of the installed greeters has the Qt Quick modules the theme needs (see above)."
}

check_platform() {
    step "Checking the system"

    if [[ $EUID -eq 0 ]]; then
        if [[ -z "$TARGET_USER" ]]; then
            TARGET_USER="${SUDO_USER:-}"
        fi
        [[ -n "$TARGET_USER" && "$TARGET_USER" != root ]] \
            || die "running as root without a regular user to set up. Run this as your normal user, or pass --user NAME."
    else
        [[ -z "$TARGET_USER" ]] || [[ "$TARGET_USER" == "$(id -un)" ]] \
            || die "--user can only name another user when running as root."
        TARGET_USER="$(id -un)"
        command -v sudo >/dev/null 2>&1 || die "sudo is required (to write to $THEMES_DIR and $CONF_DIR)."
    fi
    id "$TARGET_USER" >/dev/null 2>&1 || die "user '$TARGET_USER' does not exist."
    TARGET_GROUP="$(id -gn "$TARGET_USER")"
    TARGET_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"
    [[ -d "$TARGET_HOME" ]] || die "home directory of $TARGET_USER ($TARGET_HOME) not found."
    ok "installing for user: $TARGET_USER (home: $TARGET_HOME)"

    if ! grep -qiE '^(ID|ID_LIKE)=.*arch' "$OS_RELEASE_FILE" 2>/dev/null; then
        die "this installer targets Arch Linux (and derivatives); $OS_RELEASE_FILE does not look like Arch."
    fi
    command -v pacman >/dev/null 2>&1 || die "pacman not found."
    ok "Arch-based system"

    if ! pacman -Q sddm >/dev/null 2>&1; then
        die "SDDM is not installed.  Install it with:  sudo pacman -S sddm"
    fi
    SDDM_VERSION="$(pacman -Q sddm | awk '{print $2}')"
    ok "SDDM $SDDM_VERSION"

    detect_greeters
    check_qt_modules_all

    command -v python3 >/dev/null 2>&1 || die "python3 is required for the sync helper.  Install it with:  sudo pacman -S python"
    ok "python3 $(python3 -c 'import sys; print("%d.%d.%d" % sys.version_info[:3])')"

    [[ -d "$THEMES_DIR" ]] || die "SDDM themes directory $THEMES_DIR does not exist."

    local f
    for f in Main.qml metadata.desktop theme.conf; do
        [[ -f "$SRC_DIR/theme/$f" ]] || die "theme source incomplete: $SRC_DIR/theme/$f not found. Run install.sh from the project directory."
    done
    [[ -f "$SRC_DIR/sync/sddm-pixel-bubble-sync" ]] || die "sync helper source missing: $SRC_DIR/sync/sddm-pixel-bubble-sync"

    if command -v systemctl >/dev/null 2>&1 && ! systemctl is-enabled sddm.service >/dev/null 2>&1; then
        warn "sddm.service is not enabled, so SDDM will not start at boot. (Not changed by this script.)"
    fi
}

report_sessions() {
    step "Installed sessions"
    local found_niri=0 found_hypr=0 f name
    for f in /usr/share/wayland-sessions/*.desktop /usr/share/xsessions/*.desktop; do
        [[ -f "$f" ]] || continue
        name="$(grep -m1 '^Name=' "$f" | cut -d= -f2-)"
        info "${name:-?}  ($f)"
        case "${f,,}" in
            *niri*) found_niri=1 ;;
            *hyprland*) found_hypr=1 ;;
        esac
    done
    (( found_niri )) || warn "no Niri session file found; Niri will not appear in the selector until it is installed."
    (( found_hypr )) || warn "no Hyprland session file found; Hyprland will not appear in the selector until it is installed."
}

# ------------------------------------------------------------------------ install

install_theme() {
    step "Installing the theme"
    local target="$THEMES_DIR/$THEME_ID" rel
    THEME_TARGET="$target"
    [[ "$target" == */"$THEME_ID" ]] || die "refusing to touch unexpected theme path: $target"

    as_root install -d -m 0755 "$target"
    # Replace a previous install of THIS theme (including the layout of older versions),
    # but leave the generated-config link alone.
    if [[ -d "$target" ]]; then
        as_root find "$target" -mindepth 1 -maxdepth 1 ! -name theme.conf.user -exec rm -rf -- {} +
    fi
    while IFS= read -r rel; do
        as_root install -D -m 0644 "$SRC_DIR/theme/$rel" "$target/$rel"
    done < <(cd "$SRC_DIR/theme" && find . -type f | sed 's|^\./||' | LC_ALL=C sort)
    # metadata.desktop says QTVersion=6, which newer SDDM uses to pick the greeter. If only a Qt 5
    # greeter is installed, say 5 so SDDM is never pointed at a greeter that does not exist.
    local entry has6=0
    for entry in "${GREETERS[@]}"; do
        [[ "${entry##*|}" == 6 ]] && has6=1
    done
    if (( ! has6 )); then
        as_root sed -i 's/^QTVersion=6$/QTVersion=5/' "$target/metadata.desktop"
        did "metadata.desktop: QTVersion=5 (only a Qt 5 greeter is installed)"
    fi
    as_root ln -sfn "$STATE_DIR/theme.conf.user" "$target/theme.conf.user"
    did "theme files -> $target (Main.qml, v6/, v5/)"
    did "theme.conf.user -> $STATE_DIR/theme.conf.user (generated by the sync helper)"
}

install_state_dir() {
    step "Creating the greeter-readable data directory"
    as_root install -d -m 0755 -o "$TARGET_USER" -g "$TARGET_GROUP" "$STATE_DIR" "$STATE_DIR/wallpapers"
    did "$STATE_DIR (owner $TARGET_USER, readable by the sddm user)"
}

install_helper() {
    step "Installing the sync helper"
    HELPER="$TARGET_HOME/.local/bin/sddm-pixel-bubble-sync"
    as_user install -D -m 0755 "$SRC_DIR/sync/sddm-pixel-bubble-sync" "$HELPER"
    did "$HELPER"

    local conf="$TARGET_HOME/.config/sddm-pixel-bubble/sync.conf"
    if [[ -e "$conf" ]]; then
        ok "keeping your existing $conf"
    else
        as_user install -D -m 0644 "$SRC_DIR/sync/sync.conf.example" "$conf"
        did "example settings -> $conf (every option is commented out)"
    fi
    case ":$PATH:" in
        *":$TARGET_HOME/.local/bin:"*) ;;
        *) info "note: $TARGET_HOME/.local/bin is not in your PATH; call the helper by its full path." ;;
    esac
}

# A systemd USER path unit (inotify) that re-runs the helper when the wallpaper or palette files
# change, so the login screen follows the wallpaper without you remembering to run anything.
install_autosync() {
    step "Keeping the login screen in step with your wallpaper"
    if (( ! DO_AUTOSYNC )); then
        info "skipped (--no-autosync). Run $HELPER after changing wallpaper or palette."
        return
    fi
    local unit_dir="$TARGET_HOME/.config/systemd/user" uid
    as_user install -D -m 0644 "$SRC_DIR/sync/systemd/sddm-pixel-bubble-sync.service" "$unit_dir/sddm-pixel-bubble-sync.service"
    as_user install -D -m 0644 "$SRC_DIR/sync/systemd/sddm-pixel-bubble-sync.path" "$unit_dir/sddm-pixel-bubble-sync.path"
    did "units installed in $unit_dir"
    if ! command -v systemctl >/dev/null 2>&1; then
        warn "systemctl not found; the units are installed but not enabled. Run the helper by hand after changing wallpaper or palette."
        return
    fi
    uid="$(id -u "$TARGET_USER" 2>/dev/null || id -u)"
    if as_user env "XDG_RUNTIME_DIR=/run/user/$uid" systemctl --user daemon-reload \
        && as_user env "XDG_RUNTIME_DIR=/run/user/$uid" systemctl --user enable --now sddm-pixel-bubble-sync.path; then
        AUTOSYNC_ON=1
        did "watching your wallpaper and palette files (systemd user unit sddm-pixel-bubble-sync.path)"
    else
        warn "could not enable the user unit (no running user session?). Later:  systemctl --user enable --now sddm-pixel-bubble-sync.path"
    fi
}

run_sync() {
    step "Publishing your Matugen palette and wallpapers"
    if (( ! DO_SYNC )); then
        info "skipped (--no-sync). Run later:  $HELPER"
        return
    fi
    local args=(--state-dir "$STATE_DIR")
    if [[ $EUID -eq 0 ]]; then
        args+=(--home "$TARGET_HOME")
    fi
    (( DRY_RUN )) && args+=(--dry-run)
    local rc=0
    as_user "$HELPER" "${args[@]}" || rc=$?
    if (( ! DRY_RUN )) && compgen -G "$STATE_DIR/wallpapers/*.webp" >/dev/null; then
        local entry major
        for entry in "${GREETERS[@]}"; do
            major="${entry##*|}"
            if ! pacman -Q "qt${major}-imageformats" >/dev/null 2>&1; then
                warn "a published wallpaper is WebP, and qt${major}-imageformats is not installed, so the Qt $major greeter cannot decode it (the wallpaper would not show).  sudo pacman -S --needed qt${major}-imageformats"
            fi
        done
    fi
    case "$rc" in
        0) did "palette and wallpapers published" ;;
        3) warn "the helper could not resolve everything (details above). The theme still works; unresolved items fall back as described in the README." ;;
        *) warn "the sync helper failed (exit status $rc); the theme will use its neutral fallback until it succeeds." ;;
    esac
}

# Loads the installed theme once per installed greeter in SDDM's test mode (offscreen) and reads
# what the theme logs. The theme logs "pixel-bubble: loaded variant vN/Main.qml" when a variant
# loads and "NO VARIANT COULD BE LOADED" when neither does. A greeter keeps running even when
# the theme fails (it shows an error page), so "still running after 8 s" proves nothing by itself.
smoke_test() {
    step "Loading the theme once per greeter in SDDM test mode (offscreen)"
    if (( ! DO_SMOKE )); then
        info "skipped (--no-smoke-test)"
        return
    fi
    if (( DRY_RUN )); then
        info "[dry-run] QT_QPA_PLATFORM=offscreen timeout 8 <greeter> --test-mode --theme $THEME_TARGET"
        return
    fi
    local entry path major out rc variant errors
    for entry in "${GREETERS[@]}"; do
        path="${entry%|*}"; major="${entry##*|}"
        rc=0
        out="$(QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software timeout 8 "$path" --test-mode --theme "$THEME_TARGET" 2>&1)" || rc=$?
        variant="$(printf '%s\n' "$out" | grep -oE 'pixel-bubble: loaded variant v[0-9]+' | head -n1 | grep -oE 'v[0-9]+' || true)"
        errors=""
        if [[ -n "$variant" ]]; then
            errors="$(printf '%s\n' "$out" | grep -F "/$THEME_ID/$variant/" | grep -Ei 'is not installed|unavailable|cannot |referenceerror|typeerror|syntaxerror|is not a type|no such file|failed' || true)"
        fi
        if printf '%s\n' "$out" | grep -q 'NO VARIANT COULD BE LOADED' || printf '%s\n' "$out" | grep -qi 'theme cannot be loaded'; then
            err "Qt $major greeter ($path): the theme could not be loaded."
            printf '%s\n' "$out" | grep -F "$THEME_ID" | head -n 12 | sed 's/^/         /' >&2
            ACTIVATE=0
        elif (( rc >= 128 && rc != 143 )); then
            err "Qt $major greeter ($path) crashed while loading the theme (exit status $rc)."
            printf '%s\n' "$out" | tail -n 10 | sed 's/^/         /' >&2
            ACTIVATE=0
        elif [[ -n "$errors" ]]; then
            err "Qt $major greeter: variant $variant loaded but logged QML errors:"
            printf '%s\n' "$errors" | head -n 12 | sed 's/^/         /' >&2
            ACTIVATE=0
        elif [[ -n "$variant" ]]; then
            ok "Qt $major greeter: loaded variant $variant without QML errors"
        else
            # Only a positive confirmation counts. Without it the theme may be showing the greeter's
            # error page (this is exactly how a failed import looks), so do not activate.
            err "Qt $major greeter ($path): could not confirm that the theme loaded (no 'loaded variant' line, exit status $rc)."
            printf '%s\n' "$out" | grep -F "$THEME_ID" | head -n 8 | sed 's/^/         /' >&2
            printf '%s\n' "$out" | tail -n 4 | sed 's/^/         /' >&2
            ACTIVATE=0
        fi
    done
    if (( ! ACTIVATE )); then
        warn "NOT activating the theme. It is installed in $THEME_TARGET but SDDM keeps using your current theme."
        info "to activate anyway:  bash ./install.sh --no-smoke-test"
    fi
}

# ------------------------------------------------------------------- activation

# Lists "file:line:value" for [Theme] Current= settings in files SDDM reads AFTER our drop-in.
find_theme_conflicts() {
    local f n after=0
    local -a later=()
    if [[ -d "$CONF_DIR" ]]; then
        # SDDM reads drop-ins in byte order and later files override earlier ones, so sort
        # our own name in with the others and keep only what comes after it.
        while IFS= read -r n; do
            if [[ "$n" == "$DROPIN_NAME" ]]; then
                after=1
                continue
            fi
            if (( after )); then
                later+=("$CONF_DIR/$n")
            fi
        done < <({ find "$CONF_DIR" -maxdepth 1 -type f -name '*.conf' -printf '%f\n'; printf '%s\n' "$DROPIN_NAME"; } | LC_ALL=C sort -u)
    fi
    [[ -f "$ETC_CONF" ]] && later+=("$ETC_CONF")
    for f in "${later[@]}"; do
        awk -v file="$f" '
            /^[[:space:]]*\[/ { sec = tolower($0); gsub(/[[:space:]]/, "", sec); next }
            sec == "[theme]" && /^[[:space:]]*Current[[:space:]]*=/ {
                val = $0; sub(/^[^=]*=[[:space:]]*/, "", val); sub(/[[:space:]]+$/, "", val)
                print file ":" NR ":" val
            }' "$f"
    done
}

activate_theme() {
    step "Activating the theme for the next login"
    if (( ! ACTIVATE )); then
        info "skipped (see above)"
        return
    fi
    local dropin="$CONF_DIR/$DROPIN_NAME" tmp
    tmp="$(mktemp)"
    cat >"$tmp" <<EOF
# Managed by the Pixel Bubble install.sh.
# Delete this file to return to your previous SDDM theme; nothing else depends on it.
[Theme]
Current=$THEME_ID
EOF
    as_root install -d -m 0755 "$CONF_DIR"
    if [[ -f "$dropin" ]] && cmp -s "$tmp" "$dropin"; then
        ok "$dropin already up to date"
    else
        as_root install -m 0644 "$tmp" "$dropin"
        did "wrote $dropin"
    fi
    rm -f "$tmp"

    local conflicts line file lineno value
    conflicts="$(find_theme_conflicts)"
    if [[ -n "$conflicts" ]]; then
        while IFS= read -r line; do
            file="${line%%:*}"; line="${line#*:}"; lineno="${line%%:*}"; value="${line#*:}"
            if [[ "$value" == "$THEME_ID" ]]; then
                continue
            fi
            if (( TAKE_OVER )); then
                as_root sed -i "${lineno}s|^\([[:space:]]*Current[[:space:]]*=\).*|\1$THEME_ID|" "$file"
                did "changed Current=$value to Current=$THEME_ID in $file (line $lineno), as requested by --take-over"
            else
                OVERRIDDEN=1
                warn "$file (line $lineno) sets [Theme] Current=$value and SDDM reads that file after our drop-in, so it WINS."
                info "      The theme is installed but not yet active. Either edit that line yourself, or re-run:"
                info "      bash ./install.sh --take-over     (changes only that one line, no backup is made)"
            fi
        done <<<"$conflicts"
    fi

    local custom
    custom="$(grep -rhE '^[[:space:]]*ThemeDir[[:space:]]*=' "$CONF_DIR" "$ETC_CONF" 2>/dev/null | tail -n1 | cut -d= -f2- | xargs || true)"
    if [[ -n "$custom" && "$custom" != "$THEMES_DIR" ]]; then
        warn "your SDDM config sets ThemeDir=$custom; the theme was installed in $THEMES_DIR, so SDDM will not find it there."
    fi
}

# ---------------------------------------------------------------------- summary

summary() {
    step "Done"
    if (( DRY_RUN )); then
        info "dry run finished; nothing was changed."
    elif (( ACTIVATE && OVERRIDDEN )); then
        warn "Pixel Bubble is installed, but another SDDM config file still selects a different theme (see above)."
    elif (( ACTIVATE )); then
        ok "Pixel Bubble is configured for your next real login."
    else
        warn "Pixel Bubble is installed but NOT activated."
    fi
    cat <<EOF

  SDDM was not restarted and your current session was not touched.

  Preview it now, without logging out:   bash $SRC_DIR/preview.sh
  Close the preview:                     close its window, or press Ctrl+C in the terminal,
                                         or run: bash $SRC_DIR/preview.sh --stop
  Re-publish wallpaper/palette changes:  $TARGET_HOME/.local/bin/sddm-pixel-bubble-sync
  Automatic re-publish:                  $( (( AUTOSYNC_ON )) && echo 'on (systemctl --user disable --now sddm-pixel-bubble-sync.path to stop)' || echo 'off' )
  Undo:                                  sudo rm $CONF_DIR/$DROPIN_NAME
  The preview is SDDM's test mode: layout, colours and animations are real, but the login and
  power actions do not work there. Only a real login tests authentication and session start.
EOF
    if (( WARNINGS )); then
        printf '\n  %d warning(s) above need a look.\n' "$WARNINGS"
    fi
}

main() {
    while (( $# )); do
        case "$1" in
            -n|--dry-run) DRY_RUN=1 ;;
            --no-sync) DO_SYNC=0 ;;
            --no-autosync) DO_AUTOSYNC=0 ;;
            --no-smoke-test) DO_SMOKE=0 ;;
            --take-over) TAKE_OVER=1 ;;
            --user) shift; TARGET_USER="${1:-}"; [[ -n "$TARGET_USER" ]] || die "--user needs a name" ;;
            -h|--help) usage ;;
            *) die "unknown option: $1 (see --help)" ;;
        esac
        shift
    done

    (( DRY_RUN )) && info "DRY RUN: nothing will be changed."
    check_platform
    report_sessions
    if (( ! DRY_RUN )) && [[ $EUID -ne 0 ]]; then
        info "sudo will be asked for once, for the root-only steps."
        sudo -v || die "sudo authentication failed."
    fi
    install_state_dir
    install_theme
    install_helper
    install_autosync
    run_sync
    smoke_test
    activate_theme
    summary
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    main "$@"
fi

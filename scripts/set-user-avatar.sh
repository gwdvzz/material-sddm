#!/usr/bin/env bash
# Pixel Bubble - set per-user SDDM avatars
# SDDM expects PNG files named <username>.face.icon in FacesDir.

set -u

PROGRAM="${0##*/}"
DEFAULT_FACES_DIR="/usr/share/sddm/faces"
FACES_DIR="${PIXEL_BUBBLE_FACES_DIR:-$DEFAULT_FACES_DIR}"
DRY_RUN=0

say()  { printf '%s\n' "$*"; }
info() { printf '\033[1;36m[Pixel Bubble]\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m[OK]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[!]\033[0m %s\n' "$*" >&2; }
fail() { printf '\033[1;31m[Error]\033[0m %s\n' "$*" >&2; }

usage() {
  cat <<USAGE
Usage:
  $PROGRAM [--faces-dir DIR] [--dry-run]
  $PROGRAM --install [--faces-dir DIR] [--dry-run]

Options:
  --install         Copy this script to ~/.local/bin/pixel-bubble-avatar,
                    then launch the installed copy.
  --faces-dir DIR   Use a custom SDDM FacesDir (default: $DEFAULT_FACES_DIR).
  --dry-run         Show the destination without writing any files.
  -h, --help        Show this help.

SDDM avatar images must be PNG files. The installed filename will be:
  USERNAME.face.icon
USAGE
}

# Expand a leading ~/ without evaluating arbitrary shell input.
expand_home() {
  local value="$1"
  case "$value" in
    '~')  printf '%s\n' "$HOME" ;;
    '~/'*) printf '%s/%s\n' "$HOME" "${value:2}" ;;
    *)    printf '%s\n' "$value" ;;
  esac
}

install_for_current_user() {
  local source target_user target_home target_group target_bin
  source="$(realpath -e -- "${BASH_SOURCE[0]}" 2>/dev/null)" || {
    fail "Cannot resolve the script path."
    exit 1
  }

  if (( EUID == 0 )); then
    target_user="${SUDO_USER:-root}"
    if [[ "$target_user" == "root" ]]; then
      target_home="/root"
      target_group="root"
    else
      target_home="$(getent passwd "$target_user" | cut -d: -f6)"
      target_group="$(id -gn "$target_user" 2>/dev/null)"
    fi
  else
    target_user="$USER"
    target_home="$HOME"
    target_group="$(id -gn)"
  fi

  if [[ -z "$target_home" || ! -d "$target_home" || -z "$target_group" ]]; then
    fail "Could not determine the target user's home directory or group."
    exit 1
  fi

  target_bin="$target_home/.local/bin"
  local destination="$target_bin/pixel-bubble-avatar"

  if [[ "$source" == "$destination" ]]; then
    ok "The script is already installed at $destination"
  else
    if (( EUID == 0 )); then
      install -d -o "$target_user" -g "$target_group" -m 0755 -- "$target_bin" || exit 1
      install -o "$target_user" -g "$target_group" -m 0755 -- "$source" "$destination" || exit 1
    else
      mkdir -p -- "$target_bin" || exit 1
      install -m 0755 -- "$source" "$destination" || exit 1
    fi
    ok "Installed command: $destination"
  fi

  # Run as the intended desktop user if install.sh invoked this script as root.
  if (( EUID == 0 )) && [[ "$target_user" != "root" ]]; then
    exec runuser -u "$target_user" -- env HOME="$target_home" USER="$target_user" \
      PIXEL_BUBBLE_FACES_DIR="$FACES_DIR" "$destination" "${REMAINING_ARGS[@]}"
  else
    exec "$destination" "${REMAINING_ARGS[@]}"
  fi
}

REMAINING_ARGS=()
while (($#)); do
  case "$1" in
    --install)
      shift
      # Parse remaining options before installing, then pass them to the new copy.
      REMAINING_ARGS=("$@")
      install_for_current_user
      ;;
    --faces-dir)
      (($# >= 2)) || { fail "--faces-dir requires a directory."; exit 2; }
      FACES_DIR="$2"
      shift 2
      ;;
    --dry-run)
      DRY_RUN=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      fail "Unknown option: $1"
      usage >&2
      exit 2
      ;;
  esac
done

if [[ "$FACES_DIR" != /* ]]; then
  fail "FacesDir must be an absolute path: $FACES_DIR"
  exit 2
fi

if ! command -v getent >/dev/null 2>&1; then
  fail "The getent command is required (provided by glibc on Arch Linux)."
  exit 1
fi
if ! command -v od >/dev/null 2>&1 || ! command -v realpath >/dev/null 2>&1; then
  fail "The coreutils tools 'od' and 'realpath' are required."
  exit 1
fi
if (( EUID != 0 )) && ! command -v sudo >/dev/null 2>&1; then
  fail "sudo is required to write avatar files to the system FacesDir."
  say "Alternatively, run this script as root from a controlled terminal."
  exit 1
fi

# Use the system's configured human-user lower UID boundary when available.
UID_MIN="$(awk '$1 == "UID_MIN" { print $2; exit }' /etc/login.defs 2>/dev/null)"
[[ "$UID_MIN" =~ ^[0-9]+$ ]] || UID_MIN=1000

load_users() {
  USERNAMES=()
  while IFS=: read -r username _ uid _ _ home shell; do
    [[ "$uid" =~ ^[0-9]+$ ]] || continue
    (( uid >= UID_MIN )) || continue
    [[ -n "$home" && "$home" != "/" ]] || continue
    case "$shell" in
      */nologin|*/false) continue ;;
    esac
    USERNAMES+=("$username")
  done < <(getent passwd)
}

confirm() {
  local prompt="$1" answer
  read -r -p "$prompt [y/N] " answer || return 1
  [[ "$answer" =~ ^([yY]|[yY][eE][sS])$ ]]
}

load_users
if ((${#USERNAMES[@]} == 0)); then
  fail "No regular user accounts were found (UID_MIN=$UID_MIN)."
  exit 1
fi

info "Choose a user account. Each account gets its own SDDM profile image."
info "SDDM's default avatar directory: $FACES_DIR"
if (( DRY_RUN )); then
  warn "Dry-run mode: no files will be written."
fi

while true; do
  printf '\n'
  local_index=1
  for username in "${USERNAMES[@]}"; do
    printf '  %2d) %s\n' "$local_index" "$username"
    ((local_index++))
  done
  printf '   0) Exit\n\n'

  read -r -p 'Select user (number or username): ' selection || { say; exit 0; }
  [[ -n "$selection" ]] || continue
  [[ "$selection" == "0" ]] && break

  selected_user=""
  if [[ "$selection" =~ ^[0-9]+$ ]]; then
    if (( selection >= 1 && selection <= ${#USERNAMES[@]} )); then
      selected_user="${USERNAMES[$((selection - 1))]}"
    fi
  else
    for username in "${USERNAMES[@]}"; do
      if [[ "$selection" == "$username" ]]; then
        selected_user="$username"
        break
      fi
    done
  fi

  if [[ -z "$selected_user" ]]; then
    warn "That account is not in the list. Choose a listed number or username."
    continue
  fi

  printf '\n'
  read -r -p "Image path for '$selected_user' (PNG; ~ is supported): " image_input || { say; exit 0; }
  [[ -n "$image_input" ]] || { warn "No image selected."; continue; }

  image_input="$(expand_home "$image_input")"
  image_path="$(realpath -e -- "$image_input" 2>/dev/null)" || {
    warn "File not found: $image_input"
    continue
  }
  if [[ ! -f "$image_path" || ! -r "$image_path" ]]; then
    warn "The selected path is not a readable regular file."
    continue
  fi

  png_signature="$(od -An -tx1 -N8 -- "$image_path" 2>/dev/null | tr -d ' \n')"
  if [[ "$png_signature" != "89504e470d0a1a0a" ]]; then
    warn "SDDM avatar files must be PNG. Please choose a PNG image."
    continue
  fi

  destination="$FACES_DIR/$selected_user.face.icon"
  printf '\n'
  info "Selected user: $selected_user"
  info "Source image:  $image_path"
  info "SDDM target:   $destination"

  if (( DRY_RUN )); then
    ok "Dry run complete; nothing was changed."
  else
    if [[ -e "$destination" ]]; then
      if ! confirm "An avatar already exists for '$selected_user'. Replace it?"; then
        info "Skipped $selected_user."
        continue
      fi
      backup="$destination.backup.$(date +%Y%m%d-%H%M%S)"
      if (( EUID == 0 )); then
        cp -a -- "$destination" "$backup" || { fail "Could not back up the existing avatar."; continue; }
      else
        sudo cp -a -- "$destination" "$backup" || { fail "Could not back up the existing avatar."; continue; }
      fi
      info "Previous avatar backed up to: $backup"
    fi

    if (( EUID == 0 )); then
      install -D -o root -g root -m 0644 -- "$image_path" "$destination" || {
        fail "Could not install the avatar. Check the FacesDir path and permissions."
        continue
      }
    else
      sudo install -D -o root -g root -m 0644 -- "$image_path" "$destination" || {
        fail "Could not install the avatar. Check the FacesDir path and permissions."
        continue
      }
    fi
    ok "Avatar set for '$selected_user'."
    say "It will be visible the next time the SDDM greeter starts; this script does not restart SDDM."
  fi

  printf '\n'
  confirm "Set an avatar for another user?" || break
done

say
ok "Finished."


#!/usr/bin/env bash
set -Eeuo pipefail

REPO="gwdvzz/material-sddm"
BRANCH="main"

if ! command -v curl >/dev/null || ! command -v tar >/dev/null; then
    echo "Error: curl and tar are required."
    exit 1
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

echo "Downloading Material SDDM..."

curl -fsSL \
    "https://github.com/${REPO}/archive/refs/heads/${BRANCH}.tar.gz" \
    | tar -xz -C "$TMP_DIR"

PROJECT_DIR="$TMP_DIR/material-sddm-${BRANCH}"

if [[ ! -f "$PROJECT_DIR/install.sh" ]]; then
    echo "Error: installer not found."
    exit 1
fi

echo "Starting Material SDDM installer..."

bash "$PROJECT_DIR/install.sh" "$@"

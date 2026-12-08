#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
base="${TMPDIR:-$HOME/tmp}"
mkdir -p "$base"
tmp="$(mktemp -d "$base/kitty-lantern.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

mkdir -p "$tmp/shaders"
cp "$root/kitty/lantern-cursor.slang" "$root/kitty/lantern-cursor.pipeline" "$tmp/shaders/"

if ! command -v kitty >/dev/null 2>&1; then
    echo "error: kitty not found in PATH" >&2
    exit 1
fi
slangc_bin="${SLANGC:-slangc}"
if ! command -v "$slangc_bin" >/dev/null 2>&1 && [ ! -x "$slangc_bin" ]; then
    echo "warning: slangc not found; kitty will disable custom shaders" >&2
    echo "         try ./scripts/install.sh --with-slang" >&2
fi

cat > "$tmp/kitty.conf" <<'EOF'
font_size 15
background #0f1115
foreground #e8e8ee
cursor #ffb454
cursor_trail 30
cursor_trail_start_threshold 0
cursor_trail_decay 0.1 0.4
custom_shaders lantern-cursor
EOF

KITTY_CONFIG_DIRECTORY="$tmp" kitty --title "Lantern Cursor demo" \
    bash --norc --noprofile -c '
printf "\033[2J\033[H"
printf "Lantern Cursor for kitty — demo\n\n"
msg="Type something and watch the text around the cursor light up. "
while true; do
    for ((i = 0; i < ${#msg}; i++)); do
        printf "%s" "${msg:i:1}"
        sleep 0.07
    done
    printf "\n"
    sleep 1
done'

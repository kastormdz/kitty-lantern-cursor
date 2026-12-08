#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
slangc_bin="${SLANGC:-slangc}"

if ! command -v "$slangc_bin" >/dev/null 2>&1; then
    echo "error: $slangc_bin not found. Install shader-slang or set SLANGC." >&2
    exit 1
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

version="${KITTY_VERSION:-}"
if [ -z "$version" ] && command -v kitty >/dev/null 2>&1; then
    version="$(kitty --version | awk '{print $2}')"
fi
if [ -n "$version" ]; then
    url="https://raw.githubusercontent.com/kovidgoyal/kitty/v${version}/kitty/shaders/custom/types.slang"
else
    url="https://raw.githubusercontent.com/kovidgoyal/kitty/master/kitty/shaders/custom/types.slang"
fi

if ! curl -fsSL "$url" -o "$work/kitty_custom_shader_types.slang"; then
    echo "error: could not download kitty's shader type definitions from $url" >&2
    exit 1
fi

slang_version="$("$slangc_bin" -version 2>&1 | head -n 1)"
echo "Compiling with ${slang_version:-$slangc_bin}"
"$slangc_bin" -warnings-as-errors all \
    -I "$work" \
    -target none \
    -o "$work/lantern-cursor.slang-module" \
    -- "$root/kitty/lantern-cursor.slang"

echo "OK: shader compiles"

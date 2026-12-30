#!/bin/sh
set -eu

say() { printf '%s\n' "$*"; }
err() { printf 'error: %s\n' "$*" >&2; exit 1; }

need() {
    command -v "$1" >/dev/null 2>&1 && return 0
    printf 'error: %s is required\n' "$1" >&2
    if [ -r /etc/os-release ]; then
        . /etc/os-release
    fi
    case " ${ID:-} ${ID_LIKE:-} " in
        *" arch "*|*" cachyos "*|*" endeavouros "*|*" manjaro "*)
            printf '  Arch Linux: sudo pacman -S %s\n' "$1" >&2 ;;
        *" debian "*|*" ubuntu "*|*" linuxmint "*|*" pop "*)
            printf '  Debian/Ubuntu: sudo apt-get install %s\n' "$1" >&2 ;;
        *" fedora "*|*" rhel "*|*" centos "*|*" rocky "*|*" almalinux "*)
            printf '  Fedora: sudo dnf install %s\n' "$1" >&2 ;;
        *" opensuse "*|*" suse "*|*" sles "*)
            printf '  openSUSE: sudo zypper install %s\n' "$1" >&2 ;;
        *" alpine "*)
            printf '  Alpine: sudo apk add %s\n' "$1" >&2 ;;
        *)
            printf '  Install %s with your package manager.\n' "$1" >&2 ;;
    esac
    exit 1
}

need curl
need tar
need bash

ref="${KITTY_LANTERN_REF:-main}"
case "$ref" in
    v*) url="https://github.com/kastormdz/kitty-lantern-cursor/archive/refs/tags/${ref}.tar.gz" ;;
    *)  url="https://github.com/kastormdz/kitty-lantern-cursor/archive/refs/heads/${ref}.tar.gz" ;;
esac

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT HUP INT TERM

say "Downloading kitty-lantern-cursor ($ref)..."
curl -fsSL "$url" -o "$tmp/repo.tar.gz" || err "could not download $url"
tar -xzf "$tmp/repo.tar.gz" -C "$tmp" || err "could not extract the archive"

dir=""
for d in "$tmp"/kitty-lantern-cursor-*; do
    if [ -d "$d" ]; then dir="$d"; break; fi
done
[ -n "$dir" ] && [ -f "$dir/scripts/install.sh" ] || err "installer not found in the archive"

bash "$dir/scripts/install.sh" "$@"

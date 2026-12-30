#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
config_dir="${KITTY_CONFIG_DIRECTORY:-${XDG_CONFIG_HOME:-$HOME/.config}/kitty}"
data_dir="${XDG_DATA_HOME:-$HOME/.local/share}/kitty-lantern-cursor"
bin_dir="$HOME/.local/bin"
slang_version="2026.23.1"
with_slang=0
install_deps=0
no_config=0
uninstall=0
purge=0
dry_run=0

usage() {
    cat <<'EOF'
Usage: scripts/install.sh [options]

  --with-slang          download shader-slang into ~/.local/share and link slangc
  --install-deps        install kitty and slangc with the distro package manager (uses sudo)
  --slang-version VER   shader-slang version to fetch (default 2026.23.1)
  --no-config           copy files only; do not touch kitty.conf
  --config-dir DIR      kitty config directory (default: ~/.config/kitty)
  --dry-run             show what would be done
  --uninstall           remove the shaders, include and managed slangc wrapper
  --purge               with --uninstall, also delete the downloaded compiler
  -h, --help            show this help
EOF
}

while [ $# -gt 0 ]; do
    case "$1" in
        --with-slang) with_slang=1 ;;
        --install-deps) install_deps=1 ;;
        --slang-version) shift; slang_version="${1:?missing version}" ;;
        --no-config) no_config=1 ;;
        --config-dir) shift; config_dir="${1:?missing directory}" ;;
        --dry-run) dry_run=1 ;;
        --uninstall) uninstall=1 ;;
        --purge) purge=1 ;;
        -h|--help) usage; exit 0 ;;
        *) echo "error: unknown option: $1" >&2; usage >&2; exit 2 ;;
    esac
    shift
done

shaders_dir="$config_dir/shaders"
conf_file="$config_dir/lantern-cursor.conf"
main_conf="$config_dir/kitty.conf"

run() {
    if [ "$dry_run" = 1 ]; then
        printf '+ %s\n' "$*"
    else
        "$@"
    fi
}

say() {
    printf '%s\n' "$*"
}

backup_config() {
    local file="$1"
    [ -f "$file" ] || return 0
    local bak="$file.bak-$(date +%Y%m%d%H%M%S)-$$"
    run cp -p "$file" "$bak"
    say "Backup: $bak"
}

detect_distro() {
    distro_id=""
    distro_like=""
    if [ -r /etc/os-release ]; then
        . /etc/os-release
        distro_id="${ID:-}"
        distro_like="${ID_LIKE:-}"
    fi
    pkg=""
    case " ${distro_id} ${distro_like} " in
        *" arch "*|*" cachyos "*|*" endeavouros "*|*" manjaro "*) pkg="pacman" ;;
        *" debian "*|*" ubuntu "*|*" linuxmint "*|*" pop "*) pkg="apt" ;;
        *" fedora "*|*" rhel "*|*" centos "*|*" rocky "*|*" almalinux "*) pkg="dnf" ;;
        *" opensuse "*|*" suse "*|*" sles "*) pkg="zypper" ;;
        *" alpine "*) pkg="apk" ;;
    esac
    if [ -z "$pkg" ] && [ "$(uname -s)" = "Darwin" ]; then
        pkg="brew"
    fi
    if [ -z "$pkg" ]; then
        for c in pacman apt-get dnf zypper apk brew; do
            if command -v "$c" >/dev/null 2>&1; then
                case "$c" in
                    apt-get) pkg="apt" ;;
                    *) pkg="$c" ;;
                esac
                break
            fi
        done
    fi
    say "distro: ${distro_id:-unknown}${pkg:+ ($pkg)}"
}

install_pkg() {
    if [ "$dry_run" = 1 ]; then
        printf '+ %s\n' "$*"
        return 0
    fi
    if [ "$1" = "brew" ] || [ "$(id -u)" = 0 ]; then
        "$@"
    else
        sudo "$@"
    fi
}

install_tool() {
    case "$pkg" in
        pacman) install_pkg pacman -S --needed --noconfirm "$1" ;;
        apt) install_pkg apt-get update; install_pkg apt-get install -y "$1" ;;
        dnf) install_pkg dnf install -y "$1" ;;
        zypper) install_pkg zypper install -y "$1" ;;
        apk) install_pkg apk add "$1" ;;
        brew) install_pkg brew install "$1" ;;
        *) say "WARNING: install $1 with your package manager." ;;
    esac
}

install_kitty() {
    case "$pkg" in
        pacman|apt|dnf|zypper|apk) install_tool kitty ;;
        brew) install_pkg brew install --cask kitty ;;
        *)
            say "WARNING: no supported package manager; install kitty 0.50+ from https://sw.kovidgoyal.net/kitty/binary/"
            return 0
            ;;
    esac
}

kitty_hint() {
    case "$pkg" in
        pacman) say "  Arch Linux: sudo pacman -S kitty" ;;
        apt) say "  Debian/Ubuntu: sudo apt-get install kitty (needs 0.50+; if your repo is older, use https://sw.kovidgoyal.net/kitty/binary/)" ;;
        dnf) say "  Fedora: sudo dnf install kitty" ;;
        zypper) say "  openSUSE: sudo zypper install kitty" ;;
        apk) say "  Alpine: sudo apk add kitty" ;;
        brew) say "  macOS: brew install --cask kitty" ;;
        *) say "  Install kitty 0.50 or newer: https://sw.kovidgoyal.net/kitty/binary/" ;;
    esac
}

slang_hint() {
    case "$pkg" in
        pacman) say "  Arch Linux: sudo pacman -S shader-slang" ;;
        brew) say "  macOS: brew install shader-slang" ;;
        *) say "  No shader-slang package for this distro; use --with-slang." ;;
    esac
}

if [ "$uninstall" = 1 ]; then
    if [ -f "$main_conf" ] && grep -qE '^[[:space:]]*include[[:space:]]+lantern-cursor\.conf[[:space:]]*$' "$main_conf"; then
        backup_config "$main_conf"
        tmp="$(mktemp)"
        grep -vE '^([[:space:]]*include[[:space:]]+lantern-cursor\.conf[[:space:]]*|# Lantern Cursor[[:space:]]*)$' "$main_conf" > "$tmp" || true
        if [ "$dry_run" = 1 ]; then
            echo "+ rewrite $main_conf without the include"
        else
            cat "$tmp" > "$main_conf"
        fi
        rm -f "$tmp"
        say "Removed include from $main_conf"
    fi
    for f in "$shaders_dir/lantern-cursor.slang" "$shaders_dir/lantern-cursor.pipeline" "$conf_file"; do
        if [ -e "$f" ]; then
            run rm -f "$f"
            say "Removed $f"
        fi
    done
    if [ -d "$shaders_dir" ] && [ -z "$(ls -A "$shaders_dir")" ]; then
        run rmdir "$shaders_dir"
    fi
    if [ -f "$bin_dir/slangc" ] && grep -q 'kitty-lantern-cursor' "$bin_dir/slangc"; then
        run rm -f "$bin_dir/slangc"
        say "Removed $bin_dir/slangc"
    fi
    if [ "$purge" = 1 ] && [ -d "$data_dir" ]; then
        run rm -rf "$data_dir"
        say "Removed $data_dir"
    fi
    say "Uninstalled. Reload kitty with ctrl+shift+f5."
    exit 0
fi

[ -f "$root/kitty/lantern-cursor.slang" ] || {
    echo "error: missing $root/kitty/lantern-cursor.slang; run this from the repository" >&2
    exit 1
}

detect_distro

kitty_ok=0
if command -v kitty >/dev/null 2>&1; then
    kv="$(kitty --version 2>/dev/null | awk '{print $2}')"
    if [ -n "$kv" ]; then
        lowest="$(printf '%s\n%s\n' "0.50" "$kv" | sort -V | head -n1)"
        if [ "$lowest" = "0.50" ]; then
            kitty_ok=1
            say "kitty $kv"
        else
            say "WARNING: kitty $kv is older than 0.50; custom shaders need 0.50+."
        fi
    fi
else
    say "WARNING: kitty not found in PATH; install kitty 0.50+ before using the shader."
fi
if [ "$kitty_ok" = 0 ]; then
    if [ "$install_deps" = 1 ]; then
        install_kitty
        hash -r 2>/dev/null || true
        if command -v kitty >/dev/null 2>&1; then
            kv="$(kitty --version 2>/dev/null | awk '{print $2}')"
            lowest="$(printf '%s\n%s\n' "0.50" "$kv" | sort -V | head -n1)"
            if [ -n "$kv" ] && [ "$lowest" = "0.50" ]; then
                kitty_ok=1
                say "kitty $kv"
            elif [ -n "$kv" ]; then
                say "WARNING: kitty $kv is still older than 0.50; install a newer kitty from https://sw.kovidgoyal.net/kitty/binary/"
            fi
        fi
    else
        kitty_hint
    fi
fi

run mkdir -p "$shaders_dir"
run cp "$root/kitty/lantern-cursor.slang" "$root/kitty/lantern-cursor.pipeline" "$shaders_dir/"
say "Shaders: $shaders_dir"

if [ "$no_config" = 0 ]; then
    conf_body='cursor_trail 30
cursor_trail_start_threshold 0
cursor_trail_decay 0.1 0.4
custom_shaders lantern-cursor'
    if [ "$dry_run" = 1 ]; then
        echo "+ write $conf_file"
    else
        printf '%s\n' "$conf_body" > "$conf_file"
    fi
    say "Config: $conf_file"
    run mkdir -p "$config_dir"
    if [ ! -f "$main_conf" ]; then
        if [ "$dry_run" = 1 ]; then
            echo "+ create $main_conf with include"
        else
            printf 'include lantern-cursor.conf\n' > "$main_conf"
        fi
        say "Created $main_conf"
    elif grep -qE '^[[:space:]]*include[[:space:]]+lantern-cursor\.conf[[:space:]]*$' "$main_conf"; then
        say "Include already present in $main_conf"
    else
        if grep -qE '^[[:space:]]*custom_shaders[[:space:]]+' "$main_conf"; then
            say "WARNING: $main_conf already sets custom_shaders; the include will override it."
        fi
        backup_config "$main_conf"
        if [ "$dry_run" = 1 ]; then
            echo "+ append include to $main_conf"
        else
            printf '\ninclude lantern-cursor.conf\n' >> "$main_conf"
        fi
        say "Added include to $main_conf"
    fi
else
    say "Not touching $main_conf (--no-config). Add the shader options to your config manually."
fi

slang_ok=0
if command -v slangc >/dev/null 2>&1; then
    slang_ok=1
    say "slangc: $(command -v slangc)"
fi
if [ -n "${SLANGC:-}" ]; then
    if [ -x "${SLANGC}" ]; then
        say "SLANGC is set to $SLANGC; kitty must inherit it"
    else
        say "WARNING: SLANGC is set to $SLANGC but it is not executable"
    fi
fi
if [ "$slang_ok" = 0 ] && [ "$install_deps" = 1 ]; then
    case "$pkg" in
        pacman)
            if pacman -Si shader-slang >/dev/null 2>&1; then
                install_tool shader-slang
                if [ "$dry_run" = 1 ]; then slang_ok=1; fi
                hash -r 2>/dev/null || true
                if command -v slangc >/dev/null 2>&1; then slang_ok=1; fi
            fi
            ;;
        brew)
            if brew info shader-slang >/dev/null 2>&1; then
                install_pkg brew install shader-slang
                if [ "$dry_run" = 1 ]; then slang_ok=1; fi
                hash -r 2>/dev/null || true
                if command -v slangc >/dev/null 2>&1; then slang_ok=1; fi
            fi
            ;;
    esac
    if [ "$slang_ok" = 0 ] && [ "$(uname -s)" = "Linux" ]; then
        with_slang=1
    fi
fi

if [ "$slang_ok" = 0 ] && [ "$with_slang" = 1 ]; then
    if [ "$(uname -s)" != "Linux" ]; then
        echo "error: --with-slang currently supports Linux only; install shader-slang with your package manager" >&2
        exit 1
    fi
    case "$(uname -m)" in
        x86_64|amd64) slang_arch="x86_64" ;;
        aarch64|arm64) slang_arch="aarch64" ;;
        *) echo "error: unsupported architecture for --with-slang: $(uname -m)" >&2; exit 1 ;;
    esac
    for tool in curl tar; do
        if ! command -v "$tool" >/dev/null 2>&1 && [ "$dry_run" = 0 ]; then
            say "WARNING: $tool not found; needed to download the portable compiler."
            if [ "$install_deps" = 1 ]; then
                install_tool "$tool"
                hash -r 2>/dev/null || true
            else
                say "  Install $tool with your package manager, or re-run with --install-deps."
                exit 1
            fi
        fi
    done
    bin_path="$data_dir/slang/bin/slangc"
    if [ -x "$bin_path" ]; then
        say "Portable slangc already present: $bin_path"
    else
        url="https://github.com/shader-slang/slang/releases/download/v${slang_version}/slang-${slang_version}-linux-${slang_arch}.tar.gz"
        say "Downloading shader-slang $slang_version for $slang_arch (~80 MB)..."
        run mkdir -p "$data_dir"
        tmp_tar="$data_dir/slang.tar.gz"
        if [ "$dry_run" = 1 ]; then
            echo "+ curl -fL -o $tmp_tar $url"
            echo "+ tar xzf $tmp_tar -C $data_dir/slang"
        else
            if ! curl -fL --progress-bar -o "$tmp_tar" "$url"; then
                echo "error: download failed: $url" >&2
                rm -f "$tmp_tar"
                exit 1
            fi
            mkdir -p "$data_dir/slang"
            if ! tar xzf "$tmp_tar" -C "$data_dir/slang"; then
                echo "error: could not extract $tmp_tar" >&2
                exit 1
            fi
            rm -f "$tmp_tar"
        fi
    fi
    if [ "$dry_run" = 0 ]; then
        mkdir -p "$bin_dir"
        if [ -f "$bin_dir/slangc" ] && ! grep -q 'kitty-lantern-cursor' "$bin_dir/slangc"; then
            cp -p "$bin_dir/slangc" "$bin_dir/slangc.bak-$(date +%Y%m%d%H%M%S)-$$"
            say "Backup: $bin_dir/slangc"
        fi
        cat > "$bin_dir/slangc" <<EOF
#!/bin/sh
exec "$bin_path" "\$@"
EOF
        chmod +x "$bin_dir/slangc"
    fi
    slang_ok=1
    if [ "$dry_run" = 1 ]; then
        say "Would link $bin_dir/slangc -> $bin_path"
    else
        say "Portable slangc linked at $bin_dir/slangc"
    fi
fi

if [ "$slang_ok" = 0 ]; then
    say ""
    say "WARNING: slangc not found. kitty needs it to build custom shaders."
    slang_hint
    say "  Or re-run this installer with --with-slang."
fi

case ":$PATH:" in
    *":$bin_dir:"*) ;;
    *) say "NOTE: $bin_dir is not in this shell's PATH; make sure your graphical session has it." ;;
esac

say ""
say "Done. Reload kitty with ctrl+shift+f5, or restart it."

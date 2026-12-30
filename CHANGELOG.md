# Changelog

## 0.3.3

- One-command install: `curl -fsSL https://raw.githubusercontent.com/kastormdz/kitty-lantern-cursor/main/install.sh | bash`.
  The root `install.sh` downloads the repo tarball and runs `scripts/install.sh`
  with the same flags.
- Installer: detect the distro and package manager, check `kitty` (0.50+),
  `slangc`, `curl` and `tar`, and print the matching package command. New
  `--install-deps` flag installs `kitty` and `slangc` with the distro package
  manager, falling back to the portable compiler when no package exists.
- README: curl install commands and `--install-deps`.

## 0.3.2

- Map the backbuffer sampling through the group viewport (`t.viewport`), so a
  pipeline group with a restricted viewport samples the correct region. The
  default full-window pipeline is unchanged.
- Added a GitHub Actions workflow that compiles the shader against kitty
  0.50.0 and 0.51.1 and checks the shell scripts.
- Installer: `--no-config` no longer writes `lantern-cursor.conf`; it only
  copies the shader files and installs the portable `slangc`.

## 0.3.1

Review pass: logic, performance and installer hardening.

- Fixed the post-trail fallback: it now uses `cursor_trail_history_from[0]` for
  the cursor position before the most recent move, instead of `history_to[1]`.
- Fixed a potential `uint` overflow in the jump seed after ~49 days of uptime.
- Default `cursor_trail 30` instead of `1`: the effect stayed active in 55 of
  61 sampled frames while typing, and it ignores cursors that redraw faster
  than 30 ms, saving GPU in TUIs.
- Installer: detect `SLANGC`, map `x86_64`/`aarch64`, fail cleanly on download
  or extraction errors, and restrict `--with-slang` to Linux.
- `try.sh` warns when `slangc` or `kitty` are missing.
- README: fixed the stale threshold in the shader header, the compile-check
  wording and the version.

## 0.3.0

- One-command install: `scripts/install.sh` copies the shader and pipeline,
  writes `lantern-cursor.conf`, and adds an `include` to `kitty.conf` with a
  timestamped backup. Idempotent, with `--uninstall` and `--purge`.
- `--with-slang` fetches a portable `shader-slang` into `~/.local/share` and
  links `~/.local/bin/slangc`, so no package manager is required.
- The installer warns about kitty older than 0.50, missing `slangc`,
  `~/.local/bin` outside `PATH`, and an existing `custom_shaders` setting.

## 0.2.0

- Fixed the ember light envelope: it now uses `since_change - delta_t`, so
  embers no longer die before their time.
- After the native cursor trail ends, the shader falls back to
  `cursor_trail_history` for the last cursor positions, so the light and the
  embers finish their fade instead of being cut off when `cursor_trail_color.a`
  drops to zero.
- Clamped the glow inside the cursor and masked it, so the glyph under the
  cursor is not washed out by an extrapolated `exp()`.
- Non-negative ember tick indices; effect reach derived from the tuning values
  instead of a fixed cell count.
- Spatial cull moved before the sRGB conversion and the texture taps.
- Documented `cursor_trail_start_threshold 0`: with `1`, the trail did not fire
  on one-cell moves in testing; with `0`, the event-driven pipeline ran on
  30/30 frames while typing.
- Minimum kitty is 0.50 (0.49 lacks `wrapped_time` and the trail history).
- Removed dead code.

## 0.1.0

- Initial kitty port of [ghostty-lantern-cursor](https://github.com/AlexArrufat/ghostty-lantern-cursor).
- Lantern: the text around the cursor takes the cursor's colour while you type.
- Glow: a soft halo breathes around the cursor.
- Embers: embers rise from the cursor while you type, plus a burst along jumps.
- Pipeline with event-driven animation (`cursor-trail-move` / 1300 ms).
- Tuning through pipeline `var` directives.

Not ported yet, because kitty's custom shader API does not expose the cursor
outside the cursor trail, or draws the cursor before custom shaders run:

- Cursor slide with the glyph travelling with it.
- Rounded cursor corners and hollow-cursor outline handling.
- Focus flash anchored to the cursor at rest.

# Lantern Cursor for kitty

[![check](https://github.com/kastormdz/kitty-lantern-cursor/actions/workflows/check.yml/badge.svg)](https://github.com/kastormdz/kitty-lantern-cursor/actions/workflows/check.yml)

A cursor shader for [kitty](https://sw.kovidgoyal.net/kitty/) that lights the
text around your cursor like a lantern. It glows, leaves a trail when the cursor
jumps, and throws embers while you type. Everything is drawn in the cursor's
colour, so it fits whatever theme you already use.

I ported [ghostty-lantern-cursor](https://github.com/AlexArrufat/ghostty-lantern-cursor)
by Alex Arrufat from Ghostty's GLSL shader API to kitty's slang custom shaders.
The idea, the look and the original drawing code are his. The original is MIT
licensed, and so is this port.

![Lantern Cursor in kitty](assets/demo.gif)

[Watch the MP4](assets/demo.mp4) · recorded in kitty 0.51.1

## Effects

| Effect | Status | What it does |
|---|---|---|
| Lantern | Yes | Text near the cursor takes the cursor's colour while you type |
| Glow | Yes | A soft halo breathes around the cursor |
| Embers | Yes | Embers rise from the cursor while you type, with a burst on jumps |
| Trail | Native | kitty's built-in `cursor_trail` does the glide and the trail |

## What is not ported, and why

Ghostty hides the real cursor and draws a copy that glides. kitty draws the
cursor before the shader, and its own trail already gives a smooth glide, so
the port uses that. Rounded corners and hollow outlines are out for the same
reason: the cursor is already rasterised by the time the shader runs.

A focus flash anchored to the cursor at rest is also out. There is no cursor
uniform when the trail is inactive, so a focus event cannot reliably find the
cursor. New-line timing and redraw skips depend on Ghostty uniforms
(`iTimeCursorChange`, cursor visibility, focus) that kitty does not expose.

The light effects only exist while a cursor trail is active. That matches the
original: the lantern and glow turn on when you type and fade out when you
stop.

## Requirements

You need kitty 0.50 or newer with custom shader support. The shader compiles
against 0.50.0 and 0.51.1, and 0.51.1 is what I use day to day.

You also need `slangc` in `PATH`. kitty calls it when it loads a custom shader.
On Arch Linux:

```sh
sudo pacman -S shader-slang
```

If you would rather not install it system-wide, or your distro has no
`shader-slang` package, the installer can fetch a portable copy with
`--with-slang` (more on that below).

The curl installer needs `curl` and `tar`. The script checks for them and
prints the package command for your distro if they are missing.

kitty only exposes cursor geometry while a trail is active, so `cursor_trail`
has to be enabled and `cursor_trail_start_threshold` should be `0`.

## Install

One command:

```sh
curl -fsSL https://raw.githubusercontent.com/kastormdz/kitty-lantern-cursor/main/install.sh | bash
```

With the portable compiler:

```sh
curl -fsSL https://raw.githubusercontent.com/kastormdz/kitty-lantern-cursor/main/install.sh | bash -s -- --with-slang
```

The installer checks `kitty` and `slangc` first and prints the right command
for your distro if something is missing. `--install-deps` lets it install them
with your package manager (it uses `sudo`):

```sh
curl -fsSL https://raw.githubusercontent.com/kastormdz/kitty-lantern-cursor/main/install.sh | bash -s -- --with-slang --install-deps
```

Or clone the repo and run it from there:

```sh
git clone https://github.com/kastormdz/kitty-lantern-cursor.git
cd kitty-lantern-cursor
./scripts/install.sh
```

That's the whole install. The script copies the shader and pipeline into
`~/.config/kitty/shaders/`, writes `lantern-cursor.conf` with the options the
shader needs (including `cursor_trail_start_threshold 0`), and adds an
`include lantern-cursor.conf` line to `kitty.conf` after backing it up. Run it
again and it won't duplicate anything.

If `slangc` is not in `PATH`, either install it with your package manager
(`sudo pacman -S shader-slang` on Arch Linux) or let the installer fetch a
portable compiler and link it into `~/.local/bin`:

```sh
./scripts/install.sh --with-slang
```

Reload kitty with `ctrl+shift+f5`, or restart it. To undo everything:

```sh
./scripts/install.sh --uninstall
```

### Manual install

If you prefer to wire it by hand, copy `kitty/lantern-cursor.slang` and
`kitty/lantern-cursor.pipeline` into `~/.config/kitty/shaders/` and add this to
`kitty.conf`:

```conf
cursor_trail 30
cursor_trail_start_threshold 0
custom_shaders lantern-cursor
```

Don't skip the `0`. The default is `2`, which skips trails for one-cell moves,
and even `1` did not fire reliably on a software renderer in my tests. With
`0`, every cursor move starts the trail, so the shader sees the cursor on every
keystroke.

Reload kitty with `ctrl+shift+f5`, or restart it.

## Quick demo

```sh
./scripts/try.sh
```

It launches kitty with an isolated config and a typing loop, so you can see the
effect without touching your `kitty.conf`. It needs `slangc` in `PATH` (or
`SLANGC`).

## Tuning

The pipeline can override every `static const` in the shader with a `var`
directive, so you don't have to edit the shader. Like this:

```conf
startgroup
    animation_start cursor-trail-move
    animation_stop 1300
    animation_step 16
    var float LANTERN_RANGE_X 10.0
    var float LANTERN_RANGE_Y 2.0
    var float LANTERN_INTENSITY 1.6
    var float GLOW_INTENSITY 0.4
    var bool EMBERS_FALL true
    shaders lantern-cursor
endgroup
```

| Group | Settings |
|---|---|
| Switches | `GLOW`, `LANTERN`, `EMBERS` |
| Light envelope | `LIGHT_HOLD`, `LIGHT_RELEASE` |
| Glow | `GLOW_INTENSITY`, `GLOW_RADIUS`, `GLOW_BREATHE_RATE`, `GLOW_BREATHE_MIN` |
| Lantern | `LANTERN_INTENSITY`, `LANTERN_RANGE_X`, `LANTERN_RANGE_Y`, `LANTERN_FALLOFF`, `LANTERN_CONTRAST` |
| Embers | `EMBER_RATE`, `EMBER_LIFETIME`, `EMBER_INTENSITY`, `EMBER_SIZE`, `EMBER_BIG_CHANCE`, `EMBER_BIG_SIZE`, `EMBER_SPARKLE_CHANCE`, `EMBER_RISE`, `EMBERS_FALL`, `EMBER_DRIFT`, `EMBER_JUMP_COUNT`, `EMBER_INERTIA` |
| Cell geometry | `TYPING_CELLS`, `CELL_ASPECT` |

`animation_stop 1300` has to stay above `LIGHT_END + EMBER_LIFETIME` (0.4 + 0.6 s
by default). Otherwise the last embers get cut off.

## How it works

- The pipeline subscribes to `cursor-trail-move`, which only fires on cursor
  movement with `cursor_trail_start_threshold 0`. kitty runs the shader for
  1.3 s after the last move, capped at 60 fps by `animation_step 16`.
- `cursor_trail 30` is the default. It stays responsive to human typing (55 of
  61 sampled frames stayed active in my tests) while ignoring cursors that
  redraw faster than 30 ms, which saves GPU in TUIs.
- When the native trail ends, `cursor_trail_history` keeps the last positions,
  so the light and the embers finish their fade instead of being cut off.
- `d.cursor_trail_edge`, `d.cursor_trail_prev_edge`, `d.cursor_trail_age` and
  `d.cursor_trail_color` give the shader the cursor rectangle, its colour and
  the time since the last move.
- The shader samples `t.backbuffer` to tell glyph ink from the cell background,
  the same trick the Ghostty shader uses with `iChannel0`. It tints the text,
  adds the halo and draws the embers.
- kitty works in linear RGB. The shader converts to sRGB for the original maths
  and back, so the original thresholds and colours carry over.

## Compile check

```sh
./scripts/check.sh
```

It downloads the `kitty_custom_shader_types` definitions for the running kitty
version and compiles the shader module with `slangc`, the same way kitty does.
CI runs it against kitty 0.50.0 and 0.51.1.

## Credits

Alex Arrufat wrote [ghostty-lantern-cursor](https://github.com/AlexArrufat/ghostty-lantern-cursor).
The idea, the look and the original drawing code are his. This port would not
exist without that repo.

Kovid Goyal and the kitty contributors built custom shaders, the cursor trail
and the shader API this port runs on.

[sahaj-b's cursor-shaders](https://github.com/sahaj-b/cursor-shaders) showed
that Ghostty cursor shaders can be ported to kitty.

The integer hash is lowbias32 by Chris Wellons. The box distance follows Inigo
Quilez's 2D distance functions. The trail idea comes from [Neovide](https://neovide.dev/).

kitty's own shader code is GPLv3. This port only uses its public custom-shader
API and is an independent MIT-licensed work.

## License

[MIT](LICENSE). The original Ghostty shader is MIT too, so the port keeps the
same license and the original copyright notice.

## Status

Experimental, `0.3.3`. It compiles against kitty 0.50.0 and 0.51.1, the
pipeline builds with kitty 0.51.1's own builder (`slang` to GLSL, wrapper
included), and the generated GLSL passes `glslangValidator`. I verified the
lantern and the glow end to end in kitty 0.51.1 on Xvfb, and visually on a real
GPU.

If something looks wrong, open an issue with your kitty version and a
screenshot.

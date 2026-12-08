# Lantern Cursor for kitty

A cursor shader for [kitty](https://sw.kovidgoyal.net/kitty/) that lights the
text around your cursor like a lantern, with a soft glow and embers rising as
you type. Everything is drawn in your cursor's colour, so it fits any theme.

This is a port of **[ghostty-lantern-cursor](https://github.com/AlexArrufat/ghostty-lantern-cursor)**
by **Alex Arrufat** (MIT), from Ghostty's GLSL shader API to kitty's slang
custom-shader API. All credit for the idea, the look and the original drawing
code goes to him.

![Lantern Cursor in kitty](assets/demo.gif)

[Watch the MP4](assets/demo.mp4) · recorded in kitty 0.51.1

## Effects

| Effect | Status in this port | How |
|---|---|---|
| **Lantern** | ✅ | Text near the cursor takes the cursor's colour while you type |
| **Glow** | ✅ | A soft halo breathes around the cursor |
| **Embers** | ✅ | Embers rise from the cursor while you type, with a burst along jumps |
| **Trail** | ✅ native | kitty's built-in `cursor_trail` does the glide and the trail |

## What is not ported, and why

kitty custom shaders run at the very end of the render pipeline: the cursor is
already drawn, and the only cursor geometry exposed to shaders lives in the
`cursor_trail_*` uniforms, which are zero while the trail is inactive. That
rules out a literal port of a few things:

- **Cursor slide with the glyph travelling with it.** Ghostty hides the real
  cursor and draws a copy that glides. kitty draws the cursor before the shader
  and its own trail already provides a smooth glide, so the port uses that
  instead.
- **Rounded cursor corners and hollow-cursor outline.** Same reason: the cursor
  is already rasterised by the time the shader runs.
- **Focus flash anchored to the cursor at rest.** There is no cursor uniform
  when the trail is inactive, so a focus event cannot reliably find the cursor.
- **New-line smart timing and redraw skips.** Those depend on Ghostty uniforms
  (`iTimeCursorChange`, cursor visibility, focus) that kitty does not expose.

The light effects only exist while a cursor trail is active, which in practice
matches the original: the lantern and glow turn on when you type and fade out
when you stop.

## Requirements

- **kitty 0.50 or newer** with custom shader support. Compiles against 0.50.0
  and 0.51.1; developed against 0.51.1.
- **shader-slang** (`slangc`) in `PATH`, or let the installer fetch a portable
  copy with `--with-slang`. kitty calls it when loading custom shaders.

```sh
# Arch Linux
sudo pacman -S shader-slang
```

kitty only exposes cursor geometry while a trail is active, so `cursor_trail`
must be enabled and `cursor_trail_start_threshold` should be `0`.

## Install

```sh
git clone https://github.com/kastormdz/kitty-lantern-cursor.git
cd kitty-lantern-cursor
./scripts/install.sh
```

That is the whole install. The script copies the shader and pipeline into
`~/.config/kitty/shaders/`, writes `lantern-cursor.conf` with the right options
(including the critical `cursor_trail_start_threshold 0`), and adds an
`include lantern-cursor.conf` line to `kitty.conf` after backing it up. It is
idempotent, so running it again does not duplicate anything.

If `slangc` is missing, either install it with your package manager
(`sudo pacman -S shader-slang` on Arch Linux) or let the installer fetch a
portable compiler and link it into `~/.local/bin`:

```sh
./scripts/install.sh --with-slang
```

Reload kitty with `ctrl+shift+f5` (or restart it). To undo everything:

```sh
./scripts/install.sh --uninstall
```

### Manual install

If you prefer to wire it by hand, copy `kitty/lantern-cursor.slang` and
`kitty/lantern-cursor.pipeline` into `~/.config/kitty/shaders/` and add to
`kitty.conf`:

```conf
cursor_trail 30
cursor_trail_start_threshold 0
custom_shaders lantern-cursor
```

`cursor_trail_start_threshold 0` is important: the default is `2`, which skips
trails for one-cell moves, and even `1` did not fire reliably on a software
renderer in testing. With `0` every cursor move starts the trail, so the shader
sees the cursor on every keystroke.

Reload kitty with `ctrl+shift+f5` (or restart it).

## Quick demo

```sh
./scripts/try.sh
```

It launches kitty with an isolated config and a typing loop, so you can see the
effect without touching your `kitty.conf`. Needs `slangc` in `PATH` (or `SLANGC`).

## Tuning

Every `static const` in the shader can be overridden from the pipeline with a
`var` directive, without editing the shader. For example:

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

`animation_stop 1300` must stay above `LIGHT_END + EMBER_LIFETIME` (0.4 + 0.6 s
by default), otherwise the last embers are cut off.

## How it works

- The pipeline subscribes to `cursor-trail-move`, which only fires on cursor
  movement with `cursor_trail_start_threshold 0`; kitty runs the shader for
  1.3 s after the last move, capped at 60 fps by `animation_step 16`.
- `cursor_trail 30` is the default: it stays responsive to human typing
  (55 of 61 sampled frames stayed active in testing) while ignoring cursors
  that redraw faster than 30 ms, which saves GPU in TUIs.
- When the native trail ends, `cursor_trail_history` keeps the last positions,
  so the light and the embers finish their fade instead of being cut off.
- `d.cursor_trail_edge`, `d.cursor_trail_prev_edge`, `d.cursor_trail_age` and
  `d.cursor_trail_color` provide the cursor rectangle, its colour and the time
  since the last move.
- The shader samples `t.backbuffer` to tell glyph ink from the cell background,
  the same trick the Ghostty shader uses with `iChannel0`, then tints the text
  (lantern) and adds the halo (glow) and the embers.
- kitty works in linear RGB; the shader converts to sRGB for the original
  maths and back, so the thresholds and colours of the original carry over.

## Compile check

```sh
./scripts/check.sh
```

It downloads the `kitty_custom_shader_types` definitions for the running kitty
version and compiles the shader module with `slangc`, the same way kitty does.

## Credits

- **Alex Arrufat** — [ghostty-lantern-cursor](https://github.com/AlexArrufat/ghostty-lantern-cursor),
  the original shader, settings and effects. This port would not exist without it.
- **Kovid Goyal and kitty contributors** for custom shaders, the cursor trail
  and the shader API.
- **sahaj-b** — [cursor-shaders](https://github.com/sahaj-b/cursor-shaders),
  which showed that Ghostty cursor shaders can be ported to kitty.
- Integer hash: lowbias32 by Chris Wellons. Box distance after Inigo Quilez's
  2D distance functions. The trail idea is inspired by [Neovide](https://neovide.dev/).

kitty's own shader code is GPLv3 and is used here only through its public
custom-shader API; this port is an independent MIT-licensed work.

## License

[MIT](LICENSE). The original Ghostty shader is MIT too, so the port keeps the
same license and the original copyright notice.

## Status

Experimental `0.3.1`. Compiles against kitty 0.50.0 and 0.51.1, the pipeline
builds with kitty 0.51.1's own builder (`slang` → GLSL, wrapper included) and
the generated GLSL passes `glslangValidator`. The lantern and the glow were
verified end-to-end in kitty 0.51.1 on Xvfb and visually on a real GPU.
Bug reports and pull requests are welcome.

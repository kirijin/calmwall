# calmwall — palette-coupled calm wallpaper for KDE Plasma 6

Plasma wallpaper plugin that grades any image to sit in harmony with the
active Calm Night / Calm Day color scheme: auto blur, desaturation and a
slight hue pull toward the palette. Parameters are computed from the
walltz research (Wilms & Oberfeld 2018; Zhang et al. 2026) and from the
scheme's own anchors — no fixed presets.

## How it works

```
image → 64×64 downsample → walltz 5 metrics (metrics.js)
      → parameter solver vs palette (solver.js)
      → shader chain: downsample → blurH → blurV → grade (sat/hue/brightness/overlay)
```

- Palette source: C++ QML extension (`lib/`, KConfigWatcher on kdeglobals)
  parses the active scheme's Colors:Window/Selection anchors and regrades
  on scheme change (~500 ms animated).
- Design invariant: the wallpaper may never out-saturate the UI palette
  (target = 0.8× scheme accent saturation, clamped).
- No image set → renders the scheme's own background color.

## Build

Container-only (Fedora Atomic; dev distrobox with qt6-*-devel,
kf6-kconfig-devel, extra-cmake-modules, qt6-qtshadertools):

    ./build.sh              # shaders + C++ lib + tests
    ./build.sh --install    # also installs to ~/.local/share/plasma/wallpapers/

## QA gates

- tests/test_palette.cpp     — Qt test: fixture .colors → anchors (hermetic)
- tests/test_metrics_solver.js — node: metrics golden values + solver
  invariants (run on host, node required)
- shaders compile via qsb    — GLSL validated at build time

## Status

Built and registered; live-desktop verification (identity-uniform probe,
Calm Night↔Day switch animation) pending — see session notes.

Source research: walltz (~/src/walltz), kitty/zathura eyecare work
(~/notes/research/kitty-terminal-eyecare/), calm theme pair
(~/.local/share/color-schemes/Calm{Night,Day}.colors).

License: GPL-3.0-or-later

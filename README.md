# calmwall — palette-coupled calm wallpaper for KDE Plasma 6

Plasma wallpaper plugin that grades any image to sit in harmony with the
active Calm Night / Calm Day color scheme: auto blur, desaturation and a
slight hue pull toward the palette. Parameters are computed from the
walltz research (Wilms & Oberfeld 2018; Zhang et al. 2026) and from the
scheme's own anchors — no fixed presets.

## How it works

```
image → 64×64 cover-crop decode → walltz 5 metrics (CalmAnalyzer, C++)
      → parameter solver vs palette (solver.js)
      → MultiEffect (blur + saturation, full-res decode, mipmapped sampling)
      → hue/dither shader → overlay Rectangle (scheme bg tint)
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
- tests/test_analyzer.cpp    — Qt test: synthetic images → metric values
- tests/test_solver.js       — node: solver invariants + calibrated
  expectations (run on host, node required)
- shaders compile via qsb    — GLSL validated at build time
- devstub/harness-shader.qml — GPU pixel sweep (XWayland + grabToImage)

## Status

Working: stock-style chooser, C++ analysis (CalmAnalyzer), palette-coupled
grading (blur σ 3–9, desat toward 0.8× accent saturation, ±15° hue pull,
luminance guard, scheme-bg overlay), scheme-switch regrade. Verified by
unit tests + GPU pixel sweep (see skill notes / git log).

Source research: walltz (~/src/walltz), kitty/zathura eyecare work
(~/notes/research/kitty-terminal-eyecare/), calm theme pair
(~/.local/share/color-schemes/Calm{Night,Day}.colors).

## Repo layout note

- `package/` — the installable Plasma package (source of truth)
- `devstub/` — headless repro harness (stubbed Plasma types for
  qmltestrunner + XWayland GPU pixel verification); generated PNGs are
  gitignored
- `tests/statdump.cpp` — CLI: print the 5 metrics for any image

License: GPL-3.0-or-later (vendored picker files: GPL-2.0-or-later, upstream)

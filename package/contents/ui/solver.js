// SPDX-FileCopyrightText: 2026 kirijin
// SPDX-License-Identifier: GPL-3.0-or-later
//
// Parameter solver — palette-coupled reimplementation of walltz's
// computeSmartAuto (~/src/walltz/walltz/src/WallpaperAnalyzer.cpp).
//
// Difference to walltz: targets are derived from the ACTIVE COLOR SCHEME
// (CalmNight / CalmDay), not fixed constants. Design invariant: the
// wallpaper may never out-saturate the UI palette.
//
// Pure functions only — node-testable.

.pragma library

function clamp(x, lo, hi) { return Math.min(hi, Math.max(lo, x)); }

// Shortest signed angular distance a->b in degrees, in (-180, 180].
function shortestAngle(a, b) {
    var d = (b - a) % 360;
    if (d > 180) d -= 360;
    if (d <= -180) d += 360;
    return d;
}

/// stats   — output of Metrics.computeStats
/// palette — { bgH, bgS, bgV, accentH, accentS, isDark }
/// strength— user multiplier 0..1 (0 = identity, 1 = full grading)
/// Returns { sigma, satMult, hueShift, brightness, overlayColor, overlayAlpha }
function solve(stats, palette, strength) {
    strength = clamp(strength, 0, 1);
    var srcSat = stats.meanSaturation;
    var srcL = stats.meanLuminance;

    // -- Saturation: pull toward 0.8x the scheme accent saturation.
    // Night accent #7DA2AD S=0.277 -> target 0.222; Day accent S=0.359 -> 0.287.
    var targetS = 0.8 * palette.accentS;
    var satMult;
    if (srcSat < 0.20) {
        satMult = 1.0;                     // near-achromatic: leave alone
    } else {
        satMult = clamp(targetS / Math.max(srcSat, 0.05), 0.35, 0.85);
    }
    satMult = 1.0 - strength * (1.0 - satMult);

    // -- Hue: rotate a FRACTION of the angular distance toward the scheme
    // background hue, capped at +/-15 degrees — slight, but perceptible on
    // a desaturated image (at 0.42 satMult a 10-deg shift was invisible).
    var hueShift = 0;
    if (stats.dominantHue >= 0) {
        hueShift = clamp(shortestAngle(stats.dominantHue, palette.bgH) * 0.3,
                         -15, 15);
    }
    hueShift *= strength;

    // -- Luminance: ONE-SIDED guard per scheme, so the grading never fights
    // the mood of the image. Dark scheme: only pull DOWN if the image is
    // brighter than the "slightly below surfaces" target (dark is calm —
    // never brighten). Light scheme: only lift dark images toward the
    // surfaces; an already-bright image stays.
    var targetL = palette.isDark
        ? Math.max(0.04, palette.bgV - 0.05)
        : Math.min(0.96, palette.bgV + 0.02);
    var brightness = 1.0;
    if (srcL > 0.01) {
        var over = srcL - targetL;
        if (palette.isDark && over > 0.03) {
            brightness = 1.0 + strength * (clamp(targetL / srcL, 0.7, 1.0) - 1.0);
        } else if (!palette.isDark && over < -0.03) {
            brightness = 1.0 + strength * (clamp(targetL / srcL, 0.7, 1.15) - 1.0);
        }
    }

    // -- Blur: edge-energy coupled, recalibrated for calmwall's half-res
    // chain. sigma is the full-res-equivalent Gaussian sigma: [3, 9] px.
    var sigma = (3 + stats.edgeEnergy * 6) * (0.35 + 0.65 * strength);

    // -- Overlay: unify into the scheme family using the scheme's OWN
    // background colour (palette-coupled, unlike walltz's fixed hexes).
    // Kept LOW: overlay stacks with the luminance guard, and the two
    // together are what read as "too dark".
    var overlayAlpha = clamp((0.10 + srcL * 0.20), 0.10, 0.25);
    if (!palette.isDark) overlayAlpha *= 0.5;  // light mode: whisper only
    overlayAlpha *= strength;

    return {
        sigma: sigma,
        satMult: satMult,
        hueShift: hueShift,
        brightness: brightness,
        overlayColor: palette.bgColor,   // unify into the scheme's own family
        overlayAlpha: overlayAlpha
    };
}

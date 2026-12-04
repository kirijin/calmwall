// SPDX-FileCopyrightText: 2026 kirijin
// SPDX-License-Identifier: GPL-3.0-or-later
//
// Image metrics — pure-JS port of walltz's WallpaperAnalyzer::analyseImage
// (~/src/walltz/walltz/src/WallpaperAnalyzer.cpp). Same 5 metrics, same
// colour model (HSV), same normalisations, so the parameter solver stays
// comparable with walltz's research-backed behaviour.
//
// Pure functions only: no Qt objects here, so node can unit-test this file.

.pragma library

// BT.601 perceived luminance, inputs 0-1
function _lum(r, g, b) {
    return 0.299 * r + 0.587 * g + 0.114 * b;
}

function _hsv(r, g, b) {
    var max = Math.max(r, g, b), min = Math.min(r, g, b);
    var d = max - min;
    var s = max > 1e-6 ? d / max : 0;
    var h = 0;
    if (d > 1e-6) {
        if (max === r) h = 60.0 * (((g - b) / d) % 6);
        else if (max === g) h = 60.0 * ((b - r) / d + 2);
        else h = 60.0 * ((r - g) / d + 4);
        if (h < 0) h += 360;
    }
    return { h: h, s: s, v: max };
}

// 5x5 Sobel kernels (same values as walltz)
var _sobelX = [
     2, 1, 0, -1, -2,
     3, 2, 0, -2, -3,
     4, 3, 0, -3, -4,
     3, 2, 0, -2, -3,
     2, 1, 0, -1, -2];
var _sobelY = [
     2, 3, 4, 3, 2,
     1, 2, 3, 2, 1,
     0, 0, 0, 0, 0,
    -1, -2, -3, -2, -1,
    -2, -3, -4, -3, -2];

/// pixels: Uint8ClampedArray/Uint8Array RGBA, w*h*4.
/// Returns { meanLuminance, meanSaturation, dominantHue, dominantHueWarm,
///           edgeEnergy, contrast }
function computeStats(pixels, w, h) {
    var stats = {
        meanLuminance: 0.5, meanSaturation: 0.5,
        dominantHue: -1, dominantHueWarm: false,
        edgeEnergy: 0.3, contrast: 0.2
    };
    var n = w * h;
    if (n === 0 || pixels.length < n * 4)
        return stats;

    var sumL = 0, sumS = 0, sumLsq = 0;
    var hueWts = [0,0,0,0,0,0,0,0,0,0,0,0];
    var gray = new Float32Array(n);

    var i, x, y;
    for (y = 0; y < h; ++y) {
        for (x = 0; x < w; ++x) {
            i = (y * w + x) * 4;
            var r = pixels[i] / 255, g = pixels[i+1] / 255, b = pixels[i+2] / 255;
            var L = _lum(r, g, b);
            gray[y * w + x] = L;
            sumL += L;
            sumLsq += L * L;
            var c = _hsv(r, g, b);
            sumS += c.s;
            if (c.s > 1e-6)
                hueWts[Math.min(11, Math.floor(c.h / 30))] += c.s;
        }
    }

    stats.meanLuminance = sumL / n;
    stats.meanSaturation = sumS / n;
    stats.contrast = Math.sqrt(Math.max(0, sumLsq / n - stats.meanLuminance * stats.meanLuminance));

    // Dominant hue: weighted 30-degree bins, need >=5% hue signal (walltz)
    var bestBin = -1, bestWt = 0;
    for (i = 0; i < 12; ++i) {
        if (hueWts[i] > bestWt) { bestWt = hueWts[i]; bestBin = i; }
    }
    if (bestBin >= 0 && bestWt > n * 0.05) {
        stats.dominantHue = bestBin * 30 + 15;
        stats.dominantHueWarm = bestBin < 2;   // 0-60 degrees
    }

    // Edge energy: Sobel 5x5 on grayscale (walltz normalisation)
    var edgeSum = 0, edgeCount = 0;
    for (y = 2; y < h - 2; ++y) {
        for (x = 2; x < w - 2; ++x) {
            var gx = 0, gy = 0;
            for (var ky = -2; ky <= 2; ++ky) {
                for (var kx = -2; kx <= 2; ++kx) {
                    var ki = (ky + 2) * 5 + (kx + 2);
                    var val = gray[(y + ky) * w + (x + kx)] * 255;
                    gx += val * _sobelX[ki];
                    gy += val * _sobelY[ki];
                }
            }
            edgeSum += Math.sqrt(gx * gx + gy * gy) / (255.0 * 4.0);
            ++edgeCount;
        }
    }
    stats.edgeEnergy = edgeCount > 0 ? Math.min(1.0, edgeSum / edgeCount) : 0.3;

    return stats;
}

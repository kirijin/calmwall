// SPDX-FileCopyrightText: 2026 kirijin
// SPDX-License-Identifier: GPL-3.0-or-later
//
// Unit tests for solver.js (pure functions).
// Run: node tests/test_solver.js
//
// Image-metrics tests moved to C++ (tests/test_analyzer.cpp) when analysis
// moved out of QML Canvas into CalmAnalyzer.
//
// Solver expectations are precomputed from the scheme anchors:
//   CalmNight: bg #2E3440 (H220 S0.28125 V0.25098), accent #7DA2AD
//              (H193.75 S0.27745) -> targetS = 0.8*0.27745 = 0.22196
//   CalmDay:   bg #E2E7EF, accent #526880 (S0.35938) -> targetS = 0.28750

const fs = require('fs');
const path = require('path');

function loadQmlJs(name, names) {
    // Strip QML-specific directives so node can eval the module.
    let src = fs.readFileSync(path.join(__dirname, '..', 'package',
        'contents', 'ui', name), 'utf8');
    src = src.replace(/^\s*\.pragma library\s*$/m, '');
    // Safe: src is a static, checked-in file from this repo (no user input).
    const exportsObj = {};
    const listing = names.map(n => `${n}: ${n}`).join(', ');
    (new Function('exports', src + `\n;Object.assign(exports, {${listing}});`))(exportsObj);
    return exportsObj;
}

const Solver = loadQmlJs('solver.js', ['solve', 'shortestAngle']);

let failures = 0;
function check(cond, what) {
    if (cond) { console.log('  ok  ' + what); }
    else { ++failures; console.log('  FAIL ' + what); }
}
function near(got, want, eps, what) {
    check(Math.abs(got - want) <= eps,
        `${what} (got ${got.toFixed(4)}, want ${want} ±${eps})`);
}

const CALM_NIGHT = { bgH: 220, bgS: 0.28125, bgV: 0.25098, accentH: 193.75,
                     accentS: 0.27745, accentV: 0.67843, isDark: true,
                     bgColor: '#2E3440' };
const CALM_DAY = { bgH: 216.92, bgS: 0.0544, bgV: 0.9373, accentH: 211.30,
                   accentS: 0.35938, accentV: 0.50196, isDark: false,
                   bgColor: '#E2E7EF' };

console.log('shortestAngle');
{
    near(Solver.shortestAngle(350, 10), 20, 1e-6, 'wrap 350->10 = +20');
    near(Solver.shortestAngle(10, 350), -20, 1e-6, 'wrap 10->350 = -20');
    near(Solver.shortestAngle(100, 100), 0, 1e-6, 'same hue = 0');
}

console.log('solver.js — invariants (property tests)');
{
    const cases = [
        { name: 'very dark img', stats: { meanLuminance: 0.02, meanSaturation: 0.5, dominantHue: 30, edgeEnergy: 0.5 } },
        { name: 'very vibrant img', stats: { meanLuminance: 0.7, meanSaturation: 0.95, dominantHue: 0, edgeEnergy: 0.9 } },
        { name: 'warm mid img', stats: { meanLuminance: 0.45, meanSaturation: 0.5, dominantHue: 40, edgeEnergy: 0.4 } },
        { name: 'cool mid img', stats: { meanLuminance: 0.45, meanSaturation: 0.5, dominantHue: 200, edgeEnergy: 0.4 } },
        { name: 'achromatic img', stats: { meanLuminance: 0.45, meanSaturation: 0.05, dominantHue: -1, edgeEnergy: 0.3 } },
    ];
    for (const pal of [CALM_NIGHT, CALM_DAY]) {
        for (const c of cases) {
            for (const strength of [0, 0.5, 1]) {
                const p = Solver.solve(c.stats, pal, strength);
                check(p.sigma >= 3 * 0.35 - 1e-9 && p.sigma <= 9 + 1e-9,
                    `${pal.isDark ? 'night':'day'} ${c.name} s=${strength}: sigma in [1.05,9] (${p.sigma.toFixed(2)})`);
                check(p.satMult >= 0.35 - 1e-9 && p.satMult <= 1.0 + 1e-9,
                    `${pal.isDark ? 'night':'day'} ${c.name} s=${strength}: satMult in [0.35,1] (${p.satMult.toFixed(3)})`);
                check(Math.abs(p.hueShift) <= 15 + 1e-9,
                    `${pal.isDark ? 'night':'day'} ${c.name} s=${strength}: |hueShift|<=15 (${p.hueShift.toFixed(2)})`);
                check(p.brightness >= 0.7 - 1e-9 && p.brightness <= 1.15 + 1e-9,
                    `${pal.isDark ? 'night':'day'} ${c.name} s=${strength}: brightness in [0.7,1.15] (${p.brightness.toFixed(3)})`);
                if (pal.isDark) {
                    check(p.brightness <= 1.0 + 1e-9,
                        `${c.name} s=${strength}: dark scheme never brightens (${p.brightness.toFixed(3)})`);
                }
                check(p.overlayAlpha >= 0 && p.overlayAlpha <= 0.25 + 1e-9,
                    `${pal.isDark ? 'night':'day'} ${c.name} s=${strength}: overlayAlpha<=0.25 (${p.overlayAlpha.toFixed(3)})`);
            }
        }
    }
}

console.log('solver.js — calibrated expectations');
{
    // Vibrant warm image, night scheme, full strength:
    const p = Solver.solve(
        { meanLuminance: 0.299, meanSaturation: 1.0, dominantHue: 0,
          edgeEnergy: 0.5, contrast: 0.1 }, CALM_NIGHT, 1.0);
    // targetS=0.22196, imgS=1.0 -> raw mult 0.222 -> clamped 0.35
    near(p.satMult, 0.35, 1e-6, 'vibrant: satMult clamps to 0.35');
    // hue 0 -> night bg 220: shortestAngle = -155 (wrap), *0.3 = -46.5
    // -> clamped to -15 (toward the cool side via magenta, shortest path)
    near(p.hueShift, -15, 1e-6, 'warm img hueShift clamps to -15');
    // targetL = 0.25098-0.05 = 0.20098; ratio 0.20098/0.299=0.672 -> 0.7
    near(p.brightness, 0.7, 1e-6, 'bright img darkened to floor 0.7');
    near(p.sigma, 6.0, 1e-6, 'edge 0.5 -> sigma 6.0');

    // Already-calm night image: near-achromatic cool, dark -> identity-ish
    const calm = Solver.solve(
        { meanLuminance: 0.15, meanSaturation: 0.15, dominantHue: 220,
          edgeEnergy: 0.2, contrast: 0.05 }, CALM_NIGHT, 1.0);
    near(calm.satMult, 1.0, 1e-6, 'near-achromatic img left alone');
    near(calm.hueShift, 0, 1e-6, 'already on-palette hue: no shift');
    near(calm.brightness, 1.0, 1e-6, 'in-band luminance untouched');

    // Zero strength = identity
    const id = Solver.solve(
        { meanLuminance: 0.7, meanSaturation: 0.95, dominantHue: 0,
          edgeEnergy: 0.9, contrast: 0.3 }, CALM_NIGHT, 0.0);
    near(id.satMult, 1.0, 1e-6, 'strength 0: satMult 1');
    near(id.hueShift, 0, 1e-6, 'strength 0: no hue shift');
    near(id.brightness, 1.0, 1e-6, 'strength 0: no brightness change');
    near(id.overlayAlpha, 0, 1e-6, 'strength 0: no overlay');

    // Day scheme: light wallpaper stays light, whisper overlay only
    const day = Solver.solve(
        { meanLuminance: 0.299, meanSaturation: 1.0, dominantHue: 0,
          edgeEnergy: 0.5, contrast: 0.1 }, CALM_DAY, 1.0);
    // targetL = 0.9373+0.02 = 0.9573; ratio = 3.2 -> clamped 1.15
    near(day.brightness, 1.15, 1e-6, 'day: dark img lifted to ceiling');
    check(day.overlayAlpha <= 0.13,
        `day overlay halved (${day.overlayAlpha.toFixed(3)})`);

    // Degenerate stats (what the broken Canvas used to feed):
    // blur MUST still be bounded and sane, but the solver may not invent
    // desaturation/hue for data it does not have.
    const deg = Solver.solve(
        { meanLuminance: 0, meanSaturation: 0, dominantHue: -1,
          edgeEnergy: 0, contrast: 0 }, CALM_NIGHT, 1.0);
    near(deg.satMult, 1.0, 1e-6, 'degenerate stats: satMult 1 (no data)');
    near(deg.hueShift, 0, 1e-6, 'degenerate stats: no hue shift');
    near(deg.brightness, 1.0, 1e-6, 'degenerate stats: brightness 1');
    near(deg.sigma, 3.0, 1e-6, 'degenerate stats: sigma 3 (bounded)');
}

process.exit(failures ? 1 : 0);

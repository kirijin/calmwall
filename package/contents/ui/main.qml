// SPDX-FileCopyrightText: 2026 kirijin
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Effects
import org.kde.plasma.plasmoid
import "lib" as CalmLib
import "solver.js" as Solver

WallpaperItem {
    id: root

    readonly property string sourcePath: configuration.Image || ""
    // Full research mode is the only mode: the solver's clamps carry the
    // entire walltz calibration. Mood presets (walltz Serenity/Focus-style
    // curves) would plug in here as alternate strength/solver profiles.
    readonly property real strength: 1.0

    // grading targets (animated on change)
    property real blurSigma: 0
    property real satMult: 1
    property real hueShiftDeg: 0
    property real brightness: 1
    property real overlayAlpha: 0

    property var lastStats: null
    property var appliedParams: null

    Timer {
        id: regradeTimer
        interval: 50
        onTriggered: root.doRegrade()
    }

    Behavior on satMult { NumberAnimation { duration: 500 } }
    Behavior on hueShiftDeg { NumberAnimation { duration: 500 } }
    Behavior on brightness { NumberAnimation { duration: 500 } }
    Behavior on overlayAlpha { NumberAnimation { duration: 500 } }
    Behavior on blurSigma { NumberAnimation { duration: 500 } }

    function paletteObject() {
        return {
            bgH: paletteSource.bgH,
            bgS: paletteSource.bgS,
            bgV: paletteSource.bgV,
            accentS: paletteSource.accentS,
            isDark: paletteSource.isDark,
            bgColor: paletteSource.bg
        };
    }

    // Debounced entry point: bursts (scheme switch, image load, config
    // writes) coalesce into one solve.
    function regrade() {
        regradeTimer.restart()
    }

    // Convergence guard: if the solver output equals what is already
    // applied, stop. No signal storm (e.g. kdeglobals feedback from the
    // desktop itself) can loop the solver past this fixed point.
    function doRegrade() {
        if (!lastStats)
            return;
        const p = Solver.solve(lastStats, paletteObject(), strength);
        const cur = appliedParams;
        if (cur
            && Math.abs(cur.sigma - p.sigma) < 0.01
            && Math.abs(cur.satMult - p.satMult) < 0.001
            && Math.abs(cur.hueShift - p.hueShift) < 0.01
            && Math.abs(cur.brightness - p.brightness) < 0.001
            && Math.abs(cur.overlayAlpha - p.overlayAlpha) < 0.001) {
            return;
        }
        appliedParams = p;
        blurSigma = p.sigma;
        satMult = p.satMult;
        hueShiftDeg = p.hueShift;
        brightness = p.brightness;
        overlayAlpha = p.overlayAlpha;
    }

    CalmLib.CalmPaletteSource {
        id: paletteSource
        onPaletteChanged: root.regrade()
    }

    // Metrics in C++ (walltz port): deterministic, unit-tested, and immune
    // to the QML Canvas paint→painted→repaint stack overflow that crashed
    // plasmashell. Analyzes the source file directly at 64×64 cover-crop.
    CalmLib.CalmAnalyzer {
        id: analyzer
    }

    // Fallback surface when no image is set: the scheme's own background,
    // so even the empty state is palette-consistent.
    Rectangle {
        anchors.fill: parent
        color: paletteSource.bg
        visible: root.sourcePath === ""
    }

    // Supersampled decode (2× physical res): the codec area-averages the
    // 6240-px source down to 2×, then the mipmapped sampling pass trilinearly
    // filters the last 2:1 step — no linear-only aliasing, no detail ceiling.
    Image {
        id: displayImage
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        visible: false
        source: root.sourcePath
        sourceSize: Qt.size(
            Math.max(1, root.width * 2 * Screen.devicePixelRatio),
            Math.max(1, root.height * 2 * Screen.devicePixelRatio))
        cache: false
        onStatusChanged: {
            if (status === Image.Ready)
                root.reanalyze()
        }
    }

    // Mipmapped sampling pass: captures the supersampled image at physical
    // res with generated mipmaps + trilinear filtering — hardware-quality
    // downscale, alias-free sampling for everything downstream.
    ShaderEffectSource {
        id: sampledSource
        sourceItem: displayImage
        visible: false
        smooth: true
        mipmap: true
        textureSize: Qt.size(
            Math.max(1, root.width * Screen.devicePixelRatio),
            Math.max(1, root.height * Screen.devicePixelRatio))
    }

    function reanalyze() {
        if (root.sourcePath === "")
            return;
        const stats = analyzer.analyze(root.sourcePath);
        if (stats.error !== undefined) {
            console.warn("calmwall: analysis failed:", stats.error);
            return;
        }
        root.lastStats = stats;
        root.regrade();
    }

    // Qt's optimized effect: internally-downsampled blur + saturation in
    // ONE shader (research: Path A). Maps our solver outputs:
    //   blur ∈ [0,1] over σ 3..9; blurMax 48 px → σ 5.5 lands at ~20 px
    //   radius (user-calibrated: 10 px read as unpleasant, ~20 as right)
    //   saturation −1 = grayscale, 0 = unchanged → satMult−1
    // NOTE: no `visible` gates — MultiEffect manages its own visibility
    // internally (a bound gate evaluates false under grab/qmltestrunner
    // and dead-ends the whole chain). Empty state: it renders nothing and
    // the fallback shows through; overlay alpha is 0 there anyway.
    MultiEffect {
        id: mfx
        anchors.fill: parent
        source: sampledSource
        autoPaddingEnabled: false
        blurEnabled: true
        blurMax: 48
        blur: Math.max(0, Math.min(1, (root.blurSigma - 3) / 6))
        saturation: root.satMult - 1
    }

    ShaderEffectSource {
        id: hueSource
        sourceItem: mfx
        visible: false
        smooth: true
    }

    // Hue rotation toward the scheme family + dither, one cheap pass.
    // (MultiEffect has no hue rotation; overlay is a plain Rectangle.)
    ShaderEffect {
        anchors.fill: parent
        readonly property var tex: hueSource
        property real hueShift: root.hueShiftDeg * Math.PI / 180
        property real brightness: root.brightness
        vertexShader: "shaders/grade.vert.qsb"
        fragmentShader: "shaders/grade.frag.qsb"
    }

    // Unifying overlay toward the scheme background — a plain Rectangle,
    // no shader pass needed.
    Rectangle {
        anchors.fill: parent
        color: paletteSource.bg
        opacity: root.overlayAlpha
    }
}

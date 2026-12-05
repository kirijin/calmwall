// SPDX-FileCopyrightText: 2026 kirijin
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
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

    // Quarter-resolution decode: bounds texture memory and pre-blurs,
    // which is invisible under sigma >= 4 and cheap on the 780M.
    Image {
        id: displayImage
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        visible: false
        source: root.sourcePath
        sourceSize: Qt.size(Math.max(1, root.width / 4),
                            Math.max(1, root.height / 4))
        cache: false
        onStatusChanged: {
            if (status === Image.Ready)
                root.reanalyze()
        }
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

    // ── render chain: downsample → blurH → blurV → grade ────────────────
    ShaderEffectSource {
        id: preBlur
        sourceItem: displayImage
        visible: false
        smooth: true
        textureSize: Qt.size(Math.max(1, root.width / 4),
                             Math.max(1, root.height / 4))
    }

    ShaderEffect {
        id: blurH
        anchors.fill: parent
        visible: false
        readonly property var tex: preBlur
        property vector2d direction: Qt.vector2d(
            4 / Math.max(1, root.width), 0)
        property real sigma: Math.min(3.25, Math.max(0.3, root.blurSigma / 4))
        vertexShader: "shaders/blur.vert.qsb"
        fragmentShader: "shaders/blur.frag.qsb"
    }

    ShaderEffectSource {
        id: midBlur
        sourceItem: blurH
        visible: false
        smooth: true
        textureSize: preBlur.textureSize
    }

    ShaderEffect {
        id: blurV
        anchors.fill: parent
        visible: false
        readonly property var tex: midBlur
        property vector2d direction: Qt.vector2d(
            0, 4 / Math.max(1, root.height))
        property real sigma: blurH.sigma
        vertexShader: "shaders/blur.vert.qsb"
        fragmentShader: "shaders/blur.frag.qsb"
    }

    ShaderEffectSource {
        id: postBlur
        sourceItem: blurV
        visible: false
        smooth: true
        textureSize: preBlur.textureSize
    }

    ShaderEffect {
        anchors.fill: parent
        visible: root.sourcePath !== ""
                 && displayImage.status === Image.Ready
        readonly property var tex: postBlur
        property real satMult: root.satMult
        property real hueShift: root.hueShiftDeg * Math.PI / 180
        property real brightness: root.brightness
        property color overlayColor: Qt.rgba(
            paletteSource.bg.r, paletteSource.bg.g, paletteSource.bg.b,
            root.overlayAlpha)
        vertexShader: "shaders/grade.vert.qsb"
        fragmentShader: "shaders/grade.frag.qsb"
    }
}

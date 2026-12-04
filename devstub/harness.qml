// SPDX-FileCopyrightText: 2026 kirijin
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import org.kde.plasma.plasmoid
import "lib" as CalmLib
import "metrics.js" as Metrics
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
    var depth = 0
    function doRegrade() {
        depth += 1
        console.log("doRegrade depth:", depth)
        if (depth > 5) { depth -= 1; return }   // recursion tripwire
        if (!lastStats)
            { depth -= 1; return }
        const p = Solver.solve(lastStats, paletteObject(), strength);
        console.log("HARNESS stats:", JSON.stringify(lastStats));
        console.log("HARNESS params:", JSON.stringify(p));
        const cur = appliedParams;
        if (cur
            && Math.abs(cur.sigma - p.sigma) < 0.01
            && Math.abs(cur.satMult - p.satMult) < 0.001
            && Math.abs(cur.hueShift - p.hueShift) < 0.01
            && Math.abs(cur.brightness - p.brightness) < 0.001
            && Math.abs(cur.overlayAlpha - p.overlayAlpha) < 0.001) {
            depth -= 1
            return;
        }
        appliedParams = p;
        blurSigma = p.sigma;
        satMult = p.satMult;
        hueShiftDeg = p.hueShift;
        brightness = p.brightness;
        overlayAlpha = p.overlayAlpha;
        depth -= 1
    }

    CalmLib.CalmPaletteSource {
        id: paletteSource
        onPaletteChanged: root.regrade()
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
    }

    // ── analysis path: 64x64 readback → walltz metrics → solver ─────────
    Image {
        id: analysisImage
        source: root.sourcePath
        sourceSize: Qt.size(64, 64)
        visible: false
        onStatusChanged: {
            if (status === Image.Ready)
                analysisCanvas.requestPaint()
        }
    }

    Canvas {
        id: analysisCanvas
        // Must be RENDERED for requestPaint() to complete — a visible:false
        // Canvas never paints, so metrics would never compute. z:-1 keeps it
        // permanently under the fallback Rectangle / graded output.
        z: -1
        width: 64
        height: 64
        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, 64, 64);
            // Replicate the display Image's PreserveAspectCrop (center-crop
            // cover) so metrics are computed on the framing actually shown,
            // not on a stretched aspect-fit thumbnail.
            const iw = analysisImage.implicitWidth;
            const ih = analysisImage.implicitHeight;
            if (iw <= 0 || ih <= 0) {
                ctx.drawImage(analysisImage, 0, 0, 64, 64);
                return;
            }
            const s = Math.max(64 / iw, 64 / ih);
            const dw = iw * s, dh = ih * s;
            ctx.drawImage(analysisImage, (64 - dw) / 2, (64 - dh) / 2, dw, dh);
        }
        onPainted: {
            if (analysisImage.status !== Image.Ready)
                return;
            const ctx = getContext("2d");
            const data = ctx.getImageData(0, 0, 64, 64);
            root.lastStats = Metrics.computeStats(data.data, 64, 64);
            root.regrade();
        }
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
        property real sigma: Math.min(5, Math.max(0.3, root.blurSigma / 4))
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

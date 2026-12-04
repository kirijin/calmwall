// Shader uniform isolation sweep on a flat pure-red source.
// T1 satMult=0    -> expect exact grayscale (luma,luma,luma)
// T2 identity     -> expect (255,0,0)
// T3 hueShift 20° -> expect visible hue rotation, blue > 0
// T4 overlay 0.5  -> expect strong pull toward scheme bg
import QtQuick
import QtTest

TestCase {
    id: tc
    name: "shaderSweep"
    width: 400
    height: 300

    Loader {
        id: l
        anchors.fill: parent
        source: "main.qml"
        onLoaded: {
            l.item.width = Qt.binding(function() { return tc.width })
            l.item.height = Qt.binding(function() { return tc.height })
        }
    }

    function setUniforms(sat, hueDeg, bright, overlay) {
        l.item.satMult = sat
        l.item.hueShiftDeg = hueDeg
        l.item.brightness = bright
        l.item.overlayAlpha = overlay
        l.item.blurSigma = 0
    }

    function grabTo(name) {
        wait(700)   // let Behaviors settle
        l.item.grabToImage(function(result) {
            result.saveToFile("/home/pavel/src/calmwall/devstub/sweep_" + name + ".png")
            console.info("saved sweep_" + name)
        })
        wait(500)
    }

    function test_sweep() {
        wait(1500)  // initial load + regrade
        setUniforms(0.0, 0, 1.0, 0.0);   grabTo("t1")
        setUniforms(1.0, 0, 1.0, 0.0);   grabTo("t2")
        setUniforms(1.0, 20, 1.0, 0.0);  grabTo("t3")
        setUniforms(1.0, 0, 1.0, 0.5);   grabTo("t4")
        verify(true)
    }
}

import QtQuick
Item {
    // Stub: fixed realistic stats so the QML path can be exercised headless.
    function analyze(url) {
        return { meanLuminance: 0.35, meanSaturation: 0.65,
                 dominantHue: 20, dominantHueWarm: true,
                 edgeEnergy: 0.5, contrast: 0.25 }
    }
}

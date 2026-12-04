import QtQuick
Item {
    function analyze(url) {
        return { meanLuminance: 0.299, meanSaturation: 1.0,
                 dominantHue: 15, dominantHueWarm: true,
                 edgeEnergy: 0, contrast: 0 }
    }
}

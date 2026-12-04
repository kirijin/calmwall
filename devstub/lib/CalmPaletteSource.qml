import QtQuick
QtObject {
    readonly property string schemeName: "CalmNight"
    readonly property color bg: "#2E3440"
    readonly property double bgH: 220.0
    readonly property double bgS: 0.28125
    readonly property double bgV: 0.25098
    readonly property double accentH: 193.75
    readonly property double accentS: 0.27745
    readonly property bool isDark: true
    signal paletteChanged()
}

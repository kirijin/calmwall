import QtQuick
Item {
    id: root
    // Stub of Plasma's WallpaperItem. configuration is a plain JS object so
    // capitalised config keys (matching main.xml entries) are accessible —
    // QML property declarations may not start with an upper case letter.
    readonly property var configuration: ({
        Image: "/home/pavel/src/calmwall/devstub/test.ppm"
    })
}

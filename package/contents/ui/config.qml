// SPDX-FileCopyrightText: 2026 kirijin
// SPDX-License-Identifier: GPL-3.0-or-later
//
// Config page mirroring the stock Image wallpaper chooser: a thumbnail
// grid fed by the same ImageBackend model (default wallpaper dirs +
// previously added custom images), plus an add-image button. Grading is
// automatic — no strength or per-image controls by design.

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import QtQuick.Dialogs
import org.kde.plasma.wallpapers.image as PlasmaWallpaper
import org.kde.kitemmodels as KItemModels
import org.kde.kirigami as Kirigami

ColumnLayout {
    id: configRoot

    property string cfg_ImagePath: ""

    spacing: Kirigami.Units.smallSpacing

    PlasmaWallpaper.ImageBackend {
        id: backend
        renderingMode: PlasmaWallpaper.ImageBackend.SingleImage
    }

    // Same sorted gallery the stock picker shows.
    KItemModels.KSortFilterProxyModel {
        id: sortedModel
        sortRole: Qt.DisplayRole
        sortCaseSensitivity: Qt.CaseInsensitive
        sortColumn: 0
        sourceModel: backend.wallpaperModel
    }

    QQC2.ScrollView {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredHeight: Kirigami.Units.gridUnit * 14

        GridView {
            id: grid
            clip: true
            cellWidth: Kirigami.Units.gridUnit * 8
            cellHeight: Kirigami.Units.gridUnit * 5
            model: sortedModel

            delegate: Item {
                width: grid.cellWidth
                height: grid.cellHeight

                Rectangle {
                    id: thumb
                    anchors.fill: parent
                    anchors.margins: Kirigami.Units.smallSpacing
                    color: Kirigami.Theme.backgroundColor
                    readonly property bool selected:
                        model.source === configRoot.cfg_ImagePath
                    border.color: selected ? Kirigami.Theme.highlightColor
                                           : Kirigami.Theme.backgroundColor
                    border.width: selected ? 2 : 0

                    Image {
                        anchors.fill: parent
                        fillMode: Image.PreserveAspectCrop
                        source: model.source
                        sourceSize: Qt.size(width, height)
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: configRoot.cfg_ImagePath = model.source
                    }
                }
            }
        }
    }

    QQC2.Button {
        icon.name: "list-add"
        text: i18n("Add image…")
        onClicked: fileDialog.open()
    }

    FileDialog {
        id: fileDialog
        nameFilters: [i18n("Images (*.png *.jpg *.jpeg *.webp)")]
        onAccepted: {
            const url = selectedFile.toString();
            backend.addUsersWallpaper(url);
            configRoot.cfg_ImagePath = url;
        }
    }
}

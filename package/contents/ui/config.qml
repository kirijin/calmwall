// SPDX-FileCopyrightText: 2026 kirijin
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import org.kde.kirigami as Kirigami

Kirigami.FormLayout {
    id: configRoot

    property string cfg_ImagePath: ""
    property real cfg_Strength: 0.8

    TextField {
        id: imageField
        Kirigami.FormData.label: i18n("Image:")
        text: configRoot.cfg_ImagePath
        onTextChanged: configRoot.cfg_ImagePath = text
    }

    Button {
        text: i18n("Choose image…")
        icon.name: "document-open"
        onClicked: imageDialog.open()
    }

    FileDialog {
        id: imageDialog
        nameFilters: [i18n("Images (*.png *.jpg *.jpeg *.webp)")]
        onAccepted: {
            configRoot.cfg_ImagePath = selectedFile.toString();
            imageField.text = selectedFile.toString();
        }
    }

    SpinBox {
        id: strengthSpin
        Kirigami.FormData.label: i18n("Strength:")
        from: 0
        to: 100
        stepSize: 5
        textFromValue: value => value + "%"
        valueFromText: text => parseInt(text) || 0
        readonly property int percent: Math.round(configRoot.cfg_Strength * 100)
        onPercentChanged: value = percent
        onValueChanged: configRoot.cfg_Strength = value / 100
        Component.onCompleted: value = percent
    }
}

/*
    Vendored from plasma-workspace org.kde.image contents/ui/config.qml and
    adapted for calmwall: single-image picker only, no color/slideshow/dynamic
    sections. Config key is "Image", same as the stock plugin.
    SPDX-FileCopyrightText: 2013 Marco Martin <mart@kde.org>
    SPDX-FileCopyrightText: 2014 Kai Uwe Broulik <kde@privat.broulik.de>
    SPDX-FileCopyrightText: 2019 David Redondo <kde@david-redondo.de>
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls as QtControls2
import QtQuick.Layouts
import org.kde.plasma.wallpapers.image as PlasmaWallpaper
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami

ColumnLayout {
    id: root

    property var configDialog
    property var wallpaperConfiguration: wallpaper.configuration
    property var parentLayout
    property var screenSize: Qt.size(Screen.width, Screen.height)

    property string cfg_Image
    property string cfg_ImageDefault

    signal configurationChanged()
    signal wallpaperBrowseCompleted()

    onScreenSizeChanged: function() {
        if (thumbnailsLoader.item) {
            thumbnailsLoader.item.screenSize = root.screenSize;
        }
    }

    function saveConfig() {
        imageWallpaper.wallpaperModel.commitAddition();
        imageWallpaper.wallpaperModel.commitDeletion();
        wallpaperConfiguration.PreviewImage = "null"; // internal, no need to save to file
    }

    function openChooserDialog() {
        const dialogComponent = Qt.createComponent("AddFileDialog.qml");
        dialogComponent.createObject(root);
        dialogComponent.destroy();
    }

    function selectWallpaper(wallpaper: string, selectors: list<string>): void {
        cfg_Image = imageWallpaper.makeWallpaperUrl(wallpaper, selectors);
        wallpaperConfiguration.PreviewImage = cfg_Image;
    }

    PlasmaWallpaper.ImageBackend {
        id: imageWallpaper
        renderingMode: PlasmaWallpaper.ImageBackend.SingleImage
        targetSize: {
            // Lock screen configuration case
            return Qt.size(root.screenSize.width * Screen.devicePixelRatio, root.screenSize.height * Screen.devicePixelRatio)
        }

        onSettingsChanged: root.configurationChanged()
    }

    Component.onDestruction: {
        if (wallpaperConfiguration)
            wallpaperConfiguration.PreviewImage = "null";
    }

    Loader {
        id: thumbnailsLoader
        Layout.fillWidth: true
        Layout.fillHeight: true
        source: "ThumbnailsComponent.qml"
        onLoaded: item.screenSize = root.screenSize
    }
}

// SPDX-FileCopyrightText: 2026 kirijin
// SPDX-License-Identifier: GPL-3.0-or-later
#include "palette.h"

#include <QtQml/QQmlExtensionPlugin>
#include <QtQml/QQmlEngine>

class CalmWallPlugin : public QQmlExtensionPlugin
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QQmlEngineExtensionInterface_iid)
public:
    void registerTypes(const char *uri) override
    {
        qmlRegisterType<CalmPaletteSource>(uri, 1, 0, "CalmPaletteSource");
    }
};

#include "plugin.moc"

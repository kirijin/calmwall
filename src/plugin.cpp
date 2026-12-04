// SPDX-FileCopyrightText: 2026 kirijin
// SPDX-License-Identifier: GPL-3.0-or-later
#include "analyzer.h"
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
        qmlRegisterType<CalmAnalyzer>(uri, 1, 0, "CalmAnalyzer");
    }
};

#include "plugin.moc"

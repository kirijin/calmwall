// SPDX-FileCopyrightText: 2026 kirijin
// SPDX-License-Identifier: GPL-3.0-or-later
#include "palette.h"

#include <KConfig>
#include <KConfigGroup>
#include <KConfigWatcher>
#include <KSharedConfig>

#include <QColor>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QStandardPaths>
#include <QStringList>

/// Parse KDE .colors colour entries ("r,g,b" / "r,g,b,a" / "#hex").
/// Manual by design: readEntry<QColor> needs KConfigGui's delegate; a plain
/// string parse keeps the seam dependency-light and test-deterministic.
static QColor parseColor(const QString &s)
{
    const QString t = s.trimmed();
    if (t.startsWith(u'#'))
        return QColor::fromString(t);
    const QStringList parts = t.split(u',');
    bool okR = false, okG = false, okB = false, okA = false;
    if (parts.size() >= 3) {
        const int r = parts[0].trimmed().toInt(&okR);
        const int g = parts[1].trimmed().toInt(&okG);
        const int b = parts[2].trimmed().toInt(&okB);
        if (okR && okG && okB) {
            int a = 255;
            if (parts.size() >= 4)
                a = parts[3].trimmed().toInt(&okA);
            return QColor(r, g, b, okA || parts.size() < 4 ? a : 255);
        }
    }
    return QColor();
}

PaletteData readPalette(const QString &path)
{
    PaletteData d;

    if (path.isEmpty() || !QFile::exists(path))
        return d;

    KConfig scheme(path, KConfig::SimpleConfig);

    const KConfigGroup win = scheme.group("Colors:Window");
    d.windowBg = parseColor(win.readEntry("BackgroundNormal", QString()));
    d.windowFg = parseColor(win.readEntry("ForegroundNormal", QString()));

    const KConfigGroup sel = scheme.group("Colors:Selection");
    d.selectionBg = parseColor(sel.readEntry("BackgroundNormal", QString()));

    // Missing/invalid entries: degrade to the struct defaults (calm night),
    // never to black. Defaults live ONLY in PaletteData's declaration.
    if (!d.windowBg.isValid())
        d.windowBg = PaletteData{}.windowBg;
    if (!d.windowFg.isValid())
        d.windowFg = PaletteData{}.windowFg;
    if (!d.selectionBg.isValid())
        d.selectionBg = d.windowBg;

    d.schemeName = QFileInfo(path).completeBaseName();

    const double bgH = d.windowBg.hueF() < 0 ? 0.0 : d.windowBg.hueF() * 360.0;
    const double acH = d.selectionBg.hueF() < 0 ? 0.0 : d.selectionBg.hueF() * 360.0;
    d.bgH = bgH;
    d.bgS = d.windowBg.saturationF();
    d.bgV = d.windowBg.valueF();
    d.accentH = acH;
    d.accentS = d.selectionBg.saturationF();
    d.accentV = d.selectionBg.valueF();
    d.isDark = d.bgV < 0.5;
    return d;
}

QString findSchemePath(const QString &schemeName)
{
    if (schemeName.isEmpty())
        return {};

    QStringList dirs;
    const QString dataHome = QStandardPaths::writableLocation(
        QStandardPaths::GenericDataLocation);
    dirs << dataHome + "/color-schemes";
    dirs << "/usr/share/color-schemes";
    dirs << "/usr/local/share/color-schemes";

    for (const QString &dir : dirs) {
        const QString path = dir + "/" + schemeName + ".colors";
        if (QFile::exists(path))
            return path;
    }
    return {};
}

CalmPaletteSource::CalmPaletteSource(QObject *parent)
    : QObject(parent)
{
    auto global = KSharedConfig::openConfig("kdeglobals");
    m_watcher = KConfigWatcher::create(global);

    connect(m_watcher.data(), &KConfigWatcher::configChanged, this,
            [this](const KConfigGroup &group, const QByteArrayList &names) {
        if (group.name() != QLatin1String("General"))
            return;
        // ColorSchemeHash changes on in-place scheme edits, ColorScheme on
        // scheme switches — react to both.
        for (const QByteArray &n : names) {
            if (n == "ColorScheme" || n == "ColorSchemeHash") {
                reload();
                return;
            }
        }
    });

    reload();
}

void CalmPaletteSource::reload()
{
    KConfig globals("kdeglobals", KConfig::NoGlobals);
    const KConfigGroup general = globals.group("General");
    static const QString kDefaultScheme = QStringLiteral("CalmNight");
    const QString schemeName = general.readEntry("ColorScheme", kDefaultScheme);

    const PaletteData next = readPalette(findSchemePath(schemeName));
    PaletteData old = m_data;
    if (next.schemeName.isEmpty()) {
        // Scheme file missing (e.g. custom name with no file): keep current
        // palette, just record the name. Wrong-but-safe beats blank desktop.
        m_data.schemeName = schemeName;
    } else {
        m_data = next;
    }
    // Emit ONLY on an actual change: kdeglobals is written for many reasons
    // (accent-from-wallpaper, toolkits); re-emitting on every touch invites
    // signal feedback into the grading path.
    if (old.schemeName != m_data.schemeName || old.windowBg != m_data.windowBg
        || old.windowFg != m_data.windowFg
        || old.selectionBg != m_data.selectionBg) {
        emit paletteChanged();
    }
}

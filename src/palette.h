// SPDX-FileCopyrightText: 2026 kirijin
// SPDX-License-Identifier: GPL-3.0-or-later
#ifndef CALMPALETTE_H
#define CALMPALETTE_H

#include <QColor>
#include <QObject>
#include <QString>

#include <KConfigWatcher>

/// Snapshot of the calm-relevant anchors of the active color scheme.
/// Hue/Sat/Val are plain HSV (0-1, hue degrees) — the SAME colour model
/// walltz's WallpaperAnalyzer uses, so solver.js stays consistent.
struct PaletteData
{
    /// Single source of calm defaults (Calm Night / Nord family).
    static constexpr int kDefBg[3] = { 46, 52, 64 };     // #2E3440
    static constexpr int kDefFg[3] = { 216, 222, 233 };  // #D8DEE9

    QString schemeName;
    QColor windowBg{kDefBg[0], kDefBg[1], kDefBg[2]};
    QColor windowFg{kDefFg[0], kDefFg[1], kDefFg[2]};
    QColor selectionBg{kDefBg[0], kDefBg[1], kDefBg[2]};

    double bgH = 220.0, bgS = 0.28, bgV = 0.25;
    double accentH = 194.0, accentS = 0.28, accentV = 0.68;
    bool isDark = true;
};

/// Locate <scheme>.colors in $XDG_DATA_HOME/color-schemes, ~/.local/share/
/// color-schemes, /usr/share/color-schemes. Returns empty string if absent.
QString findSchemePath(const QString &schemeName);

/// Parse a .colors file into PaletteData. Never fails hard: missing groups
/// fall back to the struct defaults (calm night values), so a malformed
/// scheme degrades to "wrong but safe", never to a black desktop.
PaletteData readPalette(const QString &path);

/// Live palette source for QML. Watches kdeglobals [General] ColorScheme /
/// ColorSchemeHash via KConfigWatcher and re-reads the scheme file on change.
class CalmPaletteSource : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString schemeName READ schemeName NOTIFY paletteChanged)
    Q_PROPERTY(QColor bg READ bg NOTIFY paletteChanged)
    Q_PROPERTY(QColor accent READ accent NOTIFY paletteChanged)
    Q_PROPERTY(double bgH READ bgH NOTIFY paletteChanged)
    Q_PROPERTY(double bgS READ bgS NOTIFY paletteChanged)
    Q_PROPERTY(double bgV READ bgV NOTIFY paletteChanged)
    Q_PROPERTY(double accentH READ accentH NOTIFY paletteChanged)
    Q_PROPERTY(double accentS READ accentS NOTIFY paletteChanged)
    // NOTE: accentH/accentV are kept as part of the tested palette snapshot
    // (solver currently uses accentS only); the QML payload carries accentS.
    Q_PROPERTY(bool isDark READ isDark NOTIFY paletteChanged)

public:
    explicit CalmPaletteSource(QObject *parent = nullptr);

    QString schemeName() const { return m_data.schemeName; }
    QColor bg() const { return m_data.windowBg; }
    QColor accent() const { return m_data.selectionBg; }
    double bgH() const { return m_data.bgH; }
    double bgS() const { return m_data.bgS; }
    double bgV() const { return m_data.bgV; }
    double accentH() const { return m_data.accentH; }
    double accentS() const { return m_data.accentS; }
    bool isDark() const { return m_data.isDark; }

    const PaletteData &data() const { return m_data; }

signals:
    void paletteChanged();

private:
    void reload();

    PaletteData m_data;
    KConfigWatcher::Ptr m_watcher;
};

#endif

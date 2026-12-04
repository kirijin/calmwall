// SPDX-FileCopyrightText: 2026 kirijin
// SPDX-License-Identifier: GPL-3.0-or-later
//
// Image metrics in C++, ported from walltz's WallpaperAnalyzer
// (~/src/walltz/walltz/src/WallpaperAnalyzer.cpp). Same 5 metrics, same
// colour model (HSV), same normalisations. Lives in C++ because QML
// Canvas getImageData proved re-entrant (paint→painted→repaint stack
// overflow) and Canvas drawImage silently produced empty pixels.
#ifndef CALMANALYZER_H
#define CALMANALYZER_H

#include <QColor>
#include <QImage>
#include <QObject>
#include <QUrl>
#include <QVariantMap>

struct ImageStats
{
    double meanLuminance = 0.5;
    double meanSaturation = 0.5;
    double dominantHue = -1.0;
    bool dominantHueWarm = false;
    double edgeEnergy = 0.3;
    double contrast = 0.2;
};

/// Analyse a wallpaper image. Downsamples to at most 64x64 with the SAME
/// center-crop (cover) framing the display Image uses, then extracts the
/// 5 metrics.
ImageStats analyzeImage(const QImage &image);

/// QML-facing analyzer: analyze(url) -> QVariantMap with the stats above.
class CalmAnalyzer : public QObject
{
    Q_OBJECT
public:
    explicit CalmAnalyzer(QObject *parent = nullptr);

    Q_INVOKABLE QVariantMap analyze(const QUrl &imageUrl) const;
};

#endif

// SPDX-FileCopyrightText: 2026 kirijin
// SPDX-License-Identifier: GPL-3.0-or-later
#include "analyzer.h"

#include <QImageReader>
#include <QtMath>
#include <cmath>

// ── Helpers (same math as walltz WallpaperAnalyzer.cpp) ─────────────

static inline double lum(double r, double g, double b)
{
    return 0.299 * r + 0.587 * g + 0.114 * b;
}

static double hueDeg(double r, double g, double b, double sat, double &outWeight)
{
    outWeight = 0;
    if (sat < 1e-6)
        return 0;
    const double max = qMax(r, qMax(g, b));
    const double min = qMin(r, qMin(g, b));
    const double delta = max - min;
    if (qFuzzyCompare(delta, 0.0))
        return 0;
    double h = 0;
    if (qFuzzyCompare(max, r))
        h = 60.0 * std::fmod((g - b) / delta, 6.0);
    else if (qFuzzyCompare(max, g))
        h = 60.0 * ((b - r) / delta + 2.0);
    else
        h = 60.0 * ((r - g) / delta + 4.0);
    if (h < 0)
        h += 360.0;
    outWeight = sat;
    return h;
}

static const int s_sobelX[25] = {
    2, 1, 0, -1, -2,
    3, 2, 0, -2, -3,
    4, 3, 0, -3, -4,
    3, 2, 0, -2, -3,
    2, 1, 0, -1, -2,
};
static const int s_sobelY[25] = {
     2,  3,  4,  3,  2,
     1,  2,  3,  2,  1,
     0,  0,  0,  0,  0,
    -1, -2, -3, -2, -1,
    -2, -3, -4, -3, -2,
};

ImageStats analyzeImage(const QImage &image)
{
    ImageStats stats;
    if (image.isNull())
        return stats;

    const int w = image.width();
    const int h = image.height();
    if (w <= 0 || h <= 0)
        return stats;

    QImage thumb = image;
    if (w > 64 || h > 64) {
        // Cover-scale (PreserveAspectCrop framing) then center-crop.
        const double scale = qMax(64.0 / w, 64.0 / h);
        const int sw = qMax(64, qCeil(w * scale));
        const int sh = qMax(64, qCeil(h * scale));
        QImage scaled = image.scaled(sw, sh, Qt::IgnoreAspectRatio,
                                     Qt::SmoothTransformation);
        const int cx = (scaled.width() - 64) / 2;
        const int cy = (scaled.height() - 64) / 2;
        thumb = scaled.copy(cx, cy, 64, 64);
    }

    const int tw = thumb.width();
    const int th = thumb.height();
    const int n = tw * th;
    if (n == 0)
        return stats;

    double sumL = 0, sumS = 0, sumLsq = 0;
    int hueBins[12] = {};
    double hueWts[12] = {};

    QImage gray = thumb.convertToFormat(QImage::Format_Grayscale8);

    for (int y = 0; y < th; ++y) {
        const QRgb *row = reinterpret_cast<const QRgb *>(thumb.constScanLine(y));
        for (int x = 0; x < tw; ++x) {
            const QRgb px = row[x];
            const double r = qRed(px) / 255.0;
            const double g = qGreen(px) / 255.0;
            const double b = qBlue(px) / 255.0;

            const double L = lum(r, g, b);
            sumL += L;
            sumLsq += L * L;

            const double maxC = qMax(r, qMax(g, b));
            const double minC = qMin(r, qMin(g, b));
            const double S = (maxC > 1e-6) ? (maxC - minC) / maxC : 0;
            sumS += S;

            double wS = 0;
            const double hVal = hueDeg(r, g, b, S, wS);
            if (wS > 0) {
                const int bin = qMin(11, int(hVal / 30.0));
                hueBins[bin]++;
                hueWts[bin] += wS;
            }
        }
    }

    stats.meanLuminance = sumL / n;
    stats.meanSaturation = sumS / n;
    stats.contrast = qSqrt(qMax(0.0, (sumLsq - sumL * sumL / n) / n));

    int bestBin = -1;
    double bestWt = 0;
    for (int i = 0; i < 12; ++i) {
        if (hueWts[i] > bestWt) {
            bestWt = hueWts[i];
            bestBin = i;
        }
    }
    if (bestBin >= 0 && bestWt > n * 0.05) {
        stats.dominantHue = bestBin * 30.0 + 15.0;
        stats.dominantHueWarm = (bestBin < 2);
    } else {
        stats.dominantHue = -1;
        stats.dominantHueWarm = false;
    }

    double edgeSum = 0;
    int edgeCount = 0;
    for (int y = 2; y < th - 2; ++y) {
        for (int x = 2; x < tw - 2; ++x) {
            double gx = 0, gy = 0;
            for (int ky = -2; ky <= 2; ++ky) {
                const uchar *krow = gray.constScanLine(y + ky);
                for (int kx = -2; kx <= 2; ++kx) {
                    const int ki = (ky + 2) * 5 + (kx + 2);
                    const double val = krow[x + kx];
                    gx += val * s_sobelX[ki];
                    gy += val * s_sobelY[ki];
                }
            }
            edgeSum += qSqrt(gx * gx + gy * gy) / (255.0 * 4.0);
            ++edgeCount;
        }
    }
    stats.edgeEnergy = (edgeCount > 0) ? qMin(1.0, edgeSum / edgeCount) : 0.3;

    return stats;
}

CalmAnalyzer::CalmAnalyzer(QObject *parent)
    : QObject(parent)
{
}

QVariantMap CalmAnalyzer::analyze(const QUrl &imageUrl) const
{
    // Decode directly at cover-scaled size: QImageReader scales during
    // decode, so a 4K source never materialises at full resolution.
    const QString path = imageUrl.isLocalFile()
                             ? imageUrl.toLocalFile()
                             : imageUrl.toString();
    QImageReader reader(path);
    const QSize inSize = reader.size();
    QVariantMap result;

    QImage image;
    if (inSize.width() > 0 && inSize.height() > 0
        && (inSize.width() > 64 || inSize.height() > 64)) {
        const double scale = qMax(64.0 / inSize.width(),
                                  64.0 / inSize.height());
        const int sw = qMax(64, qCeil(inSize.width() * scale));
        const int sh = qMax(64, qCeil(inSize.height() * scale));
        reader.setScaledSize(QSize(sw, sh));
        image = reader.read();
        const int cx = (image.width() - 64) / 2;
        const int cy = (image.height() - 64) / 2;
        if (image.width() > 64 && image.height() > 64)
            image = image.copy(cx, cy, 64, 64);
    } else {
        image = reader.read();
    }

    if (image.isNull()) {
        result["error"] = reader.errorString();
        return result;
    }

    const ImageStats s = analyzeImage(image);
    result["meanLuminance"] = s.meanLuminance;
    result["meanSaturation"] = s.meanSaturation;
    result["dominantHue"] = s.dominantHue;
    result["dominantHueWarm"] = s.dominantHueWarm;
    result["edgeEnergy"] = s.edgeEnergy;
    result["contrast"] = s.contrast;
    return result;
}

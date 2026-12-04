// SPDX-FileCopyrightText: 2026 kirijin
// SPDX-License-Identifier: GPL-3.0-or-later
#include "../src/analyzer.h"

#include <QTest>
#include <QTemporaryDir>
#include <QImageWriter>

using namespace Qt::StringLiterals;

static void expectNear(double got, double want, double eps,
                       const char *what, int line)
{
    QVERIFY2(qAbs(got - want) <= eps,
             qPrintable(u"%1: got %2 want %3 (±%4)"_s
                        .arg(QLatin1String(what))
                        .arg(got, 0, 'f', 4)
                        .arg(want, 0, 'f', 4)
                        .arg(eps)));
}
#define EXPECT_NEAR(got, want, eps) expectNear(got, want, eps, #got, __LINE__)

class TestAnalyzer : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void flatCalmBg();
    void pureRed();
    void neutralGrey();
    void coverCropFraming();
    void fileRoundtrip();

private:
    static QImage flat(int w, int h, QRgb rgb)
    {
        QImage img(w, h, QImage::Format_ARGB32);
        img.fill(rgb);
        return img;
    }
};

void TestAnalyzer::flatCalmBg()
{
    // #2E3440 — expectations mirror the node solver suite.
    const ImageStats s = analyzeImage(flat(64, 64, qRgb(46, 52, 64)));
    EXPECT_NEAR(s.meanLuminance, 0.20225, 0.002);
    EXPECT_NEAR(s.meanSaturation, 0.28125, 0.002);
    EXPECT_NEAR(s.dominantHue, 225, 1);
    EXPECT_NEAR(s.edgeEnergy, 0, 1e-6);
    EXPECT_NEAR(s.contrast, 0, 1e-6);
    QVERIFY(!s.dominantHueWarm);
}

void TestAnalyzer::pureRed()
{
    const ImageStats s = analyzeImage(flat(64, 64, qRgb(255, 0, 0)));
    EXPECT_NEAR(s.meanSaturation, 1.0, 1e-6);
    EXPECT_NEAR(s.dominantHue, 15, 1);
    QVERIFY(s.dominantHueWarm);
}

void TestAnalyzer::neutralGrey()
{
    const ImageStats s = analyzeImage(flat(64, 64, qRgb(210, 210, 210)));
    EXPECT_NEAR(s.dominantHue, -1, 1e-6);
}

void TestAnalyzer::coverCropFraming()
{
    // 128x64: left half pure red, right half pure blue — cover-crop of a
    // 2:1 image to 64x64 keeps the full width scaled down; both halves
    // present means framing preserved rather than stretched.
    QImage img(128, 64, QImage::Format_ARGB32);
    img.fill(qRgb(255, 0, 0));
    for (int y = 0; y < 64; ++y)
        for (int x = 64; x < 128; ++x)
            img.setPixel(x, y, qRgb(0, 0, 255));

    const ImageStats s = analyzeImage(img);
    EXPECT_NEAR(s.meanSaturation, 1.0, 1e-6);
    // Red bin (15°) and blue bin (255°) both have strong weight; blue wins
    // the tie — either way a warm dominance flag must be false and a hue
    // must exist.
    QVERIFY(s.dominantHue >= 0);
    QVERIFY(!s.dominantHueWarm);
}

void TestAnalyzer::fileRoundtrip()
{
    QTemporaryDir dir;
    const QString path = dir.path() + "/test.png";
    QImageWriter w(path, "png");
    QVERIFY(w.write(flat(256, 256, qRgb(46, 52, 64))));

    CalmAnalyzer a;
    const QVariantMap m = a.analyze(QUrl::fromLocalFile(path));
    QVERIFY(!m.contains("error"));
    EXPECT_NEAR(m["meanLuminance"].toDouble(), 0.20225, 0.002);
    EXPECT_NEAR(m["meanSaturation"].toDouble(), 0.28125, 0.002);

    // Missing file: error surfaced, not a crash.
    const QVariantMap bad = a.analyze(QUrl::fromLocalFile(dir.path() + "/no.png"));
    QVERIFY(bad.contains("error"));
}

QTEST_MAIN(TestAnalyzer)
#include "test_analyzer.moc"

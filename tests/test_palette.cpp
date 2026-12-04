// SPDX-FileCopyrightText: 2026 kirijin
// SPDX-License-Identifier: GPL-3.0-or-later
#include "../src/palette.h"

#include <QTest>
#include <QDir>
#include <QTemporaryDir>
#include <QTemporaryFile>
#include <QTextStream>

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

class TestPalette : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void initTestCase();
    void nightSchemeAnchors();
    void daySchemeAnchors();
    void findSchemeResolves();
    void missingFileIsSafe();
    void malformedFileIsSafe();

private:
    QTemporaryDir m_fakeDataHome;
};

void TestPalette::initTestCase()
{
    // Redirect the scheme lookup into a temp XDG_DATA_HOME so the test is
    // hermetic (a build container may have no /usr/share/color-schemes).
    QVERIFY(m_fakeDataHome.isValid());
    const QString schemes = m_fakeDataHome.path() + "/color-schemes";
    QVERIFY(QDir().mkpath(schemes));
    for (const char *n : {"CalmNight", "CalmDay"}) {
        QVERIFY(QFile::copy(QStringLiteral(TEST_FIXTURE_DIR) + '/'
                            + n + ".colors",
                            schemes + '/' + n + ".colors"));
    }
    qputenv("XDG_DATA_HOME", m_fakeDataHome.path().toUtf8());
}

void TestPalette::nightSchemeAnchors()
{
    const PaletteData d = readPalette(findSchemePath(u"CalmNight"_s));
    QCOMPARE(d.schemeName, u"CalmNight"_s);
    QVERIFY(d.isDark);

    QCOMPARE(d.windowBg, QColor(46, 52, 64));       // #2E3440
    QCOMPARE(d.selectionBg, QColor(125, 162, 173)); // #7DA2AD

    // HSV of #2E3440: H 220, S 0.28125, V 0.25098
    EXPECT_NEAR(d.bgH, 220.0, 1.0);
    EXPECT_NEAR(d.bgS, 0.28125, 0.005);
    EXPECT_NEAR(d.bgV, 0.25098, 0.005);

    // HSV of #7DA2AD: H 193.75, S 0.27745, V 0.67843
    EXPECT_NEAR(d.accentH, 193.75, 1.0);
    EXPECT_NEAR(d.accentS, 0.27745, 0.005);
    EXPECT_NEAR(d.accentV, 0.67843, 0.005);
}

void TestPalette::daySchemeAnchors()
{
    const PaletteData d = readPalette(findSchemePath(u"CalmDay"_s));
    QCOMPARE(d.schemeName, u"CalmDay"_s);
    QVERIFY(!d.isDark);

    QCOMPARE(d.windowBg, QColor(226, 231, 239));  // #E2E7EF
    QCOMPARE(d.selectionBg, QColor(82, 104, 128)); // #526880

    // HSV of #E2E7EF: H 216.92, S 0.0544, V 0.9373
    EXPECT_NEAR(d.bgH, 216.92, 1.0);
    EXPECT_NEAR(d.bgS, 0.0544, 0.005);
    EXPECT_NEAR(d.bgV, 0.9373, 0.005);

    // HSV of #526880: H 211.30, S 0.35938, V 0.50196
    EXPECT_NEAR(d.accentH, 211.30, 1.0);
    EXPECT_NEAR(d.accentS, 0.35938, 0.005);
    EXPECT_NEAR(d.accentV, 0.50196, 0.005);
}

void TestPalette::findSchemeResolves()
{
    // Only the two fixture schemes exist in the faked XDG_DATA_HOME.
    const QString p = findSchemePath(u"CalmNight"_s);
    QCOMPARE(p, m_fakeDataHome.path() + "/color-schemes/CalmNight.colors");
    QVERIFY(findSchemePath(u"no-such-scheme-xyz"_s).isEmpty());
}

void TestPalette::missingFileIsSafe()
{
    const PaletteData d = readPalette(u"/no/such/file.colors"_s);
    QVERIFY(d.schemeName.isEmpty());
    // Struct defaults = calm night values: degrade to "wrong but safe".
    QVERIFY(d.isDark);
    EXPECT_NEAR(d.bgV, 0.25, 0.01);
}

void TestPalette::malformedFileIsSafe()
{
    QTemporaryFile tmp;
    QVERIFY(tmp.open());
    QTextStream ts(&tmp);
    ts << "this is not a .colors file\n[[[broken";
    ts.flush();

    const PaletteData d = readPalette(tmp.fileName());
    // KConfig tolerates garbage lines; groups are simply missing -> defaults.
    QVERIFY(d.isDark);
    EXPECT_NEAR(d.bgS, 0.28, 0.01);
}

QTEST_MAIN(TestPalette)
#include "test_palette.moc"

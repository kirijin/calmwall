#include "analyzer.h"
#include <QCoreApplication>
#include <QUrl>
#include <cstdio>
int main(int argc, char **argv) {
    QCoreApplication app(argc, argv);
    CalmAnalyzer a;
    QVariantMap m = a.analyze(QUrl::fromLocalFile(argv[1]));
    printf("meanLum %.4f meanSat %.4f hue %.1f warm %d edge %.4f contrast %.4f\n",
        m["meanLuminance"].toDouble(), m["meanSaturation"].toDouble(),
        m["dominantHue"].toDouble(), m["dominantHueWarm"].toBool(),
        m["edgeEnergy"].toDouble(), m["contrast"].toDouble());
    return 0;
}

// Outlines of Material Symbols: "name fill weight" per line in, "name<TAB>svg path" out (24 x 24)
#include <QtGui>
int main(int c, char** v) { qputenv("QT_QPA_PLATFORM", "offscreen"); QGuiApplication a(c, v); QTextStream in(stdin), out(stdout); QString l;
    while (in.readLineInto(&l)) { const auto f = l.split(' '); QFont q("Material Symbols Rounded"); q.setPixelSize(240); q.setStyleStrategy(QFont::NoAntialias); q.setHintingPreference(QFont::PreferNoHinting);
        q.setVariableAxis("FILL", f[1].toFloat()); q.setVariableAxis("wght", f[2].toFloat()); q.setVariableAxis("opsz", 24); q.setVariableAxis("GRAD", 0);
        QPainterPath p; p.addText(0, 0, q, f[0]); if (QFontMetricsF(q).horizontalAdvance(f[0]) > 260) { out << f[0] << "\t\n"; continue; }
        QString d; auto n = [](qreal x) { return QString::number(qRound(x * 10) / 100.0); };
        for (int i = 0; i < p.elementCount(); ++i) { const auto e = p.elementAt(i); const QString xy = n(e.x) + " " + n(240 + e.y); d += e.isMoveTo() ? (i ? "ZM" : "M") + xy : e.isLineTo() ? "L" + xy : e.isCurveTo() ? "C" + xy : " " + xy; }
        out << f[0] << "\t" << d << "Z\n"; } }

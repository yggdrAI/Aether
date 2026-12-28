// "aether": glass for KDE's apps. A thin layer over Qt's own Fusion style; it only draws.
// Colours come from the desktop shell (~/.config/aether-shell/files.json) and change while an app is open.
// The blur behind the glass is Hyprland's. Without the file, calm dark defaults are used.
#include <QtWidgets>
#include <QStylePlugin>
namespace {
struct Look {
    QColor glass{20, 20, 23, 184}, ink{244, 244, 245}, accent{150, 150, 160}, rim{255, 255, 255, 26};
    qreal content = 0.16; int radius = 10; bool light = false, solid = false;
} L;
QString place() { return QDir::homePath() + "/.config/aether-shell/files.json"; }
QColor on(qreal a) { QColor c = L.ink; c.setAlphaF(a); return c; }
QColor acc(qreal a) { QColor c = L.accent; c.setAlphaF(a); return c; }
QColor mix(const QColor& a, const QColor& b, qreal t) { return QColor::fromRgbF(a.redF() + (b.redF() - a.redF()) * t, a.greenF() + (b.greenF() - a.greenF()) * t, a.blueF() + (b.blueF() - a.blueF()) * t); }
QColor base() { QColor c = L.glass; c.setAlpha(255); return c; }
QColor read(const QJsonObject& o, const char* k, const QColor& d) { QColor c(o.value(QLatin1String(k)).toString()); return c.isValid() ? c : d; }
bool load() {
    QFile f(place()); if (!f.open(QIODevice::ReadOnly)) return false;
    const QJsonObject o = QJsonDocument::fromJson(f.readAll()).object(); if (o.isEmpty()) return false;
    const Look d;
    L.glass = read(o, "glass", d.glass); L.ink = read(o, "ink", d.ink); L.accent = read(o, "accent", d.accent); L.rim = read(o, "rim", d.rim);
    L.content = qBound(0.0, o.value("content").toDouble(d.content), 0.9); L.radius = qBound(2, o.value("radius").toInt(d.radius), 16);
    L.light = L.ink.lightnessF() < 0.5; L.solid = L.glass.alpha() > 250;
    return true;
}
QPalette palette() {
    QPalette p; const QColor b = base(), t = L.ink;
    const QColor view = mix(b, L.light ? QColor(Qt::white) : QColor(Qt::black), 0.25), sel = mix(b, L.accent, 0.42);
    for (auto g : {QPalette::Active, QPalette::Inactive, QPalette::Disabled}) {
        const QColor x = g == QPalette::Disabled ? mix(b, t, 0.4) : t;
        p.setColor(g, QPalette::Window, b); p.setColor(g, QPalette::WindowText, x); p.setColor(g, QPalette::Base, view); p.setColor(g, QPalette::AlternateBase, mix(view, t, 0.03));
        p.setColor(g, QPalette::Text, x); p.setColor(g, QPalette::Button, mix(b, t, 0.08)); p.setColor(g, QPalette::ButtonText, x); p.setColor(g, QPalette::BrightText, t);
        p.setColor(g, QPalette::Highlight, sel); p.setColor(g, QPalette::HighlightedText, t); p.setColor(g, QPalette::Link, mix(L.accent, t, 0.35)); p.setColor(g, QPalette::LinkVisited, mix(L.accent, t, 0.5));
        p.setColor(g, QPalette::ToolTipBase, mix(b, t, 0.05)); p.setColor(g, QPalette::ToolTipText, t); p.setColor(g, QPalette::PlaceholderText, mix(b, t, 0.5)); p.setColor(g, QPalette::Accent, L.accent);
        p.setColor(g, QPalette::Light, mix(b, t, 0.16)); p.setColor(g, QPalette::Midlight, mix(b, t, 0.12)); p.setColor(g, QPalette::Mid, mix(b, t, 0.2)); p.setColor(g, QPalette::Dark, mix(b, t, 0.26)); p.setColor(g, QPalette::Shadow, Qt::black);
    }
    return p;
}
// KDE's own colours (file names, links, warnings) come from a colour scheme file, so one is written that matches
QString scheme(const QPalette& p) {
    auto s = [](const QColor& c) { return QString("%1,%2,%3").arg(c.red()).arg(c.green()).arg(c.blue()); };
    const QColor t = L.ink, soft = mix(base(), t, 0.6), a = mix(L.accent, t, 0.3), bad(L.light ? "#c2303a" : "#ff7a80"), mid(L.light ? "#9a6200" : "#e8b36a"), good(L.light ? "#1f7a45" : "#7fcf9f");
    QString out = "[General]\nColorScheme=AetherGlass\nName=Aether Glass\n\n[KDE]\ncontrast=2\n";
    auto set = [&](const char* n, QPalette::ColorRole r, QPalette::ColorRole alt) {
        out += QString("\n[Colors:%1]\nBackgroundNormal=%2\nBackgroundAlternate=%3\nDecorationFocus=%4\nDecorationHover=%4\nForegroundActive=%5\nForegroundInactive=%6\nForegroundLink=%5\nForegroundNegative=%7\nForegroundNeutral=%8\nForegroundNormal=%9\n")
            .arg(n, s(p.color(r)), s(p.color(alt)), s(L.accent), s(a), s(soft), s(bad), s(mid), s(t));
        out += "ForegroundPositive=" + s(good) + "\nForegroundVisited=" + s(soft) + "\n";
    };
    set("View", QPalette::Base, QPalette::AlternateBase); set("Window", QPalette::Window, QPalette::Button); set("Button", QPalette::Button, QPalette::Window); set("Selection", QPalette::Highlight, QPalette::Highlight);
    set("Tooltip", QPalette::ToolTipBase, QPalette::Window); set("Header", QPalette::Window, QPalette::Button); set("Complementary", QPalette::Window, QPalette::Button);
    const QString dir = QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation) + "/aether-qt"; QDir().mkpath(dir);
    // The name changes with the colours: KDE keeps files it has read
    const QString path = dir + "/" + QString::number(qHash(out), 16) + ".colors";
    if (!QFile::exists(path)) { const auto old = QDir(dir).entryInfoList({"*.colors"}, QDir::Files, QDir::Time); for (int i = 8; i < old.size(); ++i) QFile::remove(old[i].filePath()); QSaveFile f(path); if (f.open(QIODevice::WriteOnly)) { f.write(out.toUtf8()); f.commit(); } }
    return path;
}
void fill(QPainter* p, const QRectF& r, qreal rad, const QColor& c, const QColor& line = QColor()) {
    p->save(); p->setRenderHint(QPainter::Antialiasing); p->setBrush(c.isValid() ? QBrush(c) : Qt::NoBrush); p->setPen(line.isValid() ? QPen(line, 1) : Qt::NoPen);
    const QRectF q = line.isValid() ? r.adjusted(.5, .5, -.5, -.5) : r; const qreal m = qMin(rad, qMin(q.width(), q.height()) / 2); p->drawRoundedRect(q, m, m); p->restore();
}
void chevron(QPainter* p, const QRectF& r, int way, const QColor& c) { // 0 down, 1 up, 2 right, 3 left
    p->save(); p->setRenderHint(QPainter::Antialiasing); p->translate(r.center()); p->rotate(way == 0 ? 0 : way == 1 ? 180 : way == 2 ? -90 : 90);
    p->setPen(QPen(c, 1.4, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin)); p->setBrush(Qt::NoBrush); p->drawPolyline(QPolygonF{{-3.2, -1.6}, {0, 1.6}, {3.2, -1.6}}); p->restore();
}
// The navigation tree for Dolphin's Places panel is a library of its own (../nav), so that only Dolphin loads KDE's file widgets.
// Where it is missing or does not load, the plain list below is drawn instead.
QFunctionPointer nav(const char* name) {
    static QLibrary* lib = [] { auto* l = new QLibrary(qApp); for (const QString& d : QCoreApplication::libraryPaths()) if (const QString f = d + "/aether/libaethernav.so"; QFile::exists(f)) { l->setFileName(f); if (!l->load()) qWarning("aether: %s", qPrintable(l->errorString())); break; } return l; }();
    return lib->isLoaded() ? lib->resolve(name) : nullptr;
}
bool navOn(QWidget* w) { auto f = reinterpret_cast<bool (*)(QWidget*)>(nav("aether_nav_attach")); return f && f(w); }
void navOff(QWidget* w) { if (auto f = reinterpret_cast<void (*)(QWidget*)>(nav("aether_nav_detach"))) f(w); }
bool is(const QWidget* w, const char* c) { return w && w->inherits(c); }
bool files(const QWidget* w) { return is(w, "KItemListContainer") || is(w, "KItemListContainerViewport"); }
}

// The sidebar. KDE's view keeps doing the work (clicks, drops, eject, menus) and measures through its own delegate; this one only draws.
// Rows are 34 high (CT_ItemViewItem), the eject button is 24 wide (PM_SmallIconSize), headings follow the view's font height.
class Places : public QAbstractItemDelegate {
    Q_OBJECT
    enum { Hidden = 0x0741CAAC, Capacity = 0x1548C5C4, Group = 0x0A5B64EE, GroupHidden = 0x21A4B936, Eject = 0x032EDCCE, Access = 0x023FFD93, Url = 0x069CD12B }; // KFilePlacesModel's roles
    struct Space { qreal used = -1; qint64 at = 0; bool asked = false; };
    QListView* view; mutable QHash<QString, Space> space;
    qreal used(const QString& path) const { // asked off the main thread: a sleeping disk must not stop the window
        Space& s = space[path]; const qint64 now = QDateTime::currentMSecsSinceEpoch();
        if (!s.asked && now - s.at > 60000) { s.asked = true; QPointer<Places> me(const_cast<Places*>(this));
            QThreadPool::globalInstance()->start([me, path] { const QStorageInfo i(path); const qreal u = i.isValid() && i.bytesTotal() > 0 ? 1 - qreal(i.bytesAvailable()) / i.bytesTotal() : -1;
                QMetaObject::invokeMethod(qApp, [me, path, u] { if (me) { me->space[path] = {u, QDateTime::currentMSecsSinceEpoch(), false}; me->view->viewport()->update(); } }, Qt::QueuedConnection); }); }
        return s.used;
    }
    bool heads(const QModelIndex& i) const { int r = i.row() - 1; while (r >= 0 && view->isRowHidden(r)) --r; return !view->isRowHidden(i.row()) && (r < 0 || i.sibling(r, 0).data(Group) != i.data(Group)); }
    int headHeight() const { return view->fontMetrics().height() + 3 * (4 + view->spacing()); } // same sum as KDE's
    QFont textFont(bool strong) const { QFont f = QApplication::font(); if (strong) f.setWeight(QFont::Medium); return f; }
    QRect textRect(const QRect& row, bool eject) const { return row.adjusted(Side + 9 + Icon + 11, 0, -(eject ? 34 : Side + 8), 0); }
  public:
    enum { Row = 34, Side = 8, Icon = 20 };
    QPointer<QAbstractItemDelegate> kde;
    explicit Places(QListView* v) : QAbstractItemDelegate(v), view(v), kde(v->itemDelegate()) {}
    QSize sizeHint(const QStyleOptionViewItem& o, const QModelIndex& i) const override { return kde ? kde->sizeHint(o, i) : QSize(o.rect.width(), Row); }
    bool helpEvent(QHelpEvent* e, QAbstractItemView* v, const QStyleOptionViewItem& o, const QModelIndex& i) override {
        const QString name = i.data().toString(); const bool ej = i.data(Eject).toBool();
        if (e->type() == QEvent::ToolTip && i.isValid() && !i.data(Capacity).toBool() && !(ej && e->pos().x() > o.rect.right() - 32) && !(heads(i) && e->pos().y() <= o.rect.top() + headHeight())
            && QFontMetrics(textFont(true)).horizontalAdvance(name) > textRect(o.rect, ej).width()) { QToolTip::showText(e->globalPos(), name, v); return true; }
        return kde && kde->helpEvent(e, v, o, i);
    }
    void paint(QPainter* p, const QStyleOptionViewItem& o, const QModelIndex& i) const override {
        const bool drag = p->device() && p->device()->devType() == QInternal::Pixmap; // the picture under the pointer while dragging
        const auto flip = [&](const QRect& r) { return QStyle::visualRect(o.direction, o.rect, r); };
        const Qt::Alignment left = QStyle::visualAlignment(o.direction, Qt::AlignLeft);
        const QPoint mouse = view->viewport()->mapFromGlobal(QCursor::pos());
        QRect row = o.rect; bool hov = o.state & QStyle::State_MouseOver; const bool sel = !drag && (o.state & QStyle::State_Selected);
        p->save(); p->setRenderHints(QPainter::Antialiasing | QPainter::SmoothPixmapTransform);
        if (heads(i)) {
            const QRect head(row.x(), row.y(), row.width(), headHeight()); row.setTop(head.bottom() + 1);
            if (hov && head.contains(mouse)) hov = false;
            if (!drag) {
                QFont f = textFont(false); f.setPointSizeF(f.pointSizeF() > 0 ? f.pointSizeF() * 0.84 : 8.4); f.setWeight(QFont::DemiBold); f.setLetterSpacing(QFont::AbsoluteSpacing, 0.3);
                p->setFont(f); p->setPen(on(0.5)); const QRect t = head.adjusted(Side + 10, 0, -Side, -6);
                p->drawText(flip(t), left | Qt::AlignBottom, QFontMetrics(f).elidedText(i.data(Group).toString(), Qt::ElideRight, t.width()));
            }
        }
        if (row.height() < Row) { p->restore(); return; } // a row on its way in or out
        qreal seen = i.data(Hidden).toBool() || i.data(GroupHidden).toBool() ? 0.5 : 1;
        const QRectF pill = QRectF(row).adjusted(Side, 1, -Side, -1);
        if (sel) fill(p, pill, 9, on(hov ? 0.17 : 0.14), on(0.1)); else if (hov || drag) fill(p, pill, 9, on(0.07));
        const int access = i.data(Access).toInt(); const bool busy = access == 1 || access == 3, ej = i.data(Eject).toBool(); // 1 being mounted, 3 being ejected
        p->setOpacity(seen * (sel ? 1 : hov ? 0.92 : 0.78));
        const QRect ic(row.x() + Side + 9, row.y() + (row.height() - Icon) / 2, Icon, Icon);
        i.data(Qt::DecorationRole).value<QIcon>().paint(p, flip(ic));
        if (busy || ej) {
            const QRect b(row.right() - 31, row.y() + (row.height() - 22) / 2, 22, 22); const bool over = !busy && hov && flip(b).contains(mouse);
            if (over) fill(p, flip(b), 7, on(0.14));
            p->setOpacity(seen * (over ? 1 : 0.6)); const QRectF at(flip(b.adjusted(3, 3, -3, -3)));
            if (busy) { p->save(); p->translate(at.center()); p->rotate(QDateTime::currentMSecsSinceEpoch() % 1200 * 0.3); QIcon::fromTheme("view-refresh").paint(p, QRect(-8, -8, 16, 16)); p->restore(); }
            else QIcon::fromTheme("media-eject").paint(p, at.toRect());
        }
        p->setOpacity(seen); QRect t = textRect(row, busy || ej); const QFont f = textFont(sel); const QFontMetrics m(f);
        const QUrl url = i.data(Url).toUrl(); const qreal u = i.data(Capacity).toBool() && url.isLocalFile() ? used(url.toLocalFile()) : -1;
        if (u >= 0) {
            const int h = m.height(), top = row.y() + (row.height() - h - 5) / 2; const QRectF bar(flip(QRect(t.x(), top + h + 2, t.width(), 3)));
            fill(p, bar, 1.5, on(0.14)); QRectF full = bar; full.setWidth(qMax(3.0, bar.width() * u)); if (o.direction == Qt::RightToLeft) full.moveRight(bar.right());
            fill(p, full, 1.5, u > 0.95 ? QColor(L.light ? "#c2303a" : "#ff7a80") : mix(L.accent, L.ink, 0.45)); t.setTop(top); t.setHeight(h);
        }
        p->setFont(f); p->setPen(on(sel || hov ? 1 : 0.88)); p->drawText(flip(t), left | Qt::AlignVCenter, m.elidedText(i.data().toString(), Qt::ElideRight, t.width()));
        p->restore();
    }
};

class Aether : public QProxyStyle {
    Q_OBJECT
    QFileSystemWatcher* watch = nullptr; QTimer soon; bool busy = false;
    void apply() {
        if (busy) return;
        busy = true;
        qApp->setProperty("aetherLook", QVariantMap{{"glass", L.glass}, {"ink", L.ink}}); const QPalette p = palette(); qApp->setProperty("KDE_COLOR_SCHEME_PATH", scheme(p)); QApplication::setPalette(p);
        for (QWidget* w : QApplication::allWidgets()) { if (glass(w)) w->update(); else if (QWidget* v = pane(w)) dress(v); }
        busy = false;
    }
    void arm() { const QString f = place(); if (QFile::exists(f) && !watch->files().contains(f)) watch->addPath(f); const QString d = QFileInfo(f).path(); if (QFile::exists(d) && !watch->directories().contains(d)) watch->addPath(d); }
    static bool glass(const QWidget* w) { return w && w->isWindow() && w->property("_aether").toBool(); }
    static QWidget* pane(QWidget* w) { auto* a = qobject_cast<QAbstractScrollArea*>(w); return a && a->property("_aether").toBool() ? a->viewport() : nullptr; }
    static QColor backing(const QWidget* v) { QColor c = L.light ? QColor(Qt::white) : QColor(Qt::black); c.setAlphaF(files(v) || files(v->parentWidget()) ? L.content : 0); return c; }
    static void dress(QWidget* v) { // what lists and previews lie on: a little denser than the glass around it
        QPalette p = v->palette(); const QColor c = backing(v);
        for (auto g : {QPalette::Active, QPalette::Inactive, QPalette::Disabled}) { p.setColor(g, QPalette::Base, c); p.setColor(g, QPalette::Window, c); }
        v->setPalette(p); v->setAutoFillBackground(files(v) || files(v->parentWidget()));
    }
  public:
    Aether() : QProxyStyle(QStyleFactory::create("Fusion")) {
        setObjectName("aether"); load();
    }
    using QProxyStyle::polish;
    void polish(QApplication* a) override {
        QProxyStyle::polish(a);
        if (watch) return;
        watch = new QFileSystemWatcher(this); soon.setSingleShot(true); soon.setInterval(60);
        connect(&soon, &QTimer::timeout, this, [this] { arm(); if (load()) apply(); });
        connect(watch, &QFileSystemWatcher::fileChanged, &soon, qOverload<>(&QTimer::start)); connect(watch, &QFileSystemWatcher::directoryChanged, &soon, qOverload<>(&QTimer::start));
        arm(); apply(); QTimer::singleShot(0, this, [this] { apply(); }); // again once KDE has set its own colours
    }
    QPalette standardPalette() const override { return palette(); }
    void polish(QWidget* w) override {
        QProxyStyle::polish(w);
        if (w->isWindow() && !w->testAttribute(Qt::WA_PaintOnScreen) && !is(w, "QTipLabel") && w->windowType() != Qt::Desktop && !w->property("_aether").toBool() && !w->testAttribute(Qt::WA_NoSystemBackground)) {
            const bool menu = qobject_cast<QMenu*>(w), popup = is(w, "QComboBoxPrivateContainer") || qobject_cast<QAbstractItemView*>(w);  // the second: suggestions under a text field
            if (menu || popup || qobject_cast<QMainWindow*>(w) || qobject_cast<QDialog*>(w)) { w->setAttribute(Qt::WA_TranslucentBackground); w->setProperty("_aether", true);
                // Dolphin makes its window before it is polished, and Wayland fixes "no alpha" then. It is not on screen yet: make it anew
                if (QWindow* h = w->windowHandle(); h && h->handle() && !h->isVisible()) { QSurfaceFormat f = h->requestedFormat(); f.setAlphaBufferSize(8); h->destroy(); h->setFormat(f); h->create(); }
                if (auto* v = qobject_cast<QAbstractItemView*>(w)) { v->setFrameShape(QFrame::NoFrame); if (v->viewport()) dress(v->viewport()); }
                if (!menu) w->installEventFilter(this);
                // Dialogs have no title bar either: a free strip on top for the window buttons
                if (!menu && !popup && !qobject_cast<QMainWindow*>(w)) { QMargins m = w->contentsMargins(); if (m.top() < 26) { m.setTop(26); w->setContentsMargins(m); } } }
        }
        if (auto* a = qobject_cast<QAbstractScrollArea*>(w); a && (files(a) || is(a, "KFilePlacesView") || a->frameShape() == QFrame::NoFrame || is(a, "QTreeView") || is(a, "QListView") || is(a, "QScrollArea"))
            && !is(a, "KTextEditor::View") && !is(a, "Konsole::TerminalDisplay") && !is(a->window(), "QComboBoxPrivateContainer")) {
            a->setProperty("_aether", true); if (a->viewport()) { dress(a->viewport()); if (files(a)) a->viewport()->installEventFilter(this); }
            if (a->frameShape() == QFrame::StyledPanel && is(a, "QScrollArea")) a->setFrameShape(QFrame::NoFrame);
        }
        if (is(w, "PlacesPanel") && navOn(w)) w->setMinimumWidth(212);
        else if (auto* v = qobject_cast<QListView*>(w); v && is(v, "KFilePlacesView") && v->itemDelegate() && !v->itemDelegateForColumn(0)) {
            v->setItemDelegateForColumn(0, new Places(v)); // for the column only: KDE calls itemDelegate() as its own class and crashes on another
            v->setMinimumWidth(208);
            QFont f = v->font(); if (f.pointSizeF() > 0) f.setPointSizeF(f.pointSizeF() * 1.4); v->setFont(f); // only sets the height of headings: the text has its own fonts
        }
        if (qobject_cast<QAbstractButton*>(w) || qobject_cast<QComboBox*>(w) || qobject_cast<QTabBar*>(w) || qobject_cast<QScrollBar*>(w) || qobject_cast<QSplitterHandle*>(w) || qobject_cast<QHeaderView*>(w) || qobject_cast<QSlider*>(w) || is(w, "KUrlNavigatorButtonBase")) w->setAttribute(Qt::WA_Hover);
        if (qobject_cast<QToolBar*>(w) || qobject_cast<QStatusBar*>(w) || qobject_cast<QDockWidget*>(w) || is(w, "DolphinStatusBar") || is(w, "KUrlNavigator")) w->setAutoFillBackground(false);
        // The desktop paints its window buttons over the top right corner: the toolbar there leaves them room
        if (auto* t = qobject_cast<QToolBar*>(w); t && is(t->window(), "DolphinMainWindow") && t->objectName() == "mainToolBar") t->setContentsMargins(4, 0, 112, 0);
        if (is(w, "DolphinStatusBar")) QTimer::singleShot(0, w, [w] { if (QLayout* l = w->layout()) { QMargins m = l->contentsMargins(); m.setRight(qMax(m.right(), 16)); m.setLeft(qMax(m.left(), 8)); l->setContentsMargins(m); } });
    }
    void unpolish(QWidget* w) override {
        if (is(w, "PlacesPanel")) navOff(w);
        if (auto* v = qobject_cast<QListView*>(w)) if (auto* d = qobject_cast<Places*>(v->itemDelegateForColumn(0))) { v->setItemDelegateForColumn(0, nullptr); d->deleteLater(); v->setMinimumWidth(0); v->setFont(QFont()); }
        w->removeEventFilter(this); QProxyStyle::unpolish(w); }
    bool eventFilter(QObject* o, QEvent* e) override {
        // Dolphin gives its file view a solid colour again on every colour or focus change: put the glass back
        if (e->type() == QEvent::PaletteChange) if (auto* v = qobject_cast<QWidget*>(o); v && files(v->parentWidget()) && v->palette().color(v->backgroundRole()) != backing(v)) dress(v);
        if (e->type() == QEvent::Paint) if (auto* w = qobject_cast<QWidget*>(o); glass(w)) {
            QPainter p(w); p.setClipRegion(static_cast<QPaintEvent*>(e)->region()); p.setCompositionMode(QPainter::CompositionMode_Source);
            if (is(w, "QComboBoxPrivateContainer") || qobject_cast<QAbstractItemView*>(w)) { p.fillRect(w->rect(), Qt::transparent); p.setCompositionMode(QPainter::CompositionMode_SourceOver); sheet(&p, w->rect()); }
            else p.fillRect(w->rect(), L.glass);
        }
        return QProxyStyle::eventFilter(o, e);
    }
    static void sheet(QPainter* p, const QRect& r) { QColor c = L.glass; c.setAlphaF(qMax(0.82, c.alphaF())); fill(p, r, L.radius, c, L.rim); }

    int pixelMetric(PixelMetric m, const QStyleOption* o, const QWidget* w) const override {
        switch (m) {
        case PM_ToolBarIconSize: return 20; case PM_SmallIconSize: return is(w, "KFilePlacesView") ? 24 : 16; case PM_ToolBarItemSpacing: return 4; case PM_ToolBarItemMargin: return 4; case PM_ToolBarFrameWidth: return 0; case PM_ToolBarHandleExtent: return 0; case PM_ToolBarSeparatorExtent: return 10;
        case PM_ScrollBarExtent: return 10; case PM_ScrollBarSliderMin: return 32; case PM_ScrollView_ScrollBarSpacing: return 0;
        case PM_DefaultFrameWidth: if (qobject_cast<const QMenu*>(w)) return 6; return qobject_cast<const QLineEdit*>(w) || !w ? 2 : qobject_cast<const QAbstractScrollArea*>(w) ? 0 : 1;
        case PM_MenuPanelWidth: return 1; case PM_MenuHMargin: case PM_MenuVMargin: return 5; case PM_MenuBarPanelWidth: return 0;
        case PM_SplitterWidth: return 7; case PM_DockWidgetSeparatorExtent: return 7; case PM_DockWidgetFrameWidth: return 0; case PM_DockWidgetTitleMargin: return 6;
        case PM_TabBarTabHSpace: return 28; case PM_TabBarTabVSpace: return 12; case PM_TabBarTabOverlap: return 0; case PM_TabBarBaseOverlap: case PM_TabBarBaseHeight: return 0; case PM_TabBarTabShiftHorizontal: case PM_TabBarTabShiftVertical: return 0;
        case PM_ButtonShiftHorizontal: case PM_ButtonShiftVertical: return 0; case PM_ButtonMargin: return 12; case PM_IndicatorWidth: case PM_IndicatorHeight: case PM_ExclusiveIndicatorWidth: case PM_ExclusiveIndicatorHeight: return 17;
        case PM_SliderThickness: return 18; case PM_SliderLength: return 14; case PM_SliderControlThickness: return 14; case PM_HeaderMargin: return 6; case PM_FocusFrameHMargin: return 4;
        default: return QProxyStyle::pixelMetric(m, o, w);
        }
    }
    int styleHint(StyleHint h, const QStyleOption* o, const QWidget* w, QStyleHintReturn* r) const override {
        switch (h) {
        case SH_ScrollBar_Transient: return 0; case SH_EtchDisabledText: case SH_DitherDisabledText: case SH_UnderlineShortcut: return 0; case SH_Menu_SubMenuPopupDelay: return 120; case SH_ComboBox_Popup: return 1; case SH_ItemView_ShowDecorationSelected: return 1;
        case SH_DockWidget_ButtonsHaveFrame: case SH_ScrollView_FrameOnlyAroundContents: return 0; case SH_TabBar_Alignment: return Qt::AlignLeft; case SH_TitleBar_NoBorder: return 1; case SH_Slider_AbsoluteSetButtons: return Qt::LeftButton; case SH_Menu_MouseTracking: case SH_ComboBox_ListMouseTracking: return 1;
        case SH_Menu_Mask: case SH_RubberBand_Mask: return 0;
        default: return QProxyStyle::styleHint(h, o, w, r);
        }
    }
    QSize sizeFromContents(ContentsType t, const QStyleOption* o, const QSize& s, const QWidget* w) const override {
        QSize z = QProxyStyle::sizeFromContents(t, o, s, w);
        if (t == CT_MenuItem) if (auto* m = qstyleoption_cast<const QStyleOptionMenuItem*>(o)) { if (m->menuItemType == QStyleOptionMenuItem::Separator && m->text.isEmpty()) z.setHeight(9); else z.setHeight(qMax(z.height(), 29)); z.rwidth() += 14; }
        if (t == CT_ItemViewItem && w && w->isWindow()) z.setHeight(qMax(z.height(), 28));
        if (t == CT_ItemViewItem && is(w, "KFilePlacesView")) z.setHeight(Places::Row);
        if (t == CT_PushButton) z = z.expandedTo({72, 32}); if (t == CT_LineEdit || t == CT_ComboBox || t == CT_SpinBox) z.setHeight(qMax(z.height(), 32));
        if (t == CT_ToolButton) z = z.expandedTo({30, 30}); if (t == CT_TabBarTab) z.setHeight(qMax(z.height(), 32)); if (t == CT_HeaderSection) z.setHeight(qMax(z.height(), 28));
        return z;
    }
    QRect subElementRect(SubElement e, const QStyleOption* o, const QWidget* w) const override {
        QRect r = QProxyStyle::subElementRect(e, o, w);
        if (e == SE_LineEditContents) r.adjust(5, 0, -5, 0);
        return r;
    }
    QRect subControlRect(ComplexControl c, const QStyleOptionComplex* o, SubControl s, const QWidget* w) const override {
        if (c == CC_ScrollBar) if (auto* b = qstyleoption_cast<const QStyleOptionSlider*>(o)) { // no arrows
            const bool h = b->orientation == Qt::Horizontal; const int len = h ? b->rect.width() : b->rect.height(), range = b->maximum - b->minimum;
            int size = range > 0 ? qMax(32, int(qint64(b->pageStep) * len / (range + b->pageStep))) : len; size = qMin(size, len);
            const int at = sliderPositionFromValue(b->minimum, b->maximum, b->sliderPosition, len - size, b->upsideDown); QRect r;
            auto part = [&](int from, int n) { return h ? QRect(b->rect.x() + from, b->rect.y(), n, b->rect.height()) : QRect(b->rect.x(), b->rect.y() + from, b->rect.width(), n); };
            switch (s) { case SC_ScrollBarSlider: r = part(at, size); break; case SC_ScrollBarSubPage: r = part(0, at); break; case SC_ScrollBarAddPage: r = part(at + size, len - at - size); break; case SC_ScrollBarGroove: r = b->rect; break; default: return {}; }
            return visualRect(b->direction, b->rect, r);
        }
        return QProxyStyle::subControlRect(c, o, s, w);
    }
    void drawPrimitive(PrimitiveElement e, const QStyleOption* o, QPainter* p, const QWidget* w) const override {
        const bool en = o->state & State_Enabled, hov = en && (o->state & State_MouseOver), down = o->state & (State_Sunken | State_On), foc = o->state & State_HasFocus;
        switch (e) {
        case PE_Widget: case PE_PanelStatusBar: case PE_FrameStatusBarItem: case PE_FrameTabBarBase: case PE_FrameDockWidget: case PE_PanelMenuBar: case PE_IndicatorToolBarHandle: case PE_FrameButtonTool: case PE_FrameButtonBevel: case PE_PanelToolBar: case PE_PanelScrollAreaCorner: return;
        case PE_IndicatorToolBarSeparator: { const QPointF c = QRectF(o->rect).center(); p->fillRect(QRectF(c.x(), c.y() - 9, 1, 18), on(0.14)); return; }
        case PE_PanelMenu: p->save(); p->setCompositionMode(QPainter::CompositionMode_Source); p->fillRect(o->rect, Qt::transparent); p->restore(); sheet(p, o->rect); return;
        case PE_FrameMenu: return;
        case PE_PanelTipLabel: p->fillRect(o->rect, mix(base(), L.ink, 0.07)); p->setPen(on(0.16)); p->setBrush(Qt::NoBrush); p->drawRect(o->rect.adjusted(0, 0, -1, -1)); return;
        case PE_Frame: { if (qobject_cast<const QAbstractScrollArea*>(w)) return; fill(p, o->rect, L.radius, QColor(), on(0.1)); return; }
        case PE_FrameGroupBox: fill(p, o->rect, L.radius, on(0.04), on(0.07)); return;
        case PE_FrameTabWidget: fill(p, o->rect, L.radius, on(0.035), on(0.06)); return;
        case PE_FrameWindow: return;
        case PE_PanelLineEdit: if (w && (qobject_cast<QComboBox*>(w->parentWidget()) || qobject_cast<QAbstractSpinBox*>(w->parentWidget()))) return; if (auto* f = qstyleoption_cast<const QStyleOptionFrame*>(o); f && f->lineWidth <= 0) return; [[fallthrough]];
        case PE_FrameLineEdit: if (e == PE_FrameLineEdit) return; fill(p, o->rect, L.radius, on(L.light ? 0.05 : 0.07), foc ? acc(0.75) : on(0.09)); return;
        case PE_PanelButtonTool: if (down || hov) fill(p, o->rect, 8, on(down ? 0.15 : 0.09)); return;
        case PE_PanelButtonCommand: { auto* b = qstyleoption_cast<const QStyleOptionButton*>(o); const bool def = b && (b->features & QStyleOptionButton::DefaultButton), flat = b && (b->features & QStyleOptionButton::Flat);
            if (flat && !hov && !down) return; fill(p, o->rect, L.radius, def && en ? acc(down ? 0.7 : hov ? 0.6 : 0.46) : on(down ? 0.18 : hov ? 0.13 : 0.08), foc && !def ? acc(0.7) : on(0.07)); return; }
        case PE_PanelButtonBevel: fill(p, o->rect, 8, on(down ? 0.16 : hov ? 0.11 : 0.06)); return;
        case PE_FrameFocusRect: { if (!w || files(w) || files(w->parentWidget())) { fill(p, QRectF(o->rect), 8, QColor(), on(0.13)); return; } if (files(w) || qobject_cast<const QAbstractItemView*>(w) || qobject_cast<const QAbstractButton*>(w)) return; fill(p, QRectF(o->rect), 7, QColor(), acc(0.6)); return; }
        case PE_PanelItemViewRow: return;
        case PE_PanelItemViewItem: { const bool sel = o->state & State_Selected; if (!sel && !hov) { if (auto* v = qstyleoption_cast<const QStyleOptionViewItem*>(o); v && v->backgroundBrush.style() != Qt::NoBrush) p->fillRect(o->rect, v->backgroundBrush); return; }
            const bool row = is(w, "KFilePlacesView"); QRectF r = o->rect; if (row) r.adjust(Places::Side, 1, -Places::Side, -1);
            fill(p, r, 8, sel ? (row ? on(0.13) : (o->state & State_Active) || files(w) ? acc(hov ? 0.44 : 0.36) : on(0.13)) : on(0.07)); return; }
        case PE_IndicatorItemViewItemCheck: case PE_IndicatorCheckBox: { QRectF r = o->rect; r = r.adjusted(.5, .5, -.5, -.5); const bool yes = o->state & (State_On | State_NoChange); fill(p, r, 5, yes ? acc(en ? 0.85 : 0.35) : on(hov ? 0.12 : 0.07), yes ? QColor() : on(0.24));
            if (yes) { const QColor t = L.accent.lightnessF() > 0.55 ? QColor(18, 18, 20) : QColor(Qt::white); p->save(); p->setRenderHint(QPainter::Antialiasing); p->setPen(QPen(t, 1.8, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin)); const qreal x = r.x(), y = r.y(), s = r.width();
                if (o->state & State_On) p->drawPolyline(QPolygonF{{x + s * .26, y + s * .52}, {x + s * .43, y + s * .69}, {x + s * .75, y + s * .33}}); else p->drawLine(QPointF(x + s * .28, y + s * .5), QPointF(x + s * .72, y + s * .5)); p->restore(); } return; }
        case PE_IndicatorRadioButton: { QRectF r = QRectF(o->rect).adjusted(.5, .5, -.5, -.5); const bool yes = o->state & State_On; fill(p, r, 99, yes ? acc(en ? 0.85 : 0.35) : on(hov ? 0.12 : 0.07), yes ? QColor() : on(0.24)); if (yes) fill(p, r.adjusted(5, 5, -5, -5), 99, L.accent.lightnessF() > 0.55 ? QColor(18, 18, 20) : QColor(Qt::white)); return; }
        case PE_IndicatorArrowDown: chevron(p, o->rect, 0, on(en ? 0.7 : 0.3)); return; case PE_IndicatorArrowUp: chevron(p, o->rect, 1, on(en ? 0.7 : 0.3)); return;
        case PE_IndicatorArrowRight: chevron(p, o->rect, 2, on(en ? 0.7 : 0.3)); return; case PE_IndicatorArrowLeft: chevron(p, o->rect, 3, on(en ? 0.7 : 0.3)); return;
        case PE_IndicatorBranch: if (o->state & State_Children) chevron(p, o->rect, o->state & State_Open ? 0 : 2, on(hov ? 0.9 : 0.55)); return;
        case PE_IndicatorHeaderArrow: if (auto* h = qstyleoption_cast<const QStyleOptionHeader*>(o); h && h->sortIndicator != QStyleOptionHeader::None) chevron(p, o->rect, h->sortIndicator == QStyleOptionHeader::SortDown ? 0 : 1, on(0.7)); return;
        case PE_IndicatorTabClose: if (hov) fill(p, o->rect, 99, on(0.16)); { const QPointF c = QRectF(o->rect).center(); p->save(); p->setRenderHint(QPainter::Antialiasing); p->setPen(QPen(on(hov ? 0.95 : 0.55), 1.3, Qt::SolidLine, Qt::RoundCap)); p->drawLine(c - QPointF(3, 3), c + QPointF(3, 3)); p->drawLine(c + QPointF(-3, 3), c + QPointF(3, -3)); p->restore(); } return;
        default: QProxyStyle::drawPrimitive(e, o, p, w);
        }
    }
    void drawControl(ControlElement e, const QStyleOption* o, QPainter* p, const QWidget* w) const override {
        const bool en = o->state & State_Enabled, hov = en && (o->state & State_MouseOver);
        switch (e) {
        case CE_ToolBar: case CE_MenuBarEmptyArea: case CE_MenuEmptyArea: case CE_MenuTearoff: case CE_MenuHMargin: case CE_MenuVMargin: case CE_SizeGrip: case CE_ScrollBarAddLine: case CE_ScrollBarSubLine: case CE_ScrollBarAddPage: case CE_ScrollBarSubPage: case CE_HeaderEmptyArea: return;
        case CE_Splitter: { const bool h = o->state & State_Horizontal; QRectF r = o->rect; const QPointF c = r.center(); if (hov) fill(p, h ? QRectF(c.x() - 1.5, r.y() + 12, 3, r.height() - 24) : QRectF(r.x() + 12, c.y() - 1.5, r.width() - 24, 3), 2, on(0.28)); else p->fillRect(h ? QRectF(c.x(), r.y(), 1, r.height()) : QRectF(r.x(), c.y(), r.width(), 1), on(0.07)); return; }
        case CE_DockWidgetTitle: if (auto* d = qstyleoption_cast<const QStyleOptionDockWidget*>(o)) { QFont f = p->font(); f.setWeight(QFont::DemiBold); f.setPointSizeF(qMax(7.0, f.pointSizeF() - 1)); p->save(); p->setFont(f); p->setPen(on(0.55)); p->drawText(subElementRect(SE_DockWidgetTitleBarText, o, w).adjusted(4, 0, 0, 0), Qt::AlignVCenter | Qt::AlignLeft | Qt::TextHideMnemonic, d->title); p->restore(); } return;
        case CE_MenuItem: if (auto* m = qstyleoption_cast<const QStyleOptionMenuItem*>(o)) { item(m, p, w); return; } break;
        case CE_MenuBarItem: if (auto* m = qstyleoption_cast<const QStyleOptionMenuItem*>(o)) { if (o->state & State_Selected) fill(p, o->rect.adjusted(1, 2, -1, -2), 7, on(0.11)); p->setPen(on(0.92)); p->drawText(o->rect, Qt::AlignCenter | Qt::TextHideMnemonic, m->text); return; } break;
        case CE_TabBarTabShape: if (auto* t = qstyleoption_cast<const QStyleOptionTab*>(o)) { const bool sel = o->state & State_Selected; if (sel || hov) fill(p, QRectF(t->rect).adjusted(2, 2, -2, -2), 9, on(sel ? 0.12 : 0.06), sel ? on(0.06) : QColor()); return; } break;
        case CE_TabBarTabLabel: { if (auto* t = qstyleoption_cast<const QStyleOptionTab*>(o)) { QStyleOptionTab c(*t); c.palette.setColor(QPalette::WindowText, on(o->state & State_Selected ? 1 : 0.62)); c.state &= ~State_HasFocus; QProxyStyle::drawControl(e, &c, p, w); return; } break; }
        case CE_HeaderSection: { if (hov) fill(p, QRectF(o->rect).adjusted(2, 3, -2, -3), 7, on(0.07)); p->fillRect(QRectF(o->rect.x(), o->rect.bottom(), o->rect.width(), 1), on(0.07)); return; }
        case CE_HeaderLabel: if (auto* h = qstyleoption_cast<const QStyleOptionHeader*>(o)) { QStyleOptionHeader c; if (auto* v = qstyleoption_cast<const QStyleOptionHeaderV2*>(o)) { QStyleOptionHeaderV2 d(*v); d.palette.setColor(QPalette::ButtonText, on(0.62)); QProxyStyle::drawControl(e, &d, p, w); return; } c = *h; c.palette.setColor(QPalette::ButtonText, on(0.62)); QProxyStyle::drawControl(e, &c, p, w); return; } break;
        case CE_ScrollBarSlider: { const bool h = o->state & State_Horizontal, act = o->state & (State_Sunken | State_MouseOver); QRectF r = o->rect; const qreal k = act ? 6 : 4; r = h ? QRectF(r.x() + 2, r.bottom() - k - 1, r.width() - 4, k) : QRectF(r.right() - k - 1, r.y() + 2, k, r.height() - 4); fill(p, r, 99, on(o->state & State_Sunken ? 0.5 : act ? 0.38 : 0.22)); return; }
        case CE_ProgressBarGroove: { QRectF r = bar(o); fill(p, r, 99, on(0.11)); return; }
        case CE_ProgressBarContents: if (auto* b = qstyleoption_cast<const QStyleOptionProgressBar*>(o)) { QRectF r = bar(o); if (b->maximum <= b->minimum) { const qreal t = (QDateTime::currentMSecsSinceEpoch() % 1400) / 1400.0; r = QRectF(r.x() + (r.width() * 0.7) * (t < .5 ? t * 2 : 2 - t * 2), r.y(), r.width() * 0.3, r.height()); } else r.setWidth(qMax(r.height(), r.width() * (double(b->progress) - b->minimum) / (double(b->maximum) - b->minimum))); fill(p, r, 99, mix(L.accent, L.ink, 0.25)); return; } break;
        case CE_ProgressBarLabel: return;
        case CE_RubberBand: fill(p, o->rect, 6, acc(0.16), acc(0.6)); return;
        case CE_ShapedFrame: if (auto* f = qstyleoption_cast<const QStyleOptionFrame*>(o)) { if (f->frameShape == QFrame::HLine) { p->fillRect(QRectF(o->rect.x(), QRectF(o->rect).center().y(), o->rect.width(), 1), on(0.09)); return; } if (f->frameShape == QFrame::VLine) { p->fillRect(QRectF(QRectF(o->rect).center().x(), o->rect.y(), 1, o->rect.height()), on(0.09)); return; } } break;
        default: break;
        }
        QProxyStyle::drawControl(e, o, p, w);
    }
    static QRectF bar(const QStyleOption* o) { QRectF r = o->rect; const qreal k = qMin<qreal>(6, r.height()); return {r.x(), r.center().y() - k / 2, r.width(), k}; }
    void item(const QStyleOptionMenuItem* m, QPainter* p, const QWidget* w) const {
        const QRect r = m->rect; const bool en = m->state & State_Enabled, sel = en && (m->state & State_Selected);
        if (m->menuItemType == QStyleOptionMenuItem::Separator) {
            if (m->text.isEmpty()) p->fillRect(QRectF(r.x() + 10, r.center().y(), r.width() - 20, 1), on(0.09));
            else { QFont f = m->font; f.setWeight(QFont::DemiBold); f.setPointSizeF(qMax(7.0, f.pointSizeF() - 1)); p->save(); p->setFont(f); p->setPen(on(0.5)); p->drawText(r.adjusted(12, 0, -8, 0), Qt::AlignVCenter | Qt::AlignLeft | Qt::TextHideMnemonic, m->text); p->restore(); } return;
        }
        if (sel) fill(p, QRectF(r).adjusted(1, 0, -1, 0), 7, on(0.12));
        int x = r.x() + 9; const int icon = 16; const QRect ir(x, r.center().y() - icon / 2 + 1, icon, icon); const bool on_ = m->checked, checks = m->checkType != QStyleOptionMenuItem::NotCheckable;
        if (checks && (m->icon.isNull() || on_)) { QStyleOptionButton b; b.rect = ir; b.state = (en ? State_Enabled : State_None) | (on_ ? State_On : State_Off); if (m->checkType == QStyleOptionMenuItem::Exclusive) drawPrimitive(PE_IndicatorRadioButton, &b, p, w); else drawPrimitive(PE_IndicatorCheckBox, &b, p, w); }
        else if (!m->icon.isNull()) m->icon.paint(p, ir, Qt::AlignCenter, en ? QIcon::Normal : QIcon::Disabled);
        x = ir.right() + 10; const QStringList t = m->text.split('\t'); QFont f = m->font; if (m->menuItemType == QStyleOptionMenuItem::DefaultItem) f.setWeight(QFont::DemiBold); p->save(); p->setFont(f); p->setPen(on(en ? 0.95 : 0.36));
        p->drawText(QRect(x, r.y(), r.right() - x - 20, r.height()), Qt::AlignVCenter | Qt::AlignLeft | Qt::TextSingleLine | Qt::TextHideMnemonic, t.value(0));
        if (t.size() > 1) { p->setPen(on(en ? 0.48 : 0.25)); p->drawText(r.adjusted(0, 0, -12, 0), Qt::AlignVCenter | Qt::AlignRight | Qt::TextSingleLine, t[1]); }
        p->restore(); if (m->menuItemType == QStyleOptionMenuItem::SubMenu) chevron(p, QRectF(r.right() - 20, r.y(), 14, r.height()), 2, on(en ? 0.6 : 0.3));
    }
    void drawComplexControl(ComplexControl c, const QStyleOptionComplex* o, QPainter* p, const QWidget* w) const override {
        const bool en = o->state & State_Enabled, hov = en && (o->state & State_MouseOver), foc = o->state & State_HasFocus;
        if (c == CC_ToolButton) if (auto* b = qstyleoption_cast<const QStyleOptionToolButton*>(o)) {
            const bool down = o->state & (State_Sunken | State_On); if (en && (down || hov)) fill(p, QRectF(o->rect).adjusted(0, 0, 0, 0), 8, on(down ? 0.15 : 0.09));
            QStyleOptionToolButton l(*b); l.state &= ~(State_HasFocus | State_Sunken | State_Raised); l.rect = subControlRect(CC_ToolButton, o, SC_ToolButton, w); const bool split = b->features & QStyleOptionToolButton::MenuButtonPopup;
            QProxyStyle::drawControl(CE_ToolButtonLabel, &l, p, w);
            if (split) { const QRect a = subControlRect(CC_ToolButton, o, SC_ToolButtonMenu, w); chevron(p, QRectF(a), 0, on(en ? 0.6 : 0.25)); }
            else if ((b->features & QStyleOptionToolButton::HasMenu) && b->toolButtonStyle != Qt::ToolButtonIconOnly) chevron(p, QRectF(o->rect.right() - 13, o->rect.y(), 10, o->rect.height()), 0, on(0.5));
            return;
        }
        if (c == CC_ComboBox) if (auto* b = qstyleoption_cast<const QStyleOptionComboBox*>(o)) { if (b->frame || hov) fill(p, o->rect, L.radius, on(hov ? 0.12 : 0.08), foc ? acc(0.7) : on(0.08)); chevron(p, QRectF(subControlRect(c, o, SC_ComboBoxArrow, w)), 0, on(en ? 0.65 : 0.3)); return; }
        if (c == CC_SpinBox) { fill(p, o->rect, L.radius, on(0.07), foc ? acc(0.7) : on(0.09)); chevron(p, QRectF(subControlRect(c, o, SC_SpinBoxUp, w)), 1, on(0.6)); chevron(p, QRectF(subControlRect(c, o, SC_SpinBoxDown, w)), 0, on(0.6)); return; }
        if (c == CC_ScrollBar) { QStyleOption s(*o); s.rect = subControlRect(c, o, SC_ScrollBarSlider, w); auto* b = qstyleoption_cast<const QStyleOptionSlider*>(o); if (!b || b->maximum <= b->minimum) return; s.state = (b->orientation == Qt::Horizontal ? State_Horizontal : State_None) | (hov ? State_MouseOver : State_None) | (o->state & State_Sunken); drawControl(CE_ScrollBarSlider, &s, p, w); return; }
        if (c == CC_Slider) if (auto* b = qstyleoption_cast<const QStyleOptionSlider*>(o)) { const bool h = b->orientation == Qt::Horizontal; const QRectF g = o->rect, k = subControlRect(c, o, SC_SliderHandle, w); const QPointF m = k.center(); const QRectF line = h ? QRectF(g.x() + 2, g.center().y() - 1.5, g.width() - 4, 3) : QRectF(g.center().x() - 1.5, g.y() + 2, 3, g.height() - 4);
            fill(p, line, 2, on(0.15)); fill(p, h ? QRectF(line.x(), line.y(), m.x() - line.x(), 3) : QRectF(line.x(), m.y(), 3, line.bottom() - m.y()), 2, on(0.55)); const qreal s = hov ? 13 : 11; fill(p, QRectF(m.x() - s / 2, m.y() - s / 2, s, s), 99, en ? (L.light ? QColor(Qt::white) : mix(base(), L.ink, 0.92)) : on(0.3), L.light ? on(0.2) : QColor()); return; }
        QProxyStyle::drawComplexControl(c, o, p, w);
    }
};
class Plugin : public QStylePlugin {
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QStyleFactoryInterface_iid FILE "aether.json")
  public:
    QStyle* create(const QString& k) override { return k.compare("aether", Qt::CaseInsensitive) == 0 ? new Aether : nullptr; }
};
#include "style.moc"

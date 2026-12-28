// The navigation tree in Dolphin's Places panel: seven sections, each folding on its own.
// Dolphin's own panel stays underneath, unseen, and keeps doing the real work: opening, mounting, ejecting, drops, context menus and
// the list of places (~/.local/share/user-places.xbel, shared with KDE's file dialogs). This file decides order, sections and looks,
// and keeps only that in ~/.config/aether-files/sidebar.json. The "aether" style loads it; without it Dolphin shows its own list.
#include <QtWidgets>
#include <KFilePlacesModel>
#include <KFilePlacesView>
#include <KIO/Global>
#include <KProtocolInfo>
#include <KProtocolManager>
#include <KUrlNavigator>
#include <Solid/Device>
#include <Solid/NetworkShare>
#include <Solid/OpticalDisc>
#include <Solid/StorageDrive>
#include <sys/xattr.h>
#include <cerrno>
#include <cstring>
#include <cmath>

namespace aether {
using Model = KFilePlacesModel;
const QString Mime = QStringLiteral("application/x-aether-sidebar"), Recent = QStringLiteral("recent"), Starred = QStringLiteral("starred"), Tag = QStringLiteral("Starred");
const QUrl StarredUrl(QStringLiteral("tags:/Starred"));

// ---- looks: the style hands over the desktop's colours
struct Look { QColor glass{20, 20, 23, 184}, ink{244, 244, 245}; bool light = false; } L;
void look() {
    const QVariantMap m = qApp->property("aetherLook").toMap(); if (m.isEmpty()) return;
    L.glass = m["glass"].value<QColor>(); L.ink = m["ink"].value<QColor>(); L.light = L.ink.lightnessF() < 0.5;
}
QColor on(qreal a) { QColor c = L.ink; c.setAlphaF(a); return c; }
QColor alpha(QColor c, qreal a) { c.setAlphaF(a); return c; }
QColor mix(const QColor& a, const QColor& b, qreal t) { return QColor::fromRgbF(a.redF() + (b.redF() - a.redF()) * t, a.greenF() + (b.greenF() - a.greenF()) * t, a.blueF() + (b.blueF() - a.blueF()) * t); }
QColor blue() { return L.light ? QColor(0x3f, 0x62, 0xd8) : QColor(0x7d, 0xa2, 0xff); }
QColor violet() { return L.light ? QColor(0x75, 0x4c, 0xd6) : QColor(0xac, 0x8c, 0xff); }
QLinearGradient accent(const QRectF& r, qreal a, qreal b) { QLinearGradient g(r.topLeft(), r.topRight()); g.setColorAt(0, alpha(blue(), a)); g.setColorAt(1, alpha(violet(), b)); return g; }
int ms(int n) { // the desktop's one motion setting
    static qint64 at = 0; static qreal k = 1; const qint64 now = QDateTime::currentMSecsSinceEpoch();
    if (now - at > 3000) { at = now; QFile f(QDir::homePath() + "/.config/aether-shell/motion.json"); k = 1;
        if (f.open(QIODevice::ReadOnly)) { const QJsonObject o = QJsonDocument::fromJson(f.readAll()).object(); k = !o["on"].toBool(true) || o["reduced"].toBool() ? 0 : 1 / qBound(0.25, o["speed"].toDouble(1), 4.0); } }
    return int(n * k);
}
QPixmap glyph(const QString& name, int size, const QColor& c, qreal dpr) {
    static QHash<QString, QPixmap> cache; const QString key = QString("%1|%2|%3|%4|%5").arg(name).arg(size).arg(c.rgba()).arg(dpr).arg(QIcon::themeName());
    if (auto it = cache.constFind(key); it != cache.constEnd()) return *it;
    QIcon icon = QIcon::fromTheme(name == "inode-directory" ? QStringLiteral("folder") : name); if (icon.isNull()) icon = QIcon::fromTheme("folder");
    QImage i = icon.pixmap(QSize(size, size), dpr).toImage().convertToFormat(QImage::Format_ARGB32_Premultiplied); if (i.isNull()) return {};
    qreal sat = 0, n = 0; for (int y = 0; y < i.height(); y += 2) for (int x = 0; x < i.width(); x += 2) if (const QColor q = i.pixelColor(x, y); q.alpha() > 100) { sat += q.hslSaturationF() * (1 - std::abs(2 * q.lightnessF() - 1)); ++n; }
    if (n && sat / n > 0.12) { for (int y = 0; y < i.height(); ++y) for (int x = 0; x < i.width(); ++x) { QColor q = i.pixelColor(x, y); const int g = qGray(q.rgb()); i.setPixelColor(x, y, QColor(g, g, g, q.alpha())); } } // a picture, not a line icon: only take its colours away
    else { QPainter p(&i); p.setCompositionMode(QPainter::CompositionMode_SourceIn); p.fillRect(QRectF(0, 0, size + 1, size + 1), c); }
    if (cache.size() > 400) cache.clear();
    return *cache.insert(key, QPixmap::fromImage(i));
}
void chevron(QPainter* p, QPointF c, qreal turn, const QColor& col) { // turn 0: folded, pointing right; 1: open, pointing down
    p->save(); p->translate(c); p->rotate(90 * turn); p->setPen(QPen(col, 1.5, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin)); p->setBrush(Qt::NoBrush); p->drawPolyline(QPolygonF{{-1.6, -3.2}, {1.6, 0}, {-1.6, 3.2}}); p->restore();
}
bool same(const QUrl& a, const QUrl& b) { return a.isValid() && b.isValid() && a.matches(b, QUrl::StripTrailingSlash); }

// ---- what is remembered, shared by all windows
class Memory : public QObject {
    Q_OBJECT
    QJsonObject j; QFileSystemWatcher watch; QTimer soon;
    static QString path() { return QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + "/aether-files/sidebar.json"; }
    bool read() {
        QFile f(path()); QJsonObject n;
        if (f.open(QIODevice::ReadOnly)) { QJsonParseError e; const auto d = QJsonDocument::fromJson(f.readAll(), &e); if (e.error != QJsonParseError::NoError) return false; n = d.object(); }
        if (n == j) return false;
        j = n; return true;
    }
    template <class F> void write(F change) { // on top of what another window may have written
        read(); const QJsonObject before = j; change(); if (j == before) return;
        QDir().mkpath(QFileInfo(path()).path()); QSaveFile f(path()); if (f.open(QIODevice::WriteOnly)) { f.write(QJsonDocument(j).toJson()); f.commit(); }
        Q_EMIT changed();
    }
    void put(const char* part, const QString& k, const QJsonValue& v) { write([&] { QJsonObject o = j[QLatin1String(part)].toObject(); if (v.isNull()) o.remove(k); else o[k] = v; j[QLatin1String(part)] = o; }); }
  public:
    Memory() : QObject(qApp) {
        const QString dir = QFileInfo(path()).path(); QDir().mkpath(dir); read(); watch.addPath(dir); if (QFile::exists(path())) watch.addPath(path());
        soon.setSingleShot(true); soon.setInterval(50); connect(&watch, &QFileSystemWatcher::directoryChanged, &soon, qOverload<>(&QTimer::start)); connect(&watch, &QFileSystemWatcher::fileChanged, &soon, qOverload<>(&QTimer::start));
        connect(&soon, &QTimer::timeout, this, [this] { if (QFile::exists(path()) && !watch.files().contains(path())) watch.addPath(path()); if (read()) Q_EMIT changed(); });
    }
    static Memory& get() { static Memory* m = new Memory; return *m; }
    bool open(const QString& id, bool normal = true) const { return j["open"].toObject()[id].toBool(normal); }
    void setOpen(const QString& id, bool v) { put("open", id, v); }
    void setOpen(const QStringList& ids, bool v) { write([&] { QJsonObject o = j["open"].toObject(); for (auto& i : ids) o[i] = v; j["open"] = o; }); }
    QStringList order(const QString& group) const { QStringList l; for (const auto v : j["order"].toObject()[group].toArray()) l << v.toString(); return l; }
    QString where(const QString& id) const { return j["where"].toObject()[id].toString(); }
    void place(const QString& id, const QString& group, const QStringList& order) { write([&] { QJsonObject w = j["where"].toObject(), o = j["order"].toObject(); w[id] = group; o[group] = QJsonArray::fromStringList(order); j["where"] = w; j["order"] = o; }); }
    bool gone(const QString& id) const { return j["unpinned"].toObject()[id].toBool(); }
    void setGone(const QString& id, bool v) { put("unpinned", id, v ? QJsonValue(true) : QJsonValue()); }
    void reset() { write([&] { j = {}; }); }
    bool classic() const { return j["classic"].toBool(); }
  Q_SIGNALS:
    void changed();
};

// ---- one line of the tree
enum Kind { Head, Node, Item };
struct Entry {
    Kind kind = Item; QString id, group, section, parent, title, icon, tip; QUrl url; QPersistentModelIndex at;
    bool hidden = false, eject = false, bar = false, folds = false, plus = false, empty = false; int busy = 0;
};
const QStringList Pins{"quick", "personal", "media", "apps"}; // sections that take folders of your own

class Nav;
class Row : public QAbstractButton {
    Q_OBJECT
    Q_PROPERTY(bool current MEMBER current)
  public:
    enum Part { Body, Fold, Eject, Plus };
    Entry e; Nav* nav; qreal hover = 0, chosen = 0, turn = 1, shown = 1, shift = 0; bool current = false, inside = false, drop = false, cursor = false; Part over = Body;
    Row(Nav* n, QWidget* parent);
    int full() const { return e.kind == Head ? 28 : e.bar ? 38 : 30; }
    Part part(const QPoint& p) const;
    void setCurrent(bool v, bool now);
  protected:
    void paintEvent(QPaintEvent*) override;
    void enterEvent(QEnterEvent*) override { glide(hover, 1, 110); }
    void leaveEvent(QEvent*) override { over = Body; glide(hover, 0, 170); }
    void mousePressEvent(QMouseEvent* m) override;
    void mouseMoveEvent(QMouseEvent* m) override;
    void mouseReleaseEvent(QMouseEvent* m) override;
    void contextMenuEvent(QContextMenuEvent* c) override;
    bool event(QEvent* ev) override;
  private:
    QPoint from; Qt::MouseButton held = Qt::NoButton; QPointer<QVariantAnimation> runs[2];
    void glide(qreal& v, qreal to, int time);
};
class Content : public QWidget { // carries the lines, draws what lies between them, and takes drops
    Q_OBJECT
  public:
    Nav* nav; int line = -1, lineIndent = 0;
    explicit Content(Nav* n);
  protected:
    void paintEvent(QPaintEvent*) override; void dragEnterEvent(QDragEnterEvent*) override; void dragMoveEvent(QDragMoveEvent*) override; void dragLeaveEvent(QDragLeaveEvent*) override; void dropEvent(QDropEvent*) override; void contextMenuEvent(QContextMenuEvent*) override;
};

class Nav : public QScrollArea {
    Q_OBJECT
  public:
    KFilePlacesView* panel; Content* content; QScrollBar* bar; QList<Row*> rows; QHash<QString, QStringList> orders; QHash<QString, qreal> folds;
    QUrl here; int icon = 18; bool keys = false; QTimer soon, spin, slide, hoverOpen; qreal slideAt = 1; QElapsedTimer slideClock;
    struct Space { qreal used = -1; qint64 free = 0, total = 0, at = 0; bool asked = false; }; QHash<QString, Space> spaces;

    explicit Nav(KFilePlacesView* v) : QScrollArea(v), panel(v), content(new Content(this)), bar(new QScrollBar(Qt::Vertical, this)) {
        setObjectName("aetherNav"); setAccessibleName(tr("Places")); setFrameShape(NoFrame); setFocusPolicy(Qt::StrongFocus); setWidget(content); setWidgetResizable(false);
        setHorizontalScrollBarPolicy(Qt::ScrollBarAlwaysOff); setVerticalScrollBarPolicy(Qt::ScrollBarAlwaysOff); setViewportMargins(5, 5, 5, 5);
        viewport()->setAutoFillBackground(false); content->setAutoFillBackground(false); verticalScrollBar()->setSingleStep(30);
        auto* s = verticalScrollBar(); // a bar on top of the lines, so that nothing moves sideways when it comes and goes
        connect(s, &QScrollBar::rangeChanged, this, [this, s](int a, int b) { bar->setRange(a, b); bar->setPageStep(s->pageStep()); bar->setSingleStep(30); bar->setVisible(b > a && underMouse()); });
        connect(s, &QScrollBar::valueChanged, bar, &QScrollBar::setValue); connect(bar, &QScrollBar::valueChanged, s, &QScrollBar::setValue); bar->hide();
        look(); sizes();
        soon.setSingleShot(true); connect(&soon, &QTimer::timeout, this, [this] { build(); });
        auto later = [this] { soon.start(0); }; QAbstractItemModel* m = v->model();
        connect(m, &QAbstractItemModel::modelReset, this, later); connect(m, &QAbstractItemModel::layoutChanged, this, later); connect(m, &QAbstractItemModel::rowsInserted, this, later); connect(m, &QAbstractItemModel::rowsRemoved, this, later);
        connect(m, &QAbstractItemModel::rowsMoved, this, later); connect(m, &QAbstractItemModel::dataChanged, this, later); connect(model(), &Model::groupHiddenChanged, this, later); connect(model(), &Model::reloaded, this, later);
        connect(v, &KFilePlacesView::allPlacesShownChanged, this, later); connect(&Memory::get(), &Memory::changed, this, later); connect(v, &QAbstractItemView::iconSizeChanged, this, [this] { sizes(); build(); });
        connect(v, &KFilePlacesView::contextMenuAboutToShow, this, &Nav::dress);
        spin.setInterval(33); connect(&spin, &QTimer::timeout, this, [this] { for (Row* r : std::as_const(rows)) if (r->e.busy) r->update(); });
        slide.setInterval(8); connect(&slide, &QTimer::timeout, this, [this] { const int t = ms(190); slideAt = t > 0 ? qMin(1.0, slideClock.elapsed() / qreal(t)) : 1; if (slideAt >= 1) slide.stop(); lay(); });
        hoverOpen.setSingleShot(true);
        v->setHorizontalScrollBarPolicy(Qt::ScrollBarAlwaysOff); v->setVerticalScrollBarPolicy(Qt::ScrollBarAlwaysOff); v->installEventFilter(this); v->viewport()->installEventFilter(this); v->setFocusProxy(this);
        setGeometry(v->rect()); build(); findHere(); QTimer::singleShot(0, this, [this] { follow(); }); show(); raise();
    }
    Model* model() const { return static_cast<Model*>(panel->model()); }
    void sizes() { const int s = qMin(panel->iconSize().width(), panel->iconSize().height()); icon = s <= 0 ? 18 : qBound(14, qRound(s * 0.82), 22); }
    Row* find(const QString& id) const { for (Row* r : rows) if (r->e.id == id) return r; return nullptr; }
    static bool indexed() { QSettings s(QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + "/baloofilerc", QSettings::IniFormat); return s.value("Basic Settings/Indexing-Enabled", true).toBool(); }
    static bool activity() { static const bool yes = !QStandardPaths::findExecutable("kactivitymanagerd", {"/usr/lib", "/usr/libexec", "/usr/lib/libexec"}).isEmpty() && QLibrary("PlasmaActivitiesStats", 1).load(); return yes; }
    static QUrl recentUrl() { // KDE's usage history where it is installed; otherwise files changed in the last seven days, asked of the file index
        if (activity()) return QUrl("recentlyused:/files");
        QUrl u; u.setScheme("baloosearch"); u.setPath("/"); QUrlQuery q;
        q.addQueryItem("query", "modified>=" + QDate::currentDate().addDays(-6).toString(Qt::ISODate) + " AND (type:Document OR type:Image OR type:Audio OR type:Video OR type:Archive OR type:Text OR type:Spreadsheet OR type:Presentation)");
        q.addQueryItem("title", tr("Recent Files")); u.setQuery(q); return u;
    }
    static bool isRecent(const QUrl& u) { return u.scheme() == "recentlyused" ? u.path() == "/files" : u.scheme() == "baloosearch" && QUrlQuery(u).queryItemValue("title", QUrl::FullyDecoded) == tr("Recent Files"); }

    // ---- what goes where
    static QString xdg(QStandardPaths::StandardLocation l) { return QDir::cleanPath(QStandardPaths::writableLocation(l)); }
    static bool local(const QUrl& u) { return u.isLocalFile() && QDir::cleanPath(u.toLocalFile()) != "/"; }
    static QString groupOf(const QUrl& u) {
        const QString s = u.scheme();
        if (s == "trash") return "other"; if (s == "tags" || s == "recentlyused") return u.path() == "/files" || s == "tags" ? "quick" : "recent"; if (s == "timeline") return "recent"; if (s.contains("search")) return "quick"; if (s == "applications" || s == "programs") return "apps";
        if (!u.isLocalFile()) return s == "remote" && u.path().length() < 2 ? "network" : "remote";
        const QString p = QDir::cleanPath(u.toLocalFile());
        if (p == "/") return "systems"; if (p == QDir::homePath()) return "quick"; if (p.endsWith("/share/applications")) return "apps";
        for (auto l : {QStandardPaths::PicturesLocation, QStandardPaths::MusicLocation, QStandardPaths::MoviesLocation}) if (p == xdg(l) && p != QDir::homePath()) return "media";
        return "personal";
    }
    static int rank(const Entry& e) { // the order until you choose your own
        if (e.id == Recent) return 1; if (e.id == Starred) return 2; if (!e.url.isLocalFile()) return 50;
        const QString p = QDir::cleanPath(e.url.toLocalFile()); if (p == QDir::homePath()) return 0; int n = 10;
        for (auto l : {QStandardPaths::DesktopLocation, QStandardPaths::DocumentsLocation, QStandardPaths::DownloadLocation}) { if (p == xdg(l)) return n; ++n; }
        if (p == QDir::homePath() + "/Projects") return n; n = 20; for (auto l : {QStandardPaths::PicturesLocation, QStandardPaths::MusicLocation, QStandardPaths::MoviesLocation}) { if (p == xdg(l)) return n; ++n; }
        return 50;
    }
    QString deviceGroup(const QModelIndex& i) const {
        const Solid::Device d = model()->deviceForIndex(i); const QString udi = d.udi();
        if (d.is<Solid::NetworkShare>() || model()->groupType(i) == Model::RemoteType) return "remote";
        if (udi.contains("/loop") || udi.startsWith("/org/kde/fstab")) return "mounted"; // disk images and folders mounted by other programs
        if (d.is<Solid::OpticalDisc>() || model()->groupType(i) == Model::RemovableDevicesType || !i.data(Model::FixedDeviceRole).toBool()) return "external";
        for (Solid::Device p = d; p.isValid(); p = p.parent()) if (auto* drive = p.as<Solid::StorageDrive>()) return drive->isRemovable() || drive->isHotpluggable() ? "external" : "internal";
        return "mounted";
    }
    QHash<QString, QList<Entry>> sort() {
        QHash<QString, QList<Entry>> g; const Memory& m = Memory::get(); const bool all = panel->allPlacesShown(), index = indexed();
        auto own = [&](const QString& id, const QString& title, const QString& ic, const QUrl& u, const QString& tip) { Entry e; e.id = id; e.title = title; e.icon = ic; e.url = u; e.group = "quick"; e.tip = tip; e.hidden = m.gone(id); if (index && (!e.hidden || all)) g["quick"] << e; };
        own(Recent, tr("Recent Files"), "document-open-recent", recentUrl(), activity() ? tr("Files you opened lately") : tr("Files changed in the last seven days"));
        own(Starred, tr("Favourites"), "starred", StarredUrl, tr("Files and folders you starred. Drop some here to star them"));
        QSet<QString> seen; seen << "tags:/" + Tag; if (index) seen << "recentlyused:/files"; bool root = false; Model* pm = model();
        for (int r = 0; r < pm->rowCount(); ++r) { const QModelIndex i = pm->index(r, 0); if (pm->isDevice(i)) continue;
            Entry e; e.at = i; e.url = pm->url(i); e.id = e.url.adjusted(QUrl::StripTrailingSlash).toString(); e.title = pm->text(i); e.icon = i.data(Model::IconNameRole).toString(); e.hidden = pm->isHidden(i);
            if (e.hidden && !all) continue; if (seen.contains(e.id)) continue; seen << e.id;
            e.group = groupOf(e.url); if (const QString w = m.where(e.id); local(e.url) && Pins.contains(w)) e.group = w;
            if (e.group == "systems") root = true; if (e.group == "apps" && e.title == "Applications") e.title = tr("Installed Applications");
            e.bar = e.group == "systems"; e.tip = e.url.toDisplayString(QUrl::PreferLocalFile); g[e.group] << e; }
        for (int r = 0; r < pm->rowCount(); ++r) { const QModelIndex i = pm->index(r, 0); if (!pm->isDevice(i)) continue;
            Entry e; e.at = i; e.url = pm->url(i); e.hidden = pm->isHidden(i); if (e.hidden && !all) continue;
            const bool sys = e.url.isLocalFile() && QDir::cleanPath(e.url.toLocalFile()) == "/"; if (sys && root) continue; // already there as a place: one line for one location
            const QString uuid = pm->bookmarkForIndex(i).metaDataItem("uuid"); e.id = "device:" + (uuid.isEmpty() ? pm->deviceForIndex(i).udi() : uuid); if (seen.contains(e.id)) e.id += pm->deviceForIndex(i).udi(); seen << e.id;
            e.title = pm->text(i); e.icon = i.data(Model::IconNameRole).toString(); e.group = sys ? "systems" : deviceGroup(i);
            e.bar = i.data(Model::CapacityBarRecommendedRole).toBool() && e.url.isLocalFile(); e.eject = !sys && (i.data(Model::TeardownOverlayRecommendedRole).toBool() || pm->isEjectAllowed(i) || (e.bar && pm->isTeardownAllowed(i)));
            const int a = i.data(Model::DeviceAccessibilityRole).toInt(); e.busy = a == Model::SetupInProgress || a == Model::TeardownInProgress ? a : 0;
            e.tip = i.data(Qt::ToolTipRole).toString(); if (pm->setupNeeded(i)) e.tip = tr("Not mounted. Click to mount and open") + (e.tip.isEmpty() ? QString() : "\n" + e.tip); g[e.group] << e; }
        for (auto it = g.begin(); it != g.end(); ++it) { const QStringList o = m.order(it.key());
            std::stable_sort(it->begin(), it->end(), [&](const Entry& a, const Entry& b) { const auto x = o.indexOf(a.id), y = o.indexOf(b.id); if (x >= 0 || y >= 0) return (x < 0 ? 100000 : x) < (y < 0 ? 100000 : y); return rank(a) < rank(b); });
            QStringList ids; for (auto& e : *it) ids << e.id; orders[it.key()] = ids; }
        return g;
    }
    void build() {
        if (panel->allPlacesShown() && model()->hiddenCount() == 0) panel->setShowAll(false); // nothing left to reveal
        orders.clear(); auto g = sort(); QList<Entry> want; QString section;
        auto head = [&](const char* id, const QString& t) { section = id; Entry e; e.kind = Head; e.id = "section:" + section; e.section = section; e.title = t; e.folds = true; want << e; };
        auto fill = [&](const QString& group, const QString& parent) { for (Entry e : g.value(group)) { e.section = section; e.parent = parent; want << e; if (e.id == Recent) if (const auto kids = g.value("recent"); !kids.isEmpty()) { want.last().folds = true; for (Entry k : kids) { k.section = section; k.parent = Recent; want << k; } } } };
        auto node = [&](const char* id, const QString& t, const char* ic, const QString& none, bool plus = false) { Entry e; e.kind = Node; e.id = QString("node:") + id; e.group = id; e.section = section; e.title = t; e.icon = ic; e.plus = plus; e.empty = g.value(id).isEmpty(); e.folds = !e.empty; if (e.empty) e.tip = none; want << e; fill(id, e.id); };
        if (g.contains("recent") && !std::any_of(g["quick"].cbegin(), g["quick"].cend(), [](const Entry& e) { return e.id == Recent; })) { g["quick"] += g.take("recent"); } // their parent was unpinned: stand on their own
        head("quick", tr("Quick Access")); fill("quick", {}); head("personal", tr("Personal Folders")); fill("personal", {}); head("media", tr("Media Library")); fill("media", {}); head("apps", tr("Applications")); fill("apps", {});
        head("devices", tr("Devices & Storage")); node("internal", tr("Internal Storage"), "drive-harddisk", tr("No other partitions on the built-in drives")); node("external", tr("External Drives"), "drive-removable-media-usb", tr("Drives, cards and phones appear here when you connect them"));
        node("mounted", tr("Mounted Volumes"), "folder-open", tr("Disk images and folders mounted by other programs appear here")); node("systems", tr("File Systems"), "drive-harddisk-root", tr("The system's root folder is hidden"));
        head("network", tr("Network")); fill("network", {}); node("remote", tr("Remote Locations"), "folder-cloud", tr("No servers saved yet. Click to add one"), true); head("other", tr("Other")); fill("other", {});

        QHash<QString, Row*> old; for (Row* r : std::as_const(rows)) old[r->e.id] = r; QHash<QString, int> was; for (Row* r : std::as_const(rows)) if (r->isVisibleTo(content)) was[r->e.id] = r->y() - int(r->shift * (1 - slideAt)); const QStringList before = ids(); rows.clear();
        bool busy = false; const Memory& m = Memory::get();
        for (const Entry& e : std::as_const(want)) { Row* r = old.take(e.id); if (!r) r = new Row(this, content); r->e = e; r->setAccessibleName(e.title); r->setAccessibleDescription(e.tip); rows << r; busy |= e.busy; r->update(); }
        for (Row* r : std::as_const(old)) { r->hide(); r->deleteLater(); }
        for (Row* r : std::as_const(rows)) if (r->e.folds) fold(r->e.id, m.open(r->e.id, r->e.id != Recent), before.isEmpty());
        QWidget* last = nullptr; for (Row* r : std::as_const(rows)) { if (last) QWidget::setTabOrder(last, r); last = r; }
        if (busy) spin.start(); else spin.stop();
        mark(before.isEmpty()); lay();
        const QStringList now = ids(); if (!before.isEmpty() && before != now && QSet<QString>(before.begin(), before.end()) == QSet<QString>(now.begin(), now.end())) { for (Row* r : std::as_const(rows)) r->shift = was.contains(r->e.id) ? was[r->e.id] - r->y() : 0; slideAt = 0; slideClock.start(); slide.start(); lay(); }
        else { for (Row* r : std::as_const(rows)) r->shift = 0; slideAt = 1; }
    }
    QStringList ids() const { QStringList l; for (Row* r : rows) l << r->e.id; return l; }
    qreal opened(const Entry& e) const { return (e.kind == Head ? 1 : folds.value("section:" + e.section, 1)) * (e.parent.isEmpty() ? 1 : folds.value(e.parent, 1)); }
    void lay() { // places every line; a folding section squeezes its lines together
        const int w = viewport()->width(); qreal y = 3; const qreal back = 1 - QEasingCurve(QEasingCurve::OutCubic).valueForProgress(slideAt);
        for (Row* r : std::as_const(rows)) { const qreal f = opened(r->e); if (r->e.kind == Head && y > 4) y += 11; const qreal h = r->full() * f; r->shown = f; r->turn = folds.value(r->e.id, 1);
            const int top = qRound(y); r->setVisible(f > 0.01); if (f > 0.01) r->setGeometry(0, top + qRound(r->shift * back), w, qMax(1, qRound(y + h) - top)); y += h; }
        const int height = qRound(y) + 4; if (content->size() != QSize(w, height)) content->resize(w, height); content->update();
    }
    void fold(const QString& id, bool open, bool now) {
        const qreal to = open ? 1 : 0, from = folds.value(id, to); if (now || !folds.contains(id) || !isVisible() || ms(200) <= 0) { delete findChild<QVariantAnimation*>("fold " + id); folds[id] = to; return; }
        if (auto* a = findChild<QVariantAnimation*>("fold " + id)) { if (a->endValue().toReal() == to) return; delete a; } else if (qFuzzyCompare(from + 1, to + 1)) return;
        auto* a = new QVariantAnimation(this); a->setObjectName("fold " + id); a->setStartValue(from); a->setEndValue(to); a->setDuration(ms(200)); a->setEasingCurve(QEasingCurve::InOutCubic);
        connect(a, &QVariantAnimation::valueChanged, this, [this, id](const QVariant& v) { folds[id] = v.toReal(); lay(); if (Row* r = find(id)) r->update(); }); a->start(QAbstractAnimation::DeleteWhenStopped);
    }
    void toggle(Row* r) { if (r->e.folds) Memory::get().setOpen(r->e.id, !Memory::get().open(r->e.id, r->e.id != Recent)); }
    void allSections(bool open) { QStringList l; for (Row* r : std::as_const(rows)) if (r->e.kind == Head) l << r->e.id; Memory::get().setOpen(l, open); }

    // ---- where Dolphin is
    void follow() { // only now is the panel inside its window
        QWidget* w = panel; while (w && !w->inherits("DolphinMainWindow")) w = w->parentWidget();
        if (w) connect(w, SIGNAL(urlChanged(QUrl)), this, SLOT(setHere(QUrl)), Qt::UniqueConnection);
        findHere(); if (isRecent(here)) tidyRecent();
    }
    void tidyRecent() { // Dolphin would show the question to the file index in its search bar, and sort by name
        if (here.scheme() != "baloosearch") return; QWidget* w = panel->window(); while (w && !w->inherits("DolphinMainWindow")) w = w->parentWidget(); if (!w) return;
        for (QWidget* b : w->findChildren<QWidget*>()) if (b->inherits("Search::Bar") && b->isVisible()) b->hide();
        QAction *name = nullptr, *time = nullptr, *down = nullptr; for (QAction* a : w->actions()) { const QString n = a->objectName(); if (n == "sort_by_text") name = a; else if (n == "sort_by_modificationtime") time = a; else if (n == "descending") down = a; }
        if (name && time && down && name->isChecked()) { time->trigger(); if (!down->isChecked()) down->trigger(); }
    }
    void findHere() { // Dolphin tells of changes only; the first folder is read from its address bar
        for (auto* n : panel->window()->findChildren<KUrlNavigator*>()) if (here.isEmpty() || n->isVisible()) here = n->locationUrl();
        mark(true);
    }
    void mark(bool now) {
        Row* best = nullptr; for (Row* r : std::as_const(rows)) if (r->e.kind == Item && !best && (r->e.id == Recent ? isRecent(here) : same(r->e.url, here))) best = r;
        for (Row* r : std::as_const(rows)) { r->setCurrent(r == best, now); const bool in = best && r != best && r->e.folds && ((r->e.kind == Head && r->e.section == best->e.section) || r->e.id == best->e.parent); if (in != r->inside) { r->inside = in; r->update(); } }
    }

    // ---- doing things, through Dolphin's own panel
    void send(const char* signal, const QUrl& u) { QMetaObject::invokeMethod(panel, signal, Qt::DirectConnection, Q_ARG(QUrl, u)); }
    void say(const QString& t) { QMetaObject::invokeMethod(panel, "errorMessage", Qt::DirectConnection, Q_ARG(QString, t)); }
    void open(Row* r, const char* signal) {
        const Entry& e = r->e; const QByteArray sig(signal);
        if (e.at.isValid()) {
            if (e.busy) return;
            if (model()->setupNeeded(e.at)) { const QPersistentModelIndex at = e.at; auto* once = new QObject(this);
                connect(model(), &Model::setupDone, once, [this, at, sig, once](const QModelIndex& i, bool ok) { if (at != i) return; once->deleteLater(); if (ok) send(sig, Model::convertedUrl(model()->url(i))); });
                model()->requestSetup(at); return; }
            send(sig, Model::convertedUrl(model()->url(e.at))); return;
        }
        if (e.id == Starred && !starred()) { QToolTip::showText(r->mapToGlobal(QPoint(30, r->height())), tr("No favourites yet. Right-click a file and choose “Star or Unstar”, or drop files here."), r, {}, 5000); return; }
        send(sig, e.id == Recent ? recentUrl() : e.url);
    }
    bool starred() const { for (int r = 0; r < model()->rowCount(); ++r) if (same(model()->url(model()->index(r, 0)), StarredUrl)) return true; // KDE lists a tag while something carries it
        QProcess p; p.start("baloosearch6", {"tag:" + Tag}); if (!p.waitForFinished(800)) { p.kill(); p.waitForFinished(100); return true; } return p.readAllStandardOutput().contains('/'); }
    void activate(Row* r, Qt::KeyboardModifiers k, bool middle = false) {
        if (r->e.kind != Item) { if (r->e.empty && r->e.plus) addRemote(); else toggle(r); return; }
        const char* s = middle ? (k == Qt::ShiftModifier ? "activeTabRequested" : "tabRequested") : k == (Qt::ControlModifier | Qt::ShiftModifier) ? "activeTabRequested" : k == Qt::ControlModifier ? "tabRequested" : k == Qt::ShiftModifier ? "newWindowRequested" : "placeActivated";
        open(r, s);
    }
    void eject(Row* r) {
        if (!r->e.at.isValid() || r->e.busy) return; const QModelIndex i = r->e.at;
        if (model()->deviceForIndex(i).is<Solid::OpticalDisc>()) model()->requestEject(i); else if (!QMetaObject::invokeMethod(panel, "slotTearDownRequested", Qt::DirectConnection, Q_ARG(QModelIndex, i))) model()->requestTeardown(i); // Dolphin first leaves the folder
    }
    QString order(const QString& id, const QString& group, const QString& before) { // before: the line it goes in front of, or empty for the end
        QStringList l = orders.value(group); l.removeAll(id); const auto at = l.indexOf(before); if (at < 0) l << id; else l.insert(at, id); Memory::get().place(id, group, l); return id;
    }
    void pin(const QUrl& raw, const QString& group, const QString& before) {
        const QUrl u = raw.adjusted(QUrl::StripTrailingSlash); if (!u.isValid()) return; const QString id = u.toString(); bool there = false;
        for (int r = 0; r < model()->rowCount(); ++r) { const QModelIndex i = model()->index(r, 0); if (!model()->isDevice(i) && same(model()->url(i), u)) { there = true; if (model()->isHidden(i)) model()->setPlaceHidden(i, false); break; } } // never a second time
        order(id, group, before);
        if (!there) model()->addPlace(u.fileName().isEmpty() ? u.toDisplayString(QUrl::PreferLocalFile) : u.fileName(), u, KIO::iconNameForUrl(u));
        Memory::get().setOpen("section:" + group, true); soon.start(0);
    }
    void star(const QList<QUrl>& urls) { // the same mark as "Star or Unstar": a tag in the file itself
        QStringList bad; for (const QUrl& u : urls) { if (!u.isLocalFile()) { bad << u.fileName(); continue; } const QByteArray f = QFile::encodeName(u.toLocalFile()); char b[4096]; const ssize_t n = getxattr(f, "user.xdg.tags", b, sizeof b);
            if (n < 0 && errno != ENODATA) { bad << u.fileName(); continue; } QStringList t = QString::fromUtf8(b, qMax<ssize_t>(n, 0)).split(',', Qt::SkipEmptyParts); if (t.contains(Tag)) continue; t << Tag; const QByteArray v = t.join(',').toUtf8(); if (setxattr(f, "user.xdg.tags", v, v.size(), 0) < 0) bad << u.fileName(); }
        if (!bad.isEmpty()) say(tr("Could not star: %1").arg(bad.join(", ")));
    }
    void addRemote() {
        QDialog d(panel->window()); d.setWindowTitle(tr("Add Remote Location")); auto* f = new QFormLayout(&d); f->setSpacing(10); auto *url = new QLineEdit(&d), *name = new QLineEdit(&d); url->setPlaceholderText("sftp://user@server/folder"); url->setMinimumWidth(320); name->setPlaceholderText(tr("Optional"));
        auto* info = new QLabel(tr("Works with sftp, smb, ftp, webdav and the other addresses Dolphin opens."), &d); info->setWordWrap(true); auto* b = new QDialogButtonBox(QDialogButtonBox::Ok | QDialogButtonBox::Cancel, &d); auto* ok = b->button(QDialogButtonBox::Ok); ok->setText(tr("Add")); ok->setEnabled(false);
        f->addRow(tr("Address"), url); f->addRow(tr("Name"), name); f->addRow(info); f->addRow(b); auto good = [url] { const QUrl u(url->text().trimmed(), QUrl::StrictMode); return u.isValid() && !u.host().isEmpty() && !u.isLocalFile() && KProtocolInfo::isKnownProtocol(u) ? u : QUrl(); };
        connect(url, &QLineEdit::textChanged, &d, [=] { ok->setEnabled(good().isValid()); }); connect(b, &QDialogButtonBox::accepted, &d, &QDialog::accept); connect(b, &QDialogButtonBox::rejected, &d, &QDialog::reject);
        if (d.exec() != QDialog::Accepted) return; const QUrl u = good(); for (int r = 0; r < model()->rowCount(); ++r) if (same(model()->url(model()->index(r, 0)), u)) return;
        model()->addPlace(name->text().trimmed().isEmpty() ? u.host() : name->text().trimmed(), u, "network-server"); Memory::get().setOpen(QStringList{"section:network", "node:remote"}, true);
    }

    // ---- menus
    void menu(Row* r, const QPoint& global) {
        const QPointer<Row> keep(r); if (r->e.kind != Item) return groupMenu(r, global); if (!r->e.at.isValid()) return ownMenu(r, global);
        // Dolphin's own menu for this place: the panel underneath is asked at the spot where it keeps it
        const QPersistentModelIndex i = r->e.at; const bool was = panel->isRowHidden(i.row()); if (was) panel->setRowHidden(i.row(), false); panel->doItemsLayout(); panel->selectionModel()->setCurrentIndex(i, QItemSelectionModel::ClearAndSelect); panel->scrollTo(i);
        const QPoint spot(24, panel->visualRect(i).bottom() - 5); if (panel->indexAt(spot) == i) { QContextMenuEvent c(QContextMenuEvent::Mouse, spot, global); QCoreApplication::sendEvent(panel->viewport(), &c); }
        if (i.isValid() && was && model()->isHidden(i) && !panel->allPlacesShown()) panel->setRowHidden(i.row(), true);
    }
    void emptyMenu(const QPoint& global) { panel->selectionModel()->clear(); QContextMenuEvent c(QContextMenuEvent::Mouse, QPoint(24, 2), global); QCoreApplication::sendEvent(panel->viewport(), &c); }
    void pinHere(QMenu* m, const QString& group) { if (!local(here)) return; for (Row* r : std::as_const(rows)) if (same(r->e.url, here) && r->e.at.isValid()) return; m->addAction(QIcon::fromTheme("window-pin"), tr("Pin “%1” Here").arg(QFontMetrics(m->font()).elidedText(here.fileName(), Qt::ElideMiddle, 180)), this, [this, u = here, group] { pin(u, group, {}); }); }
    void foldActions(QMenu* m) { m->addAction(tr("Expand All Sections"), this, [this] { allSections(true); }); m->addAction(tr("Collapse All Sections"), this, [this] { allSections(false); }); }
    void groupMenu(Row* r, const QPoint& global) {
        QMenu m(this); if (r->e.folds) m.addAction(Memory::get().open(r->e.id, r->e.id != Recent) ? tr("Collapse") : tr("Expand"), this, [this, r = QPointer<Row>(r)] { if (r) toggle(r); });
        if (r->e.kind == Head && Pins.contains(r->e.section)) pinHere(&m, r->e.section); if (r->e.section == "network") m.addAction(QIcon::fromTheme("list-add"), tr("Add Remote Location…"), this, [this] { addRemote(); }, Qt::QueuedConnection);
        m.addSeparator(); foldActions(&m); m.exec(global);
    }
    void ownMenu(Row* r, const QPoint& global) {
        QMenu m(this); const QString id = r->e.id; auto go = [this, id](const char* s) { return [this, id, s] { if (Row* x = find(id)) open(x, s); }; };
        m.addAction(QIcon::fromTheme("tab-new"), tr("Open in New Tab"), this, go("tabRequested")); m.addAction(QIcon::fromTheme("window-new"), tr("Open in New Window"), this, go("newWindowRequested")); m.addAction(QIcon::fromTheme("view-split-left-right"), tr("Open in Split View"), this, go("openInSplitViewRequested")); m.addSeparator();
        const bool gone = Memory::get().gone(id); m.addAction(QIcon::fromTheme(gone ? "window-pin" : "window-unpin"), gone ? tr("Pin to Sidebar") : tr("Unpin from Sidebar"), this, [id, gone] { Memory::get().setGone(id, !gone); }); m.exec(global);
    }

    // ---- drag and drop
    QString dragged; bool folders = false; QList<QUrl> urls; struct Target { QString group, before, on; int y = -1, indent = 0; } target; QString waits; QTimer scroll; int step = 0;
    void drag(Row* r) {
        if (r->e.kind != Item || r->e.busy) return; QMimeData* d = r->e.at.isValid() ? model()->mimeData({QModelIndex(r->e.at)}) : new QMimeData; if (!d) d = new QMimeData; d->setData(Mime, r->e.id.toUtf8());
        QPixmap px(r->size() * devicePixelRatioF()); px.setDevicePixelRatio(devicePixelRatioF()); px.fill(Qt::transparent); { QPainter p(&px); p.setRenderHint(QPainter::Antialiasing); p.setPen(QPen(on(0.12), 1)); p.setBrush(alpha(mix(L.glass, violet(), 0.12), 0.94)); p.drawRoundedRect(QRectF(r->rect()).adjusted(4.5, 1.5, -4.5, -1.5), 8, 8); r->render(&p, QPoint(), {}, QWidget::DrawChildren); }
        auto* q = new QDrag(this); q->setMimeData(d); q->setPixmap(px); q->setHotSpot(r->mapFromGlobal(QCursor::pos())); q->exec(Qt::CopyAction | Qt::LinkAction, Qt::CopyAction); // never "move": a line is only a pointer to a folder
    }
    bool begin(const QMimeData* d) {
        dragged = d->hasFormat(Mime) ? QString::fromUtf8(d->data(Mime)) : QString(); urls = d->urls(); folders = !urls.isEmpty();
        for (const QUrl& u : std::as_const(urls)) if (!local(u) || !QFileInfo(u.toLocalFile()).isDir()) { folders = false; break; }
        return !dragged.isEmpty() || !urls.isEmpty() || d->hasFormat("application/x-kde-ark-dndextract-service");
    }
    Row* at(int y) const { for (Row* r : rows) if (r->isVisibleTo(content) && y >= r->y() && y < r->y() + r->height()) return r; return nullptr; }
    bool aim(const QPoint& p) { // what a drop here would do
        Target t; Row* r = at(p.y()); if (!r) { target = {}; point(); return false; } const Entry& e = r->e; const qreal in = qreal(p.y() - r->y()) / qMax(1, r->height()); bool insert = false, below = in >= 0.5;
        if (!dragged.isEmpty()) { Row* s = find(dragged); if (s) { const bool roams = s->e.at.isValid() && local(s->e.url) && Pins.contains(s->e.group);
                insert = (e.kind == Item && (e.group == s->e.group || (roams && Pins.contains(e.group)))) || (e.kind == Head && roams && Pins.contains(e.section)); } }
        else if (e.kind == Head) insert = folders && Pins.contains(e.section);
        else if (e.kind == Item) {
            if (folders && e.parent.isEmpty() && Pins.contains(e.group) && (in < 0.26 || in > 0.74)) insert = true;
            else if (e.id == Starred) { if (std::any_of(urls.cbegin(), urls.cend(), [](const QUrl& u) { return u.isLocalFile(); })) t.on = e.id; }
            else if (e.at.isValid() && !e.busy && (model()->setupNeeded(e.at) || writable(e.url)) && std::none_of(urls.cbegin(), urls.cend(), [&](const QUrl& u) { return same(u, e.url); })) t.on = e.id;
        }
        if (insert) { t.group = e.kind == Head ? e.section : e.group; const QStringList o = orders.value(t.group);
            if (e.kind == Head) { t.before = o.value(0) == dragged ? o.value(1) : o.value(0); t.y = r->y() + r->height(); }
            else { const auto n = o.indexOf(e.id); t.before = below ? o.value(n + 1) : e.id; if (t.before == dragged && !dragged.isEmpty()) t.before = o.value(o.indexOf(dragged) + 1); t.y = r->y();
                if (below) { t.y = r->y() + r->height(); for (Row* k : std::as_const(rows)) if (k->e.parent == e.id && k->isVisibleTo(content)) t.y = k->y() + k->height(); } t.indent = e.parent.isEmpty() ? 0 : 16; } }
        target = t; point(); wait(r); return insert || !t.on.isEmpty();
    }
    static bool writable(const QUrl& u) { return u.isValid() && KProtocolManager::supportsWriting(u) && (!u.isLocalFile() || QFileInfo(u.toLocalFile()).isWritable()); }
    void point() { for (Row* r : std::as_const(rows)) if (const bool d = r->e.id == target.on && !target.on.isEmpty(); d != r->drop) { r->drop = d; r->update(); } if (content->line != target.y || content->lineIndent != target.indent) { content->line = target.y; content->lineIndent = target.indent; content->update(); } }
    void wait(Row* r) { // resting on something folded opens it; resting on a folder goes there, as in Dolphin
        const bool fold = r->e.folds && folds.value(r->e.id, 1) < 0.5, enter = !fold && dragged.isEmpty() && target.on == r->e.id && r->e.kind == Item && r->e.id != Starred && panel->dragAutoActivationDelay() > 0 && !same(r->e.url, here); const QString id = fold || enter ? r->e.id : QString();
        if (id == waits) return; waits = id; hoverOpen.disconnect(); hoverOpen.stop(); if (id.isEmpty()) return;
        connect(&hoverOpen, &QTimer::timeout, this, [this, id, fold] { if (Row* x = find(id)) { if (fold) toggle(x); else open(x, "placeActivated"); } }); hoverOpen.start(fold ? 650 : panel->dragAutoActivationDelay());
    }
    void edge(int y) { // near the top or bottom while dragging: scroll
        const int v = y - verticalScrollBar()->value(), h = viewport()->height(); step = v < 28 ? -(28 - v) / 3 - 1 : v > h - 28 ? (v - h + 28) / 3 + 1 : 0;
        if (!scroll.isActive() && step) { scroll.setInterval(16); scroll.disconnect(); connect(&scroll, &QTimer::timeout, this, [this] { if (!step) scroll.stop(); else verticalScrollBar()->setValue(verticalScrollBar()->value() + step); }); scroll.start(); }
    }
    void finish() { target = {}; dragged.clear(); step = 0; scroll.stop(); hoverOpen.stop(); waits.clear(); point(); }
    bool drop(QDropEvent* d) {
        const Target t = target; const QString id = dragged; const QList<QUrl> list = urls; const bool dirs = folders; finish();
        if (!t.group.isEmpty()) { if (!id.isEmpty()) order(id, t.group, t.before); else if (dirs) for (const QUrl& u : list) pin(u, t.group, t.before); else return false; return true; }
        Row* r = t.on.isEmpty() ? nullptr : find(t.on); if (!r) return false; if (r->e.id == Starred) { star(list); return true; }
        const QPersistentModelIndex i = r->e.at;
        if (model()->setupNeeded(i)) { // mount it first, then drop, as Dolphin does
            auto m = std::make_shared<QMimeData>(); for (const QString& f : d->mimeData()->formats()) m->setData(f, d->mimeData()->data(f)); auto ev = std::make_shared<QDropEvent>(d->position(), d->possibleActions(), m.get(), d->buttons(), d->modifiers()); ev->setDropAction(d->dropAction()); auto* once = new QObject(this);
            connect(model(), &Model::setupDone, once, [this, i, m, ev, once](const QModelIndex& x, bool ok) { if (i != x) return; once->deleteLater(); if (ok) Q_EMIT panel->urlsDropped(model()->url(x), ev.get(), content); }); model()->requestSetup(i); return true; }
        Q_EMIT panel->urlsDropped(model()->url(i), d, content); return true;
    }

    Space& space(const QString& path) { // asked off the main thread: a sleeping disk must not stop the window
        Space& s = spaces[path]; const qint64 now = QDateTime::currentMSecsSinceEpoch();
        if (!s.asked && now - s.at > 60000) { s.asked = true; QPointer<Nav> me(this);
            QThreadPool::globalInstance()->start([me, path] { const QStorageInfo i(path); Space n; n.at = QDateTime::currentMSecsSinceEpoch(); if (i.isValid() && i.bytesTotal() > 0) { n.free = i.bytesAvailable(); n.total = i.bytesTotal(); n.used = 1 - qreal(n.free) / n.total; }
                QMetaObject::invokeMethod(qApp, [me, path, n] { if (me) { me->spaces[path] = n; for (Row* r : std::as_const(me->rows)) if (r->e.bar) r->update(); } }, Qt::QueuedConnection); }); }
        return s;
    }
  public Q_SLOTS:
    void setHere(const QUrl& u) { here = u; mark(false); if (isRecent(u)) QTimer::singleShot(0, this, [this] { if (isRecent(here)) tidyRecent(); }); }
  private Q_SLOTS:
    void dress(const QModelIndex& i, QMenu* m) { // names in Dolphin's menu that fit this sidebar; "Hide Section" means KDE's groups, which are not shown here
        QList<QAction*> checks; for (QAction* a : m->actions()) { if (a->isCheckable()) checks << a; if (a->icon().name().startsWith("bookmark-remove")) { a->setText(tr("Unpin from Sidebar")); a->setIcon(QIcon::fromTheme("window-unpin")); } }
        if (i.isValid()) { if (checks.size() > 1) m->removeAction(checks[1]); if (!checks.isEmpty() && !model()->isDevice(i)) { const bool sys = model()->bookmarkForIndex(i).metaDataItem("isSystemItem") == "true"; if (sys || model()->isHidden(i)) { checks[0]->setText(model()->isHidden(i) ? tr("Unpinned") : tr("Unpin from Sidebar")); checks[0]->setIcon(QIcon::fromTheme("window-unpin")); } } return; }
        m->addSeparator(); pinHere(m, "personal"); for (const QString& id : {Recent, Starred}) if (Memory::get().gone(id) && indexed()) m->addAction(QIcon::fromTheme("window-pin"), tr("Pin “%1” Again").arg(id == Recent ? tr("Recent Files") : tr("Favourites")), this, [id] { Memory::get().setGone(id, false); });
        foldActions(m); m->addAction(QIcon::fromTheme("edit-undo"), tr("Reset Sidebar Order"), this, [] { Memory::get().reset(); });
    }
  protected:
    bool eventFilter(QObject* o, QEvent* e) override {
        if (o == panel->viewport() && e->type() == QEvent::Paint) return true;
        if (o == panel && (e->type() == QEvent::Resize || e->type() == QEvent::Show)) { setGeometry(panel->rect()); raise(); }
        return QScrollArea::eventFilter(o, e);
    }
    bool event(QEvent* e) override {
        if (e->type() == QEvent::Paint) return true; // no background of its own: the window's glass shows through
        if (e->type() == QEvent::ApplicationPaletteChange || e->type() == QEvent::PaletteChange || e->type() == QEvent::StyleChange) { look(); update(); if (content) for (Row* r : std::as_const(rows)) r->update(); }
        if (e->type() == QEvent::WindowActivate) { for (auto& s : spaces) s.at = 0; if (content) content->update(); }
        return QScrollArea::event(e);
    }
    void resizeEvent(QResizeEvent* e) override { QScrollArea::resizeEvent(e); bar->setGeometry(width() - 11, 10, 8, height() - 24); bar->raise(); lay(); }
    void enterEvent(QEnterEvent* e) override { bar->setVisible(bar->maximum() > bar->minimum()); QScrollArea::enterEvent(e); }
    void leaveEvent(QEvent* e) override { bar->hide(); QScrollArea::leaveEvent(e); }
    void wheelEvent(QWheelEvent* e) override { QScrollArea::wheelEvent(e); e->accept(); }
    void focusOutEvent(QFocusEvent* e) override { keys = false; cursor(nullptr); QScrollArea::focusOutEvent(e); }
    void focusInEvent(QFocusEvent* e) override { QScrollArea::focusInEvent(e); if (e->reason() == Qt::MouseFocusReason || e->reason() == Qt::ActiveWindowFocusReason || e->reason() == Qt::PopupFocusReason) return; keys = true; Row* c = nullptr; for (Row* r : std::as_const(rows)) if (r->current && r->isVisible()) c = r; cursor(c ? c : rows.value(0)); }
    void contextMenuEvent(QContextMenuEvent* e) override { if (e->reason() == QContextMenuEvent::Keyboard) { if (Row* r = held()) menu(r, r->mapToGlobal(QPoint(r->width() / 2, r->height()))); } else emptyMenu(e->globalPos()); e->accept(); }
    Row* held() const { for (Row* r : rows) if (r->cursor) return r; return nullptr; }
    void cursor(Row* to) { for (Row* r : std::as_const(rows)) if (r->cursor != (r == to)) { r->cursor = r == to; r->update(); } if (to) ensureWidgetVisible(to, 0, 30); }
    void keyPressEvent(QKeyEvent* e) override {
        QList<Row*> seen; for (Row* r : std::as_const(rows)) if (opened(r->e) > 0.5) seen << r; if (seen.isEmpty()) return; Row* r = held(); int n = int(seen.indexOf(r)); const int k = e->key(); const bool move = e->modifiers() == (Qt::ControlModifier | Qt::ShiftModifier);
        if (move && (k == Qt::Key_Up || k == Qt::Key_Down)) { if (r && r->e.kind == Item) { const QStringList o = orders.value(r->e.group); const auto i = o.indexOf(r->e.id); if (k == Qt::Key_Up ? i > 0 : i >= 0 && i < o.size() - 1) order(r->e.id, r->e.group, k == Qt::Key_Up ? o[i - 1] : o.value(i + 2)); } return; }
        if (k == Qt::Key_Down) cursor(seen[qMin(n + 1, int(seen.size()) - 1)]); else if (k == Qt::Key_Up) cursor(seen[qMax(n - 1, 0)]); else if (k == Qt::Key_Home) cursor(seen.first()); else if (k == Qt::Key_End) cursor(seen.last());
        else if (r && k == Qt::Key_Right) { if (r->e.folds && folds.value(r->e.id, 1) < 0.5) toggle(r); else if (r->e.folds) cursor(seen[qMin(n + 1, int(seen.size()) - 1)]); }
        else if (r && k == Qt::Key_Left) { if (r->e.folds && folds.value(r->e.id, 1) > 0.5) toggle(r); else if (r->e.kind != Head) cursor(find(r->e.parent.isEmpty() ? "section:" + r->e.section : r->e.parent)); }
        else if (r && (k == Qt::Key_Return || k == Qt::Key_Enter || k == Qt::Key_Space)) activate(r, e->modifiers() & ~Qt::KeypadModifier);
        else if (const QString t = e->text(); !t.isEmpty() && t[0].isPrint() && !(e->modifiers() & ~Qt::ShiftModifier)) { for (int i = 1; i <= seen.size(); ++i) if (Row* x = seen[(qMax(n, 0) + i) % seen.size()]; x->e.kind != Head && x->e.title.startsWith(t, Qt::CaseInsensitive)) { cursor(x); break; } }
        else QScrollArea::keyPressEvent(e);
    }
};

// ---- a line
Row::Row(Nav* n, QWidget* parent) : QAbstractButton(parent), nav(n) { setFocusPolicy(Qt::NoFocus); setMouseTracking(true); setAttribute(Qt::WA_Hover); connect(this, &QAbstractButton::clicked, this, [this] { nav->activate(this, Qt::NoModifier); }); } // clicked: for assistive programs; the mouse is handled below
void Row::glide(qreal& v, qreal to, int time) {
    auto& run = runs[&v == &chosen]; delete run; const int t = ms(time); if (t <= 0 || !isVisible()) { v = to; update(); return; }
    auto* a = new QVariantAnimation(this); run = a; a->setStartValue(v); a->setEndValue(to); a->setDuration(t); a->setEasingCurve(QEasingCurve::OutCubic); connect(a, &QVariantAnimation::valueChanged, this, [this, &v](const QVariant& x) { v = x.toReal(); update(); }); a->start(QAbstractAnimation::DeleteWhenStopped);
}
void Row::setCurrent(bool c, bool now) { if (c == current) return; current = c; if (now) { delete runs[1]; chosen = c; update(); } else glide(chosen, c, 180); }
Row::Part Row::part(const QPoint& p) const {
    const bool rtl = layoutDirection() == Qt::RightToLeft; const int x = rtl ? p.x() : width() - p.x(); if (!rect().contains(p) || e.kind == Head) return Body;
    if (x < 32) { if (e.folds) return Fold; if (e.eject && !e.busy) return Eject; if (e.plus) return Plus; } else if (x < 56 && e.folds && e.plus) return Plus;
    return Body;
}
void Row::mousePressEvent(QMouseEvent* m) { held = m->button(); from = m->pos(); m->accept(); }
void Row::mouseMoveEvent(QMouseEvent* m) {
    if (held == Qt::LeftButton && (m->pos() - from).manhattanLength() >= QApplication::startDragDistance() && part(from) == Body && e.kind == Item) { held = Qt::NoButton; hover = 0; const QPointer<Row> me(this); nav->drag(this); if (me) update(); return; }
    if (const Part p = part(m->pos()); p != over) { over = p; update(); }
}
void Row::mouseReleaseEvent(QMouseEvent* m) {
    const auto b = std::exchange(held, Qt::NoButton); if (b != m->button() || !rect().contains(m->pos()) || part(m->pos()) != part(from)) return; const Part p = part(from); m->accept();
    if (b == Qt::MiddleButton) { if (e.kind == Item) nav->activate(this, m->modifiers(), true); } else if (b == Qt::LeftButton) { if (p == Fold) nav->toggle(this); else if (p == Eject) nav->eject(this); else if (p == Plus) nav->addRemote(); else nav->activate(this, m->modifiers()); }
}
void Row::contextMenuEvent(QContextMenuEvent* c) { c->accept(); nav->menu(this, c->globalPos()); }
bool Row::event(QEvent* ev) {
    if (ev->type() == QEvent::ToolTip) { const Part p = part(static_cast<QHelpEvent*>(ev)->pos()); QString t = p == Eject ? tr("Unmount or eject") : p == Plus ? tr("Add remote location") : e.tip;
        if (p == Body && e.bar && e.url.isLocalFile()) if (const auto& s = nav->space(e.url.toLocalFile()); s.total > 0) t += (t.isEmpty() ? "" : "\n") + tr("%1 free of %2").arg(QLocale().formattedDataSize(s.free, 1), QLocale().formattedDataSize(s.total, 1));
        if (t.isEmpty()) QToolTip::hideText(); else QToolTip::showText(static_cast<QHelpEvent*>(ev)->globalPos(), t, this); return true; }
    return QAbstractButton::event(ev);
}
void Row::paintEvent(QPaintEvent*) {
    QPainter p(this); p.setRenderHints(QPainter::Antialiasing | QPainter::SmoothPixmapTransform); const bool rtl = layoutDirection() == Qt::RightToLeft; const auto flip = [&](const QRectF& r) { return rtl ? QRectF(width() - r.right(), r.y(), r.width(), r.height()) : r; };
    p.setOpacity(shown * shown); const int H = full(); const QRectF box(0, 0, width(), H); p.translate(0, (height() - H) * 0.5); const Qt::Alignment left = Qt::AlignVCenter | (rtl ? Qt::AlignRight : Qt::AlignLeft) | Qt::AlignAbsolute;
    const QRectF pill = box.adjusted(4.5, 1.5, -4.5, -1.5); const qreal end = box.right() - 18; const QPointF tail(rtl ? width() - end : end, H / 2.0); QFont f = QApplication::font();
    if (e.kind == Head) {
        if (cursor) { p.setPen(QPen(alpha(blue(), 0.7), 1)); p.setBrush(Qt::NoBrush); p.drawRoundedRect(pill, 7, 7); }
        f.setPointSizeF(f.pointSizeF() > 0 ? f.pointSizeF() * 0.76 : 7.6); f.setWeight(QFont::DemiBold); f.setLetterSpacing(QFont::AbsoluteSpacing, 0.9); p.setFont(f); const bool lit = inside && turn < 0.5; // folded, with the open folder in it
        p.setPen(lit ? alpha(mix(blue(), violet(), 0.5), 0.95) : on(0.46 + 0.26 * hover)); const QRectF t = box.adjusted(15, 0, -32, 0); p.drawText(flip(t), left, QFontMetricsF(f).elidedText(e.title.toUpper(), Qt::ElideRight, t.width()));
        chevron(&p, tail, rtl ? 2 - turn : turn, on(0.26 + 0.4 * hover + 0.14 * (1 - turn))); return;
    }
    const bool kid = !e.parent.isEmpty(); const qreal dim = e.hidden ? 0.45 : e.empty ? 0.5 : 1; p.setOpacity(shown * shown * dim);
    if (hover > 0 || drop) { p.setPen(drop ? QPen(alpha(blue(), 0.8), 1) : Qt::NoPen); p.setBrush(drop ? QBrush(accent(pill, 0.22, 0.22)) : QBrush(on((L.light ? 0.06 : 0.075) * hover * (1 - 0.6 * chosen)))); p.drawRoundedRect(pill, 8, 8); }
    if (chosen > 0) { const QRectF r = pill; QLinearGradient rim(r.topLeft(), r.bottomLeft()); rim.setColorAt(0, alpha(mix(violet(), L.ink, 0.35), 0.34 * chosen)); rim.setColorAt(1, alpha(blue(), 0.14 * chosen)); p.setPen(QPen(QBrush(rim), 1)); p.setBrush(accent(r, 0.24 * chosen, 0.20 * chosen)); p.drawRoundedRect(r, 8, 8);
        const qreal h = (H > 34 ? 18 : 14) * (0.4 + 0.6 * chosen); const QRectF tick = flip(QRectF(pill.x() + 2.5, (H - h) / 2, 3, h)); QLinearGradient g(tick.topLeft(), tick.bottomLeft()); g.setColorAt(0, alpha(blue(), chosen)); g.setColorAt(1, alpha(violet(), chosen)); p.setPen(Qt::NoPen); p.setBrush(g); p.drawRoundedRect(tick, 1.5, 1.5); }
    if (cursor) { p.setPen(QPen(alpha(blue(), 0.8), 1)); p.setBrush(Qt::NoBrush); p.drawRoundedRect(pill, 8, 8); }
    const int size = kid ? nav->icon - 2 : nav->icon; const qreal x = kid ? 34 : 15; const QColor tint = mix(mix(L.glass, L.ink, 0.74 + 0.2 * hover), mix(mix(blue(), violet(), 0.4), L.ink, 0.35), qMax(chosen, inside && turn < 0.5 ? 1.0 : 0.0));
    p.drawPixmap(flip(QRectF(x + (nav->icon - size) / 2.0, (H - size) / 2.0, size, size)).topLeft(), glyph(e.icon, size, QColor(tint.red(), tint.green(), tint.blue()), devicePixelRatioF()));
    const bool tailed = e.folds || e.eject || e.busy || e.plus; QRectF t(x + nav->icon + 10, 0, 0, H); t.setRight(box.right() - (e.plus && e.folds ? 56 : tailed ? 34 : 12));
    f.setWeight(chosen > 0.5 ? QFont::Medium : QFont::Normal); if (kid && f.pointSizeF() > 0) f.setPointSizeF(f.pointSizeF() * 0.95); const QFontMetricsF m(f); const qreal used = e.bar && e.url.isLocalFile() ? nav->space(e.url.toLocalFile()).used : -1;
    if (used >= 0) { const qreal h = m.height(), top = (H - h - 5) / 2; const QRectF b(t.x(), top + h + 2.5, t.width(), 3); p.setPen(Qt::NoPen); p.setBrush(on(0.12)); p.drawRoundedRect(flip(b), 1.5, 1.5); QRectF u = b; u.setWidth(qMax(3.0, b.width() * used)); const QColor bad(L.light ? "#c2303a" : "#ff7a80"); p.setBrush(used > 0.95 ? QBrush(bad) : QBrush(accent(b, 0.9, 0.9))); p.drawRoundedRect(flip(u), 1.5, 1.5); t.setTop(top); t.setHeight(h); }
    p.setFont(f); p.setPen(on(qMin(1.0, (kid ? 0.76 : 0.86) + 0.14 * qMax(hover, chosen)))); p.drawText(flip(t), left, m.elidedText(e.title, Qt::ElideRight, t.width()));
    auto knob = [&](QPointF c, Part w) { if (over == w && hover > 0) { p.setPen(Qt::NoPen); p.setBrush(on(0.13)); p.drawRoundedRect(QRectF(c.x() - 10, c.y() - 10, 20, 20), 6, 6); } };
    auto small = [&](QPointF c, const char* n, qreal a) { p.drawPixmap(QPointF(c.x() - 7, c.y() - 7), glyph(n, 14, on(a), devicePixelRatioF())); };
    if (e.busy) { p.save(); p.translate(tail); p.rotate(QDateTime::currentMSecsSinceEpoch() % 1200 * 0.3); small({0, 0}, "view-refresh", 0.8); p.restore(); return; }
    if (e.folds) { knob(tail, Fold); chevron(&p, tail, rtl ? 2 - turn : turn, on(0.34 + 0.4 * hover)); } else if (e.eject) { knob(tail, Eject); small(tail, "media-eject", over == Eject ? 1 : 0.62); }
    if (e.plus) { const QPointF c = e.folds ? QPointF(rtl ? tail.x() + 24 : tail.x() - 24, tail.y()) : tail; knob(c, Plus); small(c, "list-add", over == Plus ? 1 : 0.5 + 0.2 * hover); }
}

// ---- between the lines
Content::Content(Nav* n) : nav(n) { setAcceptDrops(true); }
void Content::paintEvent(QPaintEvent*) {
    QPainter p(this); p.setRenderHint(QPainter::Antialiasing); bool first = true;
    for (Row* r : std::as_const(nav->rows)) if (r->e.kind == Head) { if (!first) p.fillRect(QRectF(15, r->y() - 6, width() - 30, 1), on(0.075)); first = false; }
    if (line >= 0) { const qreal y = qBound(3, line, height() - 3); const QRectF l(16 + lineIndent, y - 1, width() - 28 - lineIndent, 2); p.setPen(Qt::NoPen); p.setBrush(accent(l, 1, 1)); p.drawRoundedRect(l, 1, 1); p.setBrush(Qt::NoBrush); p.setPen(QPen(blue(), 1.6)); p.drawEllipse(QPointF(13 + lineIndent, y), 2.6, 2.6); }
}
void Content::dragEnterEvent(QDragEnterEvent* d) { if (nav->begin(d->mimeData())) d->acceptProposedAction(); else d->ignore(); }
void Content::dragMoveEvent(QDragMoveEvent* d) { const QPoint p = d->position().toPoint(); nav->edge(p.y()); if (!nav->aim(p)) { d->setDropAction(Qt::IgnoreAction); d->ignore(); return; } if (!nav->target.group.isEmpty()) d->setDropAction(d->possibleActions() & Qt::LinkAction ? Qt::LinkAction : Qt::CopyAction); else d->setDropAction(d->proposedAction()); d->accept(); }
void Content::dragLeaveEvent(QDragLeaveEvent*) { nav->finish(); }
void Content::dropEvent(QDropEvent* d) { nav->begin(d->mimeData()); nav->aim(d->position().toPoint()); if (nav->drop(d)) d->accept(); else d->ignore(); }
void Content::contextMenuEvent(QContextMenuEvent* c) { c->accept(); nav->emptyMenu(c->globalPos()); }
}

extern "C" Q_DECL_EXPORT bool aether_nav_attach(QWidget* w) {
    auto* v = qobject_cast<KFilePlacesView*>(w); if (!v || !qobject_cast<KFilePlacesModel*>(v->model()) || aether::Memory::get().classic()) return false;
    if (!v->findChild<QWidget*>("aetherNav", Qt::FindDirectChildrenOnly)) new aether::Nav(v);
    return true;
}
extern "C" Q_DECL_EXPORT void aether_nav_detach(QWidget* w) {
    auto* v = qobject_cast<KFilePlacesView*>(w); if (!v) return; auto* n = v->findChild<QWidget*>("aetherNav", Qt::FindDirectChildrenOnly); if (!n) return;
    v->setFocusProxy(nullptr); v->removeEventFilter(n); v->viewport()->removeEventFilter(n); n->setObjectName({}); n->hide(); n->deleteLater(); // not at once: Qt is walking through its widgets v->setVerticalScrollBarPolicy(Qt::ScrollBarAsNeeded); v->viewport()->update();
}
#include "nav.moc"

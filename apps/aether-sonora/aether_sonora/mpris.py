"""Tells the desktop about our own player: MPRIS for media keys and panels, and an icon in the tray."""
from gi.repository import Gio, GLib
V = GLib.Variant
NAME, PATH = "org.mpris.MediaPlayer2.aether-sonora", "/org/mpris/MediaPlayer2"
def props(d): return "".join(f'<property name="{n}" type="{t}" access="{a}"/>' for n, t, a in d)
ROOT = [("CanQuit", "b", "read"), ("CanRaise", "b", "read"), ("HasTrackList", "b", "read"), ("Identity", "s", "read"), ("DesktopEntry", "s", "read"), ("SupportedUriSchemes", "as", "read"), ("SupportedMimeTypes", "as", "read")]
PLAY = [("PlaybackStatus", "s", "read"), ("LoopStatus", "s", "readwrite"), ("Rate", "d", "readwrite"), ("Shuffle", "b", "readwrite"), ("Metadata", "a{sv}", "read"), ("Volume", "d", "readwrite"), ("Position", "x", "read"), ("MinimumRate", "d", "read"), ("MaximumRate", "d", "read"),
        ("CanGoNext", "b", "read"), ("CanGoPrevious", "b", "read"), ("CanPlay", "b", "read"), ("CanPause", "b", "read"), ("CanSeek", "b", "read"), ("CanControl", "b", "read")]
XML = f"""<node><interface name="org.mpris.MediaPlayer2"><method name="Raise"/><method name="Quit"/>{props(ROOT)}</interface>
<interface name="org.mpris.MediaPlayer2.Player"><method name="Next"/><method name="Previous"/><method name="Pause"/><method name="PlayPause"/><method name="Stop"/><method name="Play"/>
<method name="Seek"><arg type="x" direction="in"/></method><method name="SetPosition"><arg type="o" direction="in"/><arg type="x" direction="in"/></method><method name="OpenUri"><arg type="s" direction="in"/></method><signal name="Seeked"><arg type="x"/></signal>{props(PLAY)}</interface></node>"""
LOOP = {"none": "None", "one": "Track", "all": "Playlist"}

class Mpris:
    def __init__(self, bus, player, show):
        self.bus, self.p, self.show, self.owner, self.last, self.expect = bus, player, show, 0, {}, (0.0, 0)
        for i in Gio.DBusNodeInfo.new_for_xml(XML).interfaces: bus.register_object(PATH, i, self.call, self.get, self.put)
    def values(self):
        s = self.p.state(); t = s["track"]; m = {"mpris:trackid": V("o", "/org/mpris/MediaPlayer2/TrackList/NoTrack")}
        if t:
            m = {"mpris:trackid": V("o", f"/aether-sonora/track/{t['id']}"), "mpris:length": V("x", int((t["duration"] or 0) * 1e6)), "xesam:title": V("s", t["title"]), "xesam:artist": V("as", [t["artist"]]), "xesam:albumArtist": V("as", [t["albumartist"]]), "xesam:album": V("s", t["album"])}
            if t["art"]: m["mpris:artUrl"] = V("s", GLib.filename_to_uri(t["art"], None))
            if t["genre"]: m["xesam:genre"] = V("as", [t["genre"]])
        has = t is not None
        return {"PlaybackStatus": V("s", "Playing" if s["playing"] else "Paused" if has else "Stopped"), "LoopStatus": V("s", LOOP[s["repeat"]]), "Rate": V("d", 1), "Shuffle": V("b", s["shuffle"]), "Metadata": V("a{sv}", m), "Volume": V("d", s["volume"]), "MinimumRate": V("d", 1), "MaximumRate": V("d", 1),
                "CanGoNext": V("b", has), "CanGoPrevious": V("b", has), "CanPlay": V("b", has), "CanPause": V("b", has), "CanSeek": V("b", has), "CanControl": V("b", True)}
    def get(self, _c, _s, _p, iface, name):
        if name == "Position": return V("x", int(self.p.position() * 1e6))
        v = self.values() # a false value is an answer too, so no "or" here
        if name in v: return v[name]
        return {"CanQuit": V("b", False), "CanRaise": V("b", True), "HasTrackList": V("b", False), "Identity": V("s", "Aether Sonora"), "DesktopEntry": V("s", "aether-sonora"), "SupportedUriSchemes": V("as", []), "SupportedMimeTypes": V("as", [])}[name]
    def put(self, _c, _s, _p, _i, name, v):
        v = v.unpack()
        if name == "Volume": self.p.set_volume(v)
        elif name == "Shuffle": self.p.set_shuffle(v)
        elif name == "LoopStatus": self.p.set_repeat(next((k for k, x in LOOP.items() if x == v), "none"))
        return True
    def call(self, _c, _s, _p, _i, name, args, inv):
        a = args.unpack(); p = self.p
        try:
            if name == "Raise": self.show()
            elif name == "Next": p.skip(1)
            elif name == "Previous": p.skip(-1)
            elif name in ("Pause", "Stop"): p.pause()
            elif name == "Play": p.resume()
            elif name == "PlayPause": p.toggle()
            elif name == "Seek": p.seek(p.position() + a[0] / 1e6)
            elif name == "SetPosition" and p.track and a[0] == f"/aether-sonora/track/{p.track['id']}": p.seek(a[1] / 1e6)
        except Exception as e: return inv.return_dbus_error("org.mpris.MediaPlayer2.Error", str(e))
        inv.return_value(None)
    def update(self):
        now = self.values(); has = self.p.track is not None
        if has and not self.owner: self.owner = Gio.bus_own_name_on_connection(self.bus, NAME, 0, None, None)
        elif not has and self.owner: Gio.bus_unown_name(self.owner); self.owner = 0
        new = {k: v for k, v in now.items() if k not in self.last or not v.equal(self.last[k])}; self.last = now
        if new: self.bus.emit_signal(None, PATH, "org.freedesktop.DBus.Properties", "PropertiesChanged", V("(sa{sv}as)", ("org.mpris.MediaPlayer2.Player", new, [])))
        # Position is asked for, not sent; only a jump is announced
        t, pos = GLib.get_aethertonic_time() / 1e6, self.p.position(); was, at = self.expect
        if abs(pos - (was + (t - at if self.p.playing else 0))) > 1 or "Metadata" in new: self.bus.emit_signal(None, PATH, "org.mpris.MediaPlayer2.Player", "Seeked", V("(x)", (int(pos * 1e6),)))
        self.expect = (pos, t)

SNI = f"""<node><interface name="org.kde.StatusNotifierItem"><method name="Activate"><arg type="i" direction="in"/><arg type="i" direction="in"/></method><method name="SecondaryActivate"><arg type="i" direction="in"/><arg type="i" direction="in"/></method><method name="ContextMenu"><arg type="i" direction="in"/><arg type="i" direction="in"/></method>
<method name="Scroll"><arg type="i" direction="in"/><arg type="s" direction="in"/></method><signal name="NewToolTip"/><signal name="NewStatus"><arg type="s"/></signal>{props([("Category", "s", "read"), ("Id", "s", "read"), ("Title", "s", "read"), ("Status", "s", "read"), ("IconName", "s", "read"), ("ToolTip", "(sa(iiay)ss)", "read"), ("ItemIsMenu", "b", "read"), ("Menu", "o", "read")])}</interface></node>"""
MENU = """<node><interface name="com.canonical.dbusmenu"><method name="GetLayout"><arg type="i" direction="in"/><arg type="i" direction="in"/><arg type="as" direction="in"/><arg type="u" direction="out"/><arg type="(ia{sv}av)" direction="out"/></method>
<method name="GetGroupProperties"><arg type="ai" direction="in"/><arg type="as" direction="in"/><arg type="a(ia{sv})" direction="out"/></method><method name="GetProperty"><arg type="i" direction="in"/><arg type="s" direction="in"/><arg type="v" direction="out"/></method>
<method name="Event"><arg type="i" direction="in"/><arg type="s" direction="in"/><arg type="v" direction="in"/><arg type="u" direction="in"/></method><method name="AboutToShow"><arg type="i" direction="in"/><arg type="b" direction="out"/></method>
<signal name="LayoutUpdated"><arg type="u"/><arg type="i"/></signal><property name="Version" type="u" access="read"/><property name="Status" type="s" access="read"/></interface></node>"""
class Tray:
    """There while our own player has something loaded, so it does not double the player's widget in the bar for others."""
    def __init__(self, bus, player, show, mini, quit_):
        self.bus, self.p, self.show, self.mini, self.quit, self.rev, self.owner = bus, player, show, mini, quit_, 1, 0; self.name = f"org.kde.StatusNotifierItem-{GLib.random_int()}-1"; self.tip = ""
        bus.register_object("/StatusNotifierItem", Gio.DBusNodeInfo.new_for_xml(SNI).interfaces[0], self.call, self.get, None)
        bus.register_object("/SonoraMenu", Gio.DBusNodeInfo.new_for_xml(MENU).interfaces[0], self.menu, lambda _c, _s, _p, _i, n: V("u", 3) if n == "Version" else V("s", "normal"), None)
        Gio.bus_watch_name_on_connection(bus, "org.kde.StatusNotifierWatcher", 0, lambda *_: self.register(), None)
    def register(self):
        if self.owner: self.bus.call("org.kde.StatusNotifierWatcher", "/StatusNotifierWatcher", "org.kde.StatusNotifierWatcher", "RegisterStatusNotifierItem", V("(s)", (self.name,)), None, 0, 2000, None, None)
    def set(self, on):
        if on and not self.owner: self.owner = Gio.bus_own_name_on_connection(self.bus, self.name, 0, lambda *_: self.register(), None)
        elif not on and self.owner: Gio.bus_unown_name(self.owner); self.owner = 0
        t = self.p.track; tip = f"{t['title']}\n{t['artist']}" if t else "Aether Sonora"
        if tip != self.tip: self.tip = tip; self.bus.emit_signal(None, "/StatusNotifierItem", "org.kde.StatusNotifierItem", "NewToolTip", None)
        self.rev += 1; self.bus.emit_signal(None, "/SonoraMenu", "com.canonical.dbusmenu", "LayoutUpdated", V("(ui)", (self.rev, 0)))
    def get(self, _c, _s, _p, _i, n): return {"Category": V("s", "ApplicationStatus"), "Id": V("s", "aether-sonora"), "Title": V("s", "Aether Sonora"), "Status": V("s", "Active"), "IconName": V("s", "aether-sonora"), "ToolTip": V("(sa(iiay)ss)", ("", [], "Aether Sonora", self.tip)), "ItemIsMenu": V("b", False), "Menu": V("o", "/SonoraMenu")}[n]
    def call(self, _c, _s, _p, _i, name, args, inv):
        inv.return_value(None)
        if name == "Activate": self.show()
        elif name == "SecondaryActivate": self.p.toggle()
        elif name == "Scroll" and args[1].lower() == "vertical": self.p.set_volume(self.p.conf["volume"] + (0.05 if args[0] > 0 else -0.05))
    def entries(self): return {1: ("Pause" if self.p.playing else "Play", self.p.toggle), 2: ("Next", lambda: self.p.skip(1)), 3: ("Previous", lambda: self.p.skip(-1)), 4: (None, None), 5: ("Open Aether Sonora", self.show), 6: ("Mini player", self.mini), 7: (None, None), 8: ("Stop and close", self.quit)}
    def item(self, i): l = self.entries()[i][0]; return {"type": V("s", "separator")} if l is None else {"label": V("s", l), "enabled": V("b", True), "visible": V("b", True)}
    def menu(self, _c, _s, _p, _i, name, args, inv):
        a = args.unpack()
        if name == "GetLayout": kids = [V("(ia{sv}av)", (i, self.item(i), [])) for i in self.entries()] if a[0] == 0 else []; inv.return_value(V("(u(ia{sv}av))", (self.rev, (a[0], {"children-display": V("s", "submenu")} if a[0] == 0 else self.item(a[0]), kids))))
        elif name == "GetGroupProperties": inv.return_value(V("(a(ia{sv}))", ([(i, self.item(i)) for i in (a[0] or self.entries()) if i in self.entries()],)))
        elif name == "GetProperty": inv.return_value(V("(v)", (self.item(a[0]).get(a[1], V("s", "")) if a[0] in self.entries() else V("s", ""),)))
        elif name == "AboutToShow": inv.return_value(V("(b)", (False,)))
        else:
            inv.return_value(None); e = self.entries().get(a[0])
            if a[1] == "clicked" and e and e[1]: GLib.idle_add(lambda: (e[1](), False)[1])

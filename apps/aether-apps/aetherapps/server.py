"""Answers the window over a private socket, one JSON object per line. Started on demand by systemd, exits when idle."""
import asyncio, json, os, signal, socket, sys, time, traceback
from pathlib import Path
from . import alpm, appimages, apps, aur, backup, catalog, custom, entries, flatpaks, health, icons, jobs, packages, sources, startup, storage, updates
from .common import CONFIG, RUNTIME, Problem, settings, set_setting

IDLE = 90
API = {
    "overview": apps.overview, "apps": apps.listing, "app": apps.detail, "app.data": apps.data, "app.diagnose": health.app, "tools": apps.tools,
    "packages": alpm.packages, "package": alpm.package, "package.files": lambda name: alpm.files(name)[0], "package.tree": alpm.tree, "package.search": alpm.search, "package.owner": alpm.owner, "package.verify": health.verify, "package.changelog": updates.changelog,
    "plan.install": packages.install, "plan.remove": packages.remove, "plan.upgrade": packages.upgrade, "plan.orphans": packages.orphans, "plan.reason": packages.reason, "plan.cache": packages.clean_cache, "plan.setup": packages.setup,
    "plan.fix": health.fix, "plan.caches": storage.clean_caches, "plan.logs": storage.clean_logs, "plan.trash": storage.empty_trash, "plan.data": storage.clean_data,
    "jobs": jobs.listing, "job.approve": jobs.approve, "job.cancel": jobs.cancel, "job.log": jobs.read_log,
    "updates": updates.state, "updates.check": updates.check, "updates.news": updates.news,
    "aur.search": aur.search, "aur.recipe": aur.recipe, "aur.installed": aur.installed, "aur.install": aur.install,
    "flatpak": lambda: {"there": flatpaks.there(), "apps": flatpaks.listing(), "runtimes": flatpaks.listing(True), "remotes": flatpaks.remotes()}, "flatpak.permissions": flatpaks.permissions, "flatpak.set": flatpaks.set_permission, "flatpak.portal": flatpaks.set_portal, "flatpak.reset": flatpaks.reset,
    "flatpak.install": flatpaks.install, "flatpak.uninstall": flatpaks.uninstall, "flatpak.update": flatpaks.update, "flatpak.unused": flatpaks.unused, "flatpak.repair": flatpaks.repair, "flatpak.addRemote": flatpaks.add_remote, "flatpak.removeRemote": flatpaks.remove_remote,
    "appimages": appimages.scan, "appimage.register": appimages.register, "appimage.unregister": appimages.unregister, "appimage.remove": appimages.remove,
    "discover": catalog.browse, "discover.detail": catalog.detail, "discover.featured": catalog.featured,
    "storage": storage.overview, "health": health.check, "health.launchers": health.fix_launchers,
    "startup": startup.listing, "startup.toggle": startup.toggle, "startup.edit": startup.edit, "startup.add": startup.add, "startup.remove": startup.remove,
    "history": lambda: {"log": alpm.log()[-3000:][::-1], "jobs": jobs.record()[:300]},
    "entry": entries.read, "icons.themes": icons.themes, "icons.browse": icons.browse, "icons.take": icons.take, "icons.collections": icons.collections,
    "layout": lambda: {"dock": custom.dock(), "launcher": custom.launcher()}, "backups": backup.listing, "backup.preview": backup.preview, "backup.export": backup.export,
    "settings": settings, "sources": sources.listing, "sources.toggle": sources.toggle, "sources.add": sources.add, "sources.remove": sources.remove, "sources.parallel": sources.parallel, "sources.mirrors": sources.mirrors,
}
def _icon(id, icon):
    value = "" if not icon else icons.take(icon) if icon.startswith(("/", "file:")) else icon
    return entries.change(id, {"Icon": value or None})
def _collect(name): icons.save_collection(name, {i: c["Icon"] for i, c in entries.overrides().items() if "Icon" in c})
def _from_theme(theme):
    """Every app that this icon theme has a picture for."""
    out = {}
    for a in apps.listing():
        if a["visible"] and (p := icons.lookup(entries.base(a["id"])[0].get("Icon"), theme)): out[a["id"]] = p
    if not out: raise Problem("This theme has no icons for your applications")
    for i, p in out.items(): entries.change(i, {"Icon": icons.take(p)})
    return len(out)
def _use(name):
    c = icons.collections().get(name)
    if c is None: raise Problem("That collection no longer exists")
    for i, o in entries.overrides().items():
        if "Icon" in o and i not in c: entries.change(i, {"Icon": None})
    n = 0
    for i, p in c.items():
        try: entries.change(i, {"Icon": p}); n += 1
        except Problem: pass  # the app is not installed now
    return n
def _plain():
    for i, o in entries.overrides().items():
        if "Icon" in o: entries.change(i, {"Icon": None})
# Personalisation: the state before each of these is kept, so it can be undone
CHANGES = {
    "entry.change": ("Edited an application", entries.change), "entry.restore": ("Restored an application", entries.restore), "icon.set": ("Changed an icon", _icon), "icons.save": ("Saved an icon collection", _collect), "icons.use": ("Used an icon collection", _use), "icons.theme": ("Used an icon theme", _from_theme), "icons.delete": ("Deleted an icon collection", icons.delete_collection), "icons.reset": ("Restored all icons", _plain),
    "dock.edit": ("Changed the dock", custom.dock_edit), "launcher.edit": ("Changed the launcher", custom.launcher_edit), "launcher.starter": ("Added categories", lambda: custom.launcher_edit("starter", apps=[a for a in apps.listing() if a["visible"]])), "show": ("Changed where an application appears", custom.show),
    "shortcut.save": ("Saved a shortcut", custom.shortcut), "shortcut.delete": ("Deleted a shortcut", custom.delete_shortcut),
}
def _setting(path, value):
    out = set_setting(path, value)
    if path == "check": timer(value)
    return out
def timer(value):
    from .common import HOME, run, write
    d = HOME / ".config/systemd/user/aether-apps-check.timer.d"
    if value == "never": run(["systemctl", "--user", "disable", "--now", "aether-apps-check.timer"], check=True); return
    write(d / "when.conf", f"[Timer]\nOnCalendar=\nOnCalendar={value}\n"); run(["systemctl", "--user", "daemon-reload"]); run(["systemctl", "--user", "enable", "--now", "aether-apps-check.timer"], check=True)
API["settings.set"] = _setting
API["backup.apply"] = lambda path="", id="": backup.apply(path, id)
API["backup.undo"] = backup.undo
import inspect, threading
BY_ID = {m for m, f in [*API.items(), *((m, f) for m, (_, f) in CHANGES.items())] if "i" in inspect.signature(f).parameters}  # the window always says "id"
_writing = threading.Lock()
def call(method, params):
    if method in BY_ID and "id" in params: params = {**params, "i": params["id"]}; del params["id"]
    if method in CHANGES:
        note, f = CHANGES[method]
        with _writing:
            who = params.get("id") or params.get("i"); a = apps.find(who) if who else None; backup.snapshot(f"{note}" + (f": {a['name']}" if a else "")); r = f(**params)
        jobs.emit("changed", "layout"); return r
    if method not in API: raise Problem(f"Unknown request {method}")
    r = API[method](**params)
    if method in ("backup.apply", "backup.undo", "appimage.register", "appimage.unregister", "health.launchers"): jobs.emit("changed", "layout")
    return r

async def serve():
    loop = asyncio.get_running_loop(); clients = {}; last = time.time(); working = 0
    def send(w, o):
        if not w.is_closing(): w.write(json.dumps(o, ensure_ascii=False, separators=(",", ":")).encode() + b"\n")
    def heard(event, data):
        def go():
            for w in list(clients): send(w, {"event": event, "data": data})
        loop.call_soon_threadsafe(go)
    jobs.listeners.append(heard)
    async def answer(w, r):
        nonlocal working, last
        working += 1
        try: out = {"id": r.get("id"), "result": await asyncio.to_thread(call, r["method"], r.get("params") or {})}
        except Problem as e: out = {"id": r.get("id"), "error": str(e)}
        except Exception as e: traceback.print_exc(); out = {"id": r.get("id"), "error": f"Unexpected problem: {type(e).__name__}: {e}"}
        finally: working -= 1; last = time.time()
        send(w, out)
    async def client(r, w):
        nonlocal last
        clients[w] = 1; tasks = set(); send(w, {"event": "jobs", "data": jobs.listing()})
        try:
            while line := await r.readline():
                try: req = json.loads(line)
                except ValueError: continue
                t = asyncio.create_task(answer(w, req)); tasks.add(t); t.add_done_callback(tasks.discard)
        except (ConnectionError, asyncio.LimitOverrunError, ValueError): pass
        finally: clients.pop(w, None); last = time.time(); w.close()
    if os.environ.get("LISTEN_FDS") == "1" and os.environ.get("LISTEN_PID") == str(os.getpid()): sock = socket.socket(fileno=3)
    else:
        p = Path(os.environ.get("AETHER_APPS_SOCKET", RUNTIME / "aether-apps.sock")); p.unlink(missing_ok=True); sock = socket.socket(socket.AF_UNIX); old = os.umask(0o177); sock.bind(str(p)); os.umask(old)
    await asyncio.start_unix_server(client, sock=sock, limit=8_000_000)
    await asyncio.to_thread(entries.sync_all); await asyncio.to_thread(jobs.tidy)
    # Asked to stop (logging out, for example): a running operation finishes first, nothing new starts
    stop = asyncio.Event(); loop.add_signal_handler(signal.SIGTERM, lambda: (jobs.drain(), stop.set()))
    while not stop.is_set() and (clients or working or jobs.busy() or time.time() - last < IDLE):
        try: await asyncio.wait_for(stop.wait(), 15)
        except asyncio.TimeoutError: pass
    while jobs.busy(): await asyncio.sleep(.3)
    os._exit(0)
def main():
    if sys.argv[1:] == ["check"]: updates.background()
    else: asyncio.run(serve())

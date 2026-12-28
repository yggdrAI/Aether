"""aether-keys: "serve" talks to the window over its standard input and output and ends with it; the rest is for the terminal."""
import json, sys, threading, time, traceback
from . import core, db
from .common import Problem, short


def serve():
    out = threading.Lock()
    def answer(line):
        m = json.loads(line)
        try: r = {"id": m["id"], "result": core.METHODS[m["method"]](m.get("params") or {})}
        except Problem as e: r = {"id": m["id"], "error": str(e), "info": e.info}
        except Exception as e:
            traceback.print_exc(); r = {"id": m["id"], "error": f"Something went wrong in Aether Keys: {e}", "info": {}}
        with out: sys.stdout.write(json.dumps(r, ensure_ascii=False) + "\n"); sys.stdout.flush()
    for line in sys.stdin: threading.Thread(target=answer, args=(line,), daemon=True).start()


def main(a):
    cmd, rest = (a[0] if a else "list"), a[1:]
    if cmd == "serve": return serve()
    if cmd in ("list", "find"):
        es = {e["id"]: e for e in core.items()}
        for i in db.search(list(es.values()), " ".join(rest)) if cmd == "find" else es:
            e = es[i]; print(f"{e['say']:<34} {e['name']}" + (f"  ({e['appName']})" if e["src"] == "app" else "") + ("" if e["on"] else "  [off]"))
    elif cmd == "check":
        r = core.look({"keys": " ".join(rest)}); print(r["say"]); [print("  " + x) for x in r["errors"] + r["warnings"]]
        for e in r.get("desktop", []) + r.get("system", []) + r.get("apps", []): print(f"  {e['appName']}: {e['name']}  [{e['handler']}{', ' + short(e['file']) + ':' + str(e['line']) if e['file'] else ''}]")
        if r["ok"] and not (r["desktop"] or r["system"] or r["apps"]): print("  Free")
    elif cmd == "conflicts": core.items(); [print(f"{c['kind']:<8} {c['title']}\n         {c['text']}") for c in core.cache["conflicts"]]
    elif cmd == "profile":
        if rest:
            ps = core.profiles(); p = next((p for p in ps if " ".join(rest).lower() in (p["id"], p["title"].lower())), None)
            if not p: raise Problem("No such profile")
            if p["template"]: raise Problem("Open Aether Keys to choose what this profile should change")
            print(core.use({"id": p["id"]})["note"])
        else: [print(("* " if p["active"] else "  ") + p["title"] + f"  ({p['changes']} changes)") for p in core.profiles()]
    elif cmd == "undo": print(core.undo()["note"])
    elif cmd == "backup": print("Saved in ~/.local/share/aether-keys/backups/" + core.backup()["id"])
    elif cmd == "history": [print(time.strftime("%d %b %H:%M", time.localtime(h["t"])), h["note"]) for h in core.history()[:30]]
    elif cmd == "export": print(core.export({"path": rest[0] if rest else ""})["path"])
    elif cmd == "sources": [print(f"{x['group']:<13}{x['name']}: {x['note']}") for x in core.sources()]
    elif cmd == "sound-output": print(db.outputs())
    else: print("Unknown command: " + cmd, file=sys.stderr); return 2


try: sys.exit(main(sys.argv[1:]))
except Problem as e: print(e, file=sys.stderr); sys.exit(1)
except BrokenPipeError: sys.exit(0)
